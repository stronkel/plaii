# Prueba: abre el editor, recorre apartados con acciones simuladas y guarda capturas en user://editor_<n>.png
extends Node

func _ready() -> void:
	OS.low_processor_usage_mode = false
	get_window().size = Vector2i(1280, 800)
	Mando.configurar()
	Tema.aplicar("claro")
	var ed := PiipEditor.new()
	ed.ruta = "user://piips/prueba_editor.json"
	ed.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(ed)
	await get_tree().create_timer(2.5).timeout
	await _foto(0)
	var pasos := [["seccion_siguiente", 3], ["ui_right", 2], ["ui_accept", 1], ["seccion_siguiente", 1], ["ui_down", 1], ["ui_right", 1], ["ui_accept", 1]]
	for p in pasos:
		for i in p[1]:
			_pulsar(p[0])
			await get_tree().create_timer(0.3).timeout
	await get_tree().create_timer(1.0).timeout
	await _foto(1)
	for i in 3:
		_pulsar("seccion_siguiente")
	await get_tree().create_timer(0.2).timeout
	for i in 5: _pulsar("ui_down")
	_pulsar("ui_accept")
	await get_tree().create_timer(1.5).timeout
	await _foto(2)
	_pulsar("accion_x")
	await get_tree().create_timer(2.5).timeout
	for i in 4: _pulsar("seccion_anterior")
	await get_tree().create_timer(0.3).timeout
	await _foto(3)
	get_tree().quit()


func _pulsar(accion: String) -> void:
	var ev := InputEventAction.new()
	ev.action = accion
	ev.pressed = true
	Input.parse_input_event(ev)
	var ev2 := InputEventAction.new()
	ev2.action = accion
	ev2.pressed = false
	Input.parse_input_event(ev2)


func _foto(n: int) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://editor_%d.png" % n)
