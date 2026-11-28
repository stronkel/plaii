class_name SeccionSocial
extends Seccion
## Social: tus amigos de RetroAchievements y de Steam (quién juega ahora y a qué) y lo que han
## conseguido estos días. Sin servidor propio ni nada en el NAS (ver Amigos).
## ◀▶ cambia de columna · ▲▼ elige · A en un amigo filtra su actividad · Y actualiza · B Inicio.

const ALTO_FILA := 62

var columna := 0                 # 0 amigos, 1 actividad
var sel_amigo := 0
var sel_act := 0
var filtro := ""                 # nombre del amigo cuyo actividad se ve ("" = todos)
var _lista_amigos: VBoxContainer
var _lista_act: VBoxContainer
var _scroll_a: ScrollContainer
var _scroll_b: ScrollContainer
var _cab_act: Label
var _vacio: Label
var _filas_a: Array = []
var _filas_b: Array = []


func _ready() -> void:
	var h := HBoxContainer.new()
	h.set_anchors_preset(PRESET_FULL_RECT)
	h.offset_left = 60
	h.offset_right = -60
	h.offset_top = 10
	h.add_theme_constant_override("separation", 22)
	add_child(h)
	var a := VBoxContainer.new()
	a.custom_minimum_size = Vector2(400, 0)
	a.add_theme_constant_override("separation", 10)
	h.add_child(a)
	var ta := Tema.etiqueta(18, Tema.TEXTO_SUAVE, true)
	ta.text = "Amigos"
	a.add_child(ta)
	_scroll_a = _scroll()
	a.add_child(_scroll_a)
	_lista_amigos = VBoxContainer.new()
	_lista_amigos.add_theme_constant_override("separation", 8)
	_lista_amigos.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll_a.add_child(_lista_amigos)
	var b := VBoxContainer.new()
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.add_theme_constant_override("separation", 10)
	h.add_child(b)
	_cab_act = Tema.etiqueta(18, Tema.TEXTO_SUAVE, true)
	b.add_child(_cab_act)
	_scroll_b = _scroll()
	b.add_child(_scroll_b)
	_lista_act = VBoxContainer.new()
	_lista_act.add_theme_constant_override("separation", 8)
	_lista_act.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll_b.add_child(_lista_act)
	_vacio = Tema.etiqueta(18, Tema.TEXTO_SUAVE, true)
	_vacio.set_anchors_preset(PRESET_FULL_RECT)
	_vacio.offset_left = 120
	_vacio.offset_right = -120
	_vacio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vacio.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_vacio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_vacio)
	app.amigos.cambiado.connect(_pintar)
	app.amigos.imagen_lista.connect(func(_u, _t): _pintar())
	_pintar()


static func _scroll() -> ScrollContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	return s


func al_mostrar() -> void:
	if app.amigos.necesita_refresco():
		app.amigos.refrescar()
	_pintar()


func titulo() -> String:
	if app.amigos.cargando:
		return "Social · actualizando…"
	var jugando: int = app.amigos.lista.filter(func(x): return x.jugando).size()
	return "Social" if jugando == 0 else "Social · %d jugando" % jugando


func ayuda() -> Array:
	if not Amigos.activado() or not Amigos.configurado():
		return [["B", "Inicio"]]
	var r := [["B", "Inicio"], ["Y", "Actualizar"]]
	if columna == 0 and not app.amigos.lista.is_empty():
		r.append(["A", "Todos" if filtro != "" and _amigos()[sel_amigo].nombre == filtro else "Su actividad"])
	return r


func _amigos() -> Array:
	return app.amigos.lista


func _actividad() -> Array:
	return app.amigos.actividad.filter(func(x): return filtro == "" or x.nombre == filtro)


func mover(d: Vector2i) -> void:
	if d.x != 0:
		columna = clampi(columna + d.x, 0, 1)
	elif columna == 0:
		sel_amigo = clampi(sel_amigo + d.y, 0, maxi(_amigos().size() - 1, 0))
	else:
		sel_act = clampi(sel_act + d.y, 0, maxi(_actividad().size() - 1, 0))
	_pintar()


func entrada(event: InputEvent) -> bool:
	if not Amigos.activado():
		return false
	if event.is_action_pressed("ui_accept") and columna == 0 and sel_amigo < _amigos().size():
		var n: String = _amigos()[sel_amigo].nombre
		filtro = "" if filtro == n else n
		sel_act = 0
		_pintar()
		return true
	if event.is_action_pressed("accion_y"):
		app.amigos.refrescar()
		_pintar()
		return true
	return false


func _pintar() -> void:
	if _lista_amigos == null:
		return
	for c in _lista_amigos.get_children() + _lista_act.get_children():
		c.queue_free()
	_filas_a.clear()
	_filas_b.clear()
	var hay := Amigos.activado() and Amigos.configurado()
	_vacio.visible = not hay or (_amigos().is_empty() and not app.amigos.cargando)
	_scroll_a.get_parent().visible = not _vacio.visible
	_scroll_b.get_parent().visible = not _vacio.visible
	if not Amigos.activado():
		_vacio.text = "Social está apagado en este perfil (Ajustes → Perfil y nube)."
	elif not Amigos.configurado():
		_vacio.text = "Para ver a tus amigos:\n• RetroAchievements: Ajustes → Cuentas y claves → «Clave de la API web de RetroAchievements» (en retroachievements.org → Ajustes). Salen los que sigues.\n• Steam: la clave y tu cuenta de Steam (las mismas que los logros), con la lista de amigos pública.\nNo hace falta servidor ni NAS: se pregunta directamente a esos servicios."
	elif _amigos().is_empty():
		_vacio.text = "\n".join(app.amigos.errores) if not app.amigos.errores.is_empty() else "Todavía no sigues a nadie en RetroAchievements ni tienes amigos en Steam."
	if _vacio.visible:
		_actualizar_titulo()
		return
	var amigos := _amigos()
	sel_amigo = clampi(sel_amigo, 0, maxi(amigos.size() - 1, 0))
	for i in amigos.size():
		var f := _fila_amigo(amigos[i], i == sel_amigo and columna == 0, amigos[i].nombre == filtro)
		var idx := i
		Tema.clicable(f, func():
			columna = 0
			if sel_amigo == idx:
				entrada(_ev("ui_accept"))
			else:
				sel_amigo = idx
				_pintar())
		_lista_amigos.add_child(f)
		_filas_a.append(f)
	var act := _actividad()
	_cab_act.text = ("Actividad de %s" % filtro) if filtro != "" else "Actividad (últimos 3 días)"
	sel_act = clampi(sel_act, 0, maxi(act.size() - 1, 0))
	if act.is_empty():
		var l := Tema.etiqueta(16, Tema.TEXTO_SUAVE)
		l.text = "Sin logros nuevos estos días." if Amigos.ra_configurado() else "La actividad de logros viene de RetroAchievements (pon su clave de la API web)."
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_lista_act.add_child(l)
	for i in act.size():
		var f2 := _fila_actividad(act[i], i == sel_act and columna == 1)
		_lista_act.add_child(f2)
		_filas_b.append(f2)
	_actualizar_titulo()
	_seguir.call_deferred()


func _actualizar_titulo() -> void:
	if app.actual == app.SOCIAL:
		app.titulo.text = titulo()
		app.actualizar_ayuda()


## Mantiene la fila elegida a la vista.
func _seguir() -> void:
	for par in [[_scroll_a, _filas_a, sel_amigo], [_scroll_b, _filas_b, sel_act]]:
		var filas: Array = par[1]
		if par[2] < filas.size() and is_instance_valid(filas[par[2]]):
			par[0].ensure_control_visible(filas[par[2]])


static func _ev(accion: String) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = accion
	e.pressed = true
	return e


func _fila_amigo(a: Dictionary, elegida: bool, filtrada: bool) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE, Tema.RADIO, 6, 4 if elegida else (2 if filtrada else 0), Tema.ACENTO, 10))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(h)
	h.add_child(_avatar(str(a.get("avatar", "")), 46))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	var n := Tema.etiqueta(17, Tema.TEXTO, true)
	n.text = str(a.nombre)
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(n)
	var e := Tema.etiqueta(14, Tema.ACENTO if a.jugando else Tema.TEXTO_SUAVE, a.jugando)
	e.text = str(a.estado)
	e.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(e)
	var punto := ColorRect.new()
	punto.custom_minimum_size = Vector2(10, 10)
	punto.size_flags_vertical = SIZE_SHRINK_CENTER
	punto.color = Color("#2fa36b") if a.en_linea else Color(Tema.TEXTO_SUAVE, 0.4)
	h.add_child(punto)
	var o := Tema.etiqueta(12, Tema.TEXTO_SUAVE, true)
	o.text = "RA" if a.origen == "ra" else "Steam"
	o.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(o)
	for c in [n, e, o, punto]:
		c.mouse_filter = MOUSE_FILTER_IGNORE
	return p


func _fila_actividad(x: Dictionary, elegida: bool) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE, Tema.RADIO, 6, 4 if elegida else 0, Tema.ACENTO, 10))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	h.add_child(_avatar(str(x.get("icono", "")), 44))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	var t := Tema.etiqueta(16, Tema.TEXTO, true)
	t.text = "%s desbloqueó %s" % [x.nombre, x.texto]
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(t)
	var s := Tema.etiqueta(14, Tema.TEXTO_SUAVE)
	s.text = "%s · %s · %s" % [x.juego, x.sistema, Amigos.hace(float(x.fecha))]
	s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(s)
	return p


func _avatar(url: String, lado: int) -> Control:
	var tex: Texture2D = app.amigos.imagen(url)
	if tex == null:
		var c := Panel.new()
		c.custom_minimum_size = Vector2(lado, lado)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(Tema.ACENTO, 0.25)
		st.set_corner_radius_all(lado / 2)
		c.add_theme_stylebox_override("panel", st)
		c.mouse_filter = MOUSE_FILTER_IGNORE
		return c
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(lado, lado)
	r.mouse_filter = MOUSE_FILTER_IGNORE
	return r
