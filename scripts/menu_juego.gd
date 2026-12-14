class_name MenuJuego
extends Control
## «Opciones del juego» (Start en Juegos): lo que se le puede hacer al juego elegido sin salir de
## la lista: cambiar su nombre (también para buscarle la carátula), elegir otra carátula, volver a
## identificarlo si la primera vez falló, favorito, ocultarlo y qué juegos se muestran.
## ▲▼ elige · A hace · ◀▶ cambia lo que se muestra · B cierra.

var app: Node
var seccion: Node             # SeccionJuegos
var sistema_id: String
var juego: Dictionary         # puede ser {} (lista vacía) o una carpeta de saga
var filas: Array = []         # [{id, texto, panel, etiqueta}]
var sel := 0
var _caja: VBoxContainer
var _modo_carpetas := false   # lista de carpetas de Inicio para meter el juego


func _init(p_app: Node, p_seccion: Node, p_sistema: String, p_juego: Dictionary) -> void:
	app = p_app
	seccion = p_seccion
	sistema_id = p_sistema
	juego = p_juego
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
	panel.set_anchors_preset(PRESET_CENTER_RIGHT)
	panel.custom_minimum_size = Vector2(470, 0)
	panel.position = Vector2(-500, -260)
	add_child(panel)
	AjusteVentana.aplicar(self, panel)   # nunca se corta por abajo
	_caja = VBoxContainer.new()
	_caja.add_theme_constant_override("separation", 6)
	panel.add_child(_caja)
	var t := Tema.etiqueta(20, Tema.TEXTO, true)
	t.text = str(juego.get("nombre", "Juegos")) if not juego.is_empty() else "Juegos"
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t.custom_minimum_size = Vector2(430, 0)
	_caja.add_child(t)
	var sub := Tema.etiqueta(14, Tema.TEXTO_SUAVE)
	if juego.has("nombre_original"):
		sub.text = "Archivo: " + str(juego.get("archivo", ""))
	else:
		sub.text = str(Config.sistemas.get(sistema_id, {}).get("nombre", ""))
	_caja.add_child(sub)
	_construir()


func _es_juego() -> bool:
	return not juego.is_empty() and not juego.has("miembros")


func _construir() -> void:
	for f in filas:
		f.panel.queue_free()
	filas.clear()
	for c in _cabeceras:
		c.queue_free()
	_cabeceras.clear()
	if _modo_carpetas:
		_cabecera("AÑADIR A UNA CARPETA DE INICIO")
		for c in InicioPaginas.carpetas():
			var t: Dictionary = c.tarjeta
			var ya := InicioPaginas.en_carpeta(t, sistema_id, str(juego.get("ruta", "")))
			_fila("carpeta:" + str(t.get("id", "")), "%s (%d)%s" % [str(t.get("nombre", "Carpeta")), t.get("juegos", []).size(), " · ya está" if ya else ""], "juegos")
		_fila("carpeta_nueva", "Carpeta nueva…", "inicio")
		_fila("carpeta_volver", "Volver", "volver")
		sel = clampi(sel, 0, filas.size() - 1)
		_pintar()
		return
	if _es_juego():
		var especial: String = Config.sistemas.get(sistema_id, {}).get("especial", "")
		_fila("jugar", "Instalar" if juego.get("instalado", true) == false else "Jugar", "play")
		if Integrado.puede(sistema_id) and _hay_estados():
			_fila("estado", "Jugar desde un estado guardado…", "reloj")
		_fila("ficha", "Ficha del juego", "lista")
		_fila("favorito", "Quitar de favoritos" if Favoritos.es_favorito(sistema_id, juego.ruta) else "Añadir a favoritos", "estrella")
		_fila("pendiente", "Quitar de «Jugar a continuación»" if Pendientes.esta(sistema_id, juego.ruta) else "Añadir a «Jugar a continuación»", "reloj")
		_fila("anclar", "Ya está en Inicio" if InicioPaginas.esta(_tarjeta_inicio()) else "Anclar a Inicio", "inicio")
		_fila("carpeta", "Añadir a una carpeta de Inicio…", "juegos")
		_fila("nombre", "Cambiar nombre…", "lista")
		_fila("caratula", "Elegir otra carátula…", "galeria")
		if especial in ["", "windows"]:
			_fila("identificar", "Volver a identificar (carátula y datos)", "volver")
		_fila("ocultar", "Mostrar en la biblioteca" if AjustesJuego.oculto(sistema_id, juego) else "Ocultar este juego", "ajustes")
		if not Infantil.es_actual():
			for pi in Infantil.perfiles_infantiles():
				_fila("permitir:" + pi.id, "Permitido para %s: %s" % [pi.nombre, "sí" if Infantil.permitido_en(pi.id, sistema_id, juego.ruta) else "no"], "usuario")
		if sistema_id in ["windows", "gog"]:
			_fila("mando_pc", "Mando como teclado y ratón: %s" % ("sí" if MandoPC.usar_en(sistema_id, juego) else "no"), "mando")
		if Bios.CONOCIDAS.has(sistema_id):
			var e := Bios.estado(sistema_id)
			_fila("bios", "BIOS de %s%s" % [Bios.CONOCIDAS[sistema_id].nombre, " (falta)" if e.estado == "falta" else ""], "disco")
	elif juego.has("miembros"):
		_fila("abrir", "Abrir la saga «%s»" % juego.get("saga", ""), "juegos")
	if seccion.has_method("filtro"):   # desde Inicio no hay filtro
		_fila("filtro", "Mostrar: ◀ %s ▶" % SeccionJuegos.nombre_filtro(seccion.filtro()), "lista")
		# Menú rápido: lo de esta consola, a un botón (antes repartido por Ajustes y la ficha).
		_cabecera("ESTA CONSOLA · " + str(Config.sistemas.get(sistema_id, {}).get("nombre", sistema_id)).to_upper())
		_fila("vista", "Vista: ◀ %s ▶" % SeccionJuegos.NOMBRES_VISTA[seccion.vista()], "juegos")
		_fila("arte_consola", "Bajar el arte que falta de esta consola", "descargas")
		_fila("arte_todas", "Bajar el arte que falta de todas", "descargas")
		_fila("reescanear", "Volver a buscar juegos", "volver")
		_fila("buscar", "Buscar en la biblioteca", "lista")
		if Integrado.nombre_nucleo(sistema_id) != "" and Integrado.ruta_nucleo(sistema_id) != "":
			_fila("opciones_emu", "Opciones del emulador de esta consola", "ajustes")
	if app.sonidos.reproduciendo():
		_cabecera("MÚSICA · " + str(app.sonidos.cola_info.get("nombre", "")).to_upper())
		_fila("mus_pausa", "Seguir" if app.sonidos.pausado else "Pausa", "play")
		_fila("mus_siguiente", "Siguiente canción", "play")
		_fila("mus_anterior", "Canción anterior", "volver")
		_fila("mus_abrir", "Abrir Música", "app_musica")
	sel = clampi(sel, 0, filas.size() - 1)
	_pintar()


var _cabeceras: Array = []


func _cabecera(texto: String) -> void:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 10)
	m.add_theme_constant_override("margin_left", 8)
	var l := Tema.etiqueta(12, Tema.TEXTO_SUAVE, true)
	l.text = texto
	m.add_child(l)
	_caja.add_child(m)
	_cabeceras.append(m)


func _tarjeta_inicio() -> Dictionary:
	return {"tipo": "juego", "sistema": sistema_id, "ruta": str(juego.get("ruta", "")), "nombre": str(juego.get("nombre", ""))}


func _hay_estados() -> bool:
	for r in ["auto", "1", "2", "3", "4"]:
		if Integrado.info_ranura(sistema_id, juego, r).existe:
			return true
	return false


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
	if id.begins_with("carpeta"):
		_hacer_carpeta(id)
		return
	if id.begins_with("mus_"):
		match id:
			"mus_pausa": app.sonidos.alternar_pausa()
			"mus_siguiente": app.sonidos.siguiente()
			"mus_anterior": app.sonidos.anterior()
			"mus_abrir":
				cerrar()
				app.abrir_musica()
				return
		_construir()
		return
	if id.begins_with("permitir:"):
		Infantil.alternar_permitido(id.get_slice(":", 1), sistema_id, juego.ruta)
		_construir()
		return
	match id:
		"jugar":
			cerrar()
			app.jugar(sistema_id, juego)
		"abrir":
			cerrar()
			seccion.entrada(_accion("ui_accept"))
		"estado":
			cerrar()
			app.abrir_modal(SelectorEstado.new(app, sistema_id, juego))
		"ficha":
			cerrar()
			app.abrir_ficha(sistema_id, juego)
		"favorito":
			var ahora := Favoritos.alternar(sistema_id, juego.ruta)
			app.favoritos_cambiados.emit()
			app.mostrar_estado("%s %s favoritos." % [juego.nombre, "añadido a" if ahora else "quitado de"])
			if not seccion.has_method("filtro") or seccion.filtro() == "favoritos":
				_refrescar(seccion)
			_construir()
		"nombre":
			# El menú se cierra ya; lo que haga falta al aceptar va en una función estática (si fuera
			# una lambda de este menú, al liberarse el menú no se llamaría y el nombre no cambiaba).
			app.escribir("Nombre del juego", str(juego.nombre)).aceptado.connect(
				MenuJuego._renombrar.bind(app, seccion, sistema_id, juego))
			cerrar()
		"caratula":
			cerrar()
			app.abrir_modal(SelectorCaratula.new(app, sistema_id, juego))
		"identificar":
			app.medios.reidentificar(sistema_id, juego)
			app.mostrar_estado("Buscando otra vez la carátula y los datos de %s (si sigue mal: «Cambiar nombre…»)." % juego.nombre)
			cerrar()
		"ocultar":
			var oculto := not AjustesJuego.oculto(sistema_id, juego)
			AjustesJuego.poner(sistema_id, juego, "oculto", oculto)
			app.mostrar_estado(("%s oculto. Se ven en «Mostrar: Ocultos»." if oculto else "%s vuelve a la biblioteca.") % juego.nombre)
			cerrar()
			_refrescar(seccion)
		"filtro":
			_filtro(1)
		"anclar":
			var n := InicioPaginas.anclar(_tarjeta_inicio())
			app.mostrar_estado(("%s anclado en la página %d de Inicio (LT/RT en Inicio)." % [juego.nombre, n + 1]) if n > 0 else "Ya estaba en Inicio (o no queda sitio).")
			_construir()
		"pendiente":
			var queda := Pendientes.alternar(sistema_id, juego)
			app.mostrar_estado("%s %s «Jugar a continuación»." % [juego.nombre, "apuntado en" if queda else "quitado de"])
			if app.secciones[app.INICIO].has_method("refrescar"):
				app.secciones[app.INICIO].refrescar()
			_construir()
		"mando_pc":
			AjustesJuego.poner(sistema_id, juego, "mando_pc", "no" if MandoPC.usar_en(sistema_id, juego) else "si")
			_construir()
		"bios":
			cerrar()
			app.abrir_modal(VentanaBios.new(app, sistema_id))
		"vista":
			_vista(1)
		"arte_consola", "arte_todas":
			var n: int = seccion.bajar_arte_que_falta(id == "arte_todas")
			app.mostrar_estado("Buscando el arte que falta de %d juegos (en segundo plano; Descargas enseña cómo va)." % n)
			cerrar()
		"reescanear":
			cerrar()
			seccion._reescanear()
			app.mostrar_estado("Buscando juegos en %s…" % str(Config.sistemas.get(sistema_id, {}).get("nombre", sistema_id)))
		"buscar":
			cerrar()
			app.abrir_busqueda()
		"opciones_emu":
			cerrar()
			var v := VentanaOpcionesEmulador.new(app)
			v.sel_consola = maxi(v.consolas.find(sistema_id), 0)
			v._cargar_consola()
			app.abrir_modal(v)


func _hacer_carpeta(id: String) -> void:
	var j := InicioPaginas.juego_de(sistema_id, juego)
	match id:
		"carpeta":
			_modo_carpetas = true
			sel = 0
			_construir()
		"carpeta_volver":
			_modo_carpetas = false
			sel = 0
			_construir()
		"carpeta_nueva":
			var tec: TecladoPantalla = app.escribir("Nombre de la carpeta", "")
			tec.aceptado.connect(func(texto: String):
				var nombre := texto.strip_edges()
				if nombre == "":
					return
				if InicioPaginas.nueva_carpeta(nombre, [j]) != "":
					app.mostrar_estado("Carpeta «%s» creada en Inicio con %s." % [nombre, juego.get("nombre", "")])
				else:
					app.mostrar_estado("No queda sitio en Inicio para otra carpeta.", true)
				_refrescar_inicio()
				cerrar())
		_:
			var cid := id.get_slice(":", 1)
			InicioPaginas.anadir_a_carpeta(cid, j)
			app.mostrar_estado("%s está en la carpeta." % str(juego.get("nombre", "")))
			_refrescar_inicio()
			cerrar()


func _refrescar_inicio() -> void:
	var si: Node = app.secciones[app.INICIO]
	if si.has_method("refrescar"):
		si.refrescar()
	# La página de Inicio guarda sus tarjetas en memoria: que relea el archivo (si no, lo pisaría).
	if "vista_pagina" in si and si.vista_pagina != null:
		si.vista_pagina.mostrar(si.vista_pagina.indice)


static func _renombrar(t: String, p_app: Node, p_seccion: Node, s: String, j: Dictionary) -> void:
	var nuevo := t.strip_edges()
	var original := str(j.get("nombre_original", j.nombre))
	AjustesJuego.poner(s, j, "nombre", "" if nuevo == original else nuevo)
	# Con el nombre bueno se busca otra vez la carátula (y los datos).
	var con_nombre: Dictionary = j.duplicate()
	con_nombre["nombre"] = nuevo if nuevo != "" else original
	p_app.medios.reidentificar(s, con_nombre)
	if is_instance_valid(p_seccion):
		_refrescar(p_seccion)
	if p_app.secciones[p_app.INICIO].has_method("refrescar"):
		p_app.secciones[p_app.INICIO].refrescar()
	p_app.mostrar_estado("Ahora se llama «%s»; buscando su carátula…" % con_nombre.nombre)


func _vista(paso: int) -> void:
	var lista: Array = SeccionJuegos.VISTAS
	var nueva: String = lista[wrapi(lista.find(seccion.vista()) + paso, 0, lista.size())]
	Config.poner(["interfaz", "vista_juegos"], nueva)
	Config.guardar()
	seccion._construir_juegos()
	_construir()


func _filtro(paso: int) -> void:
	var lista: Array = seccion.filtros_disponibles()
	var nuevo: String = lista[wrapi(lista.find(seccion.filtro()) + paso, 0, lista.size())]
	Config.poner(["interfaz", "filtro_juegos"], nuevo)
	Config.guardar()
	seccion._refiltrar()
	_construir()


## Juegos se refiltra; Inicio se vuelve a montar.
static func _refrescar(p_seccion: Node) -> void:
	if p_seccion.has_method("_refiltrar"):
		p_seccion._refiltrar()
	elif p_seccion.has_method("refrescar"):
		p_seccion.refrescar()


static func _accion(a: String) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = true
	return e


func cerrar() -> void:
	app.cerrar_modal(self)
	queue_free()


# ---------- Interfaz de ventana para App ----------

func titulo() -> String:
	return "Menú rápido" if seccion.has_method("filtro") else "Opciones del juego"


func ayuda() -> Array:
	return [["B", "Cerrar"], ["A", "Aceptar"]]


func ocupado() -> bool:
	return false


func mover(d: Vector2i) -> void:
	if d.y != 0:
		sel = wrapi(sel + d.y, 0, filas.size())
		_pintar()
	elif d.x != 0 and filas[sel].id == "filtro":
		_filtro(d.x)
	elif d.x != 0 and filas[sel].id == "vista":
		_vista(d.x)


func rueda(paso: int) -> void:
	mover(Vector2i(0, paso))


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("filtro"):
		cerrar()
	elif event.is_action_pressed("ui_accept"):
		_hacer(filas[sel].id)
