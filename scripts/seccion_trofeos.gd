class_name SeccionTrofeos
extends Seccion
## Trofeos: logros de RetroAchievements o de Steam (View cambia). Arriba, tu cuenta y puntos; a la izquierda, los juegos con
## logros que has jugado en Plaii (con su progreso); a la derecha, los logros del juego elegido.
## Sin sesión, invita a conectar la cuenta (A).

const ALTO_JUEGO := 78

var seleccion := 0
var juegos: Array = []
var _caja_juegos: VBoxContainer
var _scroll_juegos: ScrollContainer
var _scroll_logros: ScrollContainer
var _caja_logros: VBoxContainer
var _cabecera: HBoxContainer
var _vacio: VBoxContainer
var _cuerpo: HBoxContainer
var _pintando_logros := 0
var en_logros := false     # el foco está en la lista de logros del juego (A en un juego)
var sel_logro := 0
var _lista_logros: Array = []
var _filas_logros: Array = []


func fuente() -> String:
	return "steam" if str(Config.obtener(["interfaz", "trofeos"], "ra")) == "steam" else "ra"


func _ready() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(PRESET_FULL_RECT)
	col.offset_left = 40
	col.offset_right = -40
	col.offset_top = 6
	col.offset_bottom = -6
	col.add_theme_constant_override("separation", 14)
	add_child(col)
	_cabecera = HBoxContainer.new()
	_cabecera.add_theme_constant_override("separation", 14)
	col.add_child(_cabecera)
	_cuerpo = HBoxContainer.new()
	_cuerpo.size_flags_vertical = SIZE_EXPAND_FILL
	_cuerpo.add_theme_constant_override("separation", 22)
	col.add_child(_cuerpo)
	_scroll_juegos = ScrollContainer.new()
	_scroll_juegos.custom_minimum_size.x = 400
	_scroll_juegos.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll_juegos.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_cuerpo.add_child(_scroll_juegos)
	_caja_juegos = VBoxContainer.new()
	_caja_juegos.size_flags_horizontal = SIZE_EXPAND_FILL
	_caja_juegos.add_theme_constant_override("separation", 8)
	_scroll_juegos.add_child(_caja_juegos)
	_scroll_logros = ScrollContainer.new()
	_scroll_logros.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll_logros.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_cuerpo.add_child(_scroll_logros)
	_caja_logros = VBoxContainer.new()
	_caja_logros.size_flags_horizontal = SIZE_EXPAND_FILL
	_caja_logros.add_theme_constant_override("separation", 8)
	_scroll_logros.add_child(_caja_logros)
	_vacio = VBoxContainer.new()
	_vacio.set_anchors_preset(PRESET_CENTER)
	_vacio.alignment = BoxContainer.ALIGNMENT_CENTER
	_vacio.add_theme_constant_override("separation", 12)
	add_child(_vacio)
	app.logros.sesion_cambiada.connect(_pintar)
	app.logros.registro_cambiado.connect(func(): if is_visible_in_tree(): _pintar())
	app.logros.historial_cambiado.connect(func(): if is_visible_in_tree(): _pintar())
	app.steam.cambiado.connect(func(): if is_visible_in_tree(): _pintar())


func al_mostrar() -> void:
	app.logros.refrescar_usuario()
	_pintar()
	if fuente() != "steam":
		app.logros.actualizar_historial()
	if fuente() == "steam" and app.steam.necesita_refresco():
		app.steam.actualizar()


func titulo() -> String:
	return "Trofeos"


func ayuda() -> Array:
	if fuente() == "steam":
		if en_logros:
			return [["B", "Juegos"], ["A", "Ver logro"]]
		return [["B", "Inicio"], ["View", "RetroAchievements"]] + ([["Y", "Actualizar"]] if Steam.configurado() else []) + [["Start", "Amigos"], ["A", "Ver logros"]]
	if not app.logros.disponible():
		return [["B", "Inicio"]]
	if not app.logros.conectado:
		return [["B", "Inicio"], ["View", "Steam"], ["A", "Conectar cuenta"]]
	if en_logros:
		return [["B", "Juegos"], ["X", "Jugar"], ["A", "Ver logro"]]
	return [["B", "Inicio"], ["View", "Steam"], ["X", "Jugar"], ["Start", "Amigos"], ["A", "Ver logros"]]


func entrada(event: InputEvent) -> bool:
	if event.is_action_pressed("filtro"):
		app.ir_a(app.SOCIAL)   # Amigos: dentro de Trofeos (como en las consolas)
		return true
	if event.is_action_pressed("reescanear"):
		Config.poner(["interfaz", "trofeos"], "ra" if fuente() == "steam" else "steam")
		Config.guardar()
		seleccion = 0
		al_mostrar()
		return true
	if en_logros:
		if event.is_action_pressed("ui_cancel"):
			_salir_logros()
			return true
		if event.is_action_pressed("ui_accept") and sel_logro < _lista_logros.size():
			_ver_logro(sel_logro)
			return true
	if fuente() == "steam":
		if event.is_action_pressed("accion_y") and Steam.configurado():
			app.mostrar_estado("Actualizando los logros de Steam…")
			app.steam.actualizar()
			return true
		if event.is_action_pressed("ui_accept") and not en_logros and seleccion < juegos.size():
			_entrar_logros()
		return event.is_action_pressed("ui_accept")
	if event.is_action_pressed("ui_accept"):
		if not app.logros.conectado and app.logros.disponible():
			app.abrir_modal(SesionRA.new(app))
			return true
		if not en_logros and seleccion < juegos.size():
			_entrar_logros()
		return true
	if event.is_action_pressed("accion_x") and seleccion < juegos.size():
		_jugar_seleccionado()
		return true
	return false


func _jugar_seleccionado() -> void:
	var partes: PackedStringArray = str(juegos[seleccion].get("clave", "")).split("|", true, 1)
	if partes.size() == 2:
		for j in Indice.cargar(partes[0]):
			if j.ruta == partes[1]:
				app.jugar(partes[0], j)
				return
	app.mostrar_estado("Ese juego no está en la biblioteca de Plaii (se jugó en otro sitio o se movió).", true)


func _entrar_logros() -> void:
	if _lista_logros.is_empty():
		app.mostrar_estado("Cargando los logros…")
		return
	en_logros = true
	sel_logro = 0
	_marcar_logro()
	app.actualizar_ayuda()


func _salir_logros() -> void:
	en_logros = false
	_marcar_logro()
	app.actualizar_ayuda()


func _ver_logro(i: int) -> void:
	sel_logro = i
	_marcar_logro()
	app.abrir_modal(DetalleLogro.new(app, _lista_logros, i, str(juegos[seleccion].get("titulo", ""))))


func _marcar_logro() -> void:
	for i in _filas_logros.size():
		var f: PanelContainer = _filas_logros[i]
		if not is_instance_valid(f):
			continue
		var s: StyleBoxFlat = f.get_theme_stylebox("panel").duplicate()
		var activa := en_logros and i == sel_logro
		s.border_color = Tema.ACENTO
		s.set_border_width_all(4 if activa else 0)
		f.add_theme_stylebox_override("panel", s)
		if activa:
			_scroll_logros.ensure_control_visible(f)


func mover(d: Vector2i) -> void:
	if juegos.is_empty():
		return
	if en_logros:
		if d.y != 0 and not _filas_logros.is_empty():
			sel_logro = clampi(sel_logro + d.y, 0, _filas_logros.size() - 1)
			_marcar_logro()
		elif d.x < 0:
			_salir_logros()
		return
	if d.x > 0:
		_entrar_logros()
		return
	if d.y != 0:
		seleccion = clampi(seleccion + d.y, 0, juegos.size() - 1)
		_pintar_juegos()
		_pintar_logros()
		app.actualizar_ayuda()
	elif d.x != 0:
		_scroll_logros.scroll_vertical += d.x * 160


func rueda(paso: int) -> void:
	_scroll_logros.scroll_vertical += paso * 80


func _pintar() -> void:
	if not is_inside_tree():
		return
	for c in _cabecera.get_children() + _vacio.get_children():
		c.queue_free()
	var lg: Logros = app.logros
	if fuente() == "steam":
		_pintar_steam()
		return
	var hay := lg.disponible() and lg.conectado
	_cuerpo.visible = hay
	_cabecera.visible = hay
	_vacio.visible = not hay
	if not hay:
		_pintar_invitacion()
		return
	# Cabecera: avatar, nombre, puntos y modo
	var avatar := TextureRect.new()
	avatar.custom_minimum_size = Vector2(56, 56)
	avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var marco := PanelContainer.new()
	marco.add_theme_stylebox_override("panel", Tema.caja(Tema.ACENTO, 28, 0))
	marco.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	marco.add_child(Tema.icono("usuario", 56, Color.WHITE))
	marco.add_child(avatar)
	_cabecera.add_child(marco)
	lg.insignia(str(lg.usuario.get("avatar", "")), func(t): if is_instance_valid(avatar): avatar.texture = t)
	var datos := VBoxContainer.new()
	var nombre := Tema.etiqueta(24, Tema.TEXTO, true)
	nombre.text = str(lg.usuario.get("nombre", ""))
	datos.add_child(nombre)
	var pts := Tema.etiqueta(16, Tema.TEXTO_SUAVE, true)
	pts.text = "%d puntos · %s · RetroAchievements" % [int(lg.usuario.get("puntos", 0)) if Logros.hardcore() else int(lg.usuario.get("puntos", 0)) + int(lg.usuario.get("puntos_casual", 0)), "hardcore" if Logros.hardcore() else "modo normal"]
	datos.add_child(pts)
	_cabecera.add_child(datos)
	juegos = lg.juegos_con_historial()
	if not Logros.con_web():
		var aviso := Tema.etiqueta(14, Tema.TEXTO_SUAVE, true)
		aviso.text = "Para ver también lo que conseguiste fuera de Plaii: Perfil → «Clave de la API web de RetroAchievements»."
		datos.add_child(aviso)
	if lg.historial_error != "":
		var err := Tema.etiqueta(14, Tema.ERROR, true)
		err.text = lg.historial_error
		datos.add_child(err)
	seleccion = clampi(seleccion, 0, maxi(juegos.size() - 1, 0))
	_pintar_juegos()
	_pintar_logros()
	app.actualizar_ayuda()


func _pintar_steam() -> void:
	var st: Steam = app.steam
	var hay := Steam.configurado() and not st.datos.is_empty()
	_cuerpo.visible = hay
	_cabecera.visible = hay
	_vacio.visible = not hay
	if not hay:
		var ic := Tema.icono("trofeo", 96, Tema.ACENTO_2)
		ic.size_flags_horizontal = SIZE_SHRINK_CENTER
		_vacio.add_child(ic)
		var t := Tema.etiqueta(26, Tema.TEXTO, true)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var d := Tema.etiqueta(17, Tema.TEXTO_SUAVE, true)
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if not Steam.configurado():
			t.text = "Abre Steam en este equipo"
			d.text = "Plaii lee tu cuenta, tus horas y tus logros del Steam instalado, sin configurar nada.\nInicia sesión en Steam (y juega algo) y vuelve aquí. Con la clave de la Steam Web API (Mi perfil) se ve todo, también lo jugado en otros equipos."
		elif st.cargando:
			t.text = "Leyendo tus logros de Steam…"
			d.text = "La primera vez tarda un poco: un juego cada vez."
		else:
			t.text = "No se pudieron leer los logros de Steam"
			d.text = st.ultimo_error + "\nPulsa Y para reintentar."
		_vacio.add_child(t)
		_vacio.add_child(d)
		_vacio.reset_size()
		_vacio.position = (size - _vacio.size) / 2
		app.actualizar_ayuda()
		return
	var avatar := TextureRect.new()
	avatar.custom_minimum_size = Vector2(56, 56)
	avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var marco := PanelContainer.new()
	marco.add_theme_stylebox_override("panel", Tema.caja(Tema.ACENTO_2, 28, 0))
	marco.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	marco.add_child(Tema.icono("usuario", 56, Color.WHITE))
	marco.add_child(avatar)
	_cabecera.add_child(marco)
	app.logros.insignia(str(st.datos.get("usuario", {}).get("avatar", "")), func(t): if is_instance_valid(avatar): avatar.texture = t)
	var info := VBoxContainer.new()
	var nombre := Tema.etiqueta(24, Tema.TEXTO, true)
	nombre.text = str(st.datos.get("usuario", {}).get("nombre", "Steam"))
	info.add_child(nombre)
	juegos = st.datos.get("juegos", [])
	var total := 0
	for j in juegos:
		total += int(j.desbloqueados)
	var pts := Tema.etiqueta(16, Tema.TEXTO_SUAVE, true)
	pts.text = "%d logros en %d juegos · Steam%s" % [total, juegos.size(), " · actualizando…" if st.cargando else ""]
	info.add_child(pts)
	_cabecera.add_child(info)
	seleccion = clampi(seleccion, 0, maxi(juegos.size() - 1, 0))
	_pintar_juegos()
	_pintar_logros()
	app.actualizar_ayuda()


func _pintar_invitacion() -> void:
	var ic := Tema.icono("trofeo", 96, Tema.FAVORITO)
	ic.size_flags_horizontal = SIZE_SHRINK_CENTER
	_vacio.add_child(ic)
	var t := Tema.etiqueta(26, Tema.TEXTO, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var d := Tema.etiqueta(17, Tema.TEXTO_SUAVE, true)
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not app.logros.disponible():
		t.text = "Logros no disponibles"
		d.text = "Esta versión de Plaii no trae la emulación integrada."
	else:
		t.text = "Conecta tu cuenta de RetroAchievements"
		d.text = "Logros en GB, GBC, GBA, NES, SNES, Mega Drive, PS1, PS2, PSP, GameCube, N64, DS y más.\nCrea la cuenta gratis en retroachievements.org y pulsa A para conectarla."
		if app.logros.ultimo_error != "":
			d.text += "\n\n" + app.logros.ultimo_error
	_vacio.add_child(t)
	_vacio.add_child(d)
	_vacio.reset_size()
	_vacio.position = (size - _vacio.size) / 2


func _pintar_juegos() -> void:
	for c in _caja_juegos.get_children():
		c.queue_free()
	if juegos.is_empty():
		var v := Tema.etiqueta(17, Tema.TEXTO_SUAVE, true)
		v.text = "Ningún juego de Steam con logros." if fuente() == "steam" else "Aún no has jugado a nada con logros.\nJuega a un juego en Plaii y aparecerá aquí."
		_caja_juegos.add_child(v)
		return
	for i in juegos.size():
		var e: Dictionary = juegos[i]
		var activo: bool = i == seleccion
		var fila := PanelContainer.new()
		fila.custom_minimum_size.y = ALTO_JUEGO
		var s := Tema.caja(Tema.SUPERFICIE, 16, 6 if activo else 3)
		s.content_margin_left = 12
		s.content_margin_right = 14
		if activo:
			s.border_color = Tema.ACENTO
			s.set_border_width_all(3)
		fila.add_theme_stylebox_override("panel", s)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		fila.add_child(h)
		var ins := TextureRect.new()
		ins.custom_minimum_size = Vector2(52, 52)
		ins.size_flags_vertical = SIZE_SHRINK_CENTER
		ins.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ins.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(ins)
		app.logros.insignia(str(e.get("insignia", "")), func(t): if is_instance_valid(ins): ins.texture = t)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		var n := Tema.etiqueta(18, Tema.TEXTO, true)
		n.text = str(e.get("titulo", ""))
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		n.clip_text = true
		v.add_child(n)
		var total: int = maxi(int(e.get("total", 0)), 1)
		var hechos: int = int(e.get("desbloqueados", 0))
		var barra := ProgressBar.new()
		barra.max_value = total
		barra.value = hechos
		barra.show_percentage = false
		barra.custom_minimum_size.y = 10
		var fondo := StyleBoxFlat.new()
		fondo.bg_color = Color(Tema.ACENTO, 0.15)
		fondo.set_corner_radius_all(5)
		var lleno := StyleBoxFlat.new()
		lleno.bg_color = Tema.FAVORITO if hechos >= total else Tema.ACENTO
		lleno.set_corner_radius_all(5)
		barra.add_theme_stylebox_override("background", fondo)
		barra.add_theme_stylebox_override("fill", lleno)
		v.add_child(barra)
		var p := Tema.etiqueta(14, Tema.TEXTO_SUAVE, true)
		if e.has("appid"):
			p.text = "%d de %d logros · %s" % [hechos, int(e.get("total", 0)), Actividad.duracion(int(e.get("minutos", 0)) * 60)]
		else:
			if e.get("web", false):
				p.text = "%d de %d logros · %s" % [hechos, int(e.get("total", 0)), str(e.get("consola", ""))]
			else:
				p.text = "%d de %d logros · %d / %d puntos" % [hechos, int(e.get("total", 0)), int(e.get("puntos", 0)), int(e.get("puntos_total", 0))]
		v.add_child(p)
		h.add_child(v)
		Tema.clicable(fila, func(): _clic_juego(i))
		_caja_juegos.add_child(fila)
	var y := seleccion * (ALTO_JUEGO + 8)
	if y < _scroll_juegos.scroll_vertical or y + ALTO_JUEGO > _scroll_juegos.scroll_vertical + _scroll_juegos.size.y:
		_scroll_juegos.scroll_vertical = int(y - _scroll_juegos.size.y / 2 + ALTO_JUEGO / 2)


func _clic_juego(i: int) -> void:
	en_logros = false
	if i != seleccion:
		seleccion = i
		_pintar_juegos()
		_pintar_logros()
	app.actualizar_ayuda()


func _pintar_logros() -> void:
	for c in _caja_logros.get_children():
		c.queue_free()
	_scroll_logros.scroll_vertical = 0
	_filas_logros.clear()
	_lista_logros = []
	en_logros = false
	if seleccion >= juegos.size():
		return
	var lista: Array = juegos[seleccion].get("logros", [])
	if juegos[seleccion].get("web", false):
		_pintando_logros += 1
		var turno_w := _pintando_logros
		lista = await app.logros.logros_web(int(juegos[seleccion].gid))
		if turno_w != _pintando_logros or not is_inside_tree():
			return
	elif juegos[seleccion].has("appid"):
		_pintando_logros += 1
		var turno := _pintando_logros
		lista = await app.steam.logros_de(juegos[seleccion])
		if turno != _pintando_logros or not is_inside_tree():
			return
	lista = Array(lista).filter(func(l): return not Logros.es_aviso(l))
	# Primero los conseguidos (los más recientes arriba), luego los que faltan.
	var hechos_l := lista.filter(func(l): return l.get("desbloqueado", false))
	hechos_l.sort_custom(func(a, b): return int(a.get("fecha", 0)) > int(b.get("fecha", 0)))
	lista = hechos_l + lista.filter(func(l): return not l.get("desbloqueado", false))
	_lista_logros = lista
	for idx in lista.size():
		var l: Dictionary = lista[idx]
		var hecho: bool = l.get("desbloqueado", false)
		var fila := PanelContainer.new()
		var s := Tema.caja(Tema.SUPERFICIE if hecho else Color(Tema.SUPERFICIE, 0.55), 14, 2 if hecho else 0)
		s.content_margin_left = 12
		s.content_margin_right = 14
		s.content_margin_top = 8
		s.content_margin_bottom = 8
		fila.add_theme_stylebox_override("panel", s)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		fila.add_child(h)
		var ins := TextureRect.new()
		ins.custom_minimum_size = Vector2(48, 48)
		ins.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ins.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ins.size_flags_vertical = SIZE_SHRINK_CENTER
		var fondo_ins := PanelContainer.new()
		fondo_ins.add_theme_stylebox_override("panel", Tema.caja(Tema.FAVORITO if hecho else Tema.TEXTO_TENUE, 10, 0))
		fondo_ins.add_child(Tema.icono("trofeo", 48, Color.WHITE))
		fondo_ins.add_child(ins)
		h.add_child(fondo_ins)
		app.logros.insignia(str(l.get("insignia" if hecho else "insignia_bloqueada", "")), func(t): if is_instance_valid(ins): ins.texture = t)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		var t := Tema.etiqueta(17, Tema.TEXTO if hecho else Tema.TEXTO_SUAVE, true)
		t.text = str(l.get("titulo", ""))
		v.add_child(t)
		var d := Tema.etiqueta(14, Tema.TEXTO_SUAVE, true)
		d.text = str(l.get("descripcion", ""))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(d)
		if not hecho and str(l.get("progreso", "")) != "":
			var pr := Tema.etiqueta(13, Tema.ACENTO, true)
			pr.text = "Progreso: " + str(l.progreso)
			v.add_child(pr)
		h.add_child(v)
		var pts := Tema.etiqueta(16, Tema.FAVORITO if hecho else Tema.TEXTO_SUAVE, true)
		var lado := VBoxContainer.new()
		lado.size_flags_vertical = SIZE_SHRINK_CENTER
		pts.text = ("%d pts" % int(l.puntos)) if l.has("puntos") else ""
		pts.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lado.add_child(pts)
		if hecho and int(l.get("fecha", 0)) > 0:
			var fe := Tema.etiqueta(13, Tema.TEXTO_SUAVE, true)
			fe.text = _fecha(int(l.fecha))
			fe.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			lado.add_child(fe)
		h.add_child(lado)
		var k := idx
		Tema.clicable(fila, func():
			en_logros = true
			_ver_logro(k)
			app.actualizar_ayuda())
		_caja_logros.add_child(fila)
		_filas_logros.append(fila)


static func _fecha(unix: int) -> String:
	var d := Time.get_date_dict_from_unix_time(unix)
	return "%02d/%02d/%d" % [d.day, d.month, d.year]
