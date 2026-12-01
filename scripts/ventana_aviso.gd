class_name VentanaAviso
extends Control
## Aviso sencillo con botones (◀▶ y A, o ratón; B cierra): p. ej. «Hay una versión nueva».

var app: Node
var acciones: Array = []     # [[texto, Callable]]
var sel := 0
var _botones: Array = []


func _init(p_app: Node, titulo_t: String, texto: String, p_acciones: Array) -> void:
	app = p_app
	acciones = p_acciones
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
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 28, 26, 0, Tema.ACENTO, 24))
	centro.add_child(panel)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 560
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)
	var t := Tema.etiqueta(26, Tema.TEXTO, true)
	t.text = titulo_t
	col.add_child(t)
	var l := Tema.etiqueta(17, Tema.TEXTO_SUAVE)
	l.text = texto
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 540
	col.add_child(l)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 10)
	col.add_child(fila)
	for i in acciones.size():
		var b := PanelContainer.new()
		var bl := Tema.etiqueta(17, Tema.TEXTO, true)
		bl.text = str(acciones[i][0])
		b.add_child(bl)
		var k := i
		Tema.clicable(b, func():
			sel = k
			_hacer())
		fila.add_child(b)
		_botones.append(b)
	_marcar()


func _marcar() -> void:
	for i in _botones.size():
		var a := i == sel
		var s := Tema.pildora(Tema.ACENTO if a else Tema.SUPERFICIE, 18, 10)
		_botones[i].add_theme_stylebox_override("panel", s)
		(_botones[i].get_child(0) as Label).add_theme_color_override("font_color", Color.WHITE if a else Tema.TEXTO)
	app.actualizar_ayuda()


func _hacer() -> void:
	var c: Callable = acciones[sel][1]
	cerrar()
	c.call()


func cerrar() -> void:
	app.cerrar_modal(self)
	queue_free()


func titulo() -> String:
	return "Aviso"


func ayuda() -> Array:
	return [["B", "Cerrar"], ["A", "Elegir"]]


func ocupado() -> bool:
	return false


func mover(d: Vector2i) -> void:
	if d.x != 0 and not _botones.is_empty():
		sel = clampi(sel + d.x, 0, _botones.size() - 1)
		_marcar()


func rueda(_p: int) -> void:
	pass


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		cerrar()
	elif event.is_action_pressed("ui_accept"):
		_hacer()
