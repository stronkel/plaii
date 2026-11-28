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
	var y := PASO / 2.0
	var fila := 0
	while y < size.y:
		var x := PASO / 2.0 + (PASO / 2.0 if fila % 2 == 1 else 0.0)
		while x < size.x:
			draw_circle(Vector2(x, y), RADIO_PUNTO, Tema.PUNTOS)
			x += PASO
		y += PASO
		fila += 1
