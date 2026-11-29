class_name Reposo
extends Control
## Reposo de Plaii (stand-by): pantalla en negro con la hora, sin música y dibujando casi nada
## (1 imagen por segundo), para dejar la consola encendida sin gastar. Cualquier botón, tecla,
## clic o toque la despierta.

var app: Node
var _hora: Label
var _fps_antes := 0
var _bajo_antes := false


func _init(p_app: Node) -> void:
	app = p_app
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 100
	var negro := ColorRect.new()
	negro.color = Color.BLACK
	negro.set_anchors_preset(PRESET_FULL_RECT)
	add_child(negro)
	_hora = Tema.etiqueta(28, Color(1, 1, 1, 0.25), true)
	_hora.set_anchors_preset(PRESET_CENTER)
	_hora.position = Vector2(-40, -20)
	add_child(_hora)


func _ready() -> void:
	_fps_antes = Engine.max_fps
	_bajo_antes = OS.low_processor_usage_mode
	Engine.max_fps = 2
	OS.low_processor_usage_mode = true
	app.sonidos.actualizar_musica(true)   # como si se jugara: sin música
	_tic()
	var t := Timer.new()
	t.wait_time = 20.0
	t.autostart = true
	t.timeout.connect(_tic)
	add_child(t)


func _tic() -> void:
	_hora.text = Time.get_time_string_from_system().substr(0, 5)


func _input(event: InputEvent) -> void:
	var despierta: bool = (event is InputEventKey and event.pressed) or (event is InputEventJoypadButton and event.pressed) \
		or (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed) \
		or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.6)
	if despierta:
		get_viewport().set_input_as_handled()
		despertar()


func despertar() -> void:
	Engine.max_fps = _fps_antes
	OS.low_processor_usage_mode = _bajo_antes
	app.sonidos.actualizar_musica(false)
	queue_free()
