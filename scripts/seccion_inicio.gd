class_name SeccionInicio
extends Seccion
## Inicio: «Seguir jugando» (últimos juegos de este dispositivo) y accesos a cada sistema.
## A: jugar / abrir sistema · arriba/abajo: cambiar de fila

const MAX_RECIENTES := 10
const TAM_SISTEMA := Vector2(220, 110)

var fila_recientes: Fila
var fila_sistemas: Fila
var filas: Array = []          # solo las que tienen tarjetas
var fila_actual := 0
var recientes: Array = []      # [{sistema, juego, total}]
var ids_sistemas: Array = []
var clave_a_reciente: Dictionary = {}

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

	fila_recientes = Fila.new("Seguir jugando")
	fila_sistemas = Fila.new("Sistemas", TAM_SISTEMA)
	columna.add_child(fila_recientes)
	columna.add_child(fila_sistemas)

	var hueco := Control.new()
	hueco.size_flags_vertical = SIZE_EXPAND_FILL
	columna.add_child(hueco)

	nombre_sel = App.etiqueta(30, Color("#f2f2f2"))
	detalle_sel = App.etiqueta(18, Color("#8a90a0"))
	columna.add_child(nombre_sel)
	columna.add_child(detalle_sel)


func _ready() -> void:
	app.medios.caratula_lista.connect(_on_caratula)


func al_mostrar() -> void:
	refrescar()


func ayuda() -> String:
	return "A  Abrir      LT / RT  Sección      B (x2)  Salir"


## Reconstruye las filas con la actividad y los índices actuales.
func refrescar() -> void:
	var fila_previa: Fila = filas[fila_actual] if fila_actual < filas.size() else null
	fila_recientes.limpiar()
	fila_sistemas.limpiar()
	clave_a_reciente.clear()
	recientes.clear()

	for r in Actividad.recientes(MAX_RECIENTES):
		if not Config.sistemas.has(r.sistema):
			continue
		var juego := _buscar_juego(r.sistema, r.ruta)
		recientes.append({"sistema": r.sistema, "juego": juego, "total": r.total})
		var t := Tarjeta.new(juego.nombre)
		fila_recientes.agregar(t)
		var clave := Medios.clave_de(r.sistema, juego)
		clave_a_reciente[clave] = recientes.size() - 1
		app.medios.pedir(r.sistema, juego)

	ids_sistemas = Config.ids_sistemas()
	for id in ids_sistemas:
		var n := Indice.cargar(id).size()
		var cuenta := "%d juegos" % n if n > 0 else "sin escanear"
		fila_sistemas.agregar(Tarjeta.new("%s\n%s" % [Config.sistemas[id].nombre, cuenta], TAM_SISTEMA))

	filas = []
	for f in [fila_recientes, fila_sistemas]:
		f.visible = not f.vacia()
		if not f.vacia():
			filas.append(f)

	vacio.visible = not Config.configurado()
	vacio.text = "Bienvenido a Plaii. Para empezar, ve a Ajustes (RT) y pon la carpeta de ROMs del NAS y tu clave de iiDB."

	fila_actual = maxi(filas.find(fila_previa), 0)
	if not filas.is_empty():
		filas[fila_actual].activar(true)
	_actualizar_detalle()


func mover(d: Vector2i) -> void:
	if filas.is_empty():
		return
	if d.y != 0:
		var nueva := clampi(fila_actual + d.y, 0, filas.size() - 1)
		if nueva != fila_actual:
			filas[fila_actual].activar(false)
			fila_actual = nueva
			filas[fila_actual].activar(true)
	elif d.x != 0:
		filas[fila_actual].mover(d.x)
	_actualizar_detalle()


func entrada(event: InputEvent) -> bool:
	if not event.is_action_pressed("ui_accept") or filas.is_empty():
		return false
	var fila: Fila = filas[fila_actual]
	if fila == fila_recientes:
		var r: Dictionary = recientes[fila.seleccion]
		app.jugar(r.sistema, r.juego)
	else:
		app.abrir_sistema(ids_sistemas[fila.seleccion])
	return true


func _actualizar_detalle() -> void:
	nombre_sel.text = ""
	detalle_sel.text = ""
	if filas.is_empty():
		return
	var fila: Fila = filas[fila_actual]
	if fila == fila_recientes:
		var r: Dictionary = recientes[fila.seleccion]
		nombre_sel.text = r.juego.nombre
		detalle_sel.text = "%s · %s jugado" % [Config.sistemas[r.sistema].nombre, _duracion(r.total)]
	else:
		var id: String = ids_sistemas[fila.seleccion]
		nombre_sel.text = Config.sistemas[id].nombre
		var cmd := Lanzador.elegir_comando(id)
		detalle_sel.text = cmd.get("etiqueta", "sin emulador configurado en este dispositivo")


## Busca el juego en la caché del índice; si ya no está, lo reconstruye a partir de la ruta.
func _buscar_juego(sistema_id: String, ruta: String) -> Dictionary:
	for j in Indice.cargar(sistema_id):
		if j.ruta == ruta:
			return j
	return {"nombre": ruta.get_file().get_basename(), "archivo": ruta.get_file(), "ruta": ruta}


func _on_caratula(clave: String, tex: Texture2D) -> void:
	var i: int = clave_a_reciente.get(clave, -1)
	if i >= 0 and i < fila_recientes.tarjetas.size():
		fila_recientes.tarjetas[i].poner_textura(tex)


static func _duracion(segundos: int) -> String:
	if segundos < 60:
		return "%d s" % segundos
	if segundos < 3600:
		return "%d min" % (segundos / 60)
	return "%d h %d min" % [segundos / 3600, (segundos % 3600) / 60]
