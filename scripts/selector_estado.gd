class_name SelectorEstado
extends Control
## «Jugar desde un estado guardado…» (Start en Juegos): las ranuras del juego con su imagen y su
## fecha; A arranca el juego y carga esa. ◀▶ elige · A juega · B cierra.

const RANURAS := ["auto", "1", "2", "3", "4"]

var app: Node
var sistema_id: String
var juego: Dictionary
var tarjetas: Array = []    # [{ranura, panel, existe}]
var sel := 0


func _init(p_app: Node, p_sistema: String, p_juego: Dictionary) -> void:
	app = p_app
	sistema_id = p_sistema
	juego = p_juego
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 20
	var velo := ColorRect.new()
	velo.color = Tema.velo()
	velo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(velo)
	Tema.clicable(velo, cerrar)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(PRESET_FULL_RECT)
	centro.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(centro)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 28, 18, 0, Tema.ACENTO, 22))
	centro.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)
	var t := Tema.etiqueta(22, Tema.TEXTO, true)
	t.text = "%s · jugar desde un estado" % juego.get("nombre", "")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 14)
	col.add_child(fila)
	for r in RANURAS:
		var info := Integrado.info_ranura(sistema_id, juego, r)
		var p := PanelContainer.new()
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		v.mouse_filter = MOUSE_FILTER_IGNORE
		p.add_child(v)
		var marco := PanelContainer.new()
		marco.add_theme_stylebox_override("panel", Tema.caja(Color(0.1, 0.1, 0.14), 10, 0))
		marco.mouse_filter = MOUSE_FILTER_IGNORE
		var mini := TextureRect.new()
		mini.custom_minimum_size = Vector2(180, 120)
		mini.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mini.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mini.texture = info.miniatura
		marco.add_child(mini)
		if not info.existe:
			var vacia := Tema.etiqueta(16, Color(1, 1, 1, 0.5), true)
			vacia.text = "Vacía"
			vacia.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			vacia.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			marco.add_child(vacia)
		v.add_child(marco)
		var n := Tema.etiqueta(17, Tema.TEXTO, true)
		n.text = "Automático" if r == "auto" else "Ranura %s" % r
		v.add_child(n)
		var f := Tema.etiqueta(14, Tema.TEXTO_SUAVE, true)
		f.text = info.fecha if info.existe else "—"
		v.add_child(f)
		var i := tarjetas.size()
		Tema.clicable(p, func():
			if sel == i:
				_jugar()
			else:
				sel = i
				_pintar())
		fila.add_child(p)
		tarjetas.append({"ranura": r, "panel": p, "existe": info.existe})
	# Empieza en la más reciente que exista.
	for i in tarjetas.size():
		if tarjetas[i].existe:
			sel = i
			break
	_pintar()


func _pintar() -> void:
	for i in tarjetas.size():
		var s := Tema.caja(Tema.SUPERFICIE if i == sel else Color(Tema.SUPERFICIE, 0.6), 14, 6 if i == sel else 0, 3 if i == sel else 0, Tema.ACENTO, 10)
		tarjetas[i].panel.add_theme_stylebox_override("panel", s)
		tarjetas[i].panel.modulate.a = 1.0 if tarjetas[i].existe else 0.5


func _jugar() -> void:
	if not tarjetas[sel].existe:
		return
	var r: String = tarjetas[sel].ranura
	cerrar()
	app.jugar(sistema_id, juego, r)


func cerrar() -> void:
	app.cerrar_modal(self)
	queue_free()


func titulo() -> String:
	return "Jugar desde un estado"


func ayuda() -> Array:
	return [["B", "Cerrar"], ["A", "Jugar"]]


func ocupado() -> bool:
	return false


func mover(d: Vector2i) -> void:
	var paso := d.x if d.x != 0 else d.y
	if paso != 0:
		sel = wrapi(sel + paso, 0, tarjetas.size())
		_pintar()


func rueda(paso: int) -> void:
	mover(Vector2i(paso, 0))


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		cerrar()
	elif event.is_action_pressed("ui_accept"):
		_jugar()
