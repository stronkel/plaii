## Dibuja la cara de un Piip en un SubViewport (512×512, fondo transparente).
## Coordenadas normalizadas 0..1 sobre la zona de la cara (0,0 = arriba a la izquierda).
## Capas, de abajo arriba: mejillas → ojos y cejas → boca → pegatinas → trazos.
##
## Ojos, cejas, boca y mejillas son rasgos: van siempre en su sitio y se eligen por estilo y color.
## Las pegatinas son extras que se colocan donde quieras (pantalla 21).
class_name PiipCaraDibujo
extends Node2D

const TAM := 512.0
const OSCURO := Color("#252a37")
const ROSA := Color("#f07a86")

const OJOS := ["brillo", "grandes", "punto", "felices", "dormidos", "sorpresa", "almendra", "gato",
	"pestanas", "medio", "estrellas", "brillantes", "ovalados", "guino", "cruz"]
const CEJAS := ["arco", "finas", "gruesas", "rectas", "cortas", "enfadadas", "preocupadas", "pobladas", "ninguna"]
const BOCAS := ["sonrisa", "abierta", "recta", "o", "gato", "dientes", "lengua", "colmillo", "ondulada",
	"mueca", "beso", "triste", "d", "conejo"]
const MEJILLAS := ["rubor", "circulos", "rayitas", "pecas", "ninguna"]
const PEGATINAS := ["estrella", "corazon", "pecas", "rayo", "tirita", "gota", "nota", "flor", "luna",
	"chispa", "lunar", "pixel", "mando", "cruz"]
## Estilos de ojos que muestran el color del iris.
const CON_IRIS := ["grandes", "almendra", "gato", "brillantes", "estrellas"]

var ojos := "brillo"
var boca := "sonrisa"
var color_ojos := Color("#3b6fd8")
var color_cejas := Color("#3b2f2a")
## Estilo de cejas (CEJAS). Por compatibilidad, true = "arco" y false = "ninguna".
var cejas: Variant = "arco":
	set(v):
		cejas = ("arco" if v else "ninguna") if v is bool else String(v)
## Estilo de mejillas (MEJILLAS). Por compatibilidad, true = "rubor" y false = "ninguna".
var mejillas: Variant = "rubor":
	set(v):
		mejillas = ("rubor" if v else "ninguna") if v is bool else String(v)
var separacion := 0.2       # distancia de cada ojo al centro
var altura_ojos := 0.46
var altura_boca := 0.72
var escala_ojos := 1.0     # tamaño de ojos y cejas
## Contorno claro bajo ojos y boca (transparente = sin contorno); el Piip lo pone en las pieles oscuras
## para que los ojos se sigan viendo.
var contorno := Color(1, 1, 1, 0)
var _tinta := OSCURO
var _contorneando := false
## Pegatinas: [{"id": "estrella", "x": 0.75, "y": 0.3, "giro": 0.0, "escala": 1.0, "espejo": false}]
var pegatinas: Array = []
## Pegatina que se está colocando en el editor (se marca con un aro; no se guarda). -1 = ninguna.
var seleccionada := -1


func _draw() -> void:
	_mejillas()
	if contorno.a > 0.0:
		_tinta = contorno
		_contorneando = true
		for lado in [-1.0, 1.0]:
			var c := Vector2(0.5 + lado * separacion, altura_ojos)
			draw_set_transform(_p(c) * (1.0 - escala_ojos * 1.2), 0.0, Vector2.ONE * escala_ojos * 1.2)
			_ojo(c, lado)
		draw_set_transform(_p(Vector2(0.5, altura_boca)) * (1.0 - 1.2), 0.0, Vector2.ONE * 1.2)
		_boca(Vector2(0.5, altura_boca))
		draw_set_transform(Vector2.ZERO)
		_tinta = OSCURO
		_contorneando = false
	for lado in [-1.0, 1.0]:
		var c := Vector2(0.5 + lado * separacion, altura_ojos)
		# Escala alrededor del centro del ojo.
		draw_set_transform(_p(c) * (1.0 - escala_ojos), 0.0, Vector2.ONE * escala_ojos)
		_ojo(c, lado)
		_ceja(c + Vector2(0, -0.105), lado)
		draw_set_transform(Vector2.ZERO)
	_boca(Vector2(0.5, altura_boca))
	for p: Dictionary in pegatinas:
		_pegatina(p)
	if seleccionada >= 0 and seleccionada < pegatinas.size():
		var p: Dictionary = pegatinas[seleccionada]
		var r := float(p.get("escala", 1.0)) * 0.06 * 1.45 * TAM
		var c := _p(Vector2(p.get("x", 0.5), p.get("y", 0.5)))
		draw_arc(c, r, 0, TAU, 48, Color(1, 1, 1, 0.95), 0.012 * TAM, true)
		draw_arc(c, r, 0, TAU, 48, Color("#6c5ce7"), 0.006 * TAM, true)


## Color de relleno: en la pasada de contorno, todo sale del color del contorno.
func _c(col: Color) -> Color:
	return _tinta if _contorneando else col


# ---------------------------------------------------------------- mejillas

func _mejillas() -> void:
	for lado in [-1.0, 1.0]:
		var c := Vector2(0.5 + lado * 0.3, altura_ojos + 0.15)
		match String(mejillas):
			"rubor":
				_elipse(c, Vector2(0.075, 0.045), Color(0.94, 0.43, 0.47, 0.35))
			"circulos":
				_elipse(c, Vector2(0.05, 0.05), Color(0.94, 0.4, 0.45, 0.75))
			"rayitas":
				for i in 3:
					var x := (i - 1) * 0.028
					draw_line(_p(c + Vector2(x - 0.012, 0.02)), _p(c + Vector2(x + 0.012, -0.02)), Color(0.88, 0.35, 0.42, 0.85), 0.011 * TAM, true)
			"pecas":
				for d in [Vector2(-0.035, -0.012), Vector2(0.0, 0.01), Vector2(0.035, -0.008), Vector2(-0.015, 0.03), Vector2(0.022, 0.032)]:
					_elipse(c + d, Vector2(0.009, 0.009), Color("#b8754f"))


# ---------------------------------------------------------------- ojos

func _ojo(c: Vector2, lado: float) -> void:
	match ojos:
		"brillo":
			_elipse(c, Vector2(0.05, 0.066), _tinta)
			_brillos(c, 0.02)
		"grandes":
			_elipse(c, Vector2(0.065, 0.08), _c(Color.WHITE))
			_arco(c, 0.068, 0.0, 360.0, 0.012, _tinta, Vector2(1.0, 1.18))
			_elipse(c + Vector2(0.006, 0.008), Vector2(0.042, 0.048), _c(color_ojos))
			_elipse(c + Vector2(0.006, 0.008), Vector2(0.02, 0.023), _tinta)
			_elipse(c + Vector2(0.022, -0.016), Vector2(0.012, 0.012), _c(Color.WHITE))
		"punto":
			_elipse(c, Vector2(0.034, 0.038), _tinta)
			_elipse(c + Vector2(0.012, -0.012), Vector2(0.01, 0.01), _c(Color.WHITE))
		"felices":
			_arco(c + Vector2(0, 0.025), 0.05, 200.0, 340.0, 0.022, _tinta)
		"dormidos":
			_arco(c + Vector2(0, -0.02), 0.05, 20.0, 160.0, 0.022, _tinta)
		"sorpresa":
			_elipse(c, Vector2(0.06, 0.07), _c(Color.WHITE))
			_arco(c, 0.062, 0.0, 360.0, 0.012, _tinta, Vector2(1.0, 1.15))
			_elipse(c, Vector2(0.022, 0.024), _tinta)
		"almendra":
			# Iris de color recortado por un párpado: forma de almendra con la raya de arriba marcada.
			_elipse(c, Vector2(0.06, 0.04), _c(Color.WHITE))
			_elipse(c + Vector2(0, 0.004), Vector2(0.032, 0.036), _c(color_ojos))
			_elipse(c + Vector2(0, 0.004), Vector2(0.016, 0.018), _tinta)
			_elipse(c + Vector2(0.012, -0.01), Vector2(0.008, 0.008), _c(Color.WHITE))
			_arco(c + Vector2(0, 0.03), 0.07, 215.0, 325.0, 0.016, _tinta)
		"gato":
			_elipse(c, Vector2(0.055, 0.06), _c(color_ojos))
			_elipse(c, Vector2(0.011, 0.045), _tinta)
			_arco(c, 0.057, 0.0, 360.0, 0.01, _tinta, Vector2(1.0, 1.06))
			_elipse(c + Vector2(0.02, -0.02), Vector2(0.01, 0.01), _c(Color.WHITE))
		"pestanas":
			_elipse(c, Vector2(0.048, 0.062), _tinta)
			_brillos(c, 0.019)
			# Tres pestañas hacia fuera.
			for i in 3:
				var a := deg_to_rad(-150.0 + i * 22.0) if lado < 0 else deg_to_rad(-30.0 - i * 22.0)
				var desde := c + Vector2(cos(a) * 0.046, sin(a) * 0.058)
				draw_line(_p(desde), _p(desde + Vector2(cos(a), sin(a)) * 0.03), _tinta, 0.011 * TAM, true)
		"medio":
			# Mirada tranquila: el ojo de «brillo» con el párpado de arriba recto.
			var pts := PackedVector2Array()
			for i in 21:
				var a := deg_to_rad(lerpf(-10.0, 190.0, i / 20.0))
				pts.append(_p(c + Vector2(cos(a) * 0.05, maxf(-0.01, sin(a) * 0.062))))
			draw_colored_polygon(pts, _tinta)
			_arco(c + Vector2(0, 0.04), 0.06, 240.0, 300.0, 0.012, _tinta)
			_elipse(c + Vector2(0.016, 0.012), Vector2(0.013, 0.013), _c(Color.WHITE))
		"estrellas":
			_elipse(c, Vector2(0.055, 0.066), _c(color_ojos))
			_arco(c, 0.057, 0.0, 360.0, 0.01, _tinta, Vector2(1.0, 1.16))
			_estrella(c, 0.035, 0.0, _c(Color.WHITE))
		"brillantes":
			_elipse(c, Vector2(0.058, 0.072), _tinta)
			_elipse(c + Vector2(0, 0.018), Vector2(0.045, 0.045), _c(color_ojos.lerp(Color.WHITE, 0.15)))
			_elipse(c + Vector2(0, 0.012), Vector2(0.03, 0.034), _tinta)
			_elipse(c + Vector2(0.018, -0.026), Vector2(0.022, 0.024), _c(Color.WHITE))
			_elipse(c + Vector2(-0.02, 0.03), Vector2(0.01, 0.01), _c(Color.WHITE))
			_estrella(c + Vector2(0.024, 0.036), 0.01, 0.0, _c(Color(1, 1, 1, 0.9)))
		"ovalados":
			_elipse(c, Vector2(0.026, 0.06), _tinta)
			_elipse(c + Vector2(0.008, -0.026), Vector2(0.01, 0.014), _c(Color.WHITE))
		"guino":
			if lado > 0:
				# El derecho cerrado en «>».
				var p := PackedVector2Array([_p(c + Vector2(-0.04, -0.035)), _p(c + Vector2(0.03, 0.0)), _p(c + Vector2(-0.04, 0.035))])
				draw_polyline(p, _tinta, 0.02 * TAM, true)
				for q in [p[0], p[2]]:
					draw_circle(q, 0.01 * TAM, _tinta)
			else:
				_elipse(c, Vector2(0.05, 0.066), _tinta)
				_brillos(c, 0.02)
		"cruz":
			for s in [-1.0, 1.0]:
				draw_line(_p(c + Vector2(-0.035, -0.035 * s)), _p(c + Vector2(0.035, 0.035 * s)), _tinta, 0.02 * TAM, true)


func _brillos(c: Vector2, r: float) -> void:
	_elipse(c + Vector2(r * 0.7, -r * 1.1), Vector2(r, r * 1.15), _c(Color.WHITE))
	_elipse(c + Vector2(-r * 0.8, r * 1.3), Vector2(r * 0.4, r * 0.4), _c(Color(1, 1, 1, 0.85)))


# ---------------------------------------------------------------- cejas

func _ceja(c: Vector2, lado: float) -> void:
	var col := _tinta if _contorneando else color_cejas
	var g := 0.012
	match String(cejas):
		"arco":
			_arco(c, 0.05, 215.0, 325.0, g, col)
		"finas":
			_arco(c + Vector2(0, 0.006), 0.055, 220.0, 320.0, 0.007, col)
		"gruesas":
			_arco(c, 0.05, 215.0, 325.0, 0.022, col)
		"rectas":
			draw_line(_p(c + Vector2(-0.04, -0.012)), _p(c + Vector2(0.04, -0.012)), col, 0.016 * TAM, true)
		"cortas":
			_elipse(c + Vector2(0, -0.006), Vector2(0.018, 0.012), col)
		"enfadadas":
			# Bajan hacia el centro de la cara.
			var dentro := -lado
			draw_line(_p(c + Vector2(-dentro * 0.045, -0.025)), _p(c + Vector2(dentro * 0.04, 0.008)), col, 0.018 * TAM, true)
		"preocupadas":
			var dentro := -lado
			draw_line(_p(c + Vector2(-dentro * 0.045, 0.0)), _p(c + Vector2(dentro * 0.04, -0.03)), col, 0.016 * TAM, true)
		"pobladas":
			var pts := PackedVector2Array()
			for i in 13:
				var a := deg_to_rad(lerpf(205.0, 335.0, i / 12.0))
				pts.append(_p(c + Vector2(cos(a) * 0.055, sin(a) * 0.035 + 0.01)))
			for i in 13:
				var a := deg_to_rad(lerpf(335.0, 205.0, i / 12.0))
				pts.append(_p(c + Vector2(cos(a) * 0.05, sin(a) * 0.02 + 0.018)))
			draw_colored_polygon(pts, col)


# ---------------------------------------------------------------- boca

func _boca(c: Vector2) -> void:
	match boca:
		"sonrisa":
			_arco(c + Vector2(0, -0.045), 0.07, 30.0, 150.0, 0.022, _tinta)
		"abierta":
			_media_luna(c, 0.075, 0.07, _tinta)
			_elipse(c + Vector2(0, 0.045), Vector2(0.04, 0.02), _c(ROSA))
		"recta":
			draw_line(_p(c + Vector2(-0.05, 0)), _p(c + Vector2(0.05, 0)), _tinta, 0.022 * TAM, true)
		"o":
			_elipse(c, Vector2(0.032, 0.042), _tinta)
		"gato":
			_arco(c + Vector2(-0.034, -0.02), 0.035, 20.0, 160.0, 0.018, _tinta)
			_arco(c + Vector2(0.034, -0.02), 0.035, 20.0, 160.0, 0.018, _tinta)
		"dientes":
			_media_luna(c, 0.085, 0.065, _tinta)
			var dientes := PackedVector2Array()
			for i in 9:
				var a := deg_to_rad(lerpf(10.0, 170.0, i / 8.0))
				dientes.append(_p(c + Vector2(cos(a) * 0.072, minf(sin(a) * 0.05, 0.022))))
			dientes.append(_p(c + Vector2(-0.07, 0.004)))
			dientes.append(_p(c + Vector2(0.07, 0.004)))
			draw_colored_polygon(_envolvente(dientes), _c(Color.WHITE))
		"lengua":
			_arco(c + Vector2(0, -0.045), 0.07, 30.0, 150.0, 0.022, _tinta)
			_elipse(c + Vector2(0.016, 0.03), Vector2(0.022, 0.026), _c(ROSA))
			draw_line(_p(c + Vector2(0.016, 0.018)), _p(c + Vector2(0.016, 0.042)), _c(Color("#d4566a")), 0.006 * TAM, true)
		"colmillo":
			_arco(c + Vector2(0, -0.045), 0.07, 30.0, 150.0, 0.022, _tinta)
			draw_colored_polygon(PackedVector2Array([_p(c + Vector2(0.018, 0.018)), _p(c + Vector2(0.04, 0.012)), _p(c + Vector2(0.03, 0.042))]), _c(Color.WHITE))
		"ondulada":
			var pts := PackedVector2Array()
			for i in 25:
				var x := lerpf(-0.06, 0.06, i / 24.0)
				pts.append(_p(c + Vector2(x, sin(x / 0.06 * PI * 2.0) * 0.012)))
			draw_polyline(pts, _tinta, 0.018 * TAM, true)
		"mueca":
			# Media sonrisa hacia un lado.
			_arco(c + Vector2(0.02, -0.05), 0.06, 40.0, 110.0, 0.02, _tinta)
			draw_line(_p(c + Vector2(-0.045, 0.008)), _p(c + Vector2(0.0, 0.008)), _tinta, 0.02 * TAM, true)
		"beso":
			_arco(c + Vector2(0, -0.012), 0.016, -60.0, 120.0, 0.016, _tinta)
			_arco(c + Vector2(0, 0.018), 0.016, -60.0, 120.0, 0.016, _tinta)
		"triste":
			_arco(c + Vector2(0, 0.05), 0.065, 210.0, 330.0, 0.022, _tinta)
		"d":
			_media_luna(c, 0.09, 0.09, _tinta)
			_elipse(c + Vector2(0, 0.058), Vector2(0.05, 0.026), _c(ROSA))
		"conejo":
			_arco(c + Vector2(0, -0.045), 0.07, 30.0, 150.0, 0.022, _tinta)
			for s in [-1.0, 1.0]:
				var x: float = s * 0.012
				draw_colored_polygon(PackedVector2Array([_p(c + Vector2(x - 0.011, 0.022)), _p(c + Vector2(x + 0.011, 0.022)),
					_p(c + Vector2(x + 0.011, 0.05)), _p(c + Vector2(x - 0.011, 0.05))]), _c(Color.WHITE))


func _media_luna(c: Vector2, ancho: float, alto: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 17:
		var a := deg_to_rad(180.0 * i / 16.0)
		pts.append(_p(c + Vector2(cos(a) * ancho, sin(a) * alto)))
	draw_colored_polygon(pts, col)


func _envolvente(p: PackedVector2Array) -> PackedVector2Array:
	return Geometry2D.convex_hull(p)


# ---------------------------------------------------------------- pegatinas

func _pegatina(p: Dictionary) -> void:
	var c := Vector2(p.get("x", 0.5), p.get("y", 0.5))
	var giro := float(p.get("giro", 0.0))
	var e: float = float(p.get("escala", 1.0)) * 0.06
	draw_set_transform(_p(c), deg_to_rad(giro), Vector2(-1.0 if p.get("espejo", false) else 1.0, 1.0))
	var o := Vector2.ZERO
	match String(p.get("id", "")):
		"estrella":
			_estrella_rel(o, e, Color("#ffb938"), true)
		"corazon":
			_corazon(o, e, Color("#f0567a"))
		"pecas":
			for d in [Vector2(-0.6, 0), Vector2(0, -0.3), Vector2(0.6, 0.1), Vector2(-0.2, 0.5), Vector2(0.4, 0.6)]:
				_elipse_rel(d * e, Vector2(0.012, 0.012), Color("#b8754f"))
		"rayo":
			var pts := PackedVector2Array([Vector2(0.15, -1), Vector2(-0.55, 0.15), Vector2(-0.05, 0.15), Vector2(-0.25, 1), Vector2(0.55, -0.2), Vector2(0.05, -0.2)])
			_poligono_rel(pts, e, Color("#ffd23f"), true)
		"tirita":
			var cuerpo := PackedVector2Array([Vector2(-1.1, -0.38), Vector2(1.1, -0.38), Vector2(1.1, 0.38), Vector2(-1.1, 0.38)])
			_poligono_rel(cuerpo, e, Color("#f2c28f"), true)
			_poligono_rel(PackedVector2Array([Vector2(-0.38, -0.38), Vector2(0.38, -0.38), Vector2(0.38, 0.38), Vector2(-0.38, 0.38)]), e, Color("#e3a874"), false)
			for d in [Vector2(-0.15, -0.15), Vector2(0.15, -0.15), Vector2(-0.15, 0.15), Vector2(0.15, 0.15)]:
				_elipse_rel(d * e, Vector2(0.004, 0.004), Color("#c98a58"))
		"gota":
			var pts := PackedVector2Array()
			for i in 21:
				var a := deg_to_rad(lerpf(-30.0, 210.0, i / 20.0))
				pts.append(Vector2(cos(a) * 0.55, sin(a) * 0.55 + 0.3))
			pts.append(Vector2(0, -0.9))
			_poligono_rel(pts, e, Color("#7cc6f2"), true)
		"nota":
			_elipse_rel(Vector2(-0.3, 0.55) * e, Vector2(e * 0.38, e * 0.3), Color("#6c63ff"))
			_poligono_rel(PackedVector2Array([Vector2(0.0, 0.55), Vector2(0.14, 0.55), Vector2(0.14, -0.9), Vector2(0.0, -0.9)]), e, Color("#6c63ff"), false)
			_poligono_rel(PackedVector2Array([Vector2(0.14, -0.9), Vector2(0.7, -0.6), Vector2(0.7, -0.35), Vector2(0.14, -0.62)]), e, Color("#6c63ff"), false)
		"flor":
			for i in 5:
				var a := TAU * i / 5.0
				_elipse_rel(Vector2(cos(a), sin(a)) * e * 0.55, Vector2(e * 0.42, e * 0.42), Color("#ff9ec4"))
			_elipse_rel(Vector2.ZERO, Vector2(e * 0.35, e * 0.35), Color("#ffd23f"))
		"luna":
			var pts := PackedVector2Array()
			for i in 25:
				var a := deg_to_rad(lerpf(60.0, 300.0, i / 24.0))
				pts.append(Vector2(cos(a), sin(a)))
			for i in 25:
				var a := deg_to_rad(lerpf(300.0, 60.0, i / 24.0))
				pts.append(Vector2(cos(a) * 0.75 + 0.35, sin(a) * 0.8))
			_poligono_rel(pts, e, Color("#ffe07a"), true)
		"chispa":
			var pts := PackedVector2Array()
			for i in 8:
				var a := deg_to_rad(-90.0 + 45.0 * i)
				var r := 1.0 if i % 2 == 0 else 0.25
				pts.append(Vector2(cos(a), sin(a)) * r)
			_poligono_rel(pts, e, Color("#fff4c2"), true)
		"lunar":
			_elipse_rel(Vector2.ZERO, Vector2(e * 0.2, e * 0.2), Color("#5b3a2a"))
		"pixel":
			# Corazón de píxeles.
			var filas := ["01100110", "11111111", "11111111", "01111110", "00111100", "00011000"]
			var lado := e * 2.0 / 8.0
			for y in filas.size():
				for x in 8:
					if filas[y][x] == "1":
						var q := Vector2(-e + x * lado, -e * 0.75 + y * lado)
						draw_rect(Rect2(q * TAM, Vector2.ONE * lado * TAM * 1.02), Color("#ff4d6d"))
		"mando":
			# Mando genérico de Plaii (cuerpo redondeado, cruceta y dos botones).
			var cuerpo := PackedVector2Array()
			for i in 13:
				var a := deg_to_rad(lerpf(90.0, 270.0, i / 12.0))
				cuerpo.append(Vector2(-0.6 + cos(a) * 0.45, sin(a) * 0.45))
			for i in 13:
				var a := deg_to_rad(lerpf(-90.0, 90.0, i / 12.0))
				cuerpo.append(Vector2(0.6 + cos(a) * 0.45, sin(a) * 0.45))
			_poligono_rel(cuerpo, e, Color("#4b4f63"), true)
			_poligono_rel(PackedVector2Array([Vector2(-0.75, -0.05), Vector2(-0.45, -0.05), Vector2(-0.45, 0.05), Vector2(-0.75, 0.05)]), e, Color.WHITE, false)
			_poligono_rel(PackedVector2Array([Vector2(-0.65, -0.15), Vector2(-0.55, -0.15), Vector2(-0.55, 0.15), Vector2(-0.65, 0.15)]), e, Color.WHITE, false)
			_elipse_rel(Vector2(0.5, 0.08) * e, Vector2(e * 0.1, e * 0.1), Color("#ff6b6b"))
			_elipse_rel(Vector2(0.72, -0.1) * e, Vector2(e * 0.1, e * 0.1), Color("#6c63ff"))
		"cruz":
			for r in [0.0, 90.0]:
				var a := deg_to_rad(r)
				var d := Vector2(cos(a), sin(a))
				var n := Vector2(-d.y, d.x)
				_poligono_rel(PackedVector2Array([-d - n * 0.28, d - n * 0.28, d + n * 0.28, -d + n * 0.28]), e * 0.8, Color("#ff6b6b"), false)
	draw_set_transform(Vector2.ZERO)


func _estrella(c: Vector2, r: float, giro: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := deg_to_rad(-90.0 + 36.0 * i + giro)
		pts.append(_p(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45)))
	draw_colored_polygon(pts, col)


# Las «_rel» dibujan relativas al origen ya puesto con draw_set_transform (en unidades normalizadas).
func _estrella_rel(o: Vector2, e: float, col: Color, borde: bool) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := deg_to_rad(-90.0 + 36.0 * i)
		pts.append(o + Vector2(cos(a), sin(a)) * (1.0 if i % 2 == 0 else 0.45))
	_poligono_rel(pts, e, col, borde)


func _corazon(o: Vector2, e: float, col: Color) -> void:
	_elipse_rel(o + Vector2(-0.45, -0.25) * e, Vector2(e * 0.55, e * 0.55), col)
	_elipse_rel(o + Vector2(0.45, -0.25) * e, Vector2(e * 0.55, e * 0.55), col)
	_poligono_rel(PackedVector2Array([Vector2(-1, -0.1), Vector2(1, -0.1), Vector2(0, 0.95)]), e, col, false)


func _poligono_rel(pts: PackedVector2Array, e: float, col: Color, borde: bool) -> void:
	var q := PackedVector2Array()
	for p in pts:
		q.append(p * e * TAM)
	draw_colored_polygon(q, col)
	if borde:
		q.append(q[0])
		draw_polyline(q, Color.WHITE, 0.008 * TAM, true)


func _elipse_rel(c: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append((c + Vector2(cos(a) * r.x, sin(a) * r.y)) * TAM)
	draw_colored_polygon(pts, col)


# ---------------------------------------------------------------- utilidades en coordenadas normalizadas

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
