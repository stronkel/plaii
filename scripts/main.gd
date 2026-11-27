extends Control
## Prototipo 2: cuadrícula de carátulas navegable con mando, índice en caché y carátulas de SteamGridDB.
## A: jugar · B (x2): salir · Y: reescanear · LB/RB: cambiar de sistema
## Mantener la cruceta o el stick repite el movimiento.

const ARCHIVO_ACTIVIDAD := "user://actividad.json"
const SEP := 24
const RETARDO_REPETICION := 0.35
const INTERVALO_REPETICION := 0.08

var ids_sistemas: Array = []
var indice_sistema := 0
var juegos: Array = []
var tarjetas: Array = []
var clave_a_indice: Dictionary = {}
var seleccion := -1
var columnas := 1

var hilo: Thread
var reescaneo_pendiente := false
var medios: Medios

var pid_activo := -1
var juego_activo: Dictionary = {}
var inicio_partida := 0
var aviso_salir_hasta := 0

var tween_scroll: Tween
var dir_repeticion := Vector2i.ZERO
var tiempo_repeticion := 0.0

var titulo: Label
var subtitulo: Label
var scroll: ScrollContainer
var grid: GridContainer
var nombre_sel: Label
var estado: Label


func _ready() -> void:
	_configurar_mando()
	_construir_ui()
	medios = Medios.new()
	add_child(medios)
	medios.caratula_lista.connect(_on_caratula)
	medios.aviso.connect(func(t): _mostrar_estado(t, true))
	if not Config.dispositivo_cargado():
		_mostrar_estado("Falta dispositivo.json. Copia config/dispositivo.example.json y ajusta las rutas.", true)
		return
	ids_sistemas = Config.ids_sistemas()
	indice_sistema = maxi(ids_sistemas.find("gba"), 0)
	_abrir_sistema()


# ---------- Mando ----------

func _configurar_mando() -> void:
	_boton("ui_accept", JOY_BUTTON_A)
	_boton("ui_cancel", JOY_BUTTON_B)
	_boton("ui_up", JOY_BUTTON_DPAD_UP)
	_boton("ui_down", JOY_BUTTON_DPAD_DOWN)
	_boton("ui_left", JOY_BUTTON_DPAD_LEFT)
	_boton("ui_right", JOY_BUTTON_DPAD_RIGHT)
	_eje("ui_up", JOY_AXIS_LEFT_Y, -1.0)
	_eje("ui_down", JOY_AXIS_LEFT_Y, 1.0)
	_eje("ui_left", JOY_AXIS_LEFT_X, -1.0)
	_eje("ui_right", JOY_AXIS_LEFT_X, 1.0)
	_boton("reescanear", JOY_BUTTON_Y, KEY_F5)
	_boton("sistema_anterior", JOY_BUTTON_LEFT_SHOULDER, KEY_Q)
	_boton("sistema_siguiente", JOY_BUTTON_RIGHT_SHOULDER, KEY_E)


func _asegurar_accion(accion: String) -> void:
	if not InputMap.has_action(accion):
		InputMap.add_action(accion, 0.5)


func _boton(accion: String, boton: JoyButton, tecla: Key = KEY_NONE) -> void:
	_asegurar_accion(accion)
	var ev := InputEventJoypadButton.new()
	ev.button_index = boton
	if not InputMap.action_has_event(accion, ev):
		InputMap.action_add_event(accion, ev)
	if tecla != KEY_NONE:
		var k := InputEventKey.new()
		k.keycode = tecla
		if not InputMap.action_has_event(accion, k):
			InputMap.action_add_event(accion, k)


func _eje(accion: String, eje: JoyAxis, valor: float) -> void:
	_asegurar_accion(accion)
	var ev := InputEventJoypadMotion.new()
	ev.axis = eje
	ev.axis_value = valor
	if not InputMap.action_has_event(accion, ev):
		InputMap.action_add_event(accion, ev)


func _unhandled_input(event: InputEvent) -> void:
	if _jugando():
		return
	if event.is_action_pressed("ui_accept"):
		_jugar(seleccion)
	elif event.is_action_pressed("reescanear"):
		_reescanear()
	elif event.is_action_pressed("sistema_anterior"):
		_cambiar_sistema(-1)
	elif event.is_action_pressed("sistema_siguiente"):
		_cambiar_sistema(1)
	elif event.is_action_pressed("ui_cancel"):
		_pedir_salida()


## Navegación por la cuadrícula con repetición al mantener pulsado (cruceta, stick o flechas).
func _navegar(delta: float) -> void:
	var d := Vector2i.ZERO
	if Input.is_action_pressed("ui_left"):
		d.x = -1
	elif Input.is_action_pressed("ui_right"):
		d.x = 1
	elif Input.is_action_pressed("ui_up"):
		d.y = -1
	elif Input.is_action_pressed("ui_down"):
		d.y = 1
	if d != dir_repeticion:
		dir_repeticion = d
		if d != Vector2i.ZERO:
			_mover(d)
			tiempo_repeticion = RETARDO_REPETICION
	elif d != Vector2i.ZERO:
		tiempo_repeticion -= delta
		if tiempo_repeticion <= 0.0:
			_mover(d)
			tiempo_repeticion = INTERVALO_REPETICION


func _mover(d: Vector2i) -> void:
	var n := tarjetas.size()
	if n == 0:
		return
	var nuevo := seleccion
	if d.x != 0:
		nuevo = clampi(seleccion + d.x, 0, n - 1)
	else:
		nuevo = seleccion + d.y * columnas
		if nuevo >= n:
			# Bajar a la última fila incompleta: ir al último juego si existe esa fila.
			nuevo = n - 1 if seleccion / columnas < (n - 1) / columnas else seleccion
		elif nuevo < 0:
			nuevo = seleccion
	if nuevo != seleccion:
		_seleccionar(nuevo)


# ---------- Interfaz ----------

func _construir_ui() -> void:
	var fondo := ColorRect.new()
	fondo.color = Color("#14161c")
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)

	var margen := MarginContainer.new()
	margen.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 32)
	add_child(margen)

	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 10)
	margen.add_child(columna)

	var cabecera := HBoxContainer.new()
	titulo = _etiqueta(34, Color("#f2f2f2"))
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	subtitulo = _etiqueta(18, Color("#8a90a0"))
	cabecera.add_child(titulo)
	cabecera.add_child(subtitulo)
	columna.add_child(cabecera)

	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.focus_mode = Control.FOCUS_NONE
	scroll.resized.connect(_recalcular_columnas)
	scroll.get_v_scroll_bar().value_changed.connect(func(_v): _pedir_visibles())
	columna.add_child(scroll)

	var relleno := MarginContainer.new()
	relleno.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for lado in ["left", "right", "top", "bottom"]:
		relleno.add_theme_constant_override("margin_" + lado, SEP)
	scroll.add_child(relleno)

	grid = GridContainer.new()
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", SEP)
	grid.add_theme_constant_override("v_separation", SEP)
	relleno.add_child(grid)

	nombre_sel = _etiqueta(30, Color("#f2f2f2"))
	columna.add_child(nombre_sel)

	estado = _etiqueta(18, Color("#8a90a0"))
	estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	columna.add_child(estado)

	var ayuda := _etiqueta(18, Color("#5c6270"))
	ayuda.text = "A  Jugar      Y  Reescanear      LB / RB  Sistema      B  Salir"
	columna.add_child(ayuda)


func _etiqueta(tamano: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", tamano)
	l.add_theme_color_override("font_color", color)
	return l


func _mostrar_estado(texto: String, es_error := false) -> void:
	estado.text = texto
	estado.add_theme_color_override("font_color", Color("#ff7a6b") if es_error else Color("#8a90a0"))


func _recalcular_columnas() -> void:
	var ancho := scroll.size.x - 2 * SEP
	columnas = maxi(1, int((ancho + SEP) / (Tarjeta.TAM.x + SEP)))
	grid.columns = columnas
	if seleccion >= 0:
		_asegurar_visible.call_deferred(seleccion)
	_pedir_visibles.call_deferred()


func _sistema_actual() -> String:
	return ids_sistemas[indice_sistema] if not ids_sistemas.is_empty() else ""


# ---------- Cuadrícula ----------

func _mostrar_juegos(lista: Array) -> void:
	var ruta_previa: String = juegos[seleccion].ruta if seleccion >= 0 and seleccion < juegos.size() else ""
	for t in tarjetas:
		t.queue_free()
	tarjetas.clear()
	clave_a_indice.clear()
	juegos = lista
	seleccion = -1
	var id := _sistema_actual()
	for i in juegos.size():
		var t := Tarjeta.new(juegos[i].nombre)
		grid.add_child(t)
		tarjetas.append(t)
		clave_a_indice[Medios.clave_de(id, juegos[i])] = i
	_actualizar_subtitulo()
	if juegos.is_empty():
		nombre_sel.text = ""
		return
	var idx := 0
	for i in juegos.size():
		if juegos[i].ruta == ruta_previa:
			idx = i
			break
	_seleccionar(idx)


func _seleccionar(i: int) -> void:
	if seleccion >= 0 and seleccion < tarjetas.size():
		tarjetas[seleccion].seleccionar(false)
	seleccion = i
	tarjetas[i].seleccionar(true)
	nombre_sel.text = juegos[i].nombre
	_asegurar_visible(i)


## Desplaza la cuadrícula (animado) para que la fila seleccionada se vea entera.
func _asegurar_visible(i: int) -> void:
	var alto_fila := Tarjeta.TAM.y + SEP
	var fila := i / columnas
	var arriba := fila * alto_fila
	var abajo := arriba + alto_fila + SEP
	var actual := scroll.scroll_vertical
	var objetivo := actual
	if arriba < actual:
		objetivo = arriba
	elif abajo > actual + scroll.size.y:
		objetivo = int(abajo - scroll.size.y)
	if objetivo == actual:
		_pedir_visibles()
		return
	if tween_scroll:
		tween_scroll.kill()
	tween_scroll = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween_scroll.tween_property(scroll, "scroll_vertical", objetivo, 0.18)


## Pide carátulas solo de las filas visibles (y una de margen arriba y abajo).
func _pedir_visibles() -> void:
	if tarjetas.is_empty():
		return
	var alto_fila := Tarjeta.TAM.y + SEP
	var primera := int(scroll.scroll_vertical / alto_fila) - 1
	var filas := int(ceil(scroll.size.y / alto_fila)) + 2
	var desde := maxi(primera * columnas, 0)
	var hasta := mini((primera + filas + 1) * columnas, tarjetas.size())
	var id := _sistema_actual()
	for i in range(desde, hasta):
		if not tarjetas[i].pedida:
			tarjetas[i].pedida = true
			medios.pedir(id, juegos[i])


func _on_caratula(clave: String, tex: Texture2D) -> void:
	var i: int = clave_a_indice.get(clave, -1)
	if i >= 0 and i < tarjetas.size():
		tarjetas[i].poner_textura(tex)


func _actualizar_subtitulo() -> void:
	var cmd := Lanzador.elegir_comando(_sistema_actual())
	var emu_txt: String = cmd.get("etiqueta", "sin emulador configurado")
	subtitulo.text = "%d juegos · %s · %s" % [juegos.size(), emu_txt, Config.nombre_dispositivo()]


# ---------- Biblioteca ----------

func _abrir_sistema() -> void:
	var id := _sistema_actual()
	titulo.text = Config.sistemas[id].nombre
	_mostrar_juegos(Indice.cargar(id))  # al instante, desde la caché
	_reescanear()                        # y se actualiza en segundo plano


func _cambiar_sistema(paso: int) -> void:
	if ids_sistemas.size() < 2:
		return
	indice_sistema = wrapi(indice_sistema + paso, 0, ids_sistemas.size())
	_abrir_sistema()


func _reescanear() -> void:
	if hilo != null and hilo.is_alive():
		reescaneo_pendiente = true
		return
	if hilo != null:
		hilo.wait_to_finish()
	var id := _sistema_actual()
	_mostrar_estado("Actualizando biblioteca…")
	hilo = Thread.new()
	hilo.start(_escanear_en_hilo.bind(id, Config.ruta_roms(id), PackedStringArray(Config.sistemas[id].extensiones)))


func _escanear_en_hilo(id: String, ruta: String, extensiones: PackedStringArray) -> void:
	var resultado := Biblioteca.escanear(ruta, extensiones)
	_escaneo_terminado.call_deferred(id, resultado)


func _escaneo_terminado(id: String, resultado: Dictionary) -> void:
	hilo.wait_to_finish()
	hilo = null
	if resultado.ok:
		Indice.guardar(id, resultado.juegos)
	if reescaneo_pendiente:
		reescaneo_pendiente = false
		_reescanear()
		return
	if id != _sistema_actual():
		return
	if not resultado.ok:
		if juegos.is_empty():
			_mostrar_estado(resultado.error, true)
		else:
			_mostrar_estado("No se pudo leer el NAS; se muestra la última copia guardada.", true)
		return
	if not Indice.iguales(juegos, resultado.juegos):
		_mostrar_juegos(resultado.juegos)
	if juegos.is_empty():
		_mostrar_estado("No hay juegos con extensiones %s en esta carpeta." % ", ".join(Config.sistemas[id].extensiones))
	else:
		_mostrar_estado("")


# ---------- Lanzar y medir partida ----------

func _jugando() -> bool:
	return pid_activo > 0


func _jugar(indice: int) -> void:
	if _jugando() or indice < 0 or indice >= juegos.size():
		return
	var juego: Dictionary = juegos[indice]
	var r := Lanzador.lanzar(_sistema_actual(), juego)
	if not r.ok:
		_mostrar_estado(r.error, true)
		return
	pid_activo = r.pid
	juego_activo = juego
	inicio_partida = Time.get_ticks_msec()
	_mostrar_estado("Jugando a %s con %s…" % [juego.nombre, r.etiqueta])


func _process(delta: float) -> void:
	if not _jugando():
		_navegar(delta)
		return
	if not OS.is_process_running(pid_activo):
		var segundos := int((Time.get_ticks_msec() - inicio_partida) / 1000.0)
		_guardar_actividad(juego_activo, segundos)
		_mostrar_estado("Partida de %s: %d min %d s." % [juego_activo.nombre, segundos / 60, segundos % 60])
		pid_activo = -1
		juego_activo = {}
		dir_repeticion = Vector2i.ZERO
		DisplayServer.window_move_to_foreground()


func _guardar_actividad(juego: Dictionary, segundos: int) -> void:
	var registros: Array = []
	if FileAccess.file_exists(ARCHIVO_ACTIVIDAD):
		var previo = JSON.parse_string(FileAccess.get_file_as_string(ARCHIVO_ACTIVIDAD))
		if typeof(previo) == TYPE_ARRAY:
			registros = previo
	registros.append({
		"juego": juego.ruta,
		"sistema": _sistema_actual(),
		"fecha": Time.get_datetime_string_from_system(),
		"segundos": segundos,
		"dispositivo": Config.nombre_dispositivo(),
	})
	var f := FileAccess.open(ARCHIVO_ACTIVIDAD, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(registros, "  "))


# ---------- Salir ----------

func _pedir_salida() -> void:
	if Time.get_ticks_msec() < aviso_salir_hasta:
		get_tree().quit()
	else:
		aviso_salir_hasta = Time.get_ticks_msec() + 2000
		_mostrar_estado("Pulsa B otra vez para salir.")


func _exit_tree() -> void:
	if hilo != null and hilo.is_started():
		hilo.wait_to_finish()
