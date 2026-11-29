class_name EsquemaMando
extends Control
## Dibujo esquemático (propio, sin marcas) del mando de cada consola, con cada botón y el botón del
## mando del usuario asignado a él. Lienzo de 440×250 escalado al tamaño del control.

signal pulsado(indice: int)

const LIENZO := Vector2(440, 250)
const GRIS := Color("#3a4152")
const CUERPO := Color("#ffffff")

## Formas: «c» círculo [centro, radio] · «p» píldora [centro, ancho, alto] · «h» hombro [Rect2]
const DISENOS := {
	"gb": {
		"cuerpo": [["rect", Rect2(140, 4, 160, 242), 16]],
		"pantalla": Rect2(160, 22, 120, 92), "cruceta": Vector2(182, 162),
		"botones": {Mandos.B: ["c", Vector2(238, 176), 15], Mandos.A: ["c", Vector2(272, 158), 15],
			Mandos.SELECT: ["p", Vector2(198, 218), 26, 9], Mandos.START: ["p", Vector2(234, 218), 26, 9]},
	},
	"gba": {
		"hombros": {Mandos.L: Rect2(52, 26, 96, 26), Mandos.R: Rect2(292, 26, 96, 26)},
		"cuerpo": [["rect", Rect2(36, 42, 368, 168), 62]],
		"pantalla": Rect2(140, 62, 160, 112), "cruceta": Vector2(90, 108),
		"botones": {Mandos.A: ["c", Vector2(362, 98), 15], Mandos.B: ["c", Vector2(330, 124), 15],
			Mandos.START: ["p", Vector2(90, 162), 24, 9], Mandos.SELECT: ["p", Vector2(90, 186), 24, 9],
			Mandos.L: ["h", Rect2(52, 26, 96, 26)], Mandos.R: ["h", Rect2(292, 26, 96, 26)]},
	},
	"nes": {
		"cuerpo": [["rect", Rect2(28, 64, 384, 126), 10]],
		"cruceta": Vector2(96, 127),
		"botones": {Mandos.SELECT: ["p", Vector2(192, 146), 34, 11], Mandos.START: ["p", Vector2(244, 146), 34, 11],
			Mandos.B: ["c", Vector2(312, 142), 19], Mandos.A: ["c", Vector2(364, 142), 19]},
	},
	"snes": {
		"hombros": {Mandos.L: Rect2(48, 34, 116, 28), Mandos.R: Rect2(276, 34, 116, 28)},
		"cuerpo": [["circulo", Vector2(112, 132), 82], ["circulo", Vector2(328, 132), 82], ["rect", Rect2(112, 50, 216, 164), 0]],
		"cruceta": Vector2(112, 132),
		"botones": {Mandos.X: ["c", Vector2(328, 98), 17], Mandos.A: ["c", Vector2(362, 132), 17],
			Mandos.B: ["c", Vector2(328, 166), 17], Mandos.Y: ["c", Vector2(294, 132), 17],
			Mandos.SELECT: ["p", Vector2(196, 142), 28, 10], Mandos.START: ["p", Vector2(244, 142), 28, 10],
			Mandos.L: ["h", Rect2(48, 34, 116, 28)], Mandos.R: ["h", Rect2(276, 34, 116, 28)]},
	},
	"ms": {
		"cuerpo": [["rect", Rect2(28, 64, 384, 126), 10]],
		"cruceta": Vector2(100, 127),
		"botones": {Mandos.B: ["c", Vector2(300, 138), 19], Mandos.A: ["c", Vector2(352, 138), 19],
			Mandos.START: ["p", Vector2(212, 104), 30, 10]},
	},
	"gg": {
		"cuerpo": [["rect", Rect2(20, 42, 400, 170), 70]],
		"pantalla": Rect2(138, 58, 164, 124), "cruceta": Vector2(80, 124),
		"botones": {Mandos.B: ["c", Vector2(330, 140), 16], Mandos.A: ["c", Vector2(380, 112), 16],
			Mandos.START: ["p", Vector2(360, 178), 30, 10]},
	},
	"pce": {
		"cuerpo": [["rect", Rect2(40, 64, 360, 130), 30]],
		"cruceta": Vector2(110, 130),
		"botones": {Mandos.SELECT: ["p", Vector2(198, 150), 30, 10], Mandos.START: ["p", Vector2(244, 150), 30, 10],
			Mandos.B: ["c", Vector2(300, 142), 19], Mandos.A: ["c", Vector2(350, 142), 19]},
	},
	"ps1": {
		"hombros": {Mandos.L2: Rect2(60, 14, 96, 22), Mandos.L: Rect2(56, 38, 104, 24),
			Mandos.R2: Rect2(284, 14, 96, 22), Mandos.R: Rect2(280, 38, 104, 24)},
		"cuerpo": [["circulo", Vector2(112, 146), 80], ["circulo", Vector2(328, 146), 80], ["rect", Rect2(112, 62, 216, 150), 0]],
		"cruceta": Vector2(112, 140),
		"botones": {Mandos.X: ["c", Vector2(328, 106), 16], Mandos.A: ["c", Vector2(362, 140), 16],
			Mandos.B: ["c", Vector2(328, 174), 16], Mandos.Y: ["c", Vector2(294, 140), 16],
			Mandos.SELECT: ["p", Vector2(196, 144), 26, 10], Mandos.START: ["p", Vector2(244, 144), 26, 10],
			Mandos.L: ["h", Rect2(56, 38, 104, 24)], Mandos.R: ["h", Rect2(280, 38, 104, 24)],
			Mandos.L2: ["h", Rect2(60, 14, 96, 22)], Mandos.R2: ["h", Rect2(284, 14, 96, 22)]},
	},
	"ps2": {
		"hombros": {Mandos.L2: Rect2(60, 14, 96, 22), Mandos.L: Rect2(56, 38, 104, 24),
			Mandos.R2: Rect2(284, 14, 96, 22), Mandos.R: Rect2(280, 38, 104, 24)},
		"cuerpo": [["circulo", Vector2(112, 146), 80], ["circulo", Vector2(328, 146), 80], ["rect", Rect2(112, 62, 216, 150), 0]],
		"cruceta": Vector2(112, 128),
		"botones": {Mandos.X: ["c", Vector2(328, 96), 15], Mandos.A: ["c", Vector2(360, 128), 15],
			Mandos.B: ["c", Vector2(328, 160), 15], Mandos.Y: ["c", Vector2(296, 128), 15],
			Mandos.SELECT: ["p", Vector2(196, 120), 26, 10], Mandos.START: ["p", Vector2(244, 120), 26, 10],
			Mandos.L3: ["c", Vector2(176, 186), 20], Mandos.R3: ["c", Vector2(264, 186), 20],
			Mandos.L: ["h", Rect2(56, 38, 104, 24)], Mandos.R: ["h", Rect2(280, 38, 104, 24)],
			Mandos.L2: ["h", Rect2(60, 14, 96, 22)], Mandos.R2: ["h", Rect2(284, 14, 96, 22)]},
	},
	"gc": {
		"hombros": {Mandos.L2: Rect2(56, 26, 104, 24), Mandos.R2: Rect2(280, 26, 104, 24), Mandos.R: Rect2(300, 52, 70, 14)},
		"cuerpo": [["circulo", Vector2(112, 146), 80], ["circulo", Vector2(328, 146), 80], ["rect", Rect2(112, 62, 216, 150), 0]],
		"cruceta": Vector2(170, 186),
		# Stick de control (izquierdo del mando) y stick C (derecho).
		"palancas": [[Vector2(100, 128), 24, GRIS, "Stick"], [Vector2(270, 188), 18, Color("#e0b02f"), "C"]],
		"botones": {Mandos.B: ["c", Vector2(336, 136), 23], Mandos.Y: ["c", Vector2(296, 170), 13],
			Mandos.A: ["c", Vector2(376, 118), 14], Mandos.X: ["c", Vector2(326, 94), 14],
			Mandos.START: ["c", Vector2(220, 130), 10],
			Mandos.L2: ["h", Rect2(56, 26, 104, 24)], Mandos.R2: ["h", Rect2(280, 26, 104, 24)],
			Mandos.R: ["h", Rect2(300, 52, 70, 14)]},
	},
	"moderno": {
		"hombros": {Mandos.L2: Rect2(60, 14, 96, 22), Mandos.L: Rect2(56, 38, 104, 24),
			Mandos.R2: Rect2(284, 14, 96, 22), Mandos.R: Rect2(280, 38, 104, 24)},
		"cuerpo": [["circulo", Vector2(112, 146), 80], ["circulo", Vector2(328, 146), 80], ["rect", Rect2(112, 62, 216, 150), 0]],
		"cruceta": Vector2(170, 180),
		"botones": {Mandos.X: ["c", Vector2(328, 96), 15], Mandos.A: ["c", Vector2(360, 128), 15],
			Mandos.B: ["c", Vector2(328, 160), 15], Mandos.Y: ["c", Vector2(296, 128), 15],
			Mandos.SELECT: ["p", Vector2(196, 110), 26, 10], Mandos.START: ["p", Vector2(244, 110), 26, 10],
			Mandos.L3: ["c", Vector2(100, 128), 22], Mandos.R3: ["c", Vector2(270, 186), 20],
			Mandos.L: ["h", Rect2(56, 38, 104, 24)], Mandos.R: ["h", Rect2(280, 38, 104, 24)],
			Mandos.L2: ["h", Rect2(60, 14, 96, 22)], Mandos.R2: ["h", Rect2(284, 14, 96, 22)]},
	},
	"psp": {
		"hombros": {Mandos.L: Rect2(40, 34, 110, 20), Mandos.R: Rect2(290, 34, 110, 20)},
		"cuerpo": [["rect", Rect2(20, 56, 400, 150), 70]],
		"pantalla": Rect2(120, 70, 200, 116), "cruceta": Vector2(72, 112),
		"botones": {Mandos.X: ["c", Vector2(368, 92), 13], Mandos.A: ["c", Vector2(396, 120), 13],
			Mandos.B: ["c", Vector2(368, 148), 13], Mandos.Y: ["c", Vector2(340, 120), 13],
			Mandos.SELECT: ["p", Vector2(250, 196), 24, 9], Mandos.START: ["p", Vector2(290, 196), 24, 9],
			Mandos.L: ["h", Rect2(40, 34, 110, 20)], Mandos.R: ["h", Rect2(290, 34, 110, 20)]},
	},
	"n64": {
		"hombros": {Mandos.L: Rect2(40, 30, 100, 20), Mandos.R: Rect2(300, 30, 100, 20)},
		"cuerpo": [["circulo", Vector2(90, 120), 62], ["circulo", Vector2(350, 120), 62], ["rect", Rect2(150, 60, 140, 170), 40], ["rect", Rect2(70, 52, 300, 90), 30]],
		"cruceta": Vector2(88, 118),
		"botones": {Mandos.B: ["c", Vector2(330, 140), 17], Mandos.Y: ["c", Vector2(300, 112), 14],
			Mandos.START: ["c", Vector2(220, 96), 11], Mandos.L2: ["p", Vector2(220, 200), 40, 12],
			Mandos.L: ["h", Rect2(40, 30, 100, 20)], Mandos.R: ["h", Rect2(300, 30, 100, 20)]},
	},
	"nds": {
		"hombros": {Mandos.L: Rect2(40, 30, 110, 20), Mandos.R: Rect2(290, 30, 110, 20)},
		"cuerpo": [["rect", Rect2(30, 54, 380, 170), 24]],
		"pantalla": Rect2(150, 70, 140, 140), "cruceta": Vector2(86, 120),
		"botones": {Mandos.X: ["c", Vector2(354, 96), 13], Mandos.A: ["c", Vector2(380, 122), 13],
			Mandos.B: ["c", Vector2(354, 148), 13], Mandos.Y: ["c", Vector2(328, 122), 13],
			Mandos.SELECT: ["p", Vector2(340, 192), 22, 9], Mandos.START: ["p", Vector2(374, 192), 22, 9],
			Mandos.L: ["h", Rect2(40, 30, 110, 20)], Mandos.R: ["h", Rect2(290, 30, 110, 20)]},
	},
	"3ds": {
		"hombros": {Mandos.L2: Rect2(60, 12, 80, 18), Mandos.L: Rect2(40, 34, 110, 18),
			Mandos.R2: Rect2(300, 12, 80, 18), Mandos.R: Rect2(290, 34, 110, 18)},
		"cuerpo": [["rect", Rect2(30, 56, 380, 170), 24]],
		"pantalla": Rect2(150, 72, 140, 140), "cruceta": Vector2(86, 150),
		"botones": {Mandos.X: ["c", Vector2(354, 94), 13], Mandos.A: ["c", Vector2(380, 120), 13],
			Mandos.B: ["c", Vector2(354, 146), 13], Mandos.Y: ["c", Vector2(328, 120), 13],
			Mandos.SELECT: ["p", Vector2(340, 194), 22, 9], Mandos.START: ["p", Vector2(374, 194), 22, 9],
			Mandos.L: ["h", Rect2(40, 34, 110, 18)], Mandos.R: ["h", Rect2(290, 34, 110, 18)],
			Mandos.L2: ["h", Rect2(60, 12, 80, 18)], Mandos.R2: ["h", Rect2(300, 12, 80, 18)]},
	},
	"dc": {
		"hombros": {Mandos.L2: Rect2(70, 24, 100, 24), Mandos.R2: Rect2(270, 24, 100, 24)},
		"cuerpo": [["circulo", Vector2(120, 140), 74], ["circulo", Vector2(320, 140), 74], ["rect", Rect2(120, 64, 200, 150), 30]],
		"pantalla": Rect2(180, 70, 80, 54), "cruceta": Vector2(110, 160),
		"botones": {Mandos.X: ["c", Vector2(330, 100), 14], Mandos.A: ["c", Vector2(360, 128), 14],
			Mandos.B: ["c", Vector2(330, 156), 14], Mandos.Y: ["c", Vector2(300, 128), 14],
			Mandos.START: ["c", Vector2(220, 170), 10],
			Mandos.L2: ["h", Rect2(70, 24, 100, 24)], Mandos.R2: ["h", Rect2(270, 24, 100, 24)]},
	},
	"saturn": {
		"hombros": {Mandos.L2: Rect2(60, 30, 100, 20), Mandos.R2: Rect2(280, 30, 100, 20)},
		"cuerpo": [["rect", Rect2(26, 52, 388, 150), 72]],
		"cruceta": Vector2(104, 128),
		"botones": {Mandos.START: ["p", Vector2(220, 150), 30, 10],
			Mandos.Y: ["c", Vector2(282, 152), 16], Mandos.B: ["c", Vector2(322, 140), 16], Mandos.A: ["c", Vector2(362, 128), 16],
			Mandos.X: ["c", Vector2(276, 112), 12], Mandos.L: ["c", Vector2(312, 100), 12], Mandos.R: ["c", Vector2(348, 88), 12],
			Mandos.L2: ["h", Rect2(60, 30, 100, 20)], Mandos.R2: ["h", Rect2(280, 30, 100, 20)]},
	},
	"neogeo": {
		"cuerpo": [["rect", Rect2(26, 60, 388, 140), 20]],
		"cruceta": Vector2(100, 130),
		"botones": {Mandos.B: ["c", Vector2(250, 150), 18], Mandos.A: ["c", Vector2(296, 136), 18],
			Mandos.Y: ["c", Vector2(342, 126), 18], Mandos.X: ["c", Vector2(388, 120), 18],
			Mandos.SELECT: ["p", Vector2(190, 90), 28, 10], Mandos.START: ["p", Vector2(236, 90), 28, 10]},
	},
	"arcade": {
		"cuerpo": [["rect", Rect2(20, 60, 400, 150), 18]],
		"cruceta": Vector2(96, 135),
		"botones": {Mandos.B: ["c", Vector2(250, 165), 17], Mandos.A: ["c", Vector2(294, 158), 17], Mandos.R: ["c", Vector2(338, 152), 17],
			Mandos.Y: ["c", Vector2(250, 120), 17], Mandos.X: ["c", Vector2(294, 113), 17], Mandos.L: ["c", Vector2(338, 107), 17],
			Mandos.SELECT: ["p", Vector2(380, 80), 28, 10], Mandos.START: ["p", Vector2(380, 180), 28, 10]},
	},
	"md": {
		"cuerpo": [["rect", Rect2(26, 52, 388, 150), 72]],
		"cruceta": Vector2(110, 128),
		"botones": {Mandos.START: ["p", Vector2(220, 96), 30, 11],
			Mandos.Y: ["c", Vector2(282, 146), 18], Mandos.B: ["c", Vector2(326, 134), 18], Mandos.A: ["c", Vector2(370, 122), 18],
			Mandos.X: ["p", Vector2(326, 182), 30, 10]},
	},
}

var esquema := "snes"
var tipo := "xbox"
var seleccion := 0          # índice en Mandos.botones_esquema(esquema)
var escuchando := false


func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	resized.connect(queue_redraw)


func poner(p_esquema: String, p_tipo: String, p_sel: int, p_escuchando := false) -> void:
	esquema = p_esquema
	tipo = p_tipo
	seleccion = p_sel
	escuchando = p_escuchando
	queue_redraw()


func _escala() -> float:
	return minf(size.x / LIENZO.x, size.y / LIENZO.y)


func _origen() -> Vector2:
	return (size - LIENZO * _escala()) / 2


func _p(v: Vector2) -> Vector2:
	return _origen() + v * _escala()


func _r(r: Rect2) -> Rect2:
	return Rect2(_p(r.position), r.size * _escala())


func _caja(r: Rect2, color: Color, radio: float, borde := Color.TRANSPARENT, grosor := 0.0) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(int(radio * _escala()))
	s.anti_aliasing = true
	if grosor > 0:
		s.border_color = borde
		s.set_border_width_all(int(grosor))
	draw_style_box(s, _r(r))


func _texto(centro: Vector2, texto: String, tam: int, color: Color) -> void:
	var f := get_theme_default_font()
	var t := int(tam * _escala())
	var ancho := f.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x
	draw_string(f, _p(centro) - Vector2(ancho / 2, -t * 0.35), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, t, color)


func _draw() -> void:
	var d: Dictionary = DISENOS[esquema]
	var lista: Array = Mandos.botones_esquema(esquema)
	var sel_retro: int = lista[seleccion][0] if seleccion < lista.size() else -1
	# Hombros (detrás del cuerpo)
	for retro in d.get("hombros", {}):
		var activo: bool = retro == sel_retro
		_caja(d.hombros[retro], Tema.ACENTO if activo else Color("#d9dde8"), 12)
	# Cuerpo con sombra suave
	for forma in d.cuerpo:
		if forma[0] == "rect":
			_caja(Rect2(forma[1].position + Vector2(0, 5), forma[1].size), Color(0, 0, 0, 0.08), forma[2])
		else:
			draw_circle(_p(forma[1] + Vector2(0, 5)), forma[2] * _escala(), Color(0, 0, 0, 0.08))
	for forma in d.cuerpo:
		if forma[0] == "rect":
			_caja(forma[1], CUERPO, forma[2])
		else:
			draw_circle(_p(forma[1]), forma[2] * _escala(), CUERPO)
	if d.has("pantalla"):
		_caja(d.pantalla, Color("#2b3140"), 8)
		_caja(d.pantalla.grow(-10), Color("#9aa6c4"), 4)
	# Palancas analógicas (dibujo: no se reasignan; van a los sticks del mando del usuario).
	for pal in d.get("palancas", []):
		draw_circle(_p(pal[0]), (pal[1] + 4) * _escala(), Color("#d9dde8"))
		draw_circle(_p(pal[0]), pal[1] * _escala(), pal[2])
		_texto(pal[0], pal[3], 10, Color.WHITE)
	# Cruceta
	var c: Vector2 = d.cruceta
	_caja(Rect2(c - Vector2(30, 10), Vector2(60, 20)), GRIS, 4)
	_caja(Rect2(c - Vector2(10, 30), Vector2(20, 60)), GRIS, 4)
	# Botones
	for i in lista.size():
		var retro: int = lista[i][0]
		var nombre: String = lista[i][1]
		var forma: Array = _forma(d, retro)
		var activo: bool = i == seleccion
		var fondo := Tema.ACENTO if activo else GRIS
		var centro: Vector2
		match forma[0]:
			"c":
				centro = forma[1]
				draw_circle(_p(centro), (forma[2] + (4 if activo else 0)) * _escala(), Tema.ACENTO if activo else Color.TRANSPARENT)
				draw_circle(_p(centro), forma[2] * _escala(), fondo if not activo else GRIS)
				_texto(centro, nombre, 13 if nombre.length() == 1 else 9, Color.WHITE)
			"p":
				centro = forma[1]
				var r := Rect2(centro - Vector2(forma[2], forma[3]) / 2, Vector2(forma[2], forma[3]))
				_caja(r, GRIS, forma[3] / 2, Tema.ACENTO, 3.0 if activo else 0.0)
				_texto(centro + Vector2(0, forma[3] / 2 + 9), nombre, 9, Tema.TEXTO_SUAVE)
			"h":
				centro = forma[1].get_center()
				_texto(centro, nombre, 12, Color.WHITE if activo else Tema.TEXTO)
		_chip(centro, forma, retro, activo)


## Forma de un botón; «Captura» no está en la consola: botoncito propio en la esquina inferior derecha.
static func _forma(d: Dictionary, retro: int) -> Array:
	if d.botones.has(retro):
		return d.botones[retro]
	return ["c", Vector2(414, 226), 11]


## Etiqueta con el botón del mando del usuario asignado (o «—»), encima del botón.
func _chip(centro: Vector2, forma: Array, retro: int, activo: bool) -> void:
	var fisicos := Mandos.botones_de(esquema, tipo, retro)
	var texto := " ".join(fisicos.map(func(b): return Mandos.etiqueta_boton(b, tipo))) if not fisicos.is_empty() else "—"
	if activo and escuchando:
		texto = "…"
	var arriba := 0.0
	match forma[0]:
		"c": arriba = forma[2] + 16
		"p": arriba = forma[3] / 2 + 32
		"h": arriba = forma[1].size.y / 2 + 12   # encima del hombro
	var pos := centro - Vector2(0, arriba)
	if forma[0] == "p":
		pos = centro + Vector2(0, forma[3] / 2 + 26)
	elif forma[0] == "h":
		var r: Rect2 = forma[1]
		pos = Vector2(r.position.x - 26, r.get_center().y) if r.get_center().x < LIENZO.x / 2 \
			else Vector2(r.end.x + 26, r.get_center().y)
	var f := get_theme_default_font()
	var t := int(12 * _escala())
	var ancho := f.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x / _escala() + 14
	var r := Rect2(pos - Vector2(ancho / 2, 10), Vector2(ancho, 20))
	_caja(r, Tema.ACENTO if activo else Color(Tema.ACENTO, 0.14), 10)
	_texto(pos, texto, 12, Color.WHITE if activo else Tema.ACENTO)


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var p: Vector2 = (event.position - _origen()) / _escala()
	var d: Dictionary = DISENOS[esquema]
	var lista: Array = Mandos.botones_esquema(esquema)
	for i in lista.size():
		var forma: Array = _forma(d, lista[i][0])
		var dentro := false
		match forma[0]:
			"c": dentro = p.distance_to(forma[1]) <= forma[2] + 6
			"p": dentro = Rect2(forma[1] - Vector2(forma[2], forma[3]) / 2, Vector2(forma[2], forma[3])).grow(8).has_point(p)
			"h": dentro = forma[1].grow(4).has_point(p)
		if dentro:
			pulsado.emit(i)
			accept_event()
			return
