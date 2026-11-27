class_name SeccionJuegos
extends Seccion
## Juegos, en dos niveles:
##   1. Sistemas: lista vertical de insignias; A entra en el sistema.
##   2. Juegos del sistema, en vista «lista» (vertical, estilo XMB) o «cuadrícula» (iconos
##      cuadrados). View/Select alterna la vista (se recuerda en este dispositivo).
## A: jugar · X: favorito · Y: ficha · LB/RB: sistema · Start: filtro · B: volver a sistemas

const SEP := 26
const VISTAS := ["lista", "cuadricula"]
const FILTROS := ["todos", "favoritos", "jugados", "sin_jugar"]
const NOMBRES_FILTRO := {"todos": "Todos", "favoritos": "Favoritos", "jugados": "Jugados", "sin_jugar": "Sin jugar"}

var ids_sistemas: Array = []
var indice_sistema := 0
var nivel := "sistemas"          # "sistemas" | "juegos"
var juegos: Array = []           # los que se ven (con el filtro aplicado)
var juegos_todos: Array = []     # todos los del sistema
var tarjetas: Array = []         # tarjetas de juego de la vista activa
var clave_a_indice: Dictionary = {}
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
var info_caja_img: TextureRect
var scroll: ScrollContainer       # vista cuadrícula
var grid: GridContainer
var vacio: Label
var chip_filtro: PanelContainer
var chip_texto: Label


func _init(p_app: Node) -> void:
	super(p_app)
	lista = ListaVertical.new()
	lista.set_anchors_preset(PRESET_FULL_RECT)
	add_child(lista)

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
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.focus_mode = FOCUS_NONE
	scroll.resized.connect(_recalcular_columnas)
	scroll.get_v_scroll_bar().value_changed.connect(func(_v): _pedir_visibles())
	add_child(scroll)
	var relleno := MarginContainer.new()
	relleno.size_flags_horizontal = SIZE_EXPAND_FILL
	for lado in ["left", "right", "top", "bottom"]:
		relleno.add_theme_constant_override("margin_" + lado, SEP)
	scroll.add_child(relleno)
	grid = GridContainer.new()
	grid.size_flags_horizontal = SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", SEP)
	grid.add_theme_constant_override("v_separation", SEP)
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


func _ready() -> void:
	app.medios.caratula_lista.connect(_on_caratula)
	lista.pulsada.connect(_on_lista_pulsada)
	app.favoritos_cambiados.connect(_actualizar_favoritos)
	ids_sistemas = Config.ids_sistemas()
	indice_sistema = maxi(ids_sistemas.find("gba"), 0)


func al_mostrar() -> void:
	if nivel == "sistemas":
		mostrar_sistemas()
	else:
		_pedir_visibles.call_deferred()


func filtro() -> String:
	var f: String = str(Config.obtener(["interfaz", "filtro_juegos"], "todos"))
	return f if f in FILTROS else "todos"


func _filtrar(lista: Array) -> Array:
	var f := filtro()
	if f == "todos":
		return lista
	var id := _sistema_actual()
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


func vista() -> String:
	var v: String = str(Config.obtener(["interfaz", "vista_juegos"], "lista"))
	return v if v in VISTAS else "lista"


func titulo() -> String:
	if nivel == "sistemas":
		return "Biblioteca"
	if seleccion < juegos.size():
		return juegos[seleccion].nombre
	return Config.sistemas.get(_sistema_actual(), {}).get("nombre", "Juegos")


func ayuda() -> Array:
	if nivel == "sistemas":
		return [["B", "Inicio"], ["A", "Abrir"]]
	return [["B", "Volver"], ["Y", "Ficha"], ["X", "Favorito"], ["View", "Vista"], ["Start", "Filtro"], ["A", "Jugar"]]


# ---------- Entrada ----------

func entrada(event: InputEvent) -> bool:
	if nivel == "sistemas":
		if event.is_action_pressed("ui_accept") and not lista.vacia():
			abrir_sistema(ids_sistemas[lista.seleccion])
			return true
		return false
	if event.is_action_pressed("ui_cancel"):
		mostrar_sistemas()
		return true
	if event.is_action_pressed("ui_accept"):
		if seleccion < juegos.size():
			app.jugar(_sistema_actual(), juegos[seleccion])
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
		var nuevo: String = FILTROS[(FILTROS.find(filtro()) + 1) % FILTROS.size()]
		Config.poner(["interfaz", "filtro_juegos"], nuevo)
		Config.guardar()
		_refiltrar()
		app.mostrar_estado("Filtro: %s (%d de %d)" % [NOMBRES_FILTRO[nuevo], juegos.size(), juegos_todos.size()])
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
		app.mostrar_estado("Vista: %s" % ("lista" if nueva == "lista" else "cuadrícula"))
		return true
	if event.is_action_pressed("sistema_anterior"):
		_cambiar_sistema(-1)
		return true
	if event.is_action_pressed("sistema_siguiente"):
		_cambiar_sistema(1)
		return true
	return false


func mover(d: Vector2i) -> void:
	if nivel == "sistemas":
		if d.y != 0 and lista.mover(d.y):
			_info_sistema()
		return
	if vista() == "lista":
		if d.y != 0 and lista.mover(d.y):
			seleccion = lista.seleccion
			_info_juego()
			_pedir_visibles()
		return
	_mover_cuadricula(d)


## Ratón: un clic selecciona; un clic sobre lo ya seleccionado lo abre o lo juega.
func _on_lista_pulsada(_i: int, ya: bool) -> void:
	if nivel == "sistemas":
		_info_sistema()
	else:
		seleccion = lista.seleccion
		_info_juego()
		_pedir_visibles()
	if ya:
		PistaBoton._pulsar("ui_accept")


func _on_cuadricula_pulsada(i: int) -> void:
	if i == seleccion:
		PistaBoton._pulsar("ui_accept")
		return
	tarjetas[seleccion].seleccionar(false)
	seleccion = i
	tarjetas[seleccion].seleccionar(true)
	app.actualizar_ayuda()


# ---------- Nivel 1: sistemas ----------

func mostrar_sistemas() -> void:
	nivel = "sistemas"
	chip_filtro.visible = false
	scroll.visible = false
	lista.visible = true
	info_caja.visible = false
	vacio.visible = false
	lista.limpiar()
	tarjetas.clear()
	clave_a_indice.clear()
	ids_sistemas = Config.ids_sistemas()
	for id in ids_sistemas:
		var t := Tarjeta.new("", Vector2(ListaVertical.GRANDE, ListaVertical.GRANDE))
		t.poner_insignia(Tema.sigla_sistema(id), Tema.color_sistema(id))
		lista.agregar(t)
	lista.terminar(indice_sistema)
	_info_sistema()


func _info_sistema() -> void:
	indice_sistema = lista.seleccion
	var id: String = ids_sistemas[indice_sistema] if indice_sistema < ids_sistemas.size() else ""
	_limpiar_pildoras()
	if id == "":
		info_nombre.text = ""
		return
	info_nombre.text = Config.sistemas[id].nombre
	var n := Indice.cargar(id).size()
	_pildora("Juegos", str(n) if n > 0 else "sin escanear")
	_pildora("Emulador", Lanzador.elegir_comando(id).get("etiqueta", "sin configurar"))
	_recolocar_info()
	app.actualizar_ayuda()


# ---------- Nivel 2: juegos ----------

func abrir_sistema(id: String) -> void:
	if id == "" or not Config.sistemas.has(id):
		return
	ids_sistemas = Config.ids_sistemas()
	indice_sistema = maxi(ids_sistemas.find(id), 0)
	nivel = "juegos"
	juegos_todos = Indice.cargar(id)   # al instante, desde la caché
	juegos = _filtrar(juegos_todos)
	seleccion = 0
	_construir_juegos()
	_reescanear()                # y se actualiza en segundo plano


## Tras cambiar la configuración (rutas, claves): vuelve a leer y a pedir carátulas.
func recargar() -> void:
	if nivel == "juegos":
		abrir_sistema(_sistema_actual())
	elif is_visible_in_tree():
		mostrar_sistemas()


func _construir_juegos() -> void:
	var id := _sistema_actual()
	lista.limpiar()
	for t in tarjetas:
		if is_instance_valid(t) and t.get_parent() == grid:
			t.queue_free()
	tarjetas.clear()
	clave_a_indice.clear()
	var es_lista := vista() == "lista"
	lista.visible = es_lista
	scroll.visible = not es_lista
	panel_info.visible = es_lista
	info_caja.visible = false   # se muestra cuando haya caja del juego elegido
	vacio.visible = juegos.is_empty()
	chip_filtro.visible = filtro() != "todos"
	chip_texto.text = "Filtro: %s · %d de %d" % [NOMBRES_FILTRO[filtro()], juegos.size(), juegos_todos.size()]
	if not Config.configurado():
		vacio.text = "Configura la carpeta de ROMs en Ajustes."
	elif juegos.is_empty() and not juegos_todos.is_empty():
		vacio.text = "Ningún juego de %s con el filtro «%s».\nPulsa Start para cambiarlo." % [Config.sistemas[id].nombre, NOMBRES_FILTRO[filtro()]]
	else:
		vacio.text = "No hay juegos de %s.\nPonlos en %s\no sueltos en %s." % [
			Config.sistemas[id].nombre, Config.ruta_roms(id), Config.raiz_roms()]
	seleccion = clampi(seleccion, 0, maxi(juegos.size() - 1, 0))
	for i in juegos.size():
		var t := Tarjeta.new(juegos[i].nombre, Vector2(ListaVertical.GRANDE, ListaVertical.GRANDE) if es_lista else Tarjeta.TAM)
		t.poner_favorito(Favoritos.es_favorito(id, juegos[i].ruta))
		tarjetas.append(t)
		clave_a_indice[Medios.clave_de(id, juegos[i])] = i
		if es_lista:
			lista.agregar(t)
		else:
			Tema.clicable(t, _on_cuadricula_pulsada.bind(i))
			grid.add_child(t)
	if es_lista:
		lista.terminar(seleccion)
		_info_juego()
	elif not tarjetas.is_empty():
		tarjetas[seleccion].seleccionar(true)
		_recalcular_columnas()
		_asegurar_visible.call_deferred(seleccion)
	_pedir_visibles.call_deferred()
	app.actualizar_ayuda()


func _info_juego() -> void:
	_limpiar_pildoras()
	if seleccion >= juegos.size():
		info_nombre.text = ""
		return
	var id := _sistema_actual()
	var j: Dictionary = juegos[seleccion]
	info_nombre.text = j.nombre
	_pildora("", Config.sistemas[id].nombre)
	var datos: Dictionary = app.medios.info(id, j)
	if datos.get("year") != null:
		_pildora("", str(int(datos.year)))
	if datos.get("developer", "") != "":
		_pildora("", str(datos.developer))
	var stats := Actividad.de_juego(id, j.ruta)
	_pildora("Tiempo jugado", Actividad.duracion(stats.total) if stats.partidas > 0 else "sin jugar")
	if Favoritos.es_favorito(id, j.ruta):
		_pildora("", "★ Favorito")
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
	panel_info.position = Vector2(lista.x_centro + ListaVertical.GRANDE / 2 + 44, size.y / 2 - ListaVertical.GRANDE / 2 + 6)
	info_caja.position = Vector2(size.x - info_caja.size.x - 24, size.y - info_caja.size.y - 8)
	chip_filtro.reset_size()
	chip_filtro.position = Vector2(size.x - chip_filtro.size.x - 24, 8)


# ---------- Vista cuadrícula ----------

func _mover_cuadricula(d: Vector2i) -> void:
	var n := tarjetas.size()
	if n == 0:
		return
	var nuevo := seleccion
	if d.x != 0:
		nuevo = clampi(seleccion + d.x, 0, n - 1)
	else:
		nuevo = seleccion + d.y * columnas
		if nuevo >= n:
			nuevo = n - 1 if seleccion / columnas < (n - 1) / columnas else seleccion
		elif nuevo < 0:
			nuevo = seleccion
	if nuevo != seleccion:
		tarjetas[seleccion].seleccionar(false)
		seleccion = nuevo
		tarjetas[seleccion].seleccionar(true)
		_asegurar_visible(seleccion)
		app.actualizar_ayuda()


func _recalcular_columnas() -> void:
	var ancho := scroll.size.x - 2 * SEP
	columnas = maxi(1, int((ancho + SEP) / (Tarjeta.TAM.x + SEP)))
	grid.columns = columnas
	if nivel == "juegos" and vista() == "cuadricula" and not tarjetas.is_empty():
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
	if nivel != "juegos" or tarjetas.is_empty() or not is_visible_in_tree():
		return
	var indices: Array = []
	if vista() == "lista":
		indices = lista.indices_visibles()
	else:
		var alto_fila := Tarjeta.TAM.y + SEP
		var primera := int(scroll.scroll_vertical / alto_fila) - 1
		var filas := int(ceil(scroll.size.y / alto_fila)) + 2
		for i in range(maxi(primera * columnas, 0), mini((primera + filas + 1) * columnas, tarjetas.size())):
			indices.append(i)
	var id := _sistema_actual()
	for i in indices:
		if i < tarjetas.size() and not tarjetas[i].pedida:
			tarjetas[i].pedida = true
			app.medios.pedir(id, juegos[i])


func _on_caratula(clave: String, tex: Texture2D) -> void:
	var i: int = clave_a_indice.get(clave, -1)
	if i >= 0 and i < tarjetas.size() and is_instance_valid(tarjetas[i]):
		tarjetas[i].poner_textura(tex)
	if nivel == "juegos" and seleccion < juegos.size() and clave == Medios.clave_de(_sistema_actual(), juegos[seleccion], "cover"):
		info_caja_img.texture = tex
		info_caja.visible = vista() == "lista"


func _actualizar_favoritos() -> void:
	if nivel != "juegos":
		return
	var id := _sistema_actual()
	for i in mini(tarjetas.size(), juegos.size()):
		tarjetas[i].poner_favorito(Favoritos.es_favorito(id, juegos[i].ruta))
	if vista() == "lista":
		_info_juego()


func _sistema_actual() -> String:
	return ids_sistemas[indice_sistema] if indice_sistema < ids_sistemas.size() else ""


# ---------- Biblioteca ----------

func _cambiar_sistema(paso: int) -> void:
	if ids_sistemas.size() < 2:
		return
	indice_sistema = wrapi(indice_sistema + paso, 0, ids_sistemas.size())
	abrir_sistema(_sistema_actual())
	app.mostrar_estado(Config.sistemas[_sistema_actual()].nombre)


func _reescanear() -> void:
	if not Config.configurado():
		_estado("Falta la carpeta de ROMs: configúrala en Ajustes.", true)
		return
	if hilo != null:
		# Ya hay un escaneo en marcha (o esperando a entregar su resultado): se repite al acabar.
		reescaneo_pendiente = true
		return
	var id := _sistema_actual()
	hilo = Thread.new()
	hilo.start(_escanear_en_hilo.bind(hilo, id, Config.raiz_roms(), Config.sistemas.duplicate(true)))


func _escanear_en_hilo(t: Thread, id: String, raiz: String, sistemas: Dictionary) -> void:
	var resultado := Biblioteca.escanear_sistema(raiz, id, sistemas)
	_escaneo_terminado.call_deferred(t, id, resultado)


func _escaneo_terminado(t: Thread, id: String, resultado: Dictionary) -> void:
	t.wait_to_finish()
	if hilo == t:
		hilo = null
	if resultado.ok:
		Indice.guardar(id, resultado.juegos)
	if reescaneo_pendiente:
		reescaneo_pendiente = false
		_reescanear()
		return
	if id != _sistema_actual() or nivel != "juegos":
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
