class_name SeccionDescargas
extends Seccion
## Centro de descargas: todo lo que se instala en Plaii, en un sitio. Pestañas con LT/RT (o LB/RB):
##   Emuladores · Arte de consolas · Música y sonidos · Actualizaciones.
## Abajo, siempre a la vista: a la izquierda lo que se está descargando ahora, con su barra, tamaño,
## velocidad y lo que queda (ProgresoDescargas); a la derecha, el estado de Plaii (versión, si hay
## una nueva y cuándo se miró). Todo se pausa al jugar.
## Los paquetes de consola llegan de un zip o carpeta, o de un repositorio (un index.json con
## {paquetes: [{nombre, autor, licencia, url, tamano}]}), siempre con su autor y su licencia.

const PESTANAS := ["emuladores", "paquetes", "sonidos", "actualizaciones"]
const NOMBRES := {"emuladores": "Emuladores", "paquetes": "Arte de consolas", "sonidos": "Música y sonidos", "actualizaciones": "Actualizaciones"}
const REJILLA := {"sonidos": 3, "paquetes": 2}   # pestañas en tarjetas (columnas); el resto, en lista
const AZUL := Color("#3a6fd8")

var pestana := "emuladores"
var sel := 0
var filas: Array = []         # [{texto, sub, accion, dato, estado}]
var _chips: HBoxContainer
var _scroll: ScrollContainer
var _caja: GridContainer
var _paneles: Array = []
var _curso: VBoxContainer         # «Descargando»
var _estado_plaii: VBoxContainer  # «Actualización de Plaii»
var _firma_curso := ""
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
	col.add_theme_constant_override("separation", 14)
	add_child(col)
	_chips = HBoxContainer.new()
	_chips.add_theme_constant_override("separation", 10)
	col.add_child(_chips)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	var margen := MarginContainer.new()
	margen.size_flags_horizontal = SIZE_EXPAND_FILL
	for lado in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 8)
	_scroll.add_child(margen)
	_caja = GridContainer.new()
	_caja.size_flags_horizontal = SIZE_EXPAND_FILL
	_caja.add_theme_constant_override("h_separation", 16)
	_caja.add_theme_constant_override("v_separation", 12)
	margen.add_child(_caja)
	# Pie: lo que se descarga ahora | estado de Plaii
	var pie := HBoxContainer.new()
	pie.add_theme_constant_override("separation", 16)
	pie.custom_minimum_size.y = 150
	col.add_child(pie)
	var izq := PanelContainer.new()
	izq.size_flags_horizontal = SIZE_EXPAND_FILL
	izq.size_flags_stretch_ratio = 1.25
	izq.add_theme_stylebox_override("panel", _estilo_panel())
	pie.add_child(izq)
	_curso = VBoxContainer.new()
	_curso.add_theme_constant_override("separation", 8)
	izq.add_child(_curso)
	var der := PanelContainer.new()
	der.size_flags_horizontal = SIZE_EXPAND_FILL
	der.add_theme_stylebox_override("panel", _estilo_panel())
	Tema.clicable(der, func(): _ir("actualizaciones"))
	pie.add_child(der)
	_estado_plaii = VBoxContainer.new()
	_estado_plaii.add_theme_constant_override("separation", 6)
	der.add_child(_estado_plaii)
	var t := Timer.new()
	t.wait_time = 0.5
	t.autostart = true
	t.timeout.connect(_pintar_curso)
	add_child(t)


static func _estilo_panel() -> StyleBoxFlat:
	var st := Tema.caja(Tema.SUPERFICIE, 22, 6)
	st.content_margin_left = 18
	st.content_margin_right = 18
	st.content_margin_top = 14
	st.content_margin_bottom = 14
	return st


func _ready() -> void:
	app.actualizador.hay_nueva.connect(func(_v):
		if is_visible_in_tree():
			_pintar())
	app.nucleos_3d.progreso.connect(func(_t): _pintar_curso())
	app.nucleos_3d.terminado.connect(func(_ok, _t):
		if is_visible_in_tree():
			_pintar())


func al_mostrar() -> void:
	_pintar()
	_al_entrar_pestana()


## Al abrir Actualizaciones, si hace más de 10 minutos que no se mira, se mira sola.
func _al_entrar_pestana() -> void:
	if pestana == "paquetes" and _remotos.is_empty():
		_leer_repositorios()
	var act: Actualizador = app.actualizador
	if pestana == "actualizaciones" and not act.ocupado and Time.get_unix_time_from_system() - act.ultima_comprobacion > 600:
		_comprobar_version()


func titulo() -> String:
	return "Centro de descargas"


func ayuda() -> Array:
	var a := ["A", "Elegir"]
	if sel < filas.size():
		a = ["A", str(filas[sel].get("verbo", "Elegir"))]
	var r: Array = [["B", "Inicio"], ["LT/RT", "Pestaña"]]
	if pestana == "actualizaciones":
		r.append(["X", "Buscar ahora"])
	if pestana == "paquetes":
		r.append(["Y", "Añadir repositorio"])
	r.append(a)
	return r


# ---------- Pintado ----------

func _pintar() -> void:
	for c in _chips.get_children():
		_chips.remove_child(c)
		c.queue_free()
	var act: Actualizador = app.actualizador
	for p in PESTANAS:
		var chip := PanelContainer.new()
		var activa: bool = p == pestana
		chip.add_theme_stylebox_override("panel", Tema.pildora(AZUL if activa else Tema.SUPERFICIE, 18, 9))
		var l := Tema.etiqueta(16, Color.WHITE if activa else Tema.TEXTO, true)
		l.text = NOMBRES[p] + (" · 1" if p == "actualizaciones" and not act.nueva.is_empty() else "")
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
	var columnas: int = REJILLA.get(pestana, 1)
	_caja.columns = columnas
	for i in filas.size():
		var f: Dictionary = filas[i]
		var p := PanelContainer.new()
		p.size_flags_horizontal = SIZE_EXPAND_FILL
		if columnas > 1:
			p.custom_minimum_size.y = 118
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		h.mouse_filter = MOUSE_FILTER_IGNORE
		p.add_child(h)
		var ic := PanelContainer.new()
		ic.add_theme_stylebox_override("panel", Tema.caja(Color(f.get("color", AZUL)), 14, 0))
		ic.custom_minimum_size = Vector2(52, 52)
		ic.size_flags_vertical = SIZE_SHRINK_CENTER
		var cen := CenterContainer.new()
		cen.add_child(Tema.icono(str(f.get("icono", "descargas")), 28, Color.WHITE))
		ic.add_child(cen)
		h.add_child(ic)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 2)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = MOUSE_FILTER_IGNORE
		h.add_child(v)
		var t := Tema.etiqueta(18, Tema.TEXTO, true)
		t.text = str(f.texto)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size.x = 160
		v.add_child(t)
		if str(f.get("sub", "")) != "":
			var s := Tema.etiqueta(14, Tema.TEXTO_SUAVE)
			s.text = str(f.sub)
			s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			s.custom_minimum_size.x = 160
			v.add_child(s)
		if str(f.get("estado", "")) != "":
			var e := PanelContainer.new()
			var ok: bool = f.get("ok", false)
			e.add_theme_stylebox_override("panel", Tema.pildora(Color("#e6f6ee") if ok else Tema.SUPERFICIE_2, 12, 5))
			var el := Tema.etiqueta(14, Color("#1b7a4e") if ok else Tema.TEXTO, true)
			el.text = str(f.estado)
			e.add_child(el)
			e.size_flags_vertical = SIZE_SHRINK_CENTER
			if columnas > 1:
				v.add_child(e)
				e.size_flags_horizontal = SIZE_SHRINK_BEGIN
			else:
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
	_firma_curso = ""
	_pintar_curso()


func _marcar() -> void:
	for i in _paneles.size():
		var activo := i == sel
		var s := Tema.caja(Tema.SUPERFICIE, 18, 6 if activo else 2)
		s.set_content_margin_all(14)
		if activo:
			s.border_color = AZUL
			s.set_border_width_all(3)
		_paneles[i].add_theme_stylebox_override("panel", s)
	_asegurar_visible.call_deferred()
	app.actualizar_ayuda()


## Pie: barras de lo que se descarga y estado de Plaii (se rehace cada medio segundo si cambia).
func _pintar_curso() -> void:
	if _curso == null or not is_visible_in_tree():
		return
	var lineas: Array = []   # [nombre, detalle, fracción (-1 = sin total), color]
	for d in ProgresoDescargas.leer():
		lineas.append([d.nombre, ProgresoDescargas.texto(d), d.fraccion, Color("#6d6af5") if d.id == "plaii" else (Color("#f08a24") if d.id == "arte" else AZUL)])
	var cola: int = app.medios._cola.size() + app.medios._descargando
	if cola > 0:
		lineas.append(["Arte de tus juegos", "%d %s en cola" % [cola, "juego" if cola == 1 else "juegos"], -1.0, Color("#2fa36b")])
	var act: Actualizador = app.actualizador
	var firma := str(lineas) + act.fase + str(act.nueva) + act.ultimo_resultado + str(int(Time.get_unix_time_from_system() / 60))
	if firma == _firma_curso:
		return
	_firma_curso = firma
	for c in _curso.get_children():
		_curso.remove_child(c)
		c.queue_free()
	var cab := Tema.etiqueta(12, Tema.TEXTO_TENUE, true)
	cab.text = "DESCARGANDO" + ("  ·  EN PAUSA MIENTRAS JUEGAS" if app.medios.en_pausa else "")
	_curso.add_child(cab)
	if lineas.is_empty():
		var nada := Tema.etiqueta(14, Tema.TEXTO_SUAVE)
		nada.text = "Nada ahora mismo. Lo que se descarga sale aquí con su barra, tamaño y velocidad, y se pausa solo mientras juegas."
		nada.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nada.custom_minimum_size.x = 300
		_curso.add_child(nada)
	for l in lineas.slice(0, 3):
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 12)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 3)
		var n := Tema.etiqueta(15, Tema.TEXTO, true)
		n.text = str(l[0])
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.add_child(n)
		var barra := ProgressBar.new()
		barra.show_percentage = false
		barra.custom_minimum_size.y = 8
		var fondo := Tema.caja(Tema.SUPERFICIE_2, 4, 0)
		var lleno := Tema.caja(l[3], 4, 0)
		barra.add_theme_stylebox_override("background", fondo)
		barra.add_theme_stylebox_override("fill", lleno)
		barra.max_value = 1.0
		barra.indeterminate = float(l[2]) < 0.0
		barra.value = maxf(float(l[2]), 0.0)
		v.add_child(barra)
		var det := Tema.etiqueta(13, Tema.TEXTO_SUAVE)
		det.text = str(l[1])
		v.add_child(det)
		fila.add_child(v)
		if float(l[2]) >= 0.0:
			var pc := Tema.etiqueta(15, Tema.TEXTO_SUAVE, true)
			pc.text = "%d %%" % int(float(l[2]) * 100)
			pc.size_flags_vertical = SIZE_SHRINK_CENTER
			fila.add_child(pc)
		_curso.add_child(fila)
	# Derecha: Plaii
	for c in _estado_plaii.get_children():
		_estado_plaii.remove_child(c)
		c.queue_free()
	var cab2 := Tema.etiqueta(12, Tema.TEXTO_TENUE, true)
	cab2.text = "PLAII"
	_estado_plaii.add_child(cab2)
	var gran := Tema.etiqueta(20, Tema.TEXTO, true)
	var sub := Tema.etiqueta(14, Tema.TEXTO_SUAVE)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size.x = 260
	var v_actual := Actualizador.version_actual()
	match act.fase:
		"descargando", "preparando":
			gran.text = "Instalando la versión %s" % act.nueva.get("version", "")
			sub.text = "Mira la barra de la izquierda. Al terminar, Plaii se reinicia solo."
		"reiniciando":
			gran.text = "Reiniciando…"
			sub.text = "Plaii se cierra y se vuelve a abrir ya actualizado."
		"al_cerrar":
			gran.text = "Versión %s preparada" % act.nueva.get("version", "")
			sub.text = "Se instalará cuando cierres Plaii."
		_:
			if not act.nueva.is_empty():
				gran.text = "Hay una versión nueva: %s" % act.nueva.version
				sub.text = "Tienes la %d · %s%s" % [v_actual, ProgresoDescargas.tam(int(act.nueva.get("tam", 0))),
					(" · " + str(act.nueva.notas)) if str(act.nueva.get("notas", "")) != "" else ""]
			else:
				gran.text = "Versión %d" % v_actual
				sub.text = _cuando(act.ultima_comprobacion)
	_estado_plaii.add_child(gran)
	_estado_plaii.add_child(sub)


## «Al día · comprobado hace 3 min» / «Sin comprobar todavía».
func _cuando(t: int) -> String:
	var act: Actualizador = app.actualizador
	if act.ocupado and act.fase == "":
		return "Buscando…"
	if t <= 0:
		return "Sin comprobar todavía (en Actualizaciones se mira sola)."
	var m := int((Time.get_unix_time_from_system() - t) / 60)
	var hace := "ahora mismo" if m < 1 else ("hace %d min" % m if m < 60 else "hace %d h" % (m / 60))
	var res := act.ultimo_resultado
	if res.begins_with("Tienes la última"):
		res = "Al día"
	return "%s · comprobado %s" % [res, hace]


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
	var activo := ArteRemoto.activo()
	var n := 0
	var d := ArteRemoto.carpeta().path_join("sistemas")
	if DirAccess.dir_exists_absolute(d):
		n = DirAccess.get_files_at(d).size()
	filas.append({"texto": "Arte de Plaii", "sub": "Iconos, marcos, fondos y logos de consola, y cajas, iconos, banners y sonidos de juegos (repositorio plaii-arte)." + (" %d consolas en este equipo." % n if n > 0 else ""),
		"estado": "en uso" if activo else "apagado", "ok": activo, "accion": "arte_remoto", "verbo": "Apagar" if activo else "Encender", "icono": "galeria", "color": Color("#c2448f")})
	filas.append({"texto": "Marcos sobre los iconos de juego", "sub": "El marco de cada consola encima de las carátulas cuadradas.",
		"estado": "sí" if str(Config.obtener(["interfaz", "marcos"], "si")) == "si" else "no", "ok": str(Config.obtener(["interfaz", "marcos"], "si")) == "si",
		"accion": "marcos", "verbo": "Cambiar", "icono": "estrella", "color": Color("#1f9e8f")})
	filas.append({"texto": "Importar un paquete (.zip o carpeta)", "sub": "Tu propio arte de consola. Lo tuyo manda si apagas el Arte de Plaii.",
		"accion": "importar_paquete", "verbo": "Elegir archivo", "icono": "carpeta", "color": Color("#5b6275")})
	for r in _remotos:
		filas.append({"texto": str(r.get("nombre", "Paquete")), "sub": "%s · licencia %s%s" % [str(r.get("autor", "autor desconocido")), str(r.get("licencia", "sin indicar")),
			(" · " + str(r.tamano)) if r.has("tamano") else ""], "accion": "remoto", "dato": r, "verbo": "Instalar", "icono": "descargas", "estado": "repositorio"})
	var repos := _repos()
	filas.append({"texto": "Otros repositorios: %d" % repos.size(), "sub": ("\n".join(repos) if not repos.is_empty() else "Y añade uno (la dirección de su index.json)."),
		"accion": "repositorio", "verbo": "Añadir", "icono": "app_servidor", "color": Color("#5b6275")})


func _filas_sonidos() -> void:
	var actual := Sonidos.paquete()
	var colores := [Color("#f08a24"), Color("#6d6af5"), Color("#2fa36b"), Color("#c2448f"), Color("#38c2d6"), Color("#8a5cf5"), Color("#3a6fd8"), Color("#e0b23a"), Color("#2b3140"), Color("#1f9e8f")]
	var i := 0
	for k in Sonidos.PAQUETES:
		var tipo := str(Sonidos.PAQUETES[k].tipo)
		var sub := "Pista de Plaii" if tipo == "pista" else ("Piano generativo: nunca suena igual" if tipo == "ambiente" else "%d canciones tuyas · Ajustes → Música" % Sonidos.lista_personal().size())
		filas.append({"texto": str(Sonidos.PAQUETES[k].nombre), "sub": sub, "estado": "sonando" if k == actual else "",
			"ok": k == actual, "accion": "sonido", "dato": k, "verbo": "Escuchar y usar", "icono": "app_musica", "color": colores[i % colores.size()]})
		i += 1


func _filas_actualizaciones() -> void:
	var act: Actualizador = app.actualizador
	if not act.nueva.is_empty() and act.fase in ["", "al_cerrar"]:
		filas.append({"texto": "Instalar la versión %s y reiniciar" % act.nueva.version, "sub": "%s. Tus partidas, perfiles y ajustes no se tocan." % ProgresoDescargas.tam(int(act.nueva.get("tam", 0))),
			"estado": "nueva", "ok": true, "accion": "instalar", "verbo": "Instalar", "icono": "descargas", "color": Color("#6d6af5")})
		if act.fase == "":
			filas.append({"texto": "Instalarla al cerrar Plaii", "sub": "Se baja ahora y se instala cuando cierres Plaii, sin interrumpir.",
				"accion": "instalar_al_cerrar", "verbo": "Preparar", "icono": "reloj", "color": Color("#5b6275")})
	filas.append({"texto": "Buscar actualizaciones", "sub": _cuando(act.ultima_comprobacion) + " · Tienes la %d." % Actualizador.version_actual(),
		"accion": "comprobar", "verbo": "Buscar", "icono": "lista", "color": AZUL})
	filas.append({"texto": "Volver a buscar el arte que falta", "sub": "Se olvidan los «no encontrado» y se vuelve a pedir al repositorio de Plaii y a libretro.",
		"accion": "caratulas", "verbo": "Buscar", "icono": "galeria", "color": Color("#2fa36b")})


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
		"arte_remoto":
			Config.poner(["interfaz", "arte_remoto"], "no" if ArteRemoto.activo() else "si")
			Config.guardar()
			app.arte_remoto_cambiado()
			_pintar()
		"instalar_al_cerrar":
			app.actualizador.instalar(app, true)
			_pintar()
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
		"instalar":
			app.actualizador.instalar(app)
			_pintar()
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
	var destino := Datos.u("paquete_descargado.zip")
	http.download_file = destino
	http.request(str(p.url))
	ProgresoDescargas.empezar("paquete", "Paquete · %s" % str(p.get("nombre", "")), http)
	var r: Array = await http.request_completed
	ProgresoDescargas.terminar("paquete")
	http.queue_free()
	_ocupado_http = false
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
		app.mostrar_estado("No se pudo descargar el paquete.", true)
		return
	_importar_paquete(destino)


func _comprobar_version() -> void:
	if app.actualizador.ocupado:
		return
	app.actualizador.ocupado = true
	_firma_curso = ""
	_pintar_curso()
	_actualizacion = await app.actualizador.comprobar()
	app.actualizador.ocupado = false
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
	_al_entrar_pestana()


func mover(d: Vector2i) -> void:
	var columnas: int = REJILLA.get(pestana, 1)
	if filas.is_empty():
		if d.x != 0:
			_ir(PESTANAS[wrapi(PESTANAS.find(pestana) + d.x, 0, PESTANAS.size())])
		return
	if d.y != 0:
		sel = clampi(sel + d.y * columnas, 0, filas.size() - 1)
		_marcar()
	elif d.x != 0:
		if columnas > 1 and (sel % columnas + d.x) >= 0 and (sel % columnas + d.x) < columnas and sel + d.x < filas.size():
			sel += d.x
			_marcar()
		else:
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
	if event.is_action_pressed("accion_x") and pestana == "actualizaciones":
		_comprobar_version()
		return true
	return false


func _asegurar_visible() -> void:
	if sel < _paneles.size() and is_instance_valid(_paneles[sel]) and _scroll.is_ancestor_of(_paneles[sel]):
		_scroll.ensure_control_visible(_paneles[sel])
