class_name Intro
extends Control
## Intro de arranque (diseño de Antonio, «intro_animada_de_plaii.html», pasado a Godot):
##   1. Las letras de «plaii» salen una a una con un pequeño salto (0,08–0,86 s).
##   2. El punto violeta entra por la izquierda, bota en la «p», en la «l» y se posa en la primera «i».
##   3. El ámbar lo persigue, bota en la «a», salta por encima del violeta y se posa en la segunda «i».
##   4. Al posarse: ondas y chispas, un brillo suave detrás y el acorde final.
## Las letras se aplastan como un muelle cuando un punto les cae encima.
## El logo se dibuja con trazos (no es una imagen) y siempre en el centro de la pantalla, sea del
## tamaño que sea. Sonido: sonidos/intro.wav (herramientas/generar_intro.py, mismos tiempos).
## Cualquier botón la salta.

signal terminada

const DURACION := 3.85                 # luego, 0,4 s de fundido
const CAJA := Vector2(420, 260)        # coordenadas del diseño (viewBox del SVG)
const ANCHO := 540.0                   # ancho del viewBox en pantalla (px de la interfaz)
const CENTRO := Vector2(207, 151)      # centro del logo dibujado (letras y puntos), no del viewBox
const GROSOR := 18.0
const MORADO := Color("#6C6BFF")
const AMBAR := Color("#FFB433")
const PIVOTES := {"p": Vector2(108, 192), "l": Vector2(162, 192), "a": Vector2(218, 192),
	"i1": Vector2(282, 192), "i2": Vector2(326, 192)}
const LETRAS := [["p", 0.08], ["l", 0.19], ["a", 0.30], ["i1", 0.41], ["i2", 0.52]]

var _t := -1.0
var _hecho := false
var _particulas: Array = []    # {tipo, t0, dur, cx, cy, color, tx, ty, r}
var _final_hecho := false
var _brillo := 0.0
var _color_logo := Color("#252A37")
var _capa: Control
var _textura_brillo: GradientTexture2D


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 40
	var fondo := ColorRect.new()
	fondo.color = Tema.FONDO
	fondo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(fondo)
	var puntos := Fondo.new()
	puntos.set_anchors_preset(PRESET_FULL_RECT)
	add_child(puntos)
	_capa = Control.new()
	_capa.set_anchors_preset(PRESET_FULL_RECT)
	_capa.mouse_filter = MOUSE_FILTER_IGNORE
	_capa.draw.connect(_dibujar)
	add_child(_capa)
	_color_logo = Color("#F4F5F8") if Tema.oscuro() else Color("#252A37")
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	_textura_brillo = GradientTexture2D.new()
	_textura_brillo.gradient = g
	_textura_brillo.fill = GradientTexture2D.FILL_RADIAL
	_textura_brillo.fill_from = Vector2(0.5, 0.5)
	_textura_brillo.fill_to = Vector2(1.0, 0.5)
	_textura_brillo.width = 128
	_textura_brillo.height = 128


func iniciar(sonidos: Sonidos) -> void:
	if sonidos:
		sonidos.tocar("intro")
	_t = 0.0


func _process(delta: float) -> void:
	if _t < 0.0 or _hecho:
		return
	_t += delta
	if _t >= 2.78 and not _final_hecho:
		_final_hecho = true
		_celebrar(Vector2(282, 108), MORADO)
		_celebrar(Vector2(326, 108), AMBAR)
	if _final_hecho:
		_brillo = minf(1.0, _brillo + delta / 0.8)
	_particulas = _particulas.filter(func(p): return _t - p.t0 < p.dur)
	_capa.queue_redraw()
	if _t >= DURACION:
		terminar()


# ---------- Movimiento (igual que el prototipo) ----------

static func _ease_out_back(t: float, s := 1.70158) -> float:
	var c3 := s + 1.0
	return 1.0 + c3 * pow(t - 1.0, 3.0) + s * pow(t - 1.0, 2.0)


## Muelle al aplastar una letra: escala (x, y).
static func _muelle(t: float, dur: float, fuerza := 0.28) -> Vector2:
	if t < 0.0 or t > dur:
		return Vector2.ONE
	var p := t / dur
	var caida := exp(-6.5 * p)
	var onda := sin(p * PI * 3.5)
	var sy := 1.0 - fuerza * caida * cos(p * PI * 3.5)
	var sx := 1.0 + fuerza * 0.75 * caida * cos(p * PI * 3.5)
	return Vector2(maxf(0.75, sx + onda * 0.04 * caida), maxf(0.65, sy))


## Arco parabólico de (x0, y0) a (x1, y1) que pasa por y = pico a mitad: {pos, angulo, estira}.
static func _arco(t: float, t0: float, t1: float, a: Vector2, b: Vector2, pico: float) -> Dictionary:
	var u := clampf((t - t0) / (t1 - t0), 0.0, 1.0)
	var cy := 2.0 * pico - 0.5 * (a.y + b.y)
	var y := (1 - u) * (1 - u) * a.y + 2 * (1 - u) * u * cy + u * u * b.y
	var dy := 2 * (1 - u) * (cy - a.y) + 2 * u * (b.y - cy)
	var dx := b.x - a.x
	return {"pos": Vector2(a.x + dx * u, y), "angulo": atan2(dy, dx), "estira": 1.0 + minf(0.24, Vector2(dx, dy).length() / 950.0)}


func _impacto(letra: String) -> Vector2:
	match letra:
		"p": return _muelle(_t - 1.15, 0.36, 0.16) if _t >= 1.15 else Vector2.ONE
		"l": return _muelle(_t - 1.50, 0.48, 0.24) if _t >= 1.50 else Vector2.ONE
		"i1": return _muelle(_t - 1.92, 0.55, 0.30) if _t >= 1.92 else Vector2.ONE
		"i2": return _muelle(_t - 2.48, 0.52, 0.30) if _t >= 2.48 else Vector2.ONE
	return Vector2.ONE


## Punto violeta: {pos, escala, angulo, alfa}.
func _punto_morado() -> Dictionary:
	var t := _t
	if t < 0.78:
		return {"alfa": 0.0}
	var arc: Dictionary
	if t < 1.15:
		arc = _arco(t, 0.78, 1.15, Vector2(-25, 35), Vector2(110, 120), 22)
	elif t < 1.50:
		arc = _arco(t, 1.15, 1.50, Vector2(110, 120), Vector2(162, 66), 20)
	elif t < 1.92:
		arc = _arco(t, 1.50, 1.92, Vector2(162, 66), Vector2(282, 118), 12)
	elif t < 2.18:
		arc = _arco(t, 1.92, 2.18, Vector2(282, 118), Vector2(282, 108), 92)
		return {"pos": arc.pos, "escala": _muelle(t - 1.92, 0.26, 0.25), "angulo": 0.0, "alfa": 1.0}
	else:
		return {"pos": Vector2(282, 108), "escala": Vector2.ONE, "angulo": 0.0, "alfa": 1.0}
	return {"pos": arc.pos, "escala": Vector2(arc.estira, 1.0 / sqrt(arc.estira)), "angulo": arc.angulo, "alfa": 1.0}


func _punto_ambar() -> Dictionary:
	var t := _t
	if t < 1.38:
		return {"alfa": 0.0}
	var arc: Dictionary
	if t < 1.88:
		arc = _arco(t, 1.38, 1.88, Vector2(-20, 40), Vector2(216, 118), 18)
	elif t < 2.48:
		arc = _arco(t, 1.88, 2.48, Vector2(216, 118), Vector2(326, 118), 14)
	elif t < 2.78:
		arc = _arco(t, 2.48, 2.78, Vector2(326, 118), Vector2(326, 108), 84)
		return {"pos": arc.pos, "escala": _muelle(t - 2.48, 0.28, 0.26), "angulo": 0.0, "alfa": 1.0}
	else:
		return {"pos": Vector2(326, 108), "escala": Vector2.ONE, "angulo": 0.0, "alfa": 1.0}
	return {"pos": arc.pos, "escala": Vector2(arc.estira, 1.0 / sqrt(arc.estira)), "angulo": arc.angulo, "alfa": 1.0}


func _celebrar(c: Vector2, color: Color) -> void:
	_particulas.append({"tipo": "onda", "t0": _t, "dur": 0.52, "cx": c.x, "cy": c.y, "color": color})
	for i in 6:
		var ang := TAU * i / 6.0 + randf_range(-0.17, 0.17)
		var dist := 24.0 + randf() * 14.0
		_particulas.append({"tipo": "chispa", "t0": _t, "dur": 0.46 + randf() * 0.14, "cx": c.x, "cy": c.y,
			"color": color, "tx": cos(ang) * dist, "ty": sin(ang) * dist, "r": 2.2 + randf() * 1.8})


# ---------- Dibujo ----------

## Escala y centro: el logo siempre en medio, del mismo tamaño en cualquier pantalla.
func _escala() -> float:
	return minf(ANCHO, _capa.size.x * 0.8) / CAJA.x


func _a_pantalla(p: Vector2) -> Vector2:
	return _capa.size / 2.0 + (p - CENTRO) * _escala()


func _dibujar() -> void:
	if _t < 0.0:
		return
	var k := _escala()
	# Brillo suave detrás del logo al terminar.
	if _brillo > 0.0:
		for par in [[Vector2(175, 140), MORADO], [Vector2(290, 140), AMBAR]]:
			var c := _a_pantalla(par[0])
			var tam := Vector2(230, 150) * k
			_capa.draw_set_transform(Vector2.ZERO)
			_capa.draw_texture_rect(_textura_brillo, Rect2(c - tam / 2.0, tam), false, Color(par[1], 0.22 * _brillo))
	# Ondas y chispas (detrás de los puntos).
	for p in _particulas:
		var u := clampf((_t - p.t0) / p.dur, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - u, 3.0)
		_capa.draw_set_transform(Vector2.ZERO)
		if p.tipo == "onda":
			var r := (11.0 + 27.0 * e) * k
			_capa.draw_arc(_a_pantalla(Vector2(p.cx, p.cy)), r, 0, TAU, 48, Color(p.color, 0.75 * (1.0 - u)), maxf(0.5, 3.0 * (1.0 - u) * k), true)
		else:
			var pos := _a_pantalla(Vector2(p.cx + p.tx * e, p.cy + p.ty * e))
			_capa.draw_circle(pos, p.r * (1.0 - u) * k, Color(p.color, 1.0 - u))
	# Letras.
	for item in LETRAS:
		var clave: String = item[0]
		var t0: float = item[1]
		if _t < t0:
			continue
		var u := clampf((_t - t0) / 0.34, 0.0, 1.0)
		var s := _ease_out_back(u, 1.9)
		var ty := (1.0 - u) * 14.0 * (1.0 - u)
		var esc := Vector2(s, s) * _impacto(clave)
		var piv: Vector2 = PIVOTES[clave]
		var color := Color(_color_logo, minf(1.0, u * 4.0))
		_capa.draw_set_transform(_a_pantalla(piv + Vector2(0, ty)), 0.0, esc * k)
		_letra(clave, piv, color)
	# Puntos.
	var pm := _punto_morado()
	var pa := _punto_ambar()
	for par in [[pm, MORADO], [pa, AMBAR]]:
		var d: Dictionary = par[0]
		if float(d.alfa) <= 0.0:
			continue
		_capa.draw_set_transform(_a_pantalla(d.pos), d.angulo, d.escala * k)
		_capa.draw_circle(Vector2.ZERO, 11.5, Color(par[1], d.alfa))
	_capa.draw_set_transform(Vector2.ZERO)


## Trazos de cada letra (coordenadas del diseño, relativas a su pivote).
func _letra(clave: String, piv: Vector2, color: Color) -> void:
	match clave:
		"p":
			_aro(Vector2(110, 162) - piv, 22, color)
			_palo(Vector2(88, 140) - piv, Vector2(88, 216) - piv, color)
		"l":
			_palo(Vector2(162, 86) - piv, Vector2(162, 184) - piv, color)
		"a":
			_aro(Vector2(216, 162) - piv, 22, color)
			_palo(Vector2(238, 140) - piv, Vector2(238, 184) - piv, color)
		"i1":
			_palo(Vector2(282, 140) - piv, Vector2(282, 184) - piv, color)
		"i2":
			_palo(Vector2(326, 140) - piv, Vector2(326, 184) - piv, color)


func _aro(c: Vector2, r: float, color: Color) -> void:
	_capa.draw_arc(c, r, 0, TAU, 64, color, GROSOR, true)


func _palo(a: Vector2, b: Vector2, color: Color) -> void:
	_capa.draw_line(a, b, color, GROSOR, true)
	_capa.draw_circle(a, GROSOR / 2.0, color)
	_capa.draw_circle(b, GROSOR / 2.0, color)


func terminar() -> void:
	if _hecho:
		return
	_hecho = true
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.4)
	t.tween_callback(func():
		terminada.emit()
		queue_free())


func _input(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	if (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton) and event.is_pressed():
		terminar()
