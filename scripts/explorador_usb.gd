class_name ExploradorUsb
extends Control
## Lo que hay en un USB (o disco externo): carpetas y archivos, con la consola de cada juego que
## Plaii reconoce. Se puede jugar desde ahí sin copiar nada o pasar a la biblioteca lo que elijas.
## A: entrar en la carpeta / jugar · X: marcar · Y: copiar a la biblioteca (lo marcado o lo elegido)
## Start: copiar todo el USB · B: subir / cerrar.

var app: Node
var usb: Dictionary
var ruta := ""
var filas: Array = []          # [{nombre, ruta, carpeta, sistema}]
var sel := 0
var marcados: Dictionary = {}  # ruta → true
var _titulo: Label
var _sub: Label
var _scroll: ScrollContainer
var _caja: VBoxContainer
var _paneles: Array = []


func _init(p_app: Node, p_usb: Dictionary) -> void:
	app = p_app
	usb = p_usb
	ruta = str(usb.raiz)
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 20
	var velo := ColorRect.new()
	velo.color = Tema.velo()
	velo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(velo)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 28, 18, 0, Tema.ACENTO, 24))
	panel.set_anchors_preset(PRESET_FULL_RECT)
	panel.offset_left = 120
	panel.offset_right = -120
	panel.offset_top = 50
	panel.offset_bottom = -96
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 14)
	col.add_child(cab)
	var ic := Tema.icono("usb", 34, Tema.ACENTO)
	cab.add_child(ic)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 0)
	cab.add_child(tv)
	_titulo = Tema.etiqueta(24, Tema.TEXTO, true)
	tv.add_child(_titulo)
	_sub = Tema.etiqueta(14, Tema.TEXTO_SUAVE)
	_sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_sub.clip_text = true
	tv.add_child(_sub)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	_caja = VBoxContainer.new()
	_caja.size_flags_horizontal = SIZE_EXPAND_FILL
	_caja.add_theme_constant_override("separation", 6)
	_scroll.add_child(_caja)
	_leer()


func _leer() -> void:
	filas.clear()
	var limpiador := RegEx.create_from_string("\\s*[\\(\\[][^\\)\\]]*[\\)\\]]")
	var exts := Organizador.extensiones_juego(Config.sistemas)
	var dirs := Array(DirAccess.get_directories_at(ruta))
	dirs.sort_custom(func(a, b): return a.naturalnocasecmp_to(b) < 0)
	for d in dirs:
		if d.begins_with(".") or d in ["$RECYCLE.BIN", "System Volume Information"]:
			continue
		filas.append({"nombre": d, "ruta": ruta.path_join(d), "carpeta": true, "sistema": ""})
	var archivos := Array(DirAccess.get_files_at(ruta))
	archivos.sort_custom(func(a, b): return a.naturalnocasecmp_to(b) < 0)
	# Las pistas de un .cue / .gdi van con él: no se enseñan sueltas.
	var acompanan := {}
	for f in archivos:
		for c in DetectorDisco.companeros(ruta.path_join(f)):
			acompanan[c] = true
	for f in archivos:
		var r := ruta.path_join(f)
		if f.begins_with(".") or acompanan.has(r):
			continue
		var id := ""
		if exts.has(f.get_extension().to_lower()):
			id = Biblioteca.sistema_de_archivo(r, Config.sistemas)
		var nombre: String = limpiador.sub(f.get_basename(), "", true).replace("_", " ").strip_edges() if id != "" else f
		filas.append({"nombre": nombre if nombre != "" else f, "ruta": r, "carpeta": false, "sistema": id, "archivo": f})
	sel = clampi(sel, 0, maxi(filas.size() - 1, 0))
	_pintar()


func _pintar() -> void:
	_titulo.text = str(usb.etiqueta)
	var rel := ruta.trim_prefix(str(usb.raiz)).trim_prefix("/").trim_prefix("\\")
	var juegos := filas.filter(func(f): return f.sistema != "").size()
	_sub.text = "%s · %d %s aquí%s" % [("/" + rel) if rel != "" else "Raíz", juegos, "juego" if juegos == 1 else "juegos",
		(" · %d marcados" % marcados.size()) if not marcados.is_empty() else ""]
	for c in _caja.get_children():
		_caja.remove_child(c)
		c.queue_free()
	_paneles.clear()
	if filas.is_empty():
		var v := Tema.etiqueta(18, Tema.TEXTO_SUAVE, true)
		v.text = "Carpeta vacía."
		_caja.add_child(v)
	for i in filas.size():
		var f: Dictionary = filas[i]
		var p := PanelContainer.new()
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		h.mouse_filter = MOUSE_FILTER_IGNORE
		p.add_child(h)
		var marca := Tema.etiqueta(18, Tema.ACENTO, true)
		marca.text = "✔" if marcados.has(f.ruta) else " "
		marca.custom_minimum_size.x = 20
		h.add_child(marca)
		var icono := "carpeta" if f.carpeta else ("juegos" if f.sistema != "" else "archivo")
		h.add_child(Tema.icono(icono, 26, Tema.TEXTO if (f.carpeta or f.sistema != "") else Tema.TEXTO_SUAVE))
		var n := Tema.etiqueta(18, Tema.TEXTO if (f.carpeta or f.sistema != "") else Tema.TEXTO_SUAVE, f.carpeta or f.sistema != "")
		n.text = str(f.nombre)
		n.size_flags_horizontal = SIZE_EXPAND_FILL
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		n.clip_text = true
		h.add_child(n)
		if f.sistema != "":
			var chip := PanelContainer.new()
			chip.add_theme_stylebox_override("panel", Tema.pildora(Tema.color_sistema(f.sistema), 12, 4))
			var cl := Tema.etiqueta(13, Color.WHITE, true)
			cl.text = str(Config.sistemas[f.sistema].nombre)
			chip.add_child(cl)
			h.add_child(chip)
		var k := i
		Tema.clicable(p, func():
			if sel == k:
				_abrir()
			else:
				sel = k
				_marcar())
		_caja.add_child(p)
		_paneles.append(p)
	_marcar()
	app.actualizar_ayuda()


func _marcar() -> void:
	for i in _paneles.size():
		var activo := i == sel
		var s := Tema.caja(Tema.SUPERFICIE, 14, 6 if activo else 0)
		s.content_margin_left = 14
		s.content_margin_right = 14
		s.content_margin_top = 8
		s.content_margin_bottom = 8
		if activo:
			s.border_color = Tema.ACENTO
			s.set_border_width_all(3)
		_paneles[i].add_theme_stylebox_override("panel", s)
	_asegurar_visible.call_deferred()
	app.actualizar_ayuda()


# ---------- Acciones ----------

func _abrir() -> void:
	if sel >= filas.size():
		return
	var f: Dictionary = filas[sel]
	if f.carpeta:
		ruta = f.ruta
		sel = 0
		_leer()
	elif f.sistema != "":
		# Se juega desde el USB, sin copiarlo.
		cerrar()
		app.jugar(f.sistema, {"nombre": f.nombre, "ruta": f.ruta, "archivo": f.archivo})
	else:
		app.mostrar_estado("Plaii no reconoce ese archivo como juego.", true)


func _subir() -> void:
	if ruta == str(usb.raiz) or ruta.length() <= str(usb.raiz).length():
		cerrar()
		return
	var antes := ruta
	ruta = ruta.get_base_dir()
	_leer()
	for i in filas.size():
		if filas[i].ruta == antes:
			sel = i
	_marcar()


func _alternar_marca() -> void:
	if sel >= filas.size():
		return
	var r: String = filas[sel].ruta
	if marcados.has(r):
		marcados.erase(r)
	else:
		marcados[r] = true
	var antes := sel
	_pintar()
	sel = mini(antes + 1, filas.size() - 1)
	_marcar()


func _copiar(todo: bool) -> void:
	if not Config.configurado():
		app.mostrar_estado("Primero elige la carpeta de la biblioteca en Ajustes.", true)
		return
	var rutas: Array = []
	if not todo:
		rutas = marcados.keys() if not marcados.is_empty() else ([filas[sel].ruta] if sel < filas.size() else [])
		if rutas.is_empty():
			return
	app.abrir_modal(VentanaImportar.new(app, str(usb.etiqueta) if not todo else str(usb.raiz), rutas))


func cerrar() -> void:
	app.cerrar_modal(self)
	queue_free()


# ---------- Interfaz de ventana para App ----------

func titulo() -> String:
	return str(usb.etiqueta)


func ayuda() -> Array:
	var a := "Abrir"
	if sel < filas.size() and not filas[sel].carpeta:
		a = "Jugar" if filas[sel].sistema != "" else "—"
	var r: Array = [["B", "Cerrar" if ruta == str(usb.raiz) else "Subir"], ["X", "Marcar"],
		["Y", "Copiar %s" % ("marcados" if not marcados.is_empty() else "a la biblioteca")], ["Start", "Copiar todo"]]
	if a != "—":
		r.append(["A", a])
	return r


func ocupado() -> bool:
	return false


func mover(d: Vector2i) -> void:
	if filas.is_empty():
		return
	if d.y != 0:
		sel = clampi(sel + d.y, 0, filas.size() - 1)
		_marcar()
	elif d.x < 0:
		_subir()
	elif d.x > 0 and sel < filas.size() and filas[sel].carpeta:
		_abrir()


func rueda(paso: int) -> void:
	mover(Vector2i(0, paso))


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_subir()
	elif event.is_action_pressed("ui_accept"):
		_abrir()
	elif event.is_action_pressed("accion_x"):
		_alternar_marca()
	elif event.is_action_pressed("accion_y"):
		_copiar(false)
	elif event.is_action_pressed("filtro"):
		_copiar(true)


func _asegurar_visible() -> void:
	if sel < _paneles.size() and is_instance_valid(_paneles[sel]) and _scroll.is_ancestor_of(_paneles[sel]):
		_scroll.ensure_control_visible(_paneles[sel])
