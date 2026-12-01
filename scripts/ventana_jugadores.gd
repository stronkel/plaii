class_name VentanaJugadores
extends Control
## «Cambiar orden»: cada mando pulsa L + R (los dos botones de hombro) y se queda con el
## siguiente número de jugador. B en un mando ya apuntado lo quita. A o Start en uno apuntado
## (o Intro) termina; Esc cancela sin cambiar nada. Sirve en los menús y en el menú de pausa.

signal cerrada

var app: Node
var claves: Array = []          # en orden de jugador
var dispositivos: Array = []
var _huecos: Array = []         # [{panel, texto}]
var _nota: Label


func _init(p_app: Node) -> void:
	app = p_app
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 20
	var velo := ColorRect.new()
	velo.color = Tema.velo()
	velo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(velo)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 28, 18, 0, Tema.ACENTO, 26))
	panel.set_anchors_preset(PRESET_CENTER)
	panel.custom_minimum_size = Vector2(980, 0)
	panel.position = Vector2(-490, -200)
	add_child(panel)
	AjusteVentana.aplicar(self, panel)   # nunca se corta por abajo
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	panel.add_child(col)
	var t := Tema.etiqueta(26, Tema.TEXTO, true)
	t.text = "Pulsa L + R en cada mando"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t)
	var sub := Tema.etiqueta(16, Tema.TEXTO_SUAVE)
	sub.text = "En el orden de los jugadores: el primero en pulsar es el jugador 1. B en un mando apuntado lo quita."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(sub)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 16)
	col.add_child(fila)
	for i in Jugadores.MAX:
		var p := PanelContainer.new()
		p.size_flags_horizontal = SIZE_EXPAND_FILL
		p.custom_minimum_size = Vector2(0, 130)
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		p.add_child(v)
		var n := Tema.etiqueta(40, Jugadores.COLORES[i], true)
		n.text = str(i + 1)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(n)
		var tx := Tema.etiqueta(14, Tema.TEXTO_SUAVE)
		tx.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(tx)
		fila.add_child(p)
		_huecos.append({"panel": p, "texto": tx})
	_nota = Tema.etiqueta(16, Tema.TEXTO_SUAVE, true)
	_nota.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_nota)
	var botones := HBoxContainer.new()
	botones.alignment = BoxContainer.ALIGNMENT_CENTER
	botones.add_theme_constant_override("separation", 20)
	col.add_child(botones)
	for b in [["Cancelar", cerrar], ["Hecho", aceptar]]:
		var pb := PanelContainer.new()
		pb.add_theme_stylebox_override("panel", Tema.pildora(Tema.SUPERFICIE, 26, 10))
		var l := Tema.etiqueta(17, Tema.TEXTO, true)
		l.text = b[0]
		l.mouse_filter = MOUSE_FILTER_IGNORE
		pb.add_child(l)
		Tema.clicable(pb, b[1])
		botones.add_child(pb)
	_pintar()


func _pintar() -> void:
	for i in Jugadores.MAX:
		var h: Dictionary = _huecos[i]
		var ocupado := i < dispositivos.size()
		h.panel.add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE, Tema.RADIO, 8, 4 if ocupado else 0, Jugadores.COLORES[i], 12))
		h.texto.text = Jugadores.nombre_mando(dispositivos[i]) if ocupado else "Libre"
	var libres := Jugadores.conectados().filter(func(d): return not d in dispositivos).size()
	_nota.text = "Listo: A o Start en un mando apuntado para terminar." if not dispositivos.is_empty() \
		else ("Esperando… (%d mandos conectados)" % Jugadores.conectados().size() if libres > 0 else "No hay mandos conectados.")


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			cerrar()
		elif event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			aceptar()
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventJoypadButton):
		if event is InputEventJoypadMotion:
			get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	if not event.pressed:
		return
	var d: int = event.device
	var apuntado: bool = d in dispositivos
	var b: int = event.button_index
	if not apuntado and b in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		var otro := JOY_BUTTON_RIGHT_SHOULDER if b == JOY_BUTTON_LEFT_SHOULDER else JOY_BUTTON_LEFT_SHOULDER
		if Input.is_joy_button_pressed(d, otro) and dispositivos.size() < Jugadores.MAX:
			dispositivos.append(d)
			claves.append(Jugadores.clave(d))
			Input.start_joy_vibration(d, 0.5, 0.5, 0.25)
			if app and app.sonidos:
				app.sonidos.tocar("aceptar")
			_pintar()
	elif apuntado and b == JOY_BUTTON_B:
		var i := dispositivos.find(d)
		dispositivos.remove_at(i)
		claves.remove_at(i)
		if app and app.sonidos:
			app.sonidos.tocar("atras")
		_pintar()
	elif apuntado and b in [JOY_BUTTON_A, JOY_BUTTON_START]:
		aceptar()
	elif not apuntado and b == JOY_BUTTON_B and dispositivos.is_empty():
		cerrar()


func aceptar() -> void:
	if dispositivos.is_empty():
		cerrar()
		return
	Jugadores.poner_orden(claves)
	if app and app.has_method("mostrar_estado"):
		app.mostrar_estado("%d jugadores listos." % dispositivos.size() if dispositivos.size() > 1 else "Un jugador: los demás mandos, al jugador 1.")
	cerrar()


func cerrar() -> void:
	if app and app.has_method("cerrar_modal"):
		app.cerrar_modal(self)
	cerrada.emit()
	queue_free()


# ---------- Interfaz de ventana para App ----------

func titulo() -> String:
	return "Jugadores"


func ayuda() -> Array:
	return [["Esc", "Cancelar"], ["Intro", "Hecho"]]


func ocupado() -> bool:
	return true


func mover(_d: Vector2i) -> void:
	pass


func rueda(_paso: int) -> void:
	pass


func entrada(_event: InputEvent) -> void:
	pass
