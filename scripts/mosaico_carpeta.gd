class_name MosaicoCarpeta
extends Control
## Arte de una carpeta de Inicio: hasta 4 carátulas en rejilla (1 → entera, 2 → mitades, 3-4 → 2×2),
## cada una recortada para llenar su hueco sin deformarse. Los huecos sin imagen van con el color
## de la consola de ese juego.

const SEPARACION := 6.0
const RADIO := 12.0

var texturas: Array = [null, null, null, null]
var colores: Array = []        # un color por juego (los que haya, hasta 4)


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	resized.connect(queue_redraw)


func poner_colores(c: Array) -> void:
	colores = c.slice(0, 4)
	queue_redraw()


func poner(slot: int, tex: Texture2D) -> void:
	if slot >= 0 and slot < 4:
		texturas[slot] = tex
		queue_redraw()


func _huecos() -> Array:
	var n := clampi(colores.size(), 1, 4)
	var w := size.x
	var h := size.y
	var m := SEPARACION
	match n:
		1:
			return [Rect2(0, 0, w, h)]
		2:
			return [Rect2(0, 0, (w - m) / 2, h), Rect2((w + m) / 2, 0, (w - m) / 2, h)]
		3:
			return [Rect2(0, 0, (w - m) / 2, h), Rect2((w + m) / 2, 0, (w - m) / 2, (h - m) / 2),
				Rect2((w + m) / 2, (h + m) / 2, (w - m) / 2, (h - m) / 2)]
	return [Rect2(0, 0, (w - m) / 2, (h - m) / 2), Rect2((w + m) / 2, 0, (w - m) / 2, (h - m) / 2),
		Rect2(0, (h + m) / 2, (w - m) / 2, (h - m) / 2), Rect2((w + m) / 2, (h + m) / 2, (w - m) / 2, (h - m) / 2)]


func _draw() -> void:
	if size.x < 4 or size.y < 4:
		return
	var huecos := _huecos()
	for k in huecos.size():
		var r: Rect2 = huecos[k]
		var c: Color = colores[k] if k < colores.size() else Tema.SUPERFICIE_2
		var caja := StyleBoxFlat.new()
		caja.bg_color = c
		caja.set_corner_radius_all(int(RADIO))
		draw_style_box(caja, r)
		var tex: Texture2D = texturas[k]
		if tex == null:
			continue
		# Recorte centrado: llena el hueco conservando la proporción.
		var ts := tex.get_size()
		var esc := maxf(r.size.x / ts.x, r.size.y / ts.y)
		var tam := r.size / esc
		var origen := (ts - tam) / 2.0
		draw_texture_rect_region(tex, r.grow(-2), Rect2(origen, tam).grow(-2.0 / esc))
