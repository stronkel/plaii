class_name SeccionInicio
extends Seccion
## Inicio: «Seguir jugando», «Favoritos» y «Sistemas y streaming».
## A: jugar / abrir · X: favorito · Y: ficha · arriba/abajo: cambiar de fila

const MAX_RECIENTES := 10
const TAM_SISTEMA := Vector2(220, 110)
const COLOR_STREAMING := Color("#1f2b3a")

var fila_recientes: Fila
var fila_favoritos: Fila
var fila_sistemas: Fila
var filas: Array = []          # solo las que tienen tarjetas
var fila_actual := 0

# Contenido de cada fila, en el mismo orden que sus tarjetas.
var recientes: Array = []      # [{sistema, juego, total}]
var favoritos: Array = []      # [{sistema, juego}]
var accesos: Array = []        # [{tipo: "sistema" | "streaming", id}]
var claves_tarjetas: Dictionary = {}   # clave de carátula -> [Tarjeta]

var _scroll: ScrollContainer
var _tween: Tween
var vacio: Label
var nombre_sel: Label
var detalle_sel: Label


func _init(p_app: Node) -> void:
	super(p_app)
	var columna := VBoxContainer.new()
	columna.set_anchors_preset(PRESET_FULL_RECT)
	columna.add_theme_constant_override("separation", 6)
	add_child(columna)

	vacio = App.etiqueta(24, Color("#c8ccd6"))
	vacio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vacio.visible = false
	columna.add_child(vacio)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.focus_mode = FOCUS_NONE
	columna.add_child(_scroll)

	var lista := VBoxContainer.new()
	lista.size_flags_horizontal = SIZE_EXPAND_FILL
	lista.add_theme_constant_override("separation", 6)
	_scroll.add_child(lista)

	fila_recientes = Fila.new("Seguir jugando")
	fila_favoritos = Fila.new("Favoritos")
	fila_sistemas = Fila.new("Sistemas y streaming", TAM_SISTEMA)
	for f in [fila_recientes, fila_favoritos, fila_sistemas]:
		lista.add_child(f)

	nombre_sel = App.etiqueta(30, Color("#f2f2f2"))
	detalle_sel = App.etiqueta(18, Color("#8a90a0"))
	columna.add_child(nombre_sel)
	columna.add_child(detalle_sel)


func _ready() -> void:
	app.medios.caratula_lista.connect(_on_caratula)
	app.favoritos_cambiados.connect(func(): if is_visible_in_tree(): refrescar())


func al_mostrar() -> void:
	refrescar()


func ayuda() -> String:
	var fila := _fila()
	if fila == null or fila == fila_sistemas:
		return "A  Abrir      LT / RT  Sección      B (x2)  Salir"
	return "A  Jugar      X  Favorito      Y  Ficha      LT / RT  Sección      B (x2)  Salir"


# ---------- Construcción ----------

## Reconstruye las filas con la actividad, los favoritos y los índices actuales.
func refrescar() -> void:
	var fila_previa: Fila = _fila()
	var sel_previa: int = fila_previa.seleccion if fila_previa != null else 0
	for f in [fila_recientes, fila_favoritos, fila_sistemas]:
		f.limpiar()
	claves_tarjetas.clear()

	recientes.clear()
	for r in Actividad.recientes(MAX_RECIENTES):
		if Config.sistemas.has(r.sistema):
			var juego := _buscar_juego(r.sistema, r.ruta)
			recientes.append({"sistema": r.sistema, "juego": juego, "total": r.total})
			fila_recientes.agregar(_tarjeta_juego(r.sistema, juego))

	favoritos.clear()
	for f in Favoritos.lista():
		if Config.sistemas.has(f.sistema):
			var juego := _buscar_juego(f.sistema, f.ruta)
			favoritos.append({"sistema": f.sistema, "juego": juego})
			fila_favoritos.agregar(_tarjeta_juego(f.sistema, juego))

	accesos.clear()
	for id in Config.ids_sistemas():
		var n := Indice.cargar(id).size()
		var cuenta := "%d juegos" % n if n > 0 else "sin escanear"
		accesos.append({"tipo": "sistema", "id": id})
		fila_sistemas.agregar(Tarjeta.new("%s\n%s" % [Config.sistemas[id].nombre, cuenta], TAM_SISTEMA))
	for id in Streaming.configuradas():
		accesos.append({"tipo": "streaming", "id": id})
		var def: Dictionary = Config.streaming[id]
		var t := Tarjeta.new("%s\n%s" % [def.nombre, def.programa], TAM_SISTEMA)
		t.poner_color(COLOR_STREAMING)
		fila_sistemas.agregar(t)

	filas = []
	for f in [fila_recientes, fila_favoritos, fila_sistemas]:
		f.visible = not f.vacia()
		if not f.vacia():
			filas.append(f)

	vacio.visible = not Config.configurado()
	vacio.text = "Bienvenido a Plaii. Para empezar, ve a Ajustes (RT) y pon la carpeta de ROMs del NAS y tu clave de iiDB."

	fila_actual = maxi(filas.find(fila_previa), 0)
	if not filas.is_empty():
		var f: Fila = filas[fila_actual]
		f.seleccion = clampi(sel_previa if f == fila_previa else 0, 0, f.tarjetas.size() - 1)
		f.activar(true)
		_asegurar_visible.call_deferred()
	_actualizar_detalle()
	app.actualizar_ayuda()


func _tarjeta_juego(sistema_id: String, juego: Dictionary) -> Tarjeta:
	var t := Tarjeta.new(juego.nombre)
	t.poner_favorito(Favoritos.es_favorito(sistema_id, juego.ruta))
	var clave := Medios.clave_de(sistema_id, juego)
	if not claves_tarjetas.has(clave):
		claves_tarjetas[clave] = []
	claves_tarjetas[clave].append(t)
	app.medios.pedir(sistema_id, juego)
	return t


## Busca el juego en la caché del índice; si ya no está, lo reconstruye a partir de la ruta.
func _buscar_juego(sistema_id: String, ruta: String) -> Dictionary:
	for j in Indice.cargar(sistema_id):
		if j.ruta == ruta:
			return j
	return {"nombre": ruta.get_file().get_basename(), "archivo": ruta.get_file(), "ruta": ruta}


# ---------- Navegación ----------

func _fila() -> Fila:
	return filas[fila_actual] if fila_actual < filas.size() else null


## Juego seleccionado ({sistema, juego}) si la fila es de juegos; {} si no.
func _juego_sel() -> Dictionary:
	var fila := _fila()
	if fila == fila_recientes:
		return recientes[fila.seleccion]
	if fila == fila_favoritos:
		return favoritos[fila.seleccion]
	return {}


func mover(d: Vector2i) -> void:
	if filas.is_empty():
		return
	if d.y != 0:
		var nueva := clampi(fila_actual + d.y, 0, filas.size() - 1)
		if nueva != fila_actual:
			filas[fila_actual].activar(false)
			fila_actual = nueva
			filas[fila_actual].activar(true)
			_asegurar_visible()
			app.actualizar_ayuda()
	elif d.x != 0:
		filas[fila_actual].mover(d.x)
	_actualizar_detalle()


func entrada(event: InputEvent) -> bool:
	if filas.is_empty():
		return false
	var sel := _juego_sel()
	if event.is_action_pressed("ui_accept"):
		if not sel.is_empty():
			app.jugar(sel.sistema, sel.juego)
		else:
			var acceso: Dictionary = accesos[_fila().seleccion]
			if acceso.tipo == "sistema":
				app.abrir_sistema(acceso.id)
			else:
				app.jugar_streaming(acceso.id)
		return true
	if sel.is_empty():
		return false
	if event.is_action_pressed("accion_x"):
		var ahora := Favoritos.alternar(sel.sistema, sel.juego.ruta)
		app.mostrar_estado("%s %s favoritos." % [sel.juego.nombre, "añadido a" if ahora else "quitado de"])
		app.favoritos_cambiados.emit()
		return true
	if event.is_action_pressed("accion_y"):
		app.abrir_ficha(sel.sistema, sel.juego)
		return true
	return false


func _asegurar_visible() -> void:
	var fila := _fila()
	if fila == null:
		return
	var arriba := fila.position.y
	var abajo := arriba + fila.size.y
	var actual := _scroll.scroll_vertical
	var objetivo := actual
	if arriba < actual:
		objetivo = int(arriba)
	elif abajo > actual + _scroll.size.y:
		objetivo = int(abajo - _scroll.size.y)
	if objetivo == actual:
		return
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_scroll, "scroll_vertical", objetivo, 0.18)


func _actualizar_detalle() -> void:
	nombre_sel.text = ""
	detalle_sel.text = ""
	var fila := _fila()
	if fila == null:
		return
	var sel := _juego_sel()
	if fila == fila_recientes:
		nombre_sel.text = sel.juego.nombre
		detalle_sel.text = "%s · %s jugado" % [Config.sistemas[sel.sistema].nombre, Actividad.duracion(sel.total)]
	elif fila == fila_favoritos:
		nombre_sel.text = sel.juego.nombre
		detalle_sel.text = Config.sistemas[sel.sistema].nombre
	else:
		var acceso: Dictionary = accesos[fila.seleccion]
		if acceso.tipo == "sistema":
			nombre_sel.text = Config.sistemas[acceso.id].nombre
			detalle_sel.text = Lanzador.elegir_comando(acceso.id).get("etiqueta", "sin emulador configurado en este dispositivo")
		else:
			nombre_sel.text = Streaming.nombre(acceso.id)
			detalle_sel.text = "Streaming · %s" % str(Config.obtener(["streaming", acceso.id, "host"], ""))


func _on_caratula(clave: String, tex: Texture2D) -> void:
	for t in claves_tarjetas.get(clave, []):
		if is_instance_valid(t):
			t.poner_textura(tex)
