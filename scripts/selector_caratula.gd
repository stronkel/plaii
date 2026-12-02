class_name SelectorCaratula
extends Control
## Ficha → «Carátula»: elegir entre las imágenes del repositorio de arte de Plaii, libretro y (con
## clave) iiDB/SteamGridDB, o subir una propia (primera casilla). View cambia caja ↔ icono.
## La elegida sustituye a la guardada (en el NAS si se usa), para todos los dispositivos.

const MINI := {"cover": Vector2(150, 225), "icon": Vector2(150, 150)}
const COLUMNAS := 5

var app: Node
var sistema_id := ""
var juego: Dictionary = {}
var tipo := "cover"
var candidatas: Array = []
var seleccion := 0
var _rejilla: GridContainer
var _scroll: ScrollContainer
var _estado: Label
var _celdas: Array = []
var _turno := 0


func _init(p_app: Node, p_sistema: String, p_juego: Dictionary) -> void:
	app = p_app
	sistema_id = p_sistema
	juego = p_juego
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 20
	var velo := ColorRect.new()
	velo.color = Tema.velo()
	velo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(velo)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 26, 18, 0, Tema.ACENTO, 22))
	panel.set_anchors_preset(PRESET_FULL_RECT)
	panel.offset_left = 80
	panel.offset_right = -80
	panel.offset_top = 70
	panel.offset_bottom = -90
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	_estado = Tema.etiqueta(17, Tema.TEXTO_SUAVE, true)
	col.add_child(_estado)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	var centro := CenterContainer.new()
	centro.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.add_child(centro)
	_rejilla = GridContainer.new()
	_rejilla.columns = COLUMNAS
	_rejilla.add_theme_constant_override("h_separation", 16)
	_rejilla.add_theme_constant_override("v_separation", 16)
	centro.add_child(_rejilla)


func _ready() -> void:
	_buscar()


func _buscar() -> void:
	_turno += 1
	var turno := _turno
	for c in _celdas:
		c.queue_free()
	_celdas.clear()
	candidatas = []
	seleccion = 0
	_estado.text = "Buscando %s de «%s»…" % ["cajas" if tipo == "cover" else "iconos", juego.nombre]
	var lista: Array = await app.medios.candidatas(sistema_id, juego, tipo)
	if turno != _turno or not is_inside_tree():
		return
	candidatas = [{"url": "", "fuente": "Tuya", "subir": true}] + lista
	_estado.text = "%d %s · A elegir · View %s · B volver" % [lista.size(), "imágenes" if tipo == "cover" else "iconos", "iconos" if tipo == "cover" else "cajas"]
	for i in candidatas.size():
		var celda := Panel.new()
		celda.custom_minimum_size = MINI[tipo]
		celda.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		var img := TextureRect.new()
		img.set_anchors_preset(PRESET_FULL_RECT)
		img.offset_left = 5
		img.offset_top = 5
		img.offset_right = -5
		img.offset_bottom = -5
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		celda.add_child(img)
		if candidatas[i].get("subir", false):
			var mas := Tema.etiqueta(17, Tema.TEXTO, true)
			mas.text = "＋\nSubir\nla tuya"
			mas.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			mas.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			mas.set_anchors_preset(PRESET_FULL_RECT)
			celda.add_child(mas)
		var fuente := Tema.etiqueta(11, Color.WHITE, true)
		fuente.text = " %s " % candidatas[i].fuente
		fuente.position = Vector2(6, 6)
		var fondo_f := PanelContainer.new()
		fondo_f.add_theme_stylebox_override("panel", Tema.pildora(Color(0, 0, 0, 0.45), 6, 2))
		fondo_f.add_child(fuente)
		fondo_f.position = Vector2(6, 6)
		celda.add_child(fondo_f)
		Tema.clicable(celda, func():
			if seleccion == i:
				_elegir()
			else:
				seleccion = i
				_pintar())
		_rejilla.add_child(celda)
		_celdas.append(celda)
	_pintar()
	# Miniaturas de dos en dos, sin bloquear.
	for i in candidatas.size():
		if turno != _turno or not is_inside_tree():
			return
		if candidatas[i].get("subir", false):
			continue
		var imagen: Image = await app.medios.bajar_imagen(candidatas[i].url)
		if imagen and turno == _turno and i < _celdas.size():
			var esc: float = MINI[tipo].y * 2 / float(imagen.get_height())
			if esc < 1.0:
				imagen.resize(int(imagen.get_width() * esc), int(imagen.get_height() * esc))
			(_celdas[i].get_child(0) as TextureRect).texture = ImageTexture.create_from_image(imagen)


func _pintar() -> void:
	for i in _celdas.size():
		var activa: bool = i == seleccion
		var s := Tema.caja(Tema.SUPERFICIE_2, 14, 8 if activa else 2, 4 if activa else 0, Tema.ACENTO)
		_celdas[i].add_theme_stylebox_override("panel", s)
	if seleccion < _celdas.size():
		var fila := seleccion / COLUMNAS
		var alto: float = MINI[tipo].y + 16
		var y := fila * alto
		if y < _scroll.scroll_vertical or y + alto > _scroll.scroll_vertical + _scroll.size.y:
			_scroll.scroll_vertical = int(y - _scroll.size.y / 2 + alto / 2)
	app.actualizar_ayuda()


func titulo() -> String:
	return "Carátula de %s" % juego.nombre


func ayuda() -> Array:
	return [["B", "Volver"], ["View", "Iconos" if tipo == "cover" else "Cajas"], ["A", "Elegir"]]


func ocupado() -> bool:
	return false


func rueda(paso: int) -> void:
	mover(Vector2i(0, paso))


func mover(d: Vector2i) -> void:
	if candidatas.is_empty():
		return
	seleccion = clampi(seleccion + d.x + d.y * COLUMNAS, 0, candidatas.size() - 1)
	_pintar()


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		cerrar()
	elif event.is_action_pressed("ui_accept"):
		_elegir()
	elif event.is_action_pressed("reescanear"):
		tipo = "icon" if tipo == "cover" else "cover"
		_buscar()


func _elegir() -> void:
	if seleccion >= candidatas.size():
		return
	if candidatas[seleccion].get("subir", false):
		var al_elegir := func(ruta: String):
			if app.medios.usar_archivo(sistema_id, juego, tipo, ruta):
				app.mostrar_estado("Puesta tu imagen para %s." % juego.nombre)
				cerrar()
			else:
				_estado.text = "No se pudo usar esa imagen."
		app.elegir_carpeta("Imagen para %s" % juego.nombre, OS.get_system_dir(OS.SYSTEM_DIR_PICTURES), al_elegir,
			"archivo", PackedStringArray(["png", "jpg", "jpeg", "webp"]))
		return
	_estado.text = "Guardando…"
	if await app.medios.elegir(sistema_id, juego, tipo, candidatas[seleccion].url):
		app.mostrar_estado("Nueva %s para %s." % ["caja" if tipo == "cover" else "imagen", juego.nombre])
		cerrar()
	else:
		_estado.text = "No se pudo descargar esa imagen. Prueba otra."


func cerrar() -> void:
	_turno += 1
	app.cerrar_modal(self)
	queue_free()
