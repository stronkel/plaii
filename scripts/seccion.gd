class_name Seccion
extends Control
## Base de las secciones de la barra inferior. La App le pasa la entrada y la navegación.

var app: Node


func _init(p_app: Node) -> void:
	app = p_app
	set_anchors_preset(PRESET_FULL_RECT)
	size_flags_vertical = SIZE_EXPAND_FILL


## Se llama cada vez que la sección pasa a verse.
func al_mostrar() -> void:
	pass


## Movimiento con cruceta/stick (ya con repetición). d = (-1|0|1, -1|0|1).
func mover(_d: Vector2i) -> void:
	pass


## Rueda del ratón: por defecto, como arriba/abajo.
func rueda(paso: int) -> void:
	mover(Vector2i(0, paso))


## Botones. Devuelve true si la sección ha usado el evento.
func entrada(_event: InputEvent) -> bool:
	return false


## true mientras la sección necesita toda la entrada (p. ej. escribiendo texto).
func ocupado() -> bool:
	return false


## Pistas de botones: [[botón, texto], ...]. «A» va a la derecha; el resto, a la izquierda.
func ayuda() -> Array:
	return []


## Texto de la píldora superior (normalmente, el elemento seleccionado).
func titulo() -> String:
	return ""
