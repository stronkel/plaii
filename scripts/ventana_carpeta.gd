class_name VentanaCarpeta
extends Control
## Una carpeta de Inicio abierta: sus juegos (de cualquier consola) y, debajo, el arte de la carpeta.
## A juega · X quita de la carpeta · Y coge para cambiar el orden · Start cambia el nombre · ▼ al
## final baja al arte (mosaico, carátula del juego elegido, imagen propia) · B cierra.

const COLUMNAS := 4
const LADO := 118
const FORMATOS_IMAGEN: PackedStringArray = ["png", "jpg", "jpeg", "webp"]
const ARTES := [["mosaico", "Mosaico de sus juegos"], ["juego", "Carátula de un juego"],
	["imagen", "Imagen propia…"], ["coleccion", "De plaii-arte (colecciones)"]]

var app: Node
var pagina: Node            # PaginaInicio
var i_tarjeta := 0
var sel := 0
var sel_arte := 0
var zona := "juegos"        # "juegos" | "arte"
var cogido := false
var _titulo: Label
var _sub: Label
var _rejilla: GridContainer
var _scroll: ScrollContainer
var _celdas: Array = []
var _chips: Array = []
var _arte: Dictionary = {}  # clave → [índice de juego]
var _vacio: Label


func _init(p_app: Node, p_pagina: Node, p_i: int) -> void:
	app = p_app
	pagina = p_pagina
	i_tarjeta = p_i
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 20
	var velo := ColorRect.new()
	velo.color = Tema.velo()
	velo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(velo)
	Tema.clicable(velo, cerrar)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 28, 22, 0, Tema.ACENTO, 22))
	panel.set_anchors_preset(PRESET_CENTER)
	panel.custom_minimum_size = Vector2(COLUMNAS * (LADO + 26) + 40, 0)
	add_child(panel)
	panel.resized.connect(func():
		panel.position = (size - panel.size) / 2.0)
	resized.connect(func():
		panel.position = (size - panel.size) / 2.0)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 10)
	panel.add_child(caja)
	_titulo = Tema.etiqueta(24, Tema.TEXTO, true)
	caja.add_child(_titulo)
	_sub = Tema.etiqueta(14, Tema.TEXTO_SUAVE, true)
	caja.add_child(_sub)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.custom_minimum_size.y = 2 * (LADO + 60)
	caja.add_child(_scroll)
	_rejilla = GridContainer.new()
	_rejilla.columns = COLUMNAS
	_rejilla.add_theme_constant_override("h_separation", 26)
	_rejilla.add_theme_constant_override("v_separation", 14)
	_scroll.add_child(_rejilla)
	_vacio = Tema.etiqueta(16, Tema.TEXTO_SUAVE)
	_vacio.text = "Carpeta vacía. Añade juegos con Start sobre un juego → «Añadir a una carpeta de Inicio»."
	_vacio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vacio.custom_minimum_size.x = 500
	caja.add_child(_vacio)
	var cab := Tema.etiqueta(12, Tema.TEXTO_SUAVE, true)
	cab.text = "ARTE DE LA CARPETA"
	caja.add_child(cab)
	var fila := HFlowContainer.new()
	fila.add_theme_constant_override("h_separation", 8)
	fila.add_theme_constant_override("v_separation", 8)
	caja.add_child(fila)
	for k in ARTES.size():
		var chip := PanelContainer.new()
		var l := Tema.etiqueta(14, Tema.TEXTO, true)
		l.text = ARTES[k][1]
		chip.add_child(l)
		var kk := k
		Tema.clicable(chip, func():
			zona = "arte"
			sel_arte = kk
			_elegir_arte())
		fila.add_child(chip)
		_chips.append(chip)
	sel_arte = maxi(0, ARTES.map(func(a): return a[0]).find(str(tarjeta().get("arte", "mosaico"))))
	_construir()


func _ready() -> void:
	app.medios.caratula_lista.connect(_on_caratula)


func tarjeta() -> Dictionary:
	var ts: Array = pagina.tarjetas()
	return ts[i_tarjeta] if i_tarjeta < ts.size() else {}


func juegos() -> Array:
	var t := tarjeta()
	if not t.has("juegos"):
		t.juegos = []
	return t.juegos


func _construir() -> void:
	for c in _celdas:
		c.queue_free()
	_celdas.clear()
	_arte.clear()
	var js := juegos()
	var t := tarjeta()
	_titulo.text = str(t.get("nombre", "Carpeta"))
	var consolas := {}
	for j in js:
		consolas[str(j.sistema)] = true
	_sub.text = "Carpeta · %d juego%s de %d consola%s" % [js.size(), "" if js.size() == 1 else "s",
		consolas.size(), "" if consolas.size() == 1 else "s"]
	_vacio.visible = js.is_empty()
	_scroll.visible = not js.is_empty()
	sel = clampi(sel, 0, maxi(js.size() - 1, 0))
	if js.is_empty():
		zona = "arte"
	for k in js.size():
		var j: Dictionary = js[k]
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(LADO, LADO)
		p.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		p.add_theme_stylebox_override("panel", Tema.caja(Tema.color_sistema(str(j.sistema)).darkened(0.15), 16, 0))
		var img := TextureRect.new()
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		img.mouse_filter = MOUSE_FILTER_IGNORE
		p.add_child(img)
		v.add_child(p)
		var n := Tema.etiqueta(13, Tema.TEXTO, true)
		n.text = str(j.get("nombre", ""))
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		n.custom_minimum_size.x = LADO
		n.clip_text = true
		v.add_child(n)
		var c := Tema.etiqueta(11, Tema.TEXTO_SUAVE, true)
		c.text = str(Config.sistemas.get(str(j.sistema), {}).get("nombre", j.sistema))
		v.add_child(c)
		var kk := k
		Tema.clicable(v, func():
			if zona == "juegos" and sel == kk:
				_jugar()
			else:
				zona = "juegos"
				sel = kk
				_marcar())
		_rejilla.add_child(v)
		_celdas.append(v)
		_pedir(k, j, img)
	_marcar()


func _juego(j: Dictionary) -> Dictionary:
	var full := Indice.buscar(str(j.sistema), str(j.ruta))
	if full.is_empty():
		full = {"nombre": str(j.get("nombre", "")), "ruta": str(j.ruta), "archivo": str(j.ruta).get_file()}
	return full


func _pedir(k: int, j: Dictionary, img: TextureRect) -> void:
	var juego := _juego(j)
	for tipo in ["cover", "icon"]:
		var clave := Medios.clave_de(str(j.sistema), juego, tipo)
		if not _arte.has(clave):
			_arte[clave] = []
		_arte[clave].append(k)
		var tex: Texture2D = app.medios.textura(clave)
		if tex:
			img.texture = tex
			return
	app.medios.pedir(str(j.sistema), juego, "cover")
	app.medios.pedir(str(j.sistema), juego, "icon")


func _on_caratula(clave: String, tex: Texture2D) -> void:
	for k in _arte.get(clave, []):
		if k < _celdas.size():
			var img: TextureRect = _celdas[k].get_child(0).get_child(0)
			if img.texture == null:
				img.texture = tex


func _marcar() -> void:
	for k in _celdas.size():
		var p: PanelContainer = _celdas[k].get_child(0)
		var activo: bool = zona == "juegos" and k == sel
		var j: Dictionary = juegos()[k]
		var s := Tema.caja(Tema.color_sistema(str(j.sistema)).darkened(0.15), 16, 0,
			4 if activo else 0, Color("#f08a24") if cogido and activo else Tema.ACENTO)
		p.add_theme_stylebox_override("panel", s)
		_celdas[k].scale = Vector2(1.04, 1.04) if activo else Vector2.ONE
	var actual := str(tarjeta().get("arte", "mosaico"))
	for k in _chips.size():
		var puesto: bool = ARTES[k][0] == actual
		var foco: bool = zona == "arte" and k == sel_arte
		var s := Tema.pildora(Tema.ACENTO if puesto else Tema.SUPERFICIE, 16, 8)
		if foco:
			s.border_color = Tema.TEXTO if puesto else Tema.ACENTO
			s.set_border_width_all(3)
		_chips[k].add_theme_stylebox_override("panel", s)
		var l: Label = _chips[k].get_child(0)
		l.add_theme_color_override("font_color", Color.WHITE if puesto else (Tema.TEXTO_SUAVE if ARTES[k][0] == "coleccion" else Tema.TEXTO))
	_asegurar_visible.call_deferred()
	app.actualizar_ayuda()


func _asegurar_visible() -> void:
	if zona != "juegos" or sel >= _celdas.size():
		return
	var c: Control = _celdas[sel]
	if c.position.y < _scroll.scroll_vertical:
		_scroll.scroll_vertical = int(c.position.y)
	elif c.position.y + c.size.y > _scroll.scroll_vertical + _scroll.size.y:
		_scroll.scroll_vertical = int(c.position.y + c.size.y - _scroll.size.y)


func _guardar() -> void:
	pagina._guardar()


# ---------- Acciones ----------

func _jugar() -> void:
	if juegos().is_empty():
		return
	var j: Dictionary = juegos()[sel]
	cerrar()
	app.jugar(str(j.sistema), _juego(j))


func _quitar() -> void:
	if juegos().is_empty():
		return
	var j: Dictionary = juegos()[sel]
	juegos().remove_at(sel)
	var t := tarjeta()
	if str(t.get("arte", "")) == "juego" and int(t.get("arte_juego", 0)) >= juegos().size():
		t.arte = "mosaico"
	cogido = false
	_guardar()
	_construir()
	app.mostrar_estado("%s fuera de la carpeta (sigue en la biblioteca)." % str(j.get("nombre", "")))


func _mover_cogido(d: Vector2i) -> void:
	var js := juegos()
	var destino := sel + d.x + d.y * COLUMNAS
	if destino < 0 or destino >= js.size():
		return
	var j = js[sel]
	js.remove_at(sel)
	js.insert(destino, j)
	var t := tarjeta()
	if str(t.get("arte", "")) == "juego" and int(t.get("arte_juego", -1)) == sel:
		t.arte_juego = destino
	sel = destino
	_construir()


func _renombrar() -> void:
	var tec: TecladoPantalla = app.escribir("Nombre de la carpeta", str(tarjeta().get("nombre", "")))
	tec.aceptado.connect(func(texto: String):
		var n := texto.strip_edges()
		if n != "":
			tarjeta().nombre = n
			_guardar()
			_construir())


func _elegir_arte() -> void:
	var t := tarjeta()
	match ARTES[sel_arte][0]:
		"mosaico":
			t.arte = "mosaico"
			_guardar()
			app.mostrar_estado("La carpeta lleva el mosaico de sus juegos.")
		"juego":
			if juegos().is_empty():
				app.mostrar_estado("La carpeta no tiene juegos.", true)
				return
			t.arte = "juego"
			t.arte_juego = sel
			_guardar()
			app.mostrar_estado("La carpeta lleva el arte de %s. Para otro, elige el juego arriba y vuelve aquí." % str(juegos()[sel].get("nombre", "")))
		"imagen":
			app.elegir_carpeta("Imagen para la carpeta", "", func(ruta: String):
				var dest := Datos.u("carpetas_inicio/%s.%s" % [str(t.get("id", "c")), ruta.get_extension().to_lower()])
				DirAccess.make_dir_recursive_absolute(dest.get_base_dir())
				if DirAccess.copy_absolute(ruta, dest) != OK:
					app.mostrar_estado("No se pudo copiar la imagen.", true)
					return
				t.arte = "imagen"
				t.arte_ruta = dest
				_guardar()
				_marcar()
				app.mostrar_estado("Imagen puesta en la carpeta."), "archivo", FORMATOS_IMAGEN)
		"coleccion":
			app.mostrar_estado("Cuando plaii-arte tenga colecciones (sagas), su arte saldrá aquí.", true)
	_marcar()


func cerrar() -> void:
	if cogido:
		cogido = false
		_guardar()
	app.cerrar_modal(self)
	queue_free()
	pagina._construir()


# ---------- Interfaz de ventana para App ----------

func titulo() -> String:
	return "Inicio · " + str(tarjeta().get("nombre", "Carpeta"))


func ayuda() -> Array:
	if zona == "arte":
		return [["B", "Cerrar"], ["▲", "Juegos"], ["◀ ▶", "Elegir"], ["A", "Poner"]]
	if cogido:
		return [["✥", "Mover"], ["A", "Soltar"]]
	return [["B", "Cerrar"], ["Y", "Ordenar"], ["X", "Quitar"], ["Start", "Nombre"], ["A", "Jugar"]]


func ocupado() -> bool:
	return false


func rueda(p: int) -> void:
	mover(Vector2i(0, p))


func mover(d: Vector2i) -> void:
	if zona == "arte":
		if d.x != 0:
			sel_arte = wrapi(sel_arte + d.x, 0, ARTES.size())
		elif d.y < 0 and not juegos().is_empty():
			zona = "juegos"
		_marcar()
		return
	if cogido:
		_mover_cogido(d)
		return
	var n := juegos().size()
	var nuevo := sel + d.x + d.y * COLUMNAS
	if d.y > 0 and nuevo >= n:
		if sel / COLUMNAS < (n - 1) / COLUMNAS:
			sel = n - 1     # fila de abajo incompleta: al último
		else:
			zona = "arte"
	elif nuevo >= 0 and nuevo < n:
		sel = nuevo
	_marcar()


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if cogido:
			cogido = false
			_guardar()
			_marcar()
		else:
			cerrar()
	elif event.is_action_pressed("ui_accept"):
		if zona == "arte":
			_elegir_arte()
		elif cogido:
			cogido = false
			_guardar()
			_marcar()
		else:
			_jugar()
	elif zona == "juegos" and not juegos().is_empty():
		if event.is_action_pressed("accion_x"):
			_quitar()
		elif event.is_action_pressed("accion_y"):
			cogido = not cogido
			if not cogido:
				_guardar()
			_marcar()
		elif event.is_action_pressed("filtro"):
			_renombrar()
	elif event.is_action_pressed("filtro"):
		_renombrar()
