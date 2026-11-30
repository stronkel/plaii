class_name VentanaNube
extends Control
## Ajustes → Nube del perfil: conectar Google Drive, Dropbox o una carpeta sincronizada, elegir qué
## perfil de la nube es este (en un dispositivo nuevo), sincronizar ahora y desconectar.

var app: Node
var nube: Nube
var seleccion := 0
var acciones: Array = []       # [{texto, accion, dato?}]
var _caja: VBoxContainer
var _titulo: Label
var _info: Label
var _qr: TextureRect
var _filas: Array = []
var _esperando := false


func _init(p_app: Node) -> void:
	app = p_app
	nube = app.nube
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
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 28, 18))
	centro.add_child(panel)
	var margen := MarginContainer.new()
	for lado in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 26)
	panel.add_child(margen)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 620
	col.add_theme_constant_override("separation", 12)
	margen.add_child(col)
	_titulo = Tema.etiqueta(24, Tema.TEXTO, true)
	col.add_child(_titulo)
	_info = Tema.etiqueta(16, Tema.TEXTO_SUAVE, true)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_info)
	_qr = TextureRect.new()
	_qr.custom_minimum_size = Vector2(200, 200)
	_qr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_qr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_qr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_qr.size_flags_horizontal = SIZE_SHRINK_CENTER
	_qr.visible = false
	col.add_child(_qr)
	_caja = VBoxContainer.new()
	_caja.add_theme_constant_override("separation", 8)
	col.add_child(_caja)
	nube.estado.connect(_al_estado)
	nube.codigo_google.connect(_al_codigo)


func _ready() -> void:
	_menu_principal()


func _menu_principal() -> void:
	if _qr:
		_qr.visible = false
	_titulo.text = "Nube de %s" % Perfiles.actual.get("nombre", "")
	acciones = []
	var pend := CuentaPlaii.nube_pendiente()
	if Nube.proveedor() == "" and not pend.is_empty():
		_info.text = "Tus partidas están en %s%s. Conéctala aquí una vez y se bajan solas." % [Nube.NOMBRES.get(str(pend.proveedor), ""),
			(" · " + str(pend.cuenta)) if str(pend.get("cuenta", "")) != "" else ""]
		var p0 := str(pend.proveedor)
		acciones.append({"texto": "Conectar %s" % Nube.NOMBRES.get(p0, p0) + ("" if nube.tiene_claves(p0) else " (faltan sus claves en nube.json)"), "accion": p0, "activo": nube.tiene_claves(p0)})
		acciones.append({"texto": "Usar otra nube", "accion": "olvidar_pendiente", "activo": true})
	if Nube.proveedor() == "":
		# Lo más sencillo, sin claves: las carpetas que ya sincroniza el sistema.
		for c in Nube.carpetas_sincronizadas():
			acciones.append({"texto": "%s · %s" % [c.nombre, c.ruta], "accion": "carpeta_lista", "dato": c.ruta, "activo": true})
	if not pend.is_empty() and Nube.proveedor() == "":
		pass
	elif Nube.proveedor() == "":
		_info.text = "Guarda en tu nube los datos de este perfil y sus partidas y estados. Lo más sencillo, sin claves: una carpeta que ya sincronice el sistema (la app de escritorio de Google Drive, OneDrive, Dropbox) o una carpeta del NAS. Plaii crea dentro «Plaii/» y, en otro equipo con tu cuenta, la encuentra solo."
		acciones.append({"texto": "Otra carpeta (NAS, disco, …)", "accion": "carpeta", "activo": true})
		for p in ["google", "dropbox"]:
			if nube.tiene_claves(p):
				acciones.append({"texto": Nube.NOMBRES[p] + " (por internet, sin app de escritorio)", "accion": p, "activo": true})
	else:
		_info.text = "Conectada: %s.\nCarpeta en la nube: Plaii/%s" % [nube.descripcion(), nube._remoto()]
		acciones = [
			{"texto": "Sincronizar ahora", "accion": "sincronizar", "activo": true},
			{"texto": "Elegir qué perfil de la nube es este", "accion": "elegir", "activo": true},
			{"texto": "Desconectar la nube", "accion": "desconectar", "activo": true},
		]
	acciones.append({"texto": "Cerrar", "accion": "cerrar", "activo": true})
	seleccion = 0
	_pintar()


func _pintar() -> void:
	for f in _filas:
		f.queue_free()
	_filas.clear()
	for i in acciones.size():
		var a: Dictionary = acciones[i]
		var fila := PanelContainer.new()
		fila.custom_minimum_size.y = 52
		var s := Tema.caja(Tema.SUPERFICIE if i == seleccion else Color(Tema.SUPERFICIE, 0.6), 14, 6 if i == seleccion else 0)
		s.content_margin_left = 16
		if i == seleccion:
			s.border_color = Tema.ACENTO
			s.set_border_width_all(3)
		fila.add_theme_stylebox_override("panel", s)
		var l := Tema.etiqueta(19, Tema.TEXTO if a.get("activo", true) else Tema.TEXTO_SUAVE, true)
		l.text = a.texto
		fila.add_child(l)
		Tema.clicable(fila, func(): _clic(i))
		_caja.add_child(fila)
		_filas.append(fila)
	app.actualizar_ayuda()


func titulo() -> String:
	return "Nube"


func ayuda() -> Array:
	return [["B", "Cerrar"], ["A", "Elegir"]] if not _esperando else [["B", "Cancelar"]]


func ocupado() -> bool:
	return false


func rueda(paso: int) -> void:
	mover(Vector2i(0, paso))


func mover(d: Vector2i) -> void:
	if _esperando or acciones.is_empty():
		return
	seleccion = clampi(seleccion + d.y, 0, acciones.size() - 1)
	_pintar()


func _clic(i: int) -> void:
	if i == seleccion:
		_elegir()
	else:
		seleccion = i
		_pintar()


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		cerrar()
	elif event.is_action_pressed("ui_accept") and not _esperando:
		_elegir()


func _elegir() -> void:
	if seleccion >= acciones.size() or not acciones[seleccion].get("activo", true):
		return
	var a: Dictionary = acciones[seleccion]
	match a.accion:
		"google":
			_esperar("Conectando con Google…")
			if await nube.conectar_google():
				await _tras_conectar()
			else:
				_menu_principal()
		"dropbox":
			_esperar("Esperando a Dropbox en el navegador…")
			if await nube.conectar_dropbox():
				await _tras_conectar()
			else:
				_menu_principal()
		"carpeta_lista":
			nube.conectar_carpeta(str(a.dato))
			_tras_conectar()
		"olvidar_pendiente":
			Perfiles.poner(["nube_pendiente"], null)
			_menu_principal()
		"carpeta":
			var inicial := str(CuentaPlaii.nube_pendiente().get("carpeta", ""))
			app.elegir_carpeta("Carpeta sincronizada (OneDrive, Drive para escritorio, iCloud…)", inicial if DirAccess.dir_exists_absolute(inicial) else "", func(r: String):
				nube.conectar_carpeta(r)
				_tras_conectar())
		"sincronizar":
			_esperar("Sincronizando…")
			await app.sincronizar_nube()
			_menu_principal()
		"elegir":
			await _elegir_remoto()
		"remoto":
			Perfiles.poner(["nube", "remoto"], a.dato)
			_esperar("Trayendo el perfil…")
			await app.sincronizar_nube()
			_menu_principal()
		"desconectar":
			nube.desconectar()
			_menu_principal()
		"cerrar":
			cerrar()


func _esperar(texto: String) -> void:
	_esperando = true
	_info.text = texto
	acciones = []
	_pintar()


## Tras conectar: si en la nube ya hay perfiles, se elige cuál es este; si no, se sube.
func _tras_conectar() -> void:
	_esperando = false
	# Venía de la cuenta de Plaii: ya se sabe qué perfil de la nube es.
	var pend := CuentaPlaii.nube_pendiente()
	if not pend.is_empty():
		Perfiles.poner(["nube", "remoto"], str(pend.get("remoto", Perfiles.actual.get("id"))))
		Perfiles.poner(["nube_pendiente"], null)
		_esperar("Bajando tus partidas…")
		await app.sincronizar_nube()
		_esperando = false
		app.subir_cuenta()
		_menu_principal()
		return
	var remotos: Array = await nube.perfiles_remotos()
	if remotos.is_empty():
		_esperar("Subiendo este perfil a la nube…")
		await app.sincronizar_nube()
		_esperando = false
		_menu_principal()
	else:
		await _elegir_remoto(remotos)


func _elegir_remoto(remotos: Array = []) -> void:
	if remotos.is_empty():
		_esperar("Buscando perfiles en la nube…")
		remotos = await nube.perfiles_remotos()
	_esperando = false
	_titulo.text = "¿Qué perfil de la nube es este?"
	_info.text = "Al elegir uno, este dispositivo se trae sus datos y partidas."
	acciones = []
	for r in remotos:
		acciones.append({"texto": "%s  (%s)" % [r.nombre, r.id], "accion": "remoto", "dato": r.id, "activo": true})
	acciones.append({"texto": "Ninguno: subir este perfil como nuevo", "accion": "remoto", "dato": Perfiles.actual.get("id"), "activo": true})
	seleccion = 0
	_pintar()


func _al_estado(texto: String) -> void:
	if is_inside_tree():
		_info.text = texto


func _al_codigo(codigo: String, url: String) -> void:
	_titulo.text = "Conectar Google Drive"
	_info.text = "Escanea con el móvil (o abre %s) y escribe este código:\n\n%s\n\nPlaii seguirá solo cuando aceptes." % [url, codigo]
	_qr.texture = Qr.textura(url, 6, 2)
	_qr.visible = _qr.texture != null
	_info.add_theme_font_size_override("font_size", 22)


func cerrar() -> void:
	if nube.estado.is_connected(_al_estado):
		nube.estado.disconnect(_al_estado)
		nube.codigo_google.disconnect(_al_codigo)
	app.cerrar_modal(self)
	queue_free()
