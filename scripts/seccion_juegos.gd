class_name SeccionJuegos
extends Seccion
## Juegos en un solo nivel: arriba la tira de consolas (sus iconos) y debajo sus juegos, en vista
## «juego» (el elegido a toda pantalla con sus tarjetas: VistaJuego), «carrusel» o «cuadrícula».
## View/Select alterna la vista (se recuerda). Cambiar de consola: LT/RT, o ▲ hasta la tira y ◀▶,
## o clic en su icono. Se recuerda la última consola.
## A: jugar · X: favorito · Y: ficha · Start: opciones del juego · B: Inicio

const SEP := 26
const ALTO_BARRA := 76
const VISTAS := ["juego", "columna", "carrusel", "cuadricula"]
const NOMBRES_VISTA := {"juego": "Juego (tarjetas)", "columna": "Columna", "carrusel": "Carrusel (portátil)", "cuadricula": "Cuadrícula (sobremesa)"}
const ICONO_BARRA := 52.0
const ICONO_BARRA_ACTIVO := 64.0
const FILTROS := ["todos", "favoritos", "jugados", "sin_jugar", "ocultos"]
const NOMBRES_FILTRO := {"todos": "Todos", "favoritos": "Favoritos", "jugados": "Jugados", "sin_jugar": "Sin jugar", "ocultos": "Ocultos"}

var ids_sistemas: Array = []
var indice_sistema := 0
var cargado := false             # ¿se ha abierto ya algún sistema?
var en_barra := false            # cuadrícula: el foco está en la barra de sistemas
var juegos: Array = []           # los que se ven (con el filtro aplicado)
var juegos_todos: Array = []     # todos los del sistema
var tarjetas: Array = []         # una por juego (null si aún no existe: solo se crean las de cerca)
var clave_a_indice: Dictionary = {}
var saga_abierta := ""           # carpeta de saga abierta ("" = todas)
var _mosaico_de: Dictionary = {} # clave de imagen → [índice de tarjeta, hueco] (carpetas de saga)
var seleccion := 0
var columnas := 1

var hilo: Thread
var reescaneo_pendiente := false
var tween_scroll: Tween

# Nodos
var lista: ListaVertical          # sistemas o juegos (vista lista)
var panel_info: VBoxContainer
var info_nombre: Label
var info_pildoras: HFlowContainer
var info_caja: Panel              # caja (cover) del juego seleccionado, vista lista
var info_capturas: HBoxContainer  # últimas capturas del juego elegido
var _miniaturas: Dictionary = {}  # ruta → Texture2D
var _turno_capturas := 0
var info_caja_img: TextureRect
var scroll: ScrollContainer       # vista cuadrícula
var grid: Control                 # lienzo de la cuadrícula (tarjetas colocadas a mano, virtual)
var vacio: Label
var barra: Control                # tira de consolas (iconos)
var vista_juego: VistaJuego       # vista «juego»
var chip_filtro: PanelContainer
var chip_texto: Label
var selector: SelectorConsolas    # Biblioteca · elegir consola (pantalla de entrada)
var en_consolas := true


func _init(p_app: Node) -> void:
	super(p_app)
	lista = ListaVertical.new()
	lista.set_anchors_preset(PRESET_FULL_RECT)
	lista.offset_top = ALTO_BARRA
	add_child(lista)

	vista_juego = VistaJuego.new(p_app, self)
	vista_juego.offset_top = ALTO_BARRA
	vista_juego.visible = false
	add_child(vista_juego)

	barra = Control.new()
	barra.set_anchors_preset(PRESET_TOP_WIDE)
	barra.custom_minimum_size.y = ALTO_BARRA
	barra.size.y = ALTO_BARRA
	barra.clip_contents = true
	barra.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(barra)

	# Panel de información a la derecha de la lista.
	panel_info = VBoxContainer.new()
	panel_info.position = Vector2(lista.x_centro + ListaVertical.GRANDE / 2 + 40, 0)
	panel_info.add_theme_constant_override("separation", 12)
	add_child(panel_info)
	info_nombre = Tema.etiqueta(40, Tema.TEXTO, true)
	info_nombre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_nombre.custom_minimum_size.x = 560
	panel_info.add_child(info_nombre)
	info_pildoras = HFlowContainer.new()
	info_pildoras.add_theme_constant_override("h_separation", 10)
	info_pildoras.add_theme_constant_override("v_separation", 8)
	info_pildoras.custom_minimum_size.x = 560
	panel_info.add_child(info_pildoras)

	info_capturas = HBoxContainer.new()
	info_capturas.add_theme_constant_override("separation", 10)
	panel_info.add_child(info_capturas)
	info_caja = Panel.new()
	info_caja.add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE, Tema.RADIO, 12))
	info_caja.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	info_caja.size = Vector2(170, 255)
	info_caja_img = TextureRect.new()
	info_caja_img.set_anchors_preset(PRESET_FULL_RECT)
	info_caja_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	info_caja_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	info_caja.add_child(info_caja_img)
	add_child(info_caja)

	# Vista cuadrícula.
	scroll = ScrollContainer.new()
	scroll.set_anchors_preset(PRESET_FULL_RECT)
	scroll.offset_top = ALTO_BARRA
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.focus_mode = FOCUS_NONE
	scroll.resized.connect(_recalcular_columnas)
	scroll.get_v_scroll_bar().value_changed.connect(func(_v): _sincronizar_cuadricula(); _pedir_visibles())
	add_child(scroll)
	var relleno := MarginContainer.new()
	relleno.size_flags_horizontal = SIZE_EXPAND_FILL
	for lado in ["left", "right", "top", "bottom"]:
		relleno.add_theme_constant_override("margin_" + lado, SEP)
	scroll.add_child(relleno)
	grid = Control.new()
	grid.size_flags_horizontal = SIZE_SHRINK_CENTER
	grid.mouse_filter = MOUSE_FILTER_IGNORE
	relleno.add_child(grid)

	vacio = Tema.etiqueta(22, Tema.TEXTO_SUAVE, true)
	vacio.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	vacio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vacio.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vacio.visible = false
	add_child(vacio)

	chip_filtro = PanelContainer.new()
	chip_filtro.add_theme_stylebox_override("panel", Tema.pildora(Tema.SUPERFICIE, 16, 6))
	chip_texto = Tema.etiqueta(16, Tema.TEXTO, true)
	chip_filtro.add_child(chip_texto)
	chip_filtro.visible = false
	add_child(chip_filtro)

	resized.connect(_recolocar_info)
	resized.connect(func(): if not en_consolas and ids_sistemas.size() > 0: _construir_barra())
	selector = SelectorConsolas.new(p_app)
	selector.visible = false
	add_child(selector)
	selector.elegida.connect(func(id: String): _entrar_consola(id))


var _reloj_sistema: Timer
var _ultimo_cambio_ms := -100000


func _ready() -> void:
	_reloj_sistema = Timer.new()
	_reloj_sistema.one_shot = true
	_reloj_sistema.wait_time = 0.18
	_reloj_sistema.timeout.connect(func(): abrir_sistema(_sistema_actual()))
	add_child(_reloj_sistema)
	app.medios.caratula_lista.connect(_on_caratula)
	lista.pulsada.connect(_on_lista_pulsada)
	app.favoritos_cambiados.connect(_actualizar_favoritos)
	ids_sistemas = Config.ids_sistemas()
	indice_sistema = maxi(ids_sistemas.find(_sistema_inicial()), 0)


## El último sistema abierto; si no, el primero con juegos.
func _sistema_inicial() -> String:
	var guardado := str(Config.obtener(["interfaz", "sistema_juegos"], ""))
	if guardado in ids_sistemas:
		return guardado
	for id in ids_sistemas:
		if Indice.cuantos(id) > 0:
			return id
	return "gba"


func al_mostrar() -> void:
	if en_consolas:
		_mostrar_consolas()
		return
	if not cargado:
		abrir_sistema(_sistema_actual())
	else:
		_pedir_visibles.call_deferred()


## Biblioteca · elegir consola (B desde el catálogo, o al entrar desde el dock).
func _mostrar_consolas() -> void:
	en_consolas = true
	for n in [lista, scroll, panel_info, info_caja, barra, chip_filtro, vacio, vista_juego]:
		n.visible = false
	selector.visible = true
	selector.preparar(_sistema_actual() if cargado else _sistema_inicial())
	app.actualizar_ayuda()


func _entrar_consola(id: String) -> void:
	en_consolas = false
	selector.visible = false
	barra.visible = true
	abrir_sistema(id)
	app.actualizar_ayuda()


func filtro() -> String:
	var f: String = str(Config.obtener(["interfaz", "filtro_juegos"], "todos"))
	if f.begins_with("genero:") or f.begins_with("saga:"):
		return f if f in filtros_disponibles() else "todos"
	return f if f in FILTROS else "todos"


## Los filtros de siempre y, con los datos de libretro o iiDB, uno por género y por saga de esta consola.
func filtros_disponibles() -> Array:
	var res: Array = FILTROS.duplicate()
	var id := _sistema_actual()
	if id == "":
		return res
	var generos := {}
	var sagas := {}
	for j in juegos_todos:
		var d: Dictionary = app.medios.info(id, j)
		for g in str(d.get("genre", "")).split("/", false):
			generos[g.strip_edges()] = true
		if str(d.get("franchise", "")) != "":
			sagas[str(d.franchise)] = true
	var g_ord := generos.keys()
	g_ord.sort()
	var s_ord := sagas.keys()
	s_ord.sort()
	for g in g_ord:
		res.append("genero:" + g)
	for s in s_ord:
		res.append("saga:" + s)
	return res


static func nombre_filtro(f: String) -> String:
	if f.begins_with("genero:"):
		return "Género: " + f.trim_prefix("genero:")
	if f.begins_with("saga:"):
		return "Saga: " + f.trim_prefix("saga:")
	return str(NOMBRES_FILTRO.get(f, f))


func agrupar_sagas() -> bool:
	return str(Config.obtener(["interfaz", "sagas"], "si")) == "si"


## Filtro + carpetas de sagas (o solo la saga abierta).
func _filtrar(lista: Array) -> Array:
	var base := _filtrar_base(lista)
	if not agrupar_sagas():
		return base
	var id := _sistema_actual()
	if saga_abierta != "":
		var mapa := Sagas.de(id, juegos_todos)
		var dentro := base.filter(func(j): return mapa.get(j.ruta, "") == saga_abierta)
		if not dentro.is_empty():
			return dentro
		saga_abierta = ""
	return Sagas.agrupar(id, base, juegos_todos)


func _filtrar_base(lista: Array) -> Array:
	var f := filtro()
	var id := _sistema_actual()
	# Nombres propios y ocultos (Opciones del juego).
	lista = AjustesJuego.aplicar(id, lista)
	if f == "ocultos":
		return lista.filter(func(j): return AjustesJuego.oculto(id, j))
	lista = lista.filter(func(j): return not AjustesJuego.oculto(id, j))
	if f == "todos":
		return lista
	if f.begins_with("genero:"):
		var g := f.trim_prefix("genero:")
		return lista.filter(func(j): return g in Array(str(app.medios.info(id, j).get("genre", "")).split("/", false)).map(func(x): return str(x).strip_edges()))
	if f.begins_with("saga:"):
		var sg := f.trim_prefix("saga:")
		return lista.filter(func(j): return str(app.medios.info(id, j).get("franchise", "")) == sg)
	var jugados := {}
	if f != "favoritos":
		for r in Actividad.cargar():
			if r.sistema == id:
				jugados[r.juego] = true
	var res: Array = []
	for j in lista:
		var vale: bool
		if f == "favoritos":
			vale = Favoritos.es_favorito(id, j.ruta)
		elif f == "jugados":
			vale = jugados.has(j.ruta)
		else:
			vale = not jugados.has(j.ruta)
		if vale:
			res.append(j)
	return res


## Vuelve a aplicar el filtro manteniendo el juego seleccionado si sigue visible.
func _refiltrar() -> void:
	var ruta_sel: String = juegos[seleccion].ruta if seleccion < juegos.size() else ""
	juegos = _filtrar(juegos_todos)
	seleccion = 0
	for i in juegos.size():
		if juegos[i].ruta == ruta_sel:
			seleccion = i
			break
	_construir_juegos()


## Menú rápido: pide el arte que falte (caja, icono, fondo y logo) de los juegos de esta consola o de
## todas. Va a la cola de descargas de Medios (en segundo plano, con su ritmo). Devuelve cuántos juegos.
func bajar_arte_que_falta(todas: bool) -> int:
	var ids: Array = Config.ids_con_juegos() if todas else [_sistema_actual()]
	var n := 0
	for id in ids:
		var lista: Array = juegos_todos if id == _sistema_actual() else Indice.cargar(id)
		for j in lista:
			if j.has("miembros"):
				continue
			for tipo in ["icon", "hero", "logo"]:
				app.medios.pedir(id, j, tipo)
			n += 1
	return n


## «Juego» y «Columna» son la misma vista (VistaJuego), con la fila en horizontal o en vertical.
func _vista_juego() -> bool:
	return vista() in ["juego", "columna"]


func vista() -> String:
	var v: String = str(Config.obtener(["interfaz", "vista_juegos"], "juego"))
	return v if v in VISTAS else "juego"   # «lista» (columna XMB) de antes → «juego»


## Para el fondo con la imagen del juego (en una saga, la de su primer juego).
func juego_actual() -> Dictionary:
	if en_barra and not en_consolas:
		return {"sistema": _sistema_actual()}   # en la tira: el fondo es el de la consola
	if en_consolas or seleccion >= juegos.size():
		return {}
	var j: Dictionary = juegos[seleccion]
	return {"sistema": _sistema_actual(), "juego": j.miembros[0] if j.has("saga") else j}


func _es_saga(i: int) -> bool:
	return i < juegos.size() and juegos[i].has("saga")


func _abrir_saga(nombre: String) -> void:
	saga_abierta = nombre
	juegos = _filtrar(juegos_todos)
	seleccion = 0
	_construir_juegos()


func _cerrar_saga() -> void:
	var antes := saga_abierta
	saga_abierta = ""
	juegos = _filtrar(juegos_todos)
	seleccion = 0
	for i in juegos.size():
		if juegos[i].get("saga", "") == antes:
			seleccion = i
	_construir_juegos()


func titulo() -> String:
	if en_consolas:
		return "Biblioteca"
	if seleccion < juegos.size() and not en_barra:
		return juegos[seleccion].nombre
	return Config.sistemas.get(_sistema_actual(), {}).get("nombre", "Juegos")


func ayuda() -> Array:
	if en_consolas:
		return [["B", "Inicio"], ["◀▶", "Consola"], ["▲", "Filtro"], ["Y", "Buscar"], ["Start", "Icono y marco"], ["A", "Entrar"]]
	if en_barra:
		return [["◀▶", "Consola"], ["A", "Entrar"], ["▼", "Juegos"]]
	if _vista_juego() and not juegos.is_empty():
		return vista_juego.ayuda()
	var sistema := ["▲", "Consolas"]
	if _es_saga(seleccion) and not en_barra:
		return [["B", "Inicio"], sistema, ["View", "Vista"], ["Start", "Opciones"], ["A", "Abrir saga"]]
	var volver := ["B", saga_abierta] if saga_abierta != "" else ["B", "Consolas"]
	var a := ["A", "Instalar"] if seleccion < juegos.size() and juegos[seleccion].get("instalado", true) == false else ["A", "Jugar"]
	return [volver, ["LT", "Consola"], ["RT", "Consola"], ["Y", "Ficha"], ["X", "Favorito"], ["View", "Vista"], ["Start", "Opciones"], a]


# ---------- Entrada ----------

static func _es_direccion(event: InputEvent) -> bool:
	for a in ["ui_left", "ui_right", "ui_up", "ui_down", "sistema_anterior", "sistema_siguiente"]:
		if event.is_action(a):
			return true
	return event is InputEventMouseMotion or event is InputEventJoypadMotion


func entrada(event: InputEvent) -> bool:
	if event.is_pressed() and not event.is_echo() and not _es_direccion(event):
		_sistema_al_dia()
	if en_consolas:
		if event.is_action_pressed("ui_accept") and selector.elegido() != "":
			_entrar_consola(selector.elegido())
			return true
		if event.is_action_pressed("accion_y"):
			app.abrir_busqueda()
			return true
		if event.is_action_pressed("filtro") and selector.elegido() != "":
			app.abrir_modal(MenuConsola.new(app, selector.elegido()))
			return true
		return false   # B: Inicio
	if _vista_juego() and not en_barra and not juegos.is_empty():
		if event.is_action_pressed("ui_cancel") and vista_juego.zona != "fila":
			vista_juego.zona = "fila"
			vista_juego._marcar()
			return true
		if event.is_action_pressed("ui_accept"):
			vista_juego.activar()
			return true
	if event.is_action_pressed("ui_cancel") and saga_abierta == "" and not en_barra:
		_mostrar_consolas()
		return true
	if en_barra and (event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")):
		_salir_barra()
		return true
	if event.is_action_pressed("ui_cancel") and saga_abierta != "":
		_cerrar_saga()
		return true
	if event.is_action_pressed("ui_accept"):
		if _es_saga(seleccion):
			_abrir_saga(juegos[seleccion].saga)
		elif seleccion < juegos.size():
			app.jugar(_sistema_actual(), juegos[seleccion])
		return true
	if (event.is_action_pressed("accion_x") or event.is_action_pressed("accion_y")) and _es_saga(seleccion):
		return true
	if event.is_action_pressed("accion_x"):
		if seleccion < juegos.size():
			var j: Dictionary = juegos[seleccion]
			var ahora := Favoritos.alternar(_sistema_actual(), j.ruta)
			app.mostrar_estado("%s %s favoritos." % [j.nombre, "añadido a" if ahora else "quitado de"])
			app.favoritos_cambiados.emit()
			if filtro() == "favoritos":
				_refiltrar()
		return true
	if event.is_action_pressed("filtro"):
		# Start: opciones del juego elegido (nombre, carátula, identificar, ocultar, qué se muestra…).
		app.abrir_modal(MenuJuego.new(app, self, _sistema_actual(), juegos[seleccion] if seleccion < juegos.size() else {}))
		return true
	if event.is_action_pressed("accion_y"):
		if seleccion < juegos.size():
			app.abrir_ficha(_sistema_actual(), juegos[seleccion])
		return true
	if event.is_action_pressed("reescanear"):
		var nueva: String = VISTAS[(VISTAS.find(vista()) + 1) % VISTAS.size()]
		Config.poner(["interfaz", "vista_juegos"], nueva)
		Config.guardar()
		_construir_juegos()
		app.mostrar_estado("Vista: %s" % NOMBRES_VISTA[nueva])
		return true
	if event.is_action_pressed("sistema_anterior"):
		_cambiar_sistema(-1)
		return true
	if event.is_action_pressed("sistema_siguiente"):
		_cambiar_sistema(1)
		return true
	return false


func mover(d: Vector2i) -> void:
	if en_consolas:
		selector.mover(d)
		return
	if en_barra:
		if d.x != 0:
			_cambiar_sistema(d.x)
			return
		_sistema_al_dia()
		if d.y > 0:
			_salir_barra()
		return
	if vista() == "carrusel":
		if d.y < 0:
			_entrar_barra()
		elif d.x != 0 and lista.mover(d.x):
			seleccion = lista.seleccion
			_info_juego()
			_pedir_visibles()
		return
	_sistema_al_dia()
	if _vista_juego():
		var a_la_tira: bool = (vista_juego.zona == "fila" and (not vista_juego.columna or seleccion == 0)) or juegos.is_empty()
		if d.y < 0 and a_la_tira:
			_entrar_barra()
		elif not juegos.is_empty():
			vista_juego.mover(d)
		return
	_mover_cuadricula(d)


## Ratón: un clic selecciona; un clic sobre lo ya seleccionado lo abre o lo juega.
func _on_lista_pulsada(_i: int, ya: bool) -> void:
	seleccion = lista.seleccion
	_info_juego()
	_pedir_visibles()
	if ya:
		PistaBoton._pulsar("ui_accept")


func _on_cuadricula_pulsada(i: int) -> void:
	if i == seleccion:
		PistaBoton._pulsar("ui_accept")
		return
	if _tarjeta(seleccion):
		_tarjeta(seleccion).seleccionar(false)
	seleccion = i
	if _tarjeta(seleccion):
		_tarjeta(seleccion).seleccionar(true)
	app.actualizar_ayuda()


# ---------- Barra de sistemas ----------

func _construir_barra() -> void:
	for c in barra.get_children():
		barra.remove_child(c)
		c.queue_free()
	# Iconos de las consolas (los del paquete incluido o los propios); la elegida, más grande y
	# con su nombre al lado. La tira se desplaza para que la elegida quede siempre a la vista.
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 10)
	fila.alignment = BoxContainer.ALIGNMENT_BEGIN
	fila.position = Vector2(24, 0)
	fila.size.y = ALTO_BARRA
	barra.add_child(fila)
	var activo_nodo: Control = null
	for i in ids_sistemas.size():
		var id: String = ids_sistemas[i]
		var activo: bool = i == indice_sistema
		var lado := ICONO_BARRA_ACTIVO if activo else ICONO_BARRA
		var icono := Panel.new()
		var estilo := Tema.caja(Tema.color_sistema(id), 14, 8 if activo else 0)
		if activo:
			estilo.border_color = Color.WHITE if en_barra else Color(1, 1, 1, 0.55)
			estilo.set_border_width_all(4 if en_barra else 2)
			if en_barra:
				estilo.shadow_color = Color(Tema.ACENTO, 0.7)
				estilo.shadow_size = 14
		icono.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		icono.add_theme_stylebox_override("panel", Emblemas.preparar_panel(icono, estilo, id, lado))
		icono.custom_minimum_size = Vector2(lado, lado)
		icono.size_flags_vertical = SIZE_SHRINK_CENTER
		icono.tooltip_text = str(Config.sistemas[id].nombre)
		Emblemas.llenar(icono, id, lado)
		if not activo:
			icono.modulate = Color(1, 1, 1, 0.9) if Indice.cuantos(id) > 0 else Color(1, 1, 1, 0.4)
		Tema.clicable(icono, _ir_a_sistema.bind(i))
		fila.add_child(icono)
		if activo:
			activo_nodo = icono
			var nombre := Tema.etiqueta(22, Tema.TEXTO, true)
			var n := Indice.cuantos(id)
			nombre.text = str(Config.sistemas[id].nombre) + ("  ·  %d" % n if n > 0 else "")
			nombre.size_flags_vertical = SIZE_SHRINK_CENTER
			nombre.mouse_filter = MOUSE_FILTER_IGNORE
			fila.add_child(nombre)
			var hueco := Control.new()
			hueco.custom_minimum_size.x = 8
			fila.add_child(hueco)
	if activo_nodo:
		activo_nodo.set_meta("activo", true)
	_desplazar_barra.call_deferred()


## Con la fila ya medida, se desplaza para que la consola elegida no quede fuera.
func _desplazar_barra() -> void:
	if barra.get_child_count() == 0:
		return
	var fila: Control = barra.get_child(barra.get_child_count() - 1)
	var ancho := barra.size.x - 48
	var total := fila.get_combined_minimum_size().x
	fila.position.x = 24
	if total <= ancho:
		return
	for c in fila.get_children():
		if c.has_meta("activo"):
			fila.position.x = 24 - clampf(c.position.x - ancho * 0.35, 0.0, total - ancho)


func _ir_a_sistema(i: int) -> void:
	if i != indice_sistema:
		_cambiar_sistema(i - indice_sistema)


func _entrar_barra() -> void:
	en_barra = true
	if _vista_juego():
		vista_juego.zona = "fuera"
		vista_juego._marcar()
		vista_juego.pintar()
	if _tarjeta(seleccion):
		_tarjeta(seleccion).seleccionar(false)
	_construir_barra()
	app.actualizar_ayuda()


func _salir_barra() -> void:
	en_barra = false
	if _vista_juego():
		vista_juego.zona = "fila"
		vista_juego._marcar()
		vista_juego.pintar()
	if _tarjeta(seleccion):
		_tarjeta(seleccion).seleccionar(true)
	_construir_barra()
	app.actualizar_ayuda()


# ---------- Nivel 2: juegos ----------

func abrir_sistema(id: String) -> void:
	var _t := Tirones.t()
	_abrir_sistema_medido(id)
	Tirones.fin("abrir consola " + id, _t)


func _abrir_sistema_medido(id: String) -> void:
	if id == "" or not Config.sistemas.has(id):
		return
	if en_consolas:
		en_consolas = false
		selector.visible = false
		barra.visible = true
	ids_sistemas = Config.ids_con_juegos(id)
	indice_sistema = maxi(ids_sistemas.find(id), 0)
	cargado = true
	if Config.obtener(["interfaz", "sistema_juegos"], "") != id:
		Config.poner(["interfaz", "sistema_juegos"], id)
		Config.guardar()
	saga_abierta = ""
	juegos_todos = Indice.cargar(id)   # al instante, desde la caché
	juegos = _filtrar(juegos_todos)
	seleccion = 0
	_construir_juegos()
	# Se reescanea en segundo plano solo si la carpeta ha cambiado desde la última vez (y eso se mira
	# también en segundo plano: recorrer las carpetas del NAS desde aquí daba tirones al pasar).
	_reescanear(not juegos_todos.is_empty())


## Tras cambiar la configuración (rutas, claves): vuelve a leer y a pedir carátulas.
func recargar() -> void:
	if cargado or is_visible_in_tree():
		abrir_sistema(_sistema_actual())


func _construir_juegos() -> void:
	if en_consolas:
		return   # se rehace al entrar en la consola
	var id := _sistema_actual()
	_construir_barra()
	lista.limpiar()
	for t in grid.get_children():
		t.queue_free()
	tarjetas = []
	clave_a_indice.clear()
	_mosaico_de.clear()
	var es_juego := _vista_juego()
	var es_lista := vista() == "carrusel"
	lista.horizontal = true
	lista.visible = es_lista
	scroll.visible = vista() == "cuadricula"
	panel_info.visible = es_lista
	vista_juego.visible = es_juego and not juegos.is_empty()
	info_caja.visible = false   # se muestra cuando haya caja del juego elegido
	vacio.visible = juegos.is_empty()
	chip_filtro.visible = filtro() != "todos"
	chip_texto.text = "Filtro: %s · %d de %d" % [nombre_filtro(filtro()), juegos.size(), juegos_todos.size()]
	if not Config.configurado():
		vacio.text = "Configura la carpeta de ROMs en Ajustes."
	elif juegos.is_empty() and not juegos_todos.is_empty():
		vacio.text = "Ningún juego de %s con el filtro «%s».\nStart → «Mostrar» para cambiarlo." % [Config.sistemas[id].nombre, nombre_filtro(filtro())]
	else:
		vacio.text = "No hay juegos de %s.\nPonlos en %s\no sueltos en %s." % [
			Config.sistemas[id].nombre, Config.ruta_roms(id), Config.raiz_roms()]
	seleccion = clampi(seleccion, 0, maxi(juegos.size() - 1, 0))
	for i in juegos.size():
		clave_a_indice[Medios.clave_de(id, juegos[i])] = i
		if _es_saga(i):
			for k in mini(juegos[i].miembros.size(), 4):
				_mosaico_de[Medios.clave_de(id, juegos[i].miembros[k])] = [i, k]
	# Solo se crean las tarjetas de cerca de la selección (lista) o de las filas a la vista (cuadrícula).
	if es_juego:
		vista_juego.columna = vista() == "columna"
		vista_juego.zona = "fuera" if en_barra else "fila"
		vista_juego.pintar()
	elif es_lista:
		_recolocar_info()
		lista.preparar(juegos.size(), _crear_tarjeta.bind(true))
		tarjetas = lista.tarjetas
		lista.terminar(seleccion)
		_info_juego()
	else:
		tarjetas.resize(juegos.size())
		tarjetas.fill(null)
		_recalcular_columnas()
		_sincronizar_cuadricula()
		if _tarjeta(seleccion):
			_tarjeta(seleccion).seleccionar(not en_barra)
		_asegurar_visible.call_deferred(seleccion)
	_pedir_visibles.call_deferred()
	app.actualizar_ayuda()


## Tarjeta del juego i (la crea la lista o la cuadrícula cuando entra en la vista).
func _crear_tarjeta(i: int, es_lista: bool) -> Tarjeta:
	var id := _sistema_actual()
	var t := Tarjeta.new(juegos[i].nombre, Vector2(ListaVertical.GRANDE, ListaVertical.GRANDE) if es_lista else Tarjeta.TAM)
	if _es_saga(i):
		var miembros: Array = juegos[i].miembros
		var huecos: Array = []
		for k in 4:
			huecos.append({"color": Tema.color_sistema(id).darkened(0.08 * (k % 3)), "sigla": ""})
		t.poner_mosaico(huecos, "%d juegos" % miembros.size(), juegos[i].saga, "carpeta")
		for k in mini(miembros.size(), 4):
			var tex_m: Texture2D = app.medios.textura(Medios.clave_de(id, miembros[k]))
			if tex_m:
				t.poner_textura_mosaico(k, tex_m)
	else:
		t.poner_sistema(id)
		var tex: Texture2D = app.medios.textura(Medios.clave_de(id, juegos[i]))
		if tex:
			t.poner_textura(tex)
	t.poner_favorito(not _es_saga(i) and Favoritos.es_favorito(id, juegos[i].ruta))
	if juegos[i].get("instalado", true) == false:
		t.modulate = Color(1, 1, 1, 0.55)   # comprado, sin instalar
	return t


func _tarjeta(i: int) -> Tarjeta:
	return tarjetas[i] if i >= 0 and i < tarjetas.size() and tarjetas[i] != null and is_instance_valid(tarjetas[i]) else null


## Cuadrícula virtual: crea las tarjetas de las filas a la vista (± 2) y suelta las demás.
func _sincronizar_cuadricula() -> void:
	if vista() != "cuadricula" or tarjetas.is_empty():
		return
	var alto_fila := Tarjeta.TAM.y + SEP
	var primera := maxi(int(scroll.scroll_vertical / alto_fila) - 2, 0)
	var filas := int(ceil(maxf(scroll.size.y, 400.0) / alto_fila)) + 4
	var desde := primera * columnas
	var hasta := mini((primera + filas) * columnas, tarjetas.size()) - 1
	for i in tarjetas.size():
		if tarjetas[i] != null and (i < desde or i > hasta) and i != seleccion:
			tarjetas[i].queue_free()
			tarjetas[i] = null
	for i in range(desde, hasta + 1):
		if tarjetas[i] == null:
			var t := _crear_tarjeta(i, false)
			Tema.clicable(t, _on_cuadricula_pulsada.bind(i))
			grid.add_child(t)
			t.position = Vector2((i % columnas) * (Tarjeta.TAM.x + SEP), (i / columnas) * (Tarjeta.TAM.y + SEP))
			t.seleccionar(i == seleccion and not en_barra)
			tarjetas[i] = t


func _info_juego() -> void:
	_limpiar_pildoras()
	if seleccion >= juegos.size():
		info_nombre.text = ""
		return
	var id := _sistema_actual()
	var j: Dictionary = juegos[seleccion]
	info_nombre.text = j.nombre
	_pildora("", Config.sistemas[id].nombre)
	if j.has("saga"):
		_pildora("Saga", "%d juegos" % j.miembros.size())
		info_caja.visible = false
		_recolocar_info()
		app.actualizar_ayuda()
		return
	if saga_abierta != "":
		_pildora("Saga", saga_abierta)
	if j.get("instalado", true) == false:
		_pildora("", "Sin instalar · A instala")
	elif j.get("local", false) or (Config.sistemas.get(_sistema_actual(), {}).get("especial", "") == "" and SinConexion.copiado(_sistema_actual(), j)):
		_pildora("", "En este dispositivo")
	var datos: Dictionary = app.medios.info(id, j)
	if datos.get("year") != null:
		_pildora("", str(int(datos.year)))
	if datos.get("developer", "") != "":
		_pildora("", str(datos.developer))
	var stats := Actividad.de_juego(id, j.ruta)
	_pildora("Tiempo jugado", Actividad.duracion(stats.total) if stats.partidas > 0 else "sin jugar")
	if Favoritos.es_favorito(id, j.ruta):
		_pildora("", "★ Favorito")
	_pintar_capturas(id, j)
	var clave_caja := Medios.clave_de(id, j, "cover")
	info_caja_img.texture = app.medios.textura(clave_caja)
	info_caja.visible = info_caja_img.texture != null
	if info_caja_img.texture == null:
		app.medios.pedir(id, j, "cover")
	_recolocar_info()
	app.actualizar_ayuda()


func _limpiar_pildoras() -> void:
	for c in info_pildoras.get_children():
		c.queue_free()
	for c in info_capturas.get_children():
		c.queue_free()


## Las 3 últimas capturas o vídeos del juego elegido (clic: abre la Galería).
func _pintar_capturas(id: String, j: Dictionary) -> void:
	_turno_capturas += 1
	var turno := _turno_capturas
	var lista := SeccionGaleria.capturas_de(id, j)
	if lista.is_empty():
		return
	for k in mini(lista.size(), 3):
		var c: Dictionary = lista[k]
		var marco := PanelContainer.new()
		marco.custom_minimum_size = Vector2(176, 99)
		marco.add_theme_stylebox_override("panel", Tema.caja(Color("#20242f"), 12, 4))
		marco.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		var img := TextureRect.new()
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		img.mouse_filter = MOUSE_FILTER_IGNORE
		marco.add_child(img)
		if c.video != "":
			var play := Tema.icono("play", 34, Color(1, 1, 1, 0.9))
			play.size_flags_horizontal = SIZE_SHRINK_CENTER
			play.size_flags_vertical = SIZE_SHRINK_CENTER
			play.mouse_filter = MOUSE_FILTER_IGNORE
			marco.add_child(play)
		Tema.clicable(marco, func(): app.ir_a(app.GALERIA))
		info_capturas.add_child(marco)
		if _miniaturas.has(c.ruta):
			img.texture = _miniaturas[c.ruta]
		else:
			_cargar_miniatura(c.ruta, img, turno)
	if lista.size() > 3:
		var mas := Tema.etiqueta(15, Tema.TEXTO_SUAVE, true)
		mas.text = "+%d" % (lista.size() - 3)
		mas.size_flags_vertical = SIZE_SHRINK_CENTER
		info_capturas.add_child(mas)


func _cargar_miniatura(ruta: String, destino: TextureRect, turno: int) -> void:
	var res := {}
	var tarea := WorkerThreadPool.add_task(func():
		var im := Image.load_from_file(ruta)
		if im:
			im.resize(352, int(352.0 * im.get_height() / maxf(im.get_width(), 1)))
		res["img"] = im)
	while not WorkerThreadPool.is_task_completed(tarea):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(tarea)
	if res.get("img"):
		_miniaturas[ruta] = ImageTexture.create_from_image(res.img)
		if turno == _turno_capturas and is_instance_valid(destino):
			destino.texture = _miniaturas[ruta]


func _pildora(clave: String, valor: String) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Tema.pildora(Tema.SUPERFICIE, 16, 6))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	if clave != "":
		var k := Tema.etiqueta(16, Tema.TEXTO_SUAVE, true)
		k.text = clave
		fila.add_child(k)
	var v := Tema.etiqueta(16, Tema.TEXTO, true)
	v.text = valor
	fila.add_child(v)
	p.add_child(fila)
	info_pildoras.add_child(p)


func _recolocar_info() -> void:
	if lista.horizontal:
		# Carrusel: la tira arriba, el nombre y los datos debajo, centrados.
		var alto := size.y - ALTO_BARRA
		lista.y_centro = alto * 0.36
		lista.visibles = maxi(2, int((size.x / 2.0 - ListaVertical.GRANDE / 2.0) / (ListaVertical.GRANDE * ListaVertical.ESCALA_PEQUENA + ListaVertical.HUECO)) + 1)
		info_nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		info_pildoras.alignment = FlowContainer.ALIGNMENT_CENTER
		panel_info.position = Vector2(size.x / 2 - 280, ALTO_BARRA + lista.y_centro + ListaVertical.GRANDE / 2 + 40)
	else:
		lista.visibles = ListaVertical.VISIBLES
		info_nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		info_pildoras.alignment = FlowContainer.ALIGNMENT_BEGIN
		panel_info.position = Vector2(lista.x_centro + ListaVertical.GRANDE / 2 + 44, ALTO_BARRA + (size.y - ALTO_BARRA) / 2 - ListaVertical.GRANDE / 2 + 6)
	info_caja.position = Vector2(size.x - info_caja.size.x - 24, size.y - info_caja.size.y - 8)
	chip_filtro.reset_size()
	chip_filtro.position = Vector2(size.x - chip_filtro.size.x - 24, 8)


# ---------- Vista cuadrícula ----------

func _mover_cuadricula(d: Vector2i) -> void:
	var n := tarjetas.size()
	if n == 0:
		return
	var nuevo := seleccion
	if d.y < 0 and seleccion < columnas:
		_entrar_barra()
		return
	if d.x != 0:
		nuevo = clampi(seleccion + d.x, 0, n - 1)
	else:
		nuevo = seleccion + d.y * columnas
		if nuevo >= n:
			nuevo = n - 1 if seleccion / columnas < (n - 1) / columnas else seleccion
		elif nuevo < 0:
			nuevo = seleccion
	if nuevo != seleccion:
		if _tarjeta(seleccion):
			_tarjeta(seleccion).seleccionar(false)
		seleccion = nuevo
		_sincronizar_cuadricula()
		if _tarjeta(seleccion) == null:
			# Salto lejos (p. ej. fin de lista): se crea ya, antes de que llegue el scroll.
			var t := _crear_tarjeta(seleccion, false)
			Tema.clicable(t, _on_cuadricula_pulsada.bind(seleccion))
			grid.add_child(t)
			t.position = Vector2((seleccion % columnas) * (Tarjeta.TAM.x + SEP), (seleccion / columnas) * (Tarjeta.TAM.y + SEP))
			tarjetas[seleccion] = t
		_tarjeta(seleccion).seleccionar(true)
		_asegurar_visible(seleccion)
		app.actualizar_ayuda()


func _recalcular_columnas() -> void:
	var ancho := scroll.size.x - 2 * SEP
	var antes := columnas
	columnas = maxi(1, int((ancho + SEP) / (Tarjeta.TAM.x + SEP)))
	var filas := int(ceil(float(tarjetas.size()) / columnas))
	grid.custom_minimum_size = Vector2(columnas * (Tarjeta.TAM.x + SEP) - SEP, maxf(filas * (Tarjeta.TAM.y + SEP) - SEP, 0))
	if antes != columnas:
		for i in tarjetas.size():
			if _tarjeta(i):
				_tarjeta(i).position = Vector2((i % columnas) * (Tarjeta.TAM.x + SEP), (i / columnas) * (Tarjeta.TAM.y + SEP))
	_sincronizar_cuadricula()
	if vista() == "cuadricula" and not tarjetas.is_empty():
		_asegurar_visible.call_deferred(seleccion)
	_pedir_visibles.call_deferred()


func _asegurar_visible(i: int) -> void:
	var alto_fila := Tarjeta.TAM.y + SEP
	var fila := i / columnas
	var arriba := fila * alto_fila
	var abajo := arriba + alto_fila + SEP
	var actual := scroll.scroll_vertical
	var objetivo := actual
	if arriba < actual:
		objetivo = arriba
	elif abajo > actual + scroll.size.y:
		objetivo = int(abajo - scroll.size.y)
	if objetivo == actual:
		_pedir_visibles()
		return
	if tween_scroll:
		tween_scroll.kill()
	tween_scroll = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween_scroll.tween_property(scroll, "scroll_vertical", objetivo, 0.18)


# ---------- Imágenes ----------

## Pide solo las imágenes a la vista (filas visibles o vecinas en la lista).
func _pedir_visibles() -> void:
	if tarjetas.is_empty() or not is_visible_in_tree() or _vista_juego():
		return
	var indices: Array = []
	if vista() != "cuadricula":
		indices = lista.indices_visibles()
	else:
		var alto_fila := Tarjeta.TAM.y + SEP
		var primera := int(scroll.scroll_vertical / alto_fila) - 1
		var filas := int(ceil(scroll.size.y / alto_fila)) + 2
		for i in range(maxi(primera * columnas, 0), mini((primera + filas + 1) * columnas, tarjetas.size())):
			indices.append(i)
	var id := _sistema_actual()
	for i in indices:
		var t := _tarjeta(i)
		if t and not t.pedida:
			t.pedida = true
			if _es_saga(i):
				for m in juegos[i].miembros.slice(0, 4):
					app.medios.pedir(id, m)
			else:
				app.medios.pedir(id, juegos[i])
	# Las tarjetas lejanas ya no existen (vista virtual): sus imágenes se sueltan con ellas.


func _on_caratula(clave: String, tex: Texture2D) -> void:
	if _mosaico_de.has(clave):
		var par: Array = _mosaico_de[clave]
		if _tarjeta(par[0]):
			_tarjeta(par[0]).poner_textura_mosaico(par[1], tex)
	var i: int = clave_a_indice.get(clave, -1)
	if _tarjeta(i):
		_tarjeta(i).poner_textura(tex)
	if seleccion < juegos.size() and clave == Medios.clave_de(_sistema_actual(), juegos[seleccion], "cover"):
		info_caja_img.texture = tex
		info_caja.visible = vista() == "carrusel"
	if _vista_juego() and vista_juego.visible:
		vista_juego.al_caratula(clave, tex)


func _actualizar_favoritos() -> void:
	var id := _sistema_actual()
	for i in mini(tarjetas.size(), juegos.size()):
		if _tarjeta(i):
			_tarjeta(i).poner_favorito(not _es_saga(i) and Favoritos.es_favorito(id, juegos[i].ruta))
	if vista() == "carrusel":
		_info_juego()
	elif _vista_juego() and vista_juego.visible:
		vista_juego.pintar()


## Han cambiado los juegos de la consola abierta (vigilancia de carpetas): se rehace sin perder el sitio.
func refrescar_juegos() -> void:
	var _t := Tirones.t()
	_refrescar_juegos_medido()
	Tirones.fin("refrescar juegos", _t)


func _refrescar_juegos_medido() -> void:
	var ruta_sel := str(juegos[seleccion].get("ruta", "")) if seleccion < juegos.size() else ""
	juegos_todos = Indice.cargar(_sistema_actual())
	juegos = _filtrar(juegos_todos)
	for i in juegos.size():
		if str(juegos[i].get("ruta", "")) == ruta_sel:
			seleccion = i
	_construir_juegos()


## Vista «juego»: elegir otro juego de la fila.
func elegir_juego(i: int) -> void:
	var _t := Tirones.t()
	_elegir_juego_medido(i)
	Tirones.fin("elegir juego", _t)


func _elegir_juego_medido(i: int) -> void:
	if i < 0 or i >= juegos.size() or i == seleccion:
		return
	seleccion = i
	vista_juego.elegido()


func _sistema_actual() -> String:
	return ids_sistemas[indice_sistema] if indice_sistema < ids_sistemas.size() else ""


# ---------- Biblioteca ----------

func _cambiar_sistema(paso: int) -> void:
	if ids_sistemas.size() < 2:
		return
	indice_sistema = wrapi(indice_sistema + paso, 0, ids_sistemas.size())
	var ahora := Time.get_ticks_msec()
	var rapido := ahora - _ultimo_cambio_ms < VistaJuego.PASO_RAPIDO_MS
	_ultimo_cambio_ms = ahora
	if not rapido:
		_reloj_sistema.stop()
		abrir_sistema(_sistema_actual())
		return
	# Pasando consolas deprisa: solo se mueve la tira y se pone su fondo; la consola (juegos, NAS,
	# Steam…) se abre cuando paras.
	_construir_barra()
	if _vista_juego():
		vista_juego.pasando_consolas(_sistema_actual())
	_reloj_sistema.start()


## Si hay una consola esperando a abrirse (pasada rápida), se abre ya.
func _sistema_al_dia() -> void:
	if _reloj_sistema != null and not _reloj_sistema.is_stopped():
		_reloj_sistema.stop()
		abrir_sistema(_sistema_actual())


var _escaneado_ms := {}   # consola sin carpeta propia (Steam, tiendas) → cuándo se leyó por última vez
const REPASO_TIENDAS_MS := 5 * 60 * 1000


## solo_si_cambia: antes de escanear se compara la huella de la carpeta (en el mismo hilo). Las
## consolas sin carpeta (Steam y demás tiendas) no tienen huella: se releen como mucho cada 5 min.
func _reescanear(solo_si_cambia := false) -> void:
	if not Config.configurado():
		_estado("Falta la carpeta de ROMs: configúrala en Ajustes.", true)
		return
	var id := _sistema_actual()
	if solo_si_cambia and str(Config.sistemas.get(id, {}).get("especial", "")) not in ["", "coleccion"] \
			and Time.get_ticks_msec() - int(_escaneado_ms.get(id, -REPASO_TIENDAS_MS)) < REPASO_TIENDAS_MS:
		return
	if hilo != null:
		# Ya hay un escaneo en marcha (o esperando a entregar su resultado): se repite al acabar.
		reescaneo_pendiente = true
		return
	_escaneado_ms[id] = Time.get_ticks_msec()
	var antes := str(app.vigia._huellas.get(id, "")) if solo_si_cambia and app.vigia else ""
	hilo = Thread.new()
	hilo.start(_escanear_en_hilo.bind(hilo, id, Config.raiz_roms(), Config.sistemas.duplicate(true), antes))


func _escanear_en_hilo(t: Thread, id: String, raiz: String, sistemas: Dictionary, antes: String) -> void:
	var h := VigiaBiblioteca.huella(raiz, id, sistemas)
	var resultado: Dictionary
	if antes != "" and h != "" and h == antes:
		resultado = {"ok": true, "sin_cambios": true}
	else:
		resultado = Biblioteca.escanear_sistema(raiz, id, sistemas)
	resultado["huella"] = h
	_escaneo_terminado.call_deferred(t, id, resultado)


func _escaneo_terminado(t: Thread, id: String, resultado: Dictionary) -> void:
	var _t := Tirones.t()
	__escaneo_terminado_medido(t, id, resultado)
	Tirones.fin("escaneo listo " + id, _t)


func __escaneo_terminado_medido(t: Thread, id: String, resultado: Dictionary) -> void:
	t.wait_to_finish()
	if hilo == t:
		hilo = null
	if resultado.ok and resultado.get("sin_cambios", false):
		if reescaneo_pendiente:
			reescaneo_pendiente = false
			_reescanear()
		return
	if resultado.ok:
		if app.vigia:
			app.vigia.escaneado(id, str(resultado.get("huella", "")))
		var antes := Indice.cuantos(id)
		Indice.guardar(id, resultado.juegos)
		if antes != resultado.juegos.size():
			_construir_barra()
	if reescaneo_pendiente:
		reescaneo_pendiente = false
		_reescanear()
		return
	if id != _sistema_actual():
		return
	if not resultado.ok:
		_estado(resultado.error if juegos.is_empty() else "No se pudo leer el NAS; se muestra la última copia guardada.", true)
		return
	if not Indice.iguales(juegos_todos, resultado.juegos):
		juegos_todos = resultado.juegos
		_refiltrar()


## Los mensajes de la biblioteca solo se muestran si Juegos está a la vista.
func _estado(texto: String, es_error := false) -> void:
	if is_visible_in_tree():
		app.mostrar_estado(texto, es_error)


func _exit_tree() -> void:
	if hilo != null and hilo.is_started():
		hilo.wait_to_finish()
