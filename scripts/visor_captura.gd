class_name VisorCaptura
extends Control
## Captura a pantalla completa. ◀▶ anterior / siguiente · Y (dos veces) borra · B cierra.

var app: Node
var galeria: SeccionGaleria
var _img: TextureRect
var _pie: Label
var _confirmar_borrado := false


func _init(p_app: Node, p_galeria: SeccionGaleria) -> void:
	app = p_app
	galeria = p_galeria
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 15
	var fondo := ColorRect.new()
	fondo.color = Color(0.05, 0.06, 0.09, 0.96)
	fondo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(fondo)
	_img = TextureRect.new()
	_img.set_anchors_preset(PRESET_FULL_RECT)
	_img.offset_top = 90
	_img.offset_bottom = -110
	_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_img.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_img)
	_pie = Tema.etiqueta(18, Color.WHITE, true)
	_pie.set_anchors_preset(PRESET_BOTTOM_WIDE)
	_pie.offset_top = -100
	_pie.offset_bottom = -76
	_pie.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_pie)
	Tema.clicable(fondo, cerrar)


func _ready() -> void:
	_mostrar()


func _mostrar() -> void:
	var c: Dictionary = galeria.capturas[galeria.seleccion]
	var img := Image.load_from_file(c.ruta)
	_img.texture = ImageTexture.create_from_image(img) if img else null
	_pie.text = "%s  ·  %d de %d" % [c.juego, galeria.seleccion + 1, galeria.capturas.size()]
	_confirmar_borrado = false
	app.actualizar_ayuda()


func titulo() -> String:
	return "Galería"


func ayuda() -> Array:
	return [["B", "Cerrar"], ["Y", "¿Seguro? Pulsa Y otra vez" if _confirmar_borrado else "Borrar"]]


func ocupado() -> bool:
	return false


func rueda(paso: int) -> void:
	mover(Vector2i(paso, 0))


func mover(d: Vector2i) -> void:
	var paso := d.x if d.x != 0 else d.y
	if paso == 0 or galeria.capturas.is_empty():
		return
	galeria.seleccion = wrapi(galeria.seleccion + paso, 0, galeria.capturas.size())
	galeria._marcar()
	_mostrar()


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
		cerrar()
	elif event.is_action_pressed("accion_y"):
		if not _confirmar_borrado:
			_confirmar_borrado = true
			app.actualizar_ayuda()
		else:
			galeria.borrar(galeria.seleccion)
			app.mostrar_estado("Captura borrada.")
			if galeria.capturas.is_empty():
				cerrar()
			else:
				galeria.seleccion = mini(galeria.seleccion, galeria.capturas.size() - 1)
				_mostrar()


func cerrar() -> void:
	app.cerrar_modal(self)
	queue_free()
