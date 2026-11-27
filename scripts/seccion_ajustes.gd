class_name SeccionAjustes
extends Seccion
## Ajustes: carpetas, claves de API, región y emuladores de este dispositivo.
## Todo se guarda al momento en dispositivo.json (nunca en el repo).
## A: editar / ejecutar · X: pegar del portapapeles · Y: borrar · izq/der: cambiar opción

const ANCHO_ETIQUETA := 380
const REGIONES := ["", "Europe", "USA", "Japan"]
const COLOR_FILA := Color("#1b1f28")
const COLOR_SELECCION := Color("#2a3242")
const COLOR_OK := Color("#7fd18b")
const COLOR_MAL := Color("#ff7a6b")

var filas: Array = []   # [{def, panel, valor: LineEdit, estado: Label}]
var seleccion := 0
var editando := false
var _texto_previo := ""

var _scroll: ScrollContainer
var _lista: VBoxContainer
var _tween: Tween
var _ruta_guardado: Label


func _init(p_app: Node) -> void:
	super(p_app)
	var columna := VBoxContainer.new()
	columna.set_anchors_preset(PRESET_FULL_RECT)
	columna.add_theme_constant_override("separation", 8)
	add_child(columna)

	columna.add_child(App.etiqueta(34, Color("#f2f2f2")))
	columna.get_child(0).text = "Ajustes"

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.focus_mode = FOCUS_NONE
	columna.add_child(_scroll)

	_lista = VBoxContainer.new()
	_lista.size_flags_horizontal = SIZE_EXPAND_FILL
	_lista.add_theme_constant_override("separation", 6)
	_scroll.add_child(_lista)

	_ruta_guardado = App.etiqueta(16, Color("#5c6270"))
	columna.add_child(_ruta_guardado)


func al_mostrar() -> void:
	_construir()


func ayuda() -> String:
	if editando:
		return "Escribe y pulsa Intro para guardar · Esc / B para cancelar   (Steam Deck: Steam + X abre el teclado)"
	var def: Dictionary = filas[seleccion].def if seleccion < filas.size() else {}
	match def.get("tipo", ""):
		"texto":
			return "A  Escribir      X  Pegar      Y  Borrar      B  Inicio"
		"opciones":
			return "Izq / Der  Cambiar      B  Inicio"
		_:
			return "A  Ejecutar      B  Inicio"


func ocupado() -> bool:
	return editando


# ---------- Definición de las filas ----------

func _definiciones() -> Array:
	var defs: Array = [
		{"tipo": "texto", "etiqueta": "Carpeta de ROMs", "ruta": ["rutas", "roms"], "es_ruta": "dir",
			"pista": "Raíz de /retro/roms del NAS, p. ej. R:/retro/roms"},
		{"tipo": "texto", "etiqueta": "Carpeta de medios (carátulas)", "ruta": ["rutas", "media"], "es_ruta": "dir",
			"pista": "Opcional: /retro/media del NAS, para compartir carátulas entre dispositivos"},
		{"tipo": "texto", "etiqueta": "Clave de iiDB", "ruta": ["claves", "iidb"], "secreto": true,
			"pista": "accounts.iisu.network → perfil → copiar clave, y pegar aquí con X"},
		{"tipo": "texto", "etiqueta": "Clave de SteamGridDB (opcional)", "ruta": ["claves", "steamgriddb"], "secreto": true,
			"pista": "steamgriddb.com → Preferences → API"},
		{"tipo": "opciones", "etiqueta": "Región preferida de carátulas", "ruta": ["region_preferida"], "opciones": REGIONES},
	]
	for emu in _emuladores_usados():
		defs.append({"tipo": "texto", "etiqueta": "%s · ejecutable" % emu.nombre, "ruta": ["emuladores", emu.id, "ejecutable"],
			"es_ruta": "archivo", "pista": "Ruta completa al ejecutable de %s" % emu.nombre})
		if emu.usa_cores:
			defs.append({"tipo": "texto", "etiqueta": "%s · carpeta de núcleos" % emu.nombre, "ruta": ["emuladores", emu.id, "dir_cores"],
				"es_ruta": "dir", "pista": "Carpeta «cores» de RetroArch"})
	for id in Config.streaming.keys():
		var def_s: Dictionary = Config.streaming[id]
		var prog: String = def_s.get("programa", id)
		defs.append({"tipo": "texto", "etiqueta": "%s · ejecutable" % prog, "ruta": ["streaming", id, "ejecutable"],
			"es_ruta": "archivo", "pista": "Opcional: ruta a %s para el acceso «%s» de Inicio" % [prog, def_s.get("nombre", id)]})
		for campo in def_s.get("campos", {}).keys():
			var por_defecto: String = str(def_s.get("por_defecto", {}).get(campo, ""))
			defs.append({"tipo": "texto", "etiqueta": "%s · %s" % [prog, def_s.campos[campo].etiqueta], "ruta": ["streaming", id, campo],
				"pista": def_s.campos[campo].pista + (" (vacío: %s)" % por_defecto if por_defecto != "" else "")})
	defs.append({"tipo": "accion", "etiqueta": "Reescanear la biblioteca", "accion": "reescanear"})
	defs.append({"tipo": "accion", "etiqueta": "Volver a buscar las carátulas que faltan", "accion": "carátulas"})
	return defs


## Emuladores que aparecen en los comandos de sistemas.json, en orden de aparición.
func _emuladores_usados() -> Array:
	var vistos: Dictionary = {}
	var lista: Array = []
	for id in Config.ids_sistemas():
		for cmd in Config.sistemas[id].get("comandos", []):
			var emu: String = cmd.emulador
			if not vistos.has(emu):
				vistos[emu] = {"id": emu, "nombre": cmd.etiqueta.split(" · ")[0], "usa_cores": false}
				lista.append(vistos[emu])
			if cmd.has("core"):
				vistos[emu].usa_cores = true
	return lista


# ---------- Construcción y presentación ----------

func _construir() -> void:
	for f in filas:
		f.panel.queue_free()
	filas.clear()
	for def in _definiciones():
		var panel := PanelContainer.new()
		var caja := HBoxContainer.new()
		caja.add_theme_constant_override("separation", 16)
		panel.add_child(caja)

		var etiqueta := App.etiqueta(20, Color("#c8ccd6"))
		etiqueta.text = def.etiqueta
		etiqueta.custom_minimum_size.x = ANCHO_ETIQUETA if def.tipo != "accion" else 0
		caja.add_child(etiqueta)

		var valor := LineEdit.new()
		valor.size_flags_horizontal = SIZE_EXPAND_FILL
		valor.editable = false
		valor.focus_mode = FOCUS_NONE
		valor.mouse_filter = MOUSE_FILTER_IGNORE
		valor.add_theme_font_size_override("font_size", 20)
		valor.visible = def.tipo != "accion"
		valor.text_submitted.connect(func(_t): _terminar_edicion(true))
		caja.add_child(valor)

		var estado := App.etiqueta(18, Color("#8a90a0"))
		caja.add_child(estado)

		_lista.add_child(panel)
		filas.append({"def": def, "panel": panel, "valor": valor, "estado": estado})
		_pintar(filas.size() - 1)
	seleccion = clampi(seleccion, 0, filas.size() - 1)
	_marcar()
	_ruta_guardado.text = "Se guarda en: %s" % (Config.ruta_dispositivo if Config.ruta_dispositivo != "" else "user://dispositivo.json (al primer cambio)")


func _pintar(i: int) -> void:
	var f: Dictionary = filas[i]
	var def: Dictionary = f.def
	match def.tipo:
		"texto":
			var v: String = str(Config.obtener(def.ruta, ""))
			if def.get("secreto", false) and v != "":
				f.valor.text = "•••• •••• " + v.right(4)
			else:
				f.valor.text = v
			f.valor.placeholder_text = def.get("pista", "")
			_estado_ruta(f, def, v)
		"opciones":
			var v: String = str(Config.obtener(def.ruta, ""))
			f.valor.text = "‹  %s  ›" % (v if v != "" else "Sin preferencia")
		"accion":
			pass


func _estado_ruta(f: Dictionary, def: Dictionary, v: String) -> void:
	f.estado.text = ""
	if v == "":
		if def.ruta == ["rutas", "roms"] or def.ruta == ["claves", "iidb"]:
			f.estado.text = "falta"
			f.estado.add_theme_color_override("font_color", COLOR_MAL)
		return
	var tipo: String = def.get("es_ruta", "")
	if tipo == "":
		return
	var existe := DirAccess.dir_exists_absolute(v) if tipo == "dir" else FileAccess.file_exists(v)
	f.estado.text = "✓" if existe else "no encontrado"
	f.estado.add_theme_color_override("font_color", COLOR_OK if existe else COLOR_MAL)


func _marcar() -> void:
	for i in filas.size():
		var s := StyleBoxFlat.new()
		s.set_corner_radius_all(10)
		s.content_margin_left = 16
		s.content_margin_right = 16
		s.content_margin_top = 10
		s.content_margin_bottom = 10
		s.bg_color = COLOR_SELECCION if i == seleccion else COLOR_FILA
		s.border_color = Tarjeta.COLOR_MARCO
		s.set_border_width_all(2 if i == seleccion else 0)
		filas[i].panel.add_theme_stylebox_override("panel", s)
	_asegurar_visible.call_deferred()
	app.actualizar_ayuda()


func _asegurar_visible() -> void:
	if filas.is_empty():
		return
	var panel: Control = filas[seleccion].panel
	var arriba := panel.position.y
	var abajo := arriba + panel.size.y
	var actual := _scroll.scroll_vertical
	var objetivo := actual
	if arriba < actual:
		objetivo = int(arriba)
	elif abajo > actual + _scroll.size.y:
		objetivo = int(abajo - _scroll.size.y)
	if objetivo == actual:
		return
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_scroll, "scroll_vertical", objetivo, 0.15)


# ---------- Entrada ----------

func mover(d: Vector2i) -> void:
	if filas.is_empty():
		return
	if d.y != 0:
		seleccion = clampi(seleccion + d.y, 0, filas.size() - 1)
		_marcar()
	elif d.x != 0 and filas[seleccion].def.tipo == "opciones":
		var def: Dictionary = filas[seleccion].def
		var actual: String = str(Config.obtener(def.ruta, ""))
		var i := wrapi(def.opciones.find(actual) + d.x, 0, def.opciones.size())
		_guardar_valor(def, def.opciones[i])


func entrada(event: InputEvent) -> bool:
	if filas.is_empty():
		return false
	var def: Dictionary = filas[seleccion].def
	if event.is_action_pressed("ui_accept"):
		match def.tipo:
			"texto":
				_empezar_edicion()
			"opciones":
				mover(Vector2i(1, 0))
			"accion":
				_ejecutar(def.accion)
		return true
	if def.tipo == "texto" and event.is_action_pressed("accion_x"):
		var pegado := DisplayServer.clipboard_get().strip_edges()
		if pegado == "":
			app.mostrar_estado("El portapapeles está vacío.", true)
		else:
			_guardar_valor(def, pegado)
		return true
	if def.tipo == "texto" and event.is_action_pressed("accion_y"):
		_guardar_valor(def, "")
		return true
	return false


## Mientras se escribe, la sección se queda con la entrada: B / Esc cancela.
func _input(event: InputEvent) -> void:
	if not editando:
		return
	var cancelar: bool = event.is_action_pressed("ui_cancel") \
		or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B)
	if cancelar:
		get_viewport().set_input_as_handled()
		_terminar_edicion(false)


func _empezar_edicion() -> void:
	var f: Dictionary = filas[seleccion]
	editando = true
	_texto_previo = str(Config.obtener(f.def.ruta, ""))
	f.valor.text = _texto_previo
	f.valor.editable = true
	f.valor.focus_mode = FOCUS_ALL
	f.valor.grab_focus()
	f.valor.caret_column = f.valor.text.length()
	app.actualizar_ayuda()


func _terminar_edicion(guardar: bool) -> void:
	if not editando:
		return
	var f: Dictionary = filas[seleccion]
	editando = false
	var texto: String = f.valor.text
	f.valor.editable = false
	f.valor.release_focus()
	f.valor.focus_mode = FOCUS_NONE
	if guardar and texto != _texto_previo:
		_guardar_valor(f.def, texto)
	else:
		_pintar(seleccion)
	app.actualizar_ayuda()


func _guardar_valor(def: Dictionary, valor: String) -> void:
	if def.has("es_ruta"):
		# Las rutas copiadas en Windows («Copiar como ruta de acceso») llegan con comillas y barras invertidas.
		valor = valor.strip_edges().trim_prefix("\"").trim_suffix("\"").replace("\\", "/")
	else:
		valor = valor.strip_edges()
	Config.poner(def.ruta, valor)
	var ruta := Config.guardar()
	_pintar(seleccion)
	_ruta_guardado.text = "Se guarda en: %s" % ruta
	if ruta == "":
		app.mostrar_estado("No se pudo guardar la configuración.", true)
	else:
		app.mostrar_estado("%s: guardado." % def.etiqueta)
	app.configuracion_cambiada()


func _ejecutar(accion: String) -> void:
	match accion:
		"reescanear":
			app.reescanear()
		"carátulas":
			app.medios.olvidar_sin_caratula()
			app.configuracion_cambiada()
			app.mostrar_estado("Se volverán a buscar las carátulas que faltaban.")
