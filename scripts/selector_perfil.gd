class_name SelectorPerfil
extends Control
## «¿Quién juega?»: elegir perfil, crear uno nuevo (+), editarlo (X) o borrarlo (Y dos veces).
## Al editar o crear: nombre con el teclado (en la Deck, Steam + X) y color con ◀▶.

const TAM := 150

var app: Node
var al_arrancar := false      # pantalla de inicio: B no cierra
var seleccion := 0
var editando := ""            # "" | "nuevo" | id del perfil
var color_i := 0
var _confirmar_borrado := false
var _fila: HBoxContainer
var _titulo: Label
var _editor: VBoxContainer
var _nombre: LineEdit
var _muestra: Panel


func _init(p_app: Node, p_al_arrancar := false) -> void:
	app = p_app
	al_arrancar = p_al_arrancar
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 30 if al_arrancar else 15
	var fondo := ColorRect.new()
	fondo.color = Tema.FONDO if al_arrancar else Color(Tema.FONDO, 0.96)
	fondo.set_anchors_preset(PRESET_FULL_RECT)
	if not al_arrancar:
		# Como ventana, deja a la vista la barra de arriba y las pistas de abajo.
		fondo.offset_top = 84
		fondo.offset_bottom = -100
	add_child(fondo)
	if al_arrancar:
		var puntos := Fondo.new()
		puntos.set_anchors_preset(PRESET_FULL_RECT)
		add_child(puntos)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(PRESET_FULL_RECT)
	add_child(centro)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 26)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	centro.add_child(col)
	_titulo = Tema.etiqueta(30, Tema.TEXTO, true)
	_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_titulo)
	_fila = HBoxContainer.new()
	_fila.alignment = BoxContainer.ALIGNMENT_CENTER
	_fila.add_theme_constant_override("separation", 26)
	col.add_child(_fila)
	_editor = VBoxContainer.new()
	_editor.add_theme_constant_override("separation", 10)
	_editor.visible = false
	col.add_child(_editor)
	var fila_e := HBoxContainer.new()
	fila_e.add_theme_constant_override("separation", 14)
	fila_e.alignment = BoxContainer.ALIGNMENT_CENTER
	_editor.add_child(fila_e)
	_muestra = Panel.new()
	_muestra.custom_minimum_size = Vector2(56, 56)
	fila_e.add_child(_muestra)
	_nombre = LineEdit.new()
	_nombre.custom_minimum_size = Vector2(360, 0)
	_nombre.add_theme_font_size_override("font_size", 24)
	_nombre.max_length = 20
	_nombre.placeholder_text = "Nombre"
	_nombre.text_submitted.connect(func(_t): _guardar_edicion())
	fila_e.add_child(_nombre)
	var pista := Tema.etiqueta(15, Tema.TEXTO_SUAVE, true)
	pista.text = "Escribe el nombre (Steam + X abre el teclado en la Deck) · ◀▶ color · Intro guarda · Esc cancela"
	pista.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_editor.add_child(pista)


func _ready() -> void:
	for i in Perfiles.lista.size():
		if Perfiles.lista[i].id == Perfiles.actual.get("id"):
			seleccion = i
	_pintar()


func _pintar() -> void:
	_titulo.text = "¿Quién juega?" if editando == "" else ("Perfil nuevo" if editando == "nuevo" else "Editar perfil")
	for c in _fila.get_children():
		c.queue_free()
	_fila.visible = editando == ""
	_editor.visible = editando != ""
	if editando != "":
		var s := StyleBoxFlat.new()
		s.bg_color = Color(Perfiles.COLORES[color_i])
		s.set_corner_radius_all(28)
		_muestra.add_theme_stylebox_override("panel", s)
		if app:
			app.actualizar_ayuda()
		return
	var total := Perfiles.lista.size() + 3
	for i in total:
		var extra := i - Perfiles.lista.size()   # 0 nuevo · 1 mi cuenta · 2 de otro equipo
		var nuevo: bool = extra >= 0
		var p: Dictionary = {} if nuevo else Perfiles.lista[i]
		var activo: bool = i == seleccion
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 10)
		var circulo := PanelContainer.new()
		circulo.custom_minimum_size = Vector2(TAM, TAM)
		var s := Tema.caja(Color(p.color) if not nuevo else Tema.SUPERFICIE, TAM / 2, 14 if activo else 6)
		if activo:
			s.border_color = Color.WHITE if not nuevo else Tema.ACENTO
			s.set_border_width_all(6)
			s.shadow_color = Color(Tema.ACENTO, 0.5)
		circulo.add_theme_stylebox_override("panel", s)
		var foto: Texture2D = null if nuevo else Perfiles.foto(p)
		if foto:
			circulo.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
			var tr := TextureRect.new()
			tr.texture = foto
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			circulo.add_child(tr)
		else:
			if extra >= 1:
				var ic := Tema.icono("usuario" if extra == 1 else "mando", 64, Tema.ACENTO)
				ic.size_flags_horizontal = SIZE_SHRINK_CENTER
				ic.size_flags_vertical = SIZE_SHRINK_CENTER
				circulo.add_child(ic)
			else:
				var letra := Tema.etiqueta(64, Color.WHITE if not nuevo else Tema.ACENTO, true)
				letra.text = "+" if nuevo else Perfiles.inicial(p)
				letra.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				letra.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				circulo.add_child(letra)
		v.add_child(circulo)
		var n := Tema.etiqueta(20, Tema.TEXTO if activo else Tema.TEXTO_SUAVE, true)
		n.text = ["Nuevo", "Mi cuenta", "De otro equipo"][extra] if nuevo else str(p.nombre)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(n)
		if activo:
			v.scale = Vector2(1.06, 1.06)
		Tema.clicable(v, func(): _clic(i))
		_fila.add_child(v)
	if app:
		app.actualizar_ayuda()


func titulo() -> String:
	return "Perfiles"


func ayuda() -> Array:
	if editando != "":
		return [["Esc", "Cancelar"], ["Intro", "Guardar"]]
	var res := []
	if not al_arrancar:
		res.append(["B", "Cerrar"])
	if seleccion < Perfiles.lista.size():
		res.append(["X", "Editar"])
		if not Perfiles.lista[seleccion].get("principal", false):
			res.append(["Y", "¿Seguro? Y otra vez" if _confirmar_borrado else "Borrar"])
	var ex := seleccion - Perfiles.lista.size()
	res.append(["A", ["Crear", "Entrar", "Traer"][ex] if ex >= 0 else "Jugar"])
	return res


func ocupado() -> bool:
	return editando != ""


func rueda(paso: int) -> void:
	mover(Vector2i(paso, 0))


func mover(d: Vector2i) -> void:
	if editando != "":
		return
	seleccion = clampi(seleccion + d.x, 0, Perfiles.lista.size() + 2)
	_confirmar_borrado = false
	_pintar()


func _clic(i: int) -> void:
	if i == seleccion:
		_aceptar()
	else:
		seleccion = i
		_confirmar_borrado = false
		_pintar()


func entrada(event: InputEvent) -> void:
	if editando != "":
		return
	if event.is_action_pressed("ui_accept"):
		_aceptar()
	elif event.is_action_pressed("ui_cancel") and not al_arrancar:
		cerrar()
	elif event.is_action_pressed("accion_x") and seleccion < Perfiles.lista.size():
		var p: Dictionary = Perfiles.lista[seleccion]
		_empezar_edicion(p.id, str(p.nombre), maxi(Perfiles.COLORES.find(p.color), 0))
	elif event.is_action_pressed("accion_y") and seleccion < Perfiles.lista.size() and not Perfiles.lista[seleccion].get("principal", false):
		if not _confirmar_borrado:
			_confirmar_borrado = true
			app.actualizar_ayuda()
		else:
			var nombre: String = Perfiles.lista[seleccion].nombre
			var era_actual: bool = Perfiles.lista[seleccion].id == Perfiles.actual.get("id")
			Perfiles.borrar(Perfiles.lista[seleccion].id)
			if era_actual:
				app.perfil_cambiado()
			app.mostrar_estado("Perfil «%s» quitado (sus partidas siguen en la carpeta)." % nombre)
			seleccion = clampi(seleccion, 0, Perfiles.lista.size() - 1)
			_confirmar_borrado = false
			_pintar()


func _aceptar() -> void:
	if seleccion == Perfiles.lista.size():
		_empezar_edicion("nuevo", "", Perfiles.lista.size() % Perfiles.COLORES.size())
		return
	if seleccion > Perfiles.lista.size():
		var v := VentanaCuenta.new(app, "entrar" if seleccion == Perfiles.lista.size() + 1 else "recibir")
		app.abrir_modal(v)
		v.tree_exited.connect(func():
			if is_inside_tree():
				seleccion = 0
				for i in Perfiles.lista.size():
					if Perfiles.lista[i].id == Perfiles.actual.get("id"):
						seleccion = i
				_pintar())
		return
	var p: Dictionary = Perfiles.lista[seleccion]
	if p.id != Perfiles.actual.get("id"):
		Perfiles.cambiar(p.id)
		app.perfil_cambiado()
	app.mostrar_estado("Hola, %s." % p.nombre)
	cerrar()


func _empezar_edicion(que: String, nombre: String, color: int) -> void:
	editando = que
	color_i = color
	_nombre.text = nombre
	_pintar()
	if app.usando_mando:
		# Con mando: el nombre se escribe en el teclado en pantalla; luego ◀▶ color y A guardar.
		var t: TecladoPantalla = app.escribir("Nombre del perfil", nombre)
		t.aceptado.connect(func(txt: String): _nombre.text = txt.strip_edges())
		t.cancelado.connect(func(): if _nombre.text.strip_edges() == "": _terminar_edicion())
		return
	_nombre.grab_focus.call_deferred()
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_show(nombre)


func _guardar_edicion() -> void:
	var nombre := _nombre.text.strip_edges()
	if nombre == "":
		return
	if editando == "nuevo":
		var p := Perfiles.crear(nombre, Perfiles.COLORES[color_i])
		seleccion = Perfiles.lista.find(p)
	else:
		Perfiles.editar(editando, nombre, Perfiles.COLORES[color_i])
		if editando == Perfiles.actual.get("id"):
			app.perfil_cambiado()
	_terminar_edicion()


func _terminar_edicion() -> void:
	editando = ""
	_nombre.release_focus()
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()
	_pintar()


func _input(event: InputEvent) -> void:
	if editando == "" or app.tapado(self):
		return
	var cancelar: bool = (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE) \
		or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B)
	var color := 0
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_DPAD_LEFT: color = -1
		elif event.button_index == JOY_BUTTON_DPAD_RIGHT: color = 1
		elif event.button_index == JOY_BUTTON_A:
			get_viewport().set_input_as_handled()
			_guardar_edicion()
			return
		elif event.button_index == JOY_BUTTON_Y:
			# Y: volver a escribir el nombre
			get_viewport().set_input_as_handled()
			app.escribir("Nombre del perfil", _nombre.text).aceptado.connect(func(txt: String): _nombre.text = txt.strip_edges())
			return
	if event is InputEventKey and event.pressed and event.keycode in [KEY_PAGEUP, KEY_PAGEDOWN]:
		color = -1 if event.keycode == KEY_PAGEUP else 1
	if cancelar:
		get_viewport().set_input_as_handled()
		_terminar_edicion()
	elif color != 0:
		get_viewport().set_input_as_handled()
		color_i = wrapi(color_i + color, 0, Perfiles.COLORES.size())
		_pintar()


func cerrar() -> void:
	app.cerrar_modal(self)
	queue_free()
