class_name Fondo
extends Control
## Fondo claro con trama de puntos y un degradado suave arriba.

const PASO := 26
const RADIO_PUNTO := 1.6

var solo_puntos := false   # capa de puntos sobre la imagen del juego (FondoJuego)


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var alto := 140.0
	if not solo_puntos:
		draw_rect(Rect2(Vector2.ZERO, size), Tema.FONDO)
	# Banda clara arriba, para que la barra superior respire.
	for i in 14:
		var t := i / 14.0
		draw_rect(Rect2(0, t * alto, size.x, alto / 14.0 + 1), Color(Tema.SUPERFICIE, (0.25 if Tema.oscuro() else 0.55) * (1.0 - t)))
	# Puntos: una sola textura en mosaico (antes, unos 1500 círculos en cada dibujo).
	draw_texture_rect(_mosaico(), Rect2(Vector2.ZERO, size), true)


static var _textura: ImageTexture
static var _color_textura := Color.TRANSPARENT


## Baldosa de 2 × 2 pasos con los puntos al tresbolillo, como antes.
static func _mosaico() -> ImageTexture:
	if _textura and _color_textura == Tema.PUNTOS:
		return _textura
	var lado := PASO * 2
	var img := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	img.fill(Color(Tema.PUNTOS, 0.0))
	var centros := [Vector2(PASO / 2.0, PASO / 2.0), Vector2(PASO / 2.0 + PASO, PASO / 2.0),
		Vector2(PASO, PASO * 1.5), Vector2(0, PASO * 1.5), Vector2(PASO * 2.0, PASO * 1.5)]
	for c in centros:
		for y in range(int(c.y) - 3, int(c.y) + 4):
			for x in range(int(c.x) - 3, int(c.x) + 4):
				if x < 0 or y < 0 or x >= lado or y >= lado:
					continue
				var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
				var a := clampf(RADIO_PUNTO + 0.5 - d, 0.0, 1.0)
				if a > 0.0:
					var prev := img.get_pixel(x, y)
					img.set_pixel(x, y, Color(Tema.PUNTOS, maxf(prev.a, a * Tema.PUNTOS.a)))
	_textura = ImageTexture.create_from_image(img)
	_color_textura = Tema.PUNTOS
	return _textura
