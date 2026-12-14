class_name SeccionMedia
extends Seccion
## Media: el disco que hay en el lector (juego, película, música) y las «apps» de streaming y
## servicios (Jellyfin del NAS, YouTube, Netflix…), como en el menú de una consola de salón.
## ◀▶▲▼ eligen · A abre · X quita una app · Start añade una web · B Inicio.

const TAM := Vector2(210, 150)
const SEP := 18

var sel := 0
var _items: Array = []          # [{tipo: "disco"|"app"|"anadir"|"jellyfin", ...}]
var _tarjetas: Array = []
var _rejilla: GridContainer
var _fila_disco: HBoxContainer   # el disco va solo, arriba y más grande
var _nota: Label


func _ready() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(PRESET_FULL_RECT)
	col.offset_left = 60
	col.offset_right = -60
	col.offset_top = 6
	col.add_theme_constant_override("separation", 16)
	add_child(col)
	_nota = Tema.etiqueta(15, Tema.TEXTO_SUAVE)
	_nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_nota)
	_fila_disco = HBoxContainer.new()
	col.add_child(_fila_disco)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	col.add_child(scroll)
	_rejilla = GridContainer.new()
	_rejilla.columns = 5
	_rejilla.add_theme_constant_override("h_separation", SEP)
	_rejilla.add_theme_constant_override("v_separation", SEP)
	scroll.add_child(_rejilla)
	refrescar()


func al_mostrar() -> void:
	refrescar()


func titulo() -> String:
	return "Media"


func ayuda() -> Array:
	var r := [["B", "Inicio"]]
	if sel < _items.size() and _items[sel].tipo == "app":
		r.append(["X", "Quitar"])
		r.append(["Y", "Anclar a Inicio"])
	elif sel < _items.size() and _items[sel].tipo == "musica":
		r.append(["Y", "Anclar a Inicio"])
	r.append(["Start", "Añadir web"])
	r.append(["A", "Abrir"])
	return r


func refrescar() -> void:
	if _rejilla == null:
		return
	for c in _rejilla.get_children() + _fila_disco.get_children():
		c.queue_free()
	_items.clear()
	_tarjetas.clear()
	var disco: Dictionary = app.lector.disco if app.lector else {}
	if not disco.is_empty():
		_items.append({"tipo": "disco", "disco": disco})
	_items.append({"tipo": "musica"})
	if str(Config.obtener(["rutas", "jellyfin"], "")) == "":
		_items.append({"tipo": "jellyfin"})
	for a in AppsMedia.lista():
		_items.append({"tipo": "app", "app": a})
	_items.append({"tipo": "anadir"})
	for i in _items.size():
		var t := _tarjeta(_items[i])
		var idx := i
		Tema.clicable(t, func():
			if sel == idx:
				_abrir()
			else:
				sel = idx
				_pintar())
		(_fila_disco if _items[i].tipo == "disco" else _rejilla).add_child(t)
		_tarjetas.append(t)
	sel = clampi(sel, 0, _items.size() - 1)
	var faltan: Array[String] = []
	if Reproductor.encontrar().is_empty():
		faltan.append("mpv o VLC (películas y CD)")
	if AppsMedia.navegador().is_empty():
		faltan.append("Chrome, Edge o Brave (apps)")
	_nota.text = ("Para todo esto hace falta instalar: " + ", ".join(faltan) + ".") if not faltan.is_empty() \
		else "Mete un disco en el lector y aparece aquí y en Inicio. Home (Guía) cierra lo que esté abierto y vuelve."
	_pintar()


func _tarjeta(it: Dictionary) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(TAM.x * 3 + SEP * 2, TAM.y) if it.tipo == "disco" else TAM
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(v)
	var icono := "play"
	var texto := ""
	var sub := ""
	match it.tipo:
		"disco":
			icono = "disco"
			texto = str(it.disco.etiqueta)
			sub = LectorDiscos.nombre_tipo(it.disco.tipo) + ("  ·  A: jugar" if LectorDiscos.es_juego(it.disco) else "  ·  A: reproducir")
		"musica":
			icono = "app_musica"
			texto = "Música"
			sub = "Tus discos de fondo" if not app.sonidos.reproduciendo() else "Sonando: " + str(app.sonidos.cola_info.get("nombre", ""))
		"jellyfin":
			icono = "app_servidor"
			texto = "Jellyfin"
			sub = "Tus pelis y series del NAS (A: poner su dirección)"
		"app":
			icono = AppsMedia.icono(str(it.app.id))
			texto = str(it.app.nombre)
			sub = str(it.app.url).replace("https://", "").replace("http://", "").get_slice("/", 0)
		"anadir":
			icono = "mas"
			texto = "Añadir web"
			sub = "Cualquier web como app"
	# Dibujo grande y medio transparente en la esquina, como fondo de la tarjeta.
	if it.tipo != "disco":
		var marca := Control.new()
		marca.set_anchors_preset(PRESET_FULL_RECT)
		marca.mouse_filter = MOUSE_FILTER_IGNORE
		marca.clip_contents = true
		var grande := Tema.icono(icono, 0, Color(1, 1, 1, 0.13))
		grande.custom_minimum_size = Vector2.ZERO
		grande.position = Vector2(TAM.x * 0.52, TAM.y * 0.22)
		grande.size = Vector2(TAM.y, TAM.y)
		marca.add_child(grande)
		p.add_child(marca)
		p.move_child(marca, 0)
	var ic := Tema.icono(icono, 44 if it.tipo == "disco" else 40, Color.WHITE)
	ic.size_flags_horizontal = SIZE_SHRINK_CENTER
	ic.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(ic)
	var l := Tema.etiqueta(22 if it.tipo == "disco" else 18, Color.WHITE, true)
	l.text = texto
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.custom_minimum_size = Vector2(p.custom_minimum_size.x - 24, 0)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(l)
	var s := Tema.etiqueta(13, Color(1, 1, 1, 0.8))
	s.text = sub
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	s.custom_minimum_size = l.custom_minimum_size
	s.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(s)
	var color := Tema.ACENTO
	match it.tipo:
		"app": color = AppsMedia.color(str(it.app.id))
		"jellyfin": color = Color("#6a4fb3")
		"musica": color = Color("#d9583b")
		"anadir": color = Tema.TEXTO_SUAVE
	p.set_meta("color", color)
	return p


func _pintar() -> void:
	for i in _tarjetas.size():
		var t: PanelContainer = _tarjetas[i]
		t.add_theme_stylebox_override("panel", Tema.caja(t.get_meta("color"), Tema.RADIO, 8, 5 if i == sel else 0, Tema.ACENTO.lightened(0.3), 12))
		t.scale = Vector2.ONE * (1.04 if i == sel else 1.0)
		t.pivot_offset = t.size / 2
	if app and app.actual == app.MEDIA:
		app.actualizar_ayuda()


func mover(d: Vector2i) -> void:
	if _items.is_empty():
		return
	var cols := _rejilla.columns
	var hay_disco: bool = _items[0].tipo == "disco"
	var base := 1 if hay_disco else 0
	if hay_disco and sel == 0:
		if d.y > 0 or d.x > 0:
			sel = mini(1, _items.size() - 1)
	elif hay_disco and d.y < 0 and sel - base < cols:
		sel = 0
	else:
		sel = clampi(sel + d.x + d.y * cols, base, _items.size() - 1)
	_pintar()


func rueda(paso: int) -> void:
	mover(Vector2i(paso, 0))


func entrada(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_accept"):
		_abrir()
		return true
	if event.is_action_pressed("accion_x") and sel < _items.size() and _items[sel].tipo == "app":
		var a: Dictionary = _items[sel].app
		AppsMedia.quitar(a)
		app.mostrar_estado("%s quitada de Media (se recupera en Ajustes → Media)." % a.nombre)
		refrescar()
		return true
	if event.is_action_pressed("filtro"):
		_anadir()
		return true
	if event.is_action_pressed("accion_y") and sel < _items.size() and _items[sel].tipo == "musica":
		var nm := InicioPaginas.anclar({"tipo": "musica"})
		app.mostrar_estado(("Música anclada en la página %d de Inicio." % (nm + 1)) if nm > 0 else "Ya estaba en Inicio (o no queda sitio).")
		return true
	if event.is_action_pressed("accion_y") and sel < _items.size() and _items[sel].tipo == "app":
		var n := InicioPaginas.anclar({"tipo": "app", "app": _items[sel].app})
		app.mostrar_estado(("Anclada en la página %d de Inicio." % (n + 1)) if n > 0 else "Ya estaba en Inicio (o no queda sitio).")
		return true
	return false


func _abrir() -> void:
	if sel >= _items.size():
		return
	var it: Dictionary = _items[sel]
	match it.tipo:
		"disco":
			app.abrir_disco(it.disco)
		"app":
			app.abrir_app_media(it.app)
		"musica":
			app.abrir_musica()
		"jellyfin":
			app.escribir("Dirección de Jellyfin (p. ej. http://192.168.1.20:8096)", "http://").aceptado.connect(func(t: String):
				var u := t.strip_edges()
				if u.length() > 8:
					Config.poner(["rutas", "jellyfin"], u)
					Config.guardar()
					refrescar())
		"anadir":
			_anadir()


func _anadir() -> void:
	app.escribir("Nombre de la app", "").aceptado.connect(func(nombre: String):
		if nombre.strip_edges() == "":
			return
		app.escribir("Dirección web de %s" % nombre, "https://").aceptado.connect(func(url: String):
			if url.strip_edges().length() > 8:
				AppsMedia.anadir(nombre.strip_edges(), url.strip_edges())
				refrescar()))
