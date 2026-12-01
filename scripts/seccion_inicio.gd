class_name SeccionInicio
extends Seccion
## Inicio en mosaico, sin agobiar (máximo 8 tarjetas):
##   - «Seguir jugando» en grande (el último juego, con su fondo).
##   - Al lado, 4 juegos recientes o favoritos.
##   - Abajo, hasta 3 tarjetas anchas que cambian solas: disco metido, Jugar a continuación,
##     último logro, la Plaza (dibujos) y el streaming.
## ▲▼◀▶ se mueve por el mosaico (▲ arriba del todo: el avatar) · A abre · X «Jugar a continuación» ·
## Y buscar · Start opciones del juego · B salir.
## Detrás de esta página automática van las del usuario (PaginaInicio), con LT/RT; View las edita.
## En pantallas anchas caben más juegos al lado de «Seguir jugando».

const MAX_PEQUENAS := 4
const MAX_ANCHAS := 3
const ALTO_PUNTOS := 26.0
const HUECO := 24.0

var tarjetas: Array = []      # [{tipo, nodo: Control, ...datos}]
var sel := 0
var en_avatar := false
var _imagenes := {}           # clave de imagen → [TextureRect o Tarjeta]
var _lienzo: Control
var _bienvenida: PanelContainer
var pagina := 0                 # 0 = la automática; 1… las del usuario
var vista_pagina: PaginaInicio
var _puntos: HBoxContainer
var _marco: Panel              # contorno de selección (fuera de la tarjeta: encaja con su forma)
var _flechas: Array = []       # [◀, ▶] para pasar de página con el ratón


func _init(p_app: Node) -> void:
	super(p_app)
	_lienzo = Control.new()
	_lienzo.set_anchors_preset(PRESET_FULL_RECT)
	_lienzo.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_lienzo)
	vista_pagina = PaginaInicio.new(p_app)
	vista_pagina.offset_bottom = -ALTO_PUNTOS
	vista_pagina.visible = false
	add_child(vista_pagina)
	vista_pagina.cambiada.connect(_al_cambiar_paginas)
	_puntos = HBoxContainer.new()
	_puntos.alignment = BoxContainer.ALIGNMENT_CENTER
	_puntos.add_theme_constant_override("separation", 8)
	_puntos.set_anchors_preset(PRESET_BOTTOM_WIDE)
	_puntos.offset_top = -ALTO_PUNTOS + 4
	_puntos.offset_bottom = -4
	_puntos.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_puntos)
	_marco = Panel.new()
	_marco.mouse_filter = MOUSE_FILTER_IGNORE
	_marco.z_index = 1
	_marco.visible = false
	_lienzo.add_child(_marco)
	for paso in [-1, 1]:
		var f := FlechaPagina.new(paso)
		f.pulsada.connect(_paso_flecha)
		add_child(f)
		_flechas.append(f)
	resized.connect(_colocar)
	resized.connect(_colocar_flechas)


func _ready() -> void:
	app.medios.caratula_lista.connect(_on_caratula)
	app.favoritos_cambiados.connect(func(): if is_visible_in_tree(): refrescar())


func al_mostrar() -> void:
	if en_avatar:
		_salir_avatar()
	_mostrar_pagina()


## Enseña la página `pagina` (la automática o una del usuario) y los puntos de abajo.
func _mostrar_pagina() -> void:
	var n := InicioPaginas.cargar().size()
	pagina = clampi(pagina, 0, n)
	_lienzo.visible = pagina == 0
	vista_pagina.visible = pagina > 0
	if pagina == 0:
		refrescar()
	else:
		vista_pagina.mostrar(pagina - 1)
	_pintar_puntos(n)
	app.actualizar_ayuda()


func _al_cambiar_paginas() -> void:
	var n := InicioPaginas.cargar().size()
	if vista_pagina.indice >= n:   # se ha borrado la página
		pagina = n
		vista_pagina.editando = false
		_mostrar_pagina()
		return
	pagina = vista_pagina.indice + 1
	_pintar_puntos(n)


func _pintar_puntos(n: int) -> void:
	_colocar_flechas()
	for c in _puntos.get_children():
		_puntos.remove_child(c)
		c.queue_free()
	if n > 0:
		for i in n + 1:
			var p := Panel.new()
			p.custom_minimum_size = Vector2(26 if i == pagina else 10, 10)
			p.size_flags_vertical = SIZE_SHRINK_CENTER
			p.add_theme_stylebox_override("panel", Tema.pildora(Tema.ACENTO if i == pagina else Color(Tema.TEXTO_SUAVE, 0.45), 5, 0))
			p.mouse_filter = MOUSE_FILTER_IGNORE
			_puntos.add_child(p)


## ◀ ▶ a los lados (ratón): solo si hay página en ese lado.
func _colocar_flechas() -> void:
	var n := InicioPaginas.cargar().size()
	for f in _flechas:
		f.visible = n > 0 and ((f.paso < 0 and pagina > 0) or (f.paso > 0 and pagina < n))
		f.size = Vector2(44, 64)
		f.position = Vector2(4 if f.paso < 0 else size.x - 48, (size.y - ALTO_PUNTOS) / 2.0 - 32)


func _paso_flecha(paso: int) -> void:
	if en_avatar:
		_salir_avatar()
	_pasar_a(pagina + paso)


## Página de al lado sin dar la vuelta (cruceta, teclado y flechas); los gatillos sí la dan.
func _pasar_a(destino: int) -> bool:
	var n := InicioPaginas.cargar().size()
	if n == 0 or destino < 0 or destino > n or (pagina > 0 and vista_pagina.editando):
		return false
	var de := pagina
	pagina = destino
	vista_pagina.sel = 0
	_mostrar_pagina()
	if pagina == 0 and de > pagina:
		# Volviendo desde la derecha: se queda en la tarjeta más a la derecha.
		var mejor := sel
		for i in tarjetas.size():
			if tarjetas[i].get("rect", Rect2()).end.x > tarjetas[mejor].get("rect", Rect2()).end.x + 1:
				mejor = i
		sel = mejor
		_marcar()
	app.sonidos.tocar("mover")
	return true


func _cambiar_pagina(paso: int) -> void:
	var n := InicioPaginas.cargar().size()
	if n == 0:
		app.mostrar_estado("Ancla juegos, consolas o apps (Start → «Anclar a Inicio») y tendrás tus propias páginas aquí.")
		return
	pagina = wrapi(pagina + paso, 0, n + 1)
	vista_pagina.sel = 0
	_mostrar_pagina()


func titulo() -> String:
	if en_avatar:
		return "Mi perfil"
	if pagina > 0:
		return vista_pagina.titulo()
	var t := _sel()
	match t.get("tipo", ""):
		"juego", "seguir":
			return str(t.juego.nombre)
	return str(t.get("titulo", "Inicio"))


func ayuda() -> Array:
	if en_avatar:
		return [["B", "Volver"], ["A", "Mi perfil"]]
	if pagina > 0:
		return vista_pagina.ayuda()
	var t := _sel()
	if t.get("tipo", "") in ["juego", "seguir"]:
		return [["Y", "Buscar"], ["X", "Jugar a continuación"], ["Start", "Opciones"], ["B", "Salir"], ["A", "Jugar"]]
	return [["Y", "Buscar"], ["B", "Salir"], ["A", "Abrir"]]


# ---------- Construcción ----------

func refrescar() -> void:
	var previa: Dictionary = _sel().duplicate() if not tarjetas.is_empty() else {}
	for t in tarjetas:
		t.nodo.queue_free()
	tarjetas.clear()
	_imagenes.clear()
	if _bienvenida:
		_bienvenida.queue_free()
		_bienvenida = null
	# Juegos: recientes y luego favoritos (sin repetir).
	var juegos: Array = []
	var vistos := {}
	for r in Actividad.recientes(8):
		if Config.sistemas.has(r.sistema) and not vistos.has(r.sistema + "|" + r.ruta):
			vistos[r.sistema + "|" + r.ruta] = true
			juegos.append({"sistema": r.sistema, "juego": AjustesJuego.con_nombre(r.sistema, _buscar_juego(r.sistema, r.ruta)), "total": r.total})
	for f in Favoritos.lista():
		if Config.sistemas.has(f.sistema) and not vistos.has(f.sistema + "|" + f.ruta):
			vistos[f.sistema + "|" + f.ruta] = true
			juegos.append({"sistema": f.sistema, "juego": AjustesJuego.con_nombre(f.sistema, _buscar_juego(f.sistema, f.ruta)),
				"total": Actividad.de_juego(f.sistema, f.ruta).total})
	if juegos.is_empty():
		_poner_bienvenida()
	else:
		_grande(juegos[0])
		for g in juegos.slice(1, 1 + MAX_PEQUENAS):
			_pequena(g)
	# Tarjetas anchas, por prioridad.
	var anchas: Array = []
	# Siempre a la vista, aunque estén vacíos (en transparente): el lector de discos y lo que
	# conectes por USB (pen drive o disco duro externo).
	if not juegos.is_empty():
		_dispositivo("disco", app.lector.disco if app.lector else {})
		_dispositivo("usb", app.lector_usb.ultimo() if app.lector_usb else {})
	var pend := Pendientes.juegos()
	if not pend.is_empty():
		anchas.append({"tipo": "pendiente", "sistema": pend[0].sistema, "juego": pend[0].juego, "titulo": str(pend[0].juego.nombre),
			"sub": "Jugar a continuación" + (" · y %d más" % (pend.size() - 1) if pend.size() > 1 else ""),
			"etiqueta": "JUGAR A CONTINUACIÓN", "color": Tema.ACENTO, "icono": "reloj"})
	var ultimo := _ultimo_logro()
	if not ultimo.is_empty():
		anchas.append({"tipo": "logro", "titulo": "«%s»" % ultimo.titulo, "sub": str(ultimo.juego),
			"etiqueta": "ÚLTIMO LOGRO", "color": Color("#1f9e8f"), "icono": "trofeo"})
	anchas.append({"tipo": "media", "titulo": "Vídeo y apps", "sub": "Películas, música, YouTube, Jellyfin…",
		"etiqueta": "VÍDEO Y APPS", "color": Color("#e5484d"), "icono": "play"})
	anchas.append({"tipo": "plaza", "titulo": "La Plaza", "sub": Plaza.resumen(), "etiqueta": "DIBUJOS",
		"color": Color("#c2448f"), "icono": "galeria"})
	if not Streaming.configuradas().is_empty():
		var sid: String = Streaming.configuradas()[0]
		anchas.append({"tipo": "streaming", "id": sid, "titulo": Streaming.nombre(sid), "sub": "Jugar en remoto",
			"etiqueta": "STREAMING", "color": Color("#3a4256"), "icono": "streaming"})
	for a in anchas.slice(0, MAX_ANCHAS):
		_ancha(a)
	# Vuelve a la misma tarjeta si sigue.
	sel = 0
	for i in tarjetas.size():
		var t: Dictionary = tarjetas[i]
		if t.tipo == previa.get("tipo") and t.get("juego", {}).get("ruta") == previa.get("juego", {}).get("ruta"):
			sel = i
			break
	_colocar()
	_marcar()


func _buscar_juego(sistema_id: String, ruta: String) -> Dictionary:
	var j := Indice.buscar(sistema_id, ruta)
	if not j.is_empty():
		return j
	return {"nombre": ruta.get_file().get_basename(), "archivo": ruta.get_file(), "ruta": ruta}


func _ultimo_logro() -> Dictionary:
	var mejor := {}
	var fecha := 0
	for e in app.logros.juegos_registrados():
		for l in e.get("logros", []):
			if l.get("desbloqueado", false) and int(l.get("fecha", 0)) > fecha:
				fecha = int(l.fecha)
				mejor = {"titulo": str(l.get("titulo", "")), "juego": str(e.get("titulo", ""))}
	return mejor


func _imagen(sistema_id: String, juego: Dictionary, tipo: String, destino: Object) -> void:
	var clave := Medios.clave_de(sistema_id, juego, tipo)
	if not _imagenes.has(clave):
		_imagenes[clave] = []
	_imagenes[clave].append(destino)
	var tex: Texture2D = app.medios.textura(clave)
	if tex:
		_poner_tex(destino, tex)
	else:
		app.medios.pedir(sistema_id, juego, tipo)


func _poner_tex(destino: Object, tex: Texture2D) -> void:
	if not is_instance_valid(destino):
		return
	if destino is Tarjeta:
		destino.poner_textura(tex)
	elif destino is TextureRect:
		ArteTarjeta.poner(destino, null, 1.0)   # quita la caja de reserva si la había
		destino.texture = tex


func _on_caratula(clave: String, tex: Texture2D) -> void:
	for d in _imagenes.get(clave, []):
		_poner_tex(d, tex)


## «Seguir jugando»: el último juego, en grande con su fondo.
func _grande(g: Dictionary) -> void:
	var p := PanelContainer.new()
	p.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var base := Tema.color_sistema(g.sistema)
	p.add_theme_stylebox_override("panel", Tema.caja(base.darkened(0.25), 26, 0))
	var fondo := TextureRect.new()
	fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fondo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	fondo.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(fondo)
	_fondo_seguir(g, fondo)
	var sombra := TextureRect.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(0, 0, 0, 0))
	gr.set_color(1, Color(0.05, 0.05, 0.12, 0.85))
	var gt := GradientTexture2D.new()
	gt.gradient = gr
	gt.fill_from = Vector2(0.5, 0.3)
	gt.fill_to = Vector2(0.5, 1.0)
	sombra.texture = gt
	sombra.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sombra.stretch_mode = TextureRect.STRETCH_SCALE
	sombra.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(sombra)
	var m := MarginContainer.new()
	for lado in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + lado, 22)
	m.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(m)
	var v := VBoxContainer.new()
	v.mouse_filter = MOUSE_FILTER_IGNORE
	m.add_child(v)
	var cab := Tema.etiqueta(14, Color(1, 1, 1, 0.9), true)
	cab.text = "SEGUIR JUGANDO · %s" % Tema.sigla_sistema(g.sistema)
	v.add_child(cab)
	var hueco := Control.new()
	hueco.size_flags_vertical = SIZE_EXPAND_FILL
	hueco.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(hueco)
	var n := Tema.etiqueta(32, Color.WHITE, true)
	n.text = str(g.juego.nombre)
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	n.clip_text = true
	v.add_child(n)
	var partes: Array = []
	if int(g.total) > 0:
		partes.append("%s jugado" % Actividad.duracion(int(g.total)))
	if Integrado.puede(g.sistema) and Integrado.info_ranura(g.sistema, g.juego, "auto").existe:
		partes.append("sigue donde lo dejaste")
	if Pendientes.esta(g.sistema, g.juego.ruta):
		partes.append("en «Jugar a continuación»")
	var d := Tema.etiqueta(16, Color(1, 1, 1, 0.85), true)
	d.text = " · ".join(partes)
	d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	d.clip_text = true
	v.add_child(d)
	_agregar(p, {"tipo": "seguir", "sistema": g.sistema, "juego": g.juego})


## Fondo de «Seguir jugando»: héroe del juego; si no hay, tu última captura; si no, la caja
## desenfocada; si no, el color de la consola (nunca negro).
func _fondo_seguir(g: Dictionary, fondo: TextureRect) -> void:
	var clave := Medios.clave_de(g.sistema, g.juego, "hero")
	var tex: Texture2D = app.medios.textura(clave)
	if tex:
		fondo.texture = tex
		return
	var caps: Array = SeccionGaleria.capturas_de(g.sistema, g.juego)
	if not caps.is_empty():
		var im := Image.load_from_file(str(caps[0].ruta))
		if im:
			fondo.texture = ImageTexture.create_from_image(im)
	if fondo.texture == null:
		for tipo in ["banner", "cover", "icon"]:
			var t2: Texture2D = app.medios.textura(Medios.clave_de(g.sistema, g.juego, tipo))
			if t2:
				# Caja o icono en una tarjeta 16:9: entera sobre su copia desenfocada (nada recortado).
				fondo.texture = null
				ArteTarjeta.poner(fondo, t2, 16.0 / 9.0)
				break
	# El héroe puede llegar más tarde (descarga): entonces sustituye a lo de reserva.
	if not _imagenes.has(clave):
		_imagenes[clave] = []
	_imagenes[clave].append(fondo)
	app.medios.pedir(g.sistema, g.juego, "hero")


func _pequena(g: Dictionary) -> void:
	var t := Tarjeta.new(str(g.juego.nombre), Vector2(200, 200))
	t.poner_sistema(g.sistema)
	t.poner_favorito(Favoritos.es_favorito(g.sistema, g.juego.ruta))
	t.escalar_al_seleccionar = false
	_imagen(g.sistema, g.juego, "icon", t)
	_agregar(t, {"tipo": "juego", "sistema": g.sistema, "juego": g.juego})


## Tarjeta del lector de discos o del USB. Vacía: transparente, con lo que pasaría al meter algo.
func _dispositivo(tipo: String, datos: Dictionary) -> void:
	var p := PanelContainer.new()
	p.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var vacio := datos.is_empty()
	var color := Color("#e0a42f") if tipo == "disco" else Color("#2f8fd8")
	var s := Tema.caja(Color(color, 0.22) if vacio else color, 22, 0 if vacio else 6)
	if vacio:
		s.border_color = Color(color, 0.7)
		s.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", s)
	var capa := Control.new()   # carátula del juego del disco, cuando se sabe
	capa.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(capa)
	var m := MarginContainer.new()
	for lado in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + lado, 12)
	m.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(m)
	var v := VBoxContainer.new()
	v.mouse_filter = MOUSE_FILTER_IGNORE
	m.add_child(v)
	var ic := Tema.icono("disco" if tipo == "disco" else "usb", 34, color.darkened(0.15) if vacio else Color.WHITE)
	v.add_child(ic)
	var hueco := Control.new()
	hueco.size_flags_vertical = SIZE_EXPAND_FILL
	hueco.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(hueco)
	var t := Tema.etiqueta(15, Color(Tema.TEXTO, 0.8) if vacio else Color.WHITE, true)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = 100
	t.max_lines_visible = 2
	var sub := Tema.etiqueta(12, Color(Tema.TEXTO, 0.65) if vacio else Color(1, 1, 1, 0.85), true)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size.x = 100
	sub.max_lines_visible = 2
	if tipo == "disco":
		if vacio:
			t.text = "Sin disco"
			sub.text = "Mete uno en el lector"
		else:
			t.text = str(datos.get("nombre_juego", datos.etiqueta))
			sub.text = LectorDiscos.nombre_tipo(datos.tipo) + (" · " + str(datos.serie) if str(datos.get("serie", "")) != "" else "")
			if datos.has("caratula"):
				ArteTarjeta.poner(capa, datos.caratula, 1.0)
				capa.modulate = Color(0.75, 0.75, 0.75)
	else:
		if vacio:
			t.text = "Sin USB"
			sub.text = "Pen drive o disco duro externo"
		else:
			var n := int(datos.get("juegos", 0))
			t.text = str(datos.etiqueta)
			sub.text = ("%d %s" % [n, "juego" if n == 1 else "juegos"]) if n > 0 else "Sin juegos reconocidos"
	t.add_theme_constant_override("outline_size", 0 if vacio else 3)
	t.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.35))
	v.add_child(t)
	v.add_child(sub)
	var datos_t := {"tipo": tipo, "vacio": vacio, "titulo": t.text}
	if tipo == "disco":
		datos_t["disco"] = datos
	else:
		datos_t["usb"] = datos
	_agregar(p, datos_t)


func _ancha(a: Dictionary) -> void:
	var p := PanelContainer.new()
	var s := Tema.caja(a.color, 22, 6)
	s.content_margin_left = 18
	s.content_margin_right = 18
	p.add_theme_stylebox_override("panel", s)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	h.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(h)
	var ic := Tema.icono(str(a.icono), 40, Color.WHITE)
	ic.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.mouse_filter = MOUSE_FILTER_IGNORE
	h.add_child(v)
	var e := Tema.etiqueta(12, Color(1, 1, 1, 0.8), true)
	e.text = str(a.etiqueta)
	v.add_child(e)
	var t := Tema.etiqueta(19, Color.WHITE, true)
	t.text = str(a.titulo)
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t.clip_text = true
	v.add_child(t)
	var sub := Tema.etiqueta(14, Color(1, 1, 1, 0.85), true)
	sub.text = str(a.sub)
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sub.clip_text = true
	v.add_child(sub)
	a["ancha"] = true
	_agregar(p, a)


func _poner_bienvenida() -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE, 26, 10))
	var l := Tema.etiqueta(22, Tema.TEXTO, true)
	l.text = "¡Hola! Aún no has jugado a nada.\nRB: Biblioteca para elegir consola y juego." if Config.configurado() \
		else "¡Hola! Para empezar, ve a Ajustes y crea tu biblioteca (o pon la carpeta de ROMs del NAS)."
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 360   # con ajuste de línea y sin ancho, pedía 2000 px de alto
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	_agregar(p, {"tipo": "bienvenida", "titulo": "Inicio"})


func _agregar(nodo: Control, datos: Dictionary) -> void:
	datos["nodo"] = nodo
	var i := tarjetas.size()
	Tema.clicable(nodo, func():
		if sel == i:
			_abrir()
		else:
			sel = i
			_marcar())
	_lienzo.add_child(nodo)
	tarjetas.append(datos)


## Coloca el mosaico con proporciones fijas y centrado: así no se deforma en pantallas
## panorámicas ni en la Deck. Grande (16:9) a la izquierda, 2×2 cuadradas a la derecha, anchas abajo.
func _colocar() -> void:
	if tarjetas.is_empty() or size.x < 10:
		return
	var hay_anchas := tarjetas.any(func(t): return t.get("ancha", false))
	var hay_peq := tarjetas.any(func(t): return t.tipo in ["juego", "disco", "usb"])
	var alto_anchas := 92.0 if hay_anchas else 0.0
	var disp := Vector2(size.x - 80, size.y - 16 - ALTO_PUNTOS)
	var alto_arriba := disp.y - alto_anchas - (HUECO if hay_anchas else 0.0)
	# Ancho que pediría la fila de arriba con ese alto; si no cabe, se reduce el alto.
	var lado := (alto_arriba - HUECO) / 2.0
	var ancho_grande := alto_arriba * 16.0 / 9.0
	# Al lado: 2 × 2 juegos y una columna con el disco y el USB.
	var cols := 3 if tarjetas.any(func(t): return t.tipo == "disco") else 2
	var ancho_total := ancho_grande + ((lado * cols + HUECO * cols) if hay_peq else 0.0)
	if ancho_total > disp.x:
		var f := disp.x / ancho_total
		alto_arriba *= f
		lado = (alto_arriba - HUECO) / 2.0
		ancho_grande = alto_arriba * 16.0 / 9.0
		ancho_total = disp.x
	var x0 := (size.x - ancho_total) / 2.0
	var y0 := 8.0 + maxf(0.0, (disp.y - alto_arriba - alto_anchas - (HUECO if hay_anchas else 0.0)) / 2.0)
	var k := 0
	var anchas: Array = tarjetas.filter(func(t): return t.get("ancha", false))
	for t in tarjetas:
		var n: Control = t.nodo
		match t.tipo:
			"seguir", "bienvenida":
				n.position = Vector2(x0, y0)
				n.size = Vector2(ancho_grande if hay_peq else ancho_total, alto_arriba)
			"disco", "usb":
				n.position = Vector2(x0 + ancho_grande + HUECO + 2 * (lado + HUECO), y0 + (0 if t.tipo == "disco" else 1) * (lado + HUECO))
				n.size = Vector2(lado, lado)
			"juego":
				n.position = Vector2(x0 + ancho_grande + HUECO + (k % 2) * (lado + HUECO), y0 + (k / 2) * (lado + HUECO))
				n.size = Vector2(200, 200)
				var base := maxf(n.size.x, n.get_combined_minimum_size().x)
				n.scale = Vector2.ONE * (lado / base)
				k += 1
			_:
				var j := anchas.find(t)
				var w := (ancho_total - HUECO * (anchas.size() - 1)) / anchas.size()
				n.position = Vector2(x0 + j * (w + HUECO), y0 + alto_arriba + HUECO)
				n.size = Vector2(w, alto_anchas)
		t["rect"] = Rect2(n.position, n.size * n.scale)
	_poner_marco()


func _marcar() -> void:
	for i in tarjetas.size():
		var t: Dictionary = tarjetas[i]
		var activa: bool = i == sel and not en_avatar
		if t.nodo is Tarjeta:
			t.nodo.seleccionar(activa)
		else:
			t.nodo.modulate = Color.WHITE
	_poner_marco()
	if app.actual == app.INICIO:
		app.titulo.text = titulo()
	app.actualizar_ayuda()


## El contorno va en el lienzo, encima del rectángulo entero de la tarjeta elegida (no dentro de
## ella: dentro de un PanelContainer heredaba sus márgenes y quedaba más pequeño que la tarjeta).
func _poner_marco() -> void:
	var t := _sel()
	var ver: bool = not en_avatar and not t.is_empty() and not (t.nodo is Tarjeta) and t.has("rect")
	_marco.visible = ver
	if ver:
		_marco.add_theme_stylebox_override("panel", Tema.seleccion(26 if t.tipo in ["seguir", "bienvenida"] else 22))
		_marco.position = t.rect.position
		_marco.size = t.rect.size
		_lienzo.move_child(_marco, -1)


func _sel() -> Dictionary:
	return tarjetas[sel] if sel < tarjetas.size() else {}


## Para el fondo con la imagen del juego: {sistema, juego} o {}.
func juego_actual() -> Dictionary:
	if pagina > 0:
		return {} if en_avatar else vista_pagina.juego_actual()
	var t := _sel()
	if en_avatar or not t.get("tipo", "") in ["juego", "seguir", "pendiente"]:
		return {}
	return {"sistema": t.sistema, "juego": t.juego}


## Disco (o USB) recién metido: se elige su tarjeta.
func elegir_disco(tipo := "disco") -> void:
	for i in tarjetas.size():
		if tarjetas[i].tipo == tipo:
			sel = i
			_marcar()
			return


# ---------- Navegación ----------

func _puntos_sin_rehacer() -> void:
	for i in _puntos.get_child_count():
		var p: Panel = _puntos.get_child(i)
		p.custom_minimum_size.x = 26 if i == pagina else 10
		p.add_theme_stylebox_override("panel", Tema.pildora(Tema.ACENTO if i == pagina else Color(Tema.TEXTO_SUAVE, 0.45), 5, 0))


func _salir_avatar() -> void:
	en_avatar = false
	app.marcar_avatar(false)
	_marcar()


## Movimiento por el mosaico: la tarjeta más cercana en esa dirección.
func mover(d: Vector2i) -> void:
	if en_avatar:
		if d.y > 0:
			_salir_avatar()
		return
	if pagina > 0:
		if not vista_pagina.mover(d) and not vista_pagina.editando:
			if d.y < 0:
				en_avatar = true
				app.marcar_avatar(true)
			elif d.x != 0:
				_pasar_a(pagina + d.x)
		return
	if tarjetas.is_empty():
		return
	var actual: Rect2 = tarjetas[sel].get("rect", Rect2())
	var c := actual.get_center()
	var mejor := -1
	var mejor_p := INF
	for i in tarjetas.size():
		if i == sel:
			continue
		var r: Rect2 = tarjetas[i].get("rect", Rect2())
		# Solo cuenta lo que está entero más allá del borde (arriba desde «Seguir jugando» no
		# son los juegos de su derecha, que empiezan a su misma altura: es el perfil).
		if (d.y < 0 and r.end.y > actual.position.y + 4) or (d.y > 0 and r.position.y < actual.end.y - 4) \
				or (d.x < 0 and r.end.x > actual.position.x + 4) or (d.x > 0 and r.position.x < actual.end.x - 4):
			continue
		var o := r.get_center() - c
		var adelante := o.x * d.x + o.y * d.y
		if adelante <= 4.0:
			continue
		var lateral := absf(o.x * d.y) + absf(o.y * d.x)
		var p := adelante + lateral * 2.0
		if p < mejor_p:
			mejor_p = p
			mejor = i
	if mejor >= 0:
		sel = mejor
		_marcar()
	elif d.x != 0:
		_pasar_a(pagina + d.x)
	elif d.y < 0:
		en_avatar = true
		app.marcar_avatar(true)
		_marcar()


func rueda(paso: int) -> void:
	if tarjetas.is_empty():
		return
	sel = wrapi(sel + paso, 0, tarjetas.size())
	_marcar()


func _abrir() -> void:
	var t := _sel()
	match t.get("tipo", ""):
		"seguir":
			app.jugar(t.sistema, t.juego, true)
		"juego", "pendiente":
			app.jugar(t.sistema, t.juego)
		"disco":
			if t.get("vacio", false):
				app.mostrar_estado("Mete un disco en el lector: juegos de PlayStation y PS2, películas o música.")
			else:
				app.abrir_disco(t.disco)
		"usb":
			if t.get("vacio", false):
				app.mostrar_estado("Conecta un pen drive o un disco duro externo y aparecerá aquí.")
			else:
				app.abrir_modal(ExploradorUsb.new(app, t.usb))
		"logro":
			app.ir_a(app.TROFEOS)
		"plaza":
			app.abrir_modal(Plaza.new(app))
		"media":
			app.ir_a(app.MEDIA)
		"streaming":
			app.jugar_streaming(t.id)
		"bienvenida":
			app.ir_a(app.JUEGOS if Config.configurado() else app.AJUSTES)


func entrada(event: InputEvent) -> bool:
	if en_avatar:
		if event.is_action_pressed("ui_accept"):
			app.abrir_perfiles()
			return true
		if event.is_action_pressed("ui_cancel"):
			_salir_avatar()
			return true
		return false
	# LT/RT: página (con una tarjeta cogida en modo editar, la lleva a la página de al lado).
	var gatillo := event.is_action_pressed("sistema_anterior") or event.is_action_pressed("sistema_siguiente")
	if gatillo and not (pagina > 0 and vista_pagina.cogida):
		_cambiar_pagina(-1 if event.is_action_pressed("sistema_anterior") else 1)
		return true
	if pagina > 0:
		var usado := vista_pagina.entrada(event)
		if usado:
			pagina = vista_pagina.indice + 1
			_puntos_sin_rehacer()
		elif event.is_action_pressed("ui_cancel"):
			pagina = 0   # B en una página tuya: vuelve a la primera
			_mostrar_pagina()
			usado = true
		return usado
	if event.is_action_pressed("reescanear"):
		# View en la página automática: a editar la primera tuya (se crea si no hay).
		var ps := InicioPaginas.cargar()
		if ps.is_empty():
			ps.append({"nombre": "Página 2", "tarjetas": []})
			InicioPaginas.guardar(ps)
		pagina = 1
		_mostrar_pagina()
		vista_pagina.editar(true)
		app.mostrar_estado("Esta página es tuya: ancla cosas con Start → «Anclar a Inicio» y colócalas aquí.")
		return true
	if event.is_action_pressed("ui_accept"):
		_abrir()
		return true
	if event.is_action_pressed("accion_y"):
		app.abrir_busqueda()
		return true
	var t := _sel()
	if not t.get("tipo", "") in ["juego", "seguir", "pendiente"]:
		return false
	if event.is_action_pressed("accion_x"):
		var queda := Pendientes.alternar(t.sistema, t.juego)
		app.mostrar_estado("%s %s «Jugar a continuación»." % [t.juego.nombre, "apuntado en" if queda else "quitado de"])
		refrescar()
		return true
	if event.is_action_pressed("filtro"):
		app.abrir_modal(MenuJuego.new(app, self, t.sistema, t.juego))
		return true
	return false


## Flecha lateral para pasar de página con el ratón.
class FlechaPagina extends Control:
	signal pulsada(paso: int)
	var paso := 1
	var _encima := false

	func _init(p_paso: int) -> void:
		paso = p_paso
		visible = false
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		mouse_entered.connect(func():
			_encima = true
			queue_redraw())
		mouse_exited.connect(func():
			_encima = false
			queue_redraw())

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			pulsada.emit(paso)

	func _draw() -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(Tema.SUPERFICIE, 0.95 if _encima else 0.7)
		sb.set_corner_radius_all(16)
		sb.shadow_color = Tema.SOMBRA
		sb.shadow_size = 6
		sb.anti_aliasing = true
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var c := size / 2.0
		var w := 9.0 * paso
		var col := Tema.ACENTO if _encima else Tema.TEXTO_SUAVE
		draw_colored_polygon(PackedVector2Array([c + Vector2(-w, -13), c + Vector2(-w, 13), c + Vector2(w, 0)]), col)
