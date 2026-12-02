class_name Asistente
extends Control
## Primer arranque: biblioteca, tu perfil (nombre y color), clave de iiDB (con QR para el móvil)
## y el tema. Todo se puede saltar (Y) y cambiar después en Ajustes.

const PASOS := ["hola", "biblioteca", "perfil", "tema"]   # sin paso de iiDB: el arte viene del repositorio de Plaii y libretro

var app: Node
var paso := 0
var color_i := 0
var paleta_i := 0
var _titulo: Label
var _texto: Label
var _extra: VBoxContainer
var _puntos: HBoxContainer
var _encontradas: Array = []   # bibliotecas de Plaii ya creadas (en discos, USB, NAS montado)
var _buscada := false


func _init(p_app: Node) -> void:
	app = p_app
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 25
	var velo := ColorRect.new()
	velo.color = Tema.velo()
	velo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(velo)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(PRESET_FULL_RECT)
	add_child(centro)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 28, 18, 0, Tema.ACENTO, 34))
	centro.add_child(panel)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(720, 380)
	col.add_theme_constant_override("separation", 16)
	panel.add_child(col)
	_puntos = HBoxContainer.new()
	_puntos.add_theme_constant_override("separation", 8)
	col.add_child(_puntos)
	_titulo = Tema.etiqueta(32, Tema.TEXTO, true)
	col.add_child(_titulo)
	_texto = Tema.etiqueta(18, Tema.TEXTO_SUAVE, true)
	_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_texto)
	_extra = VBoxContainer.new()
	_extra.size_flags_vertical = SIZE_EXPAND_FILL
	_extra.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(_extra)
	color_i = maxi(Perfiles.COLORES.find(str(Perfiles.actual.get("color", ""))), 0)
	paleta_i = maxi(Tema.PALETAS.keys().find(Tema.paleta), 0)


func _ready() -> void:
	_pintar()


static func hace_falta() -> bool:
	return not Config.configurado() and str(Config.obtener(["interfaz", "asistente"], "")) != "hecho"


func _pintar() -> void:
	for c in _extra.get_children() + _puntos.get_children():
		c.queue_free()
	for i in PASOS.size():
		var p := Panel.new()
		p.custom_minimum_size = Vector2(28 if i == paso else 10, 10)
		p.add_theme_stylebox_override("panel", Tema.pildora(Tema.ACENTO if i <= paso else Tema.TEXTO_TENUE, 5, 0))
		_puntos.add_child(p)
	match PASOS[paso]:
		"hola":
			_titulo.text = "Hola, esto es Plaii"
			_texto.text = "Tu consola para todos tus juegos. En cuatro pasos lo dejamos listo; todo se puede cambiar luego en Ajustes."
			var logo := TextureRect.new()
			logo.texture = load("res://iconos/logo_texto_claro.svg" if Tema.oscuro() else "res://iconos/logo.svg")
			logo.custom_minimum_size = Vector2(300, 160)
			logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_extra.add_child(logo)
		"biblioteca":
			_titulo.text = "Tu biblioteca"
			if not _buscada:
				_buscada = true
				_encontradas = Biblioteca.buscar_bibliotecas()
			var actual := str(Config.obtener(["rutas", "biblioteca"], ""))
			if not _encontradas.is_empty() and actual == "":
				_texto.text = "He encontrado una biblioteca de Plaii. Si la usas, sus juegos, carátulas, perfiles y partidas aparecen ya, sin escanear nada."
				_linea("%s  ·  %s" % [_encontradas[0].nombre, _encontradas[0].ruta], Tema.TEXTO)
				if _encontradas.size() > 1:
					_linea("(y %d más: X para elegir otra carpeta)" % (_encontradas.size() - 1), Tema.TEXTO_SUAVE)
			else:
				_texto.text = "Elige o crea la carpeta donde vivirá todo: roms, bios, carátulas, partidas y «Soltar aquí». Puede estar en el NAS (y la comparten el PC y la Deck) o en este equipo."
				_linea("Ahora: " + (actual if actual != "" else "sin elegir"), Tema.TEXTO if actual != "" else Tema.TEXTO_TENUE)
		"perfil":
			_titulo.text = "¿Quién eres?"
			_texto.text = "Tu perfil guarda favoritos, partidas, logros y botones. Luego puedes crear más (uno por persona)."
			var fila := HBoxContainer.new()
			fila.alignment = BoxContainer.ALIGNMENT_CENTER
			fila.add_theme_constant_override("separation", 18)
			var avatar := PanelContainer.new()
			avatar.custom_minimum_size = Vector2(96, 96)
			avatar.add_theme_stylebox_override("panel", Tema.caja(Color(Perfiles.COLORES[color_i]), 48, 6))
			var letra := Tema.etiqueta(44, Color.WHITE, true)
			letra.text = Perfiles.inicial(Perfiles.actual)
			letra.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			letra.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			avatar.add_child(letra)
			fila.add_child(avatar)
			var nombre := Tema.etiqueta(30, Tema.TEXTO, true)
			nombre.text = str(Perfiles.actual.get("nombre", ""))
			fila.add_child(nombre)
			_extra.add_child(fila)
			_linea("A: cambiar el nombre · ◀▶: color", Tema.TEXTO_SUAVE)
			_linea("¿Ya usas Plaii en otro equipo? X: entrar con tu cuenta · Start: traerlo de otro equipo de casa", Tema.ACENTO)
		"iidb":
			_titulo.text = "Carátulas"
			_texto.text = "Las cajas ya salen solas, sin cuenta (libretro-thumbnails). Opcional: con una clave gratuita de iiDB salen además iconos cuadrados, fondos y datos de cada juego. Abre la página en el móvil con este código, copia tu clave y pégala aquí (X) o escríbela (A). Si no, Y para saltar."
			var fila := HBoxContainer.new()
			fila.alignment = BoxContainer.ALIGNMENT_CENTER
			fila.add_theme_constant_override("separation", 22)
			var qr := TextureRect.new()
			qr.texture = load("res://iconos/qr_iidb.svg")
			qr.custom_minimum_size = Vector2(170, 170)
			qr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			fila.add_child(qr)
			var v := VBoxContainer.new()
			var url := Tema.etiqueta(20, Tema.ACENTO, true)
			url.text = "accounts.iisu.network"
			v.add_child(url)
			var clave := Config.clave("iidb")
			var est := Tema.etiqueta(17, Tema.OK if clave != "" else Tema.TEXTO_TENUE, true)
			est.text = "Clave puesta: •••• " + clave.right(4) if clave != "" else "Sin clave (puedes ponerla luego)"
			v.add_child(est)
			fila.add_child(v)
			_extra.add_child(fila)
		"tema":
			_titulo.text = "¿Claro u oscuro?"
			_texto.text = "El tema es de tu perfil. ◀▶ para cambiarlo; A para terminar."
			var fila := HBoxContainer.new()
			fila.alignment = BoxContainer.ALIGNMENT_CENTER
			fila.add_theme_constant_override("separation", 14)
			var claves: Array = Tema.PALETAS.keys()
			for i in claves.size():
				var p: Dictionary = Tema.PALETAS[claves[i]]
				var muestra := PanelContainer.new()
				muestra.custom_minimum_size = Vector2(120, 90)
				var s := Tema.caja(Color(p.FONDO), 16, 4, 4 if i == paleta_i else 0, Tema.ACENTO)
				muestra.add_theme_stylebox_override("panel", s)
				var n := Tema.etiqueta(16, Color(p.TEXTO), true)
				n.text = Tema.NOMBRES_PALETA[claves[i]]
				n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				muestra.add_child(n)
				fila.add_child(muestra)
			_extra.add_child(fila)
	app.actualizar_ayuda()


func _linea(t: String, color: Color) -> void:
	var l := Tema.etiqueta(17, color, true)
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_extra.add_child(l)


func titulo() -> String:
	return "Bienvenida"


func ayuda() -> Array:
	var a: Array = [["B", "Atrás"] if paso > 0 else ["B", "Saltar todo"]]
	match PASOS[paso]:
		"biblioteca":
			if not _encontradas.is_empty() and str(Config.obtener(["rutas", "biblioteca"], "")) == "":
				a += [["Y", "Saltar"], ["X", "Otra carpeta"], ["A", "Usar esta"]]
			else:
				a += [["Y", "Saltar"], ["A", "Elegir carpeta"]]
		"perfil":
			a += [["◀▶", "Color"], ["X", "Mi cuenta"], ["Start", "De otro equipo"], ["Y", "Siguiente"], ["A", "Nombre"]]
		"iidb":
			a += [["X", "Pegar"], ["Y", "Saltar"], ["A", "Escribir"]]
		"tema":
			a += [["◀▶", "Tema"], ["A", "Terminar"]]
		_:
			a += [["A", "Empezar"]]
	return a


func ocupado() -> bool:
	return false


func rueda(_p: int) -> void:
	pass


func mover(d: Vector2i) -> void:
	if d.x == 0:
		return
	match PASOS[paso]:
		"perfil":
			color_i = wrapi(color_i + d.x, 0, Perfiles.COLORES.size())
			Perfiles.editar(Perfiles.actual.id, str(Perfiles.actual.nombre), Perfiles.COLORES[color_i])
			app.perfil_cambiado()
			_pintar()
		"tema":
			paleta_i = wrapi(paleta_i + d.x, 0, Tema.PALETAS.size())
			_pintar()


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if paso == 0:
			_terminar(false)
		else:
			paso -= 1
			_pintar()
		return
	var p: String = PASOS[paso]
	if event.is_action_pressed("accion_y") and p in ["biblioteca", "perfil", "iidb"]:
		_siguiente()
	elif (event.is_action_pressed("accion_x") or event.is_action_pressed("filtro")) and p == "perfil":
		var v := VentanaCuenta.new(app, "entrar" if event.is_action_pressed("accion_x") else "recibir")
		app.abrir_modal(v)
		v.tree_exited.connect(func(): if is_inside_tree(): _pintar())
	elif event.is_action_pressed("accion_x") and p == "biblioteca":
		_elegir_carpeta()
	elif event.is_action_pressed("accion_x") and p == "iidb":
		var pegado := DisplayServer.clipboard_get().strip_edges()
		if pegado != "":
			_poner_clave(pegado)
	elif event.is_action_pressed("ui_accept"):
		match p:
			"hola":
				_siguiente()
			"biblioteca":
				if not _encontradas.is_empty() and str(Config.obtener(["rutas", "biblioteca"], "")) == "":
					_usar_biblioteca(_encontradas[0].ruta)
				else:
					_elegir_carpeta()
			"perfil":
				app.escribir("Tu nombre", str(Perfiles.actual.get("nombre", ""))).aceptado.connect(func(t: String):
					if t.strip_edges() != "":
						Perfiles.editar(Perfiles.actual.id, t.strip_edges(), Perfiles.COLORES[color_i])
						app.perfil_cambiado()
					_pintar())
			"iidb":
				app.escribir("Clave de iiDB", Config.clave("iidb"), true).aceptado.connect(func(t: String):
					if t.strip_edges() != "":
						_poner_clave(t.strip_edges()))
			"tema":
				_terminar(true)


func _elegir_carpeta() -> void:
	var inicial: String = _encontradas[0].ruta if not _encontradas.is_empty() else str(Config.obtener(["rutas", "biblioteca"], ""))
	app.elegir_carpeta("Carpeta de la biblioteca", inicial, _usar_biblioteca, "carpeta")


func _usar_biblioteca(r: String) -> void:
	Config.poner(["rutas", "biblioteca"], r)
	Config.guardar()
	app.crear_biblioteca()
	app.secciones[app.JUEGOS].recargar()
	_siguiente()


func _poner_clave(clave: String) -> void:
	Config.poner(["claves", "iidb"], clave)
	Config.guardar()
	app.configuracion_cambiada()
	_pintar()


func _siguiente() -> void:
	paso = mini(paso + 1, PASOS.size() - 1)
	_pintar()


func _terminar(con_tema: bool) -> void:
	Config.poner(["interfaz", "asistente"], "hecho")
	Config.guardar()
	app.cerrar_modal(self)
	queue_free()
	if con_tema:
		Perfiles.poner(["tema", "paleta"], Tema.PALETAS.keys()[paleta_i])
		app.aplicar_tema()
