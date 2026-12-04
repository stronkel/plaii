## Dibuja la cara de un Piip en un SubViewport (512×512, fondo transparente).
## Coordenadas normalizadas 0..1 sobre la zona de la cara (0,0 = arriba a la izquierda).
## Capas, de abajo arriba: mejillas → ojos y cejas → boca → pegatinas → trazos.
class_name PiipCaraDibujo
extends Node2D

const TAM := 512.0
const OSCURO := Color("#252a37")

var ojos := "brillo"        # brillo, grandes, punto, felices, dormidos, sorpresa
var boca := "sonrisa"       # sonrisa, abierta, recta, o, gato
var color_ojos := Color("#3b6fd8")
var color_cejas := Color("#3b2f2a")
var cejas := true
var mejillas := true
var separacion := 0.2       # distancia de cada ojo al centro
var altura_ojos := 0.46
var altura_boca := 0.72
var escala_ojos := 1.0     # tamaño de ojos y cejas
## Contorno claro bajo ojos y boca (transparente = sin contorno); el Piip lo pone en las pieles oscuras
## para que los ojos se sigan viendo.
var contorno := Color(1, 1, 1, 0)
var _tinta := OSCURO
## Pegatinas: [{"id": "estrella", "x": 0.75, "y": 0.3, "giro": 0.0, "escala": 1.0}]
var pegatinas: Array = []


func _draw() -> void:
	if mejillas:
		for lado in [-1.0, 1.0]:
			_elipse(Vector2(0.5 + lado * 0.3, altura_ojos + 0.15), Vector2(0.075, 0.045), Color(0.94, 0.43, 0.47, 0.35))
	if contorno.a > 0.0:
		_tinta = contorno
		for lado in [-1.0, 1.0]:
			var c := Vector2(0.5 + lado * separacion, altura_ojos)
			draw_set_transform(_p(c) * (1.0 - escala_ojos * 1.2), 0.0, Vector2.ONE * escala_ojos * 1.2)
			_ojo(c, lado)
		draw_set_transform(_p(Vector2(0.5, altura_boca)) * (1.0 - 1.2), 0.0, Vector2.ONE * 1.2)
		_boca(Vector2(0.5, altura_boca))
		draw_set_transform(Vector2.ZERO)
		_tinta = OSCURO
	for lado in [-1.0, 1.0]:
		var c := Vector2(0.5 + lado * separacion, altura_ojos)
		# Escala alrededor del centro del ojo.
		draw_set_transform(_p(c) * (1.0 - escala_ojos), 0.0, Vector2.ONE * escala_ojos)
		_ojo(c, lado)
		if cejas:
			_arco(c + Vector2(0, -0.105), 0.05, 215.0, 325.0, 0.012, color_cejas)
		draw_set_transform(Vector2.ZERO)
	_boca(Vector2(0.5, altura_boca))
	for p: Dictionary in pegatinas:
		_pegatina(p)


func _ojo(c: Vector2, lado: float) -> void:
	match ojos:
		"brillo":
			_elipse(c, Vector2(0.05, 0.066), _tinta)
			_elipse(c + Vector2(0.014, -0.022), Vector2(0.02, 0.023), Color.WHITE)
			_elipse(c + Vector2(-0.016, 0.026), Vector2(0.008, 0.008), Color(1, 1, 1, 0.85))
		"grandes":
			_elipse(c, Vector2(0.065, 0.08), Color.WHITE)
			_arco(c, 0.068, 0.0, 360.0, 0.012, _tinta, Vector2(1.0, 1.18))
			_elipse(c + Vector2(0.006, 0.008), Vector2(0.042, 0.048), color_ojos)
			_elipse(c + Vector2(0.006, 0.008), Vector2(0.02, 0.023), _tinta)
			_elipse(c + Vector2(0.022, -0.016), Vector2(0.012, 0.012), Color.WHITE)
		"punto":
			_elipse(c, Vector2(0.034, 0.038), _tinta)
			_elipse(c + Vector2(0.012, -0.012), Vector2(0.01, 0.01), Color.WHITE)
		"felices":
			_arco(c + Vector2(0, 0.025), 0.05, 200.0, 340.0, 0.022, _tinta)
		"dormidos":
			_arco(c + Vector2(0, -0.02), 0.05, 20.0, 160.0, 0.022, _tinta)
		"sorpresa":
			_elipse(c, Vector2(0.06, 0.07), Color.WHITE)
			_arco(c, 0.062, 0.0, 360.0, 0.012, _tinta, Vector2(1.0, 1.15))
			_elipse(c, Vector2(0.022, 0.024), _tinta)


func _boca(c: Vector2) -> void:
	match boca:
		"sonrisa":
			_arco(c + Vector2(0, -0.045), 0.07, 30.0, 150.0, 0.022, _tinta)
		"abierta":
			var pts := PackedVector2Array()
			for i in 17:
				var a := deg_to_rad(180.0 * i / 16.0)
				pts.append(_p(c + Vector2(cos(a) * 0.075, sin(a) * 0.07)))
			draw_colored_polygon(pts, _tinta)
			_elipse(c + Vector2(0, 0.045), Vector2(0.04, 0.02), Color("#f07a86"))
		"recta":
			draw_line(_p(c + Vector2(-0.05, 0)), _p(c + Vector2(0.05, 0)), _tinta, 0.022 * TAM, true)
		"o":
			_elipse(c, Vector2(0.032, 0.042), _tinta)
		"gato":
			_arco(c + Vector2(-0.034, -0.02), 0.035, 20.0, 160.0, 0.018, _tinta)
			_arco(c + Vector2(0.034, -0.02), 0.035, 20.0, 160.0, 0.018, _tinta)


func _pegatina(p: Dictionary) -> void:
	var c := Vector2(p.get("x", 0.5), p.get("y", 0.5))
	var e: float = p.get("escala", 1.0) * 0.06
	match String(p.get("id", "")):
		"estrella":
			var pts := PackedVector2Array()
			for i in 10:
				var a := deg_to_rad(-90.0 + 36.0 * i + float(p.get("giro", 0.0)))
				var r := e if i % 2 == 0 else e * 0.45
				pts.append(_p(c + Vector2(cos(a), sin(a)) * r))
			draw_colored_polygon(pts, Color("#ffb938"))
			pts.append(pts[0])
			draw_polyline(pts, Color.WHITE, 0.008 * TAM, true)
		"corazon":
			_elipse(c + Vector2(-e * 0.45, -e * 0.25), Vector2(e * 0.55, e * 0.55), Color("#f0567a"))
			_elipse(c + Vector2(e * 0.45, -e * 0.25), Vector2(e * 0.55, e * 0.55), Color("#f0567a"))
			draw_colored_polygon(PackedVector2Array([_p(c + Vector2(-e, -e * 0.1)), _p(c + Vector2(e, -e * 0.1)), _p(c + Vector2(0, e * 0.95))]), Color("#f0567a"))
		"pecas":
			for d in [Vector2(-0.6, 0), Vector2(0, -0.3), Vector2(0.6, 0.1), Vector2(-0.2, 0.5), Vector2(0.4, 0.6)]:
				_elipse(c + d * e, Vector2(0.012, 0.012), Color("#b8754f"))


# --- utilidades en coordenadas normalizadas ---

func _p(v: Vector2) -> Vector2:
	return v * TAM


func _elipse(c: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		pts.append(_p(c + Vector2(cos(a) * r.x, sin(a) * r.y)))
	draw_colored_polygon(pts, col)


func _arco(c: Vector2, r: float, desde: float, hasta: float, grosor: float, col: Color, estira := Vector2.ONE) -> void:
	var pts := PackedVector2Array()
	var n := 24
	for i in n + 1:
		var a := deg_to_rad(lerpf(desde, hasta, float(i) / n))
		pts.append(_p(c + Vector2(cos(a) * r * estira.x, sin(a) * r * estira.y)))
	draw_polyline(pts, col, grosor * TAM, true)
	# Puntas redondas.
	draw_circle(pts[0], grosor * TAM * 0.5, col)
	draw_circle(pts[pts.size() - 1], grosor * TAM * 0.5, col)
