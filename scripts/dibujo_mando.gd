class_name DibujoMando
extends Control
## El mando de cada consola dibujado con relieve (ilustraciones de Antonio, pasadas a imagen con
## herramientas/mandos/render.py) y, encima, el halo del botón elegido (late) y el de los que se
## pulsan en el mando de verdad (se encienden un momento). Clic en un botón = elegirlo.

signal pulsado(indice: int)

const TAM := Vector2(700, 440)        # coordenadas del dibujo original
## Esquema de Plaii → [dibujo, {nombre del botón en Plaii: id del botón en el dibujo}].
## Sin entrada en el mapa: el nombre en minúsculas.
const DIBUJO := {
	"gb": ["gameboy", {}], "gba": ["gba", {}], "nes": ["nes", {}], "snes": ["snes", {}],
	"md": ["megadrive", {}], "ms": ["mastersystem", {"1": "b1", "2": "b2"}],
	"gg": ["mastersystem", {"1": "b1", "2": "b2"}],
	"ps1": ["psclassic", {"✕": "cruz", "○": "circulo", "□": "cuadrado", "△": "triangulo", "L1": "l1", "R1": "r1", "L2": "l2", "R2": "r2"}],
	"ps2": ["psclassic", {"✕": "cruz", "○": "circulo", "□": "cuadrado", "△": "triangulo", "L1": "l1", "R1": "r1", "L2": "l2", "R2": "r2", "L3": "stickL", "R3": "stickR"}],
	"psp": ["psp", {"✕": "cruz", "○": "circulo", "□": "cuadrado", "△": "triangulo"}],
	"gc": ["gamecube", {}],
	"moderno": ["wiiu", {"Botón inferior": "b", "Botón derecho": "a", "Botón izquierdo": "y", "Botón superior": "x",
		"L1": "l", "R1": "r", "L2": "l", "R2": "r", "L3": "stickL", "R3": "stickR", "Select": "menos", "Start": "mas"}],
	"n64": ["n64", {}], "nds": ["ds3ds", {}], "3ds": ["ds3ds", {"ZL": "l", "ZR": "r"}],
	"dc": ["dreamcast", {}], "saturn": ["saturn", {}],
	"neogeo": ["neogeo", {"Moneda": "select"}],
	"pc": ["pc", {"Espacio": "espacio", "Ctrl": "ctrl", "E": "e", "R": "r", "Shift": "shift", "Tab": "tab", "Esc": "esc",
		"Clic izquierdo": "mouseL", "Clic derecho": "mouseR", "Rueda arriba": "wheel", "Rueda abajo": "wheel", "Botón lateral": "mouseSide"}],
	"arcade": ["arcade", {"1": "b1", "2": "b2", "3": "b3", "4": "b4", "5": "b5", "6": "b6", "Moneda": "coin"}],
}
static var _datos := {}
static var _halo: GradientTexture2D

var consola := ""
var textura: Texture2D
var ids: Array = []          # índice de la lista → id del botón en el dibujo ("" si no está)
var usos: Array = []         # índice de la lista → para qué sirve (del dibujo), o ""
var seleccion := -1
var escuchando := false
var _vivos := {}             # índice → segundos que le quedan encendido
var _t := 0.0


static func datos() -> Dictionary:
	if _datos.is_empty():
		var f := FileAccess.open("res://mandos/mandos.json", FileAccess.READ)
		if f:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_datos = d
	return _datos


## ¿Hay dibujo para este esquema de Plaii?
static func tiene(esquema: String) -> bool:
	return DIBUJO.has(esquema) and datos().has(DIBUJO[esquema][0])


func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	if _halo == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.75))
		_halo = GradientTexture2D.new()
		_halo.gradient = g
		_halo.fill = GradientTexture2D.FILL_RADIAL
		_halo.fill_from = Vector2(0.5, 0.5)
		_halo.fill_to = Vector2(1.0, 0.5)
		_halo.width = 128
		_halo.height = 128


## esquema de Plaii, su lista de botones ([retro, nombre]…) y el elegido.
func poner(esquema: String, lista: Array, p_sel: int, p_escuchando := false) -> void:
	var d: Array = DIBUJO.get(esquema, ["", {}])
	if consola != d[0]:
		consola = d[0]
		textura = load("res://mandos/%s.png" % consola) if consola != "" else null
	var info: Dictionary = datos().get(consola, {})
	var cajas: Dictionary = info.get("cajas", {})
	var botones_dibujo := {}
	for b in info.get("botones", []):
		botones_dibujo[str(b.id)] = b
	ids.clear()
	usos.clear()
	for par in lista:
		var nombre := str(par[1])
		var id := str(d[1].get(nombre, nombre.to_lower()))
		if not cajas.has(id):
			id = ""
		ids.append(id)
		usos.append(str(botones_dibujo[id].uso) if id != "" and botones_dibujo.has(id) else "")
	seleccion = p_sel
	escuchando = p_escuchando
	queue_redraw()


## Enciende un momento el botón (se ha pulsado en el mando de verdad).
func encender(indice: int) -> void:
	_vivos[indice] = 0.35
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	for k in _vivos.keys():
		_vivos[k] -= delta
		if _vivos[k] <= 0:
			_vivos.erase(k)
	if visible:
		queue_redraw()


func _marco() -> Rect2:
	var esc := minf(size.x / TAM.x, size.y / TAM.y)
	var tam := TAM * esc
	return Rect2((size - tam) / 2.0, tam)


func _caja(id: String) -> Rect2:
	var c: Array = datos().get(consola, {}).get("cajas", {}).get(id, [])
	if c.size() < 4:
		return Rect2()
	var m := _marco()
	var esc := m.size.x / TAM.x
	return Rect2(m.position + Vector2(c[0], c[1]) * esc, Vector2(c[2], c[3]) * esc)


func _color(id: String) -> Color:
	var h = datos().get(consola, {}).get("halos", {}).get(id, "#9c9aff")
	return Color(str(h)) if str(h).begins_with("#") else Color("#9c9aff")


func _draw() -> void:
	if textura == null:
		return
	var m := _marco()
	# Halos por debajo del dibujo no se verían: van encima, suaves y en modo «luz».
	draw_texture_rect(textura, m, false)
	for i in _vivos:
		if i < ids.size() and ids[i] != "":
			_brillo(ids[i], _color(ids[i]), 1.0)
	if seleccion >= 0 and seleccion < ids.size() and ids[seleccion] != "":
		var latido := 0.55 + 0.45 * (0.5 + 0.5 * sin(_t * TAU / (0.6 if escuchando else 1.1)))
		_brillo(ids[seleccion], Color("#6d6af5") if escuchando else _color(ids[seleccion]), latido)


func _brillo(id: String, color: Color, fuerza: float) -> void:
	var r := _caja(id)
	if r.size == Vector2.ZERO:
		return
	var grande := r.grow(maxf(r.size.x, r.size.y) * 0.45 + 10)
	draw_texture_rect(_halo, grande, false, Color(color, 0.85 * fuerza))
	# Aro nítido alrededor del botón, para que se vea también sobre fondos claros.
	var centro := r.get_center()
	var radio := maxf(r.size.x, r.size.y) * 0.5 + 4
	if r.size.x > r.size.y * 1.8 or r.size.y > r.size.x * 1.8:
		_rect_redondeado(r.grow(4), Color(Color("#6d6af5"), fuerza))
	else:
		draw_arc(centro, radio, 0, TAU, 48, Color(Color("#6d6af5"), fuerza), 4.0, true)


func _rect_redondeado(r: Rect2, color: Color) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0, 0, 0, 0)
	s.border_color = color
	s.set_border_width_all(4)
	s.set_corner_radius_all(int(minf(r.size.x, r.size.y) / 2))
	draw_style_box(s, r)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var mejor := -1
		var area := INF
		for i in ids.size():
			if ids[i] == "":
				continue
			var r := _caja(ids[i]).grow(6)
			if r.has_point(event.position) and r.get_area() < area:
				mejor = i
				area = r.get_area()
		if mejor >= 0:
			pulsado.emit(mejor)
			accept_event()
