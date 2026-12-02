class_name VentanaCuenta
extends Control
## Ventana para que un perfil viaje entre equipos:
##  · "entrar":  entrar con tu cuenta de Plaii (QR para el móvil) → se trae nombre, foto, favoritos…
##               y te dice dónde están tus partidas para conectar esa nube aquí.
##  · "recibir": traer el perfil de otro equipo de casa con su código.
##  · "enviar":  enseñar el código para pasar este perfil a otro equipo.

signal cerrada

var app: Node
var modo := ""
var _titulo: Label
var _texto: Label
var _qr: TextureRect
var _codigo: Label
var _botones: HBoxContainer
var _acciones: Array = []   # [{texto, accion}]
var _sel := 0
var _ocupada := false
var _emparejar: Emparejar


func _init(p_app: Node, p_modo: String) -> void:
	app = p_app
	modo = p_modo
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 35
	var velo := ColorRect.new()
	velo.color = Tema.velo()
	velo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(velo)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(PRESET_FULL_RECT)
	add_child(centro)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 28, 26, 0, Tema.ACENTO, 22))
	centro.add_child(panel)
	AjusteVentana.aplicar(self, panel)   # nunca se corta por abajo
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 640
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)
	_titulo = Tema.etiqueta(26, Tema.TEXTO, true)
	col.add_child(_titulo)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 24)
	col.add_child(fila)
	_qr = TextureRect.new()
	_qr.custom_minimum_size = Vector2(220, 220)
	_qr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_qr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_qr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_qr.visible = false
	fila.add_child(_qr)
	var der := VBoxContainer.new()
	der.size_flags_horizontal = SIZE_EXPAND_FILL
	der.add_theme_constant_override("separation", 10)
	fila.add_child(der)
	_texto = Tema.etiqueta(17, Tema.TEXTO_SUAVE)
	_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	der.add_child(_texto)
	_codigo = Tema.etiqueta(40, Tema.ACENTO, true)
	_codigo.visible = false
	der.add_child(_codigo)
	_botones = HBoxContainer.new()
	_botones.add_theme_constant_override("separation", 10)
	col.add_child(_botones)


func _ready() -> void:
	match modo:
		"entrar", "inicio":
			_entrar()
		"recibir":
			_pedir_codigo()
		"enviar":
			_enviar()


# ---------- Cuenta ----------

func _entrar() -> void:
	_titulo.text = "Bienvenido a Plaii: entra con tu cuenta" if modo == "inicio" else "Entrar con tu cuenta de Plaii"
	_texto.text = ("Con tu cuenta, este equipo se pone tu nombre, tu foto y tus partidas. Se hace una vez: se queda conectada en las siguientes versiones.\n" if modo == "inicio" else "") \
		+ "Tu cuenta de Plaii es una cuenta de Matrix (la misma que usará la Plaza). Si no tienes, créala gratis en el móvil al escanear: matrix.org → «Crear cuenta»."
	_poner_acciones(_acciones_inicio())
	_ocupada = true
	var c: CuentaPlaii = app.cuenta
	if not c.codigo.is_connected(_al_codigo):
		c.codigo.connect(_al_codigo)
		c.estado.connect(_al_estado)
	var r: String = await c.entrar(str(Config.obtener(["interfaz", "servidor_matrix"], "")))
	_ocupada = false
	if not is_inside_tree():
		return
	_qr.visible = false
	_codigo.visible = false
	if r == "clave":
		await _entrar_con_clave()
		return
	if r != "":
		_texto.text = r
		_poner_acciones([["Reintentar", _entrar], ["Cerrar", cerrar]])
		return
	await _tras_entrar(c.sesion_pendiente())


func _entrar_con_clave() -> void:
	_texto.text = "Este servidor usa usuario y contraseña. La contraseña no se guarda."
	var u: String = await _escribir("Usuario de Matrix (sin @ ni servidor)", "")
	if u == "":
		cerrar()
		return
	var k: String = await _escribir("Contraseña", "", true)
	if k == "":
		cerrar()
		return
	_texto.text = "Entrando…"
	var r: String = await app.cuenta.entrar_clave(str(Config.obtener(["interfaz", "servidor_matrix"], "")), u, k)
	if r != "":
		_texto.text = r
		_poner_acciones([["Reintentar", _entrar_con_clave], ["Cerrar", cerrar]])
		return
	await _tras_entrar(app.cuenta.sesion_pendiente())


func _escribir(titulo_t: String, inicial: String, secreto := false) -> String:
	var t: TecladoPantalla = app.escribir(titulo_t, inicial, secreto)
	var res := [""]
	t.aceptado.connect(func(x: String): res[0] = x.strip_edges())
	await t.tree_exited
	return res[0]


func _tras_entrar(s: Dictionary) -> void:
	_texto.text = "Trayendo tu perfil…"
	var d: Dictionary = await app.cuenta.bajar(s)
	if d.is_empty():
		# Cuenta nueva: se liga al perfil actual y se sube.
		app.cuenta.guardar_en_perfil_actual(s)
		var e: String = await app.cuenta.subir()
		_texto.text = "Cuenta conectada a «%s». %s" % [Perfiles.actual.get("nombre", ""),
			"Tu perfil ya viaja con ella." if e == "" else e]
		app.perfil_cambiado()
		_poner_acciones([["Hecho", cerrar]])
		return
	await app.cuenta.aplicar_en_equipo(s, d)
	ClavesViajeras.sincronizar()
	app.perfil_cambiado()
	# La cuenta trae también el permiso de la nube (Drive / Dropbox): se bajan las partidas ya.
	if Nube.proveedor() in ["google", "dropbox"] and CuentaPlaii.nube_pendiente().is_empty():
		_titulo.text = "Hola, %s" % Perfiles.actual.get("nombre", "")
		_texto.text = "Bajando tus partidas de %s…" % app.nube.descripcion()
		await app.sincronizar_nube()
		ClavesViajeras.sincronizar()
		_texto.text = "Listo: tu perfil, tus partidas, tus trofeos y tus claves ya están en este equipo."
		_poner_acciones([["Hecho", cerrar]])
		return
	# Si la nube es una carpeta sincronizada (Drive de escritorio, OneDrive, NAS…) y está también en
	# este equipo, se conecta sola y se bajan las partidas.
	var pend := CuentaPlaii.nube_pendiente()
	if str(pend.get("proveedor", "")) == "carpeta" and app.nube.conectar_carpeta_como(pend) != "":
		_titulo.text = "Hola, %s" % Perfiles.actual.get("nombre", "")
		_texto.text = "Bajando tus partidas de %s…" % app.nube.descripcion()
		await app.sincronizar_nube()
		_texto.text = "Listo: tu perfil y tus partidas ya están en este equipo."
		_ofrecer_claves()
		return
	_ofrecer_nube()


## Tras traer el perfil: si su nube aún no está conectada aquí, se ofrece conectarla.
func _ofrecer_nube() -> void:
	var n := CuentaPlaii.nube_pendiente()
	_titulo.text = "Hola, %s" % Perfiles.actual.get("nombre", "")
	if n.is_empty():
		_texto.text = "Ya tienes aquí tu perfil."
		_ofrecer_claves()
		return
	_texto.text = "Tus partidas están en %s%s.\nConéctala en este equipo una vez y se bajan solas." % [
		Nube.NOMBRES.get(str(n.proveedor), str(n.proveedor)), (" (%s)" % n.cuenta) if str(n.get("cuenta", "")) != "" and str(n.cuenta) != Nube.NOMBRES.get(str(n.proveedor), "") else ""]
	_poner_acciones([["Conectar ahora", func():
		cerrar()
		app.abrir_modal(VentanaNube.new(app))], ["Más tarde", cerrar]])


## Las claves (iiDB, Steam, RetroAchievements web…) no viajan con la cuenta: si faltan aquí, se
## ofrece traerlas del otro equipo con el código (van directas de un equipo tuyo a otro).
func _ofrecer_claves() -> void:
	var faltan := ["iidb", "steamgriddb", "ra_web", "steam"].filter(func(k): return Config.clave(k) == "")
	if faltan.size() < 4:
		_poner_acciones([["Hecho", cerrar]])
		return
	_texto.text += "\n\nTus claves (iiDB, Steam…) no viajan con la cuenta por seguridad. Si tienes Plaii abierto en otro equipo de casa: allí, Mi perfil → «Pasar mi perfil a otro equipo», y aquí «Traer claves» con el código."
	_poner_acciones([["Traer claves", func():
		modo = "recibir"
		_pedir_codigo()], ["Ahora no", cerrar]])


func _al_codigo(url: String, cod: String, url_corta: String) -> void:
	if not is_inside_tree():
		return
	_qr.texture = Qr.textura(url, 6, 2)
	_qr.visible = _qr.texture != null
	_codigo.text = cod
	_codigo.visible = cod != ""
	_texto.text = "Escanea el código con el móvil y acepta allí. O abre %s y escribe el código de la derecha." % url_corta
	_poner_acciones([["Cancelar", func(): app.cuenta.cancelar(); cerrar()]] if modo != "inicio" else _acciones_inicio())


## Al arrancar: se puede dejar para luego, o no volver a preguntar (se puede entrar en Mi perfil).
func _acciones_inicio() -> Array:
	if modo != "inicio":
		return []
	return [["Ahora no", func(): app.cuenta.cancelar(); cerrar()], ["No volver a preguntar", func():
		Config.poner(["interfaz", "pedir_cuenta"], "no")
		Config.guardar()
		app.cuenta.cancelar()
		cerrar()]]


func _al_estado(t: String) -> void:
	if is_inside_tree() and not _qr.visible:
		_texto.text = t


# ---------- Emparejar ----------

func _emparejador() -> Emparejar:
	if _emparejar == null:
		_emparejar = Emparejar.new()
		add_child(_emparejar)
		_emparejar.estado.connect(func(t: String): _texto.text = t)
	return _emparejar


func _enviar() -> void:
	_titulo.text = "Pasar «%s» a otro equipo" % Perfiles.actual.get("nombre", "")
	var c := _emparejador().empezar_envio()
	if c == "":
		_texto.text = "No se pudo abrir la conexión (¿hay otro Plaii pasando un perfil en este equipo?)."
		_poner_acciones([["Cerrar", cerrar]])
		return
	_codigo.text = c.substr(0, 4) + " " + c.substr(4)
	_codigo.visible = true
	_texto.text = "En el otro equipo (en la misma red): «¿Quién juega?» → «De otro equipo» y escribe este código. Se pasan nombre, foto, favoritos, logros, botones y la nube ya conectada. Caduca en 10 minutos."
	_emparejar.terminado.connect(func(ok: bool, m: String):
		_texto.text = m
		_codigo.visible = false
		_poner_acciones([["Hecho", cerrar]]))
	_poner_acciones([["Cancelar", cerrar]])


func _pedir_codigo() -> void:
	_titulo.text = "Traer tu perfil de otro equipo"
	_texto.text = "En el equipo donde ya tienes Plaii: Mi perfil → «Pasar mi perfil a otro equipo». Te enseñará un código."
	_poner_acciones([])
	var c: String = await _escribir("Código del otro equipo", "")
	if c == "":
		cerrar()
		return
	_ocupada = true
	var r: String = await _emparejador().recibir(c)
	_ocupada = false
	if not is_inside_tree():
		return
	if r != "":
		_texto.text = r
		_poner_acciones([["Reintentar", _pedir_codigo], ["Cerrar", cerrar]])
		return
	app.perfil_cambiado()
	_titulo.text = "Hola, %s" % Perfiles.actual.get("nombre", "")
	if Nube.proveedor() != "":
		_texto.text = "Perfil traído. Bajando tus partidas de %s…" % Nube.NOMBRES.get(Nube.proveedor(), "")
		await app.sincronizar_nube()
		_texto.text = "Listo: perfil y partidas en este equipo."
	else:
		_texto.text = "Perfil traído."
	_poner_acciones([["Hecho", cerrar]])


# ---------- Botones ----------

func _poner_acciones(lista: Array) -> void:
	for c in _botones.get_children():
		_botones.remove_child(c)
		c.queue_free()
	_acciones = lista
	_sel = 0
	for i in lista.size():
		var p := PanelContainer.new()
		var l := Tema.etiqueta(18, Tema.TEXTO, true)
		l.text = str(lista[i][0])
		l.mouse_filter = MOUSE_FILTER_IGNORE
		p.add_child(l)
		var k := i
		Tema.clicable(p, func():
			_sel = k
			_hacer())
		_botones.add_child(p)
	_pintar()
	if app:
		app.actualizar_ayuda()


func _pintar() -> void:
	for i in _botones.get_child_count():
		_botones.get_child(i).add_theme_stylebox_override("panel", Tema.caja(Tema.ACENTO if i == _sel else Tema.SUPERFICIE, 14, 6, 0, Tema.ACENTO, 12))
		var l: Label = _botones.get_child(i).get_child(0)
		l.add_theme_color_override("font_color", Color.WHITE if i == _sel else Tema.TEXTO)


func _hacer() -> void:
	if _sel < _acciones.size():
		(_acciones[_sel][1] as Callable).call()


func cerrar() -> void:
	if _emparejar:
		_emparejar.parar()
	if app.cuenta.codigo.is_connected(_al_codigo):
		app.cuenta.codigo.disconnect(_al_codigo)
		app.cuenta.estado.disconnect(_al_estado)
	if _ocupada:
		app.cuenta.cancelar()
	app.cerrar_modal(self)
	cerrada.emit()
	queue_free()


func titulo() -> String:
	return "Tu cuenta de Plaii" if modo == "inicio" else "Tu perfil en otros equipos"


func ayuda() -> Array:
	return [["B", "Cerrar"], ["A", "Aceptar"]] if not _acciones.is_empty() else [["B", "Cancelar"]]


func ocupado() -> bool:
	return false


func rueda(paso: int) -> void:
	mover(Vector2i(paso, 0))


func mover(d: Vector2i) -> void:
	if _acciones.is_empty():
		return
	_sel = wrapi(_sel + d.x + d.y, 0, _acciones.size())
	_pintar()


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		cerrar()
	elif event.is_action_pressed("ui_accept"):
		_hacer()
