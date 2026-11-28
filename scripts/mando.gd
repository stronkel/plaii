class_name Mando
extends RefCounted
## Acciones de entrada de Plaii, con mando y teclado.
##
## | Mando              | Teclado          | Acción                                   |
## | A                  | Intro            | ui_accept                                |
## | B                  | Esc              | ui_cancel                                |
## | Cruceta / stick    | Flechas          | ui_up / ui_down / ui_left / ui_right     |
## | X                  | V                | accion_x (Juegos/Inicio: favorito; Ajustes: pegar) |
## | Y                  | I                | accion_y (Juegos/Inicio: ficha; Ajustes: borrar) |
## | View / Select      | F5               | reescanear → en Juegos, cambia de vista (lista/cuadrícula) |
## | LB / RB            | Q / E            | seccion_anterior / seccion_siguiente     |
## | LT / RT            | Z / C            | sistema_anterior / sistema_siguiente (atajo en Juegos) |
## | Start / Menú       | F                | filtro (Juegos: todos / favoritos / jugados / sin jugar) |


static func configurar() -> void:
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
	_boton("accion_x", JOY_BUTTON_X, KEY_V)
	_boton("accion_y", JOY_BUTTON_Y, KEY_I)
	_boton("reescanear", JOY_BUTTON_BACK, KEY_F5)
	_boton("seccion_anterior", JOY_BUTTON_LEFT_SHOULDER, KEY_Q)
	_boton("seccion_siguiente", JOY_BUTTON_RIGHT_SHOULDER, KEY_E)
	_boton("filtro", JOY_BUTTON_START, KEY_F)
	_eje("sistema_anterior", JOY_AXIS_TRIGGER_LEFT, 1.0, KEY_Z)
	_eje("sistema_siguiente", JOY_AXIS_TRIGGER_RIGHT, 1.0, KEY_C)


static func _asegurar_accion(accion: String) -> void:
	if not InputMap.has_action(accion):
		InputMap.add_action(accion, 0.5)


static func _tecla(accion: String, tecla: Key) -> void:
	if tecla == KEY_NONE:
		return
	var k := InputEventKey.new()
	k.keycode = tecla
	if not InputMap.action_has_event(accion, k):
		InputMap.action_add_event(accion, k)


static func _boton(accion: String, boton: JoyButton, tecla: Key = KEY_NONE) -> void:
	_asegurar_accion(accion)
	var ev := InputEventJoypadButton.new()
	ev.button_index = boton
	if not InputMap.action_has_event(accion, ev):
		InputMap.action_add_event(accion, ev)
	_tecla(accion, tecla)


static func _eje(accion: String, eje: JoyAxis, valor: float, tecla: Key = KEY_NONE) -> void:
	_asegurar_accion(accion)
	var ev := InputEventJoypadMotion.new()
	ev.axis = eje
	ev.axis_value = valor
	if not InputMap.action_has_event(accion, ev):
		InputMap.action_add_event(accion, ev)
	_tecla(accion, tecla)
