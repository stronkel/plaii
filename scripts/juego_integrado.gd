class_name JuegoIntegrado
extends Control
## Pantalla de juego con un núcleo libretro dentro de Plaii (experimental).
## Imagen escalada sin suavizado, sonido por AudioStreamGenerator, mando y teclado.
## Select + Start, Esc o el botón Guía vuelven a Plaii (la partida se guarda al salir).

signal terminado(error: String)

# Botones libretro (RETRO_DEVICE_ID_JOYPAD_*)
const B := 0
const SELECT := 2
const START := 3
const ARRIBA := 4
const ABAJO := 5
const IZQUIERDA := 6
const DERECHA := 7
const A := 8
const L := 10
const R := 11

const MANDO := {
	JOY_BUTTON_A: A, JOY_BUTTON_B: B, JOY_BUTTON_X: B, JOY_BUTTON_Y: A,
	JOY_BUTTON_LEFT_SHOULDER: L, JOY_BUTTON_RIGHT_SHOULDER: R,
	JOY_BUTTON_BACK: SELECT, JOY_BUTTON_START: START,
	JOY_BUTTON_DPAD_UP: ARRIBA, JOY_BUTTON_DPAD_DOWN: ABAJO,
	JOY_BUTTON_DPAD_LEFT: IZQUIERDA, JOY_BUTTON_DPAD_RIGHT: DERECHA,
}
const TECLADO := {
	KEY_X: A, KEY_Z: B, KEY_A: L, KEY_S: R, KEY_ENTER: START, KEY_BACKSPACE: SELECT,
	KEY_UP: ARRIBA, KEY_DOWN: ABAJO, KEY_LEFT: IZQUIERDA, KEY_RIGHT: DERECHA,
}
const GUARDAR_CADA := 30.0

var nucleo   # NucleoLibretro (por ClassDB: la extensión puede no estar)
var pantalla: TextureRect
var aviso: Label
var reproductor: AudioStreamPlayer
var salida: AudioStreamGeneratorPlayback
var acumulado := 0.0
var desde_guardado := 0.0
var botones_extra := 0          # para pruebas: botones forzados desde fuera
var saliendo := false


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 20
	var fondo := ColorRect.new()
	fondo.color = Color.BLACK
	fondo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(fondo)
	pantalla = TextureRect.new()
	pantalla.set_anchors_preset(PRESET_FULL_RECT)
	pantalla.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pantalla.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pantalla.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(pantalla)
	aviso = Tema.etiqueta(18, Color(1, 1, 1, 0.85), true)
	aviso.add_theme_constant_override("outline_size", 6)
	aviso.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	aviso.position = Vector2(24, 20)
	add_child(aviso)


## Devuelve "" si arranca, o el texto del error.
func iniciar(sistema_id: String, juego: Dictionary) -> String:
	nucleo = ClassDB.instantiate("NucleoLibretro")
	if nucleo == null:
		return "Esta versión de Plaii no trae la emulación integrada."
	var ruta_nucleo := Integrado.ruta_nucleo(sistema_id)
	if not nucleo.cargar_nucleo(ruta_nucleo):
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

	var gen := AudioStreamGenerator.new()
	gen.mix_rate = nucleo.frecuencia_audio()
	gen.buffer_length = 0.12
	reproductor = AudioStreamPlayer.new()
	reproductor.stream = gen
	add_child(reproductor)
	reproductor.play()
	salida = reproductor.get_stream_playback()

	aviso.text = "Select + Start o Esc: volver a Plaii"
	var t := create_tween()
	t.tween_interval(3.0)
	t.tween_property(aviso, "modulate:a", 0.0, 0.6)
	return ""


func _process(delta: float) -> void:
	if nucleo == null or saliendo:
		return
	var mascara := _botones() | botones_extra
	if mascara & (1 << SELECT) and mascara & (1 << START):
		salir()
		return
	nucleo.poner_botones(mascara)
	# Ritmo del núcleo (≈59,7 fps en GBA): hasta 3 frames por vuelta para no quedarse atrás.
	acumulado = minf(acumulado + delta, 3.0 / nucleo.fps())
	while acumulado >= 1.0 / nucleo.fps():
		acumulado -= 1.0 / nucleo.fps()
		nucleo.ejecutar_frame()
	var audio: PackedVector2Array = nucleo.leer_audio()
	if salida and audio.size() > 0 and salida.can_push_buffer(audio.size()):
		salida.push_buffer(audio)
	desde_guardado += delta
	if desde_guardado >= GUARDAR_CADA:
		desde_guardado = 0.0
		nucleo.guardar_sram()


func _botones() -> int:
	var m := 0
	for dispositivo in Input.get_connected_joypads():
		for boton in MANDO:
			if Input.is_joy_button_pressed(dispositivo, boton):
				m |= 1 << MANDO[boton]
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
	if (event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE) \
			or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_GUIDE):
		salir()


func salir(error := "") -> void:
	if saliendo:
		return
	saliendo = true
	if reproductor:
		reproductor.stop()
	if nucleo:
		nucleo.descargar()   # guarda la SRAM
		nucleo = null
	terminado.emit(error)
	queue_free()
