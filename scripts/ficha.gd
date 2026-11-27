class_name Ficha
extends Control
## Ficha del juego: carátula grande, datos, tiempo jugado y botones (Jugar, Favorito).
## Se abre encima de cualquier sección. A: pulsar botón · X: favorito · izq/der: cambiar botón · B: cerrar

const TAM_CARATULA := Vector2(300, 450)

var app: Node
var sistema_id := ""
var juego: Dictionary = {}
var boton := 0

var _caratula: TextureRect
var _sin_caratula: Label
var _titulo: Label
var _sistema: Label
var _datos: Label
var _botones: Array = []   # [PanelContainer]
var _textos: Array = []    # [Label]


func _init(p_app: Node) -> void:
	app = p_app
	set_anchors_preset(PRESET_FULL_RECT)
	visible = false
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 10  # por encima de la tarjeta seleccionada (que sube a z 1 para destacar)

	var velo := ColorRect.new()
	velo.color = Color(0, 0, 0, 0.72)
	velo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(velo)

	var centro := CenterContainer.new()
	centro.set_anchors_preset(PRESET_FULL_RECT)
	add_child(centro)

	var panel := PanelContainer.new()
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color("#1b1f28")
	estilo.set_corner_radius_all(16)
	estilo.set_content_margin_all(32)
	panel.add_theme_stylebox_override("panel", estilo)
	centro.add_child(panel)

	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 36)
	panel.add_child(fila)

	var marco := Panel.new()
	marco.custom_minimum_size = TAM_CARATULA
	marco.clip_contents = true
	var sm := StyleBoxFlat.new()
	sm.bg_color = Tarjeta.COLOR_FONDO
	sm.set_corner_radius_all(12)
	marco.add_theme_stylebox_override("panel", sm)
	fila.add_child(marco)

	_sin_caratula = App.etiqueta(22, Color("#c8ccd6"))
	_sin_caratula.set_anchors_preset(PRESET_FULL_RECT)
	_sin_caratula.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sin_caratula.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sin_caratula.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	marco.add_child(_sin_caratula)

	_caratula = TextureRect.new()
	_caratula.set_anchors_preset(PRESET_FULL_RECT)
	_caratula.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_caratula.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	marco.add_child(_caratula)

	var columna := VBoxContainer.new()
	columna.custom_minimum_size.x = 480
	columna.add_theme_constant_override("separation", 10)
	fila.add_child(columna)

	_titulo = App.etiqueta(34, Color("#f2f2f2"))
	_titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	columna.add_child(_titulo)
	_sistema = App.etiqueta(20, Tarjeta.COLOR_MARCO)
	columna.add_child(_sistema)
	_datos = App.etiqueta(19, Color("#c8ccd6"))
	_datos.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	columna.add_child(_datos)

	var hueco := Control.new()
	hueco.size_flags_vertical = SIZE_EXPAND_FILL
	columna.add_child(hueco)

	var botonera := HBoxContainer.new()
	botonera.add_theme_constant_override("separation", 14)
	columna.add_child(botonera)
	for i in 2:
		var b := PanelContainer.new()
		var t := App.etiqueta(22, Color.WHITE)
		b.add_child(t)
		botonera.add_child(b)
		_botones.append(b)
		_textos.append(t)

	app.medios.caratula_lista.connect(_on_caratula)


func abrir(p_sistema: String, p_juego: Dictionary) -> void:
	sistema_id = p_sistema
	juego = p_juego
	boton = 0
	_titulo.text = juego.nombre
	_sistema.text = Config.sistemas.get(sistema_id, {}).get("nombre", sistema_id)
	_sin_caratula.text = juego.nombre
	var clave := Medios.clave_de(sistema_id, juego)
	_caratula.texture = app.medios.textura(clave)
	if _caratula.texture == null:
		app.medios.pedir(sistema_id, juego)
	_pintar()
	visible = true


func cerrar() -> void:
	visible = false
	app.actualizar_ayuda()


func ayuda() -> String:
	return "A  Elegir      X  Favorito      B  Cerrar"


func mover(d: Vector2i) -> void:
	if d.x != 0:
		boton = clampi(boton + d.x, 0, _botones.size() - 1)
		_pintar()


func entrada(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("accion_y"):
		cerrar()
	elif event.is_action_pressed("accion_x"):
		_alternar_favorito()
	elif event.is_action_pressed("ui_accept"):
		if boton == 0:
			cerrar()
			app.jugar(sistema_id, juego)
		else:
			_alternar_favorito()
	return true  # la ficha se queda con toda la entrada mientras está abierta


func _alternar_favorito() -> void:
	var ahora := Favoritos.alternar(sistema_id, juego.ruta)
	app.mostrar_estado("%s %s favoritos." % [juego.nombre, "añadido a" if ahora else "quitado de"])
	app.favoritos_cambiados.emit()
	_pintar()


func _pintar() -> void:
	var cmd := Lanzador.elegir_comando(sistema_id)
	var stats := Actividad.de_juego(sistema_id, juego.ruta)
	var lineas: Array[String] = []
	lineas.append("Emulador: %s" % cmd.get("etiqueta", "ninguno configurado en este dispositivo"))
	if stats.partidas > 0:
		lineas.append("Tiempo jugado: %s en %d %s" % [Actividad.duracion(stats.total), stats.partidas, "partida" if stats.partidas == 1 else "partidas"])
		lineas.append("Última partida: %s" % _fecha(stats.ultima))
	else:
		lineas.append("Aún sin jugar en este dispositivo")
	lineas.append("Archivo: %s" % juego.archivo)
	_datos.text = "\n".join(lineas)

	var fav := Favoritos.es_favorito(sistema_id, juego.ruta)
	_textos[0].text = "Jugar"
	_textos[1].text = "Quitar de favoritos" if fav else "Añadir a favoritos"
	for i in _botones.size():
		var s := StyleBoxFlat.new()
		s.set_corner_radius_all(12)
		s.content_margin_left = 24
		s.content_margin_right = 24
		s.content_margin_top = 10
		s.content_margin_bottom = 10
		s.bg_color = Color("#2a3242") if i == boton else Color("#232834")
		s.border_color = Tarjeta.COLOR_MARCO
		s.set_border_width_all(2 if i == boton else 0)
		_botones[i].add_theme_stylebox_override("panel", s)
	app.actualizar_ayuda()


## «2026-11-27T09:10:00» → «27/11/2026, 09:10»
static func _fecha(iso: String) -> String:
	if iso.length() < 16:
		return iso
	return "%s/%s/%s, %s" % [iso.substr(8, 2), iso.substr(5, 2), iso.substr(0, 4), iso.substr(11, 5)]


func _on_caratula(clave: String, tex: Texture2D) -> void:
	if visible and clave == Medios.clave_de(sistema_id, juego):
		_caratula.texture = tex
