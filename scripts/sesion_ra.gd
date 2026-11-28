class_name SesionRA
extends Control
## Ventana para conectar la cuenta de RetroAchievements. La contraseña solo se envía para obtener
## el token de sesión; Plaii no la guarda.

var app: Node
var _usuario: LineEdit
var _clave: LineEdit
var _estado: Label
var _enviando := false


func _init(p_app: Node) -> void:
	app = p_app
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 15
	var velo := ColorRect.new()
	velo.color = Tema.velo()
	velo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(velo)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(PRESET_FULL_RECT)
	add_child(centro)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 28, 18))
	centro.add_child(panel)
	var margen := MarginContainer.new()
	for lado in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 28)
	panel.add_child(margen)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 520
	col.add_theme_constant_override("separation", 12)
	margen.add_child(col)
	var t := Tema.etiqueta(24, Tema.TEXTO, true)
	t.text = "Conectar RetroAchievements"
	col.add_child(t)
	var d := Tema.etiqueta(15, Tema.TEXTO_SUAVE, true)
	d.text = "Usa tu cuenta de retroachievements.org. La contraseña solo se usa ahora\npara conectar; Plaii guarda una clave de sesión, no la contraseña."
	col.add_child(d)
	_usuario = _campo(col, "Usuario", false)
	_clave = _campo(col, "Contraseña", true)
	_usuario.text = str(Perfiles.obtener(["ra_usuario"], ""))
	_usuario.text_submitted.connect(func(_t): _clave.grab_focus())
	_clave.text_submitted.connect(func(_t): _enviar())
	_estado = Tema.etiqueta(15, Tema.TEXTO_SUAVE, true)
	col.add_child(_estado)
	app.logros.sesion_cambiada.connect(_al_responder)


func _campo(col: VBoxContainer, etiqueta: String, secreto: bool) -> LineEdit:
	var l := Tema.etiqueta(15, Tema.TEXTO, true)
	l.text = etiqueta
	col.add_child(l)
	var e := LineEdit.new()
	e.secret = secreto
	e.add_theme_font_size_override("font_size", 20)
	col.add_child(e)
	return e


func _ready() -> void:
	(_usuario if _usuario.text == "" else _clave).grab_focus.call_deferred()


func titulo() -> String:
	return "RetroAchievements"


func ayuda() -> Array:
	return [["B", "Cancelar"], ["A", "Escribir / Conectar"]] if app.usando_mando else [["Esc", "Cancelar"], ["Intro", "Conectar"]]


func ocupado() -> bool:
	return true   # se escribe: la App no navega


func mover(_d: Vector2i) -> void:
	pass


func rueda(_p: int) -> void:
	pass


func entrada(_event: InputEvent) -> void:
	pass


func _input(event: InputEvent) -> void:
	if app.tapado(self):
		return
	var cancelar: bool = (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE) \
		or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B)
	var siguiente: bool = event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_A
	if cancelar:
		get_viewport().set_input_as_handled()
		cerrar()
	elif siguiente:
		get_viewport().set_input_as_handled()
		if _usuario.text.strip_edges() == "" or (_usuario.has_focus() and app.usando_mando):
			_escribir_usuario()
		elif _clave.text == "":
			_escribir_clave()
		else:
			_enviar()


## Con mando: usuario y contraseña en el teclado en pantalla, uno detrás de otro.
func _escribir_usuario() -> void:
	app.escribir("Usuario de RetroAchievements", _usuario.text).aceptado.connect(func(t: String):
		_usuario.text = t.strip_edges()
		_escribir_clave())


func _escribir_clave() -> void:
	app.escribir("Contraseña de RetroAchievements", "", true).aceptado.connect(func(t: String):
		_clave.text = t
		_enviar())


func _enviar() -> void:
	if _enviando:
		return
	if _usuario.text.strip_edges() == "" or _clave.text == "":
		_estado.text = "Escribe usuario y contraseña."
		return
	_enviando = true
	_estado.text = "Conectando…"
	app.logros.iniciar_sesion(_usuario.text.strip_edges(), _clave.text)
	_clave.text = ""


func _al_responder() -> void:
	_enviando = false
	if app.logros.conectado:
		app.mostrar_estado("RetroAchievements: conectado como %s." % app.logros.usuario.get("nombre", ""))
		cerrar()
	else:
		_estado.text = "No se pudo conectar: %s" % app.logros.ultimo_error


func cerrar() -> void:
	if app.logros.sesion_cambiada.is_connected(_al_responder):
		app.logros.sesion_cambiada.disconnect(_al_responder)
	app.cerrar_modal(self)
	queue_free()
