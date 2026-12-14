class_name PaginaInicio
extends Control
## Una página de Inicio hecha por el usuario: rejilla de 6 × 3 con tarjetas de varios tamaños.
## Las tarjetas se estiran a lo ancho en pantallas anchas (ultrapanorámicas incluidas) y el arte se
## pone con ArteTarjeta (nunca deformado). Modo editar (View): A coge y suelta, la cruceta mueve,
## Y cambia el tamaño, X quita, Start encuadra el arte, LT/RT con una tarjeta cogida la lleva a la
## página de al lado. View termina.

signal cambiada                     # se ha guardado algo (para refrescar los puntos de página)

const HUECO := 18.0

var app: Node
var indice := 0                     # 0 = primera página del usuario (la 2 de Inicio)
var paginas: Array = []
var sel := 0
var editando := false
var cogida := false
var _nodos: Array = []              # un Control por tarjeta
var _arte: Dictionary = {}          # clave de imagen → [índice de tarjeta]
var _celda := Vector2(200, 160)
var _origen := Vector2.ZERO
var _aviso: Label
var _destino := -1                  # con una tarjeta cogida: la tarjeta sobre la que se soltaría
var _arte_mosaico: Dictionary = {}  # clave de imagen → [[índice de tarjeta, hueco del mosaico]]


func _init(p_app: Node) -> void:
	app = p_app
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(_colocar)
	_aviso = Tema.etiqueta(20, Tema.TEXTO_SUAVE, true)
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_aviso.set_anchors_preset(PRESET_FULL_RECT)
	_aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_aviso.custom_minimum_size.x = 300
	add_child(_aviso)


func _ready() -> void:
	app.medios.caratula_lista.connect(_on_caratula)


func pagina() -> Dictionary:
	return paginas[indice] if indice < paginas.size() else {"tarjetas": []}


func tarjetas() -> Array:
	return pagina().get("tarjetas", [])


func mostrar(p_indice: int) -> void:
	paginas = InicioPaginas.cargar()
	indice = clampi(p_indice, 0, maxi(paginas.size() - 1, 0))
	cogida = false
	sel = clampi(sel, 0, maxi(tarjetas().size() - 1, 0))
	_construir()


# ---------- Dibujo ----------

func _construir() -> void:
	for n in _nodos:
		if is_instance_valid(n):
			n.queue_free()
	_nodos.clear()
	_arte.clear()
	_arte_mosaico.clear()
	_destino = -1
	var ts := tarjetas()
	_aviso.visible = ts.is_empty()
	_aviso.text = "Esta página está vacía.\nAncla aquí juegos, consolas o apps: Start sobre cualquiera → «Anclar a Inicio»." if not editando \
		else "Página vacía. B: terminar de editar · X: borrar la página"
	if editando:
		_huecos_vacios()
	for i in ts.size():
		var n := _tarjeta(ts[i], i)
		add_child(n)
		_nodos.append(n)
	_colocar()
	for i in ts.size():
		if str(ts[i].tipo) == "juego":
			_pedir_arte(ts[i], i)   # con la tarjeta ya en su sitio (y medida)
		elif str(ts[i].tipo) == "carpeta":
			_pedir_arte_carpeta(ts[i], i)
	_marcar()


func _huecos_vacios() -> void:
	for x in InicioPaginas.COLUMNAS:
		for y in InicioPaginas.FILAS:
			var p := Panel.new()
			var s := StyleBoxFlat.new()
			s.bg_color = Color(1, 1, 1, 0.0)
			s.border_color = Color(Tema.TEXTO_SUAVE, 0.35)
			s.set_border_width_all(2)
			s.set_corner_radius_all(18)
			p.add_theme_stylebox_override("panel", s)
			p.mouse_filter = MOUSE_FILTER_IGNORE
			p.set_meta("hueco", Vector2i(x, y))
			add_child(p)
			_nodos.append(p)


func _tarjeta(t: Dictionary, i: int) -> Control:
	var p := PanelContainer.new()
	p.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var color := Tema.ACENTO
	var titulo := ""
	var icono := ""
	match str(t.tipo):
		"juego":
			color = Tema.color_sistema(str(t.sistema)).darkened(0.2)
			titulo = str(t.get("nombre", ""))
		"consola":
			color = Tema.color_sistema(str(t.sistema))
			titulo = str(Config.sistemas.get(str(t.sistema), {}).get("nombre", t.sistema))
		"app":
			color = Color("#3a4256")
			titulo = str(t.get("app", {}).get("nombre", "App"))
			icono = "app_web"
		"streaming":
			color = Color("#3a4256")
			titulo = Streaming.nombre(str(t.get("id", "")))
			icono = "streaming"
		"media":
			color = Color("#e5484d")
			titulo = "Vídeo y apps"
			icono = "play"
		"plaza":
			color = Color("#c2448f")
			titulo = "La Plaza"
			icono = "galeria"
		"carpeta":
			color = Tema.SUPERFICIE
			titulo = str(t.get("nombre", "Carpeta"))
		"musica":
			color = Color("#d9583b")
			titulo = "Música"
			icono = "app_musica"
	p.add_theme_stylebox_override("panel", Tema.caja(color, 22, 8))
	p.set_meta("i", i)
	var capa := Control.new()   # aquí va el arte (ArteTarjeta)
	capa.mouse_filter = MOUSE_FILTER_IGNORE
	capa.clip_contents = true
	p.add_child(capa)
	if str(t.tipo) == "consola":
		Emblemas.llenar(capa, str(t.sistema), _celda.y * float(t.h))
	if str(t.tipo) == "carpeta":
		_cuerpo_carpeta(p, t, titulo)
	elif icono != "":
		var c := CenterContainer.new()
		c.mouse_filter = MOUSE_FILTER_IGNORE
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = MOUSE_FILTER_IGNORE
		c.add_child(v)
		var ic := Tema.icono(icono, 46, Color.WHITE)
		ic.size_flags_horizontal = SIZE_SHRINK_CENTER
		v.add_child(ic)
		var l := Tema.etiqueta(18, Color.WHITE, true)
		l.text = titulo
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		p.add_child(c)
	elif str(t.tipo) == "juego":
		# Abajo, sombra y el nombre (cuando haya logos del juego, irá su logo).
		var sombra := TextureRect.new()
		var gr := Gradient.new()
		gr.set_color(0, Color(0, 0, 0, 0))
		gr.set_color(1, Color(0.03, 0.03, 0.08, 0.8))
		var gt := GradientTexture2D.new()
		gt.gradient = gr
		gt.fill_from = Vector2(0.5, 0.45)
		gt.fill_to = Vector2(0.5, 1.0)
		sombra.texture = gt
		sombra.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sombra.stretch_mode = TextureRect.STRETCH_SCALE
		sombra.mouse_filter = MOUSE_FILTER_IGNORE
		p.add_child(sombra)
		var m := MarginContainer.new()
		for lado in ["left", "right", "top", "bottom"]:
			m.add_theme_constant_override("margin_" + lado, 14)
		m.mouse_filter = MOUSE_FILTER_IGNORE
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_END
		v.mouse_filter = MOUSE_FILTER_IGNORE
		m.add_child(v)
		var l := Tema.etiqueta(22 if int(t.w) * int(t.h) >= 4 else 15, Color.WHITE, true)
		l.text = titulo
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.clip_text = true
		l.add_theme_constant_override("outline_size", 4)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.4))
		v.add_child(l)
		p.add_child(m)
	elif str(t.tipo) == "consola":
		var m := MarginContainer.new()
		for lado in ["left", "right", "top", "bottom"]:
			m.add_theme_constant_override("margin_" + lado, 12)
		m.mouse_filter = MOUSE_FILTER_IGNORE
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_END
		v.mouse_filter = MOUSE_FILTER_IGNORE
		m.add_child(v)
		var l := Tema.etiqueta(15, Color.WHITE, true)
		l.text = titulo
		l.add_theme_constant_override("outline_size", 4)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.45))
		v.add_child(l)
		p.add_child(m)
	Tema.clicable(p, func():
		if sel == i and not editando:
			_abrir()
		else:
			sel = i
			_marcar())
	return p


## Arte de un juego según la forma de su tarjeta: encuadre propio → banner/héroe (ancha) o caja
## (alta) o icono (cuadrada) → lo que haya.
func _pedir_arte(t: Dictionary, i: int) -> void:
	var juego := _juego(t)
	var sistema := str(t.sistema)
	var propio: String = app.medios.arte_propio(sistema, juego, "tarjeta_%dx%d" % [int(t.w), int(t.h)])
	if propio != "":
		_cargar_propio(propio, i)
		return
	# Por la forma real en pantalla (en una ultrapanorámica un 2×2 ya es apaisado).
	var prop := (_celda.x * int(t.w) + HUECO * (int(t.w) - 1)) / maxf(1.0, _celda.y * int(t.h) + HUECO * (int(t.h) - 1))
	var orden: Array = ["icon", "cover", "hero"]
	if prop > 1.3:
		orden = ["banner", "hero", "cover", "icon"]
	elif prop < 0.8:
		orden = ["cover", "icon", "hero"]
	for tipo in orden:
		var clave := Medios.clave_de(sistema, juego, tipo)
		if not _arte.has(clave):
			_arte[clave] = []
		_arte[clave].append(i)
		var tex: Texture2D = app.medios.textura(clave)
		if tex:
			_poner_arte(i, tex)
			return
	for tipo in orden:
		app.medios.pedir(sistema, juego, tipo)


## Carpeta: con mosaico, tarjeta clara con las carátulas y el nombre debajo; con la carátula de un
## juego o una imagen propia, el arte a sangre (en la capa) y el nombre encima, como un juego.
func _cuerpo_carpeta(p: PanelContainer, t: Dictionary, titulo: String) -> void:
	var js: Array = t.get("juegos", [])
	var cuenta := PanelContainer.new()
	cuenta.add_theme_stylebox_override("panel", Tema.pildora(Tema.ACENTO, 10, 3))
	cuenta.size_flags_horizontal = SIZE_SHRINK_END
	cuenta.size_flags_vertical = SIZE_SHRINK_CENTER
	var nc := Tema.etiqueta(13, Color.WHITE, true)
	nc.text = str(js.size())
	cuenta.add_child(nc)
	var m := MarginContainer.new()
	m.mouse_filter = MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 8)
	m.add_child(v)
	var fila := HBoxContainer.new()
	fila.mouse_filter = MOUSE_FILTER_IGNORE
	var l := Tema.etiqueta(18 if int(t.w) * int(t.h) >= 4 else 14, Tema.TEXTO, true)
	l.text = titulo
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text = true
	fila.add_child(l)
	fila.add_child(cuenta)
	if str(t.get("arte", "mosaico")) == "mosaico":
		for lado in ["left", "right", "top", "bottom"]:
			m.add_theme_constant_override("margin_" + lado, 12)
		var mos := MosaicoCarpeta.new()
		mos.set_anchors_preset(PRESET_TOP_LEFT)
		mos.size_flags_vertical = SIZE_EXPAND_FILL
		var colores: Array = []
		for j in js.slice(0, 4):
			colores.append(Tema.color_sistema(str(j.sistema)).darkened(0.15))
		mos.poner_colores(colores)
		v.add_child(mos)
		v.add_child(fila)
		p.set_meta("mosaico", mos)
	else:
		for lado in ["left", "right", "top", "bottom"]:
			m.add_theme_constant_override("margin_" + lado, 14)
		p.add_theme_stylebox_override("panel", Tema.caja(Tema.TEXTO, 22, 8))
		var sombra := TextureRect.new()
		var gr := Gradient.new()
		gr.set_color(0, Color(0, 0, 0, 0))
		gr.set_color(1, Color(0.03, 0.03, 0.08, 0.8))
		var gt := GradientTexture2D.new()
		gt.gradient = gr
		gt.fill_from = Vector2(0.5, 0.45)
		gt.fill_to = Vector2(0.5, 1.0)
		sombra.texture = gt
		sombra.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sombra.stretch_mode = TextureRect.STRETCH_SCALE
		sombra.mouse_filter = MOUSE_FILTER_IGNORE
		p.add_child(sombra)
		v.alignment = BoxContainer.ALIGNMENT_END
		l.add_theme_color_override("font_color", Color.WHITE)
		l.add_theme_constant_override("outline_size", 4)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.4))
		v.add_child(fila)
	p.add_child(m)


func _pedir_arte_carpeta(t: Dictionary, i: int) -> void:
	var js: Array = t.get("juegos", [])
	match str(t.get("arte", "mosaico")):
		"juego":
			var k := clampi(int(t.get("arte_juego", 0)), 0, maxi(js.size() - 1, 0))
			if js.is_empty():
				return
			var j: Dictionary = js[k]
			_pedir_arte({"sistema": j.sistema, "ruta": j.ruta, "nombre": j.get("nombre", ""), "w": t.w, "h": t.h}, i)
		"imagen":
			var ruta := str(t.get("arte_ruta", ""))
			if FileAccess.file_exists(ruta):
				_cargar_propio(ruta, i)
		_:
			var n := _nodo(i)
			if n == null or not n.has_meta("mosaico"):
				return
			var mos: MosaicoCarpeta = n.get_meta("mosaico")
			for k in mini(js.size(), 4):
				var j: Dictionary = js[k]
				var juego := _juego(j)
				var puesto := false
				for tipo in ["cover", "icon"]:
					var clave := Medios.clave_de(str(j.sistema), juego, tipo)
					if not _arte_mosaico.has(clave):
						_arte_mosaico[clave] = []
					_arte_mosaico[clave].append([i, k])
					var tex: Texture2D = app.medios.textura(clave)
					if tex and not puesto:
						mos.poner(k, tex)
						puesto = true
				if not puesto:
					app.medios.pedir(str(j.sistema), juego, "cover")
					app.medios.pedir(str(j.sistema), juego, "icon")


func _cargar_propio(ruta: String, i: int) -> void:
	var res := {}
	var tarea := WorkerThreadPool.add_task(func(): res["img"] = Image.load_from_file(ruta))
	while not WorkerThreadPool.is_task_completed(tarea):
		await get_tree().process_frame
		if not is_instance_valid(self):
			WorkerThreadPool.wait_for_task_completion(tarea)
			return
	WorkerThreadPool.wait_for_task_completion(tarea)
	if res.get("img") != null:
		_poner_arte(i, ImageTexture.create_from_image(res.img))


func _poner_arte(i: int, tex: Texture2D) -> void:
	var n := _nodo(i)
	if n == null:
		return
	n.set_meta("arte", tex)
	var t: Dictionary = tarjetas()[i]
	var prop := (_celda.x * int(t.w) + HUECO * (int(t.w) - 1)) / maxf(1.0, _celda.y * int(t.h) + HUECO * (int(t.h) - 1))
	ArteTarjeta.poner(n.get_child(0), tex, prop)


func _on_caratula(clave: String, tex: Texture2D) -> void:
	for i in _arte.get(clave, []):
		var n := _nodo(i)
		if n and not n.has_meta("arte"):
			_poner_arte(i, tex)
	for par in _arte_mosaico.get(clave, []):
		var n := _nodo(par[0])
		if n and n.has_meta("mosaico"):
			var mos: MosaicoCarpeta = n.get_meta("mosaico")
			if mos.texturas[par[1]] == null:
				mos.poner(par[1], tex)


func _nodo(i: int) -> Control:
	for n in _nodos:
		if is_instance_valid(n) and n.has_meta("i") and int(n.get_meta("i")) == i:
			return n
	return null


static func _juego(t: Dictionary) -> Dictionary:
	var j := Indice.buscar(str(t.sistema), str(t.ruta))
	if j.is_empty():
		j = {"nombre": str(t.get("nombre", "")), "ruta": str(t.ruta), "archivo": str(t.ruta).get_file()}
	return j


# ---------- Colocación ----------

func _colocar() -> void:
	if size.x < 10:
		return
	var cols := InicioPaginas.COLUMNAS
	var filas := InicioPaginas.FILAS
	var alto := size.y - 44
	var ch := (alto - HUECO * (filas - 1)) / filas
	# A lo ancho se estiran hasta 1,8 veces su alto: en ultrapanorámicas no queda un bloque perdido en medio.
	var cw := clampf((size.x - 80 - HUECO * (cols - 1)) / cols, ch * 0.9, ch * 1.8)
	_celda = Vector2(cw, ch)
	var ancho := cw * cols + HUECO * (cols - 1)
	_origen = Vector2((size.x - ancho) / 2.0, 6)
	for n in _nodos:
		if not is_instance_valid(n):
			continue
		if n.has_meta("hueco"):
			var hv: Vector2i = n.get_meta("hueco")
			n.position = _origen + Vector2(hv.x * (cw + HUECO), hv.y * (ch + HUECO))
			n.size = _celda
			continue
		var t: Dictionary = tarjetas()[int(n.get_meta("i"))]
		n.position = _origen + Vector2(int(t.x) * (cw + HUECO), int(t.y) * (ch + HUECO))
		n.size = Vector2(cw * int(t.w) + HUECO * (int(t.w) - 1), ch * int(t.h) + HUECO * (int(t.h) - 1))
		if n.has_meta("arte"):
			_poner_arte(int(n.get_meta("i")), n.get_meta("arte"))


func _marcar() -> void:
	for n in _nodos:
		if not is_instance_valid(n) or not n.has_meta("i"):
			continue
		var i := int(n.get_meta("i"))
		var activa := i == sel
		var marco: Panel = n.get_meta("marco") if n.has_meta("marco") else null
		if marco == null:
			marco = Panel.new()
			marco.set_anchors_preset(PRESET_FULL_RECT)
			marco.mouse_filter = MOUSE_FILTER_IGNORE
			marco.z_index = 1
			n.add_child(marco)
			n.set_meta("marco", marco)
		var s := Tema.seleccion(22)
		if cogida and activa:
			s.border_color = Color("#f08a24")
			s.shadow_color = Color("#f08a24", 0.4)
		var destino := cogida and i == _destino
		if destino:
			s.border_color = Color("#2fa36b")
			s.shadow_color = Color("#2fa36b", 0.45)
		marco.add_theme_stylebox_override("panel", s)
		marco.visible = activa or destino
		n.rotation_degrees = (0.6 if i % 2 == 0 else -0.6) if editando and not activa else 0.0
		n.pivot_offset = n.size / 2
		n.z_index = 2 if activa and cogida else 0
	app.actualizar_ayuda()


# ---------- Navegación y edición ----------

## Devuelve false si no hay tarjeta en esa dirección (para que Inicio suba al avatar).
func mover(d: Vector2i) -> bool:
	var ts := tarjetas()
	if ts.is_empty():
		return false
	if editando and cogida:
		var t: Dictionary = ts[sel]
		var nx := int(t.x) + d.x
		var ny := int(t.y) + d.y
		if InicioPaginas.cabe(pagina(), nx, ny, int(t.w), int(t.h), sel):
			t.x = nx
			t.y = ny
			_destino = -1
			_colocar()
			_marcar()
		elif str(t.tipo) in ["juego", "carpeta"]:
			# No cabe: si en esa dirección hay un juego o una carpeta, se ofrece soltarlo encima.
			var celda := Vector2i(nx + (int(t.w) - 1 if d.x > 0 else 0), ny + (int(t.h) - 1 if d.y > 0 else 0))
			var otra := _tarjeta_en(celda, sel)
			if otra >= 0 and str(ts[otra].tipo) in ["juego", "carpeta"] and not (str(t.tipo) == "carpeta" and str(ts[otra].tipo) == "juego"):
				_destino = otra
				_marcar()
				app.mostrar_estado("A: meter «%s» en %s" % [str(t.get("nombre", "")),
					"la carpeta «%s»" % str(ts[otra].get("nombre", "")) if str(ts[otra].tipo) == "carpeta" else "una carpeta nueva con «%s»" % str(ts[otra].get("nombre", ""))])
		return true
	var a: Dictionary = ts[sel]
	var c := Vector2(int(a.x) + int(a.w) / 2.0, int(a.y) + int(a.h) / 2.0)
	var mejor := -1
	var mejor_p := INF
	for i in ts.size():
		if i == sel:
			continue
		var b: Dictionary = ts[i]
		var o := Vector2(int(b.x) + int(b.w) / 2.0, int(b.y) + int(b.h) / 2.0) - c
		var adelante := o.x * d.x + o.y * d.y
		if adelante <= 0.01:
			continue
		var p := adelante + (absf(o.x * d.y) + absf(o.y * d.x)) * 2.0
		if p < mejor_p:
			mejor_p = p
			mejor = i
	if mejor < 0:
		return false
	sel = mejor
	_marcar()
	return true


func entrada(event: InputEvent) -> bool:
	if event.is_action_pressed("reescanear"):
		editar(not editando)
		return true
	if not editando:
		if event.is_action_pressed("ui_accept"):
			_abrir()
			return true
		if event.is_action_pressed("filtro") and sel < tarjetas().size() and str(tarjetas()[sel].tipo) == "carpeta":
			_abrir()
			return true
		if event.is_action_pressed("filtro") and sel < tarjetas().size() and str(tarjetas()[sel].tipo) == "juego":
			var t: Dictionary = tarjetas()[sel]
			app.abrir_modal(MenuJuego.new(app, self, str(t.sistema), _juego(t)))
			return true
		return false
	var ts := tarjetas()
	if event.is_action_pressed("ui_cancel"):
		if cogida:
			cogida = false
			_destino = -1
			_guardar()
			_marcar()
		else:
			editar(false)
		return true
	if ts.is_empty():
		if event.is_action_pressed("accion_x"):
			paginas.remove_at(indice)
			InicioPaginas.guardar(paginas)
			editando = false
			cambiada.emit()
		return true
	if event.is_action_pressed("ui_accept"):
		if cogida and _destino >= 0:
			_juntar(sel, _destino)
			return true
		cogida = not cogida
		_destino = -1
		if not cogida:
			_guardar()
		_marcar()
		return true
	if event.is_action_pressed("accion_y"):
		_cambiar_tamano()
		return true
	if event.is_action_pressed("accion_x"):
		ts.remove_at(sel)
		sel = clampi(sel, 0, maxi(ts.size() - 1, 0))
		cogida = false
		_guardar()
		_construir()
		return true
	if event.is_action_pressed("filtro") and str(ts[sel].tipo) == "carpeta" and not cogida:
		_abrir()
		return true
	if event.is_action_pressed("filtro") and str(ts[sel].tipo) == "juego":
		var t: Dictionary = ts[sel]
		var prop := (_celda.x * int(t.w) + HUECO * (int(t.w) - 1)) / maxf(1.0, _celda.y * int(t.h) + HUECO * (int(t.h) - 1))
		var ed := EditorArte.new(app, str(t.sistema), _juego(t), "tarjeta_%dx%d" % [int(t.w), int(t.h)], prop)
		ed.guardado.connect(func(): _construir())
		app.abrir_modal(ed)
		return true
	if cogida and (event.is_action_pressed("sistema_anterior") or event.is_action_pressed("sistema_siguiente")):
		_llevar_a(indice + (-1 if event.is_action_pressed("sistema_anterior") else 1))
		return true
	return true   # en modo editar, nada más se escapa


## Índice de la tarjeta que ocupa esa celda (sin contar `ignorar`) o -1.
func _tarjeta_en(celda: Vector2i, ignorar: int) -> int:
	var ts := tarjetas()
	for i in ts.size():
		if i == ignorar:
			continue
		var t: Dictionary = ts[i]
		if celda.x >= int(t.x) and celda.x < int(t.x) + int(t.w) and celda.y >= int(t.y) and celda.y < int(t.y) + int(t.h):
			return i
	return -1


## Suelta la tarjeta `a` sobre `b`: juego sobre juego hace una carpeta nueva en el sitio de `b`;
## juego (o carpeta) sobre carpeta mete sus juegos en ella.
func _juntar(a: int, b: int) -> void:
	var ts := tarjetas()
	var ta: Dictionary = ts[a]
	var tb: Dictionary = ts[b]
	var llevar: Array = ta.get("juegos", []) if str(ta.tipo) == "carpeta" \
		else [{"sistema": str(ta.sistema), "ruta": str(ta.ruta), "nombre": str(ta.get("nombre", ""))}]
	var carpeta: Dictionary
	if str(tb.tipo) == "carpeta":
		carpeta = tb
	else:
		carpeta = {"tipo": "carpeta", "id": "c%d" % Time.get_unix_time_from_system(), "nombre": "Carpeta nueva",
			"arte": "mosaico", "juegos": [{"sistema": str(tb.sistema), "ruta": str(tb.ruta), "nombre": str(tb.get("nombre", ""))}],
			"x": tb.x, "y": tb.y, "w": tb.w, "h": tb.h}
		ts[b] = carpeta
	if not carpeta.has("juegos"):
		carpeta.juegos = []
	for j in llevar:
		if not InicioPaginas.en_carpeta(carpeta, str(j.sistema), str(j.ruta)):
			carpeta.juegos.append(j)
	ts.remove_at(a)
	sel = b if b < a else b - 1
	cogida = false
	_destino = -1
	_guardar()
	_construir()
	if str(carpeta.get("nombre", "")) == "Carpeta nueva":
		var tec: TecladoPantalla = app.escribir("Nombre de la carpeta", "")
		tec.aceptado.connect(func(texto: String):
			if texto.strip_edges() != "":
				carpeta.nombre = texto.strip_edges()
				_guardar()
				_construir())
	else:
		app.mostrar_estado("Dentro de «%s» (%d juegos)." % [str(carpeta.nombre), carpeta.juegos.size()])


func editar(si: bool) -> void:
	editando = si
	cogida = false
	if not si:
		_guardar()
	_construir()


func _cambiar_tamano() -> void:
	var t: Dictionary = tarjetas()[sel]
	var actual := InicioPaginas.TAMANOS.find(Vector2i(int(t.w), int(t.h)))
	for k in range(1, InicioPaginas.TAMANOS.size() + 1):
		var tm: Vector2i = InicioPaginas.TAMANOS[(actual + k) % InicioPaginas.TAMANOS.size()]
		# Se intenta en su sitio y, si no cabe, corriéndola hacia arriba o la izquierda.
		for off in [Vector2i.ZERO, Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(-2, 0), Vector2i(0, -2)]:
			var x: int = int(t.x) + off.x
			var y: int = int(t.y) + off.y
			if InicioPaginas.cabe(pagina(), x, y, tm.x, tm.y, sel):
				t.x = x
				t.y = y
				t.w = tm.x
				t.h = tm.y
				_guardar()
				_construir()
				app.mostrar_estado("Tamaño %d×%d" % [tm.x, tm.y])
				return
	app.mostrar_estado("No hay sitio para hacerla más grande aquí.", true)


func _llevar_a(destino: int) -> void:
	if destino < 0:
		app.mostrar_estado("La primera página es automática: no se puede llevar ahí.", true)
		return
	var t: Dictionary = tarjetas()[sel]
	if destino >= paginas.size():
		if paginas.size() >= InicioPaginas.MAX_PAGINAS:
			return
		paginas.append({"nombre": "Página %d" % (paginas.size() + 2), "tarjetas": []})
	var h := InicioPaginas.hueco(paginas[destino], int(t.w), int(t.h))
	if h.x < 0:
		app.mostrar_estado("En esa página no cabe.", true)
		return
	tarjetas().remove_at(sel)
	t.x = h.x
	t.y = h.y
	paginas[destino].tarjetas.append(t)
	indice = destino
	sel = paginas[destino].tarjetas.size() - 1
	_guardar()
	cambiada.emit()
	_construir()


func _guardar() -> void:
	InicioPaginas.guardar(paginas)
	cambiada.emit()


func _abrir() -> void:
	if sel >= tarjetas().size():
		return
	var t: Dictionary = tarjetas()[sel]
	match str(t.tipo):
		"juego":
			app.jugar(str(t.sistema), _juego(t))
		"consola":
			app.abrir_sistema(str(t.sistema))
		"app":
			app.abrir_app_media(t.app)
		"streaming":
			app.jugar_streaming(str(t.id))
		"media":
			app.ir_a(app.MEDIA)
		"plaza":
			app.abrir_modal(Plaza.new(app))
		"carpeta":
			app.abrir_modal(VentanaCarpeta.new(app, self, sel))
		"musica":
			app.abrir_musica()


## Para el fondo con la imagen del juego (como en la primera página).
func juego_actual() -> Dictionary:
	if sel >= tarjetas().size() or str(tarjetas()[sel].tipo) != "juego":
		return {}
	var t: Dictionary = tarjetas()[sel]
	return {"sistema": str(t.sistema), "juego": _juego(t)}


func titulo() -> String:
	if sel < tarjetas().size():
		var t: Dictionary = tarjetas()[sel]
		match str(t.tipo):
			"juego": return str(t.get("nombre", ""))
			"consola": return str(Config.sistemas.get(str(t.sistema), {}).get("nombre", ""))
			"carpeta": return str(t.get("nombre", "Carpeta"))
	return str(pagina().get("nombre", "Inicio"))


func ayuda() -> Array:
	if editando:
		if tarjetas().is_empty():
			return [["B", "Terminar"], ["X", "Borrar la página"]]
		if cogida:
			return [["✥", "Mover"], ["LT/RT", "Otra página"], ["Y", "Tamaño"], ["A", "Soltar"]]
		return [["B", "Terminar"], ["Y", "Tamaño"], ["X", "Quitar"], ["Start", "Encuadre"], ["View", "Terminar"], ["A", "Coger"]]
	return [["B", "Salir"], ["LT/RT", "Página"], ["View", "Editar"], ["Start", "Opciones"], ["A", "Abrir"]]
