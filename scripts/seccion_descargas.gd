class_name SeccionDescargas
extends Seccion
## Centro de descargas: todo lo que se instala en Plaii, en un sitio. Pestañas con LT/RT:
##   Emuladores · Paquetes de consola · Sonidos · Actualizaciones.
## Abajo, lo que se está descargando ahora (carátulas, núcleos). Todo se pausa al jugar.
## Los paquetes de consola llegan de un zip o carpeta, o de un repositorio (un index.json con
## {paquetes: [{nombre, autor, licencia, url, tamano}]}), siempre con su autor y su licencia.

const PESTANAS := ["emuladores", "paquetes", "sonidos", "actualizaciones"]
const NOMBRES := {"emuladores": "Emuladores", "paquetes": "Paquetes de consola", "sonidos": "Sonidos y música", "actualizaciones": "Actualizaciones"}
const REPO_RELEASES := "https://api.github.com/repos/stronkel/plaii/releases/latest"

var pestana := "emuladores"
var sel := 0
var filas: Array = []         # [{texto, sub, accion, dato, estado}]
var _chips: HBoxContainer
var _scroll: ScrollContainer
var _caja: VBoxContainer
var _paneles: Array = []
var _curso: Label
var _remotos: Array = []      # paquetes de los repositorios
var _actualizacion := ""      # texto del resultado de «Comprobar»
var _ocupado_http := false


func _init(p_app: Node) -> void:
	super(p_app)
	var col := VBoxContainer.new()
	col.set_anchors_preset(PRESET_FULL_RECT)
	col.offset_left = 40
	col.offset_right = -40
	col.offset_top = 6
	col.offset_bottom = -10
	col.add_theme_constant_override("separation", 12)
	add_child(col)
	_chips = HBoxContainer.new()
	_chips.add_theme_constant_override("separation", 10)
	col.add_child(_chips)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	_caja = VBoxContainer.new()
	_caja.size_flags_horizontal = SIZE_EXPAND_FILL
	_caja.add_theme_constant_override("separation", 8)
	_scroll.add_child(_caja)
	var pie := PanelContainer.new()
	pie.add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE, 18, 4, 0, Tema.ACENTO, 12))
	col.add_child(pie)
	_curso = Tema.etiqueta(15, Tema.TEXTO_SUAVE, true)
	_curso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_curso.custom_minimum_size.x = 400
	pie.add_child(_curso)
	var t := Timer.new()
	t.wait_time = 1.0
	t.autostart = true
	t.timeout.connect(_pintar_curso)
	add_child(t)


func _ready() -> void:
	app.nucleos_3d.progreso.connect(func(_t): _pintar_curso())
	app.nucleos_3d.terminado.connect(func(_ok, _t):
		if is_visible_in_tree():
			_pintar())


func al_mostrar() -> void:
	_pintar()
	if pestana == "paquetes" and _remotos.is_empty():
		_leer_repositorios()


func titulo() -> String:
	return "Centro de descargas"


func ayuda() -> Array:
	var a := ["A", "Elegir"]
	if sel < filas.size():
		a = ["A", str(filas[sel].get("verbo", "Elegir"))]
	var r: Array = [["B", "Inicio"], ["LT/RT", "Pestaña"]]
	if pestana == "paquetes":
		r.append(["Y", "Añadir repositorio"])
	r.append(a)
	return r


# ---------- Pintado ----------

func _pintar() -> void:
	for c in _chips.get_children():
		_chips.remove_child(c)
		c.queue_free()
	for p in PESTANAS:
		var chip := PanelContainer.new()
		var activa: bool = p == pestana
		chip.add_theme_stylebox_override("panel", Tema.pildora(Color("#3a6fd8") if activa else Tema.SUPERFICIE, 18, 9))
		var l := Tema.etiqueta(16, Color.WHITE if activa else Tema.TEXTO, true)
		l.text = NOMBRES[p]
		chip.add_child(l)
		var k: String = p
		Tema.clicable(chip, func(): _ir(k))
		_chips.add_child(chip)
	filas.clear()
	match pestana:
		"emuladores": _filas_emuladores()
		"paquetes": _filas_paquetes()
		"sonidos": _filas_sonidos()
		"actualizaciones": _filas_actualizaciones()
	for c in _caja.get_children():
		_caja.remove_child(c)
		c.queue_free()
	_paneles.clear()
	for i in filas.size():
		var f: Dictionary = filas[i]
		var p := PanelContainer.new()
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		h.mouse_filter = MOUSE_FILTER_IGNORE
		p.add_child(h)
		h.add_child(Tema.icono(str(f.get("icono", "descargas")), 30, Tema.TEXTO))
		var v := VBoxContainer.new()
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 0)
		v.mouse_filter = MOUSE_FILTER_IGNORE
		h.add_child(v)
		var t := Tema.etiqueta(18, Tema.TEXTO, true)
		t.text = str(f.texto)
		v.add_child(t)
		if str(f.get("sub", "")) != "":
			var s := Tema.etiqueta(14, Tema.TEXTO_SUAVE)
			s.text = str(f.sub)
			s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			s.custom_minimum_size.x = 400
			v.add_child(s)
		if str(f.get("estado", "")) != "":
			var e := PanelContainer.new()
			var ok: bool = f.get("ok", false)
			e.add_theme_stylebox_override("panel", Tema.pildora(Color("#e6f6ee") if ok else Color("#eef1f8"), 12, 5))
			var el := Tema.etiqueta(14, Color("#1b7a4e") if ok else Tema.TEXTO, true)
			el.text = str(f.estado)
			e.add_child(el)
			e.size_flags_vertical = SIZE_SHRINK_CENTER
			h.add_child(e)
		var k := i
		Tema.clicable(p, func():
			if sel == k:
				_hacer()
			else:
				sel = k
				_marcar())
		_caja.add_child(p)
		_paneles.append(p)
	sel = clampi(sel, 0, maxi(filas.size() - 1, 0))
	_marcar()
	_pintar_curso()


func _marcar() -> void:
	for i in _paneles.size():
		var activo := i == sel
		var s := Tema.caja(Tema.SUPERFICIE, 18, 6 if activo else 2)
		s.set_content_margin_all(14)
		if activo:
			s.border_color = Color("#3a6fd8")
			s.set_border_width_all(3)
		_paneles[i].add_theme_stylebox_override("panel", s)
	_asegurar_visible.call_deferred()
	app.actualizar_ayuda()


func _pintar_curso() -> void:
	if _curso == null or not is_visible_in_tree():
		return
	var partes: Array = []
	var cola: int = app.medios._cola.size() + app.medios._descargando
	if cola > 0:
		partes.append("Carátulas y fondos: %d %s" % [cola, "juego pendiente" if cola == 1 else "juegos pendientes"])
	if app.nucleos_3d.has_method("ocupado") and app.nucleos_3d.ocupado():
		partes.append("Emulador descargándose…")
	if partes.is_empty():
		_curso.text = "Nada descargándose ahora. Lo que se descarga se pausa solo mientras juegas y sigue al volver."
	else:
		_curso.text = "Descargando · " + " · ".join(partes) + (" (en pausa: estás jugando)" if app.medios.en_pausa else "")


# ---------- Pestañas ----------

func _filas_emuladores() -> void:
	var faltan := Nucleos3D.pendientes().size()
	filas.append({"texto": "Descargar todos los que faltan", "sub": "Del buildbot oficial de libretro, una sola vez. Los que vienen con Plaii (GB, GBA, NES, SNES, Mega Drive, PS1…) ya están.",
		"estado": ("faltan %d" % faltan) if faltan > 0 else "todo listo", "ok": faltan == 0, "accion": "nucleos_todos", "verbo": "Descargar", "icono": "descargas"})
	var vistos := {}
	var lista := Nucleos3D.lista()
	for s in lista:
		var n: String = str(lista[s].nucleo)
		if vistos.has(n):
			continue
		vistos[n] = true
		var consolas: Array = []
		for s2 in lista:
			if str(lista[s2].nucleo) == n:
				consolas.append(str(Config.sistemas.get(s2, {}).get("nombre", s2)))
		var listo := Nucleos3D.instalado(s)
		filas.append({"texto": " · ".join(consolas), "sub": "Emulador: %s" % str(lista[s].get("nombre", n)),
			"estado": "instalado" if listo else "descargar", "ok": listo, "accion": "nucleo", "dato": s,
			"verbo": "Volver a bajar" if listo else "Descargar", "icono": "mando"})
	filas.append({"texto": "BIOS", "sub": "Ver cuáles faltan, buscarlas en este equipo o elegirlas. Plaii nunca las descarga.", "accion": "bios", "verbo": "Abrir", "icono": "lista"})


func _filas_paquetes() -> void:
	var propio := DirAccess.dir_exists_absolute(PaqueteArte.dir_temas())
	filas.append({"texto": "Paquete incluido en Plaii", "sub": "Iconos, marcos y fondos de 25 consolas (en revisión de licencias antes de publicar).",
		"estado": "en uso" if str(Config.obtener(["interfaz", "marcos"], "si")) == "si" else "apagado", "ok": true, "accion": "marcos", "verbo": "Encender o apagar", "icono": "galeria"})
	filas.append({"texto": "Importar un paquete (.zip o carpeta)", "sub": "Iconos y marcos con nombres como «Platform icon 692 (GameCube).png»." + (" Ya hay uno tuyo puesto." if propio else ""),
		"accion": "importar_paquete", "verbo": "Elegir archivo", "icono": "carpeta"})
	for r in _remotos:
		filas.append({"texto": str(r.get("nombre", "Paquete")), "sub": "%s · licencia %s%s" % [str(r.get("autor", "autor desconocido")), str(r.get("licencia", "sin indicar")),
			(" · " + str(r.tamano)) if r.has("tamano") else ""], "accion": "remoto", "dato": r, "verbo": "Instalar", "icono": "descargas", "estado": "repositorio"})
	var repos := _repos()
	filas.append({"texto": "Repositorios: %d" % repos.size(), "sub": ("\n".join(repos) if not repos.is_empty() else "Ninguno todavía. Y añade uno (la dirección de su index.json).") + "\nSolo paquetes con autor y licencia que permita compartirlos.",
		"accion": "repositorio", "verbo": "Añadir", "icono": "app_servidor"})


func _filas_sonidos() -> void:
	var actual := Sonidos.paquete()
	for k in Sonidos.PAQUETES:
		filas.append({"texto": str(Sonidos.PAQUETES[k].nombre), "sub": "Música y sonidos de los menús de %s" % Perfiles.actual.get("nombre", "este perfil"),
			"estado": "en uso" if k == actual else "", "ok": k == actual, "accion": "sonido", "dato": k, "verbo": "Usar", "icono": "app_musica"})


func _filas_actualizaciones() -> void:
	var v := str(ProjectSettings.get_setting("application/config/version", "?"))
	filas.append({"texto": "Plaii versión %s" % v, "sub": _actualizacion if _actualizacion != "" else "Las versiones nuevas se publican como zip en GitHub (Releases). A comprueba si hay una más nueva.",
		"accion": "comprobar", "verbo": "Comprobar", "icono": "descargas"})
	filas.append({"texto": "Volver a buscar las carátulas que faltan", "sub": "Se olvidan los «no encontrado» y se vuelven a pedir (libretro, iiDB si está conectada).",
		"accion": "caratulas", "verbo": "Buscar", "icono": "galeria"})


# ---------- Acciones ----------

func _hacer() -> void:
	if sel >= filas.size():
		return
	var f: Dictionary = filas[sel]
	match str(f.accion):
		"nucleos_todos":
			if app.nucleos_3d.descargar_todos():
				app.mostrar_estado("Descargando los emuladores que faltan…")
		"nucleo":
			if app.nucleos_3d.descargar(str(f.dato)):
				app.mostrar_estado("Descargando el emulador…")
		"bios":
			app.abrir_modal(VentanaBios.new(app))
		"marcos":
			var si := str(Config.obtener(["interfaz", "marcos"], "si")) == "si"
			Config.poner(["interfaz", "marcos"], "no" if si else "si")
			Config.guardar()
			Emblemas.olvidar()
			app.arte_plataforma.listo.emit()
			_pintar()
		"importar_paquete":
			app.elegir_carpeta("Paquete de iconos y marcos (.zip o carpeta)", OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS), _importar_paquete, "archivo", PackedStringArray(["zip"]))
		"remoto":
			_instalar_remoto(f.dato)
		"repositorio":
			_anadir_repositorio()
		"sonido":
			Perfiles.poner(["sonido", "paquete"], str(f.dato))
			app.musica_cambiada()
			app.sonidos.tocar("logro")
			_pintar()
		"comprobar":
			_comprobar_version()
		"caratulas":
			app.medios.olvidar_sin_caratula()
			app.configuracion_cambiada()
			app.mostrar_estado("Se volverán a buscar las carátulas que faltaban.")


func _importar_paquete(r: String) -> void:
	var res := PaqueteArte.importar(r)
	if res.has("error"):
		app.mostrar_estado(str(res.error), true)
		return
	app.mostrar_estado("Paquete puesto en %d consolas%s." % [res.puestos.size(), (" · faltan: " + ", ".join(res.faltan)) if not res.faltan.is_empty() else ""])
	Emblemas.olvidar()
	app.arte_plataforma.listo.emit()
	_pintar()


func _repos() -> Array:
	var r = Config.obtener(["repositorios_paquetes"], [])
	return Array(r) if typeof(r) == TYPE_ARRAY else []


func _anadir_repositorio() -> void:
	app.escribir("Dirección del index.json del repositorio", "https://").aceptado.connect(func(t: String):
		var u := t.strip_edges()
		if not u.begins_with("https://"):
			app.mostrar_estado("Tiene que empezar por https://", true)
			return
		var lista := _repos()
		if not u in lista:
			lista.append(u)
			Config.poner(["repositorios_paquetes"], lista)
			Config.guardar()
		_remotos.clear()
		_leer_repositorios())


func _leer_repositorios() -> void:
	if _ocupado_http:
		return
	_ocupado_http = true
	var res: Array = []
	for u in _repos():
		var d = await _pedir(u)
		if typeof(d) == TYPE_DICTIONARY:
			for p in d.get("paquetes", []):
				if typeof(p) == TYPE_DICTIONARY and str(p.get("url", "")).begins_with("https://"):
					res.append(p)
	_ocupado_http = false
	_remotos = res
	if is_visible_in_tree() and pestana == "paquetes":
		_pintar()


func _instalar_remoto(p: Dictionary) -> void:
	if _ocupado_http:
		return
	_ocupado_http = true
	app.mostrar_estado("Descargando «%s»…" % str(p.get("nombre", "")))
	var http := HTTPRequest.new()
	add_child(http)
	var destino := ProjectSettings.globalize_path("user://paquete_descargado.zip")
	http.download_file = destino
	http.request(str(p.url))
	var r: Array = await http.request_completed
	http.queue_free()
	_ocupado_http = false
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
		app.mostrar_estado("No se pudo descargar el paquete.", true)
		return
	_importar_paquete(destino)


func _comprobar_version() -> void:
	_actualizacion = "Comprobando…"
	_pintar()
	var d = await _pedir(REPO_RELEASES)
	var v := str(ProjectSettings.get_setting("application/config/version", "0"))
	if typeof(d) != TYPE_DICTIONARY:
		_actualizacion = "No se pudo comprobar (sin conexión o repositorio privado). Las versiones nuevas están en GitHub → Releases."
	else:
		var nueva := str(d.get("tag_name", "")).trim_prefix("v")
		_actualizacion = ("Hay una versión nueva: %s. Bájala de GitHub → Releases." % nueva) if nueva.to_int() > v.to_int() else "Tienes la última versión."
	if is_visible_in_tree():
		_pintar()


func _pedir(url: String) -> Variant:
	var http := HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	http.request(url, PackedStringArray(["Accept: application/json", "User-Agent: Plaii"]))
	var r: Array = await http.request_completed
	http.queue_free()
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
		return null
	return JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())


# ---------- Navegación ----------

func _ir(p: String) -> void:
	pestana = p
	sel = 0
	_pintar()
	if p == "paquetes" and _remotos.is_empty():
		_leer_repositorios()


func mover(d: Vector2i) -> void:
	if d.y != 0 and not filas.is_empty():
		sel = clampi(sel + d.y, 0, filas.size() - 1)
		_marcar()
	elif d.x != 0:
		_ir(PESTANAS[wrapi(PESTANAS.find(pestana) + d.x, 0, PESTANAS.size())])


func entrada(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_accept"):
		_hacer()
		return true
	if event.is_action_pressed("sistema_anterior"):
		_ir(PESTANAS[wrapi(PESTANAS.find(pestana) - 1, 0, PESTANAS.size())])
		return true
	if event.is_action_pressed("sistema_siguiente"):
		_ir(PESTANAS[wrapi(PESTANAS.find(pestana) + 1, 0, PESTANAS.size())])
		return true
	if event.is_action_pressed("accion_y") and pestana == "paquetes":
		_anadir_repositorio()
		return true
	return false


func _asegurar_visible() -> void:
	if sel < _paneles.size() and is_instance_valid(_paneles[sel]) and _scroll.is_ancestor_of(_paneles[sel]):
		_scroll.ensure_control_visible(_paneles[sel])
