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

const TECLADO := {
	KEY_X: A, KEY_Z: B, KEY_S: X, KEY_A: Y, KEY_Q: L, KEY_W: R, KEY_ENTER: START, KEY_BACKSPACE: SELECT,
	KEY_UP: ARRIBA, KEY_DOWN: ABAJO, KEY_LEFT: IZQUIERDA, KEY_RIGHT: DERECHA,
}
const GUARDAR_CADA := 30.0
const FILTROS := ["nitido", "pixel_suave", "suave", "tv", "crt", "lcd"]
const NOMBRES_FILTRO := {"nitido": "Nítido", "pixel_suave": "Píxel suave", "suave": "Suave", "tv": "TV",
	"crt": "CRT curvo", "lcd": "Portátil"}
const FORMATOS := ["original", "4:3", "16:9", "pixel", "estirar"]
const NOMBRES_FORMATO := {"original": "Original", "4:3": "4:3", "16:9": "16:9", "pixel": "Píxel exacto", "estirar": "Estirar"}
const SUBMENUS_LISTA := ["principal", "grupo", "discos", "imagen", "opciones", "trofeos"]
const FILTROS_TROFEOS := ["por_conseguir", "conseguidos", "todos"]
const NOMBRES_FILTRO_TROFEOS := {"por_conseguir": "Por conseguir", "conseguidos": "Conseguidos", "todos": "Todos"}
const MEMORIA_REBOBINAR := 64 * 1024 * 1024   # tope del búfer de rebobinado
const SEGUNDOS_REBOBINAR := 15.0
const VELOCIDAD_RAPIDA := 4                  # frames por vuelta en avance rápido
const RANURAS := ["1", "2", "3", "4"]
const BUFER_AUDIO := 0.1        # segundos de búfer del generador
const OBJETIVO_AUDIO := 0.05    # se ejecutan frames hasta tener esto en cola

var nucleo   # NucleoLibretro (por ClassDB: la extensión puede no estar)
var logros: Logros              # si hay sesión de RetroAchievements (lo pone la App)
var ruta_rom := ""              # ROM tal como la abrió el núcleo (descomprimida si era .zip)
var _popup: PanelContainer
var mando: Dictionary = {}      # perfil del mando activo: botón de Godot -> botón libretro
var _mapas: Dictionary = {}     # dispositivo -> perfil (mandos de distinto tipo a la vez)
var marco: AspectRatioContainer
var sistema_id := ""
var juego: Dictionary = {}
var pantalla: TextureRect
var aviso: Label
var reproductor: AudioStreamPlayer
var salida: AudioStreamGeneratorPlayback
var ritmo_por_audio := true
var _gpu := false                 # el núcleo da la imagen como textura compartida (sin CPU)
var _hilo := false                # el núcleo corre en su propio hilo
var _gpu_sin_textura := false
var _pedidos := 0
var _ultima_tanda := 0
var _texturas_gpu := {}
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
var _grupo: Dictionary = {}     # fila del menú principal abierta como submenú (Estados, Captura…)
var _capturas_win: CapturasSistema
var _modal_mandos: ConfigMandos   # editor de botones abierto desde la pausa
var _menu_acciones: Array = []  # [{texto, accion, activo}]
var _ranura_sel := 0
var _nivel_anterior := ""
var _scroll_menu: ScrollContainer
var _sub: PanelContainer         # submenú (encima de la cinta)
var _cinta: HBoxContainer        # cinta horizontal con las secciones de la pausa
var _cinta_items: Array = []
var _cinta_acciones: Array = []
var _cinta_sel := 0
var _filtro_trofeos := "por_conseguir"
var _confirma_sistema := ""
var _combo_previo := false      # Select+Start ya estaba pulsado (no reabrir al volver)

var _analogico := false        # PS2, GC, Wii, PSP: sticks al juego
var _tactil := false           # DS, 3DS: pantalla táctil (ratón o stick derecho + clic)
var _cursor := Vector2.ZERO     # posición del dedo, de -1 a 1
var _cursor_visual: Control
var _raton_previo := Vector2.ZERO
var _con_raton := true
var ds: PantallasDS             # DS y 3DS: las dos pantallas por separado
var _toque_ext := {}            # toque que llega de la segunda pantalla {cursor, pulsado}
var _menu_rapido: Control       # resto de juegos con segunda pantalla
var tactiles: ControlesTactiles # mando en pantalla (móvil sin mando)
var _captura_previa := false
var _captura_t := 0.0
var _captura_larga := false
var grabadora: Grabadora               # grabación de vídeo en curso (o null)
var _grabadora_cerrando: Grabadora
var _rec: Label
var _rec_acumulado := 0.0
var _fps_etiqueta: Label
# Avance rápido y rebobinado (stick derecho → / ←; teclado Tab / R)
var _rebobinado: Array[PackedByteArray] = []
var _cada := 6                  # frames entre estados guardados para rebobinar
var _cuenta_frames := 0
var _modo_tiempo := ""          # "" | "rapido" | "rebobinar"
var _indicador: Label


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
	_indicador = Tema.etiqueta(30, Color.WHITE, true)
	_indicador.add_theme_constant_override("outline_size", 8)
	_indicador.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_indicador.set_anchors_preset(PRESET_TOP_RIGHT)
	_indicador.position = Vector2(-90, 18)
	add_child(_indicador)
	_rec = Tema.etiqueta(20, Color("#ff4d4d"), true)
	_rec.text = "● REC"
	_rec.add_theme_constant_override("outline_size", 6)
	_rec.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_rec.set_anchors_preset(PRESET_TOP_LEFT)
	_rec.position = Vector2(24, 18)
	_rec.visible = false
	add_child(_rec)
	_fps_etiqueta = Tema.etiqueta(16, Color.WHITE, true)
	_fps_etiqueta.add_theme_constant_override("outline_size", 6)
	_fps_etiqueta.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_fps_etiqueta.set_anchors_preset(PRESET_BOTTOM_LEFT)
	_fps_etiqueta.grow_vertical = GROW_DIRECTION_BEGIN
	_fps_etiqueta.position = Vector2(20, -64)
	_fps_etiqueta.visible = false
	add_child(_fps_etiqueta)
	resized.connect(_ajustar_pantalla)
	_construir_menu()


## Devuelve "" si arranca, o el texto del error.
func iniciar(p_sistema: String, p_juego: Dictionary) -> String:
	sistema_id = p_sistema
	aplicar_vsync()
	_analogico = p_sistema in Mandos.ANALOGICOS
	_tactil = p_sistema in Mandos.TACTILES
	if _tactil and _cursor_visual == null:
		_cursor_visual = Control.new()
		_cursor_visual.mouse_filter = MOUSE_FILTER_IGNORE
		_cursor_visual.z_index = 5
		_cursor_visual.draw.connect(func():
			_cursor_visual.draw_circle(Vector2.ZERO, 11, Color(1, 1, 1, 0.85))
			_cursor_visual.draw_circle(Vector2.ZERO, 7, Tema.ACENTO))
		_cursor_visual.visible = false
		add_child(_cursor_visual)
	juego = p_juego
	nucleo = ClassDB.instantiate("NucleoLibretro")
	if nucleo == null:
		return "Esta versión de Plaii no trae la emulación integrada."
	var falta := Integrado.bios_que_falta(sistema_id)
	if falta != "":
		for e in Bios.buscar():
			if e.sistema == sistema_id:
				Bios.instalar(e.ruta, sistema_id)
		falta = Integrado.bios_que_falta(sistema_id)
		if falta != "":
			return "Falta la BIOS %s: Start en el juego → «BIOS» la busca en este equipo o la eliges con el mando" % falta
	var problema := Nucleos3D.preparar(sistema_id)
	if problema != "":
		return problema
	nucleo.poner_directorios(Integrado.dir_bios(sistema_id), Integrado.dir_guardado(sistema_id))
	# Lo de la consola y, encima, lo que se haya puesto solo para este juego.
	nucleo.poner_opciones_iniciales(OpcionesEmulador.guardadas(sistema_id, juego))
	if not nucleo.cargar_nucleo(Integrado.ruta_nucleo(sistema_id)):
		return nucleo.error()
	var rom := Integrado.preparar_rom(SinConexion.ruta_para_jugar(sistema_id, juego))
	ruta_rom = rom
	if rom == "":
		nucleo.descargar()
		return "No se pudo abrir %s." % juego.ruta.get_file()
	if not nucleo.cargar_juego(rom, Integrado.dir_bios(sistema_id), Integrado.dir_guardado(sistema_id)):
		var e: String = nucleo.error()
		_guardar_diagnostico(e)
		nucleo.descargar()
		return e
	pantalla.texture = nucleo.textura()
	OpcionesEmulador.recordar(Integrado.nombre_nucleo(sistema_id), nucleo.opciones())   # para Ajustes → Emuladores
	_gpu = nucleo.has_method("textura_gl") and nucleo.render_hw()
	# Núcleos 3D con imagen compartida: en su propio hilo (Ajustes → Juego → «Núcleo 3D en su hilo»).
	if _gpu and nucleo.has_method("arrancar_hilo") and str(Config.obtener(["interfaz", "hilo_nucleo"], "si")) == "si":
		nucleo.arrancar_hilo()
		_hilo = nucleo.con_hilo()
	_tamano_salida()
	get_viewport().size_changed.connect(_tamano_salida)
	if _tactil:
		ds = PantallasDS.new()
		add_child(ds)
		move_child(ds, marco.get_index() + 1)
		ds.toque_externo.connect(func(c, p): _toque_ext = {"cursor": c, "pulsado": p}; _con_raton = true)
		ds.actualizar(pantalla.texture)
	_preparar_segunda()
	if ControlesTactiles.activos():
		tactiles = ControlesTactiles.new(self, sistema_id, _analogico)
		add_child(tactiles)
	marco.ratio = _proporcion()
	aplicar_imagen()
	# Rebobinado: cuántos estados caben en la memoria fijada y cada cuántos frames guardar uno.
	var tam_estado: int = 1 << 30 if _analogico else maxi(nucleo.guardar_estado().size(), 1)
	var caben: int = maxi(MEMORIA_REBOBINAR / tam_estado, 8)
	_cada = maxi(4, ceili(SEGUNDOS_REBOBINAR * nucleo.fps() / caben))
	# Perfil de botones de esta consola para cada mando conectado (según su tipo).
	for d in Input.get_connected_joypads():
		_mapas[d] = Mandos.mapa(sistema_id, Mandos.tipo_de(d))
	mando = Mandos.mapa(sistema_id, Mandos.tipo_activo)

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

	if SegundaPantalla.instancia:
		SegundaPantalla.instancia.cambiada.connect(_preparar_segunda)
	Input.joy_connection_changed.connect(func(d, _c): _mapas.erase(d))
	# Lo que capture Windows (botón Compartir del mando de Xbox) pasa a la Galería de este juego.
	_capturas_win = CapturasSistema.new()
	_capturas_win.imagen_actual = func(): return nucleo.imagen() if nucleo else null
	_capturas_win.avisar = _avisar
	_capturas_win.recorte = func() -> Rect2:
		var v := get_viewport().get_visible_rect().size
		var r := pantalla.get_global_rect()
		return Rect2(r.position / v, r.size / v).intersection(Rect2(0, 0, 1, 1))
	add_child(_capturas_win)
	_capturas_win.empezar(sistema_id, juego)
	_avisar("Guía, Select + Start o Esc: menú" + ("  ·  L3 o F9: cambiar pantallas" if ds and ds.valida() else ""))
	return ""


# ---------- Bucle ----------

## Núcleos 3D: si tras unos segundos la imagen sigue completamente negra, se avisa de la salida.
var _negro_t := 0.0
var _negro_comprobado := false


## Núcleos 3D con el contexto compartido: la imagen es una textura de OpenGL que Godot dibuja tal
## cual (sin copiarla a la CPU). Hay tres que se van turnando; cada una se envuelve una vez.
func _textura_gpu() -> void:
	var t: Vector3i = nucleo.textura_gl()
	if t.x == 0:
		return
	var clave := "%d:%d:%d" % [t.x, t.y, t.z]
	var tx: Texture2D = _texturas_gpu.get(clave)
	if tx == null:
		var rid := RenderingServer.texture_create_from_native_handle(RenderingServer.TEXTURE_TYPE_2D, Image.FORMAT_RGBA8, t.x, t.y, t.z, 1)
		if not rid.is_valid():
			_gpu = false
			_gpu_sin_textura = true
			return
		var it := ImageTexture.create_from_image(Image.create(t.y, t.z, false, Image.FORMAT_RGBA8))
		RenderingServer.texture_replace(it.get_rid(), rid)
		tx = it
		_texturas_gpu[clave] = tx
	if pantalla.texture != tx:
		pantalla.texture = tx


## Sincronía vertical de la ventana de Plaii mientras se juega (si un frame se pasa un poco de los
## 16,7 ms, con V-Sync normal el controlador espera al siguiente refresco y todo queda a 30).
const VSYNCS := ["si", "adaptativa", "no"]
const NOMBRES_VSYNC := {"si": "sí", "adaptativa": "adaptativa", "no": "no"}


static func vsync() -> String:
	var v := str(Config.obtener(["interfaz", "vsync"], "si"))
	return v if v in VSYNCS else "si"


static func aplicar_vsync() -> void:
	var modo: int = {"si": DisplayServer.VSYNC_ENABLED, "adaptativa": DisplayServer.VSYNC_ADAPTIVE,
		"no": DisplayServer.VSYNC_DISABLED}[vsync()]
	DisplayServer.window_set_vsync_mode(modo)


static func restaurar_vsync() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)


func _ver_fps() -> bool:
	return str(Config.obtener(["interfaz", "ver_fps"], "no")) == "si"


var _fps_t := 0.0
var _fps_frames := 0
var _vuelta_max := 0.0
var _proceso_us := 0
var _proceso_max_us := 0
var _medir_dibujo := false


## Contador en pantalla: frames del juego por segundo, de Plaii y lo que tarda cada frame.
func _pintar_fps(delta: float) -> void:
	_fps_etiqueta.visible = _ver_fps()
	if not _fps_etiqueta.visible:
		return
	if not _medir_dibujo:
		_medir_dibujo = true
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_vuelta_max = maxf(_vuelta_max, delta)
	_fps_t += delta
	if _fps_t < 0.5:
		return
	var juego_fps := (_cuenta_frames - _fps_frames) / _fps_t
	_fps_frames = _cuenta_frames
	_fps_t = 0.0
	var t: Dictionary = nucleo.tiempos() if nucleo.has_method("tiempos") else {}
	var detalle := ""
	if not t.is_empty() and t.has("compartida"):
		if not t.compartida:
			detalle += " · imagen COPIADA a la CPU (%s)" % t.motivo
		elif _gpu_sin_textura:
			detalle += " · imagen COPIADA: Godot no aceptó la textura compartida"
		else:
			detalle += " · imagen compartida"
	if not t.is_empty():
		detalle += (" · núcleo (en su hilo) %.1f ms · espera %.1f ms" % [t.nucleo_ms, t.cambio_ms]) if _hilo \
			else (" · núcleo %.1f ms · cambio %.1f ms · total %.1f ms" % [t.nucleo_ms, t.cambio_ms, t.total_ms])
	_fps_etiqueta.text = "%d fps del juego · %d de pantalla%s" % [roundi(juego_fps), Engine.get_frames_per_second(), detalle]
	# Segunda línea: dónde se va cada vuelta de Plaii (lo que limita los fps «de pantalla»).
	var vp := get_viewport().get_viewport_rid()
	var modo_vs: String = {DisplayServer.VSYNC_ENABLED: "sí", DisplayServer.VSYNC_ADAPTIVE: "adaptativa",
		DisplayServer.VSYNC_DISABLED: "no", DisplayServer.VSYNC_MAILBOX: "mailbox"}.get(DisplayServer.window_get_vsync_mode(), "?")
	_fps_etiqueta.text += "\nmonitor %s Hz · V-Sync %s · vuelta máx %.1f ms · juego.gd %.1f ms (máx %.1f) · dibujo CPU %.1f ms · GPU %.1f ms · lógica Godot %.1f ms · %d llamadas de dibujo" % [
		str(roundi(DisplayServer.screen_get_refresh_rate())) if DisplayServer.screen_get_refresh_rate() > 0 else "?", modo_vs, _vuelta_max * 1000.0,
		_proceso_us / 1000.0, _proceso_max_us / 1000.0,
		RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu(),
		RenderingServer.viewport_get_measured_render_time_gpu(vp),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))]
	_vuelta_max = 0.0
	_proceso_max_us = 0


## La imagen de los núcleos 3D no pasa del tamaño de la ventana: con resolución interna ×4 u ×8 se
## reduce en la GPU (queda suavizada) y no se copian a la CPU megas que no se ven.
func _tamano_salida() -> void:
	if nucleo and nucleo.has_method("poner_tamano_salida"):
		var t := DisplayServer.window_get_size()
		# Si la imagen tiene que pasar por la CPU, no más de 1920×1080 (a pantalla completa en un
		# monitor grande eran 15–20 MB por frame).
		var tiempos: Dictionary = nucleo.tiempos() if nucleo.has_method("tiempos") else {}
		if not tiempos.get("compartida", true):
			var esc := minf(1.0, minf(1920.0 / t.x, 1080.0 / t.y))
			t = Vector2i(int(t.x * esc), int(t.y * esc))
		nucleo.poner_tamano_salida(maxi(t.x, 640), maxi(t.y, 480))


func _comprobar_negro(delta: float) -> void:
	if _negro_comprobado or not Nucleos3D.NUCLEOS.has(sistema_id):
		return
	_negro_t += delta
	if _negro_t < 12.0 or fmod(_negro_t, 1.0) > delta:
		return
	var img: Image = nucleo.imagen()
	if img == null or img.is_empty():
		return
	var claro := false
	for k in 64:
		var c := img.get_pixel(int(img.get_width() * ((k % 8) + 0.5) / 8.0), int(img.get_height() * ((k / 8) + 0.5) / 8.0))
		if c.v > 0.04:
			claro = true
			break
	if claro or _negro_t > 25.0:
		_negro_comprobado = true
		if not claro:
			var hay_externo := not Lanzador.elegir_comando(sistema_id).is_empty()
			_avisar("La imagen sigue en negro con el núcleo integrado." + (" Menú (Guía) → «Abrir con el emulador»." if hay_externo else " Mira Ajustes → Diagnóstico."))


## Perfil infantil: aviso a 5 minutos del final y, al acabarse, se guarda y se vuelve a Plaii.
var _infantil_t := 0.0
var _infantil_avisado := false


func _vigilar_tiempo(delta: float) -> void:
	var q := Infantil.quedan()
	if q < 0 or pausado:
		return
	_infantil_t += delta
	var resto := q - int(_infantil_t)
	if resto <= 300 and not _infantil_avisado:
		_infantil_avisado = true
		_avisar("Quedan 5 minutos de juego por hoy.")
	if resto <= 0:
		_avisar("Se acabó el tiempo de hoy: la partida queda guardada.")
		salir()


func _process(delta: float) -> void:
	if nucleo == null or saliendo:
		return
	_vigilar_tiempo(delta)
	if pausado and menu.visible and not is_instance_valid(_modal_mandos):
		_repetir_menu(delta)
	var t0 := Time.get_ticks_usec()
	if _hilo and not pausado:
		_recoger()
	_procesar(delta)
	if _hilo and _pedidos > 0 and not pausado and not saliendo:
		nucleo.pedir_frames(_pedidos)
		_pedidos = 0
	_proceso_us = Time.get_ticks_usec() - t0
	_proceso_max_us = maxi(_proceso_max_us, _proceso_us)


## Núcleo en su hilo: recoge la tanda pedida en la vuelta anterior (que se emuló mientras Godot
## dibujaba): imagen, sonido, logros y vídeo.
func _recoger() -> void:
	nucleo.esperar()
	_textura_gpu()
	if _con_logros():
		logros.cliente.frame()
	var audio: PackedVector2Array = nucleo.leer_audio()
	if grabadora:
		grabadora.audio(audio)
		_rec_acumulado += float(Grabadora.FPS) / maxf(nucleo.fps(), 1.0) * _ultima_tanda
		if _rec_acumulado >= 1.0:
			_rec_acumulado = fmod(_rec_acumulado, 1.0)
			grabadora.frame(nucleo.imagen_reducida(Grabadora.MAX_ANCHO, Grabadora.MAX_ALTO))
	_ultima_tanda = 0
	if salida and audio.size() > 0:
		if salida.can_push_buffer(audio.size()):
			salida.push_buffer(audio)
		else:
			var cabe := salida.get_frames_available()
			if cabe > 0:
				salida.push_buffer(audio.slice(0, cabe))


func _procesar(delta: float) -> void:
	if pausado:
		if _con_logros():
			logros.cliente.inactivo()
		return
	var por := _botones_jugadores()
	por[0] |= botones_extra | (tactiles.botones if tactiles else 0)
	var combo := false
	var captura := false
	for k in por.size():
		combo = combo or (bool(por[k] & (1 << SELECT)) and bool(por[k] & (1 << START)))
		captura = captura or bool(por[k] & (1 << Mandos.CAPTURA))
		por[k] &= ~(1 << Mandos.CAPTURA)   # no es un botón de la consola
		# Select + R1 también es Captura (en Windows el botón Compartir del mando de Xbox se lo queda
		# el sistema y no llega a Plaii).
		var sel_r := (1 << SELECT) | (1 << Mandos.R)
		if por[k] & sel_r == sel_r:
			captura = true
			por[k] &= ~sel_r
	# Captura: pulsar = foto; mantener (0,6 s) = empezar o parar la grabación de vídeo.
	if captura and not _captura_previa:
		_captura_t = 0.0
		_captura_larga = false
	elif captura:
		_captura_t += delta
		if _captura_t >= 0.6 and not _captura_larga:
			_captura_larga = true
			alternar_grabacion()
	elif _captura_previa and not _captura_larga:
		capturar()
	_captura_previa = captura
	if combo and not _combo_previo:
		_combo_previo = true
		pausar()
		return
	_combo_previo = combo
	_poner_jugadores(por)
	if _analogico:
		_ejes()
	if ds:
		var antes := ds.valida()
		ds.actualizar(pantalla.texture)
		if ds.valida() != antes:
			_preparar_segunda()
			_ajustar_pantalla()
	_comprobar_negro(delta)
	_pintar_fps(delta)
	if _tactil:
		_puntero(delta)
	if not is_equal_approx(marco.ratio, _proporcion()):
		marco.ratio = _proporcion()
		_ajustar_pantalla()
	# Avance rápido / rebobinar
	var modo := _modo_pedido()
	if modo != _modo_tiempo:
		_modo_tiempo = modo
		_indicador.text = {"": "", "rapido": "»»", "rebobinar": "««"}[modo]
	if modo == "rebobinar":
		_paso_atras()
		return
	if modo == "rapido":
		for i in VELOCIDAD_RAPIDA:
			_frame(i == 0)   # solo el primer frame suena (sin acelerar el tono)
		return
	var paso: float = 1.0 / nucleo.fps()
	if ritmo_por_audio and salida:
		# Ritmo por audio: frames mientras la cola tenga menos de OBJETIVO_AUDIO (máx. 4 por vuelta).
		var capacidad: int = int(nucleo.frecuencia_audio() * BUFER_AUDIO)
		var objetivo: int = int(nucleo.frecuencia_audio() * OBJETIVO_AUDIO)
		var hechos := 0
		# Con el núcleo en su hilo, el sonido de lo pedido llega a la vuelta siguiente: se cuenta ya.
		var por_frame: float = nucleo.frecuencia_audio() / maxf(nucleo.fps(), 1.0) if _hilo else 0.0
		while capacidad - salida.get_frames_available() + hechos * por_frame < objetivo and hechos < 4:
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


func _con_logros() -> bool:
	return logros != null and logros.hay_juego()


func _frame(con_sonido := true) -> void:
	if _hilo:
		_pedidos += 1
		_ultima_tanda += 1
		_cuenta_frames += 1
		return
	nucleo.ejecutar_frame()
	if _gpu:
		_textura_gpu()
	if _con_logros():
		logros.cliente.frame()
	_cuenta_frames += 1
	if _cuenta_frames % _cada == 0 and _rebobinar_permitido():
		_rebobinado.append(nucleo.guardar_estado())
		var maximo: int = maxi(int(SEGUNDOS_REBOBINAR * nucleo.fps() / _cada), 8)
		while _rebobinado.size() > maximo:
			_rebobinado.pop_front()
	var audio: PackedVector2Array = nucleo.leer_audio()
	if grabadora:
		grabadora.audio(audio)
		_rec_acumulado += float(Grabadora.FPS) / maxf(nucleo.fps(), 1.0)
		if _rec_acumulado >= 1.0:
			_rec_acumulado -= 1.0
			grabadora.frame(nucleo.imagen_reducida(Grabadora.MAX_ANCHO, Grabadora.MAX_ALTO) if nucleo.has_method("imagen_reducida") else nucleo.imagen())
	if not con_sonido:
		return
	if salida and audio.size() > 0:
		if salida.can_push_buffer(audio.size()):
			salida.push_buffer(audio)
		else:
			# Cola llena: se mete lo que quepa (mejor que cortar el sonido entero).
			var cabe := salida.get_frames_available()
			if cabe > 0:
				salida.push_buffer(audio.slice(0, cabe))


func _rebobinar_permitido() -> bool:
	# En PS2, GC, Wii y PSP cada estado pesa decenas de MB: sin rebobinado.
	if _analogico:
		return false
	return str(Config.obtener(["interfaz", "rebobinar"], "si")) == "si" and not (_con_logros() and Logros.hardcore())


## DS y 3DS: el dedo. Con ratón, donde esté y con el botón izquierdo; con mando, el stick derecho
## mueve el cursor y su clic toca.
func _puntero(delta: float) -> void:
	if ds and ds.valida():
		_puntero_ds(delta)
		return
	var r := pantalla.get_global_rect()
	if r.size.x <= 0:
		return
	var raton := get_viewport().get_mouse_position()
	var tocar := false
	var stick := Vector2.ZERO
	for d in Input.get_connected_joypads():
		var v := Vector2(Input.get_joy_axis(d, JOY_AXIS_RIGHT_X), Input.get_joy_axis(d, JOY_AXIS_RIGHT_Y))
		if v.length() > stick.length():
			stick = v
		tocar = tocar or Input.is_joy_button_pressed(d, JOY_BUTTON_RIGHT_STICK)
	if raton != _raton_previo or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_con_raton = true
	if stick.length() > 0.2 or tocar:
		_con_raton = false
	_raton_previo = raton
	if _con_raton:
		_cursor = ((raton - r.position) / r.size * 2.0 - Vector2.ONE).clamp(Vector2(-1, -1), Vector2(1, 1))
		tocar = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and r.has_point(raton)
	elif stick.length() > 0.2:
		_cursor = (_cursor + stick * delta * 1.4).clamp(Vector2(-1, -1), Vector2(1, 1))
	nucleo.poner_puntero(_cursor.x, _cursor.y, tocar)
	_cursor_visual.visible = not _con_raton
	_cursor_visual.position = r.position + (_cursor + Vector2.ONE) / 2.0 * r.size
	_cursor_visual.queue_redraw()


## Con las pantallas separadas: el ratón (o el dedo) cuenta solo sobre la pantalla de abajo,
## esté aquí o en la segunda pantalla; el stick mueve el cursor sin salirse de ella.
func _puntero_ds(delta: float) -> void:
	var raton := get_viewport().get_mouse_position()
	var tocar := false
	var stick := Vector2.ZERO
	for d in Input.get_connected_joypads():
		var v := Vector2(Input.get_joy_axis(d, JOY_AXIS_RIGHT_X), Input.get_joy_axis(d, JOY_AXIS_RIGHT_Y))
		if v.length() > stick.length():
			stick = v
		tocar = tocar or Input.is_joy_button_pressed(d, JOY_BUTTON_RIGHT_STICK)
	var lim := ds.limites()
	if raton != _raton_previo or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_con_raton = true
		_toque_ext = {}
	if stick.length() > 0.2 or tocar:
		_con_raton = false
		_toque_ext = {}
	_raton_previo = raton
	if not _toque_ext.is_empty():
		_cursor = _toque_ext.cursor
		tocar = _toque_ext.pulsado
	elif _con_raton:
		var c = ds.a_cursor(raton)
		if c != null:
			_cursor = c
		tocar = c != null and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	else:
		if not lim.has_point(_cursor):
			_cursor = lim.get_center()
		elif stick.length() > 0.2:
			_cursor += stick * delta * 1.4 * lim.size / 2.0
		_cursor = _cursor.clamp(lim.position, lim.end)
	nucleo.poner_puntero(_cursor.x, _cursor.y, tocar)
	var donde = ds.de_cursor(_cursor)
	_cursor_visual.visible = not _con_raton and donde != null
	if donde != null:
		_cursor_visual.position = donde
	_cursor_visual.queue_redraw()


## Para Ajustes → Diagnóstico: cómo fue la última partida integrada (render, frames, lo que dijo el núcleo).
static var ultimo_diagnostico := {}


func _guardar_diagnostico(error: String) -> void:
	if nucleo == null:
		return
	if logros and logros.hay_juego():
		logros.sin_memoria()   # refresca la línea de memoria
	ultimo_diagnostico = {"sistema": sistema_id, "juego": str(juego.get("nombre", "")), "error": error,
		"nucleo": str(nucleo.nombre_nucleo()) if nucleo.has_method("nombre_nucleo") else "",
		"render": str(nucleo.info_render()) if nucleo.has_method("info_render") else "",
		"registro": Array(nucleo.registro()) if nucleo.has_method("registro") else [],
		"logros": logros.diagnostico if logros else ""}


## Segunda pantalla: en DS/3DS, la pantalla del juego que le toca; en el resto, un menú rápido.
func _preparar_segunda() -> void:
	var sp := SegundaPantalla.instancia
	if sp == null:
		return
	if ds and ds.valida():
		if _menu_rapido:
			sp.quitar(_menu_rapido)
		if sp.activa():
			if ds.vista_externa == null or ds.externa != sp.pantalla_de_ds():
				sp.poner(ds.vista_para_segunda(sp.pantalla_de_ds()))
		elif ds.vista_externa:
			ds.sin_segunda()
		return
	if sp.activa() and _menu_rapido == null:
		_menu_rapido = MenuRapido.new(self)
		sp.poner(_menu_rapido)


func _soltar_segunda() -> void:
	var sp := SegundaPantalla.instancia
	if sp == null:
		return
	if ds and ds.vista_externa:
		sp.quitar(ds.vista_externa)
		ds.vista_externa.queue_free()
	if _menu_rapido:
		sp.quitar(_menu_rapido)
		_menu_rapido.queue_free()
		_menu_rapido = null


## PS2, GameCube, Wii, PSP: sticks y gatillos analógicos del mando que más se mueva.
func _ejes() -> void:
	var fuerza_max := [0.0, 0.0, 0.0, 0.0]
	var ejes := []
	for k in Jugadores.MAX:
		ejes.append([0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	for d in Jugadores.conectados():
		var jug := Jugadores.jugador_de(d)
		var izq := Vector2(Input.get_joy_axis(d, JOY_AXIS_LEFT_X), Input.get_joy_axis(d, JOY_AXIS_LEFT_Y))
		var der := Vector2(Input.get_joy_axis(d, JOY_AXIS_RIGHT_X), Input.get_joy_axis(d, JOY_AXIS_RIGHT_Y))
		var fuerza := izq.length() + der.length() + Input.get_joy_axis(d, JOY_AXIS_TRIGGER_LEFT) + Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT)
		# Con varios mandos en el mismo jugador, manda el que más se mueve.
		if fuerza > fuerza_max[jug]:
			fuerza_max[jug] = fuerza
			ejes[jug] = [izq.x, izq.y, der.x, der.y, Input.get_joy_axis(d, JOY_AXIS_TRIGGER_LEFT), Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT)]
	for jug in Jugadores.MAX:
		var e: Array = ejes[jug]
		# Zona muerta pequeña para que el personaje no se mueva solo.
		for k in 4:
			if absf(e[k]) < 0.12:
				e[k] = 0.0
		if jug == 0 and tactiles and tactiles.stick != Vector2.ZERO:
			e[0] = tactiles.stick.x
			e[1] = tactiles.stick.y
		if _tactil:   # 3DS: el stick derecho es el cursor de la pantalla táctil
			e[2] = 0.0
			e[3] = 0.0
		if jug == 0:
			nucleo.poner_ejes(e[0], e[1], e[2], e[3], e[4], e[5])
		elif nucleo.has_method("poner_ejes_jugador"):
			nucleo.poner_ejes_jugador(jug, e[0], e[1], e[2], e[3], e[4], e[5])


## Stick derecho: → avance rápido, ← rebobinar. Teclado: Tab / R.
## En los sistemas con sticks (PS2, GC, Wii, PSP) el stick derecho es del juego: solo teclado.
func _modo_pedido() -> String:
	var x := 0.0
	for d in ([] if _analogico or _tactil else Jugadores.conectados()):
		var v := Input.get_joy_axis(d, JOY_AXIS_RIGHT_X)
		if absf(v) > absf(x):
			x = v
	if x > 0.6 or Input.is_physical_key_pressed(KEY_TAB):
		return "rapido"
	if (x < -0.6 or Input.is_physical_key_pressed(KEY_R)) and _rebobinar_permitido():
		return "rebobinar"
	return ""


## Rebobinar: vuelve al estado anterior del búfer y muestra un frame (sin sonido).
func _paso_atras() -> void:
	if _rebobinado.is_empty():
		_indicador.text = "|««"
		return
	nucleo.cargar_estado(_rebobinado.pop_back())
	nucleo.ejecutar_frame()
	nucleo.leer_audio()


# ---------- Imagen ----------

func formato() -> String:
	var f := str(Config.obtener(["interfaz", "formato"], "original"))
	return f if f in FORMATOS else "original"


## Proporción de la imagen según el formato elegido.
func _proporcion() -> float:
	var tex: Texture2D = pantalla.texture if pantalla else null
	match formato():
		"4:3": return 4.0 / 3.0
		"16:9": return 16.0 / 9.0
		"pixel": return float(tex.get_width()) / tex.get_height() if tex and tex.get_height() > 0 else nucleo.proporcion()
		"estirar": return size.x / maxf(size.y, 1.0)
	return nucleo.proporcion()


func filtro() -> String:
	var f := str(Config.obtener(["interfaz", "filtro_imagen"], "nitido"))
	return f if f in FILTROS else "nitido"


func aplicar_imagen() -> void:
	var f := filtro()
	pantalla.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if f in ["suave", "tv", "crt", "pixel_suave"] else CanvasItem.TEXTURE_FILTER_NEAREST
	if f in ["tv", "lcd", "crt", "pixel_suave"]:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/%s.gdshader" % f)
		pantalla.material = m
	else:
		pantalla.material = null
	if ds:
		ds.poner_material(pantalla.material, pantalla.texture_filter)
	_ajustar_pantalla()


## Escala entera (píxeles todos iguales) o ajustada a la pantalla manteniendo la proporción.
func _ajustar_pantalla() -> void:
	if pantalla == null or marco == null:
		return
	if ds and ds.valida():
		marco.visible = false
		pantalla.visible = false
		ds.visible = true
		ds.colocar()
		return
	pantalla.visible = true
	if ds:
		ds.visible = false
	var tex: Texture2D = pantalla.texture
	if pantalla.material is ShaderMaterial and tex:
		pantalla.material.set_shader_parameter("tam_fuente", Vector2(tex.get_width(), tex.get_height()))
	var entera := str(Config.obtener(["interfaz", "escala_entera"], "no")) == "si"
	if not entera or tex == null or tex.get_height() == 0:
		if pantalla.get_parent() != marco:
			pantalla.reparent(marco)
		marco.visible = true
		return
	if pantalla.get_parent() != self:
		pantalla.reparent(self)
		move_child(pantalla, 1)
	var alto := float(tex.get_height())
	var ancho := alto * marco.ratio
	var escala := maxf(floorf(minf(size.x / ancho, size.y / alto)), 1.0)
	pantalla.size = Vector2(ancho, alto) * escala
	pantalla.position = (size - pantalla.size) / 2


## Botones de cada jugador (máscaras libretro). Cada mando suma a su jugador; el teclado, al 1.
func _botones_jugadores() -> Array:
	var por := []
	por.resize(Jugadores.MAX)
	por.fill(0)
	for dispositivo in Jugadores.conectados():
		if not _mapas.has(dispositivo):
			_mapas[dispositivo] = Mandos.mapa(sistema_id, Mandos.tipo_de(dispositivo))
		var mapa: Dictionary = _mapas[dispositivo]
		var m := 0
		for boton in mapa:
			var pulsado := false
			if boton == Mandos.GATILLO_IZQ:
				pulsado = Input.get_joy_axis(dispositivo, JOY_AXIS_TRIGGER_LEFT) > 0.5
			elif boton == Mandos.GATILLO_DER:
				pulsado = Input.get_joy_axis(dispositivo, JOY_AXIS_TRIGGER_RIGHT) > 0.5
			else:
				pulsado = Input.is_joy_button_pressed(dispositivo, boton)
			if pulsado:
				m |= 1 << mapa[boton]
		if not _analogico:   # en los sistemas con sticks, los sticks van como sticks (_ejes)
			var x := Input.get_joy_axis(dispositivo, JOY_AXIS_LEFT_X)
			var y := Input.get_joy_axis(dispositivo, JOY_AXIS_LEFT_Y)
			if x < -0.5: m |= 1 << IZQUIERDA
			if x > 0.5: m |= 1 << DERECHA
			if y < -0.5: m |= 1 << ARRIBA
			if y > 0.5: m |= 1 << ABAJO
		por[Jugadores.jugador_de(dispositivo)] |= m
	for tecla in TECLADO:
		if Input.is_physical_key_pressed(tecla):
			por[0] |= 1 << TECLADO[tecla]
	return por


## Todos los botones juntos (para lo que no distingue jugadores).
func _botones() -> int:
	var m := 0
	for x in _botones_jugadores():
		m |= x
	return m


## Manda a cada puerto del núcleo lo suyo. Lista vacía = soltar todo.
func _poner_jugadores(por: Array) -> void:
	if not nucleo.has_method("poner_botones_jugador"):
		var todo := 0
		for x in por:
			todo |= x
		nucleo.poner_botones(todo)
		return
	for jug in Jugadores.MAX:
		nucleo.poner_botones_jugador(jug, por[jug] if jug < por.size() else 0)


func _input(event: InputEvent) -> void:
	# Nada llega al menú de Plaii mientras se juega.
	get_viewport().set_input_as_handled()
	var abrir_menu: bool = (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE) \
			or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_GUIDE)
	if not pausado:
		if ds and ds.valida() and ((event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F9) \
				or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_LEFT_STICK)):
			ds.intercambiar()
			return
		if abrir_menu:
			pausar()
		elif (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F12) \
				or (not _analogico and not _tactil and event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_RIGHT_STICK):
			capturar()
		return
	if is_instance_valid(_modal_mandos):
		# El editor de botones recibe todo; Guía/Esc lo cierra (si no está esperando un botón).
		if abrir_menu and not _modal_mandos.escuchando:
			_modal_mandos.cerrar()
			return
		if not _modal_mandos.escuchando:
			for par in [["ui_up", Vector2i(0, -1)], ["ui_down", Vector2i(0, 1)], ["ui_left", Vector2i(-1, 0)], ["ui_right", Vector2i(1, 0)]]:
				if event.is_action_pressed(par[0]):
					_modal_mandos.mover(par[1])
					return
		_modal_mandos.entrada(event)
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
	if _hilo:
		_recoger()
		_pedidos = 0
	_poner_jugadores([])
	if reproductor:
		reproductor.stream_paused = true
	menu_nivel = "principal"
	menu_sel = 0
	menu.visible = true
	_pintar_menu()


func continuar() -> void:
	_confirma_sistema = ""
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
	# Progreso de los logros junto al estado, para que no se descuadren al cargarlo.
	if _con_logros():
		var p: PackedByteArray = logros.cliente.progreso()
		var fp := FileAccess.open(base + ".rap", FileAccess.WRITE)
		if fp:
			fp.store_buffer(p)
	return true


func cargar_estado(ranura: String) -> bool:
	var ruta := Integrado.dir_estados(sistema_id, juego).path_join("ranura_%s.state" % ranura)
	if not FileAccess.file_exists(ruta):
		return false
	if _con_logros() and Logros.hardcore():
		return false   # en hardcore, RetroAchievements no permite cargar estados
	var ok: bool = nucleo.cargar_estado(FileAccess.get_file_as_bytes(ruta))
	_rebobinado.clear()
	if ok and _con_logros():
		var rap := ruta.get_basename() + ".rap"
		logros.cliente.cargar_progreso(FileAccess.get_file_as_bytes(rap) if FileAccess.file_exists(rap) else PackedByteArray())
	return ok


## Captura de la imagen del juego (a su resolución original) para la Galería.
## Empieza o para la grabación de vídeo (pulsación larga de Captura, o el menú).
func alternar_grabacion() -> void:
	if grabadora:
		var g := grabadora
		grabadora = null
		_grabadora_cerrando = g
		_rec.visible = false
		_avisar("Guardando el vídeo…")
		g.terminar(func(ruta: String, ok: bool):
			_grabadora_cerrando = null
			if is_inside_tree():
				_avisar("Vídeo guardado en la Galería" if ok else "Vídeo guardado sin sonido en la Galería"))
		return
	var base := Integrado.guardar_captura(sistema_id, juego, null, true)
	var g2 := Grabadora.new()
	var err := g2.empezar(base, nucleo.imagen_reducida(Grabadora.MAX_ANCHO, Grabadora.MAX_ALTO) if nucleo.has_method("imagen_reducida") else nucleo.imagen(), int(nucleo.frecuencia_audio()))
	if err != "":
		_avisar(err)
		return
	grabadora = g2
	_rec_acumulado = 0.0
	_rec.visible = true
	_avisar("Grabando vídeo · mantén Captura otra vez para parar")


func capturar() -> void:
	var ruta := Integrado.guardar_captura(sistema_id, juego, nucleo.imagen())
	_avisar("Captura guardada en la Galería" if ruta != "" else "No se pudo guardar la captura")


func reiniciar() -> void:
	nucleo.reiniciar()
	_rebobinado.clear()
	if _con_logros():
		logros.cliente.reiniciar()


func salir(error := "") -> void:
	if saliendo:
		return
	saliendo = true
	restaurar_vsync()
	if _capturas_win:
		_capturas_win.revisar()
	if grabadora:
		var g := grabadora
		grabadora = null
		var app_ref := get_parent()
		g.terminar(func(_r: String, ok: bool):
			if is_instance_valid(app_ref) and app_ref.has_method("mostrar_estado"):
				app_ref.mostrar_estado("Vídeo guardado en la Galería" if ok else "Vídeo guardado sin sonido en la Galería"))
	_soltar_segunda()
	_guardar_diagnostico(error)
	if reproductor:
		reproductor.stop()
	if nucleo:
		if error == "":
			guardar_estado("auto")   # para retomar justo donde se dejó
		if logros:
			logros.terminar_juego()
		nucleo.descargar()           # guarda la SRAM
		nucleo = null
	terminado.emit(error)
	queue_free()


# ---------- Logros ----------

func al_juego_con_logros(info: Dictionary) -> void:
	if info.has("motivo"):
		_avisar(str(info.motivo))
		return
	if info.is_empty():
		return
	_avisar("RetroAchievements: %d de %d logros · %s" % [info.desbloqueados, info.total,
		"hardcore" if Logros.hardcore() else "modo normal"])
	# La memoria puede llegar al arrancar el juego: se mira a los 15 s.
	get_tree().create_timer(15.0).timeout.connect(func():
		if is_instance_valid(self) and logros and logros.hay_juego() and logros.sin_memoria():
			_avisar("RetroAchievements reconoce el juego, pero este núcleo no deja leer su memoria: los logros no saltarán. Mándame Ajustes → Diagnóstico."))


## Ventana «¡Logro desbloqueado!» arriba a la derecha, unos segundos.
func mostrar_logro(datos: Dictionary) -> void:
	if _popup and is_instance_valid(_popup):
		_popup.queue_free()
	_popup = PanelContainer.new()
	# Aviso propio: borde dorado que brilla, cuenta de logros y entrada desde la derecha.
	var estilo := Tema.caja(Tema.SUPERFICIE, 22, 18)
	estilo.border_color = Tema.FAVORITO
	estilo.set_border_width_all(4)
	estilo.shadow_color = Color(Tema.FAVORITO, 0.55)
	estilo.shadow_size = 18
	_popup.add_theme_stylebox_override("panel", estilo)
	_popup.custom_minimum_size.x = 470
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 14)
	_popup.add_child(fila)
	var insignia := TextureRect.new()
	insignia.custom_minimum_size = Vector2(64, 64)
	insignia.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	insignia.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var fondo_ins := PanelContainer.new()
	fondo_ins.add_theme_stylebox_override("panel", Tema.caja(Tema.FAVORITO, 12, 0))
	fondo_ins.add_child(Tema.icono("trofeo", 40, Color.WHITE))
	fondo_ins.add_child(insignia)
	fila.add_child(fondo_ins)
	if logros:
		logros.insignia(str(datos.get("insignia", "")), func(t): if is_instance_valid(insignia): insignia.texture = t)
	var col := VBoxContainer.new()
	var cab := Tema.etiqueta(14, Tema.ACENTO, true)
	cab.text = "¡Logro desbloqueado!" + ("  ·  %d puntos" % datos.puntos if int(datos.get("puntos", 0)) > 0 else "")
	if logros and logros.hay_juego():
		var info: Dictionary = logros.cliente.juego()
		if int(info.get("total", 0)) > 0:
			cab.text += "  ·  %d de %d" % [int(info.desbloqueados), int(info.total)]
	col.add_child(cab)
	var t := Tema.etiqueta(20, Tema.TEXTO, true)
	t.text = str(datos.get("titulo", ""))
	col.add_child(t)
	var d := Tema.etiqueta(14, Tema.TEXTO_SUAVE, true)
	d.text = str(datos.get("descripcion", ""))
	d.custom_minimum_size.x = 360
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(d)
	fila.add_child(col)
	add_child(_popup)
	_popup.reset_size()
	# Dentro de la imagen del juego (arriba a la derecha), para que salga en la captura.
	var area := pantalla.get_global_rect() if pantalla else Rect2(Vector2.ZERO, size)
	var x_final := maxf(16.0, area.end.x - maxf(_popup.size.x, 470) - 16)
	_popup.position = Vector2(size.x + 10, maxf(16.0, area.position.y + 16))
	if str(Config.obtener(["interfaz", "captura_logros"], "si")) == "si" and not str(datos.get("titulo", "")).begins_with("¡Juego"):
		get_tree().create_timer(1.1).timeout.connect(_captura_de_logro)
	var tw := create_tween()
	tw.tween_property(_popup, "position:x", x_final, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for k in 3:   # destello
		tw.tween_property(estilo, "shadow_size", 30, 0.25)
		tw.tween_property(estilo, "shadow_size", 12, 0.35)
	tw.tween_interval(2.6)
	tw.tween_property(_popup, "modulate:a", 0.0, 0.5)
	tw.tween_callback(_popup.queue_free)


## Captura automática al saltar un logro: lo que se ve en la imagen del juego, con el aviso dentro
## (sin bandas negras ni textos de Plaii).
func _captura_de_logro() -> void:
	if not is_inside_tree() or nucleo == null or menu.visible:
		return
	var a_antes := aviso.modulate.a
	aviso.modulate.a = 0.0
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	aviso.modulate.a = a_antes
	if img == null:
		return
	var v := get_viewport().get_visible_rect().size
	var r := pantalla.get_global_rect()
	var esc := Vector2(img.get_width(), img.get_height()) / v
	var px := Rect2i(Vector2i(r.position * esc), Vector2i(r.size * esc)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if px.size.x < 16 or px.size.y < 16:
		return
	var trozo := img.get_region(px)
	trozo.convert(Image.FORMAT_RGB8)
	Integrado.guardar_captura(sistema_id, juego, trozo)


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
	velo.color = Color(0.05, 0.06, 0.1, 0.62)
	velo.set_anchors_preset(PRESET_FULL_RECT)
	menu.add_child(velo)
	# Abajo: la cinta con las secciones; encima, el submenú de la sección abierta.
	var pila := VBoxContainer.new()
	pila.set_anchors_preset(PRESET_FULL_RECT)
	pila.offset_bottom = -22
	pila.offset_top = 22
	pila.alignment = BoxContainer.ALIGNMENT_END
	pila.add_theme_constant_override("separation", 14)
	pila.mouse_filter = MOUSE_FILTER_IGNORE
	menu.add_child(pila)
	_sub = PanelContainer.new()
	_sub.add_theme_stylebox_override("panel", Tema.caja(Color(Tema.FONDO, 0.97), 28, 26))
	_sub.size_flags_horizontal = SIZE_SHRINK_CENTER
	pila.add_child(_sub)
	var margen := MarginContainer.new()
	for lado in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 16)
	_sub.add_child(margen)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	margen.add_child(col)
	_menu_titulo = Tema.etiqueta(24, Tema.TEXTO, true)
	col.add_child(_menu_titulo)
	_scroll_menu = ScrollContainer.new()
	_scroll_menu.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll_menu.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	col.add_child(_scroll_menu)
	_menu_caja = VBoxContainer.new()
	_menu_caja.add_theme_constant_override("separation", 8)
	_scroll_menu.add_child(_menu_caja)
	var pie := Tema.etiqueta(14, Tema.TEXTO_SUAVE, true)
	pie.text = "A: elegir   ·   ◀▶: otra sección   ·   B: volver"
	col.add_child(pie)
	var cinta_panel := PanelContainer.new()
	cinta_panel.add_theme_stylebox_override("panel", Tema.caja(Color(Tema.FONDO, 0.97), 40, 22))
	cinta_panel.size_flags_horizontal = SIZE_SHRINK_CENTER
	pila.add_child(cinta_panel)
	var mc := MarginContainer.new()
	for lado in ["left", "right"]:
		mc.add_theme_constant_override("margin_" + lado, 12)
	for lado in ["top", "bottom"]:
		mc.add_theme_constant_override("margin_" + lado, 8)
	cinta_panel.add_child(mc)
	_cinta = HBoxContainer.new()
	_cinta.add_theme_constant_override("separation", 6)
	mc.add_child(_cinta)


func _pintar_cinta() -> void:
	for c in _cinta.get_children():
		_cinta.remove_child(c)
		c.queue_free()
	_cinta_items.clear()
	for i in _cinta_acciones.size():
		var a: Dictionary = _cinta_acciones[i]
		var p := PanelContainer.new()
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 2)
		v.mouse_filter = MOUSE_FILTER_IGNORE
		p.add_child(v)
		var ic := Tema.icono(str(a.icono), 30, Tema.TEXTO)
		ic.size_flags_horizontal = SIZE_SHRINK_CENTER
		v.add_child(ic)
		var l := Tema.etiqueta(13, Tema.TEXTO, true)
		l.text = str(a.get("corto", a.texto))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = MOUSE_FILTER_IGNORE
		v.add_child(l)
		p.custom_minimum_size = Vector2(96, 70)
		var k := i
		Tema.clicable(p, func():
			_cinta_sel = k
			menu_nivel = "principal"
			menu_sel = k
			_pintar_menu()
			_elegir_item())
		_cinta.add_child(p)
		_cinta_items.append(p)
	_marcar_cinta()


func _marcar_cinta() -> void:
	for i in _cinta_items.size():
		var activa: bool = i == _cinta_sel
		var a: Dictionary = _cinta_acciones[i]
		var color: Color = Tema.ACENTO
		if a.accion == "trofeos":
			color = Tema.FAVORITO
		elif a.accion in ["salir", "sistema"]:
			color = Color("#e5484d")
		var s := Tema.caja(color if activa else Color(0, 0, 0, 0), 20, 6 if activa else 0)
		_cinta_items[i].add_theme_stylebox_override("panel", s)
		var v: VBoxContainer = _cinta_items[i].get_child(0)
		var c: Color = Color.WHITE if activa else (Tema.TEXTO if a.activo else Tema.TEXTO_SUAVE)
		v.get_child(0).modulate = c
		(v.get_child(1) as Label).add_theme_color_override("font_color", c)
		_cinta_items[i].modulate.a = 1.0 if a.activo else 0.5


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
		# Cinta corta: lo parecido va agrupado; salir, reiniciar, reposo y apagado, en el último botón.
		var estados: Array = [
			{"texto": "Guardar estado", "accion": "guardar", "activo": true, "icono": "estrella"},
			{"texto": "Cargar estado" + (" (no en hardcore)" if _con_logros() and Logros.hardcore() else ""),
				"accion": "cargar", "activo": hay_estados and not (_con_logros() and Logros.hardcore()), "icono": "reloj"},
		]
		var capturas: Array = [
			{"texto": "Hacer captura", "accion": "captura", "activo": true, "icono": "camara"},
			{"texto": "Parar la grabación de vídeo" if grabadora else "Grabar vídeo", "accion": "grabar", "activo": true, "icono": "play"},
		]
		var emulador: Array = [
			{"texto": "Opciones del emulador", "accion": "opciones", "activo": not nucleo.opciones().is_empty(), "icono": "ajustes"},
		]
		if nucleo.discos() > 1:
			emulador.append({"texto": "Cambiar disco (%s)" % nucleo.nombre_disco(nucleo.disco_actual()), "accion": "discos", "activo": true, "icono": "disco"})
		# Si el núcleo da problemas (imagen negra…), abrir el mismo juego con el emulador instalado.
		var externo := Lanzador.elegir_comando(sistema_id)
		if not externo.is_empty() and Nucleos3D.NUCLEOS.has(sistema_id):
			emulador.append({"texto": "Abrir con %s (y usarlo siempre para %s)" % [str(externo.get("etiqueta", "el emulador")),
				Config.sistemas.get(sistema_id, {}).get("nombre", sistema_id)], "accion": "externo", "activo": true, "icono": "juegos"})
		# Un solo botón de salida, como en las consolas: salir del juego, reiniciarlo, reposo y apagado.
		var sistema: Array = [
			{"texto": "Salir del juego (vuelve a Plaii)", "accion": "salir", "activo": true, "icono": "inicio"},
			{"texto": "Reiniciar el juego", "accion": "reiniciar", "activo": true, "icono": "volver"},
			{"texto": "Modo reposo (se guarda donde vas)", "accion": "sistema_suspender", "activo": MenuEncendido.puede("suspender"), "icono": "luna"},
			{"texto": "Apagar el equipo" + ("  · A otra vez para confirmar" if _confirma_sistema == "apagar" else ""), "accion": "sistema_apagar", "activo": MenuEncendido.puede("apagar"), "icono": "apagar"},
			{"texto": "Reiniciar el equipo" + ("  · A otra vez para confirmar" if _confirma_sistema == "reiniciar" else ""), "accion": "sistema_reiniciar", "activo": MenuEncendido.puede("reiniciar"), "icono": "volver"},
			{"texto": "Cerrar Plaii", "accion": "sistema_cerrar", "activo": true, "icono": "apagar"},
		]
		_menu_acciones = [
			{"texto": "Continuar", "accion": "continuar", "activo": true, "icono": "play"},
			{"texto": "Estados  ›", "accion": "estados", "grupo": estados, "titulo": "Estados", "activo": true, "icono": "estrella"},
			{"texto": ("Captura y vídeo  ›  ● grabando" if grabadora else "Captura y vídeo  ›"), "accion": "capturas", "grupo": capturas,
				"titulo": "Captura y vídeo", "activo": true, "icono": "camara"},
			{"texto": "Imagen y formato  ›", "accion": "imagen", "activo": true, "icono": "lista"},
			{"texto": "Mandos  ›" + ((" (%d jugadores)" % Jugadores.cuantos()) if Jugadores.multijugador() else ""), "accion": "mandos",
				"titulo": "Mandos", "activo": true, "icono": "mando", "grupo": [
				{"texto": "Botones de %s (cambiar con el dibujo del mando)" % Mandos.NOMBRES_ESQUEMA.get(Mandos.ESQUEMA_DE.get(sistema_id, "snes"), sistema_id),
					"accion": "botones", "activo": true, "icono": "mando"},
				{"texto": "Jugadores y orden de los mandos", "accion": "jugadores", "activo": true, "icono": "usuario"},
			]},
			{"texto": "Emulador  ›", "accion": "emulador", "grupo": emulador, "titulo": "Emulador (%s)" % nucleo.nombre_nucleo(),
				"activo": true, "icono": "ajustes"},
			{"texto": "Salir y apagar  ›", "corto": "Salir", "accion": "sistema", "grupo": sistema, "titulo": "Salir y apagar", "activo": true, "icono": "apagar"},
		]
		if _con_logros():
			_menu_acciones.insert(2, {"texto": "Trofeos", "accion": "trofeos", "activo": true, "icono": "trofeo"})
		# Nombres cortos para la cinta.
		var cortos := {"continuar": "Continuar", "estados": "Estados", "capturas": "Capturas", "imagen": "Imagen", "mandos": "Mandos",
			"emulador": "Emulador", "reiniciar": "Reiniciar", "trofeos": "Trofeos"}
		for a in _menu_acciones:
			if not a.has("corto"):
				a["corto"] = cortos.get(a.accion, a.texto)
			if a.accion == "capturas" and grabadora:
				a["corto"] = "● Grabando"
	elif menu_nivel == "grupo":
		_menu_titulo.text = str(_grupo.get("titulo", ""))
		_menu_acciones = Array(_grupo.get("grupo", [])).duplicate()
	elif menu_nivel == "trofeos":
		_pintar_trofeos()
	elif menu_nivel == "discos":
		_menu_titulo.text = "Cambiar disco"
		for i in nucleo.discos():
			_menu_acciones.append({"texto": nucleo.nombre_disco(i) + ("  · en uso" if i == nucleo.disco_actual() else ""),
				"accion": "disco", "indice": i, "activo": true, "icono": "disco"})
	elif menu_nivel == "imagen":
		_menu_titulo.text = "Imagen y formato  (◀▶ cambia)"
		var res_i := _opcion_resolucion()
		_menu_acciones = [_accion_opcion(res_i, "Resolución interna")] if not res_i.is_empty() else []
		_menu_acciones += [
			{"texto": "Filtro: %s" % NOMBRES_FILTRO[filtro()], "accion": "filtro", "activo": true, "icono": "lista"},
			{"texto": "Formato: %s" % NOMBRES_FORMATO[formato()], "accion": "formato", "activo": true, "icono": "juegos"},
			{"texto": "Escala entera: %s" % ("sí" if str(Config.obtener(["interfaz", "escala_entera"], "no")) == "si" else "no"),
				"accion": "escala", "activo": true, "icono": "juegos"},
			{"texto": "Mostrar fps y tiempos: %s" % ("sí" if _ver_fps() else "no"), "accion": "fps", "activo": true, "icono": "reloj"},
			{"texto": "Sincronía vertical (V-Sync): ◀ %s ▶" % NOMBRES_VSYNC[vsync()], "accion": "vsync", "activo": true, "icono": "reloj"},
		]
		if ds and ds.valida():
			_menu_acciones.append({"texto": "Pantallas: %s" % PantallasDS.NOMBRES[PantallasDS.distribucion_elegida()],
				"accion": "pantallas_ds", "activo": true, "icono": "juegos"})
	elif menu_nivel == "opciones":
		_menu_titulo.text = "Opciones de %s  (◀▶ cambia)" % nucleo.nombre_nucleo()
		_menu_acciones.append({"texto": "Aplicar a: ◀ %s ▶" % ("solo este juego" if _ambito_juego else "toda la consola"),
			"accion": "ambito", "activo": true, "icono": "juegos"})
		for p in OpcionesEmulador.PESTANAS:
			for o in nucleo.opciones():
				if not OpcionesEmulador.oculta(o) and OpcionesEmulador.pestana(o) == p:
					_menu_acciones.append(_accion_opcion(o))
	if menu_nivel == "principal":
		_cinta_acciones = _menu_acciones.duplicate()
		_cinta_sel = clampi(menu_sel, 0, _cinta_acciones.size() - 1)
		_pintar_cinta()
		_menu_items = _cinta_items.duplicate()
		_sub.visible = false
		menu_sel = _cinta_sel
		_marcar_menu()
		return
	_sub.visible = true
	if menu_nivel == "trofeos":
		pass   # filas ya hechas en _pintar_trofeos
	elif menu_nivel in SUBMENUS_LISTA:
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
		# Las ranuras van en fila: el desplazable tiene que dejar sitio a las tarjetas (antes medía 0
		# y no se veía ninguna).
		var n_ranuras := RANURAS.size() + (1 if menu_nivel == "cargar" else 0)
		_scroll_menu.custom_minimum_size = Vector2(n_ranuras * 226, 236)
		_scroll_menu.scroll_vertical = 0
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
	if menu_nivel == "principal":
		_cinta_sel = menu_sel
		_marcar_cinta()
		return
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
	# Lista larga (opciones del emulador): el menú se desplaza para que se vea el elegido.
	if menu_nivel in SUBMENUS_LISTA:
		var alto_fila := 84 if menu_nivel == "trofeos" else 64
		var alto_max := 430
		_scroll_menu.custom_minimum_size = Vector2(760 if menu_nivel == "trofeos" else (620 if menu_nivel == "opciones" else 460), mini(maxi(_menu_items.size(), 1) * alto_fila, alto_max))
		var y := menu_sel * alto_fila
		if y < _scroll_menu.scroll_vertical:
			_scroll_menu.scroll_vertical = y
		elif y + alto_fila > _scroll_menu.scroll_vertical + alto_max:
			_scroll_menu.scroll_vertical = y + alto_fila - alto_max


func _clic_item(i: int) -> void:
	if i != menu_sel:
		menu_sel = i
		_marcar_menu()
	else:
		_elegir_item()


## Mantener la cruceta (o el stick, o las flechas) en el menú de pausa: tras una pausa corta, sigue
## avanzando solo. El mando no repite pulsaciones por sí mismo.
const REPETIR_TRAS := 0.35
const REPETIR_CADA := 0.08
var _rep_accion := ""
var _rep_t := 0.0


func _repetir_menu(delta: float) -> void:
	var held := ""
	for a in ["ui_up", "ui_down", "ui_left", "ui_right"]:
		if Input.is_action_pressed(a):
			held = a
			break
	if held != _rep_accion:
		_rep_accion = held
		_rep_t = 0.0
		return
	if held == "":
		return
	# ◀▶ cambia valores en «Imagen» y «Opciones»: ahí no se repite (pasaría de largo).
	if held in ["ui_left", "ui_right"] and menu_nivel in ["imagen", "opciones"]:
		return
	_rep_t += delta
	if _rep_t >= REPETIR_TRAS:
		_rep_t -= REPETIR_CADA
		var ev := InputEventAction.new()
		ev.action = held
		ev.pressed = true
		_entrada_menu(ev)


func _entrada_menu(event: InputEvent) -> void:
	var horizontal := menu_nivel == "principal" or menu_nivel not in SUBMENUS_LISTA
	if menu_nivel == "trofeos" and (event.is_action_pressed("seccion_anterior") or event.is_action_pressed("seccion_siguiente")):
		var i := FILTROS_TROFEOS.find(_filtro_trofeos)
		_filtro_trofeos = FILTROS_TROFEOS[wrapi(i + (1 if event.is_action_pressed("seccion_siguiente") else -1), 0, FILTROS_TROFEOS.size())]
		menu_sel = 0
		_pintar_menu()
		return
	if menu_nivel == "principal" and event.is_action_pressed("ui_up"):
		_elegir_item()
		return
	# En un submenú de lista, ◀▶ pasa a la sección de al lado de la cinta (y la abre si tiene submenú).
	var en_lista: bool = menu_nivel in ["grupo", "trofeos", "discos"]
	if en_lista and (event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right")):
		var nuevo := clampi(_cinta_sel + (1 if event.is_action_pressed("ui_right") else -1), 0, _cinta_acciones.size() - 1)
		menu_nivel = "principal"
		menu_sel = nuevo
		_pintar_menu()
		var a: Dictionary = _cinta_acciones[nuevo]
		if a.has("grupo") or a.accion == "trofeos":
			_elegir_item()
		return
	var con_valor: bool = menu_nivel in ["imagen", "opciones"] or (menu_nivel == "principal" and menu_sel < _menu_acciones.size() and _menu_acciones[menu_sel].accion == "opcion")
	if con_valor and (event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right")):
		_cambiar_valor(1 if event.is_action_pressed("ui_right") else -1)
		return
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
			menu_nivel = "principal"
			menu_sel = 0
			_pintar_menu()
			for i in _menu_acciones.size():
				if _menu_acciones[i].accion == _nivel_anterior:
					menu_sel = i
			_marcar_menu()


## La opción del núcleo que cambia la resolución interna (PS2, PSP, GameCube…), o {}.
const CLAVES_RESOLUCION := ["pcsx2_upscale_multiplier", "ppsspp_internal_resolution", "dolphin_efb_scale",
	"reicast_internal_resolution", "citra_resolution_factor", "melonds_opengl_resolution",
	"beetle_psx_hw_internal_resolution", "duckstation_GPU.ResolutionScale", "mupen64plus-43screensize",
	"parallel-n64-screensize", "cemu_resolution"]


func _opcion_resolucion() -> Dictionary:
	var ops: Array = nucleo.opciones()
	for clave in CLAVES_RESOLUCION:
		for o in ops:
			if o.clave == clave:
				return o
	for o in ops:
		var c := str(o.clave).to_lower()
		if ("resolution" in c or "upscale" in c or "render_scale" in c) and not "texture" in c and not "aspect" in c:
			return o
	return {}


var _ambito_juego := false   # opciones del emulador en la pausa: para toda la consola o solo este juego


func _accion_opcion(o: Dictionary, nombre := "") -> Dictionary:
	var etq := OpcionesEmulador.etiqueta_valor(o, str(o.actual))
	return {"texto": "%s: ◀ %s ▶" % [nombre if nombre != "" else OpcionesEmulador.nombre(o), etq], "accion": "opcion", "opcion": o,
		"activo": true, "icono": "galeria" if nombre != "" else "ajustes", "resolucion": nombre != ""}


## ◀▶ (o A) en «Imagen y formato» y en «Opciones del emulador».
func _cambiar_valor(paso: int) -> void:
	if menu_sel >= _menu_acciones.size():
		return
	var a: Dictionary = _menu_acciones[menu_sel]
	match a.accion:
		"filtro":
			Config.poner(["interfaz", "filtro_imagen"], FILTROS[wrapi(FILTROS.find(filtro()) + paso, 0, FILTROS.size())])
		"formato":
			Config.poner(["interfaz", "formato"], FORMATOS[wrapi(FORMATOS.find(formato()) + paso, 0, FORMATOS.size())])
		"pantallas_ds":
			var lista := PantallasDS.DISTRIBUCIONES
			Config.poner(["interfaz", "pantallas_ds"], lista[wrapi(lista.find(PantallasDS.distribucion_elegida()) + paso, 0, lista.size())])
		"escala":
			Config.poner(["interfaz", "escala_entera"], "no" if str(Config.obtener(["interfaz", "escala_entera"], "no")) == "si" else "si")
		"fps":
			Config.poner(["interfaz", "ver_fps"], "no" if _ver_fps() else "si")
		"vsync":
			Config.poner(["interfaz", "vsync"], VSYNCS[wrapi(VSYNCS.find(vsync()) + paso, 0, VSYNCS.size())])
			aplicar_vsync()
		"ambito":
			_ambito_juego = not _ambito_juego
		"opcion":
			var o: Dictionary = a.opcion
			var vals: Array = Array(o.valores)
			if vals.is_empty():
				return
			var nuevo: String = vals[wrapi(vals.find(o.actual) + paso, 0, vals.size())]
			nucleo.poner_opcion(o.clave, nuevo)
			OpcionesEmulador.poner(sistema_id, o.clave, nuevo, juego if _ambito_juego else {})
			if a.get("resolucion", false) or o.clave in CLAVES_RESOLUCION:
				_avisar("Resolución interna: %s. Si no cambia, «Reiniciar» (el juego se reinicia)." % nuevo)
	Config.guardar()
	aplicar_imagen()
	var sel := menu_sel
	_pintar_menu()
	menu_sel = sel
	_marcar_menu()


## Cambia de disco (juegos de varios CD) y avisa a RetroAchievements.
func cambiar_disco(indice: int) -> void:
	var ok: bool = nucleo.cambiar_disco(indice)
	if ok and _con_logros():
		logros.cliente.cambiar_disco(nucleo.ruta_disco(indice))
	continuar()
	_avisar(("Disco cambiado: %s" % nucleo.nombre_disco(indice)) if ok else "No se pudo cambiar de disco")


func _grupo_sistema_actualizado() -> Array:
	var g: Array = []
	for a in Array(_grupo.get("grupo", [])):
		var b: Dictionary = a.duplicate()
		var q: String = str(b.accion).trim_prefix("sistema_")
		if str(b.accion).begins_with("sistema_") and q in ["apagar", "reiniciar"]:
			b.texto = ("Apagar el equipo" if q == "apagar" else "Reiniciar el equipo") + ("  · A otra vez para confirmar" if _confirma_sistema == q else "")
		g.append(b)
	return g


## Trofeos del juego dentro de la pausa: resumen, los que están en camino arriba y la lista filtrada
## (LB/RB: por conseguir · conseguidos · todos).
func _pintar_trofeos() -> void:
	var info: Dictionary = logros.cliente.juego() if _con_logros() else {}
	var lista: Array = Array(logros.cliente.logros()) if _con_logros() else []
	_menu_titulo.text = "Trofeos · %d de %d · %s  (LB/RB)" % [int(info.get("desbloqueados", 0)), int(info.get("total", lista.size())), NOMBRES_FILTRO_TROFEOS[_filtro_trofeos]]
	var en_camino := lista.filter(func(l): return not l.desbloqueado and float(l.get("porcentaje", 0.0)) > 0.0)
	en_camino.sort_custom(func(a, b): return float(a.porcentaje) > float(b.porcentaje))
	var faltan := lista.filter(func(l): return not l.desbloqueado and float(l.get("porcentaje", 0.0)) <= 0.0)
	var hechos := lista.filter(func(l): return l.desbloqueado)
	hechos.sort_custom(func(a, b): return int(a.get("fecha", 0)) > int(b.get("fecha", 0)))
	var mostrar: Array
	match _filtro_trofeos:
		"por_conseguir": mostrar = en_camino + faltan
		"conseguidos": mostrar = hechos
		_: mostrar = en_camino + faltan + hechos
	if mostrar.is_empty():
		var vacio := Tema.etiqueta(17, Tema.TEXTO_SUAVE, true)
		vacio.text = "¡Los tienes todos!" if _filtro_trofeos == "por_conseguir" and not lista.is_empty() else "Nada que enseñar aquí."
		_menu_caja.add_child(vacio)
		_menu_acciones = [{"accion": "nada", "activo": false}]
		_menu_items = [vacio]
		return
	for l in mostrar:
		var fila := PanelContainer.new()
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		fila.add_child(h)
		var ins := TextureRect.new()
		ins.custom_minimum_size = Vector2(56, 56)
		ins.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ins.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ins.modulate = Color.WHITE if l.desbloqueado else Color(1, 1, 1, 0.7)
		h.add_child(ins)
		logros.insignia(str(l.get("insignia" if l.desbloqueado else "insignia_bloqueada", "")), func(t): if is_instance_valid(ins): ins.texture = t)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 0)
		h.add_child(col)
		var t := Tema.etiqueta(17, Tema.TEXTO, true)
		t.text = str(l.titulo)
		t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		t.clip_text = true
		col.add_child(t)
		var d := Tema.etiqueta(14, Tema.TEXTO_SUAVE)
		d.text = str(l.descripcion)
		d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		d.clip_text = true
		col.add_child(d)
		if str(l.get("progreso", "")) != "" and not l.desbloqueado:
			var barra := ProgressBar.new()
			barra.custom_minimum_size = Vector2(0, 8)
			barra.show_percentage = false
			barra.value = float(l.get("porcentaje", 0.0))
			col.add_child(barra)
		var der := Tema.etiqueta(14, Tema.FAVORITO if l.desbloqueado else Tema.TEXTO_SUAVE, true)
		der.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if l.desbloqueado:
			der.text = "%d pts\n%s" % [int(l.puntos), Time.get_date_string_from_unix_time(int(l.get("fecha", 0)))] if int(l.get("fecha", 0)) > 0 else "%d pts" % int(l.puntos)
		else:
			der.text = ("%s\n%d pts" % [str(l.progreso), int(l.puntos)]) if str(l.get("progreso", "")) != "" else "%d pts" % int(l.puntos)
		der.size_flags_vertical = SIZE_SHRINK_CENTER
		h.add_child(der)
		fila.custom_minimum_size = Vector2(740, 76)
		_menu_caja.add_child(fila)
		_menu_items.append(fila)
		_menu_acciones.append({"accion": "logro", "activo": true})


func _elegir_item() -> void:
	if menu_nivel == "trofeos" or menu_sel >= _menu_acciones.size() or not _menu_acciones[menu_sel].activo:
		return
	var a: Dictionary = _menu_acciones[menu_sel]
	if menu_nivel in ["principal", "grupo"]:
		if a.has("grupo"):
			_grupo = a
			_nivel_anterior = a.accion
			menu_nivel = "grupo"
			menu_sel = 0
			_pintar_menu()
			return
		match a.accion:
			"trofeos":
				_nivel_anterior = "trofeos"
				menu_nivel = "trofeos"
				menu_sel = 0
				_pintar_menu()
			"sistema_suspender":
				guardar_estado("auto")
				continuar()
				MenuEncendido.sistema(get_parent(), "suspender")
			"sistema_apagar", "sistema_reiniciar":
				var q: String = a.accion.trim_prefix("sistema_")
				if _confirma_sistema != q:
					_confirma_sistema = q
					var sel_antes := menu_sel
					_grupo["grupo"] = _grupo_sistema_actualizado()
					_pintar_menu()
					menu_sel = sel_antes
					_marcar_menu()
					return
				var app_ref := get_parent()
				salir()
				MenuEncendido.antes_de_apagar(app_ref)
				MenuEncendido.sistema(app_ref, q)
			"sistema_cerrar":
				var app_ref2 := get_parent()
				salir()
				MenuEncendido.antes_de_apagar(app_ref2)
				app_ref2.get_tree().quit()
			"continuar":
				continuar()
			"guardar", "cargar", "discos", "imagen", "opciones":
				if menu_nivel == "principal":
					_nivel_anterior = a.accion
				menu_nivel = a.accion
				menu_sel = nucleo.disco_actual() if a.accion == "discos" else 0
				_pintar_menu()
			"opcion", "ambito":
				_cambiar_valor(1)
			"captura":
				continuar()
				capturar()
			"grabar":
				continuar()
				alternar_grabacion()
			"externo":
				var app_ref := get_parent()
				var j := juego
				var s_id := sistema_id
				Nucleos3D.poner_modo(s_id, "externo")
				salir()
				if app_ref and app_ref.has_method("_jugar_externo"):
					app_ref._jugar_externo.call_deferred(s_id, j, "Desde ahora %s se abre con el emulador instalado (se cambia en Ajustes → Juego)." % Config.sistemas.get(s_id, {}).get("nombre", s_id))
			"botones":
				# El editor de botones de Ajustes, encima del juego y con su consola ya elegida.
				var c := ConfigMandos.new(get_parent())
				c.esquema_i = maxi(Mandos.ESQUEMAS.find(Mandos.ESQUEMA_DE.get(sistema_id, "snes")), 0)
				c.z_index = 30
				add_child(c)
				c._pintar()
				_modal_mandos = c
				c.tree_exited.connect(func():
					_modal_mandos = null
					_mapas.clear()      # los botones nuevos valen ya
					if is_inside_tree():
						_pintar_menu())
			"jugadores":
				var v := VentanaJugadores.new(null)
				add_child(v)
				v.cerrada.connect(_pintar_menu)
			"reiniciar":
				reiniciar()
				continuar()
				_avisar("Reiniciado")
			"salir":
				salir()
		return
	if menu_nivel == "discos":
		cambiar_disco(a.indice)
		return
	if menu_nivel in ["imagen", "opciones"]:
		_cambiar_valor(1)
		return
	if menu_nivel == "guardar":
		var ok := guardar_estado(a.ranura)
		continuar()
		_avisar("Estado guardado en la ranura %s" % a.ranura if ok else "No se pudo guardar el estado")
	else:
		var ok := cargar_estado(a.ranura)
		continuar()
		_avisar(("Estado cargado (%s)" % ("automático" if a.ranura == "auto" else "ranura " + a.ranura)) if ok else "No se pudo cargar el estado")
