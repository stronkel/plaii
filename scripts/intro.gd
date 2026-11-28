class_name Intro
extends Control
## Intro de arranque: aparece «plaii» sin los puntos de las íes; los dos puntos (violeta y ámbar)
## caen, botan sobre su í y se asientan con un acorde (sonidos/intro.wav, mismos tiempos que
## herramientas/generar_musica.py). Cualquier botón la salta.

signal terminada

const BOTES := [0.55, 0.93, 1.19, 1.36, 1.46]   # golpes del punto violeta (s)
const RETRASO_AMBAR := 0.16
const FINAL := 1.75
const DURACION := 3.3
const GRAVEDAD := 2400.0
const TAM_LOGO := Vector2(440, 240)
## Centro de cada punto dentro del logo (viewBox 220×120 a ×2) y su radio.
const PUNTOS := [Vector2(340, 52), Vector2(396, 52)]
const RADIO := 19.0
const COLORES := [Color("#6d6af5"), Color("#ffb938")]

var _logo: TextureRect
var _hecho := false
var _t := -1.0
var _origen := Vector2.ZERO


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 40
	var fondo := ColorRect.new()
	fondo.color = Tema.FONDO
	fondo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(fondo)
	var puntos := Fondo.new()
	puntos.set_anchors_preset(PRESET_FULL_RECT)
	add_child(puntos)
	_logo = TextureRect.new()
	_logo.texture = load("res://iconos/logo_texto_claro.svg" if Tema.oscuro() else "res://iconos/logo_texto.svg")
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.size = TAM_LOGO
	_logo.pivot_offset = TAM_LOGO / 2
	add_child(_logo)
	var capa := Control.new()   # los puntos se dibujan encima del logo
	capa.set_anchors_preset(PRESET_FULL_RECT)
	capa.mouse_filter = MOUSE_FILTER_IGNORE
	capa.draw.connect(_dibujar_puntos.bind(capa))
	add_child(capa)
	set_meta("capa", capa)


func iniciar(sonidos: Sonidos) -> void:
	_origen = (get_viewport_rect().size - TAM_LOGO) / 2
	_logo.position = _origen
	_logo.modulate.a = 0.0
	create_tween().tween_property(_logo, "modulate:a", 1.0, 0.3)
	if sonidos:
		sonidos.tocar("intro")
	_t = 0.0


func _process(delta: float) -> void:
	if _t < 0.0 or _hecho:
		return
	var antes := _t
	_t += delta
	if antes < FINAL and _t >= FINAL:
		# Se asientan: pequeño salto del logo.
		var tw := create_tween()
		tw.tween_property(_logo, "scale", Vector2(1.05, 1.05), 0.12).set_ease(Tween.EASE_OUT)
		tw.tween_property(_logo, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _t >= DURACION:
		terminar()
	get_meta("capa").queue_redraw()


## Altura sobre su sitio (px, positiva hacia arriba) y aplastamiento del punto en el instante t.
static func vuelo(t: float) -> Vector2:
	if t < BOTES[0]:
		# Caída libre desde arriba: llega a su sitio en BOTES[0].
		return Vector2(0.5 * GRAVEDAD * (BOTES[0] - t) * (BOTES[0] + t), 0.0)
	for k in BOTES.size() - 1:
		if t < BOTES[k + 1]:
			var dur: float = BOTES[k + 1] - BOTES[k]
			var s: float = t - BOTES[k]
			var aplasta := maxf(0.0, 1.0 - s / 0.06) * (0.35 - k * 0.06)
			return Vector2(0.5 * GRAVEDAD * s * (dur - s), aplasta)
	var s2: float = t - BOTES[-1]
	return Vector2(0.0, maxf(0.0, 1.0 - s2 / 0.06) * 0.1)


func _dibujar_puntos(capa: Control) -> void:
	if _t < 0.0:
		return
	for i in 2:
		var t := _t - (RETRASO_AMBAR if i == 1 else 0.0)
		if t < 0.0:
			continue
		var v := vuelo(t)
		var centro: Vector2 = _origen + PUNTOS[i] - Vector2(0, v.x)
		var esc := Vector2(1.0 + v.y, 1.0 - v.y)
		capa.draw_set_transform(centro + Vector2(0, RADIO * v.y), 0.0, esc)
		capa.draw_circle(Vector2.ZERO, RADIO, COLORES[i])
	capa.draw_set_transform(Vector2.ZERO)


func terminar() -> void:
	if _hecho:
		return
	_hecho = true
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.4)
	t.tween_callback(func():
		terminada.emit()
		queue_free())


func _input(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	if (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton) and event.is_pressed():
		terminar()
