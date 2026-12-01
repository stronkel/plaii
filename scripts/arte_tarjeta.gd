class_name ArteTarjeta
extends RefCounted
## Pone una imagen en un hueco sin deformarla ni recortarla mal: si la imagen tiene más o menos la
## forma del hueco, lo llena; si no (una caja alta en una tarjeta ancha, un héroe muy apaisado en una
## cuadrada…), se pone entera, centrada, sobre ella misma ampliada, desenfocada y oscurecida.
## Así cualquier arte (libretro, iiDB, tuyo) queda bien en cualquier tarjeta y en cualquier pantalla.

const TOLERANCIA := 0.30   # diferencia de proporción que aún se rellena recortando

static var _material_desenfoque: ShaderMaterial


## Vacía `dentro` y le pone la imagen. `dentro` debe recortar a sus hijos (clip_children).
static func poner(dentro: Control, tex: Texture2D, proporcion_hueco: float) -> void:
	for c in dentro.get_children():
		if c.has_meta("arte_tarjeta"):
			dentro.remove_child(c)
			c.queue_free()
	if tex == null:
		return
	var prop := float(tex.get_width()) / maxf(1.0, float(tex.get_height()))
	var parecida := absf(prop - proporcion_hueco) / maxf(proporcion_hueco, 0.01) <= TOLERANCIA
	if not parecida:
		var fondo := _rect(tex, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
		if _material_desenfoque == null:
			_material_desenfoque = ShaderMaterial.new()
			_material_desenfoque.shader = load("res://shaders/fondo_juego.gdshader")
			_material_desenfoque.set_shader_parameter("radio", 6.0)
		fondo.material = _material_desenfoque
		fondo.modulate = Color(0.62, 0.62, 0.66)
		dentro.add_child(fondo)
		dentro.move_child(fondo, 0)
		var frente := _rect(tex, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
		frente.offset_left = 10
		frente.offset_right = -10
		frente.offset_top = 10
		frente.offset_bottom = -10
		dentro.add_child(frente)
		dentro.move_child(frente, 1)
	else:
		var r := _rect(tex, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
		dentro.add_child(r)
		dentro.move_child(r, 0)


static func _rect(tex: Texture2D, modo: int) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = modo
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_meta("arte_tarjeta", true)
	return r
