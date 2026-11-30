class_name ConfigMandos
extends Control
## Ajustes → Mandos: un perfil de botones por consola y por tipo de mando (Xbox, PlayStation,
## Nintendo, Steam Deck…), sobre el dibujo del mando de cada consola.
## LB/RB consola · ▲▼◀▶ botón · A reasignar (pulsa luego el botón de tu mando) · Y restaurar · B cerrar.

const ESPERA := 6.0

var app: Node
var esquema_i := 3          # empieza en SNES, el más completo
var seleccion := 0
var escuchando := false
var _quedan := 0.0
var forzar_mando := false   # pruebas: escuchar aunque no haya mando conectado
var _dibujo: EsquemaMando          # dibujo sencillo (consolas sin ilustración)
var _dibujo_nuevo: DibujoMando     # ilustración con relieve
var _lista: VBoxContainer
var _scroll_lista: ScrollContainer
var _pestanas: HFlowContainer
var _detectado: Label
var _estado: Label


func _init(p_app: Node) -> void:
	app = p_app
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 15
	var velo := ColorRect.new()
	velo.color = Tema.velo()
	velo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(velo)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 28, 18))
	panel.set_anchors_preset(PRESET_FULL_RECT)
	panel.offset_left = 90
	panel.offset_right = -90
	panel.offset_top = 92
	panel.offset_bottom = -104
	add_child(panel)
	var margen := MarginContainer.new()
	for lado in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 22)
	panel.add_child(margen)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margen.add_child(col)
	var cab := HBoxContainer.new()
	col.add_child(cab)
	var titulo := Tema.etiqueta(26, Tema.TEXTO, true)
	titulo.text = "Mandos"
	titulo.size_flags_horizontal = SIZE_EXPAND_FILL
	cab.add_child(titulo)
	_detectado = Tema.etiqueta(16, Tema.TEXTO_SUAVE, true)
	cab.add_child(_detectado)
	_pestanas = HFlowContainer.new()
	_pestanas.add_theme_constant_override("h_separation", 8)
	_pestanas.add_theme_constant_override("v_separation", 6)
	col.add_child(_pestanas)
	# Dibujo a un lado y lista de funciones al otro (nada encima del dibujo).
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 18)
	fila.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(fila)
	var escenario := PanelContainer.new()
	escenario.add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE, 24, 10))
	escenario.size_flags_horizontal = SIZE_EXPAND_FILL
	fila.add_child(escenario)
	_dibujo_nuevo = DibujoMando.new()
	_dibujo_nuevo.pulsado.connect(_on_boton_pulsado)
	escenario.add_child(_dibujo_nuevo)
	_dibujo = EsquemaMando.new()
	_dibujo.pulsado.connect(_on_boton_pulsado)
	escenario.add_child(_dibujo)
	var panel_lista := PanelContainer.new()
	panel_lista.add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE, 24, 10))
	panel_lista.custom_minimum_size = Vector2(400, 0)
	fila.add_child(panel_lista)
	var col_lista := VBoxContainer.new()
	col_lista.add_theme_constant_override("separation", 6)
	panel_lista.add_child(col_lista)
	var cab_lista := HBoxContainer.new()
	var c1 := Tema.etiqueta(13, Tema.TEXTO_SUAVE, true)
	c1.text = "EN LA CONSOLA"
	c1.size_flags_horizontal = SIZE_EXPAND_FILL
	cab_lista.add_child(c1)
	var c2 := Tema.etiqueta(13, Tema.TEXTO_SUAVE, true)
	c2.text = "TU MANDO"
	cab_lista.add_child(c2)
	col_lista.add_child(cab_lista)
	_scroll_lista = ScrollContainer.new()
	_scroll_lista.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll_lista.size_flags_vertical = SIZE_EXPAND_FILL
	col_lista.add_child(_scroll_lista)
	_lista = VBoxContainer.new()
	_lista.add_theme_constant_override("separation", 4)
	_lista.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll_lista.add_child(_lista)
	_estado = Tema.etiqueta(17, Tema.TEXTO, true)
	_estado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_estado)
	_pintar()


func _esquema() -> String:
	return Mandos.ESQUEMAS[esquema_i]


func _tipo() -> String:
	return Mandos.tipo_activo


func _pintar() -> void:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		_detectado.text = "Sin mando conectado · perfil %s" % Mandos.NOMBRES_TIPO[_tipo()]
	else:
		var d := Mandos.dispositivo_activo if Mandos.dispositivo_activo in pads else pads[0]
		_detectado.text = "Mando %s · %s" % [Mandos.NOMBRES_TIPO[_tipo()], Input.get_joy_name(d)]
	for c in _pestanas.get_children():
		c.queue_free()
	for i in Mandos.ESQUEMAS.size():
		var activo := i == esquema_i
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", Tema.pildora(Tema.ACENTO if activo else Tema.SUPERFICIE, 18, 7))
		var l := Tema.etiqueta(16, Color.WHITE if activo else Tema.TEXTO, true)
		l.text = Mandos.NOMBRES_ESQUEMA[Mandos.ESQUEMAS[i]]
		chip.add_child(l)
		Tema.clicable(chip, func(): _ir_a_esquema(i))
		_pestanas.add_child(chip)
	var lista: Array = Mandos.botones_esquema(_esquema())
	seleccion = clampi(seleccion, 0, lista.size() - 1)
	var con_dibujo := DibujoMando.tiene(_esquema())
	_dibujo_nuevo.visible = con_dibujo
	_dibujo.visible = not con_dibujo
	if con_dibujo:
		_dibujo_nuevo.poner(_esquema(), lista, seleccion, escuchando)
	else:
		_dibujo.poner(_esquema(), _tipo(), seleccion, escuchando)
	_pintar_lista(lista)
	var nombre: String = lista[seleccion][1]
	if escuchando:
		_estado.text = "Pulsa en tu mando el botón para «%s»  (%d s · Esc cancela)" % [nombre, ceili(_quedan)]
	else:
		var fis := Mandos.botones_de(_esquema(), _tipo(), lista[seleccion][0])
		var suyo := " o ".join(fis.map(func(b): return Mandos.etiqueta_boton(b, _tipo()))) if not fis.is_empty() else "ninguno"
		_estado.text = "«%s» %s  =  %s en tu mando" % [nombre, "del teclado y ratón" if _esquema() == "pc" else "de la consola", suyo]
	if app:
		app.actualizar_ayuda()


## Lista de la derecha: cada botón de la consola, para qué sirve y cuál es en tu mando.
func _pintar_lista(lista: Array) -> void:
	for c in _lista.get_children():
		c.queue_free()
	for i in lista.size():
		var activa := i == seleccion
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", Tema.caja(Color("#f0efff") if activa else Color(0, 0, 0, 0), 14, 0,
			3 if activa else 0, Tema.ACENTO, 10))
		p.custom_minimum_size = Vector2(0, 50)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.mouse_filter = MOUSE_FILTER_IGNORE
		p.add_child(h)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		v.mouse_filter = MOUSE_FILTER_IGNORE
		h.add_child(v)
		var n := Tema.etiqueta(17, Tema.TEXTO, true)
		n.text = str(lista[i][1])
		v.add_child(n)
		var uso := ""
		if _dibujo_nuevo.visible and i < _dibujo_nuevo.usos.size():
			uso = _dibujo_nuevo.usos[i]
		if lista[i][0] == Mandos.CAPTURA:
			uso = "Pulsar: foto · mantener: vídeo"
		if uso != "":
			var u := Tema.etiqueta(12, Tema.TEXTO_SUAVE, true)
			u.text = uso
			v.add_child(u)
		var fis := Mandos.botones_de(_esquema(), _tipo(), lista[i][0])
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", Tema.pildora(Tema.ACENTO if activa else Color("#eceef5"), 14, 4))
		chip.size_flags_vertical = SIZE_SHRINK_CENTER
		chip.mouse_filter = MOUSE_FILTER_IGNORE
		var lc := Tema.etiqueta(14, Color.WHITE if activa else Tema.TEXTO, true)
		if escuchando and activa:
			lc.text = "Pulsa… %d" % ceili(_quedan)
		else:
			lc.text = " · ".join(fis.map(func(b): return Mandos.etiqueta_boton(b, _tipo()))) if not fis.is_empty() else "—"
		chip.add_child(lc)
		h.add_child(chip)
		Tema.clicable(p, func(): _on_boton_pulsado(i))
		_lista.add_child(p)
	# Que la fila elegida quede a la vista.
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if is_instance_valid(_lista) and seleccion < _lista.get_child_count():
		_scroll_lista.ensure_control_visible(_lista.get_child(seleccion))


func _ir_a_esquema(i: int) -> void:
	esquema_i = wrapi(i, 0, Mandos.ESQUEMAS.size())
	seleccion = 0
	escuchando = false
	_pintar()


func _on_boton_pulsado(i: int) -> void:
	if escuchando:
		return
	if i == seleccion:
		_escuchar()
	else:
		seleccion = i
		_pintar()


func _escuchar() -> void:
	if Input.get_connected_joypads().is_empty() and not forzar_mando:
		app.mostrar_estado("Conecta un mando para reasignar botones.", true)
		return
	escuchando = true
	_quedan = ESPERA
	_pintar()


func _process(delta: float) -> void:
	if escuchando:
		_quedan -= delta
		if _quedan <= 0:
			escuchando = false
		_pintar()


# ---------- Interfaz de ventana para App ----------

func titulo() -> String:
	return "Mandos"


func ayuda() -> Array:
	if escuchando:
		return [["Esc", "Cancelar"]]
	return [["B", "Cerrar"], ["LB", "Consola"], ["RB", "Consola"], ["Y", "Restaurar"], ["A", "Cambiar"]]


func ocupado() -> bool:
	return escuchando


func rueda(paso: int) -> void:
	mover(Vector2i(0, paso))


func mover(d: Vector2i) -> void:
	if escuchando:
		return
	var n: int = Mandos.botones_esquema(_esquema()).size()
	seleccion = wrapi(seleccion + d.x + d.y, 0, n)
	_pintar()


func entrada(event: InputEvent) -> void:
	if escuchando:
		# Los gatillos son ejes: cuentan como botón al pasar de la mitad.
		if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] and event.axis_value > 0.6:
			var retro_g: int = Mandos.botones_esquema(_esquema())[seleccion][0]
			Mandos.asignar(_esquema(), Mandos.tipo_activo, retro_g,
				Mandos.GATILLO_IZQ if event.axis == JOY_AXIS_TRIGGER_LEFT else Mandos.GATILLO_DER)
			escuchando = false
			_pintar()
			return
		if event is InputEventJoypadButton and event.pressed:
			if event.button_index in Mandos.CRUCETA or event.button_index == JOY_BUTTON_GUIDE:
				return
			var retro: int = Mandos.botones_esquema(_esquema())[seleccion][0]
			if not forzar_mando:
				Mandos.notar_uso(event.device)
			Mandos.asignar(_esquema(), Mandos.tipo_activo, retro, event.button_index)
			escuchando = false
			if app and app.sonidos:
				app.sonidos.tocar("aceptar")
			_pintar()
		elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			escuchando = false
			_pintar()
		return
	_encender_pulsados(event)
	if event.is_action_pressed("ui_cancel"):
		cerrar()
	elif event.is_action_pressed("ui_accept"):
		_escuchar()
	elif event.is_action_pressed("seccion_anterior"):
		_ir_a_esquema(esquema_i - 1)
	elif event.is_action_pressed("seccion_siguiente"):
		_ir_a_esquema(esquema_i + 1)
	elif event.is_action_pressed("accion_y"):
		Mandos.restaurar(_esquema(), _tipo())
		app.mostrar_estado("%s: botones por defecto para mando %s." % [Mandos.NOMBRES_ESQUEMA[_esquema()], Mandos.NOMBRES_TIPO[_tipo()]])
		_pintar()


## Lo que se pulsa en el mando de verdad se enciende en el dibujo.
func _encender_pulsados(event: InputEvent) -> void:
	var fisico := -1
	if event is InputEventJoypadButton and event.pressed:
		fisico = event.button_index
	elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] and event.axis_value > 0.6:
		fisico = Mandos.GATILLO_IZQ if event.axis == JOY_AXIS_TRIGGER_LEFT else Mandos.GATILLO_DER
	if fisico < 0 or not _dibujo_nuevo.visible:
		return
	var lista: Array = Mandos.botones_esquema(_esquema())
	for i in lista.size():
		if fisico in Mandos.botones_de(_esquema(), _tipo(), lista[i][0]):
			_dibujo_nuevo.encender(i)


func cerrar() -> void:
	if app:
		app.cerrar_modal(self)
	queue_free()
