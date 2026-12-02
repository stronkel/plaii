class_name VentanaPerfil
extends Control
## «Mi perfil» (clic o A en el avatar de arriba a la izquierda): foto, nombre, color y las cuentas
## de este perfil (RetroAchievements y Steam), la nube y cambiar de perfil. Todo lo del perfil vive
## en su carpeta (<biblioteca>/perfiles/<id>), así que en otro equipo con la misma biblioteca, o con
## la nube del perfil, aparece igual. Las claves de API son del equipo y no viajan.

var app: Node
var filas: Array = []     # [{id, panel}]
var sel := 0
var _caja: VBoxContainer
var _cabeza: HBoxContainer
var _desbloqueado := false   # perfil infantil: el adulto metió el PIN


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
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 28, 18, 0, Tema.ACENTO, 24))
	panel.set_anchors_preset(PRESET_CENTER_LEFT)
	panel.custom_minimum_size = Vector2(620, 0)
	panel.position = Vector2(40, -330)
	add_child(panel)
	AjusteVentana.aplicar(self, panel)   # nunca se corta por abajo
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	_cabeza = HBoxContainer.new()
	_cabeza.add_theme_constant_override("separation", 18)
	v.add_child(_cabeza)
	_caja = VBoxContainer.new()
	_caja.add_theme_constant_override("separation", 6)
	v.add_child(_caja)
	_construir()


func _construir() -> void:
	for c in _cabeza.get_children():
		c.queue_free()
	for f in filas:
		f.panel.queue_free()
	filas.clear()
	var p: Dictionary = Perfiles.actual
	_cabeza.add_child(Perfiles.circulo(p, 96, 4))
	var datos := VBoxContainer.new()
	datos.alignment = BoxContainer.ALIGNMENT_CENTER
	var n := Tema.etiqueta(30, Tema.TEXTO, true)
	n.text = str(p.get("nombre", ""))
	datos.add_child(n)
	var sub := Tema.etiqueta(15, Tema.TEXTO_SUAVE, true)
	var partes: Array = []
	if app.logros.conectado:
		partes.append("RetroAchievements: %s" % app.logros.usuario.get("nombre", ""))
	var cs := SteamLocal.cuenta_local()
	if str(Perfiles.obtener(["steam", "cuenta"], "")) != "" or not cs.is_empty():
		partes.append("Steam: %s" % (str(Perfiles.obtener(["steam", "cuenta"], "")) if str(Perfiles.obtener(["steam", "cuenta"], "")) != "" else str(cs.get("nombre", ""))))
	sub.text = " · ".join(partes) if not partes.is_empty() else "Sin cuentas conectadas"
	datos.add_child(sub)
	_cabeza.add_child(datos)

	_fila("foto_juego", "Imagen de uno de tus juegos…", "juegos")
	_fila("foto", "Foto o imagen de este equipo…", "galeria")
	if Perfiles.foto(p):
		_fila("quitar_foto", "Quitar la foto", "volver")
	_fila("nombre", "Nombre: %s" % p.get("nombre", ""), "lista")
	_fila("color", "Color: ◀ ● ▶", "estrella")
	if not app.logros.disponible():
		pass
	elif app.logros.conectado:
		_fila("ra", "RetroAchievements: %s · A cierra la sesión" % app.logros.usuario.get("nombre", ""), "trofeo")
	else:
		_fila("ra", "Conectar RetroAchievements…", "trofeo")
	# Opcional: la sesión de RetroAchievements basta para jugar con logros; esta clave añade el
	# historial de todos tus juegos y los amigos (Social). Viaja con la cuenta de Plaii.
	if app.logros.conectado:
		_fila("ra_web", "Historial completo y amigos de RetroAchievements (opcional): %s" % ("activado" if Logros.con_web() else "pegar tu clave web…"), "trofeo")
	var propia := str(Perfiles.obtener(["steam", "cuenta"], "")).strip_edges()
	var de_equipo := SteamLocal.cuenta_local()
	var txt_steam := propia if propia != "" else (("%s (la de Steam en este equipo)" % de_equipo.get("nombre", "")) if not de_equipo.is_empty() else "sin cuenta (abre Steam en este equipo)")
	_fila("steam", "Steam: %s" % txt_steam, "mando")
	# Solo hace falta sin Steam instalado en este equipo (o para amigos y comprados sin instalar).
	if de_equipo.is_empty() or Config.clave("steam") != "":
		_fila("steam_clave", "Steam sin la app de Steam en este equipo (opcional): %s" % ("activado" if Config.clave("steam") != "" else "pegar tu clave de la Steam Web API…"), "mando")
	_fila("nube", "Nube: %s" % app.nube.descripcion(), "disco")
	if CuentaPlaii.conectada():
		_fila("cuenta", "Cuenta de Plaii: %s · A cierra la sesión" % CuentaPlaii.usuario(), "usuario")
	else:
		_fila("cuenta", "Cuenta de Plaii: entrar (para llevar el perfil a cualquier equipo)…", "usuario")
	_fila("enviar", "Pasar mi perfil a otro equipo (código)…", "mando")
	if Infantil.es_actual():
		var q := Infantil.quedan()
		_fila("infantil", "Perfil infantil · %s · ajustes con el PIN…" % ("sin límite" if q < 0 else "quedan %d min hoy" % ceili(q / 60.0)), "estrella")
		if _desbloqueado:
			_fila("inf_minutos", "Tiempo al día: ◀ %s ▶" % ("sin límite" if Infantil.minutos_dia() == 0 else "%d min" % Infantil.minutos_dia()), "reloj")
			_fila("inf_mas", "Dar 30 minutos más hoy", "reloj")
			_fila("inf_quitar", "Dejar de ser perfil infantil", "volver")
	else:
		_fila("infantil", "Convertir en perfil infantil (tiempo y juegos permitidos)…", "estrella")
	_fila("cambiar", "Cambiar de perfil o crear otro…", "usuario")
	sel = clampi(sel, 0, filas.size() - 1)
	_pintar()


func _fila(id: String, texto: String, icono: String) -> void:
	var p := PanelContainer.new()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(h)
	h.add_child(Tema.icono(icono, 22, Tema.ACENTO))
	var l := Tema.etiqueta(17, Tema.TEXTO, true)
	l.text = texto
	l.mouse_filter = MOUSE_FILTER_IGNORE
	h.add_child(l)
	var i := filas.size()
	Tema.clicable(p, func():
		if sel == i:
			_hacer(id)
		else:
			sel = i
			_pintar())
	_caja.add_child(p)
	filas.append({"id": id, "panel": p})


func _pintar() -> void:
	for i in filas.size():
		filas[i].panel.add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE if i == sel else Color(0, 0, 0, 0), 14, 0, 3 if i == sel else 0, Tema.ACENTO, 10))


func _hacer(id: String) -> void:
	var p: Dictionary = Perfiles.actual
	match id:
		"foto":
			app.elegir_carpeta("Foto de %s" % p.get("nombre", ""), OS.get_system_dir(OS.SYSTEM_DIR_PICTURES),
				VentanaPerfil._foto_elegida.bind(app), "archivo", PackedStringArray(["png", "jpg", "jpeg", "webp"]))
		"foto_juego":
			var s := SelectorImagenJuego.new(app)
			s.elegida.connect(VentanaPerfil._foto_elegida.bind(app))
			app.abrir_modal(s)
		"quitar_foto":
			Perfiles.quitar_foto(p)
			_cambiado()
		"nombre":
			app.escribir("Nombre del perfil", str(p.get("nombre", ""))).aceptado.connect(VentanaPerfil._nombre.bind(app))
		"color":
			_color(1)
		"ra":
			if app.logros.conectado:
				app.logros.cerrar_sesion()
				app.mostrar_estado("RetroAchievements: sesión cerrada.")
				_construir()
			else:
				var m := SesionRA.new(app)
				app.abrir_modal(m)
				m.tree_exited.connect(func(): if is_inside_tree(): _construir())
		"ra_web":
			app.escribir("Clave de la API web de RetroAchievements (retroachievements.org → Ajustes)", "", true).aceptado.connect(
				VentanaPerfil._clave.bind(app, "ra_web"))
		"steam":
			app.escribir("Cuenta de Steam (ID, nombre de la URL o URL del perfil)", Steam.cuenta()).aceptado.connect(
				VentanaPerfil._cuenta_steam.bind(app))
		"steam_clave":
			app.escribir("Clave de la Steam Web API (steamcommunity.com/dev/apikey)", "", true).aceptado.connect(
				VentanaPerfil._clave.bind(app, "steam"))
		"cuenta":
			if CuentaPlaii.conectada():
				app.cuenta.cerrar_sesion()
				app.mostrar_estado("Sesión de la cuenta cerrada en este equipo (tu perfil sigue guardado en ella).")
				_construir()
			else:
				var vc := VentanaCuenta.new(app, "entrar")
				app.abrir_modal(vc)
				vc.tree_exited.connect(func(): if is_inside_tree(): _construir())
		"enviar":
			app.abrir_modal(VentanaCuenta.new(app, "enviar"))
		"nube":
			var v := VentanaNube.new(app)
			app.abrir_modal(v)
			v.tree_exited.connect(func(): if is_inside_tree(): _construir())
		"cambiar":
			if Infantil.es_actual() and not _desbloqueado:
				_pedir_pin(func():
					cerrar()
					app.abrir_modal(SelectorPerfil.new(app)))
				return
			cerrar()
			app.abrir_modal(SelectorPerfil.new(app))
		"infantil":
			if Infantil.es_actual():
				_pedir_pin(func():
					_desbloqueado = true
					_construir())
			else:
				app.escribir("PIN del adulto (para quitarlo o dar más tiempo)", "", true).aceptado.connect(func(pin: String):
					if pin.strip_edges().length() < 4:
						app.mostrar_estado("El PIN tiene que tener al menos 4 caracteres.", true)
						return
					Infantil.activar(pin, 60)
					app.mostrar_estado("%s ya es un perfil infantil: 60 min al día. Desde el perfil de un adulto, Start en un juego → «Permitido para…»." % Perfiles.actual.get("nombre", ""))
					if is_inside_tree():
						_construir())
		"inf_minutos":
			_minutos(15)
		"inf_mas":
			Perfiles.poner(["infantil_uso"], {"fecha": Time.get_date_string_from_system(), "segundos": maxi(Infantil.usados_hoy() - 1800, 0)})
			app.mostrar_estado("30 minutos más para hoy.")
			_construir()
		"inf_quitar":
			Infantil.desactivar()
			_desbloqueado = false
			app.mostrar_estado("Ya no es un perfil infantil.")
			_construir()


func _pedir_pin(al_acertar: Callable) -> void:
	app.escribir("PIN del adulto", "", true).aceptado.connect(func(pin: String):
		if Infantil.pin_ok(pin):
			al_acertar.call()
		else:
			app.mostrar_estado("PIN incorrecto.", true))


const MINUTOS := [0, 15, 30, 45, 60, 90, 120, 180, 240]


func _minutos(paso: int) -> void:
	var i := MINUTOS.find(Infantil.minutos_dia())
	var nuevo: int = MINUTOS[wrapi(i + signi(paso), 0, MINUTOS.size())]
	Perfiles.poner(["infantil", "minutos"], nuevo)
	_construir()


func _color(paso: int) -> void:
	var p: Dictionary = Perfiles.actual
	var i := Perfiles.COLORES.find(str(p.get("color", "")))
	var nuevo: String = Perfiles.COLORES[wrapi(i + paso, 0, Perfiles.COLORES.size())]
	Perfiles.editar(str(p.id), str(p.get("nombre", "")), nuevo)
	Perfiles.actual["color"] = nuevo
	_cambiado()


func _cambiado() -> void:
	app._pintar_avatar()
	_construir()


# Estáticas: el teclado y el selector llaman cuando esta ventana puede estar cerrada.
static func _foto_elegida(ruta: String, p_app: Node) -> void:
	if Perfiles.poner_foto(Perfiles.actual, ruta):
		p_app.mostrar_estado("Foto del perfil cambiada.")
	else:
		p_app.mostrar_estado("No se pudo leer esa imagen.", true)
	p_app._pintar_avatar()
	for m in p_app.modales:
		if m is VentanaPerfil:
			m._construir()


static func _nombre(t: String, p_app: Node) -> void:
	var nuevo := t.strip_edges()
	if nuevo == "":
		return
	Perfiles.editar(str(Perfiles.actual.id), nuevo, str(Perfiles.actual.get("color", Perfiles.COLORES[0])))
	Perfiles.actual["nombre"] = nuevo
	p_app._pintar_avatar()
	for m in p_app.modales:
		if m is VentanaPerfil:
			m._construir()


static func _clave(t: String, p_app: Node, servicio: String) -> void:
	if t.strip_edges() == "":
		return
	Config.poner(["claves", servicio], t.strip_edges())
	Config.guardar()
	p_app.mostrar_estado("Clave guardada en este equipo.")
	if servicio == "steam":
		p_app.steam_cambiado()
		p_app._escanear_tiendas(true)
	else:
		p_app.social_cambiado()
		p_app.logros.actualizar_historial(true)
	for m in p_app.modales:
		if m is VentanaPerfil:
			m._construir()


static func _cuenta_steam(t: String, p_app: Node) -> void:
	Perfiles.poner(["steam", "cuenta"], t.strip_edges())
	p_app.steam_cambiado()
	p_app._escanear_tiendas(true)
	for m in p_app.modales:
		if m is VentanaPerfil:
			m._construir()


func cerrar() -> void:
	app.cerrar_modal(self)
	queue_free()


# ---------- Interfaz de ventana para App ----------

func titulo() -> String:
	return "Mi perfil"


func ayuda() -> Array:
	return [["B", "Cerrar"], ["A", "Aceptar"]]


func ocupado() -> bool:
	return false


func mover(d: Vector2i) -> void:
	if d.y != 0:
		sel = wrapi(sel + d.y, 0, filas.size())
		_pintar()
	elif d.x != 0 and filas[sel].id == "color":
		_color(d.x)
	elif d.x != 0 and filas[sel].id == "inf_minutos":
		_minutos(d.x)


func rueda(paso: int) -> void:
	mover(Vector2i(0, paso))


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		cerrar()
	elif event.is_action_pressed("ui_accept"):
		_hacer(filas[sel].id)
