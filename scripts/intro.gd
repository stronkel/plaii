class_name Intro
extends Control
## Intro de arranque: el logo de Plaii aparece con un acorde y se funde. Cualquier botón la salta.

signal terminada

var _logo: TextureRect
var _hecho := false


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
	_logo.texture = load("res://iconos/logo.svg")
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.custom_minimum_size = Vector2(440, 240)
	_logo.size = Vector2(440, 240)
	_logo.pivot_offset = _logo.size / 2
	add_child(_logo)


func iniciar(sonidos: Sonidos) -> void:
	_logo.position = (get_viewport_rect().size - _logo.size) / 2
	_logo.modulate.a = 0.0
	_logo.scale = Vector2(0.7, 0.7)
	if sonidos:
		sonidos.tocar("intro")
	var t := create_tween()
	t.tween_property(_logo, "modulate:a", 1.0, 0.5)
	t.parallel().tween_property(_logo, "scale", Vector2.ONE, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(1.3)
	t.tween_callback(terminar)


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
