class_name VisorImagenes
extends Control
## Visor a pantalla completa de una lista de imágenes (carátula a tamaño real y capturas del juego).
## ◀▶ pasa · B cierra.

var app: Node
var rutas: Array
var indice := 0
var titulo_base := ""
var _img: TextureRect
var _pie: Label


func _init(p_app: Node, p_rutas: Array, p_titulo: String, p_indice := 0) -> void:
	app = p_app
	rutas = p_rutas
	titulo_base = p_titulo
	indice = p_indice
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 22
	var fondo := ColorRect.new()
	fondo.color = Color(0, 0, 0, 0.92)
	fondo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(fondo)
	_img = TextureRect.new()
	_img.set_anchors_preset(PRESET_FULL_RECT)
	_img.offset_left = 40
	_img.offset_right = -40
	_img.offset_top = 80
	_img.offset_bottom = -90
	_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(_img)
	_pie = Tema.etiqueta(16, Color.WHITE, true)
	_pie.set_anchors_preset(PRESET_BOTTOM_WIDE)
	_pie.offset_top = -86
	_pie.offset_bottom = -64
	_pie.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_pie)
	Tema.clicable(fondo, cerrar)


func _ready() -> void:
	_mostrar()


func _mostrar() -> void:
	if rutas.is_empty():
		return
	indice = wrapi(indice, 0, rutas.size())
	var img := Image.load_from_file(rutas[indice])
	_img.texture = ImageTexture.create_from_image(img) if img else null
	_pie.text = "%s · %d de %d" % [rutas[indice].get_file(), indice + 1, rutas.size()] if rutas.size() > 1 else ""


func titulo() -> String:
	return titulo_base


func ayuda() -> Array:
	return [["B", "Cerrar"], ["◀▶", "Pasar"]] if rutas.size() > 1 else [["B", "Cerrar"]]


func ocupado() -> bool:
	return false


func rueda(paso: int) -> void:
	mover(Vector2i(paso, 0))


func mover(d: Vector2i) -> void:
	if d.x != 0:
		indice += d.x
		_mostrar()


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
		cerrar()


func cerrar() -> void:
	app.cerrar_modal(self)
	queue_free()
