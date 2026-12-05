# Prueba: el apartado Pegatinas del editor. Pone dos pegatinas, las mueve, gira, escala y voltea.
# Guarda user://editor_pegatinas_<n>.png
extends Node

func _ready() -> void:
	OS.low_processor_usage_mode = false
	get_window().size = Vector2i(1280, 800)
	Mando.configurar()
	Tema.aplicar("claro")
	var f := "user://piips/prueba_pegatinas.json"
	if FileAccess.file_exists(f):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	var ed := PiipEditor.new()
	ed.ruta = f
	ed.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(ed)
	await get_tree().create_timer(2.5).timeout
	for i in 3:
		_pulsar("seccion_siguiente")
		await get_tree().create_timer(0.1).timeout
	# Estrella (primera de «Añadir»): A, la baja a la mejilla derecha, la gira y la agranda.
	_pulsar("ui_accept")
	await get_tree().create_timer(0.6).timeout
	await _mantener("ui_right", 0.5)
	await _mantener("ui_down", 0.8)
	await _mantener("seccion_siguiente", 0.25)
	await _mantener("sistema_siguiente", 0.4)
	await get_tree().create_timer(0.4).timeout
	await _foto(0)
	_pulsar("ui_accept")
	await get_tree().create_timer(0.4).timeout
	# Nota musical (7.ª): a la izquierda y volteada.
	for a in ["ui_down", "ui_right", "ui_right"]:
		_pulsar(a)
		await get_tree().create_timer(0.12).timeout
	_pulsar("ui_accept")
	await get_tree().create_timer(0.5).timeout
	await _mantener("ui_left", 0.7)
	_pulsar("accion_y")
	await get_tree().create_timer(0.3).timeout
	await _mantener("ui_up", 0.15)
	_pulsar("ui_accept")
	await get_tree().create_timer(0.8).timeout
	await _foto(1)
	ed.guardar()
	print(FileAccess.get_file_as_string(f).substr(0, 4000).split("pegatinas")[1].substr(0, 400))
	get_tree().quit()


func _mantener(accion: String, t: float) -> void:
	Input.action_press(accion)
	await get_tree().create_timer(t).timeout
	Input.action_release(accion)


func _pulsar(accion: String) -> void:
	for p in [true, false]:
		var ev := InputEventAction.new()
		ev.action = accion
		ev.pressed = p
		Input.parse_input_event(ev)


func _foto(n: int) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://editor_pegatinas_%d.png" % n)
