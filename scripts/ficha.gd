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
var _acciones: Array = []  # acción de cada botón visible: "jugar" | "seguir" | "favorito"
var _textos: Array = []    # [Label]


func _init(p_app: Node) -> void:
	app = p_app
	set_anchors_preset(PRESET_FULL_RECT)
	visible = false
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 10  # por encima de la tarjeta seleccionada (que sube a z 1 para destacar)

	var velo := ColorRect.new()
	velo.color = Color(0.85, 0.87, 0.93, 0.78)
	velo.set_anchors_preset(PRESET_FULL_RECT)
	Tema.clicable(velo, cerrar)
	velo.mouse_default_cursor_shape = Control.CURSOR_ARROW
	add_child(velo)

	var centro := CenterContainer.new()
	centro.set_anchors_preset(PRESET_FULL_RECT)
	add_child(centro)

	var panel := PanelContainer.new()
	var estilo := Tema.caja(Tema.SUPERFICIE, 28, 24, 0, Tema.ACENTO, 32)
	panel.add_theme_stylebox_override("panel", estilo)
	centro.mouse_filter = MOUSE_FILTER_IGNORE
	centro.add_child(panel)

	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 36)
	panel.add_child(fila)

	var marco := Panel.new()
	marco.custom_minimum_size = TAM_CARATULA
	marco.add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE_2, Tema.RADIO, 8))
	marco.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	fila.add_child(marco)

	_sin_caratula = Tema.etiqueta(22, Tema.TEXTO_SUAVE, true)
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

	_titulo = Tema.etiqueta(34, Tema.TEXTO, true)
	_titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	columna.add_child(_titulo)
	_sistema = Tema.etiqueta(20, Tema.ACENTO, true)
	columna.add_child(_sistema)
	_datos = Tema.etiqueta(19, Tema.TEXTO_SUAVE, true)
	_datos.add_theme_constant_override("line_spacing", 6)
	_datos.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	columna.add_child(_datos)

	var hueco := Control.new()
	hueco.size_flags_vertical = SIZE_EXPAND_FILL
	columna.add_child(hueco)

	var botonera := HBoxContainer.new()
	botonera.add_theme_constant_override("separation", 14)
	columna.add_child(botonera)
	for i in 3:
		var b := PanelContainer.new()
		var t := Tema.etiqueta(21, Tema.TEXTO, true)
		b.add_child(t)
		Tema.clicable(b, _on_boton_pulsado.bind(i))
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
	var clave := Medios.clave_de(sistema_id, juego, "cover")
	_caratula.texture = app.medios.textura(clave)
	if _caratula.texture == null:
		app.medios.pedir(sistema_id, juego, "cover")
	_pintar()
	visible = true


func cerrar() -> void:
	visible = false
	app.actualizar_ayuda()


func ayuda() -> Array:
	return [["B", "Cerrar"], ["X", "Favorito"], ["A", "Elegir"]]


func titulo() -> String:
	return juego.get("nombre", "")


func mover(d: Vector2i) -> void:
	if d.x != 0:
		boton = clampi(boton + d.x, 0, _acciones.size() - 1)
		_pintar()


func entrada(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("accion_y"):
		cerrar()
	elif event.is_action_pressed("accion_x"):
		_alternar_favorito()
	elif event.is_action_pressed("ui_accept"):
		match _acciones[boton] if boton < _acciones.size() else "":
			"jugar":
				cerrar()
				app.jugar(sistema_id, juego)
			"seguir":
				cerrar()
				app.jugar(sistema_id, juego, true)
			"favorito":
				_alternar_favorito()
	return true  # la ficha se queda con toda la entrada mientras está abierta


func rueda(paso: int) -> void:
	mover(Vector2i(paso, 0))


func _on_boton_pulsado(i: int) -> void:
	boton = i
	_pintar()
	PistaBoton._pulsar("ui_accept")


func _alternar_favorito() -> void:
	var ahora := Favoritos.alternar(sistema_id, juego.ruta)
	app.mostrar_estado("%s %s favoritos." % [juego.nombre, "añadido a" if ahora else "quitado de"])
	app.favoritos_cambiados.emit()
	_pintar()


func _pintar() -> void:
	var cmd := Lanzador.elegir_comando(sistema_id)
	var stats := Actividad.de_juego(sistema_id, juego.ruta)
	var lineas: Array[String] = []
	var datos: Dictionary = app.medios.info(sistema_id, juego)
	var origen: Array[String] = []
	if datos.get("year") != null:
		origen.append(str(int(datos.year)))
	if datos.get("developer", "") != "":
		origen.append(str(datos.developer))
	if datos.get("publisher", "") != "" and datos.get("publisher") != datos.get("developer"):
		origen.append(str(datos.publisher))
	if not origen.is_empty():
		lineas.append(" · ".join(origen))
	if Integrado.puede(sistema_id):
		lineas.append("Emulador: %s" % Integrado.etiqueta(sistema_id))
	else:
		lineas.append("Emulador: %s" % cmd.get("etiqueta", "ninguno configurado en este dispositivo"))
	if stats.partidas > 0:
		lineas.append("Tiempo jugado: %s en %d %s" % [Actividad.duracion(stats.total), stats.partidas, "partida" if stats.partidas == 1 else "partidas"])
		lineas.append("Última partida: %s" % _fecha(stats.ultima))
	else:
		lineas.append("Aún sin jugar en este dispositivo")
	lineas.append("Archivo: %s" % juego.archivo)
	_datos.text = "\n".join(lineas)

	var fav := Favoritos.es_favorito(sistema_id, juego.ruta)
	_acciones = ["jugar"]
	if Integrado.puede(sistema_id) and Integrado.info_ranura(sistema_id, juego, "auto").existe:
		_acciones.append("seguir")
	_acciones.append("favorito")
	boton = clampi(boton, 0, _acciones.size() - 1)
	var textos := {"jugar": "Jugar", "seguir": "Seguir donde lo dejé",
		"favorito": "Quitar de favoritos" if fav else "Añadir a favoritos"}
	for i in _botones.size():
		_botones[i].visible = i < _acciones.size()
		if i < _acciones.size():
			_textos[i].text = textos[_acciones[i]]
	for i in _acciones.size():
		var sel := i == boton
		var s := Tema.pildora(Tema.ACENTO if sel else Tema.SUPERFICIE_2, 26, 12)
		if sel:
			s.shadow_color = Color(Tema.ACENTO, 0.35)
		_botones[i].add_theme_stylebox_override("panel", s)
		_textos[i].add_theme_color_override("font_color", Color.WHITE if sel else Tema.TEXTO)
	app.actualizar_ayuda()


## «2026-11-27T09:10:00» → «27/11/2026, 09:10»
static func _fecha(iso: String) -> String:
	if iso.length() < 16:
		return iso
	return "%s/%s/%s, %s" % [iso.substr(8, 2), iso.substr(5, 2), iso.substr(0, 4), iso.substr(11, 5)]


func _on_caratula(clave: String, tex: Texture2D) -> void:
	if visible and clave == Medios.clave_de(sistema_id, juego, "cover"):
		_caratula.texture = tex


func ocupado() -> bool:
	return false
