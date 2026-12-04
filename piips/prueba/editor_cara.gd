# Prueba: el apartado Cara del editor, eligiendo algunos rasgos. Guarda user://editor_cara_<n>.png
extends Node

func _ready() -> void:
	OS.low_processor_usage_mode = false
	get_window().size = Vector2i(1280, 800)
	Mando.configurar()
	Tema.aplicar("claro")
	var ed := PiipEditor.new()
	ed.ruta = "user://piips/prueba_cara.json"
	ed.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(ed)
	await get_tree().create_timer(2.5).timeout
	_pulsar("seccion_siguiente"); _pulsar("seccion_siguiente")
	await get_tree().create_timer(0.3).timeout
	# Ojos «almendra» (fila 2, col 3), color verde, cejas gruesas, boca dientes.
	for a in ["ui_down", "ui_right", "ui_right", "ui_accept", "ui_down", "ui_down", "ui_down", "ui_left", "ui_accept",
			"ui_down", "ui_right", "ui_accept"]:
		_pulsar(a)
		await get_tree().create_timer(0.15).timeout
	_pulsar_tecla(KEY_R)
	await get_tree().create_timer(1.2).timeout
	await _foto(0)
	for a in ["ui_down", "ui_down", "ui_down", "ui_right", "ui_accept", "ui_down", "ui_down", "ui_down", "ui_accept"]:
		_pulsar(a)
		await get_tree().create_timer(0.15).timeout
	await get_tree().create_timer(0.8).timeout
	await _foto(1)
	get_tree().quit()


func _pulsar(accion: String) -> void:
	for p in [true, false]:
		var ev := InputEventAction.new()
		ev.action = accion
		ev.pressed = p
		Input.parse_input_event(ev)


func _pulsar_tecla(k: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.pressed = true
	Input.parse_input_event(ev)


func _foto(n: int) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://editor_cara_%d.png" % n)
