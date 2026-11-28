class_name JuegoIntegrado
extends Control
## Pantalla de juego con un núcleo libretro dentro de Plaii (experimental).
## Imagen escalada sin suavizado, sonido por AudioStreamGenerator (marca el ritmo), mando y teclado.
## Guía, Select + Start o Esc abren el menú de pausa: continuar, guardar y cargar estado
## (4 ranuras + automático al salir, con miniatura y fecha), reiniciar y salir a Plaii.

signal terminado(error: String)

# Botones libretro (RETRO_DEVICE_ID_JOYPAD_*)
const B := 0
const SELECT := 2
const START := 3
const ARRIBA := 4
const ABAJO := 5
const IZQUIERDA := 6
const DERECHA := 7
const Y := 1
const A := 8
const X := 9
const L := 10
const R := 11

const COMUNES := {
	JOY_BUTTON_LEFT_SHOULDER: L, JOY_BUTTON_RIGHT_SHOULDER: R,
	JOY_BUTTON_BACK: SELECT, JOY_BUTTON_START: START,
	JOY_BUTTON_DPAD_UP: ARRIBA, JOY_BUTTON_DPAD_DOWN: ABAJO,
	JOY_BUTTON_DPAD_LEFT: IZQUIERDA, JOY_BUTTON_DPAD_RIGHT: DERECHA,
}
## Botones frontales según el sistema (2, 3 o 4 botones) y la preferencia de Ajustes:
## «letra» (A del mando = A de la consola) o «posicion» (el de abajo = el de abajo, como RetroArch).
const FRONTALES := {
	"letra": {
		2: {JOY_BUTTON_A: A, JOY_BUTTON_B: B, JOY_BUTTON_X: B, JOY_BUTTON_Y: A},
		4: {JOY_BUTTON_A: A, JOY_BUTTON_B: B, JOY_BUTTON_X: X, JOY_BUTTON_Y: Y},
	},
	"posicion": {
		2: {JOY_BUTTON_A: B, JOY_BUTTON_B: A, JOY_BUTTON_X: B, JOY_BUTTON_Y: A},
		4: {JOY_BUTTON_A: B, JOY_BUTTON_B: A, JOY_BUTTON_X: Y, JOY_BUTTON_Y: X},
	},
	# Mega Drive (Genesis Plus GX): A, B, C = Y, B, A del RetroPad → X, A, B del mando; Y = modo.
	3: {JOY_BUTTON_X: Y, JOY_BUTTON_A: B, JOY_BUTTON_B: A, JOY_BUTTON_Y: X},
}
const TECLADO := {
	KEY_X: A, KEY_Z: B, KEY_S: X, KEY_A: Y, KEY_Q: L, KEY_W: R, KEY_ENTER: START, KEY_BACKSPACE: SELECT,
	KEY_UP: ARRIBA, KEY_DOWN: ABAJO, KEY_LEFT: IZQUIERDA, KEY_RIGHT: DERECHA,
}
const GUARDAR_CADA := 30.0
const RANURAS := ["1", "2", "3", "4"]
const BUFER_AUDIO := 0.1        # segundos de búfer del generador
const OBJETIVO_AUDIO := 0.05    # se ejecutan frames hasta tener esto en cola

var nucleo   # NucleoLibretro (por ClassDB: la extensión puede no estar)
var mando: Dictionary = {}      # botón de Godot -> botón libretro
var marco: AspectRatioContainer
var sistema_id := ""
var juego: Dictionary = {}
var pantalla: TextureRect
var aviso: Label
var reproductor: AudioStreamPlayer
var salida: AudioStreamGeneratorPlayback
var ritmo_por_audio := true
var acumulado := 0.0
var desde_guardado := 0.0
var botones_extra := 0          # para pruebas: botones forzados desde fuera
var saliendo := false
var _tween_aviso: Tween

# Menú de pausa
var pausado := false
var menu: Control
var menu_nivel := "principal"   # "principal" | "guardar" | "cargar"
var menu_sel := 0
var _menu_caja: VBoxContainer
var _menu_titulo: Label
var _menu_items: Array = []     # Controls
var _menu_acciones: Array = []  # [{texto, accion, activo}]
var _ranura_sel := 0
var _combo_previo := false      # Select+Start ya estaba pulsado (no reabrir al volver)


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 20
	var fondo := ColorRect.new()
	fondo.color = Color.BLACK
	fondo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(fondo)
	# La proporción la da el núcleo (SNES y Mega Drive son 4:3 aunque la imagen no lo sea).
	marco = AspectRatioContainer.new()
	marco.set_anchors_preset(PRESET_FULL_RECT)
	marco.stretch_mode = AspectRatioContainer.STRETCH_FIT
	add_child(marco)
	pantalla = TextureRect.new()
	pantalla.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pantalla.stretch_mode = TextureRect.STRETCH_SCALE
	pantalla.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	marco.add_child(pantalla)
	aviso = Tema.etiqueta(18, Color(1, 1, 1, 0.9), true)
	aviso.add_theme_constant_override("outline_size", 6)
	aviso.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	aviso.position = Vector2(24, 20)
	add_child(aviso)
	_construir_menu()


## Devuelve "" si arranca, o el texto del error.
func iniciar(p_sistema: String, p_juego: Dictionary) -> String:
	sistema_id = p_sistema
	juego = p_juego
	nucleo = ClassDB.instantiate("NucleoLibretro")
	if nucleo == null:
		return "Esta versión de Plaii no trae la emulación integrada."
	if not nucleo.cargar_nucleo(Integrado.ruta_nucleo(sistema_id)):
		return nucleo.error()
	var rom := Integrado.preparar_rom(juego.ruta)
	if rom == "":
		nucleo.descargar()
		return "No se pudo abrir %s." % juego.ruta.get_file()
	if not nucleo.cargar_juego(rom, Integrado.dir_bios(sistema_id), Integrado.dir_guardado(sistema_id)):
		var e: String = nucleo.error()
		nucleo.descargar()
		return e
	pantalla.texture = nucleo.textura()
	marco.ratio = nucleo.proporcion()
	var n_botones: int = int(Config.sistemas.get(sistema_id, {}).get("botones", 2))
	var estilo := str(Config.obtener(["interfaz", "botones"], "letra"))
	if n_botones == 3:
		mando = FRONTALES[3].duplicate()
	else:
		mando = FRONTALES.get(estilo, FRONTALES.letra)[4 if n_botones >= 4 else 2].duplicate()
	mando.merge(COMUNES)

	var gen := AudioStreamGenerator.new()
	gen.mix_rate = nucleo.frecuencia_audio()
	gen.buffer_length = BUFER_AUDIO
	reproductor = AudioStreamPlayer.new()
	reproductor.stream = gen
	add_child(reproductor)
	reproductor.play()
	salida = reproductor.get_stream_playback()
	# Sin tarjeta de sonido (driver «Dummy») el búfer nunca se vacía: entonces manda el reloj.
	ritmo_por_audio = AudioServer.get_driver_name() != "Dummy"

	_avisar("Guía, Select + Start o Esc: menú")
	return ""


# ---------- Bucle ----------

func _process(delta: float) -> void:
	if nucleo == null or saliendo or pausado:
		return
	var mascara := _botones() | botones_extra
	var combo := bool(mascara & (1 << SELECT)) and bool(mascara & (1 << START))
	if combo and not _combo_previo:
		_combo_previo = true
		pausar()
		return
	_combo_previo = combo
	nucleo.poner_botones(mascara)
	marco.ratio = nucleo.proporcion()
	var paso: float = 1.0 / nucleo.fps()
	if ritmo_por_audio and salida:
		# Ritmo por audio: frames mientras la cola tenga menos de OBJETIVO_AUDIO (máx. 4 por vuelta).
		var capacidad: int = int(nucleo.frecuencia_audio() * BUFER_AUDIO)
		var objetivo: int = int(nucleo.frecuencia_audio() * OBJETIVO_AUDIO)
		var hechos := 0
		while capacidad - salida.get_frames_available() < objetivo and hechos < 4:
			_frame()
			hechos += 1
	else:
		acumulado = minf(acumulado + delta, 3.0 * paso)
		while acumulado >= paso:
			acumulado -= paso
			_frame()
	desde_guardado += delta
	if desde_guardado >= GUARDAR_CADA:
		desde_guardado = 0.0
		nucleo.guardar_sram()


func _frame() -> void:
	nucleo.ejecutar_frame()
	var audio: PackedVector2Array = nucleo.leer_audio()
	if salida and audio.size() > 0:
		if salida.can_push_buffer(audio.size()):
			salida.push_buffer(audio)
		else:
			# Cola llena: se mete lo que quepa (mejor que cortar el sonido entero).
			var cabe := salida.get_frames_available()
			if cabe > 0:
				salida.push_buffer(audio.slice(0, cabe))


func _botones() -> int:
	var m := 0
	for dispositivo in Input.get_connected_joypads():
		for boton in mando:
			if Input.is_joy_button_pressed(dispositivo, boton):
				m |= 1 << mando[boton]
		var x := Input.get_joy_axis(dispositivo, JOY_AXIS_LEFT_X)
		var y := Input.get_joy_axis(dispositivo, JOY_AXIS_LEFT_Y)
		if x < -0.5: m |= 1 << IZQUIERDA
		if x > 0.5: m |= 1 << DERECHA
		if y < -0.5: m |= 1 << ARRIBA
		if y > 0.5: m |= 1 << ABAJO
	for tecla in TECLADO:
		if Input.is_physical_key_pressed(tecla):
			m |= 1 << TECLADO[tecla]
	return m


func _input(event: InputEvent) -> void:
	# Nada llega al menú de Plaii mientras se juega.
	get_viewport().set_input_as_handled()
	var abrir_menu: bool = (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE) \
			or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_GUIDE)
	if not pausado:
		if abrir_menu:
			pausar()
		return
	if abrir_menu:
		continuar()
	else:
		_entrada_menu(event)


# ---------- Pausa ----------

func pausar() -> void:
	if pausado or saliendo:
		return
	pausado = true
	nucleo.poner_botones(0)
	if reproductor:
		reproductor.stream_paused = true
	menu_nivel = "principal"
	menu_sel = 0
	menu.visible = true
	_pintar_menu()


func continuar() -> void:
	if not pausado:
		return
	pausado = false
	menu.visible = false
	if reproductor:
		reproductor.stream_paused = false
	# No reabrir el menú si Select+Start siguen pulsados.
	_combo_previo = true


func guardar_estado(ranura: String) -> bool:
	var datos: PackedByteArray = nucleo.guardar_estado()
	if datos.is_empty():
		return false
	var base := Integrado.dir_estados(sistema_id, juego).path_join("ranura_" + ranura)
	var f := FileAccess.open(base + ".state", FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(datos)
	f.close()
	var img: Image = nucleo.imagen()
	if img:
		img.save_png(base + ".png")
	return true


func cargar_estado(ranura: String) -> bool:
	var ruta := Integrado.dir_estados(sistema_id, juego).path_join("ranura_%s.state" % ranura)
	if not FileAccess.file_exists(ruta):
		return false
	return nucleo.cargar_estado(FileAccess.get_file_as_bytes(ruta))


func reiniciar() -> void:
	nucleo.reiniciar()


func salir(error := "") -> void:
	if saliendo:
		return
	saliendo = true
	if reproductor:
		reproductor.stop()
	if nucleo:
		if error == "":
			guardar_estado("auto")   # para retomar justo donde se dejó
		nucleo.descargar()           # guarda la SRAM
		nucleo = null
	terminado.emit(error)
	queue_free()


func _avisar(texto: String) -> void:
	aviso.text = texto
	aviso.modulate.a = 1.0
	if _tween_aviso:
		_tween_aviso.kill()
	_tween_aviso = create_tween()
	_tween_aviso.tween_interval(2.5)
	_tween_aviso.tween_property(aviso, "modulate:a", 0.0, 0.6)


# ---------- Menú de pausa ----------

func _construir_menu() -> void:
	menu = Control.new()
	menu.set_anchors_preset(PRESET_FULL_RECT)
	menu.visible = false
	add_child(menu)
	var velo := ColorRect.new()
	velo.color = Color(0.05, 0.06, 0.1, 0.72)
	velo.set_anchors_preset(PRESET_FULL_RECT)
	menu.add_child(velo)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(PRESET_FULL_RECT)
	menu.add_child(centro)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 28, 26))
	centro.add_child(panel)
	var margen := MarginContainer.new()
	for lado in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 18)
	panel.add_child(margen)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	margen.add_child(col)
	_menu_titulo = Tema.etiqueta(26, Tema.TEXTO, true)
	_menu_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_menu_titulo)
	_menu_caja = VBoxContainer.new()
	_menu_caja.add_theme_constant_override("separation", 8)
	col.add_child(_menu_caja)
	var pie := Tema.etiqueta(15, Tema.TEXTO_SUAVE, true)
	pie.text = "A: elegir   ·   B: volver"
	pie.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(pie)


func _pintar_menu() -> void:
	for c in _menu_caja.get_children():
		c.queue_free()
	_menu_items.clear()
	_menu_acciones.clear()
	if menu_nivel == "principal":
		_menu_titulo.text = juego.get("nombre", "Pausa")
		var hay_estados := false
		for r in RANURAS + ["auto"]:
			if Integrado.info_ranura(sistema_id, juego, r).existe:
				hay_estados = true
		_menu_acciones = [
			{"texto": "Continuar", "accion": "continuar", "activo": true, "icono": "play"},
			{"texto": "Guardar estado", "accion": "guardar", "activo": true, "icono": "estrella"},
			{"texto": "Cargar estado", "accion": "cargar", "activo": hay_estados, "icono": "reloj"},
			{"texto": "Reiniciar", "accion": "reiniciar", "activo": true, "icono": "volver"},
			{"texto": "Salir a Plaii", "accion": "salir", "activo": true, "icono": "inicio"},
		]
		for a in _menu_acciones:
			var fila := PanelContainer.new()
			fila.custom_minimum_size = Vector2(420, 56)
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 14)
			fila.add_child(h)
			var ic := Tema.icono(a.icono, 24, Tema.TEXTO if a.activo else Tema.TEXTO_SUAVE)
			ic.size_flags_vertical = SIZE_SHRINK_CENTER
			h.add_child(ic)
			var l := Tema.etiqueta(20, Tema.TEXTO if a.activo else Tema.TEXTO_SUAVE, true)
			l.text = a.texto
			h.add_child(l)
			var i := _menu_items.size()
			Tema.clicable(fila, func(): _clic_item(i))
			_menu_caja.add_child(fila)
			_menu_items.append(fila)
	else:
		_menu_titulo.text = "Guardar estado en…" if menu_nivel == "guardar" else "Cargar estado"
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 14)
		_menu_caja.add_child(fila)
		var ranuras: Array = RANURAS.duplicate()
		if menu_nivel == "cargar":
			ranuras.push_front("auto")
		for r in ranuras:
			var info := Integrado.info_ranura(sistema_id, juego, r)
			_menu_acciones.append({"ranura": r, "activo": info.existe or menu_nivel == "guardar"})
			var tarjeta := PanelContainer.new()
			var v := VBoxContainer.new()
			v.add_theme_constant_override("separation", 6)
			tarjeta.add_child(v)
			var mini := TextureRect.new()
			mini.custom_minimum_size = Vector2(180, 120)
			mini.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			mini.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			mini.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			mini.texture = info.miniatura
			var marco := PanelContainer.new()
			marco.add_theme_stylebox_override("panel", Tema.caja(Color(0.1, 0.1, 0.14), 10, 0))
			marco.add_child(mini)
			if not info.existe:
				var vacia := Tema.etiqueta(16, Color(1, 1, 1, 0.5), true)
				vacia.text = "Vacía"
				vacia.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				vacia.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				marco.add_child(vacia)
			v.add_child(marco)
			var nombre := Tema.etiqueta(17, Tema.TEXTO, true)
			nombre.text = "Automático" if r == "auto" else "Ranura %s" % r
			v.add_child(nombre)
			var fecha := Tema.etiqueta(14, Tema.TEXTO_SUAVE, true)
			fecha.text = info.fecha if info.existe else "—"
			v.add_child(fecha)
			var i := _menu_items.size()
			Tema.clicable(tarjeta, func(): _clic_item(i))
			fila.add_child(tarjeta)
			_menu_items.append(tarjeta)
	menu_sel = clampi(menu_sel, 0, _menu_items.size() - 1)
	_marcar_menu()


func _marcar_menu() -> void:
	for i in _menu_items.size():
		var activa: bool = i == menu_sel
		var s := Tema.caja(Tema.SUPERFICIE if activa else Color(Tema.SUPERFICIE, 0.6), 14, 6 if activa else 0)
		s.content_margin_left = 16
		s.content_margin_right = 16
		s.content_margin_top = 10
		s.content_margin_bottom = 10
		if activa:
			s.border_color = Tema.ACENTO
			s.set_border_width_all(3)
		_menu_items[i].add_theme_stylebox_override("panel", s)
		_menu_items[i].modulate.a = 1.0 if _menu_acciones[i].activo else 0.55


func _clic_item(i: int) -> void:
	if i != menu_sel:
		menu_sel = i
		_marcar_menu()
	else:
		_elegir_item()


func _entrada_menu(event: InputEvent) -> void:
	var horizontal := menu_nivel != "principal"
	if event.is_action_pressed("ui_down" if not horizontal else "ui_right"):
		menu_sel = mini(menu_sel + 1, _menu_items.size() - 1)
		_marcar_menu()
	elif event.is_action_pressed("ui_up" if not horizontal else "ui_left"):
		menu_sel = maxi(menu_sel - 1, 0)
		_marcar_menu()
	elif event.is_action_pressed("ui_accept"):
		_elegir_item()
	elif event.is_action_pressed("ui_cancel"):
		if menu_nivel == "principal":
			continuar()
		else:
			menu_sel = 1 if menu_nivel == "guardar" else 2
			menu_nivel = "principal"
			_pintar_menu()


func _elegir_item() -> void:
	if menu_sel >= _menu_acciones.size() or not _menu_acciones[menu_sel].activo:
		return
	var a: Dictionary = _menu_acciones[menu_sel]
	if menu_nivel == "principal":
		match a.accion:
			"continuar":
				continuar()
			"guardar", "cargar":
				menu_nivel = a.accion
				menu_sel = 0
				_pintar_menu()
			"reiniciar":
				reiniciar()
				continuar()
				_avisar("Reiniciado")
			"salir":
				salir()
		return
	if menu_nivel == "guardar":
		var ok := guardar_estado(a.ranura)
		continuar()
		_avisar("Estado guardado en la ranura %s" % a.ranura if ok else "No se pudo guardar el estado")
	else:
		var ok := cargar_estado(a.ranura)
		continuar()
		_avisar(("Estado cargado (%s)" % ("automático" if a.ranura == "auto" else "ranura " + a.ranura)) if ok else "No se pudo cargar el estado")
