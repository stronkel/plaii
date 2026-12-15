class_name SelectorCarpetas
extends Control
## Ventana para elegir una carpeta (o un archivo) con mando, ratón o teclado.
## Empieza en «Este equipo»: unidades, carpetas habituales, microSD/USB, el NAS de Windows por red
## y las carpetas ya configuradas. ▲▼ moverse · A abrir · B subir · Y elegir esta carpeta ·
## X nueva carpeta · Start escribir la ruta (p. ej. \\NAS\retro).

signal elegido(ruta: String)
signal cancelado

const ALTO_FILA := 54
const RAIZ := ""               # «Este equipo»

var app: Node
var titulo_texto := ""
var modo := "carpeta"          # "carpeta" | "archivo"
var extensiones: PackedStringArray = []
var ruta := RAIZ
var entradas: Array = []       # [{nombre, ruta, tipo: "dir"|"archivo"|"subir", icono, detalle}]
var seleccion := 0
var escribiendo := ""          # "" | "nueva" | "ruta"

var _panel: PanelContainer
var _ruta_label: Label
var _scroll: ScrollContainer
var _caja: VBoxContainer
var _filas: Array = []
var _entrada_texto: LineEdit
var _entrada_panel: PanelContainer
var _entrada_titulo: Label


func _init(p_app: Node, p_titulo: String, inicial: String, p_modo := "carpeta", p_ext: PackedStringArray = []) -> void:
	app = p_app
	titulo_texto = p_titulo
	modo = p_modo
	extensiones = p_ext
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 15
	var velo := ColorRect.new()
	velo.color = Tema.velo()
	velo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(velo)
	Tema.clicable(velo, func(): cerrar(true))   # clic fuera: cancelar

	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 28, 18))
	_panel.set_anchors_preset(PRESET_FULL_RECT)
	_panel.offset_left = 120
	_panel.offset_right = -120
	_panel.offset_top = 136
	_panel.offset_bottom = -110
	add_child(_panel)
	var margen := MarginContainer.new()
	for lado in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 22)
	_panel.add_child(margen)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	margen.add_child(col)
	var cab := Tema.etiqueta(26, Tema.TEXTO, true)
	cab.text = titulo_texto
	col.add_child(cab)
	_ruta_label = Tema.etiqueta(16, Tema.TEXTO_SUAVE, true)
	_ruta_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_ruta_label.clip_text = true
	col.add_child(_ruta_label)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	col.add_child(_scroll)
	_caja = VBoxContainer.new()
	_caja.size_flags_horizontal = SIZE_EXPAND_FILL
	_caja.add_theme_constant_override("separation", 6)
	_scroll.add_child(_caja)

	# Cuadro para escribir (nombre de carpeta nueva o ruta).
	_entrada_panel = PanelContainer.new()
	_entrada_panel.add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE, 18, 12))
	_entrada_panel.visible = false
	col.add_child(_entrada_panel)
	var fila_e := VBoxContainer.new()
	_entrada_panel.add_child(fila_e)
	_entrada_titulo = Tema.etiqueta(15, Tema.TEXTO_SUAVE, true)
	fila_e.add_child(_entrada_titulo)
	_entrada_texto = LineEdit.new()
	_entrada_texto.add_theme_font_size_override("font_size", 20)
	_entrada_texto.text_submitted.connect(func(_t): _confirmar_texto())
	fila_e.add_child(_entrada_texto)

	var inicio := inicial.replace("\\", "/")
	if modo == "archivo" and inicio != "" and not DirAccess.dir_exists_absolute(inicio):
		inicio = inicio.get_base_dir()
	while inicio != "" and not DirAccess.dir_exists_absolute(inicio):
		var padre := inicio.get_base_dir()
		inicio = "" if padre == inicio else padre
	abrir(inicio)


# ---------- Contenido ----------

func abrir(nueva: String) -> void:
	var anterior := ruta
	ruta = nueva
	entradas.clear()
	if ruta == RAIZ:
		entradas = _lugares()
	else:
		entradas.append({"nombre": "Subir", "ruta": _padre(ruta), "tipo": "subir", "icono": "volver", "detalle": ""})
		var dir := DirAccess.open(ruta)
		if dir == null:
			app.mostrar_estado("No se puede abrir %s." % ruta, true)
			ruta = anterior
			if anterior != nueva:
				abrir(anterior)
			return
		dir.include_hidden = false
		var carpetas := Array(dir.get_directories())
		carpetas.sort_custom(func(a, b): return a.naturalnocasecmp_to(b) < 0)
		for c in carpetas:
			if c.begins_with(".") or c.begins_with("$"):
				continue
			entradas.append({"nombre": c, "ruta": ruta.path_join(c), "tipo": "dir", "icono": "carpeta", "detalle": ""})
		if modo == "archivo":
			var archivos := Array(dir.get_files())
			archivos.sort_custom(func(a, b): return a.naturalnocasecmp_to(b) < 0)
			for f in archivos:
				if extensiones.is_empty() or f.get_extension().to_lower() in extensiones:
					entradas.append({"nombre": f, "ruta": ruta.path_join(f), "tipo": "archivo", "icono": "archivo", "detalle": ""})
	# Al subir, queda elegida la carpeta de la que se venía.
	seleccion = 0
	for i in entradas.size():
		if entradas[i].ruta == anterior and entradas[i].tipo != "subir":
			seleccion = i
	_pintar()


## Raíz: unidades, carpetas del usuario, soportes extraíbles, red y lo ya configurado.
func _lugares() -> Array:
	var res: Array = []
	var vistos := {}
	var poner := func(nombre: String, r: String, icono: String, detalle := ""):
		r = r.replace("\\", "/")
		if r == "" or vistos.has(r) or not DirAccess.dir_exists_absolute(r):
			return
		vistos[r] = true
		res.append({"nombre": nombre, "ruta": r, "tipo": "dir", "icono": icono, "detalle": detalle if detalle != "" else r})
	for clave in ["biblioteca", "roms", "media"]:
		var r := str(Config.obtener(["rutas", clave], ""))
		if r != "":
			poner.call("Configurada · %s" % clave.capitalize(), r, "estrella")
	var casa := OS.get_environment("USERPROFILE") if OS.get_name() == "Windows" else OS.get_environment("HOME")
	poner.call("Carpeta personal", casa, "usuario")
	for par in [["Escritorio", OS.SYSTEM_DIR_DESKTOP], ["Documentos", OS.SYSTEM_DIR_DOCUMENTS], ["Descargas", OS.SYSTEM_DIR_DOWNLOADS]]:
		poner.call(par[0], OS.get_system_dir(par[1]), "carpeta")
	if OS.get_name() == "Windows":
		for i in DirAccess.get_drive_count():
			var u := DirAccess.get_drive_name(i)
			poner.call("Unidad %s" % u, u + "/", "disco")
	elif OS.get_name() == "macOS":
		# Mac: discos, USB y carpetas del NAS conectadas (Finder → Ir → Conectarse al servidor) en /Volumes.
		for d in DirAccess.get_directories_at("/Volumes"):
			if d != "Macintosh HD":
				poner.call("Disco o red · %s" % d, "/Volumes".path_join(d), "disco")
		poner.call("Raíz del sistema", "/", "ajustes")
	else:
		# microSD y USB (Steam Deck: /run/media/deck/<etiqueta> o /run/media/<etiqueta>), montajes del NAS.
		for base in ["/run/media/" + OS.get_environment("USER"), "/run/media", "/media/" + OS.get_environment("USER"), "/mnt"]:
			if DirAccess.dir_exists_absolute(base):
				for d in DirAccess.get_directories_at(base):
					if d != OS.get_environment("USER"):
						poner.call("%s · %s" % [("Tarjeta o disco" if base.begins_with("/run/media") or base.begins_with("/media") else "Montaje"), d], base.path_join(d), "disco")
		poner.call("Raíz del sistema", "/", "ajustes")
	return res


func _padre(r: String) -> String:
	var p := r.trim_suffix("/").get_base_dir()
	if p == "" or p == r or (OS.get_name() == "Windows" and r.length() <= 3):
		return RAIZ
	if p.ends_with(":"):
		p += "/"
	return p


func _pintar() -> void:
	_ruta_label.text = "Este equipo" if ruta == RAIZ else ruta
	for f in _filas:
		f.queue_free()
	_filas.clear()
	for i in entradas.size():
		var e: Dictionary = entradas[i]
		var fila := PanelContainer.new()
		fila.custom_minimum_size.y = ALTO_FILA
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		fila.add_child(h)
		var ic := Tema.icono(e.icono if ResourceLoader.exists("res://iconos/%s.svg" % e.icono) else "carpeta", 24, Tema.TEXTO)
		ic.size_flags_vertical = SIZE_SHRINK_CENTER
		h.add_child(ic)
		var nombre := Tema.etiqueta(19, Tema.TEXTO, true)
		nombre.text = ("‹  " if e.tipo == "subir" else "") + e.nombre
		nombre.size_flags_horizontal = SIZE_EXPAND_FILL
		nombre.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nombre.clip_text = true
		h.add_child(nombre)
		if e.detalle != "":
			var det := Tema.etiqueta(14, Tema.TEXTO_SUAVE, true)
			det.text = e.detalle
			det.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			det.clip_text = true
			det.custom_minimum_size.x = 380
			det.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			h.add_child(det)
		Tema.clicable(fila, _on_fila.bind(i))
		_caja.add_child(fila)
		_filas.append(fila)
	if entradas.is_empty():
		var vacio := Tema.etiqueta(18, Tema.TEXTO_SUAVE, true)
		vacio.text = "Carpeta vacía"
		_caja.add_child(vacio)
		_filas.append(vacio)
	_marcar()
	if app:
		app.actualizar_ayuda()


func _marcar() -> void:
	for i in mini(_filas.size(), entradas.size()):
		var activa: bool = i == seleccion
		var s := Tema.caja(Tema.SUPERFICIE if activa else Color(Tema.SUPERFICIE, 0.55), 14, 6 if activa else 0)
		s.content_margin_left = 16
		s.content_margin_right = 16
		if activa:
			s.border_color = Tema.ACENTO
			s.set_border_width_all(3)
		_filas[i].add_theme_stylebox_override("panel", s)
	if seleccion < _filas.size():
		var y := seleccion * (ALTO_FILA + 6)
		if y < _scroll.scroll_vertical:
			_scroll.scroll_vertical = y
		elif y + ALTO_FILA > _scroll.scroll_vertical + _scroll.size.y:
			_scroll.scroll_vertical = int(y + ALTO_FILA - _scroll.size.y)


# ---------- Interfaz de modal para App ----------

func titulo() -> String:
	return titulo_texto


func ayuda() -> Array:
	if escribiendo != "":
		return [["B", "Cancelar"], ["A", "Aceptar"]]
	var res := [["B", "Atrás"]]
	if ruta != RAIZ:
		if modo == "carpeta":
			res.append(["Y", "Elegir esta carpeta"])
		res.append(["X", "Nueva carpeta"])
	res.append(["Start", "Escribir ruta"])
	res.append(["A", "Abrir" if modo == "carpeta" else "Abrir / elegir"])
	return res


func mover(d: Vector2i) -> void:
	if escribiendo != "" or entradas.is_empty():
		return
	if d.y != 0:
		seleccion = clampi(seleccion + d.y, 0, entradas.size() - 1)
		_marcar()
	elif d.x < 0 and ruta != RAIZ:
		abrir(_padre(ruta))
	elif d.x > 0 and entradas[seleccion].tipo == "dir":
		abrir(entradas[seleccion].ruta)


func rueda(paso: int) -> void:
	mover(Vector2i(0, paso))


func ocupado() -> bool:
	return escribiendo != ""


func entrada(event: InputEvent) -> void:
	if escribiendo != "":
		return
	if event.is_action_pressed("ui_cancel"):
		if ruta == RAIZ:
			cerrar(true)
		else:
			abrir(_padre(ruta))
	elif event.is_action_pressed("ui_accept"):
		_activar(seleccion)
	elif event.is_action_pressed("accion_y") and ruta != RAIZ and modo == "carpeta":
		_elegir(ruta)
	elif event.is_action_pressed("accion_x") and ruta != RAIZ:
		_empezar_texto("nueva")
	elif event.is_action_pressed("filtro"):
		_empezar_texto("ruta")


func _on_fila(i: int) -> void:
	if escribiendo != "":
		return
	if i != seleccion:
		seleccion = i
		_marcar()
	else:
		_activar(i)


func _activar(i: int) -> void:
	if i >= entradas.size():
		return
	var e: Dictionary = entradas[i]
	if e.tipo == "archivo":
		_elegir(e.ruta)
	else:
		abrir(e.ruta)


func _elegir(r: String) -> void:
	elegido.emit(r)
	cerrar(false)


func cerrar(cancelar: bool) -> void:
	if cancelar:
		cancelado.emit()
	if app:
		app.cerrar_modal(self)
	queue_free()


# ---------- Escribir: carpeta nueva o ruta ----------

func _empezar_texto(que: String) -> void:
	escribiendo = que
	_entrada_panel.visible = true
	_entrada_titulo.text = "Nombre de la carpeta nueva (en %s)" % ruta if que == "nueva" else "Ruta (también de red, p. ej. \\\\NAS\\retro)"
	_entrada_texto.text = "Plaii" if que == "nueva" and not DirAccess.dir_exists_absolute(ruta.path_join("Plaii")) else ("" if que == "nueva" else ruta)
	if app.usando_mando:
		var t: TecladoPantalla = app.escribir(_entrada_titulo.text, _entrada_texto.text)
		t.aceptado.connect(func(txt: String):
			_entrada_texto.text = txt
			_confirmar_texto())
		t.cancelado.connect(_terminar_texto)
		return
	_entrada_texto.grab_focus()
	_entrada_texto.select_all()
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_show(_entrada_texto.text)
	app.actualizar_ayuda()


func _confirmar_texto() -> void:
	var t := _entrada_texto.text.strip_edges().trim_prefix("\"").trim_suffix("\"")
	var que := escribiendo
	_terminar_texto()
	if t == "":
		return
	if que == "nueva":
		if t.contains("/") or t.contains("\\"):
			app.mostrar_estado("El nombre no puede llevar barras.", true)
			return
		var nueva := ruta.path_join(t)
		var err := DirAccess.make_dir_recursive_absolute(nueva)
		if err != OK:
			app.mostrar_estado("No se pudo crear la carpeta (¿permisos?).", true)
			return
		abrir(nueva)
		app.mostrar_estado("Carpeta «%s» creada. Pulsa Y para elegirla." % t)
	else:
		t = t.replace("\\", "/")
		if DirAccess.dir_exists_absolute(t):
			abrir(t)
		elif modo == "archivo" and FileAccess.file_exists(t):
			_elegir(t)
		else:
			app.mostrar_estado("No encuentro %s." % t, true)


func _terminar_texto() -> void:
	escribiendo = ""
	_entrada_panel.visible = false
	_entrada_texto.release_focus()
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()
	app.actualizar_ayuda()


## Mientras se escribe, B / Esc cancela (el resto de teclas van al cuadro de texto).
func _input(event: InputEvent) -> void:
	if escribiendo == "" or app.tapado(self):
		return
	var cancelar: bool = (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE) \
		or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B)
	var aceptar: bool = event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_A
	if cancelar:
		get_viewport().set_input_as_handled()
		_terminar_texto()
	elif aceptar:
		get_viewport().set_input_as_handled()
		_confirmar_texto()
