class_name VentanaCompat
extends Control
## Ficha de un juego de Windows clásico → «Compatibilidad»: activar o quitar cada opción (A).

var app: Node
var juego: Dictionary
var datos: Dictionary
var seleccion := 0
var _caja: VBoxContainer
var _paneles: Array = []
var _nota: Label


func _init(p_app: Node, p_juego: Dictionary) -> void:
	app = p_app
	juego = p_juego
	datos = WindowsClasico.leer(juego.ruta)
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 20
	var velo := ColorRect.new()
	velo.color = Tema.velo()
	velo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(velo)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(PRESET_FULL_RECT)
	add_child(centro)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 28, 18, 0, Tema.ACENTO, 24))
	centro.add_child(panel)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 640
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	var t := Tema.etiqueta(24, Tema.TEXTO, true)
	t.text = "Compatibilidad · %s" % juego.nombre
	col.add_child(t)
	_caja = VBoxContainer.new()
	_caja.add_theme_constant_override("separation", 6)
	col.add_child(_caja)
	_nota = Tema.etiqueta(14, Tema.TEXTO_SUAVE, true)
	_nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_nota)
	_pintar()


func _pintar() -> void:
	for p in _paneles:
		p.queue_free()
	_paneles.clear()
	var op: Dictionary = datos.get("opciones", {})
	for i in _filas().size():
		var clave: String = _filas()[i]
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE, 12, 4 if i == seleccion else 1, 3 if i == seleccion else 0, Tema.ACENTO, 10))
		var h := HBoxContainer.new()
		var l := Tema.etiqueta(17, Tema.TEXTO, true)
		l.text = WindowsClasico.NOMBRES.get(clave, "Descargar dgVoodoo2 (de GitHub, su autor)")
		l.size_flags_horizontal = SIZE_EXPAND_FILL
		var v := Tema.etiqueta(17, Tema.OK if op.get(clave, false) else Tema.TEXTO_TENUE, true)
		v.text = ("Sí" if op.get(clave, false) else "No") if clave != "descargar" else ("descargando…" if _descargando else "A")
		h.add_child(l)
		h.add_child(v)
		panel.add_child(h)
		Tema.clicable(panel, func():
			seleccion = i
			_alternar())
		_caja.add_child(panel)
		_paneles.append(panel)
	var dg := WindowsClasico.dir_dgvoodoo()
	if not _descargando:
		_nota.text = "Para juegos de los 90 y 2000 (DirectDraw, Direct3D 7–8): «Modo Windows XP» casi siempre; si se ven estirados en una pantalla ancha, dgVoodoo2. " + \
			("dgVoodoo2 encontrado." if dg != "" else "dgVoodoo2 aún no está: «Descargar dgVoodoo2» lo baja ahora.")
	app.actualizar_ayuda()


var _descargando := false


## Las opciones y, si falta dgVoodoo2, la fila para descargarlo.
func _filas() -> Array:
	return WindowsClasico.OPCIONES + ([] if WindowsClasico.dir_dgvoodoo() != "" else ["descargar"])


func titulo() -> String:
	return "Compatibilidad"


func ayuda() -> Array:
	return [["B", "Volver"], ["A", "Sí / No"]]


func ocupado() -> bool:
	return false


func rueda(paso: int) -> void:
	mover(Vector2i(0, paso))


func mover(d: Vector2i) -> void:
	seleccion = clampi(seleccion + d.y, 0, _filas().size() - 1)
	_pintar()


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		cerrar()
	elif event.is_action_pressed("ui_accept"):
		_alternar()


func _alternar() -> void:
	var clave: String = _filas()[seleccion]
	if clave == "descargar":
		if _descargando:
			return
		_descargando = true
		_nota.text = "Descargando dgVoodoo2 de GitHub…"
		_pintar()
		var d := DescargaDgVoodoo.new()
		add_child(d)
		d.terminado.connect(func(ok: bool, texto: String):
			_descargando = false
			_nota.text = texto
			d.queue_free()
			if ok:
				datos.opciones["dgvoodoo"] = true
				WindowsClasico.guardar(juego.ruta, datos)
				seleccion = WindowsClasico.OPCIONES.find("dgvoodoo")
			_pintar()
			if ok:
				_nota.text = texto + " Activado para este juego.")
		d.descargar()
		return
	if not datos.has("opciones"):
		datos["opciones"] = {}
	datos.opciones[clave] = not datos.opciones.get(clave, false)
	WindowsClasico.guardar(juego.ruta, datos)
	_pintar()


func cerrar() -> void:
	app.cerrar_modal(self)
	queue_free()
