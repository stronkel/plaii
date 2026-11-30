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
var _tira: HBoxContainer   # miniaturas de las capturas del juego
var _logros: Label         # progreso de logros (RetroAchievements o Steam) y los últimos conseguidos


func _init(p_app: Node) -> void:
	app = p_app
	set_anchors_preset(PRESET_FULL_RECT)
	visible = false
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 10  # por encima de la tarjeta seleccionada (que sube a z 1 para destacar)

	var velo := ColorRect.new()
	velo.color = Color(0, 0, 0, 0.55) if Tema.oscuro() else Color(0.85, 0.87, 0.93, 0.78)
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
	_tira = HBoxContainer.new()
	_tira.add_theme_constant_override("separation", 8)
	columna.add_child(_tira)
	_logros = Tema.etiqueta(16, Tema.TEXTO, true)
	_logros.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	columna.add_child(_logros)
	for i in 7:
		if i == 3:
			# La saga, en su propia fila: A cambia entre automática, ninguna y las sagas del sistema.
			botonera = HBoxContainer.new()
			columna.add_child(botonera)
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
	_pintar_tira()
	_pintar_logros()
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
			"saga":
				_cambiar_saga()
			"caratula":
				app.abrir_modal(SelectorCaratula.new(app, sistema_id, juego))
			"ver":
				var imagenes := _imagenes()
				if not imagenes.is_empty():
					app.abrir_modal(VisorImagenes.new(app, imagenes, juego.nombre))
			"compat":
				app.abrir_modal(VentanaCompat.new(app, juego))
			"llevar":
				_llevar()
	return true  # la ficha se queda con toda la entrada mientras está abierta


func rueda(paso: int) -> void:
	mover(Vector2i(paso, 0))


func _on_boton_pulsado(i: int) -> void:
	boton = _acciones.find(["saga", "caratula", "ver", "llevar"][i - 3]) if i >= 3 else i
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
	var mas: Array[String] = []
	if str(datos.get("genre", "")) != "":
		mas.append(str(datos.genre))
	if str(datos.get("franchise", "")) != "":
		mas.append("saga " + str(datos.franchise))
	if int(datos.get("players", 0)) > 1:
		mas.append("hasta %d jugadores" % int(datos.players))
	if str(datos.get("region", "")) != "":
		mas.append(str(datos.region))
	if not mas.is_empty():
		lineas.append(" · ".join(mas))
	if sistema_id == "windows":
		lineas.append("Ejecutable: %s" % str(WindowsClasico.leer(juego.ruta).get("exe", "?")))
	elif Integrado.puede(sistema_id):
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
	if sistema_id == "windows":
		_acciones.append("compat")
	_acciones.append("saga")
	_acciones.append("caratula")
	if not _imagenes().is_empty():
		_acciones.append("ver")
	if Config.sistemas.get(sistema_id, {}).get("especial", "") == "" and not Nucleos3D.EXPERIMENTALES.has(sistema_id):
		_acciones.append("llevar")
	boton = clampi(boton, 0, _acciones.size() - 1)
	var textos := {"jugar": "Instalar" if juego.get("instalado", true) == false else "Jugar", "seguir": "Seguir donde lo dejé",
		"favorito": "Quitar de favoritos" if fav else "Añadir a favoritos", "saga": _texto_saga(), "caratula": "Carátula…", "compat": "Compatibilidad…", "ver": "Ver imágenes",
		"llevar": _texto_llevar()}
	# Saga, carátula y ver imágenes, en la segunda fila (botones 3, 4 y 5).
	var fila2 := ["saga", "caratula", "ver", "llevar"]
	var visibles := _acciones.filter(func(a): return not a in fila2)
	for i in _botones.size():
		var accion: String = (fila2[i - 3] if fila2[i - 3] in _acciones else "") if i >= 3 else (visibles[i] if i < visibles.size() else "")
		_botones[i].visible = accion != ""
		if accion != "":
			_textos[i].text = textos[accion]
	for k in _acciones.size():
		var i: int = 3 + fila2.find(_acciones[k]) if _acciones[k] in fila2 else k
		var sel := k == boton
		var s := Tema.pildora(Tema.ACENTO if sel else Tema.SUPERFICIE_2, 26, 12)
		if sel:
			s.shadow_color = Color(Tema.ACENTO, 0.35)
		_botones[i].add_theme_stylebox_override("panel", s)
		_textos[i].add_theme_color_override("font_color", Color.WHITE if sel else Tema.TEXTO)
	app.actualizar_ayuda()


var _copia: SinConexion
var _progreso_copia := -1.0


func _texto_llevar() -> String:
	if _copia and _progreso_copia >= 0:
		return "Copiando %d %%" % int(_progreso_copia * 100)
	if SinConexion.copiado(sistema_id, juego):
		return "Quitar copia"
	return "Llevar aquí · %s" % String.humanize_size(SinConexion.tamano(sistema_id, juego))


## Copia sin conexión: copiar, cancelar o quitar la copia.
func _llevar() -> void:
	if _copia and _progreso_copia >= 0:
		_copia.cancelar()
		return
	if SinConexion.copiado(sistema_id, juego):
		SinConexion.borrar(sistema_id, juego)
		app.mostrar_estado("Copia de %s quitada de este dispositivo." % juego.nombre)
		_pintar()
		return
	var j := juego
	var s := sistema_id
	_copia = SinConexion.new()
	_progreso_copia = 0.0
	_copia.progreso.connect(func(p):
		_progreso_copia = p
		if visible and juego == j:
			_pintar())
	_copia.terminado.connect(func(ok, error):
		_progreso_copia = -1.0
		_copia = null
		app.mostrar_estado(("%s ya está en este dispositivo: se juega sin el NAS." % j.nombre) if ok else ("No se copió %s: %s" % [j.nombre, error]), not ok)
		if visible and juego == j and sistema_id == s:
			_pintar())
	_copia.copiar(sistema_id, juego)
	_pintar()


func _texto_saga() -> String:
	var m := Sagas.manual(sistema_id, juego.ruta)
	var actual: String = Sagas.de(sistema_id, Indice.cargar(sistema_id)).get(juego.ruta, "")
	if m == "":
		return "Saga: %s (automática)" % (actual if actual != "" else "ninguna")
	return "Saga: %s" % ("ninguna" if m == Sagas.SIN_SAGA else m)


func _cambiar_saga() -> void:
	var todos := Indice.cargar(sistema_id)
	var ops := Sagas.opciones(sistema_id, todos)
	# Una saga nueva con el nombre de este juego, para empezarla desde aquí.
	if not juego.nombre in ops:
		ops.append(juego.nombre)
	var i := wrapi(ops.find(Sagas.manual(sistema_id, juego.ruta)) + 1, 0, ops.size())
	Sagas.poner(sistema_id, juego.ruta, ops[i])
	_pintar()
	app.secciones[app.JUEGOS].recargar()


## Carátula a tamaño real (si está en disco) y capturas de este juego, de la más nueva a la más vieja.
func _imagenes() -> Array:
	var res: Array = []
	var caja: String = app.medios._archivo_local(sistema_id, juego, "cover")
	if caja != "":
		res.append(caja)
	var dir := Integrado.dir_capturas().path_join(sistema_id).path_join(str(juego.ruta).get_file().get_basename())
	if DirAccess.dir_exists_absolute(dir):
		var capturas := Array(DirAccess.get_files_at(dir)).filter(func(f): return f.ends_with(".png"))
		capturas.sort()
		capturas.reverse()
		for c in capturas:
			res.append(dir.path_join(c))
	return res


func _pintar_tira() -> void:
	for c in _tira.get_children():
		c.queue_free()
	var capturas := _imagenes().filter(func(r): return r.get_file().begins_with("2"))   # las capturas llevan fecha
	for r in capturas.slice(0, 4):
		var img := Image.load_from_file(r)
		if img == null:
			continue
		img.resize(112, int(112.0 * img.get_height() / img.get_width()))
		var t := TextureRect.new()
		t.texture = ImageTexture.create_from_image(img)
		t.custom_minimum_size = Vector2(112, 72)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_tira.add_child(t)
	_tira.visible = _tira.get_child_count() > 0 or not capturas.is_empty()


## Logros del juego (los registrados por Plaii o, en Steam, los de su caché/Web API).
func _pintar_logros() -> void:
	var app_ref := get_parent()
	var e := {}
	if app_ref and app_ref.get("logros"):
		e = app_ref.logros._registro.get(sistema_id + "|" + str(juego.get("ruta", "")), {})
	if e.is_empty() and sistema_id == "steam" and app_ref and app_ref.get("steam"):
		for g in app_ref.steam.datos.get("juegos", []):
			if str(g.get("appid", "")) == str(juego.get("appid", "")):
				e = g
	if e.is_empty():
		_logros.visible = false
		return
	var hechos: Array = Array(e.get("logros", [])).filter(func(l): return l.get("desbloqueado", false))
	hechos.sort_custom(func(a, b): return int(a.get("fecha", 0)) > int(b.get("fecha", 0)))
	_logros.text = "Logros: %d de %d" % [int(e.get("desbloqueados", hechos.size())), int(e.get("total", 0))]
	if not hechos.is_empty():
		_logros.text += " · últimos: " + ", ".join(hechos.slice(0, 3).map(func(l): return "«%s»" % l.titulo))
	_logros.visible = true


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
