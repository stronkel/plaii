class_name VentanaNucleos
extends Control
## Ajustes → «Núcleos descargables»: cada núcleo con su estado; A lo descarga (del buildbot de libretro).

var app: Node
var seleccion := 0
var filas: Array = []      # [{sistema, nombre} | {todos}]
var _caja: VBoxContainer
var _info: Label
var _paneles: Array = []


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
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 28, 18, 0, Tema.ACENTO, 24))
	centro.add_child(panel)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 680
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	var t := Tema.etiqueta(24, Tema.TEXTO, true)
	t.text = "Núcleos descargables"
	col.add_child(t)
	_info = Tema.etiqueta(15, Tema.TEXTO_SUAVE, true)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.text = "Se bajan una vez del buildbot oficial de libretro. Sin núcleo, se usa el emulador instalado si lo hay. Los experimentales pueden no arrancar: entonces se abre Cemu o RPCS3."
	col.add_child(_info)
	_caja = VBoxContainer.new()
	_caja.add_theme_constant_override("separation", 6)
	col.add_child(_caja)
	app.nucleos_3d.progreso.connect(_al_progreso)
	app.nucleos_3d.terminado.connect(_al_terminar)


func _ready() -> void:
	_pintar()


func _pintar() -> void:
	for p in _paneles:
		p.queue_free()
	_paneles.clear()
	filas = [{"todos": true}]
	var vistos := {}
	for s in Nucleos3D.NUCLEOS:
		var n: String = Nucleos3D.NUCLEOS[s].nucleo
		if vistos.has(n):
			continue
		vistos[n] = true
		filas.append({"sistema": s, "nombre": Nucleos3D.NUCLEOS[s].nombre})
	for i in filas.size():
		var f: Dictionary = filas[i]
		var panel := PanelContainer.new()
		var s := Tema.caja(Tema.SUPERFICIE, 12, 4 if i == seleccion else 1, 3 if i == seleccion else 0, Tema.ACENTO, 10)
		panel.add_theme_stylebox_override("panel", s)
		var h := HBoxContainer.new()
		var l := Tema.etiqueta(17, Tema.TEXTO, true)
		l.size_flags_horizontal = SIZE_EXPAND_FILL
		var e := Tema.etiqueta(15, Tema.TEXTO_SUAVE, true)
		if f.has("todos"):
			var faltan := Nucleos3D.pendientes().size()
			l.text = "Descargar todos (sin los experimentales)"
			e.text = "faltan %d" % faltan if faltan > 0 else "todos listos"
		else:
			l.text = f.nombre
			var hay := Nucleos3D.instalado(f.sistema)
			e.text = "✓ descargado" if hay else "descargar"
			e.add_theme_color_override("font_color", Tema.OK if hay else Tema.ACENTO)
		h.add_child(l)
		h.add_child(e)
		panel.add_child(h)
		Tema.clicable(panel, func():
			if seleccion == i:
				_elegir()
			else:
				seleccion = i
				_pintar())
		_caja.add_child(panel)
		_paneles.append(panel)
	app.actualizar_ayuda()


func titulo() -> String:
	return "Núcleos"


func ayuda() -> Array:
	return [["B", "Cerrar"], ["A", "Descargar"]]


func ocupado() -> bool:
	return false


func rueda(paso: int) -> void:
	mover(Vector2i(0, paso))


func mover(d: Vector2i) -> void:
	seleccion = clampi(seleccion + d.y, 0, filas.size() - 1)
	_pintar()


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		cerrar()
	elif event.is_action_pressed("ui_accept"):
		_elegir()


func _elegir() -> void:
	if app.nucleos_3d.ocupado:
		return
	var f: Dictionary = filas[seleccion]
	if f.has("todos"):
		await app.nucleos_3d.descargar_todos()
	elif not Nucleos3D.instalado(f.sistema):
		await app.nucleos_3d.descargar(f.sistema)
	if is_inside_tree():
		_pintar()


func _al_progreso(t: String) -> void:
	_info.text = t


func _al_terminar(_ok: bool, t: String) -> void:
	_info.text = t


func cerrar() -> void:
	app.nucleos_3d.progreso.disconnect(_al_progreso)
	app.nucleos_3d.terminado.disconnect(_al_terminar)
	app.cerrar_modal(self)
	queue_free()
