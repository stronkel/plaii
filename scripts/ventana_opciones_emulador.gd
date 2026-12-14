class_name VentanaOpcionesEmulador
extends Control
## Ajustes → Opciones de los emuladores (pizarra 25): consolas a la izquierda, pestañas (Sistema,
## Vídeo, Audio, Controles, Rendimiento) arriba, opciones con ◀ ▶ en medio y su explicación a la
## derecha. Lo que se cambia aquí vale para toda la consola; en la pausa del juego se puede poner
## solo para ese juego.

var app: Node
var zona := "consolas"            # "consolas" o "filas"
var consolas: Array = []          # ids de consola con emulador integrado instalado
var sel_consola := 0
var pestana := 0
var sel := 0
var _ops: Array = []              # catálogo de la consola elegida
var _filas_ops: Array = []        # opciones de la pestaña, con su valor actual

var _lista_consolas: VBoxContainer
var _items_consolas: Array = []
var _pestanas: HBoxContainer
var _items_pestanas: Array = []
var _filas: VBoxContainer
var _scroll: ScrollContainer
var _scroll_consolas: ScrollContainer
var _scroll_desc: ScrollContainer
var _nucleo_txt: Label
var _desc_titulo: Label
var _desc: Label
var _chips: HFlowContainer
var _vacio: Label


func _init(p_app: Node) -> void:
	app = p_app
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 30
	# Deja a la vista la barra de arriba (título) y la de abajo (pistas de botones) de Plaii.
	mouse_filter = MOUSE_FILTER_IGNORE
	var fondo := ColorRect.new()
	fondo.color = Tema.FONDO
	fondo.set_anchors_preset(PRESET_FULL_RECT)
	fondo.offset_top = 80
	fondo.offset_bottom = -96
	fondo.mouse_filter = MOUSE_FILTER_STOP
	add_child(fondo)
	var margen := MarginContainer.new()
	margen.set_anchors_preset(PRESET_FULL_RECT)
	margen.add_theme_constant_override("margin_left", 24)
	margen.add_theme_constant_override("margin_right", 24)
	margen.add_theme_constant_override("margin_top", 90)
	margen.add_theme_constant_override("margin_bottom", 104)
	margen.clip_contents = true
	add_child(margen)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 22)
	margen.add_child(fila)

	# Consolas
	var tarjeta_c := PanelContainer.new()
	var st := Tema.caja(Tema.SUPERFICIE, 22, 10)
	st.set_content_margin_all(12)
	tarjeta_c.add_theme_stylebox_override("panel", st)
	tarjeta_c.custom_minimum_size.x = 240
	fila.add_child(tarjeta_c)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	tarjeta_c.add_child(sc)
	_scroll_consolas = sc
	_lista_consolas = VBoxContainer.new()
	_lista_consolas.size_flags_horizontal = SIZE_EXPAND_FILL
	_lista_consolas.add_theme_constant_override("separation", 2)
	sc.add_child(_lista_consolas)
	var cab := Tema.etiqueta(12, Tema.TEXTO_SUAVE, true)
	cab.text = "CONSOLA"
	_lista_consolas.add_child(cab)
	for id in Config.sistemas:
		if Integrado.nombre_nucleo(id) != "" and Integrado.ruta_nucleo(id) != "":
			consolas.append(id)
	for i in consolas.size():
		var id: String = consolas[i]
		var item := PanelContainer.new()
		var caja := HBoxContainer.new()
		caja.add_theme_constant_override("separation", 10)
		item.add_child(caja)
		var color := ColorRect.new()
		color.color = Tema.color_sistema(id)
		color.custom_minimum_size = Vector2(24, 24)
		caja.add_child(color)
		var et := Tema.etiqueta(16, Tema.TEXTO, true)
		et.text = str(Config.sistemas[id].get("nombre", id))
		et.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		et.size_flags_horizontal = SIZE_EXPAND_FILL
		caja.add_child(et)
		var k := i
		Tema.clicable(item, func():
			sel_consola = k
			zona = "consolas"
			_cargar_consola())
		_lista_consolas.add_child(item)
		_items_consolas.append(item)

	# Centro: pestañas y opciones
	var centro := VBoxContainer.new()
	centro.size_flags_horizontal = SIZE_EXPAND_FILL
	centro.add_theme_constant_override("separation", 10)
	fila.add_child(centro)
	var arriba := HBoxContainer.new()
	arriba.add_theme_constant_override("separation", 8)
	centro.add_child(arriba)
	_pestanas = HBoxContainer.new()
	_pestanas.add_theme_constant_override("separation", 8)
	_pestanas.size_flags_horizontal = SIZE_EXPAND_FILL
	arriba.add_child(_pestanas)
	for i in OpcionesEmulador.PESTANAS.size():
		var p := PanelContainer.new()
		var l := Tema.etiqueta(15, Tema.TEXTO, true)
		l.text = OpcionesEmulador.PESTANAS[i]
		p.add_child(l)
		var k := i
		Tema.clicable(p, func():
			pestana = k
			sel = 0
			_pintar())
		_pestanas.add_child(p)
		_items_pestanas.append(p)
	_nucleo_txt = Tema.etiqueta(13, Tema.TEXTO_SUAVE, true)
	arriba.add_child(_nucleo_txt)
	var tarjeta_f := PanelContainer.new()
	var stf := Tema.caja(Tema.SUPERFICIE, 22, 10)
	stf.set_content_margin_all(6)
	tarjeta_f.add_theme_stylebox_override("panel", stf)
	tarjeta_f.size_flags_vertical = SIZE_EXPAND_FILL
	centro.add_child(tarjeta_f)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	tarjeta_f.add_child(_scroll)
	_filas = VBoxContainer.new()
	_filas.size_flags_horizontal = SIZE_EXPAND_FILL
	_filas.add_theme_constant_override("separation", 2)
	_scroll.add_child(_filas)
	_vacio = Tema.etiqueta(16, Tema.TEXTO_SUAVE)
	_vacio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vacio.visible = false
	centro.add_child(_vacio)
	var nota := Tema.etiqueta(13, Tema.TEXTO_SUAVE)
	nota.text = "Vale para toda la consola. Para un solo juego: Start dentro del juego → Opciones del emulador → «Aplicar a»."
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	centro.add_child(nota)

	# Derecha: explicación
	var der := VBoxContainer.new()
	der.custom_minimum_size.x = 340
	der.add_theme_constant_override("separation", 10)
	fila.add_child(der)
	var tarjeta_d := PanelContainer.new()
	var std := Tema.caja(Tema.SUPERFICIE, 22, 10)
	std.set_content_margin_all(18)
	tarjeta_d.add_theme_stylebox_override("panel", std)
	_scroll_desc = ScrollContainer.new()
	_scroll_desc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll_desc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll_desc.size_flags_vertical = SIZE_EXPAND_FILL
	der.add_child(_scroll_desc)
	tarjeta_d.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll_desc.add_child(tarjeta_d)
	var cd := VBoxContainer.new()
	cd.add_theme_constant_override("separation", 8)
	tarjeta_d.add_child(cd)
	_desc_titulo = Tema.etiqueta(17, Tema.TEXTO, true)
	_desc_titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cd.add_child(_desc_titulo)
	_desc = Tema.etiqueta(15, Tema.TEXTO_SUAVE)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.custom_minimum_size.x = 300
	cd.add_child(_desc)
	_chips = HFlowContainer.new()
	_chips.add_theme_constant_override("h_separation", 6)
	_chips.add_theme_constant_override("v_separation", 6)
	cd.add_child(_chips)
	_cargar_consola()


func _cargar_consola() -> void:
	if consolas.is_empty():
		_ops = []
	else:
		sel_consola = clampi(sel_consola, 0, consolas.size() - 1)
		_ops = OpcionesEmulador.catalogo(consolas[sel_consola])
	sel = 0
	_pintar()


func _sistema() -> String:
	return consolas[sel_consola] if not consolas.is_empty() else ""


func _pintar() -> void:
	for i in _items_consolas.size():
		var activo: bool = i == sel_consola
		var s: StyleBoxFlat
		if activo:
			s = Tema.caja(Tema.SUPERFICIE_2, 14, 0, 3 if zona == "consolas" else 0, Tema.ACENTO)
		else:
			s = StyleBoxFlat.new()
			s.draw_center = false
		s.content_margin_left = 10
		s.content_margin_right = 10
		s.content_margin_top = 8
		s.content_margin_bottom = 8
		_items_consolas[i].add_theme_stylebox_override("panel", s)
	for i in _items_pestanas.size():
		var a: bool = i == pestana
		_items_pestanas[i].add_theme_stylebox_override("panel", Tema.pildora(Tema.ACENTO if a else Tema.SUPERFICIE, 16, 8))
		(_items_pestanas[i].get_child(0) as Label).add_theme_color_override("font_color", Color.WHITE if a else Tema.TEXTO)
	var id := _sistema()
	_nucleo_txt.text = Integrado.nombre_nucleo(id) if id != "" else ""
	for c in _filas.get_children():
		_filas.remove_child(c)
		c.queue_free()
	_filas_ops = OpcionesEmulador.de_pestana(_ops, OpcionesEmulador.PESTANAS[pestana], id) if id != "" else []
	_vacio.visible = _filas_ops.is_empty()
	if consolas.is_empty():
		_vacio.text = "No hay emuladores integrados instalados. Se instalan solos al jugar, o desde Descargas."
	elif _ops.is_empty():
		_vacio.text = "Juega una vez a un juego de esta consola dentro de Plaii y aquí saldrán las opciones de su emulador."
	else:
		_vacio.text = "Este emulador no tiene opciones de «%s»." % OpcionesEmulador.PESTANAS[pestana]
	sel = clampi(sel, 0, maxi(_filas_ops.size() - 1, 0))
	for i in _filas_ops.size():
		_filas.add_child(_fila(i))
	_pintar_desc()
	_asegurar_visible.call_deferred()
	app.actualizar_ayuda()


func _fila(i: int) -> PanelContainer:
	var o: Dictionary = _filas_ops[i]
	var elegida: bool = i == sel and zona == "filas"
	var p := PanelContainer.new()
	var s: StyleBoxFlat
	if elegida:
		s = Tema.caja(Color(Tema.ACENTO, 0.07), 14, 0, 3, Tema.ACENTO)
	else:
		s = StyleBoxFlat.new()
		s.draw_center = false
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 11
	s.content_margin_bottom = 11
	p.add_theme_stylebox_override("panel", s)
	var caja := HBoxContainer.new()
	p.add_child(caja)
	var n := Tema.etiqueta(16, Tema.TEXTO if elegida else Tema.TEXTO_SUAVE, true)
	n.text = OpcionesEmulador.nombre(o)
	n.size_flags_horizontal = SIZE_EXPAND_FILL
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caja.add_child(n)
	var v := Tema.etiqueta(16, Tema.ACENTO if elegida else Tema.TEXTO, true)
	var etq := OpcionesEmulador.etiqueta_valor(o, str(o.actual))
	v.text = ("◀  %s  ▶" % etq) if elegida else etq
	caja.add_child(v)
	var k := i
	Tema.clicable(p, func():
		if zona == "filas" and sel == k:
			_cambiar(1)
		else:
			zona = "filas"
			sel = k
			_pintar())
	return p


func _pintar_desc() -> void:
	for c in _chips.get_children():
		c.queue_free()
	if zona != "filas" or _filas_ops.is_empty():
		var id := _sistema()
		_desc_titulo.text = str(Config.sistemas.get(id, {}).get("nombre", "")) if id != "" else "Opciones de los emuladores"
		_desc.text = "Elige una consola y entra con A. LB/RB cambian de pestaña y ◀ ▶ el valor."
		return
	var o: Dictionary = _filas_ops[sel]
	_desc_titulo.text = OpcionesEmulador.nombre(o)
	_desc.text = OpcionesEmulador.explicacion(o)
	var vals: Array = Array(o.valores)
	if vals.size() <= 12:
		for v in vals:
			var chip := PanelContainer.new()
			var a := str(v) == str(o.actual)
			chip.add_theme_stylebox_override("panel", Tema.pildora(Tema.ACENTO if a else Tema.SUPERFICIE_2, 10, 4))
			var l := Tema.etiqueta(13, Color.WHITE if a else Tema.TEXTO, true)
			l.text = OpcionesEmulador.etiqueta_valor(o, str(v))
			chip.add_child(l)
			_chips.add_child(chip)


func _asegurar_visible() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_scroll_desc.scroll_vertical = 0
	if not consolas.is_empty() and sel_consola < _items_consolas.size():
		_ver(_scroll_consolas, _items_consolas[sel_consola])
	if zona != "filas" or sel >= _filas.get_child_count():
		_scroll.scroll_vertical = 0
		return
	_ver(_scroll, _filas.get_child(sel))


# Desplaza `sc` lo justo para que `f` (hijo directo de su lista) se vea entero.
func _ver(sc: ScrollContainer, f: Control) -> void:
	var y := f.position.y
	var alto := sc.size.y
	if y < sc.scroll_vertical:
		sc.scroll_vertical = int(y)
	elif y + f.size.y > sc.scroll_vertical + alto:
		sc.scroll_vertical = int(ceil(y + f.size.y - alto))


func _cambiar(paso: int) -> void:
	if _filas_ops.is_empty():
		return
	var o: Dictionary = _filas_ops[sel]
	var vals: Array = Array(o.valores)
	if vals.is_empty():
		return
	var nuevo: String = vals[wrapi(vals.find(o.actual) + paso, 0, vals.size())]
	OpcionesEmulador.poner(_sistema(), o.clave, nuevo)
	app.sonidos.tocar("mover")
	_pintar()


func titulo() -> String:
	return "Ajustes · Opciones de los emuladores"


func ayuda() -> Array:
	if zona == "consolas":
		return [["B", "Cerrar"], ["A", "Entrar"]]
	return [["B", "Consolas"], ["LB/RB", "Pestaña"], ["X", "Restablecer"], ["◀ ▶", "Cambiar"]]


func ocupado() -> bool:
	return false


func rueda(p: int) -> void:
	mover(Vector2i(0, p))


func mover(d: Vector2i) -> void:
	if zona == "consolas":
		if d.y != 0 and not consolas.is_empty():
			sel_consola = clampi(sel_consola + d.y, 0, consolas.size() - 1)
			_cargar_consola()
		elif d.x > 0 and not _filas_ops.is_empty():
			zona = "filas"
			sel = 0
			_pintar()
		return
	if d.y != 0:
		sel = clampi(sel + d.y, 0, maxi(_filas_ops.size() - 1, 0))
		_pintar()
	elif d.x != 0:
		_cambiar(d.x)


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("seccion_anterior") or event.is_action_pressed("seccion_siguiente"):
		var paso := -1 if event.is_action_pressed("seccion_anterior") else 1
		pestana = wrapi(pestana + paso, 0, OpcionesEmulador.PESTANAS.size())
		sel = 0
		_pintar()
	elif event.is_action_pressed("sistema_anterior") or event.is_action_pressed("sistema_siguiente"):
		var paso := -1 if event.is_action_pressed("sistema_anterior") else 1
		if not consolas.is_empty():
			sel_consola = wrapi(sel_consola + paso, 0, consolas.size())
			_cargar_consola()
	elif event.is_action_pressed("ui_cancel"):
		if zona == "filas":
			zona = "consolas"
			_pintar()
		else:
			app.cerrar_modal(self)
			queue_free()
	elif event.is_action_pressed("ui_accept"):
		if zona == "consolas":
			if not _filas_ops.is_empty():
				zona = "filas"
				sel = 0
				_pintar()
		else:
			_cambiar(1)
	elif event.is_action_pressed("accion_x") and zona == "filas" and not _filas_ops.is_empty():
		OpcionesEmulador.restablecer(_sistema(), str(_filas_ops[sel].clave))
		app.mostrar_estado("%s: como venía en el emulador." % OpcionesEmulador.nombre(_filas_ops[sel]))
		_pintar()
