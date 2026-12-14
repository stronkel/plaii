class_name VentanaMusica
extends Control
## «Música»: tus discos y listas de las carpetas enlazadas (NAS, disco, USB) suenan de fondo en lugar
## de la música de ambiente; los clics y efectos siguen igual. Tres columnas: de dónde (fuentes),
## discos / artistas / listas, y lo que suena con sus ajustes.
## LB/RB fuente · LT/RT pestaña · A reproduce · X todo aleatorio · Y ⏯ · B atrás.

const PESTANAS := ["Discos", "Artistas", "Listas"]
const LADO := 124
const COLUMNAS := 4
const AJUSTES := [
	["al_acabar", "Al acabar", [["ambiente", "Vuelve el ambiente"], ["repetir", "Repetir"]], "ambiente"],
	["al_jugar", "Al jugar", [["pausa", "Pausa"], ["bajito", "Sigue bajito"], ["igual", "Sigue igual"]], "pausa"],
	["orden", "Orden", [["disco", "Disco entero"], ["aleatorio", "Aleatorio"]], "disco"],
	["clics", "Clics y sonidos", [["si", "Se quedan"], ["no", "Apagados"]], "si"],
]

var app: Node
var zona := "rejilla"          # "fuentes" | "rejilla" | "ajustes"
var fuente := 0
var pestana := 0
var sel := 0
var sel_ajuste := 0
var artista := -1              # en Artistas: el abierto (−1 = la lista de artistas)
var fuentes: Array = []
var datos: Dictionary = {}     # {discos, listas} de la fuente elegida
var _items: Array = []         # lo que enseña la rejilla: [{tipo: disco|artista|lista|anadir, ...}]
var _celdas: Array = []
var _filas_fuentes: Array = []
var _filas_ajustes: Array = []
var _portadas: Dictionary = {} # ruta de imagen → Texture2D (o null si no se pudo)
var _cola_portadas: Array = [] # [ruta, celda]
var _cargando_portada := false
var _leyendo := false

var _caja_fuentes: VBoxContainer
var _pestanas: Array = []
var _rejilla: GridContainer
var _scroll: ScrollContainer
var _aviso: Label
var _portada: TextureRect
var _portada_fondo: PanelContainer
var _titulo_pista: Label
var _sub_pista: Label
var _barra: ProgressBar
var _tiempo: Label
var _controles: Array = []


func _init(p_app: Node) -> void:
	app = p_app
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 30
	var fondo := ColorRect.new()
	fondo.color = Tema.FONDO
	fondo.set_anchors_preset(PRESET_FULL_RECT)
	fondo.offset_top = 80
	fondo.offset_bottom = -96
	fondo.mouse_filter = MOUSE_FILTER_STOP
	add_child(fondo)
	var margen := MarginContainer.new()
	margen.set_anchors_preset(PRESET_FULL_RECT)
	for l in [["left", 24], ["right", 24], ["top", 96], ["bottom", 104]]:
		margen.add_theme_constant_override("margin_" + l[0], l[1])
	margen.clip_contents = true
	add_child(margen)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 20)
	margen.add_child(fila)

	# De dónde
	var tf := _tarjeta(230)
	fila.add_child(tf)
	var sf := ScrollContainer.new()
	sf.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sf.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	tf.add_child(sf)
	_caja_fuentes = VBoxContainer.new()
	_caja_fuentes.size_flags_horizontal = SIZE_EXPAND_FILL
	_caja_fuentes.add_theme_constant_override("separation", 4)
	sf.add_child(_caja_fuentes)

	# Discos / artistas / listas
	var centro := _tarjeta(0)
	centro.size_flags_horizontal = SIZE_EXPAND_FILL
	fila.add_child(centro)
	var vc := VBoxContainer.new()
	vc.add_theme_constant_override("separation", 14)
	centro.add_child(vc)
	var fila_p := HBoxContainer.new()
	fila_p.add_theme_constant_override("separation", 8)
	vc.add_child(fila_p)
	for i in PESTANAS.size():
		var p := PanelContainer.new()
		var l := Tema.etiqueta(15, Tema.TEXTO, true)
		l.text = PESTANAS[i]
		p.add_child(l)
		var k := i
		Tema.clicable(p, func():
			pestana = k
			artista = -1
			sel = 0
			_llenar())
		fila_p.add_child(p)
		_pestanas.append(p)
	var alea := PanelContainer.new()
	alea.add_theme_stylebox_override("panel", Tema.pildora(Tema.SUPERFICIE_2, 16, 8))
	var la := Tema.etiqueta(15, Tema.TEXTO, true)
	la.text = "X · Todo aleatorio"
	alea.add_child(la)
	Tema.clicable(alea, _todo_aleatorio)
	fila_p.add_child(alea)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	vc.add_child(_scroll)
	_rejilla = GridContainer.new()
	_rejilla.columns = COLUMNAS
	_rejilla.add_theme_constant_override("h_separation", 20)
	_rejilla.add_theme_constant_override("v_separation", 16)
	_scroll.add_child(_rejilla)
	_aviso = Tema.etiqueta(16, Tema.TEXTO_SUAVE)
	_aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vc.add_child(_aviso)

	# Lo que suena
	var td := _tarjeta(340)
	fila.add_child(td)
	var vd := VBoxContainer.new()
	vd.add_theme_constant_override("separation", 8)
	td.add_child(vd)
	_portada_fondo = PanelContainer.new()
	_portada_fondo.custom_minimum_size = Vector2(0, 170)
	_portada_fondo.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_portada_fondo.add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE_2, 16, 0))
	vd.add_child(_portada_fondo)
	_portada = TextureRect.new()
	_portada.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portada.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portada_fondo.add_child(_portada)
	_titulo_pista = Tema.etiqueta(19, Tema.TEXTO, true)
	_titulo_pista.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_titulo_pista.custom_minimum_size.x = 300
	vd.add_child(_titulo_pista)
	_sub_pista = Tema.etiqueta(13, Tema.TEXTO_SUAVE, true)
	_sub_pista.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_sub_pista.custom_minimum_size.x = 300
	vd.add_child(_sub_pista)
	_barra = ProgressBar.new()
	_barra.show_percentage = false
	_barra.custom_minimum_size.y = 6
	var fb := StyleBoxFlat.new()
	fb.bg_color = Tema.SUPERFICIE_2
	fb.set_corner_radius_all(3)
	var rb := StyleBoxFlat.new()
	rb.bg_color = Tema.ACENTO
	rb.set_corner_radius_all(3)
	_barra.add_theme_stylebox_override("background", fb)
	_barra.add_theme_stylebox_override("fill", rb)
	vd.add_child(_barra)
	_tiempo = Tema.etiqueta(12, Tema.TEXTO_SUAVE, true)
	vd.add_child(_tiempo)
	var ctr := HBoxContainer.new()
	ctr.alignment = BoxContainer.ALIGNMENT_CENTER
	ctr.add_theme_constant_override("separation", 26)
	vd.add_child(ctr)
	for c in [["⏮", func(): app.sonidos.anterior()], ["⏯", func(): app.sonidos.alternar_pausa()], ["⏭", func(): app.sonidos.siguiente()]]:
		var l := Tema.etiqueta(24, Tema.TEXTO, true)
		l.text = c[0]
		l.mouse_filter = MOUSE_FILTER_STOP
		Tema.clicable(l, c[1])
		ctr.add_child(l)
		_controles.append(l)
	for i in AJUSTES.size() + 1:
		var p := PanelContainer.new()
		var h := HBoxContainer.new()
		p.add_child(h)
		var n := Tema.etiqueta(14, Tema.TEXTO, true)
		n.size_flags_horizontal = SIZE_EXPAND_FILL
		h.add_child(n)
		var v := Tema.etiqueta(14, Tema.ACENTO, true)
		h.add_child(v)
		var k := i
		Tema.clicable(p, func():
			zona = "ajustes"
			if sel_ajuste == k:
				_cambiar_ajuste(1)
			sel_ajuste = k
			_pintar_ajustes())
		vd.add_child(p)
		_filas_ajustes.append(p)

	fuentes = BibliotecaMusica.fuentes()
	_pintar_fuentes()


func _ready() -> void:
	app.sonidos.reproductor_cambio.connect(_pintar_sonando)
	_pintar_sonando()
	_leer_fuente()


func _tarjeta(ancho: float) -> PanelContainer:
	var p := PanelContainer.new()
	var st := Tema.caja(Tema.SUPERFICIE, 22, 10)
	st.set_content_margin_all(14)
	p.add_theme_stylebox_override("panel", st)
	if ancho > 0:
		p.custom_minimum_size.x = ancho
	return p


# ---------- Fuentes ----------

func _pintar_fuentes() -> void:
	for c in _caja_fuentes.get_children():
		_caja_fuentes.remove_child(c)
		c.queue_free()
	_filas_fuentes.clear()
	var cab := Tema.etiqueta(12, Tema.TEXTO_SUAVE, true)
	cab.text = "DE DÓNDE"
	_caja_fuentes.add_child(cab)
	for i in fuentes.size() + 1:
		var p := PanelContainer.new()
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		p.add_child(v)
		var n := Tema.etiqueta(15, Tema.TEXTO, true)
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		n.custom_minimum_size.x = 180
		v.add_child(n)
		var d := Tema.etiqueta(12, Tema.TEXTO_SUAVE, true)
		v.add_child(d)
		if i < fuentes.size():
			n.text = str(fuentes[i].nombre)
			var g := BibliotecaMusica.guardado(str(fuentes[i].ruta))
			d.text = ("%d discos" % g.get("discos", []).size()) if not g.is_empty() else "Sin leer todavía"
		else:
			n.text = "+ Añadir carpeta…"
			d.text = "NAS, disco o USB"
		var k := i
		Tema.clicable(p, func():
			zona = "fuentes"
			if k == fuentes.size():
				_anadir_fuente()
			elif k != fuente:
				fuente = k
				_leer_fuente()
			_marcar())
		_caja_fuentes.add_child(p)
		_filas_fuentes.append(p)
	var nota := Tema.etiqueta(12, Tema.TEXTO_SUAVE, true)
	nota.text = "Cada carpeta con canciones es un disco. MP3, OGG, WAV y FLAC; listas .m3u."
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nota.custom_minimum_size.x = 190
	_caja_fuentes.add_child(nota)


func _anadir_fuente() -> void:
	app.elegir_carpeta("Carpeta de música", "", func(ruta: String):
		BibliotecaMusica.anadir_fuente(ruta)
		fuentes = BibliotecaMusica.fuentes()
		for i in fuentes.size():
			if str(fuentes[i].ruta) == ruta:
				fuente = i
		_pintar_fuentes()
		_leer_fuente()
		_marcar())


## Enseña lo guardado de la fuente al momento y la vuelve a leer en otro hilo.
func _leer_fuente() -> void:
	sel = 0
	artista = -1
	if fuentes.is_empty():
		datos = {}
		_llenar()
		return
	fuente = clampi(fuente, 0, fuentes.size() - 1)
	var ruta := str(fuentes[fuente].ruta)
	datos = BibliotecaMusica.guardado(ruta)
	_llenar()
	_leyendo = true
	_pintar_aviso()
	var res := {}
	var tarea := WorkerThreadPool.add_task(func(): res["d"] = BibliotecaMusica.escanear(ruta))
	while not WorkerThreadPool.is_task_completed(tarea):
		await get_tree().process_frame
		if not is_inside_tree():
			WorkerThreadPool.wait_for_task_completion(tarea)
			return
	WorkerThreadPool.wait_for_task_completion(tarea)
	_leyendo = false
	if fuente < fuentes.size() and str(fuentes[fuente].ruta) == ruta:
		var nuevo: Dictionary = res.get("d", {})
		if JSON.stringify(nuevo) != JSON.stringify(datos):
			datos = nuevo
			_llenar()
			_pintar_fuentes()
			_marcar()
	_pintar_aviso()


# ---------- Rejilla ----------

func _discos() -> Array:
	return datos.get("discos", [])


func _llenar() -> void:
	for c in _celdas:
		_rejilla.remove_child(c)
		c.queue_free()
	_celdas.clear()
	_cola_portadas.clear()
	_items.clear()
	var ds := _discos()
	match pestana:
		0:
			for i in ds.size():
				_items.append({"tipo": "disco", "i": i})
		1:
			if artista < 0:
				for a in BibliotecaMusica.artistas(ds):
					_items.append({"tipo": "artista", "artista": a})
			else:
				var a: Dictionary = BibliotecaMusica.artistas(ds)[artista]
				for i in a.discos:
					_items.append({"tipo": "disco", "i": i})
		2:
			for l in datos.get("listas", []):
				_items.append({"tipo": "lista", "lista": l})
	sel = clampi(sel, 0, maxi(_items.size() - 1, 0))
	for k in _items.size():
		var c := _celda(_items[k])
		var kk := k
		Tema.clicable(c, func():
			if zona == "rejilla" and sel == kk:
				_abrir()
			else:
				zona = "rejilla"
				sel = kk
				_marcar())
		_rejilla.add_child(c)
		_celdas.append(c)
	_pintar_aviso()
	_marcar()


func _celda(it: Dictionary) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(LADO, LADO)
	p.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	v.add_child(p)
	var img := TextureRect.new()
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	img.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(img)
	var inicial := Tema.etiqueta(40, Color(1, 1, 1, 0.85), true)
	inicial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inicial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(inicial)
	var t := Tema.etiqueta(13, Tema.TEXTO, true)
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t.clip_text = true
	t.custom_minimum_size.x = LADO
	v.add_child(t)
	var s := Tema.etiqueta(11, Tema.TEXTO_SUAVE, true)
	s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	s.clip_text = true
	s.custom_minimum_size.x = LADO
	v.add_child(s)
	var nombre := ""
	var radio := 14
	match it.tipo:
		"disco":
			var d: Dictionary = _discos()[it.i]
			nombre = str(d.nombre)
			t.text = nombre
			s.text = str(d.artista) if str(d.artista) != "" else "%d pistas" % d.pistas.size()
			if str(d.get("portada", "")) != "":
				_cola_portadas.append([str(d.portada), img])
		"artista":
			nombre = str(it.artista.nombre)
			t.text = nombre
			s.text = "%d disco%s" % [it.artista.discos.size(), "" if it.artista.discos.size() == 1 else "s"]
			radio = LADO / 2
		"lista":
			nombre = str(it.lista.nombre)
			t.text = nombre
			s.text = "Lista · %d pistas" % it.lista.pistas.size()
	inicial.text = nombre.left(1).to_upper()
	p.set_meta("color", _color(nombre))
	p.set_meta("radio", radio)
	return v


## Color estable por nombre, para los discos sin portada.
static func _color(nombre: String) -> Color:
	var h := float(absi(nombre.hash()) % 360) / 360.0
	return Color.from_hsv(h, 0.55, 0.62)


func _pintar_aviso() -> void:
	if fuentes.is_empty():
		_aviso.text = "Añade una carpeta de música (a la izquierda): la del NAS, un disco o un USB."
	elif _items.is_empty():
		_aviso.text = "Leyendo la carpeta…" if _leyendo else \
			("No hay listas .m3u en esta carpeta." if pestana == 2 else "No hay canciones en esta carpeta (MP3, OGG, WAV o FLAC).")
	else:
		_aviso.text = "Leyendo la carpeta…" if _leyendo else ""
	_aviso.visible = _aviso.text != ""


func _marcar() -> void:
	for i in _pestanas.size():
		var a: bool = i == pestana
		_pestanas[i].add_theme_stylebox_override("panel", Tema.pildora(Tema.ACENTO if a else Tema.SUPERFICIE_2, 16, 8))
		(_pestanas[i].get_child(0) as Label).add_theme_color_override("font_color", Color.WHITE if a else Tema.TEXTO)
	for i in _filas_fuentes.size():
		var a: bool = i == fuente and i < fuentes.size()
		var s := Tema.caja(Tema.ACENTO if a else Color(0, 0, 0, 0), 16, 0,
			3 if zona == "fuentes" and i == fuente else 0, Tema.TEXTO if a else Tema.ACENTO)
		s.set_content_margin_all(10)
		_filas_fuentes[i].add_theme_stylebox_override("panel", s)
		for l in _filas_fuentes[i].get_child(0).get_children():
			(l as Label).add_theme_color_override("font_color", Color.WHITE if a else (Tema.TEXTO if l.get_index() == 0 else Tema.TEXTO_SUAVE))
	for i in _celdas.size():
		var p: PanelContainer = _celdas[i].get_child(0)
		var activo: bool = zona == "rejilla" and i == sel
		p.add_theme_stylebox_override("panel", Tema.caja(p.get_meta("color"), int(p.get_meta("radio")), 0, 4 if activo else 0, Tema.ACENTO))
	_pintar_ajustes()
	_asegurar_visible.call_deferred()
	_portadas_cerca()
	app.actualizar_ayuda()


func _asegurar_visible() -> void:
	if sel >= _celdas.size():
		return
	var c: Control = _celdas[sel]
	if c.position.y < _scroll.scroll_vertical:
		_scroll.scroll_vertical = int(c.position.y)
	elif c.position.y + c.size.y > _scroll.scroll_vertical + _scroll.size.y:
		_scroll.scroll_vertical = int(ceil(c.position.y + c.size.y - _scroll.size.y))


# ---------- Portadas (en otro hilo, primero las de cerca de la selección) ----------

func _portadas_cerca() -> void:
	if _cola_portadas.is_empty() or _cargando_portada:
		return
	_cola_portadas.sort_custom(func(a, b): return absi(_celda_de(a[1]) - sel) < absi(_celda_de(b[1]) - sel))
	var siguiente: Array = _cola_portadas.pop_front()
	_cargar_portada(siguiente[0], siguiente[1])


func _celda_de(img: TextureRect) -> int:
	if not is_instance_valid(img):
		return 99999
	return img.get_parent().get_parent().get_index()


func _cargar_portada(ruta: String, img: TextureRect) -> void:
	if _portadas.has(ruta):
		if is_instance_valid(img):
			img.texture = _portadas[ruta]
			(img.get_parent().get_child(1) as Label).visible = img.texture == null
		_portadas_cerca()
		return
	_cargando_portada = true
	var res := {}
	var tarea := WorkerThreadPool.add_task(func():
		var im := Image.load_from_file(ruta)
		if im and not im.is_empty():
			if im.get_width() > 400:
				im.resize(400, int(400.0 * im.get_height() / im.get_width()), Image.INTERPOLATE_BILINEAR)
			res["img"] = im)
	while not WorkerThreadPool.is_task_completed(tarea):
		await get_tree().process_frame
		if not is_inside_tree():
			WorkerThreadPool.wait_for_task_completion(tarea)
			return
	WorkerThreadPool.wait_for_task_completion(tarea)
	_cargando_portada = false
	var tex: Texture2D = ImageTexture.create_from_image(res.img) if res.has("img") else null
	_portadas[ruta] = tex
	if is_instance_valid(img):
		img.texture = tex
		(img.get_parent().get_child(1) as Label).visible = tex == null
	if str(app.sonidos.cola_info.get("portada", "")) == ruta:
		_pintar_sonando()
	_portadas_cerca()


# ---------- Lo que suena ----------

func _pintar_sonando() -> void:
	var s: Node = app.sonidos
	if not s.reproduciendo():
		_titulo_pista.text = "Nada sonando"
		_sub_pista.text = "Elige un disco o una lista: sonará en lugar de la música de ambiente."
		_portada.texture = null
		_barra.value = 0
		_tiempo.text = ""
	else:
		var info: Dictionary = s.cola_info
		_titulo_pista.text = ("Cargando…  " if s.cargando else "") + EtiquetasAudio.titulo(s.pista_actual()).get_slice(" · ", 0)
		var partes: Array = [str(info.get("nombre", ""))]
		if str(info.get("artista", "")) != "":
			partes.append(str(info.artista))
		partes.append("%d/%d" % [s.cola_i + 1, s.cola.size()])
		_sub_pista.text = " · ".join(partes)
		var por := str(info.get("portada", ""))
		_portada.texture = _portadas.get(por)
		if por != "" and not _portadas.has(por):
			_cola_portadas.push_front([por, _portada_dummy()])
			_portadas_cerca()
	if _controles.size() == 3:
		_controles[1].text = "▶" if s.pausado or not s.reproduciendo() else "⏸"
	app.actualizar_ayuda()


var _dummy: TextureRect


## Un TextureRect suelto para cargar la portada de lo que suena (aunque no esté en la rejilla).
func _portada_dummy() -> TextureRect:
	if _dummy == null:
		_dummy = TextureRect.new()
		var p := PanelContainer.new()
		p.add_child(_dummy)
		p.add_child(Label.new())
		var v := VBoxContainer.new()
		v.add_child(p)
		v.visible = false
		add_child(v)
	return _dummy


func _process(_d: float) -> void:
	if not visible or not app.sonidos.reproduciendo():
		return
	var pr: Dictionary = app.sonidos.progreso()
	if float(pr.dur) > 0.0:
		_barra.max_value = float(pr.dur)
		_barra.value = float(pr.pos)
		_tiempo.text = "%s / %s" % [_mmss(pr.pos), _mmss(pr.dur)]


static func _mmss(s: float) -> String:
	return "%d:%02d" % [int(s) / 60, int(s) % 60]


func _valor_ajuste(a: Array) -> String:
	if a[0] == "clics":
		return str(Config.obtener(["interfaz", "sonidos"], "si"))
	return Sonidos.ajuste_musica(a[0], a[3])


func _pintar_ajustes() -> void:
	for i in _filas_ajustes.size():
		var p: PanelContainer = _filas_ajustes[i]
		var foco: bool = zona == "ajustes" and i == sel_ajuste
		var s := Tema.caja(Color(Tema.ACENTO, 0.07) if foco else Color(0, 0, 0, 0), 12, 0, 3 if foco else 0, Tema.ACENTO)
		s.content_margin_left = 8
		s.content_margin_right = 8
		s.content_margin_top = 7
		s.content_margin_bottom = 7
		p.add_theme_stylebox_override("panel", s)
		var h: HBoxContainer = p.get_child(0)
		var n: Label = h.get_child(0)
		var v: Label = h.get_child(1)
		if i < AJUSTES.size():
			var a: Array = AJUSTES[i]
			n.text = a[1]
			var actual := _valor_ajuste(a)
			var texto := actual
			for o in a[2]:
				if o[0] == actual:
					texto = o[1]
			v.text = ("◀ %s ▶" % texto) if foco else texto
		else:
			n.text = "Parar y volver al ambiente"
			v.text = "A" if foco else ""


func _cambiar_ajuste(paso: int) -> void:
	if sel_ajuste >= AJUSTES.size():
		if paso != 0:
			app.sonidos.parar()
		return
	var a: Array = AJUSTES[sel_ajuste]
	var ops: Array = a[2].map(func(o): return o[0])
	var nuevo: String = ops[wrapi(ops.find(_valor_ajuste(a)) + paso, 0, ops.size())]
	if a[0] == "clics":
		Config.poner(["interfaz", "sonidos"], nuevo)
	else:
		Config.poner(["musica", a[0]], nuevo)
	Config.guardar()
	app.sonidos.tocar("mover")
	_pintar_ajustes()


# ---------- Acciones ----------

func _abrir() -> void:
	if sel >= _items.size():
		return
	var it: Dictionary = _items[sel]
	match it.tipo:
		"disco":
			var d: Dictionary = _discos()[it.i]
			app.sonidos.reproducir(d.pistas, 0, {"nombre": d.nombre, "artista": d.artista, "portada": d.get("portada", "")})
		"lista":
			app.sonidos.reproducir(it.lista.pistas, 0, {"nombre": it.lista.nombre, "artista": "", "portada": ""})
		"artista":
			artista = BibliotecaMusica.artistas(_discos()).map(func(a): return a.nombre).find(it.artista.nombre)
			sel = 0
			_llenar()


func _todo_aleatorio() -> void:
	var todas := BibliotecaMusica.todas(_discos())
	if todas.is_empty():
		app.mostrar_estado("No hay canciones en esta carpeta.", true)
		return
	todas.shuffle()
	app.sonidos.reproducir(todas, 0, {"nombre": "Todo aleatorio", "artista": str(fuentes[fuente].nombre), "portada": ""})


func cerrar() -> void:
	app.cerrar_modal(self)
	queue_free()


# ---------- Interfaz de ventana para App ----------

func titulo() -> String:
	return "Música"


func ayuda() -> Array:
	var r: Array = [["B", "Atrás" if pestana == 1 and artista >= 0 else "Volver"], ["LB/RB", "Fuente"], ["LT/RT", "Pestaña"]]
	if app.sonidos.reproduciendo():
		r.append(["Y", "Seguir" if app.sonidos.pausado else "Pausa"])
	if zona == "ajustes":
		r.append(["◀ ▶", "Cambiar"])
	else:
		r.append(["X", "Aleatorio"])
		r.append(["A", "Reproducir" if zona == "rejilla" and sel < _items.size() and _items[sel].tipo != "artista" else "Abrir"])
	return r


func ocupado() -> bool:
	return false


func rueda(p: int) -> void:
	mover(Vector2i(0, p))


func mover(d: Vector2i) -> void:
	match zona:
		"fuentes":
			if d.y != 0:
				var n := clampi(fuente + d.y, 0, fuentes.size())
				if n == fuentes.size():
					fuente = n   # «+ Añadir carpeta…»
				elif n != fuente:
					fuente = n
					_leer_fuente()
			elif d.x > 0:
				fuente = clampi(fuente, 0, maxi(fuentes.size() - 1, 0))
				zona = "rejilla"
		"rejilla":
			var n := sel + d.x + d.y * COLUMNAS
			if d.x < 0 and sel % COLUMNAS == 0:
				zona = "fuentes"
			elif d.x > 0 and (sel % COLUMNAS == COLUMNAS - 1 or sel == _items.size() - 1):
				zona = "ajustes"
			elif d.y > 0 and n >= _items.size() and sel / COLUMNAS < (_items.size() - 1) / COLUMNAS:
				sel = _items.size() - 1
			elif n >= 0 and n < _items.size():
				sel = n
			elif _items.is_empty() and d.x > 0:
				zona = "ajustes"
		"ajustes":
			if d.y != 0:
				sel_ajuste = clampi(sel_ajuste + d.y, 0, _filas_ajustes.size() - 1)
			elif d.x != 0:
				if d.x < 0 and sel_ajuste >= AJUSTES.size():
					zona = "rejilla"
				else:
					_cambiar_ajuste(d.x)
	_marcar()


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("seccion_anterior") or event.is_action_pressed("seccion_siguiente"):
		if fuentes.size() > 1:
			fuente = wrapi(fuente + (-1 if event.is_action_pressed("seccion_anterior") else 1), 0, fuentes.size())
			_leer_fuente()
			_marcar()
	elif event.is_action_pressed("sistema_anterior") or event.is_action_pressed("sistema_siguiente"):
		pestana = wrapi(pestana + (-1 if event.is_action_pressed("sistema_anterior") else 1), 0, PESTANAS.size())
		artista = -1
		sel = 0
		zona = "rejilla"
		_llenar()
	elif event.is_action_pressed("ui_cancel"):
		if pestana == 1 and artista >= 0:
			artista = -1
			sel = 0
			_llenar()
		else:
			cerrar()
	elif event.is_action_pressed("ui_accept"):
		match zona:
			"fuentes":
				if fuente >= fuentes.size():
					_anadir_fuente()
				else:
					zona = "rejilla"
					_marcar()
			"rejilla":
				_abrir()
			"ajustes":
				_cambiar_ajuste(1)
	elif event.is_action_pressed("accion_x"):
		if zona == "fuentes" and fuente < fuentes.size() and str(fuentes[fuente].nombre) != "Mi música":
			var r := str(fuentes[fuente].ruta)
			BibliotecaMusica.quitar_fuente(r)
			fuentes = BibliotecaMusica.fuentes()
			fuente = 0
			_pintar_fuentes()
			_leer_fuente()
			app.mostrar_estado("Carpeta quitada de Música (los archivos siguen donde estaban).")
		else:
			_todo_aleatorio()
	elif event.is_action_pressed("accion_y"):
		app.sonidos.alternar_pausa()
