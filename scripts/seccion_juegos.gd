class_name SeccionJuegos
extends Seccion
## Juegos: cuadrícula de carátulas de un sistema, con índice en caché y reescaneo en segundo plano.
## A: jugar · X: favorito · Y: ficha · LB/RB: cambiar de sistema · View/Select: reescanear

const SEP := 24

var ids_sistemas: Array = []
var indice_sistema := 0
var juegos: Array = []
var tarjetas: Array = []
var clave_a_indice: Dictionary = {}
var seleccion := -1
var columnas := 1
var abierto := false

var hilo: Thread
var reescaneo_pendiente := false
var tween_scroll: Tween

var titulo: Label
var subtitulo: Label
var scroll: ScrollContainer
var grid: GridContainer
var nombre_sel: Label


func _init(p_app: Node) -> void:
	super(p_app)
	var columna := VBoxContainer.new()
	columna.set_anchors_preset(PRESET_FULL_RECT)
	columna.add_theme_constant_override("separation", 10)
	add_child(columna)

	var cabecera := HBoxContainer.new()
	titulo = App.etiqueta(34, Color("#f2f2f2"))
	titulo.size_flags_horizontal = SIZE_EXPAND_FILL
	subtitulo = App.etiqueta(18, Color("#8a90a0"))
	cabecera.add_child(titulo)
	cabecera.add_child(subtitulo)
	columna.add_child(cabecera)

	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.focus_mode = FOCUS_NONE
	scroll.resized.connect(_recalcular_columnas)
	scroll.get_v_scroll_bar().value_changed.connect(func(_v): _pedir_visibles())
	columna.add_child(scroll)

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

	nombre_sel = App.etiqueta(30, Color("#f2f2f2"))
	columna.add_child(nombre_sel)


func _ready() -> void:
	app.medios.caratula_lista.connect(_on_caratula)
	app.favoritos_cambiados.connect(_actualizar_favoritos)
	ids_sistemas = Config.ids_sistemas()
	indice_sistema = maxi(ids_sistemas.find("gba"), 0)


func al_mostrar() -> void:
	if not abierto:
		abrir_sistema(_sistema_actual())
	else:
		_pedir_visibles.call_deferred()


func ayuda() -> String:
	return "A  Jugar      X  Favorito      Y  Ficha      LB / RB  Sistema      View  Reescanear      B  Inicio"


func entrada(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_accept"):
		if seleccion >= 0 and seleccion < juegos.size():
			app.jugar(_sistema_actual(), juegos[seleccion])
		return true
	if event.is_action_pressed("accion_x"):
		if seleccion >= 0 and seleccion < juegos.size():
			var j: Dictionary = juegos[seleccion]
			var ahora := Favoritos.alternar(_sistema_actual(), j.ruta)
			app.mostrar_estado("%s %s favoritos." % [j.nombre, "añadido a" if ahora else "quitado de"])
			app.favoritos_cambiados.emit()
		return true
	if event.is_action_pressed("accion_y"):
		if seleccion >= 0 and seleccion < juegos.size():
			app.abrir_ficha(_sistema_actual(), juegos[seleccion])
		return true
	if event.is_action_pressed("reescanear"):
		_reescanear()
		return true
	if event.is_action_pressed("sistema_anterior"):
		_cambiar_sistema(-1)
		return true
	if event.is_action_pressed("sistema_siguiente"):
		_cambiar_sistema(1)
		return true
	return false


# ---------- API para la App y otras secciones ----------

func abrir_sistema(id: String) -> void:
	if id == "" or not Config.sistemas.has(id):
		return
	abierto = true
	indice_sistema = maxi(ids_sistemas.find(id), 0)
	titulo.text = Config.sistemas[id].nombre
	_mostrar_juegos(Indice.cargar(id))  # al instante, desde la caché
	_reescanear()                        # y se actualiza en segundo plano


## Tras cambiar la configuración (rutas, claves): vuelve a leer y a pedir carátulas.
func recargar() -> void:
	for t in tarjetas:
		if not t.tiene_textura():
			t.pedida = false
	if abierto:
		abrir_sistema(_sistema_actual())


# ---------- Navegación ----------

func mover(d: Vector2i) -> void:
	var n := tarjetas.size()
	if n == 0:
		return
	var nuevo := seleccion
	if d.x != 0:
		nuevo = clampi(seleccion + d.x, 0, n - 1)
	else:
		nuevo = seleccion + d.y * columnas
		if nuevo >= n:
			# Bajar a la última fila incompleta: ir al último juego si existe esa fila.
			nuevo = n - 1 if seleccion / columnas < (n - 1) / columnas else seleccion
		elif nuevo < 0:
			nuevo = seleccion
	if nuevo != seleccion:
		_seleccionar(nuevo)


func _recalcular_columnas() -> void:
	var ancho := scroll.size.x - 2 * SEP
	columnas = maxi(1, int((ancho + SEP) / (Tarjeta.TAM.x + SEP)))
	grid.columns = columnas
	if seleccion >= 0:
		_asegurar_visible.call_deferred(seleccion)
	_pedir_visibles.call_deferred()


func _sistema_actual() -> String:
	return ids_sistemas[indice_sistema] if not ids_sistemas.is_empty() else ""


# ---------- Cuadrícula ----------

func _mostrar_juegos(lista: Array) -> void:
	var ruta_previa: String = juegos[seleccion].ruta if seleccion >= 0 and seleccion < juegos.size() else ""
	for t in tarjetas:
		t.queue_free()
	tarjetas.clear()
	clave_a_indice.clear()
	juegos = lista
	seleccion = -1
	var id := _sistema_actual()
	for i in juegos.size():
		var t := Tarjeta.new(juegos[i].nombre)
		t.poner_favorito(Favoritos.es_favorito(id, juegos[i].ruta))
		grid.add_child(t)
		tarjetas.append(t)
		clave_a_indice[Medios.clave_de(id, juegos[i])] = i
	_actualizar_subtitulo()
	if juegos.is_empty():
		nombre_sel.text = ""
		return
	var idx := 0
	for i in juegos.size():
		if juegos[i].ruta == ruta_previa:
			idx = i
			break
	_seleccionar(idx)


func _seleccionar(i: int) -> void:
	if seleccion >= 0 and seleccion < tarjetas.size():
		tarjetas[seleccion].seleccionar(false)
	seleccion = i
	tarjetas[i].seleccionar(true)
	nombre_sel.text = juegos[i].nombre
	_asegurar_visible(i)


## Desplaza la cuadrícula (animado) para que la fila seleccionada se vea entera.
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


## Pide carátulas solo de las filas visibles (y una de margen arriba y abajo).
func _pedir_visibles() -> void:
	if tarjetas.is_empty() or not is_visible_in_tree():
		return
	var alto_fila := Tarjeta.TAM.y + SEP
	var primera := int(scroll.scroll_vertical / alto_fila) - 1
	var filas := int(ceil(scroll.size.y / alto_fila)) + 2
	var desde := maxi(primera * columnas, 0)
	var hasta := mini((primera + filas + 1) * columnas, tarjetas.size())
	var id := _sistema_actual()
	for i in range(desde, hasta):
		if not tarjetas[i].pedida:
			tarjetas[i].pedida = true
			app.medios.pedir(id, juegos[i])


func _actualizar_favoritos() -> void:
	var id := _sistema_actual()
	for i in tarjetas.size():
		tarjetas[i].poner_favorito(Favoritos.es_favorito(id, juegos[i].ruta))


func _on_caratula(clave: String, tex: Texture2D) -> void:
	var i: int = clave_a_indice.get(clave, -1)
	if i >= 0 and i < tarjetas.size():
		tarjetas[i].poner_textura(tex)


func _actualizar_subtitulo() -> void:
	var cmd := Lanzador.elegir_comando(_sistema_actual())
	var emu_txt: String = cmd.get("etiqueta", "sin emulador configurado")
	subtitulo.text = "%d juegos · %s" % [juegos.size(), emu_txt]


# ---------- Biblioteca ----------

func _cambiar_sistema(paso: int) -> void:
	if ids_sistemas.size() < 2:
		return
	indice_sistema = wrapi(indice_sistema + paso, 0, ids_sistemas.size())
	abrir_sistema(_sistema_actual())


func _reescanear() -> void:
	if not Config.configurado():
		_estado("Falta la carpeta de ROMs: configúrala en Ajustes.", true)
		return
	if hilo != null:
		# Ya hay un escaneo en marcha (o esperando a entregar su resultado): se repite al acabar.
		reescaneo_pendiente = true
		return
	var id := _sistema_actual()
	_estado("Actualizando biblioteca…")
	hilo = Thread.new()
	hilo.start(_escanear_en_hilo.bind(hilo, id, Config.ruta_roms(id), PackedStringArray(Config.sistemas[id].extensiones)))


func _escanear_en_hilo(t: Thread, id: String, ruta: String, extensiones: PackedStringArray) -> void:
	var resultado := Biblioteca.escanear(ruta, extensiones)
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
	if id != _sistema_actual():
		return
	if not resultado.ok:
		if juegos.is_empty():
			_estado(resultado.error, true)
		else:
			_estado("No se pudo leer el NAS; se muestra la última copia guardada.", true)
		return
	if not Indice.iguales(juegos, resultado.juegos):
		_mostrar_juegos(resultado.juegos)
	if juegos.is_empty():
		_estado("No hay juegos con extensiones %s en esta carpeta." % ", ".join(Config.sistemas[id].extensiones))
	else:
		_estado("")


## Los mensajes de la biblioteca solo se muestran si Juegos está a la vista.
func _estado(texto: String, es_error := false) -> void:
	if is_visible_in_tree():
		app.mostrar_estado(texto, es_error)


func _exit_tree() -> void:
	if hilo != null and hilo.is_started():
		hilo.wait_to_finish()
