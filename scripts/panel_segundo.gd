class_name PanelSegundo
extends Control
## Lo que enseña la segunda pantalla en los menús (como la pantalla de arriba de una portátil):
## el juego elegido con su fondo, la caja en grande, el sistema, el tiempo jugado y la hora.
## Sin juego elegido, el logo, la sección y la hora. Se pulsa (toque o clic) para jugar.

var app: Node
var fondo: FondoJuego
var caja: TextureRect
var titulo: Label
var detalle: Label
var hora: Label
var seccion: Label
var logo: TextureRect
var sin_caja: PanelContainer
var sigla: Label
var _sel := {}
var _clave := ""
var _ultimo: Array = []


func _init(p_app: Node) -> void:
	app = p_app
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var base := ColorRect.new()
	base.color = Tema.FONDO
	base.set_anchors_preset(PRESET_FULL_RECT)
	base.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(base)
	fondo = FondoJuego.new(app)
	add_child(fondo)
	logo = TextureRect.new()
	logo.texture = load("res://iconos/logo_texto_claro.svg" if Tema.oscuro() else "res://iconos/logo_texto.svg")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.set_anchors_preset(PRESET_CENTER)
	logo.custom_minimum_size = Vector2(260, 110)
	logo.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(logo)
	caja = TextureRect.new()
	caja.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	caja.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	caja.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(caja)
	# Sin carátula todavía: tarjeta con el color y la sigla del sistema.
	sin_caja = PanelContainer.new()
	sin_caja.mouse_filter = MOUSE_FILTER_IGNORE
	sigla = Tema.etiqueta(54, Color.WHITE, true)
	sigla.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sigla.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sin_caja.add_child(sigla)
	add_child(sin_caja)
	titulo = Tema.etiqueta(26, Tema.TEXTO, true)
	titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detalle = Tema.etiqueta(16, Tema.TEXTO_SUAVE)
	detalle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hora = Tema.etiqueta(18, Tema.TEXTO_SUAVE, true)
	seccion = Tema.etiqueta(16, Tema.TEXTO_SUAVE)
	for l in [titulo, detalle, hora, seccion]:
		l.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(l)
	resized.connect(_colocar)
	var t := Timer.new()
	t.wait_time = 10.0
	t.autostart = true
	t.timeout.connect(_poner_hora)
	add_child(t)


func _ready() -> void:
	app.medios.caratula_lista.connect(_on_imagen)
	tree_entered.connect(func(): if not _ultimo.is_empty(): fondo.mostrar.call_deferred(_ultimo[1], _ultimo[2]))
	if not _ultimo.is_empty():
		fondo.mostrar(_ultimo[1], _ultimo[2])
	_poner_hora()
	_colocar()


func _poner_hora() -> void:
	hora.text = Time.get_time_string_from_system().substr(0, 5)


## La App lo llama con lo seleccionado (igual que al fondo de la principal).
func mostrar(nombre_seccion: String, sistema_id: String, juego: Dictionary) -> void:
	seccion.text = nombre_seccion
	_sel = {} if sistema_id == "" or juego.is_empty() else {"sistema": sistema_id, "juego": juego}
	_ultimo = [nombre_seccion, sistema_id, juego]
	if fondo.is_inside_tree():
		fondo.mostrar(sistema_id, juego)
	logo.visible = _sel.is_empty()
	caja.visible = not _sel.is_empty()
	sin_caja.visible = false
	if _sel.is_empty():
		titulo.text = ""
		detalle.text = ""
		_clave = ""
		caja.texture = null
		return
	titulo.text = str(juego.get("nombre", ""))
	var lineas: Array[String] = []
	var sis: Dictionary = Config.sistemas.get(sistema_id, {})
	lineas.append(str(sis.get("nombre", sistema_id)))
	var stats := Actividad.de_juego(sistema_id, str(juego.get("ruta", "")))
	if int(stats.get("total", 0)) > 0:
		lineas.append("Jugado %s" % Actividad.duracion(int(stats.total)))
	else:
		lineas.append("Sin jugar todavía")
	if juego.get("instalado", true) == false:
		lineas.append("Sin instalar")
	detalle.text = "\n".join(lineas)
	_clave = Medios.clave_de(sistema_id, juego, "cover")
	var tex: Texture2D = app.medios.textura(_clave)
	caja.texture = tex
	var st := StyleBoxFlat.new()
	st.bg_color = Tema.color_sistema(sistema_id)
	st.set_corner_radius_all(Tema.RADIO)
	sin_caja.add_theme_stylebox_override("panel", st)
	sigla.text = Tema.sigla_sistema(sistema_id)
	sin_caja.visible = tex == null
	if tex == null:
		app.medios.pedir(sistema_id, juego, "cover")
	_colocar()


func _on_imagen(clave: String, tex: Texture2D) -> void:
	if clave == _clave:
		caja.texture = tex
		sin_caja.visible = false


func _colocar() -> void:
	var s := size
	if s.x <= 0:
		return
	var m := s.y * 0.07
	hora.position = Vector2(s.x - m - 60, m * 0.6)
	seccion.position = Vector2(m, m * 0.6)
	logo.position = (s - logo.custom_minimum_size) / 2
	logo.size = logo.custom_minimum_size
	# Caja a la izquierda y textos a la derecha (pantallas anchas), o caja arriba (estrechas).
	_colocar_cajas(s, m)


func _colocar_cajas(s: Vector2, m: float) -> void:
	if s.x >= s.y * 1.1:
		var alto := s.y - m * 3
		caja.position = Vector2(m, m * 2)
		caja.size = Vector2(alto * 0.75, alto)
		var x := caja.position.x + caja.size.x + m
		titulo.position = Vector2(x, s.y * 0.32)
		titulo.size = Vector2(s.x - x - m, 0)
		detalle.position = Vector2(x, titulo.position.y + 80)
		detalle.size = titulo.size
	else:
		var alto2 := s.y * 0.5
		caja.size = Vector2(alto2 * 0.75, alto2)
		caja.position = Vector2((s.x - caja.size.x) / 2, m * 2)
		titulo.position = Vector2(m, caja.position.y + alto2 + m * 0.5)
		titulo.size = Vector2(s.x - m * 2, 0)
		detalle.position = Vector2(m, titulo.position.y + 70)
		detalle.size = titulo.size
	# la tarjeta sin carátula, del tamaño de una caja dentro del hueco
	var ancho := minf(caja.size.x, caja.size.y * 0.75)
	sin_caja.size = Vector2(ancho, ancho / 0.75)
	sin_caja.position = caja.position + (caja.size - sin_caja.size) / 2


## Tocar el panel juega lo seleccionado (como pulsar A).
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not _sel.is_empty():
		accept_event()
		if app.has_method("jugar") and app.integrado == null:
			app.jugar(_sel.sistema, _sel.juego)
