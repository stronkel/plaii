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
var _dibujo: EsquemaMando
var _pestanas: HBoxContainer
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
	_pestanas = HBoxContainer.new()
	_pestanas.add_theme_constant_override("separation", 8)
	col.add_child(_pestanas)
	_dibujo = EsquemaMando.new()
	_dibujo.size_flags_vertical = SIZE_EXPAND_FILL
	_dibujo.pulsado.connect(_on_boton_pulsado)
	col.add_child(_dibujo)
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
	_dibujo.poner(_esquema(), _tipo(), seleccion, escuchando)
	var nombre: String = lista[seleccion][1]
	if escuchando:
		_estado.text = "Pulsa en tu mando el botón para «%s»  (%d s · Esc cancela)" % [nombre, ceili(_quedan)]
	else:
		var fis := Mandos.botones_de(_esquema(), _tipo(), lista[seleccion][0])
		var suyo := " o ".join(fis.map(func(b): return Mandos.etiqueta_boton(b, _tipo()))) if not fis.is_empty() else "ninguno"
		_estado.text = "«%s» de la consola  =  %s en tu mando" % [nombre, suyo]
	if app:
		app.actualizar_ayuda()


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


func cerrar() -> void:
	if app:
		app.cerrar_modal(self)
	queue_free()
