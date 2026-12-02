class_name SeccionMandos
extends Seccion
## Mandos (como en una consola): quién es cada jugador, conectar mandos nuevos, cambiar el orden
## para el multijugador local y editar los botones de cada consola.
## Arriba, una tarjeta por jugador con sus mandos; se iluminan al pulsar cualquier botón, así se
## sabe cuál es cuál. Abajo, las acciones. ▲▼ elige · A abre · B Inicio.

const ACCIONES := [
	["orden", "Cambiar orden / jugadores", "Cada mando pulsa L + R para ser el jugador 1, 2, 3 o 4", "lista"],
	["botones", "Botones de cada consola", "Cambia qué botón hace qué, por consola y por tipo de mando", "mando"],
	["vibrar", "Encontrar un mando", "Cada mando vibra por turnos y se ilumina su tarjeta", "estrella"],
	["conectar", "Conectar un mando nuevo", "Bluetooth o cable, paso a paso", "mando"],
	["uno", "Todos los mandos al jugador 1", "Para jugar solo, con el mando que tengas a mano", "usuario"],
	["tipo", "Tipo del último mando usado", "Si sale mal detectado: Xbox, PlayStation, Nintendo, Deck o genérico", "ajustes"],
]

var seleccion := 0
var embebido := false         # dentro de Ajustes (sin márgenes propios)
var _tarjetas: Array = []     # [{panel, titulo, mandos: Label, pulsado: Label}]
var _filas: Array = []
var _luz := {}                # dispositivo → segundos de brillo
var _ultimo := {}             # dispositivo → texto del último botón
var _aviso: Label


func _ready() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(PRESET_FULL_RECT)
	col.offset_left = 0 if embebido else 60
	col.offset_right = 0 if embebido else -60
	col.offset_top = 0 if embebido else 10
	col.add_theme_constant_override("separation", 16)
	add_child(col)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 16)
	col.add_child(fila)
	for i in Jugadores.MAX:
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(0, 130 if embebido else 150)
		p.size_flags_horizontal = SIZE_EXPAND_FILL
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		p.add_child(v)
		var barra := ColorRect.new()
		barra.color = Jugadores.COLORES[i]
		barra.custom_minimum_size = Vector2(0, 8)
		v.add_child(barra)
		var t := Tema.etiqueta(20, Tema.TEXTO, true)
		t.text = "Jugador %d" % (i + 1)
		v.add_child(t)
		var m := Tema.etiqueta(15, Tema.TEXTO_SUAVE)
		m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		m.size_flags_vertical = SIZE_EXPAND_FILL
		v.add_child(m)
		var pul := Tema.etiqueta(14, Tema.ACENTO, true)
		v.add_child(pul)
		fila.add_child(p)
		_tarjetas.append({"panel": p, "mandos": m, "pulsado": pul})
	_aviso = Tema.etiqueta(15, Tema.TEXTO_SUAVE)
	_aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_aviso)
	var rejilla := GridContainer.new()
	rejilla.columns = 2
	rejilla.add_theme_constant_override("h_separation", 16)
	rejilla.add_theme_constant_override("v_separation", 14)
	col.add_child(rejilla)
	for k in ACCIONES.size():
		var a: Array = ACCIONES[k]
		var p2 := PanelContainer.new()
		p2.size_flags_horizontal = SIZE_EXPAND_FILL
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		h.mouse_filter = MOUSE_FILTER_IGNORE
		p2.add_child(h)
		h.add_child(Tema.icono(a[3], 30, Tema.ACENTO))
		var tv := VBoxContainer.new()
		tv.mouse_filter = MOUSE_FILTER_IGNORE
		h.add_child(tv)
		var l1 := Tema.etiqueta(18, Tema.TEXTO, true)
		l1.text = a[1]
		tv.add_child(l1)
		var l2 := Tema.etiqueta(14, Tema.TEXTO_SUAVE)
		l2.text = a[2]
		l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l2.custom_minimum_size.x = 120
		tv.add_child(l2)
		tv.size_flags_horizontal = SIZE_EXPAND_FILL
		var idx := k
		Tema.clicable(p2, func():
			if seleccion == idx:
				_abrir(ACCIONES[idx][0])
			else:
				seleccion = idx
				_pintar())
		rejilla.add_child(p2)
		_filas.append(p2)
	Input.joy_connection_changed.connect(func(_d, _c): _pintar())
	_pintar()


func al_mostrar() -> void:
	_pintar()


func titulo() -> String:
	var n := Jugadores.conectados().size()
	return "Sin mandos" if n == 0 else ("1 mando" if n == 1 else "%d mandos" % n)


func ayuda() -> Array:
	return [["B", "Inicio"], ["A", "Abrir"]]


func mover(d: Vector2i) -> void:
	if d != Vector2i.ZERO:
		seleccion = wrapi(seleccion + d.x + d.y * 2, 0, ACCIONES.size())
		_pintar()


func entrada(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_accept"):
		_abrir(ACCIONES[seleccion][0])
		return true
	return false


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventJoypadButton and event.pressed:
		_luz[event.device] = 0.6
		_ultimo[event.device] = Mandos.etiqueta_boton(event.button_index, Mandos.tipo_de(event.device))
		_pintar()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or _luz.is_empty():
		return
	for d in _luz.keys():
		_luz[d] -= delta
		if _luz[d] <= 0:
			_luz.erase(d)
			_ultimo.erase(d)
	_pintar()


func _pintar() -> void:
	if _tarjetas.is_empty():
		return
	var por := Jugadores.por_jugador()
	var multi := Jugadores.multijugador()
	for i in Jugadores.MAX:
		var t: Dictionary = _tarjetas[i]
		var lista: Array = por[i]
		var brilla := lista.any(func(d): return _luz.has(d))
		t.panel.add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE, Tema.RADIO, 10, 4 if brilla else 0, Jugadores.COLORES[i], 14))
		if lista.is_empty():
			t.mandos.text = "Sin mando" if multi or i > 0 else "Conecta un mando"
		else:
			t.mandos.text = "\n".join(lista.map(func(d): return "%s · %s" % [Jugadores.nombre_mando(d), Mandos.NOMBRES_TIPO.get(Mandos.tipo_de(d), "")]))
		var pulsados := lista.filter(func(d): return _ultimo.has(d)).map(func(d): return _ultimo[d])
		t.pulsado.text = ("Pulsado: " + ", ".join(pulsados)) if not pulsados.is_empty() else ""
		t.panel.modulate = Color(1, 1, 1, 1.0 if not lista.is_empty() or i == 0 else 0.55)
	var n := Jugadores.conectados().size()
	if n == 0:
		_aviso.text = "No hay ningún mando conectado. Con el teclado: flechas, Intro y Esc. Abajo, «Conectar un mando nuevo»."
	elif not multi:
		_aviso.text = "Ahora todos los mandos llevan al jugador 1. Para jugar varios a la vez, «Cambiar orden / jugadores»."
	else:
		_aviso.text = "Multijugador: cada mando es su jugador, en cualquier consola (si el juego admite varios)."
	for k in _filas.size():
		_filas[k].add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE, Tema.RADIO, 6, 4 if k == seleccion else 0, Tema.ACENTO, 14))
	if app and app.has_method("actualizar_ayuda") and app.actual == app.MANDOS:
		app.titulo.text = titulo()


func _abrir(accion: String) -> void:
	match accion:
		"orden":
			var v := VentanaJugadores.new(app)
			v.cerrada.connect(_pintar)
			app.abrir_modal(v)
		"botones":
			app.abrir_modal(ConfigMandos.new(app))
		"vibrar":
			_vibrar_por_turnos()
		"conectar":
			app.abrir_modal(VentanaConectarMando.new(app))
		"tipo":
			var lista := Jugadores.conectados()
			if lista.is_empty():
				app.mostrar_estado("No hay mandos conectados.", true)
				return
			var d: int = Mandos.dispositivo_activo if Mandos.dispositivo_activo in lista else lista[0]
			var t := Mandos.cambiar_tipo(d)
			app.mostrar_estado("%s: %s" % [Jugadores.nombre_mando(d), ("tipo " + Mandos.NOMBRES_TIPO[t]) if t != "" else "tipo automático (%s)" % Mandos.NOMBRES_TIPO[Mandos.tipo_detectado(d)]])
			app.actualizar_ayuda()
			_pintar()
		"uno":
			Jugadores.poner_orden([])
			app.mostrar_estado("Todos los mandos llevan al jugador 1.")
			_pintar()


func _vibrar_por_turnos() -> void:
	var lista := Jugadores.conectados()
	if lista.is_empty():
		app.mostrar_estado("No hay mandos conectados.", true)
		return
	for d in lista:
		if not is_inside_tree():
			return
		Input.start_joy_vibration(d, 0.6, 0.6, 0.5)
		_luz[d] = 0.9
		_ultimo[d] = "vibrando"
		_pintar()
		await get_tree().create_timer(1.0).timeout
