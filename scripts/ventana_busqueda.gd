class_name VentanaBusqueda
extends Control
## Buscar en toda la biblioteca (Y en Inicio y al elegir consola): se escribe con el teclado en
## pantalla y salen los juegos de todas las consolas. ▲▼ elige · A juega · Start opciones · Y otra búsqueda.

const MAX := 60

var app: Node
var texto := ""
var resultados: Array = []   # [{sistema, juego}]
var sel := 0
var _titulo: Label
var _caja: VBoxContainer
var _scroll: ScrollContainer
var _filas: Array = []


func _init(p_app: Node) -> void:
	app = p_app
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 20
	var velo := ColorRect.new()
	velo.color = Tema.velo()
	velo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(velo)
	Tema.clicable(velo, cerrar)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 28, 18, 0, Tema.ACENTO, 22))
	panel.set_anchors_preset(PRESET_CENTER)
	panel.custom_minimum_size = Vector2(720, 560)
	panel.position = Vector2(-360, -300)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	_titulo = Tema.etiqueta(22, Tema.TEXTO, true)
	col.add_child(_titulo)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	_caja = VBoxContainer.new()
	_caja.size_flags_horizontal = SIZE_EXPAND_FILL
	_caja.add_theme_constant_override("separation", 6)
	_scroll.add_child(_caja)
	_pintar()


func _ready() -> void:
	_preguntar.call_deferred()


func _preguntar() -> void:
	app.escribir("Buscar en la biblioteca", texto).aceptado.connect(func(t: String):
		if is_inside_tree():
			buscar(t))


func buscar(t: String) -> void:
	texto = t.strip_edges()
	resultados.clear()
	var q := texto.to_lower()
	if q != "":
		for id in Config.ids_con_juegos():
			for j in AjustesJuego.aplicar(id, Indice.cargar(id)):
				if str(j.get("nombre", "")).to_lower().contains(q):
					resultados.append({"sistema": id, "juego": j})
	resultados.sort_custom(func(a, b): return str(a.juego.nombre).naturalnocasecmp_to(str(b.juego.nombre)) < 0)
	resultados = resultados.slice(0, MAX)
	sel = 0
	_pintar()


func _pintar() -> void:
	for f in _filas:
		f.queue_free()
	_filas.clear()
	_titulo.text = "Buscar: «%s» · %d" % [texto, resultados.size()] if texto != "" else "Buscar en la biblioteca"
	if resultados.is_empty():
		var v := Tema.etiqueta(17, Tema.TEXTO_SUAVE, true)
		v.text = "Nada todavía. Y para escribir." if texto == "" else "Ningún juego con «%s». Y para buscar otra cosa." % texto
		_caja.add_child(v)
		_filas.append(v)
		return
	for i in resultados.size():
		var r: Dictionary = resultados[i]
		var p := PanelContainer.new()
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		h.mouse_filter = MOUSE_FILTER_IGNORE
		p.add_child(h)
		var img := TextureRect.new()
		img.custom_minimum_size = Vector2(44, 44)
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		img.texture = app.medios.textura(Medios.clave_de(r.sistema, r.juego, "icon"))
		h.add_child(img)
		var n := Tema.etiqueta(18, Tema.TEXTO, true)
		n.text = str(r.juego.nombre)
		n.size_flags_horizontal = SIZE_EXPAND_FILL
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		h.add_child(n)
		var s := Tema.etiqueta(15, Tema.TEXTO_SUAVE, true)
		s.text = Tema.sigla_sistema(r.sistema)
		h.add_child(s)
		var k := i
		Tema.clicable(p, func():
			if sel == k:
				_jugar()
			else:
				sel = k
				_marcar())
		_caja.add_child(p)
		_filas.append(p)
	_marcar()


func _marcar() -> void:
	for i in _filas.size():
		if _filas[i] is PanelContainer:
			_filas[i].add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE if i == sel else Color(0, 0, 0, 0), 14, 0, 3 if i == sel else 0, Tema.ACENTO, 8))
	if sel < _filas.size():
		_scroll.ensure_control_visible.call_deferred(_filas[sel])


func _jugar() -> void:
	if sel >= resultados.size():
		return
	var r: Dictionary = resultados[sel]
	cerrar()
	app.jugar(r.sistema, r.juego)


func cerrar() -> void:
	app.cerrar_modal(self)
	queue_free()


func titulo() -> String:
	return "Buscar"


func ayuda() -> Array:
	return [["B", "Cerrar"], ["Y", "Escribir"], ["Start", "Opciones"], ["A", "Jugar"]]


func ocupado() -> bool:
	return false


func rueda(paso: int) -> void:
	mover(Vector2i(0, paso))


func mover(d: Vector2i) -> void:
	if resultados.is_empty() or d.y == 0:
		return
	sel = clampi(sel + d.y, 0, resultados.size() - 1)
	_marcar()


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		cerrar()
	elif event.is_action_pressed("ui_accept"):
		_jugar()
	elif event.is_action_pressed("accion_y"):
		_preguntar()
	elif event.is_action_pressed("filtro") and sel < resultados.size():
		app.abrir_modal(MenuJuego.new(app, app.secciones[app.INICIO], resultados[sel].sistema, resultados[sel].juego))
