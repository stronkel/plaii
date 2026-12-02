class_name SelectorConsolas
extends Control
## Biblioteca · elegir consola: carrusel de una en una con el arte de cada consola (iiDB o el tuyo
## en temas/sistemas/<consola>.png; si no, el dibujo de Plaii), sus juegos, horas y unas carátulas.
## ◀▶ consola (mantener = rápido) · ▲ filtro (todas, sobremesa, portátiles, PC) · A entra · B Inicio.

signal elegida(id: String)

const GRANDE := 340.0
const MEDIANA := 190.0
const PEQUENA := 140.0
const FILTROS := ["todas", "sobremesa", "portatil", "pc"]
const NOMBRES_FILTRO := {"todas": "Todas", "sobremesa": "Sobremesa", "portatil": "Portátiles", "pc": "PC y tiendas"}
const PORTATILES := ["gb", "gbc", "gba", "gg", "nds", "3ds", "psp", "psvita", "switch", "switch2"]
const PC := ["windows", "steam", "epic", "gog"]

var app: Node
var ids: Array = []
var sel := 0
var filtro := "todas"
var _tarjetas := {}      # id → Control
var _info: VBoxContainer
var _nombre: Label
var _datos: Label
var _pildoras: HBoxContainer
var _puntos: HBoxContainer
var _fondo: TextureRect
var _fondo_id := ""
static var _heroes := {}
var _redimensionando := false   # al redimensionar no se toca la ayuda (si no, bucle de maquetado)


func _init(p_app: Node) -> void:
	app = p_app
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	# Fondo de la consola elegida (temas/heroes/<id>.*, del paquete de arte), muy suave.
	_fondo = TextureRect.new()
	_fondo.set_anchors_preset(PRESET_FULL_RECT)
	_fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fondo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_fondo.mouse_filter = MOUSE_FILTER_IGNORE
	_fondo.modulate = Color(1, 1, 1, 0)
	add_child(_fondo)
	_pildoras = HBoxContainer.new()
	_pildoras.add_theme_constant_override("separation", 10)
	_pildoras.position = Vector2(40, 6)
	add_child(_pildoras)
	_info = VBoxContainer.new()
	_info.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_info)
	_nombre = Tema.etiqueta(34, Tema.TEXTO, true)
	_nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.add_child(_nombre)
	_datos = Tema.etiqueta(17, Tema.TEXTO_SUAVE, true)
	_datos.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.add_child(_datos)
	_puntos = HBoxContainer.new()
	_puntos.alignment = BoxContainer.ALIGNMENT_CENTER
	_puntos.add_theme_constant_override("separation", 8)
	_info.add_child(_puntos)
	resized.connect(_al_redimensionar)


func _al_redimensionar() -> void:
	_redimensionando = true
	_colocar(false)
	_redimensionando = false


func preparar(elegido := "") -> void:
	var todos: Array = Config.ids_con_juegos()
	ids = todos.filter(func(id): return _pasa(id))
	if ids.is_empty():
		ids = todos
	var i := ids.find(elegido)
	sel = i if i >= 0 else clampi(sel, 0, maxi(ids.size() - 1, 0))
	for t in _tarjetas.values():
		t.queue_free()
	_tarjetas.clear()
	for id in ids:
		var p := PanelContainer.new()
		p.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		p.add_theme_stylebox_override("panel", Emblemas.preparar_panel(p, Tema.caja(Tema.SUPERFICIE, 30, 8), id, GRANDE))
		p.size = Vector2(GRANDE, GRANDE)
		p.pivot_offset = p.size / 2
		var dentro := Control.new()
		dentro.mouse_filter = MOUSE_FILTER_IGNORE
		p.add_child(dentro)
		Emblemas.llenar(dentro, id, GRANDE)
		var c: String = id
		Tema.clicable(p, func():
			if ids.find(c) == sel:
				elegida.emit(c)
			else:
				sel = ids.find(c)
				_colocar(true))
		add_child(p)
		_tarjetas[id] = p
	_pintar_pildoras()
	_colocar(false)


func _pasa(id: String) -> bool:
	match filtro:
		"portatil":
			return id in PORTATILES
		"pc":
			return id in PC
		"sobremesa":
			return not id in PORTATILES and not id in PC
	return true


func _pintar_pildoras() -> void:
	for c in _pildoras.get_children():
		c.queue_free()
	for f in FILTROS:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", Tema.pildora(Tema.ACENTO if f == filtro else Tema.SUPERFICIE, 18, 4))
		var l := Tema.etiqueta(15, Color.WHITE if f == filtro else Tema.TEXTO, true)
		l.text = NOMBRES_FILTRO[f]
		p.add_child(l)
		var ff: String = f
		Tema.clicable(p, func(): _poner_filtro(ff))
		_pildoras.add_child(p)


func _poner_filtro(f: String) -> void:
	var actual: String = ids[sel] if sel < ids.size() else ""
	filtro = f
	preparar(actual)


## Coloca las tarjetas: la elegida en grande en el centro y las vecinas más pequeñas a los lados.
static func heroe(id: String) -> Texture2D:
	if _heroes.has(id):
		return _heroes[id]
	var t: Texture2D = null
	for ext in ["jpg", "png", "webp"]:
		var r := PaqueteArte.dir_temas().path_join("heroes/%s.%s" % [id, ext])
		if FileAccess.file_exists(r):
			var img := Image.load_from_file(r)
			if img:
				if img.get_width() > 1920:
					img.resize(1920, int(1920.0 * img.get_height() / img.get_width()))
				t = ImageTexture.create_from_image(img)
			break
	if t == null:
		t = Emblemas.incluida("heroes", id)
	_heroes[id] = t
	return t


## Sin fondo propio de la consola: el arte (hero o banner) del último juego jugado de esa consola
## o, si no, del primero que lo tenga. Así ninguna consola se queda sin fondo.
static var _de_juego := {}


func _fondo_de(id: String) -> Texture2D:
	var t := heroe(id)
	if t != null:
		return t
	if _de_juego.has(id):
		return _de_juego[id]
	var lista: Array = []
	var por_ruta := {}
	for j in Indice.cargar(id):
		por_ruta[str(j.get("ruta", ""))] = j
	for r in Actividad.recientes(80):
		if r.sistema == id and por_ruta.has(r.ruta):
			lista.append(por_ruta[r.ruta])
	lista.append_array(Indice.cargar(id).slice(0, 24))
	for j in lista:
		for tipo in ["hero", "banner"]:
			var ruta: String = app.medios._buscar_local(id, j, tipo)
			if ruta == "":
				continue
			var img := Image.load_from_file(ruta)
			if img == null:
				continue
			if img.get_width() > 1920:
				img.resize(1920, int(1920.0 * img.get_height() / img.get_width()))
			t = ImageTexture.create_from_image(img)
			_de_juego[id] = t
			return t
	_de_juego[id] = null
	return null


func _poner_fondo(id: String) -> void:
	if id == _fondo_id:
		return
	_fondo_id = id
	var t := _fondo_de(id)
	var tw := _fondo.create_tween()
	tw.tween_property(_fondo, "modulate:a", 0.0, 0.12)
	tw.tween_callback(func(): _fondo.texture = t)
	if t:
		tw.tween_property(_fondo, "modulate:a", 0.22, 0.3)


func _colocar(animar: bool) -> void:
	if ids.is_empty():
		return
	var centro := Vector2(size.x / 2, size.y * 0.42)
	for i in ids.size():
		var t: Control = _tarjetas[ids[i]]
		var d := i - sel
		var lado := GRANDE if d == 0 else (MEDIANA if absi(d) == 1 else PEQUENA)
		var esc := lado / GRANDE
		var x := 0.0
		if d != 0:
			x = signf(d) * (GRANDE / 2 + 30 + MEDIANA / 2)
			if absi(d) >= 2:
				x += signf(d) * ((absi(d) - 1) * (PEQUENA + 26) + (MEDIANA - PEQUENA) / 2)
		var pos := centro + Vector2(x, 0) - Vector2(GRANDE, GRANDE) / 2
		var visible_ya := absi(d) <= 3
		t.visible = visible_ya
		t.z_index = 10 - absi(d)
		var mod := Color(1, 1, 1, 1.0 if d == 0 else (0.8 if absi(d) == 1 else 0.5))
		var s := Tema.caja(Tema.SUPERFICIE, 30, 14 if d == 0 else 6)
		if d == 0:
			s.border_color = Tema.ACENTO
			s.set_border_width_all(6)
		t.add_theme_stylebox_override("panel", Emblemas.preparar_panel(t, s, ids[i], GRANDE))
		if animar and visible_ya:
			var tw := t.create_tween().set_parallel()
			tw.tween_property(t, "position", pos, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(t, "scale", Vector2.ONE * esc, 0.18)
			tw.tween_property(t, "modulate", mod, 0.18)
		else:
			t.position = pos
			t.scale = Vector2.ONE * esc
			t.modulate = mod
	var id: String = ids[sel]
	_poner_fondo(id)
	_nombre.text = str(Config.sistemas.get(id, {}).get("nombre", id))
	var n := Indice.cuantos(id)
	var segundos := 0
	for j in Indice.ver(id):
		segundos += int(Actividad.de_juego(id, j.ruta).total)
	_datos.text = "%d juegos%s" % [n, (" · " + Actividad.duracion(segundos) + " jugadas") if segundos > 0 else ""]
	_info.size = Vector2(size.x, 120)
	_info.position = Vector2(0, centro.y + GRANDE / 2 + 18)
	for c in _puntos.get_children():
		c.queue_free()
	for i in ids.size():
		var p := Panel.new()
		p.custom_minimum_size = Vector2(26 if i == sel else 10, 10)
		p.add_theme_stylebox_override("panel", Tema.caja(Tema.ACENTO if i == sel else Tema.TEXTO_TENUE, 5, 0))
		_puntos.add_child(p)
	if app and not _redimensionando:
		app.actualizar_ayuda()


func elegido() -> String:
	return ids[sel] if sel < ids.size() else ""


func mover(d: Vector2i) -> void:
	if d.x != 0 and not ids.is_empty():
		sel = wrapi(sel + d.x, 0, ids.size())
		_colocar(true)
	elif d.y < 0:
		_poner_filtro(FILTROS[wrapi(FILTROS.find(filtro) + 1, 0, FILTROS.size())])
