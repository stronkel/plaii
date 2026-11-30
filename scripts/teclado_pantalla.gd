class_name TecladoPantalla
extends Control
## Teclado en pantalla para escribir con el mando (nombres, claves, rutas, usuario de RetroAchievements).
## Cruceta o stick: moverse · A: pulsar · X o B: borrar (B con el texto vacío cancela) · Y: espacio ·
## LB/RB (o stick derecho): mover el cursor · LT: mayúsculas · RT: símbolos · L3: mayúsculas ·
## Start: aceptar · View: cancelar. También vale el teclado de verdad y el ratón.

signal aceptado(texto: String)
signal cancelado

const FILAS_LETRAS := ["1234567890", "qwertyuiop", "asdfghjklñ", "zxcvbnm,.-"]
const FILAS_SIMBOLOS := ["1234567890", "@#€$%&*()_", "/\\:;'\"!?¿¡", "+=<>[]{}|~"]
const ESPECIALES := ["Mayús", "?123", "Espacio", "Pegar", "Borrar", "Aceptar"]
const TAM := Vector2(52, 50)
const SEP := 6

var app: Node
var texto := ""
var cursor := 0
var secreto := false
var mayus := false
var simbolos := false
var fila := 1
var columna := 0
var _titulo: Label
var _campo: Label
var _rejilla: VBoxContainer
var _teclas: Array = []   # [fila] → [PanelContainer]
var _parpadeo := 0.0
var _ejes := {}   # último valor de gatillos y stick derecho (para detectar cuándo se pulsan)


func _init(p_app: Node, titulo_texto: String, inicial := "", p_secreto := false) -> void:
	app = p_app
	texto = inicial
	cursor = inicial.length()
	secreto = p_secreto
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 30
	var velo := ColorRect.new()
	velo.color = Tema.velo()
	velo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(velo)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(PRESET_FULL_RECT)
	add_child(centro)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 26, 18, 0, Tema.ACENTO, 22))
	centro.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	_titulo = Tema.etiqueta(20, Tema.TEXTO_SUAVE, true)
	_titulo.text = titulo_texto
	col.add_child(_titulo)
	var caja_campo := PanelContainer.new()
	var sc := Tema.caja(Tema.SUPERFICIE, 14, 0, 2, Tema.ACENTO, 12)
	caja_campo.add_theme_stylebox_override("panel", sc)
	_campo = Tema.etiqueta(24, Tema.TEXTO, true)
	_campo.custom_minimum_size = Vector2(10 * (TAM.x + SEP), 34)
	_campo.clip_text = true
	_campo.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
	caja_campo.add_child(_campo)
	col.add_child(caja_campo)
	_rejilla = VBoxContainer.new()
	_rejilla.add_theme_constant_override("separation", SEP)
	col.add_child(_rejilla)
	var pie := Tema.etiqueta(14, Tema.TEXTO_SUAVE, true)
	pie.text = _texto_pie()
	col.add_child(pie)
	_construir()


## Pie con los botones del mando que se está usando (A/✕/B…).
func _texto_pie() -> String:
	var e := func(l: String) -> String: return Mandos.etiqueta(l)
	return "%s escribir · %s borrar · %s espacio · %s/%s mover el cursor · %s mayúsculas · %s símbolos · %s aceptar" % [
		e.call("A"), e.call("X"), e.call("Y"), e.call("LB"), e.call("RB"), e.call("LT"), e.call("RT"), e.call("Start")]


func _construir() -> void:
	for c in _rejilla.get_children():
		c.queue_free()
	_teclas.clear()
	var filas: Array = (FILAS_SIMBOLOS if simbolos else FILAS_LETRAS).duplicate()
	for f in filas.size():
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", SEP)
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		var lista: Array = []
		for k in filas[f].length():
			var letra: String = filas[f][k]
			lista.append(_tecla(letra.to_upper() if mayus else letra, TAM.x, f, k))
			h.add_child(lista.back())
		_rejilla.add_child(h)
		_teclas.append(lista)
	var h2 := HBoxContainer.new()
	h2.add_theme_constant_override("separation", SEP)
	h2.alignment = BoxContainer.ALIGNMENT_CENTER
	var lista2: Array = []
	var anchos := {"Espacio": 3.2, "Aceptar": 1.9, "Mayús": 1.6, "?123": 1.4, "Pegar": 1.4, "Borrar": 1.6}
	for k in ESPECIALES.size():
		var nombre: String = ESPECIALES[k]
		var rot := "abc" if nombre == "?123" and simbolos else nombre
		lista2.append(_tecla(rot, TAM.x * anchos[nombre], filas.size(), k))
		h2.add_child(lista2.back())
	_rejilla.add_child(h2)
	_teclas.append(lista2)
	fila = clampi(fila, 0, _teclas.size() - 1)
	columna = clampi(columna, 0, _teclas[fila].size() - 1)
	_pintar()


func _tecla(rotulo: String, ancho: float, f: int, k: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(ancho, TAM.y)
	var l := Tema.etiqueta(20 if rotulo.length() == 1 else 16, Tema.TEXTO, true)
	l.text = rotulo
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	Tema.clicable(p, func():
		fila = f
		columna = k
		_pulsar())
	return p


func _pintar() -> void:
	for f in _teclas.size():
		for k in _teclas[f].size():
			var activa: bool = f == fila and k == columna
			var p: PanelContainer = _teclas[f][k]
			var especial: bool = f == _teclas.size() - 1
			var marcada: bool = especial and ((ESPECIALES[k] == "Mayús" and mayus) or (ESPECIALES[k] == "Aceptar"))
			var s := Tema.caja(Tema.ACENTO if activa else (Color(Tema.ACENTO, 0.18) if marcada else Tema.SUPERFICIE), 12, 5 if activa else 2)
			p.add_theme_stylebox_override("panel", s)
			(p.get_child(0) as Label).add_theme_color_override("font_color", Color.WHITE if activa else Tema.TEXTO)
	_pintar_campo()


func _pintar_campo() -> void:
	var visible_txt := "•".repeat(texto.length()) if secreto else texto
	var marca := "|" if fmod(_parpadeo, 1.0) < 0.6 else " "
	_campo.text = visible_txt.substr(0, cursor) + marca + visible_txt.substr(cursor)


## La cruceta, el stick izquierdo o las flechas mueven por las teclas (con repetición al mantener).
## La App no navega en una ventana «ocupada», así que lo hace el propio teclado.
var _dir := Vector2i.ZERO
var _rep := 0.0


func _process(delta: float) -> void:
	_parpadeo += delta
	_pintar_campo()
	if app and app.has_method("tapado") and app.tapado(self):
		return
	var d := Vector2i.ZERO
	if Input.is_action_pressed("ui_left"):
		d.x = -1
	elif Input.is_action_pressed("ui_right"):
		d.x = 1
	elif Input.is_action_pressed("ui_up"):
		d.y = -1
	elif Input.is_action_pressed("ui_down"):
		d.y = 1
	if d != _dir:
		_dir = d
		_rep = 0.35
		if d != Vector2i.ZERO:
			mover(d)
	elif d != Vector2i.ZERO:
		_rep -= delta
		if _rep <= 0.0:
			_rep = 0.08
			mover(d)


func titulo() -> String:
	return _titulo.text


func ayuda() -> Array:
	return [["View", "Cancelar"], ["X", "Borrar"], ["Y", "Espacio"], ["Start", "Aceptar"], ["A", "Escribir"]]


func ocupado() -> bool:
	return true


func rueda(_paso: int) -> void:
	pass


func mover(d: Vector2i) -> void:
	if d.y != 0:
		var antes_x: float = _teclas[fila][columna].get_global_rect().get_center().x
		fila = wrapi(fila + d.y, 0, _teclas.size())
		# A la tecla más cercana en horizontal (las filas tienen anchos distintos).
		var mejor := 0
		var dist := INF
		for k in _teclas[fila].size():
			var dx := absf(_teclas[fila][k].get_global_rect().get_center().x - antes_x)
			if dx < dist:
				dist = dx
				mejor = k
		columna = mejor
	elif d.x != 0:
		columna = wrapi(columna + d.x, 0, _teclas[fila].size())
	app.sonidos.tocar("mover")
	_pintar()


func entrada(event: InputEvent) -> void:
	# Teclado físico: se escribe directamente.
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_ENTER, KEY_KP_ENTER:
				_aceptar()
			KEY_ESCAPE:
				_cancelar()
			KEY_BACKSPACE:
				_borrar()
			KEY_V when event.ctrl_pressed:
				_insertar(DisplayServer.clipboard_get().strip_edges())
			_:
				if event.unicode >= 32:
					_insertar(char(event.unicode))
		return
	# Botones del mando directamente (no dependen de cómo estén las acciones de la interfaz).
	if event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_LEFT_SHOULDER:
				_mover_cursor(-1)
				return
			JOY_BUTTON_RIGHT_SHOULDER:
				_mover_cursor(1)
				return
			JOY_BUTTON_X:   # □ en PlayStation, Y en Nintendo (el de la izquierda)
				_borrar()
				return
			JOY_BUTTON_LEFT_STICK:
				_alternar_mayus()
				return
	if event is InputEventJoypadMotion:
		var eje: int = event.axis
		var v: float = event.axis_value
		var antes: float = _ejes.get(eje, 0.0)
		_ejes[eje] = v
		if eje == JOY_AXIS_TRIGGER_LEFT and v > 0.6 and antes <= 0.6:
			_alternar_mayus()
		elif eje == JOY_AXIS_TRIGGER_RIGHT and v > 0.6 and antes <= 0.6:
			simbolos = not simbolos
			_construir()
		elif eje == JOY_AXIS_RIGHT_X and absf(v) > 0.6 and absf(antes) <= 0.6:
			_mover_cursor(1 if v > 0 else -1)
		if eje in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT, JOY_AXIS_RIGHT_X]:
			return
	if event.is_action_pressed("ui_accept"):
		_pulsar()
	elif event.is_action_pressed("ui_cancel"):
		if texto == "":
			_cancelar()
		else:
			_borrar()
	elif event.is_action_pressed("accion_y"):
		_insertar(" ")
	elif event.is_action_pressed("filtro"):   # Start
		_aceptar()
	elif event.is_action_pressed("reescanear"):   # View / Select
		_cancelar()


func _mover_cursor(paso: int) -> void:
	cursor = clampi(cursor + paso, 0, texto.length())
	_parpadeo = 0.0
	_pintar_campo()


func _alternar_mayus() -> void:
	mayus = not mayus
	_construir()


func _pulsar() -> void:
	if fila < _teclas.size() - 1:
		var filas: Array = FILAS_SIMBOLOS if simbolos else FILAS_LETRAS
		var letra: String = filas[fila][columna]
		_insertar(letra.to_upper() if mayus else letra)
		if mayus and not simbolos:
			mayus = false   # como en el móvil: una mayúscula y vuelve
			_construir()
		return
	match ESPECIALES[columna]:
		"Mayús":
			mayus = not mayus
			_construir()
		"?123":
			simbolos = not simbolos
			_construir()
		"Espacio":
			_insertar(" ")
		"Pegar":
			_insertar(DisplayServer.clipboard_get().strip_edges())
		"Borrar":
			_borrar()
		"Aceptar":
			_aceptar()


func _insertar(s: String) -> void:
	if s == "":
		return
	texto = texto.substr(0, cursor) + s + texto.substr(cursor)
	cursor += s.length()
	_pintar_campo()


func _borrar() -> void:
	if cursor == 0:
		return
	texto = texto.substr(0, cursor - 1) + texto.substr(cursor)
	cursor -= 1
	_pintar_campo()


func _aceptar() -> void:
	_cerrar()
	aceptado.emit(texto)


func _cancelar() -> void:
	_cerrar()
	cancelado.emit()


func _cerrar() -> void:
	app.cerrar_modal(self)
	queue_free()
