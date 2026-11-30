class_name SelectorImagenJuego
extends Control
## Foto de perfil a partir de las imágenes de tus juegos (iconos, carátulas y fondos ya descargados),
## como al elegir avatar en una plataforma de series: LB/RB cambia de consola, Y busca por nombre,
## ▲▼◀▶ elige y A la pone. Solo lo que ya tienes en la biblioteca, nada de buscar fuera.

signal elegida(ruta: String)

const COLUMNAS := 6
const LADO := 150
const MAX := 180

var app: Node
var sistemas: Array = []     # ["" (todas), id…]
var sistema_i := 0
var filtro := ""
var imagenes: Array = []     # [{ruta, juego, sistema}]
var sel := 0
var _rejilla: GridContainer
var _scroll: ScrollContainer
var _titulo: Label
var _celdas: Array = []
var _texturas := {}


func _init(p_app: Node) -> void:
	app = p_app
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 25
	var velo := ColorRect.new()
	velo.color = Tema.velo()
	velo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(velo)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 28, 18, 0, Tema.ACENTO, 22))
	panel.set_anchors_preset(PRESET_FULL_RECT)
	panel.offset_left = 80
	panel.offset_right = -80
	panel.offset_top = 70
	panel.offset_bottom = -90
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	_titulo = Tema.etiqueta(22, Tema.TEXTO, true)
	col.add_child(_titulo)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	var centro := CenterContainer.new()
	centro.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.add_child(centro)
	_rejilla = GridContainer.new()
	_rejilla.columns = COLUMNAS
	_rejilla.add_theme_constant_override("h_separation", 24)
	_rejilla.add_theme_constant_override("v_separation", 24)
	centro.add_child(_rejilla)
	sistemas = [""] + Config.ids_con_juegos().filter(func(id): return not Indice.cargar(id).is_empty())
	_cargar()


func _cargar() -> void:
	imagenes.clear()
	var ids: Array = sistemas.slice(1) if sistemas[sistema_i] == "" else [sistemas[sistema_i]]
	for id in ids:
		for j in Indice.cargar(id):
			if imagenes.size() >= MAX:
				break
			if filtro != "" and not str(j.get("nombre", "")).to_lower().contains(filtro.to_lower()):
				continue
			for tipo in ["icon", "cover", "hero"]:
				var r: String = app.medios._buscar_local(id, j, tipo)
				if r != "" and not imagenes.any(func(x): return x.ruta == r):
					imagenes.append({"ruta": r, "juego": str(j.get("nombre", "")), "sistema": id})
	sel = 0
	_pintar()


func _pintar() -> void:
	for c in _celdas:
		c.queue_free()
	_celdas.clear()
	var nombre_sis: String = "Todas las consolas" if sistemas[sistema_i] == "" else str(Config.sistemas.get(sistemas[sistema_i], {}).get("nombre", ""))
	_titulo.text = "Imagen de perfil · %s%s · %d imágenes" % [nombre_sis, ("  · «%s»" % filtro) if filtro != "" else "", imagenes.size()]
	if imagenes.is_empty():
		var v := Tema.etiqueta(17, Tema.TEXTO_SUAVE, true)
		v.text = "No hay imágenes descargadas para esto todavía (las carátulas se bajan al ver la biblioteca)."
		_rejilla.add_child(v)
		_celdas.append(v)
		return
	for i in imagenes.size():
		var marco := PanelContainer.new()
		marco.custom_minimum_size = Vector2(LADO, LADO)
		marco.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		var img := TextureRect.new()
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		img.mouse_filter = MOUSE_FILTER_IGNORE
		marco.add_child(img)
		# Aro encima de la imagen (el borde del panel quedaba tapado por ella).
		var aro := Panel.new()
		var sa := StyleBoxFlat.new()
		sa.draw_center = false
		sa.border_color = Tema.ACENTO
		sa.set_border_width_all(7)
		sa.set_corner_radius_all(LADO / 2)
		aro.add_theme_stylebox_override("panel", sa)
		aro.mouse_filter = MOUSE_FILTER_IGNORE
		aro.visible = false
		marco.add_child(aro)
		marco.pivot_offset = Vector2(LADO, LADO) / 2
		Tema.clicable(marco, func():
			if sel == i:
				_elegir()
			else:
				sel = i
				_marcar())
		_rejilla.add_child(marco)
		_celdas.append(marco)
		_textura(imagenes[i].ruta, img)
	_marcar()


func _textura(ruta: String, destino: TextureRect) -> void:
	if _texturas.has(ruta):
		destino.texture = _texturas[ruta]
		return
	var im := Image.load_from_file(ruta)
	if im:
		if im.get_width() > 300:
			im.resize(300, int(300.0 * im.get_height() / im.get_width()))
		_texturas[ruta] = ImageTexture.create_from_image(im)
		destino.texture = _texturas[ruta]


func _marcar() -> void:
	for i in _celdas.size():
		if not _celdas[i] is PanelContainer:
			continue
		var activa := i == sel
		_celdas[i].add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE, LADO / 2, 12 if activa else 2))
		_celdas[i].get_child(1).visible = activa
		_celdas[i].modulate = Color.WHITE if activa else Color(1, 1, 1, 0.72)
		_celdas[i].scale = Vector2.ONE * (1.1 if activa else 1.0)
		_celdas[i].z_index = 1 if activa else 0
	if sel < _celdas.size():
		_scroll.ensure_control_visible.call_deferred(_celdas[sel])
	if sel < imagenes.size():
		app.mostrar_estado(imagenes[sel].juego)


func _elegir() -> void:
	if sel >= imagenes.size():
		return
	elegida.emit(imagenes[sel].ruta)
	cerrar()


func cerrar() -> void:
	app.cerrar_modal(self)
	queue_free()


# ---------- Interfaz de ventana para App ----------

func titulo() -> String:
	return "Imagen de perfil"


func ayuda() -> Array:
	return [["B", "Volver"], ["LB", "Consola"], ["RB", "Consola"], ["Y", "Buscar"], ["A", "Elegir"]]


func ocupado() -> bool:
	return false


func rueda(paso: int) -> void:
	mover(Vector2i(0, paso))


func mover(d: Vector2i) -> void:
	if imagenes.is_empty():
		return
	sel = clampi(sel + d.x + d.y * COLUMNAS, 0, imagenes.size() - 1)
	_marcar()


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		cerrar()
	elif event.is_action_pressed("ui_accept"):
		_elegir()
	elif event.is_action_pressed("seccion_anterior") or event.is_action_pressed("seccion_siguiente"):
		sistema_i = wrapi(sistema_i + (1 if event.is_action_pressed("seccion_siguiente") else -1), 0, sistemas.size())
		_cargar()
	elif event.is_action_pressed("accion_y"):
		app.escribir("Buscar juego", filtro).aceptado.connect(func(t: String):
			filtro = t.strip_edges()
			if is_inside_tree():
				_cargar())
