class_name VentanaBios
extends Control
## Ajustes → BIOS (y Start en un juego de una consola que la necesita): qué BIOS hay y cuáles faltan,
## sin salir de Plaii. «Buscar en este equipo» las encuentra en Descargas, PCSX2, RetroArch… y las
## copia a su sitio; o se elige el archivo a mano con el mando.
## ▲▼ elige · A busca o elige el archivo · X abre la carpeta · B cierra.

var app: Node
var filas: Array = []      # [{id, panel, estado}]
var sel := 0
var _caja: VBoxContainer
var _nota: Label
var _hilo: Thread
var _buscando := false
var _preferido := ""


## preferido: sistema que se quiere destacar (el del juego que no arrancó).
func _init(p_app: Node, preferido := "") -> void:
	app = p_app
	_preferido = preferido
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 20
	var velo := ColorRect.new()
	velo.color = Tema.velo()
	velo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(velo)
	Tema.clicable(velo, cerrar)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(PRESET_FULL_RECT)
	centro.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(centro)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 28, 18, 0, Tema.ACENTO, 22))
	panel.custom_minimum_size = Vector2(640, 0)
	centro.add_child(panel)
	AjusteVentana.aplicar(self, panel)   # nunca se corta por abajo
	_caja = VBoxContainer.new()
	_caja.add_theme_constant_override("separation", 6)
	panel.add_child(_caja)
	var t := Tema.etiqueta(22, Tema.TEXTO, true)
	t.text = "BIOS"
	_caja.add_child(t)
	_nota = Tema.etiqueta(14, Tema.TEXTO_SUAVE)
	_nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_nota.custom_minimum_size = Vector2(600, 0)
	_nota.text = "Son las de tus consolas: Plaii no las descarga. Se guardan en «bios» de tu biblioteca y valen en todos tus dispositivos."
	_caja.add_child(_nota)
	_construir()


func _construir() -> void:
	for f in filas:
		f.panel.queue_free()
	filas.clear()
	_fila("buscar", "Buscar en este equipo", "Descargas, Escritorio, PCSX2, RetroArch, DuckStation, EmuDeck y «Soltar aquí»", "")
	var con_juegos: Array = Config.ids_con_juegos()
	var orden: Array = Bios.sistemas()
	orden.sort_custom(func(a, b):
		var pa := 0 if a == _preferido else (1 if a in con_juegos else 2)
		var pb := 0 if b == _preferido else (1 if b in con_juegos else 2)
		return pa < pb)
	for id in orden:
		var e := Bios.estado(id)
		var texto: String
		match e.estado:
			"bien": texto = "Lista: " + ", ".join(e.archivos)
			"falta": texto = "Falta (sin ella no arranca el núcleo integrado) · A: elegir el archivo"
			_: texto = "Opcional (mejora la compatibilidad) · A: elegir el archivo"
		_fila(id, str(Bios.CONOCIDAS[id].nombre), texto, e.estado)
	if _preferido != "":
		for i in filas.size():
			if filas[i].id == _preferido:
				sel = i
	sel = clampi(sel, 0, filas.size() - 1)
	_pintar()


func _fila(id: String, texto: String, sub: String, estado: String) -> void:
	var p := PanelContainer.new()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(h)
	if id == "buscar":
		h.add_child(Tema.icono("carpeta", 26, Tema.ACENTO))
	else:
		var m := Emblemas.medalla(id, 26)
		m.size_flags_vertical = SIZE_SHRINK_CENTER
		m.custom_minimum_size = Vector2(96, 0)
		h.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(v)
	var l := Tema.etiqueta(17, Tema.TEXTO, true)
	l.text = texto
	v.add_child(l)
	var s := Tema.etiqueta(13, Tema.FAVORITO.darkened(0.2) if estado == "falta" else Tema.TEXTO_SUAVE)
	s.text = sub
	s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	s.custom_minimum_size = Vector2(440, 0)
	v.add_child(s)
	if estado != "":
		var marca := Tema.etiqueta(18, Color("#2fa36b") if estado == "bien" else (Tema.FAVORITO if estado == "falta" else Tema.TEXTO_SUAVE), true)
		marca.text = {"bien": "✓", "falta": "!", "opcional": "·"}[estado]
		h.add_child(marca)
	var i := filas.size()
	Tema.clicable(p, func():
		if sel == i:
			_hacer()
		else:
			sel = i
			_pintar())
	_caja.add_child(p)
	filas.append({"id": id, "panel": p, "estado": estado})


func _pintar() -> void:
	for i in filas.size():
		filas[i].panel.add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE if i == sel else Color(0, 0, 0, 0), 14, 0, 3 if i == sel else 0, Tema.ACENTO, 10))
	app.actualizar_ayuda()


func _hacer() -> void:
	if _buscando:
		return
	var id: String = filas[sel].id
	if id == "buscar":
		_buscar()
		return
	var inicio := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	app.elegir_carpeta("BIOS de %s" % Bios.CONOCIDAS[id].nombre, inicio, VentanaBios._elegida.bind(app, self, id),
		"archivo", PackedStringArray(["bin", "pce", "zip", "rom"]))


static func _elegida(ruta: String, p_app: Node, ventana: Node, id: String) -> void:
	var de := Bios.es_bios_de(ruta)
	if de != "" and de != id:
		p_app.mostrar_estado("«%s» es la BIOS de %s; se pone ahí." % [ruta.get_file(), Bios.CONOCIDAS[de].nombre])
		id = de
	elif de == "" and id != "ps2":
		p_app.mostrar_estado("«%s» no tiene el nombre de una BIOS de %s que Plaii conozca; se copia igualmente." % [ruta.get_file(), Bios.CONOCIDAS[id].nombre])
	var err := Bios.instalar(ruta, id)
	if err == "":
		if de == id or de == "":
			p_app.mostrar_estado("BIOS de %s lista: %s." % [Bios.CONOCIDAS[id].nombre, ruta.get_file()])
	else:
		p_app.mostrar_estado(err, true)
	if is_instance_valid(ventana):
		ventana._construir()


func _buscar() -> void:
	_buscando = true
	_nota.text = "Buscando BIOS en este equipo…"
	var carpetas := Bios.carpetas_habituales()
	_hilo = Thread.new()
	_hilo.start(func(): return Bios.buscar(carpetas))
	while _hilo.is_alive():
		await get_tree().process_frame
		if not is_inside_tree():
			break
	var encontradas: Array = _hilo.wait_to_finish()
	_hilo = null
	_buscando = false
	if not is_instance_valid(self) or not is_inside_tree():
		return
	var puestas: Array = []
	for e in encontradas:
		if Bios.instalar(e.ruta, e.sistema) == "":
			puestas.append("%s (%s)" % [e.ruta.get_file(), Bios.CONOCIDAS[e.sistema].nombre])
	if puestas.is_empty():
		_nota.text = "No se encontró ninguna BIOS nueva en %d carpetas. Elige el archivo a mano en su consola, o déjalo en «Soltar aquí»." % carpetas.size()
	else:
		_nota.text = "Puestas en su sitio: " + ", ".join(puestas) + "."
	_construir()


func cerrar() -> void:
	if _buscando:
		return
	app.cerrar_modal(self)
	queue_free()


# ---------- Interfaz de ventana para App ----------

func titulo() -> String:
	return "BIOS"


func ayuda() -> Array:
	var r := [["B", "Cerrar"]]
	if sel < filas.size() and filas[sel].id != "buscar":
		r.append(["X", "Abrir la carpeta"])
	r.append(["A", "Buscar" if sel < filas.size() and filas[sel].id == "buscar" else "Elegir archivo"])
	return r


func ocupado() -> bool:
	return false


func mover(d: Vector2i) -> void:
	if d.y != 0 and not filas.is_empty():
		sel = wrapi(sel + d.y, 0, filas.size())
		_pintar()


func rueda(paso: int) -> void:
	mover(Vector2i(0, paso))


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		cerrar()
	elif event.is_action_pressed("ui_accept"):
		_hacer()
	elif event.is_action_pressed("accion_x") and filas[sel].id != "buscar":
		OS.shell_open(Integrado.dir_bios(filas[sel].id))
