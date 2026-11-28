class_name MenuRapido
extends Control
## Segunda pantalla mientras se juega a algo que no es DS/3DS: botones grandes para tocar
## (guardado rápido, cargarlo, captura, menú de pausa) y el nombre del juego.

var juego_int: Node   # JuegoIntegrado


func _init(p_juego: Node) -> void:
	juego_int = p_juego
	set_anchors_preset(PRESET_FULL_RECT)
	var fondo := ColorRect.new()
	fondo.color = Tema.FONDO
	fondo.set_anchors_preset(PRESET_FULL_RECT)
	fondo.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(fondo)
	var caja := VBoxContainer.new()
	caja.set_anchors_preset(PRESET_FULL_RECT)
	caja.offset_left = 28
	caja.offset_right = -28
	caja.offset_top = 22
	caja.offset_bottom = -22
	caja.add_theme_constant_override("separation", 14)
	add_child(caja)
	var titulo := Tema.etiqueta(22, Tema.TEXTO, true)
	titulo.text = str(juego_int.juego.get("nombre", ""))
	titulo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caja.add_child(titulo)
	var rejilla := GridContainer.new()
	rejilla.columns = 2
	rejilla.size_flags_vertical = SIZE_EXPAND_FILL
	rejilla.add_theme_constant_override("h_separation", 14)
	rejilla.add_theme_constant_override("v_separation", 14)
	caja.add_child(rejilla)
	for b in [["Guardado rápido", "estrella", _guardar], ["Cargar rápido", "reloj", _cargar],
			["Captura", "camara", func(): juego_int.capturar()], ["Menú", "lista", func(): juego_int.pausar()]]:
		rejilla.add_child(_boton(b[0], b[1], b[2]))


func _boton(texto: String, icono: String, accion: Callable) -> Control:
	var p := PanelContainer.new()
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.size_flags_vertical = SIZE_EXPAND_FILL
	var st := StyleBoxFlat.new()
	st.bg_color = Tema.SUPERFICIE
	st.set_corner_radius_all(Tema.RADIO)
	st.shadow_color = Tema.SOMBRA
	st.shadow_size = 6
	p.add_theme_stylebox_override("panel", st)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(v)
	var ic := Tema.icono(icono, 40, Tema.ACENTO)
	ic.size_flags_horizontal = SIZE_SHRINK_CENTER
	ic.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(ic)
	var l := Tema.etiqueta(18, Tema.TEXTO, true)
	l.text = texto
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(l)
	Tema.clicable(p, accion)
	return p


func _guardar() -> void:
	juego_int._avisar("Guardado" if juego_int.guardar_estado("auto") else "No se pudo guardar")


func _cargar() -> void:
	if juego_int._con_logros() and Logros.hardcore():
		juego_int._avisar("En hardcore no se cargan estados")
		return
	juego_int._avisar("Cargado" if juego_int.cargar_estado("auto") else "No hay guardado rápido")
