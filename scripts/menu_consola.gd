class_name MenuConsola
extends Control
## Start en el selector de consolas: cambiar el icono y el marco de esa consola entre las
## alternativas que da iiDB (◀▶ o A), volver al dibujo propio de Plaii, apagar los marcos y abrir la
## carpeta para poner los tuyos (mandan sobre todo: temas/sistemas/<id>.png y temas/marcos/<id>.png).

var app: Node
var id := ""
var filas: Array = []
var sel := 0
var _caja: VBoxContainer
var _vista: Control
var _ocupado := false


func _init(p_app: Node, p_id: String) -> void:
	app = p_app
	id = p_id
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
	panel.custom_minimum_size = Vector2(680, 0)
	centro.add_child(panel)
	AjusteVentana.aplicar(self, panel)   # nunca se corta por abajo
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	panel.add_child(h)
	_vista = Control.new()
	_vista.custom_minimum_size = Vector2(190, 190)
	h.add_child(_vista)
	_caja = VBoxContainer.new()
	_caja.size_flags_horizontal = SIZE_EXPAND_FILL
	_caja.add_theme_constant_override("separation", 6)
	h.add_child(_caja)
	_construir()


func _construir() -> void:
	for c in _caja.get_children():
		c.queue_free()
	filas.clear()
	for c in _vista.get_children():
		c.queue_free()
	var muestra := Control.new()
	muestra.custom_minimum_size = Vector2(190, 190)
	Emblemas.llenar(muestra, id, 190)
	_vista.add_child(muestra)
	var t := Tema.etiqueta(22, Tema.TEXTO, true)
	t.text = str(Config.sistemas.get(id, {}).get("nombre", id))
	_caja.add_child(t)
	var ii := ArtePlataforma.info(id, "icono")
	var im := ArtePlataforma.info(id, "marco")
	var inc_i := Emblemas.incluida("sistemas", id) != null and not ArtePlataforma.elegido_a_mano(id, "icono")
	var inc_m := Emblemas.incluida("marcos", id) != null and not ArtePlataforma.elegido_a_mano(id, "marco")
	_fila("icono", "Icono: %s  ◀ ▶" % ("el de Plaii · %d más en iiDB" % int(ii.total) if inc_i else _texto(ii, "dibujo de Plaii")))
	_fila("marco", "Marco: %s  ◀ ▶" % ("el de Plaii · %d más en iiDB" % int(im.total) if inc_m else _texto(im, "ninguno")))
	var marcos_si := str(Config.obtener(["interfaz", "marcos"], "si")) == "si"
	_fila("marcos", "Marcos en las carátulas: %s" % ("sí" if marcos_si else "no"))
	_fila("anclar", "Ya está en Inicio" if InicioPaginas.esta({"tipo": "consola", "sistema": id}) else "Anclar a Inicio")
	_fila("importar", "Importar un paquete de iconos y marcos (.zip o carpeta)…")
	_fila("carpeta", "Poner mis propias imágenes (abre la carpeta)")
	var nota := Tema.etiqueta(13, Tema.TEXTO_SUAVE)
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nota.text = "Las alternativas son las que tiene iiDB, hechas por la comunidad (cada consola puede ser de un autor distinto). Plaii elige por defecto el autor que más consolas cubre, para que casen. Tus imágenes mandan: sistemas/%s.png (icono) y marcos/%s.png (marco, PNG cuadrado transparente)." % [id, id]
	_caja.add_child(nota)
	sel = clampi(sel, 0, filas.size() - 1)
	_pintar()


func _texto(info: Dictionary, nada: String) -> String:
	if int(info.total) == 0:
		return "%s (iiDB no tiene alternativas)" % nada
	if int(info.indice) < 0:
		return "%s · %d en iiDB" % [nada, int(info.total)]
	return "%d de %d%s" % [int(info.indice) + 1, int(info.total), (" · " + str(info.autor)) if str(info.autor) != "" else ""]


func _fila(fid: String, texto: String) -> void:
	var p := PanelContainer.new()
	var l := Tema.etiqueta(17, Tema.TEXTO, true)
	l.text = texto
	l.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(l)
	var i := filas.size()
	Tema.clicable(p, func():
		sel = i
		_hacer(1))
	_caja.add_child(p)
	filas.append({"id": fid, "panel": p})


func _pintar() -> void:
	for i in filas.size():
		filas[i].panel.add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE if i == sel else Color(0, 0, 0, 0), 14, 0, 3 if i == sel else 0, Tema.ACENTO, 10))


func _hacer(paso: int) -> void:
	if _ocupado:
		return
	match filas[sel].id:
		"icono", "marco":
			if app.arte_plataforma == null:
				return
			_ocupado = true
			app.mostrar_estado("Cambiando…")
			var m: String = await app.arte_plataforma.cambiar(id, filas[sel].id, paso - 1 if paso < 0 else 0)
			_ocupado = false
			app.mostrar_estado(m)
			if is_inside_tree():
				_construir()
		"marcos":
			var si := str(Config.obtener(["interfaz", "marcos"], "si")) == "si"
			Config.poner(["interfaz", "marcos"], "no" if si else "si")
			Config.guardar()
			Emblemas.olvidar()
			app.arte_plataforma.listo.emit()
			_construir()
		"anclar":
			var n := InicioPaginas.anclar({"tipo": "consola", "sistema": id})
			app.mostrar_estado(("Anclada en la página %d de Inicio." % (n + 1)) if n > 0 else "Ya estaba en Inicio (o no queda sitio).")
			_construir()
		"importar":
			app.elegir_carpeta("Paquete de iconos y marcos (.zip o carpeta)", OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS), func(r: String):
				var res := PaqueteArte.importar(r)
				if res.has("error"):
					app.mostrar_estado(str(res.error), true)
					return
				app.mostrar_estado("Paquete puesto en %d consolas%s." % [res.puestos.size(), (" · faltan: " + ", ".join(res.faltan)) if not res.faltan.is_empty() else ""])
				if app.arte_plataforma:
					app.arte_plataforma.listo.emit()
				if is_inside_tree():
					_construir(), "archivo", PackedStringArray(["zip"]))
		"carpeta":
			var bib := str(Config.obtener(["rutas", "biblioteca"], ""))
			var d := bib.path_join("temas") if bib != "" else ProjectSettings.globalize_path("user://temas")
			DirAccess.make_dir_recursive_absolute(d.path_join("sistemas"))
			DirAccess.make_dir_recursive_absolute(d.path_join("marcos"))
			OS.shell_open(d)


func cerrar() -> void:
	app.cerrar_modal(self)
	queue_free()


func titulo() -> String:
	return "Icono y marco"


func ayuda() -> Array:
	return [["B", "Cerrar"], ["A", "Cambiar"]]


func ocupado() -> bool:
	return false


func mover(d: Vector2i) -> void:
	if d.y != 0:
		sel = wrapi(sel + d.y, 0, filas.size())
		_pintar()
	elif d.x != 0 and filas[sel].id in ["icono", "marco"]:
		_hacer(d.x)


func rueda(paso: int) -> void:
	mover(Vector2i(0, paso))


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("filtro"):
		cerrar()
	elif event.is_action_pressed("ui_accept"):
		_hacer(1)
