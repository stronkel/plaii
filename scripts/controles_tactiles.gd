class_name ControlesTactiles
extends Control
## Mando en pantalla para móviles y tabletas sin mando: cruceta (o stick en los sistemas con
## sticks), botones según la consola, L/R, Select/Start y un botón de menú. Multitáctil.
## No tapa la pantalla táctil de DS/3DS: los toques fuera de los botones pasan al juego.

const B := 0
const Y := 1
const SELECT := 2
const START := 3
const ARRIBA := 4
const ABAJO := 5
const IZQUIERDA := 6
const DERECHA := 7
const A := 8
const X := 9
const L := 10
const R := 11
const L2 := 12
const R2 := 13

## Botones de cara por sistema (los que no salen aquí llevan los cuatro).
const DOS := ["gb", "gbc", "nes", "ms", "gg", "pce", "pcecd", "ps1"]
const CON_LR := ["gba", "snes", "nds", "3ds", "ps1", "ps2", "psp", "gc", "wii", "n64", "saturn", "dc", "md"]
const CON_L2R2 := ["ps1", "ps2", "gc", "dc"]

var juego_int: Node
var botones := 0                 # máscara libretro de lo pulsado
var stick := Vector2.ZERO        # stick izquierdo virtual (sistemas analógicos)
var _analogico := false
var _zonas: Array = []           # [{id, centro, radio, texto}] en coordenadas locales
var _toques := {}                # índice → id de zona (o "cruz"/"stick")
var _pos_toques := {}            # índice → posición
var _cruz := {"centro": Vector2.ZERO, "radio": 0.0}


static func activos() -> bool:
	match str(Config.obtener(["interfaz", "tactil_pantalla"], "auto")):
		"si": return true
		"no": return false
	return PerfilDispositivo.tactil_sin_mando()


func _init(p_juego: Node, sistema_id: String, analogico: bool) -> void:
	juego_int = p_juego
	_analogico = analogico
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 4
	set_meta("sistema", sistema_id)
	resized.connect(_colocar)


func _colocar() -> void:
	var s := size
	var u := minf(s.x, s.y) / 9.0      # unidad: tamaño de un botón
	var sis: String = get_meta("sistema")
	_zonas.clear()
	_cruz = {"centro": Vector2(u * 2.0, s.y - u * 2.4), "radio": u * 1.5}
	var cara := Vector2(s.x - u * 2.0, s.y - u * 2.4)
	if sis in DOS:
		_zonas.append({"id": B, "centro": cara + Vector2(-u * 0.7, u * 0.45), "radio": u * 0.62, "texto": "B"})
		_zonas.append({"id": A, "centro": cara + Vector2(u * 0.7, -u * 0.45), "radio": u * 0.62, "texto": "A"})
	else:
		_zonas.append({"id": X, "centro": cara + Vector2(0, -u * 1.05), "radio": u * 0.55, "texto": "X"})
		_zonas.append({"id": Y, "centro": cara + Vector2(-u * 1.05, 0), "radio": u * 0.55, "texto": "Y"})
		_zonas.append({"id": A, "centro": cara + Vector2(u * 1.05, 0), "radio": u * 0.55, "texto": "A"})
		_zonas.append({"id": B, "centro": cara + Vector2(0, u * 1.05), "radio": u * 0.55, "texto": "B"})
	if sis in CON_LR:
		_zonas.append({"id": L, "centro": Vector2(u * 1.1, u * 1.0), "radio": u * 0.6, "texto": "L"})
		_zonas.append({"id": R, "centro": Vector2(s.x - u * 1.1, u * 1.0), "radio": u * 0.6, "texto": "R"})
	if sis in CON_L2R2:
		_zonas.append({"id": L2, "centro": Vector2(u * 2.5, u * 0.8), "radio": u * 0.5, "texto": "L2"})
		_zonas.append({"id": R2, "centro": Vector2(s.x - u * 2.5, u * 0.8), "radio": u * 0.5, "texto": "R2"})
	_zonas.append({"id": SELECT, "centro": Vector2(s.x / 2 - u * 0.8, s.y - u * 0.55), "radio": u * 0.38, "texto": "Sel"})
	_zonas.append({"id": START, "centro": Vector2(s.x / 2 + u * 0.8, s.y - u * 0.55), "radio": u * 0.38, "texto": "Start"})
	_zonas.append({"id": "menu", "centro": Vector2(s.x / 2, u * 0.55), "radio": u * 0.4, "texto": "≡"})
	queue_redraw()


func _input(event: InputEvent) -> void:
	if juego_int.pausado:
		return
	var indice := -1
	var pos := Vector2.ZERO
	var pulsado := false
	if event is InputEventScreenTouch:
		indice = event.index
		pos = event.position
		pulsado = event.pressed
	elif event is InputEventScreenDrag:
		indice = event.index
		pos = event.position
		pulsado = true
	else:
		return
	pos = get_global_transform_with_canvas().affine_inverse() * pos
	if not pulsado:
		var antes = _toques.get(indice)
		_toques.erase(indice)
		_pos_toques.erase(indice)
		if antes is String and antes == "menu":
			juego_int.pausar()
		_recalcular()
		return
	if not _toques.has(indice):
		var z = _zona_en(pos)
		if z == null:
			return    # fuera de los botones: sigue al juego (táctil de DS)
		_toques[indice] = z
	_pos_toques[indice] = pos
	get_viewport().set_input_as_handled()
	_recalcular()


func _zona_en(pos: Vector2) -> Variant:
	if pos.distance_to(_cruz.centro) <= _cruz.radio * 1.15:
		return "stick" if _analogico else "cruz"
	for z in _zonas:
		if pos.distance_to(z.centro) <= z.radio * 1.2:
			return z.id
	return null


func _recalcular() -> void:
	botones = 0
	stick = Vector2.ZERO
	for i in _toques:
		var z = _toques[i]
		if z is int:
			botones |= 1 << z
		elif z == "cruz" or z == "stick":
			var v: Vector2 = (_pos_toques[i] - _cruz.centro) / _cruz.radio
			if z == "stick":
				stick = v.limit_length(1.0)
			elif v.length() > 0.25:
				var ang := v.angle()
				# 8 direcciones (diagonales incluidas)
				if absf(ang) < PI * 3 / 8: botones |= 1 << DERECHA
				if absf(ang) > PI * 5 / 8: botones |= 1 << IZQUIERDA
				if ang > PI / 8 and ang < PI * 7 / 8: botones |= 1 << ABAJO
				if ang < -PI / 8 and ang > -PI * 7 / 8: botones |= 1 << ARRIBA
	queue_redraw()


func _draw() -> void:
	var base := Color(1, 1, 1, 0.16)
	var borde := Color(1, 1, 1, 0.45)
	var fuente := ThemeDB.fallback_font
	draw_circle(_cruz.centro, _cruz.radio, base)
	draw_arc(_cruz.centro, _cruz.radio, 0, TAU, 48, borde, 2.0)
	if _analogico:
		draw_circle(_cruz.centro + stick * _cruz.radio * 0.6, _cruz.radio * 0.42, Color(1, 1, 1, 0.4))
	else:
		var r: float = _cruz.radio
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var bit: int = {Vector2.UP: ARRIBA, Vector2.DOWN: ABAJO, Vector2.LEFT: IZQUIERDA, Vector2.RIGHT: DERECHA}[d]
			var c := Color(1, 1, 1, 0.6 if botones & (1 << bit) else 0.3)
			draw_rect(Rect2(_cruz.centro + d * r * 0.55 - Vector2(r, r) * 0.22, Vector2(r, r) * 0.44), c)
	for z in _zonas:
		var on: bool = z.id is int and bool(botones & (1 << z.id))
		draw_circle(z.centro, z.radio, Color(1, 1, 1, 0.42 if on else 0.16))
		draw_arc(z.centro, z.radio, 0, TAU, 40, borde, 2.0)
		var t: int = int(z.radio * 0.7)
		var ancho := fuente.get_string_size(z.texto, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x
		draw_string(fuente, z.centro + Vector2(-ancho / 2, t * 0.35), z.texto, HORIZONTAL_ALIGNMENT_LEFT, -1, t, Color(1, 1, 1, 0.85))
