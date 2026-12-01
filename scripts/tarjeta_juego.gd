class_name TarjetaJuego
extends Control
## Tarjeta abierta de un juego (vista «Juego» de la Biblioteca): pestañas Trofeos, Capturas,
## Partidas y Comunidad, que se cambian con LB/RB o ◀▶ en la cabecera.
## Trofeos: filtro con X (por conseguir / conseguidos / todos) y la lista de la web si hay cuenta.
## Capturas: A abre el visor. Partidas: A sigue desde esa ranura. B cierra.

const PESTANAS := ["trofeos", "capturas", "partidas", "datos", "comunidad"]
const NOMBRES := {"trofeos": "Trofeos", "capturas": "Capturas y vídeos", "partidas": "Partidas", "datos": "Datos", "comunidad": "Comunidad"}
const FILTROS := ["por_conseguir", "conseguidos", "todos"]
const NOMBRES_FILTRO := {"por_conseguir": "Por conseguir", "conseguidos": "Conseguidos", "todos": "Todos"}

var app: Node
var sistema_id: String
var juego: Dictionary
var pestana := "trofeos"
var filtro := "por_conseguir"
var sel := 0
var _pestanas: HBoxContainer
var _resumen: Label
var _scroll: ScrollContainer
var _caja: Container
var _items: Array = []        # Controles elegibles
var _datos: Array = []        # lo que hace A en cada uno
var _logros: Array = []
var _logros_web := false
var _turno := 0


func _init(p_app: Node, p_sistema: String, p_juego: Dictionary, p_pestana := "trofeos") -> void:
	app = p_app
	sistema_id = p_sistema
	juego = p_juego
	pestana = p_pestana if p_pestana in PESTANAS else "trofeos"
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 20
	var velo := ColorRect.new()
	velo.color = Color(0.03, 0.04, 0.07, 0.88)
	velo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(velo)
	Tema.clicable(velo, cerrar)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 28, 18, 0, Tema.ACENTO, 24))
	panel.set_anchors_preset(PRESET_FULL_RECT)
	panel.offset_left = 90
	panel.offset_right = -90
	panel.offset_top = 50
	panel.offset_bottom = -96
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 16)
	col.add_child(cab)
	var t := Tema.etiqueta(26, Tema.TEXTO, true)
	t.text = str(juego.get("nombre", ""))
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t.clip_text = true
	cab.add_child(t)
	_resumen = Tema.etiqueta(16, Tema.TEXTO_SUAVE, true)
	cab.add_child(_resumen)
	_pestanas = HBoxContainer.new()
	_pestanas.add_theme_constant_override("separation", 10)
	col.add_child(_pestanas)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	_cargar_logros()
	_pintar()


func _entrada_registro() -> Dictionary:
	return app.logros._registro.get(sistema_id + "|" + str(juego.get("ruta", "")), {})


func _cargar_logros() -> void:
	var e := _entrada_registro()
	_logros = Array(e.get("logros", []))
	var gid := int(e.get("id", 0))
	if gid > 0 and app.logros.conectado:
		_traer_web(gid)


func _traer_web(gid: int) -> void:
	var lista: Array = await app.logros.logros_web(gid)
	if not is_instance_valid(self) or lista.is_empty():
		return
	_logros = lista
	_logros_web = true
	if pestana == "trofeos":
		_pintar()


# ---------- Pintado ----------

func _pintar() -> void:
	_turno += 1
	for c in _pestanas.get_children():
		_pestanas.remove_child(c)
		c.queue_free()
	for p in PESTANAS:
		var chip := PanelContainer.new()
		var activa: bool = p == pestana
		chip.add_theme_stylebox_override("panel", Tema.pildora(Tema.ACENTO if activa else Tema.SUPERFICIE, 18, 8))
		var l := Tema.etiqueta(16, Color.WHITE if activa else Tema.TEXTO, true)
		l.text = NOMBRES[p]
		chip.add_child(l)
		var k: String = p
		Tema.clicable(chip, func(): _ir(k))
		_pestanas.add_child(chip)
	if _caja:
		_scroll.remove_child(_caja)
		_caja.queue_free()
	_items.clear()
	_datos.clear()
	if pestana == "capturas":
		var g := GridContainer.new()
		g.columns = 4
		g.add_theme_constant_override("h_separation", 12)
		g.add_theme_constant_override("v_separation", 12)
		_caja = g
	else:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		_caja = v
	_caja.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.add_child(_caja)
	match pestana:
		"trofeos": _pintar_trofeos()
		"capturas": _pintar_capturas()
		"partidas": _pintar_partidas()
		"datos": _pintar_datos()
		"comunidad": _pintar_comunidad()
	sel = clampi(sel, 0, maxi(_items.size() - 1, 0))
	_marcar()
	app.actualizar_ayuda()


func _vacio(texto: String) -> void:
	var l := Tema.etiqueta(18, Tema.TEXTO_SUAVE, true)
	l.text = texto
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 900
	_caja.add_child(l)


func _pintar_trofeos() -> void:
	var hechos := _logros.filter(func(l): return l.get("desbloqueado", false))
	var puntos := 0
	var puntos_hechos := 0
	for l in _logros:
		puntos += int(l.get("puntos", 0))
		if l.get("desbloqueado", false):
			puntos_hechos += int(l.get("puntos", 0))
	_resumen.text = "%d de %d · %d / %d pts · X: %s" % [hechos.size(), _logros.size(), puntos_hechos, puntos, NOMBRES_FILTRO[filtro]]
	if _logros.is_empty():
		_vacio("Aún no hay datos de logros de este juego. Juega una vez con tu cuenta de RetroAchievements conectada (Perfil → Trofeos).")
		return
	var faltan := _logros.filter(func(l): return not l.get("desbloqueado", false))
	faltan.sort_custom(func(a, b): return float(a.get("porcentaje", 0.0)) > float(b.get("porcentaje", 0.0)))
	hechos.sort_custom(func(a, b): return _fecha(a) > _fecha(b))
	var mostrar: Array
	match filtro:
		"por_conseguir": mostrar = faltan
		"conseguidos": mostrar = hechos
		_: mostrar = faltan + hechos
	if mostrar.is_empty():
		_vacio("¡Los tienes todos!" if filtro == "por_conseguir" else "Todavía ninguno.")
		return
	for l in mostrar:
		var fila := PanelContainer.new()
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		fila.add_child(h)
		var ins := TextureRect.new()
		ins.custom_minimum_size = Vector2(64, 64)
		ins.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ins.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(ins)
		var hecho: bool = l.get("desbloqueado", false)
		var url := str(l.get("insignia" if hecho else "insignia_bloqueada", l.get("insignia", "")))
		app.logros.insignia(url, func(tx): if is_instance_valid(ins): ins.texture = tx)
		var c := VBoxContainer.new()
		c.size_flags_horizontal = SIZE_EXPAND_FILL
		c.add_theme_constant_override("separation", 2)
		h.add_child(c)
		var t := Tema.etiqueta(18, Tema.TEXTO, true)
		t.text = str(l.get("titulo", ""))
		c.add_child(t)
		var d := Tema.etiqueta(15, Tema.TEXTO_SUAVE)
		d.text = str(l.get("descripcion", ""))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c.add_child(d)
		if not hecho and float(l.get("porcentaje", 0.0)) > 0.0:
			var b := ProgressBar.new()
			b.custom_minimum_size = Vector2(0, 8)
			b.show_percentage = false
			b.value = float(l.porcentaje)
			c.add_child(b)
		var der := Tema.etiqueta(15, Tema.FAVORITO if hecho else Tema.TEXTO_SUAVE, true)
		der.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		der.size_flags_vertical = SIZE_SHRINK_CENTER
		var f := _fecha(l)
		der.text = "%d pts" % int(l.get("puntos", 0))
		if hecho and f > 0:
			der.text += "\n" + Time.get_date_string_from_unix_time(f)
		elif str(l.get("progreso", "")) != "":
			der.text = str(l.progreso) + "\n" + der.text
		h.add_child(der)
		_caja.add_child(fila)
		_items.append(fila)
		_datos.append({})


## Fecha de un logro: número (del cliente) o texto «AAAA-MM-DD hh:mm:ss» (de la web).
func _fecha(l: Dictionary) -> int:
	var f = l.get("fecha", 0)
	if typeof(f) == TYPE_STRING:
		return Time.get_unix_time_from_datetime_string(str(f).replace(" ", "T")) if str(f) != "" else 0
	return int(f)


func _pintar_capturas() -> void:
	var caps := SeccionGaleria.capturas_de(sistema_id, juego)
	_resumen.text = "%d" % caps.size()
	if caps.is_empty():
		_vacio("Aún no hay capturas de este juego. Mientras juegas: botón de captura (o Select + R1). Cuando salta un trofeo se hace una sola.")
		return
	var rutas: Array = []
	for c in caps:
		rutas.append(str(c.ruta))
	var turno := _turno
	for i in caps.size():
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(250, 141)
		p.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		var tr := TextureRect.new()
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.mouse_filter = MOUSE_FILTER_IGNORE
		p.add_child(tr)
		_caja.add_child(p)
		_items.append(p)
		_datos.append({"visor": i, "rutas": rutas})
		var k := i
		Tema.clicable(p, func():
			sel = k
			_hacer())
		_miniatura.call_deferred(str(caps[i].ruta), tr, turno)


func _miniatura(ruta: String, tr: TextureRect, turno: int) -> void:
	if turno != _turno or not is_instance_valid(tr):
		return
	var im := Image.load_from_file(ruta) if ruta.get_extension().to_lower() in ["png", "jpg", "jpeg", "webp"] else null
	if im == null:
		return
	if im.get_width() > 400:
		im.resize(400, int(400.0 * im.get_height() / im.get_width()))
	tr.texture = ImageTexture.create_from_image(im)


func _pintar_partidas() -> void:
	_resumen.text = ""
	if not Integrado.puede(sistema_id):
		_vacio("Este juego se abre con su emulador o su tienda: las partidas las guarda él.")
		return
	var stats := Actividad.de_juego(sistema_id, str(juego.get("ruta", "")))
	_resumen.text = ("%s jugado · %d sesiones" % [Actividad.duracion(stats.total), stats.partidas]) if stats.partidas > 0 else "Sin jugar"
	var alguna := false
	for r in ["auto"] + JuegoIntegrado.RANURAS:
		var inf := Integrado.info_ranura(sistema_id, juego, r)
		if not inf.existe:
			continue
		alguna = true
		var fila := PanelContainer.new()
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		fila.add_child(h)
		var mini := TextureRect.new()
		mini.custom_minimum_size = Vector2(160, 90)
		mini.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mini.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		mini.texture = inf.miniatura
		h.add_child(mini)
		var c := VBoxContainer.new()
		c.size_flags_horizontal = SIZE_EXPAND_FILL
		c.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_child(c)
		var t := Tema.etiqueta(19, Tema.TEXTO, true)
		t.text = "Guardado automático" if r == "auto" else "Ranura " + r
		c.add_child(t)
		var d := Tema.etiqueta(15, Tema.TEXTO_SUAVE)
		d.text = "%s · A: seguir desde aquí" % inf.fecha
		c.add_child(d)
		_caja.add_child(fila)
		_items.append(fila)
		_datos.append({"ranura": r})
	if not alguna:
		_vacio("Sin estados guardados todavía. Al salir del juego se guarda uno automático; en la pausa (Estados) tienes 4 ranuras.")


func _pintar_datos() -> void:
	_resumen.text = str(Config.sistemas.get(sistema_id, {}).get("nombre", sistema_id))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 24)
	_caja.add_child(fila)
	var caja := TextureRect.new()
	caja.custom_minimum_size = Vector2(240, 340)
	caja.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	caja.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	caja.texture = app.medios.textura(Medios.clave_de(sistema_id, juego, "cover"))
	if caja.texture == null:
		caja.texture = app.medios.textura(Medios.clave_de(sistema_id, juego, "icon"))
	fila.add_child(caja)
	var rejilla := GridContainer.new()
	rejilla.columns = 2
	rejilla.add_theme_constant_override("h_separation", 22)
	rejilla.add_theme_constant_override("v_separation", 8)
	rejilla.size_flags_horizontal = SIZE_EXPAND_FILL
	fila.add_child(rejilla)
	var d: Dictionary = app.medios.info(sistema_id, juego)
	var act := Actividad.de_juego(sistema_id, str(juego.get("ruta", "")))
	var ruta := str(juego.get("ruta", ""))
	var tam := FileAccess.open(ruta, FileAccess.READ).get_length() if FileAccess.file_exists(ruta) else 0
	var pares: Array = [
		["Año", d.get("year", "")], ["Género", d.get("genre", "")], ["Desarrolla", d.get("developer", "")],
		["Distribuye", d.get("publisher", "")], ["Saga", d.get("franchise", "")], ["Jugadores", d.get("players", "")],
		["Región", d.get("region", "")], ["Serie", d.get("serial", "")],
		["Tiempo jugado", Actividad.duracion(act.total) if act.partidas > 0 else "sin jugar"],
		["Veces jugado", act.partidas if act.partidas > 0 else ""], ["Última vez", str(act.ultima).replace("T", " ").left(16)],
		["Emulador", Integrado.etiqueta(sistema_id) if Integrado.puede(sistema_id) else "el instalado"],
		["Archivo", ruta.get_file()], ["Tamaño", String.humanize_size(tam) if tam > 0 else ""],
		["Favorito", "sí" if Favoritos.es_favorito(sistema_id, ruta) else ""],
	]
	for par in pares:
		var v = par[1]
		if v == null or str(v) == "" or str(v) == "0":
			continue
		var k := Tema.etiqueta(15, Tema.TEXTO_SUAVE, true)
		k.text = str(par[0])
		rejilla.add_child(k)
		var val := Tema.etiqueta(16, Tema.TEXTO, true)
		val.text = str(int(v)) if typeof(v) == TYPE_FLOAT else str(v)
		val.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		val.custom_minimum_size.x = 380
		rejilla.add_child(val)
	var p := PanelContainer.new()
	var l := Tema.etiqueta(16, Tema.TEXTO, true)
	l.text = "A: ficha completa (cambiar nombre o carátula, saga, identificar…)"
	p.add_child(l)
	_caja.add_child(p)
	_items.append(p)
	_datos.append({"ficha": true})


func _pintar_comunidad() -> void:
	_resumen.text = ""
	_vacio("La comunidad de cada juego (publicaciones, dibujos y capturas de tus amigos) llega con la nueva Plaza.\nMientras tanto, la Plaza de casa está en Inicio.")


func _marcar() -> void:
	for i in _items.size():
		var activo := i == sel
		var s := Tema.caja(Tema.SUPERFICIE if not activo else Tema.SUPERFICIE.lightened(0.06), 16, 6 if activo else 0)
		s.content_margin_left = 14
		s.content_margin_right = 14
		s.content_margin_top = 10
		s.content_margin_bottom = 10
		if activo:
			s.border_color = Tema.ACENTO
			s.set_border_width_all(3)
		_items[i].add_theme_stylebox_override("panel", s)
	_asegurar_visible.call_deferred()


# ---------- Acciones ----------

func _ir(p: String) -> void:
	pestana = p
	sel = 0
	_pintar()


func _hacer() -> void:
	if sel >= _datos.size():
		return
	var d: Dictionary = _datos[sel]
	if d.has("visor"):
		app.abrir_modal(VisorImagenes.new(app, d.rutas, str(juego.get("nombre", "")), int(d.visor)))
	elif d.has("ficha"):
		cerrar()
		app.abrir_ficha(sistema_id, juego)
	elif d.has("ranura"):
		cerrar()
		app.jugar(sistema_id, juego, str(d.ranura))


func cerrar() -> void:
	app.cerrar_modal(self)
	queue_free()


# ---------- Interfaz de ventana para App ----------

func titulo() -> String:
	return NOMBRES[pestana]


func ayuda() -> Array:
	var r: Array = [["B", "Cerrar"], ["LB/RB", "Pestaña"]]
	if pestana == "trofeos":
		r.append(["X", "Filtro"])
	if pestana in ["capturas", "partidas"] and not _datos.is_empty():
		r.append(["A", "Ver" if pestana == "capturas" else "Seguir"])
	return r


func ocupado() -> bool:
	return false


func mover(d: Vector2i) -> void:
	if _items.is_empty():
		if d.x != 0:
			_ir(PESTANAS[wrapi(PESTANAS.find(pestana) + d.x, 0, PESTANAS.size())])
		return
	if pestana == "capturas":
		var n := sel + d.x + d.y * 4
		if n >= 0 and n < _items.size():
			sel = n
			_marcar()
		elif d.y < 0 and sel < 4:
			pass
		return
	if d.y != 0:
		sel = clampi(sel + d.y, 0, _items.size() - 1)
		_marcar()
	elif d.x != 0:
		_ir(PESTANAS[wrapi(PESTANAS.find(pestana) + d.x, 0, PESTANAS.size())])


func rueda(paso: int) -> void:
	mover(Vector2i(0, paso))


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		cerrar()
	elif event.is_action_pressed("ui_accept"):
		_hacer()
	elif event.is_action_pressed("sistema_anterior") or event.is_action_pressed("seccion_anterior"):
		_ir(PESTANAS[wrapi(PESTANAS.find(pestana) - 1, 0, PESTANAS.size())])
	elif event.is_action_pressed("sistema_siguiente") or event.is_action_pressed("seccion_siguiente"):
		_ir(PESTANAS[wrapi(PESTANAS.find(pestana) + 1, 0, PESTANAS.size())])
	elif event.is_action_pressed("accion_x") and pestana == "trofeos":
		filtro = FILTROS[(FILTROS.find(filtro) + 1) % FILTROS.size()]
		sel = 0
		_pintar()


func _asegurar_visible() -> void:
	if sel < _items.size() and is_instance_valid(_items[sel]) and _scroll.is_ancestor_of(_items[sel]):
		_scroll.ensure_control_visible(_items[sel])
