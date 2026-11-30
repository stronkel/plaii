class_name SeccionInicio
extends Seccion
## Inicio, al estilo de una consola:
##   - Carrusel en bucle con los últimos juegos y los favoritos; al final, «Biblioteca».
##   - Debajo, nombre y datos del elegido.
##   - Abajo, fila de iconos redondos: cada sistema y las entradas de streaming.
## A: jugar / abrir · X: favorito · Y: ficha · arriba/abajo: carrusel ↔ iconos

const MAX_RECIENTES := 12
const COLOR_STREAMING := Color("#3a4256")

var carrusel: Carrusel
var iconos: FilaIconos
var en_iconos := false

# Contenido, en el mismo orden que las tarjetas / iconos.
var mosaico_claves: Dictionary = {}   # clave de imagen -> hueco del mosaico «Biblioteca»
var tarjeta_biblio: Tarjeta
var juegos_carrusel: Array = []   # [{tipo: "juego", sistema, juego, total, reciente} | {tipo: "biblioteca"}]
var accesos: Array = []           # [{tipo: "sistema" | "streaming", id}]
var claves_tarjetas: Dictionary = {}

var bienvenida: PanelContainer
var nombre_sel: Label
var detalle_sel: Label
var nombre_icono: Label


func _init(p_app: Node) -> void:
	super(p_app)
	var columna := VBoxContainer.new()
	columna.set_anchors_preset(PRESET_FULL_RECT)
	columna.add_theme_constant_override("separation", 6)
	add_child(columna)

	carrusel = Carrusel.new()
	carrusel.size_flags_horizontal = SIZE_EXPAND_FILL
	columna.add_child(carrusel)

	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 6)
	var sangria := MarginContainer.new()
	sangria.add_theme_constant_override("margin_left", int(Carrusel.X_SELECCION) - 4)
	sangria.add_child(info)
	columna.add_child(sangria)
	nombre_sel = Tema.etiqueta(30, Tema.TEXTO, true)
	info.add_child(nombre_sel)
	var pildora := PanelContainer.new()
	pildora.add_theme_stylebox_override("panel", Tema.pildora(Tema.SUPERFICIE, 16, 6))
	pildora.size_flags_horizontal = SIZE_SHRINK_BEGIN
	detalle_sel = Tema.etiqueta(17, Tema.TEXTO_SUAVE, true)
	pildora.add_child(detalle_sel)
	info.add_child(pildora)

	bienvenida = PanelContainer.new()
	bienvenida.add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE, Tema.RADIO, 10, 0, Tema.ACENTO, 22))
	bienvenida.size_flags_horizontal = SIZE_SHRINK_CENTER
	var texto := Tema.etiqueta(20, Tema.TEXTO, true)
	texto.text = "¡Hola! Para empezar, ve a Ajustes (RT) y pon la carpeta de ROMs del NAS y tu clave de iiDB."
	texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texto.custom_minimum_size.x = 640
	bienvenida.add_child(texto)
	bienvenida.visible = false
	columna.add_child(bienvenida)

	var hueco := Control.new()
	hueco.size_flags_vertical = SIZE_EXPAND_FILL
	columna.add_child(hueco)

	iconos = FilaIconos.new()
	columna.add_child(iconos)
	nombre_icono = Tema.etiqueta(15, Tema.ACENTO, true)
	nombre_icono.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	columna.add_child(nombre_icono)


func _ready() -> void:
	app.medios.caratula_lista.connect(_on_caratula)
	carrusel.pulsada.connect(_on_carrusel_pulsado)
	iconos.pulsado.connect(_on_icono_pulsado)
	app.favoritos_cambiados.connect(func(): if is_visible_in_tree(): refrescar())


func al_mostrar() -> void:
	if en_avatar:
		en_avatar = false
		app.marcar_avatar(false)
	refrescar()


func titulo() -> String:
	if en_iconos:
		var a: Dictionary = accesos[iconos.seleccion] if iconos.seleccion < accesos.size() else {}
		if a.is_empty():
			return "Inicio"
		return Config.sistemas[a.id].nombre if a.tipo == "sistema" else Streaming.nombre(a.id)
	var c := _sel_carrusel()
	if c.is_empty():
		return "Inicio"
	if c.tipo == "disco":
		return str(c.disco.etiqueta)
	return c.juego.nombre if c.tipo == "juego" else "Biblioteca"


func ayuda() -> Array:
	if en_avatar:
		return [["B", "Volver"], ["A", "Mi perfil"]]
	var c := _sel_carrusel()
	if not en_iconos and c.get("tipo", "") == "juego":
		return [["Y", "Ficha"], ["X", "Favorito"], ["Start", "Opciones"], ["B", "Salir"], ["A", "Jugar"]]
	return [["B", "Salir"], ["A", "Abrir"]]


# ---------- Construcción ----------

## Reconstruye el carrusel y los iconos con la actividad, los favoritos y los índices actuales.
func refrescar() -> void:
	var previo := _sel_carrusel()
	carrusel.limpiar()
	claves_tarjetas.clear()
	juegos_carrusel.clear()

	# Disco metido en el lector: el primero y en grande, como en una consola.
	var disco: Dictionary = app.lector.disco if app.lector else {}
	if not disco.is_empty():
		var td := Tarjeta.new(str(disco.etiqueta), Carrusel.TAM)
		td.poner_icono("disco", Tema.ACENTO)
		carrusel.agregar(td)
		juegos_carrusel.append({"tipo": "disco", "disco": disco})
	var vistos := {}
	for r in Actividad.recientes(MAX_RECIENTES):
		if Config.sistemas.has(r.sistema):
			_agregar_juego(r.sistema, _buscar_juego(r.sistema, r.ruta), r.total, true)
			vistos[r.sistema + "|" + r.ruta] = true
	for f in Favoritos.lista():
		if Config.sistemas.has(f.sistema) and not vistos.has(f.sistema + "|" + f.ruta):
			var stats := Actividad.de_juego(f.sistema, f.ruta)
			_agregar_juego(f.sistema, _buscar_juego(f.sistema, f.ruta), stats.total, false)
	carrusel.agregar(_tarjeta_biblioteca(vistos))
	juegos_carrusel.append({"tipo": "biblioteca"})

	# Recupera la selección anterior si sigue existiendo.
	for i in juegos_carrusel.size():
		var c: Dictionary = juegos_carrusel[i]
		if c.get("tipo") == previo.get("tipo") and c.get("juego", {}).get("ruta") == previo.get("juego", {}).get("ruta"):
			carrusel.seleccion = i
			break

	var sel_icono := iconos.seleccion
	iconos.limpiar()
	accesos.clear()
	for id in Config.ids_con_juegos():
		accesos.append({"tipo": "sistema", "id": id})
		iconos.agregar(Tema.color_sistema(id), Tema.sigla_sistema(id), "", Emblemas.glifo(id))
	for id in Streaming.configuradas():
		accesos.append({"tipo": "streaming", "id": id})
		iconos.agregar(COLOR_STREAMING, "", str(Config.streaming[id].get("icono", "streaming")))
	iconos.seleccion = clampi(sel_icono, 0, maxi(accesos.size() - 1, 0))

	bienvenida.visible = not Config.configurado()
	if iconos.vacia():
		en_iconos = false
	carrusel.activo = not en_iconos
	carrusel.terminar()
	iconos.activar(en_iconos)
	_actualizar_detalle()


## Disco recién metido: se elige en el carrusel para jugarlo o verlo con A.
func elegir_disco() -> void:
	if juegos_carrusel.is_empty() or juegos_carrusel[0].get("tipo") != "disco":
		return
	en_iconos = false
	iconos.activar(false)
	for t in carrusel.tarjetas:
		t.seleccionar(false)
	carrusel.activo = true
	carrusel.seleccion = 0
	carrusel.terminar()
	_actualizar_detalle()
	if app.actual == app.INICIO:
		app.titulo.text = titulo()


## «Biblioteca»: mosaico con 4 juegos de la biblioteca (de sistemas distintos si se puede, y que no
## estén ya en el carrusel) y el total de juegos. Cambia cada día.
func _tarjeta_biblioteca(vistos: Dictionary) -> Tarjeta:
	var t := Tarjeta.new("", Carrusel.TAM)
	var por_sistema: Array = []
	var total := 0
	for id in Config.ids_sistemas():
		var lista: Array = Indice.cargar(id)
		total += lista.size()
		if not lista.is_empty():
			por_sistema.append({"id": id, "juegos": lista})
	var elegidos: Array = []   # [{sistema, juego}]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Time.get_date_string_from_system())
	var ronda := 0
	while elegidos.size() < 4 and not por_sistema.is_empty() and ronda < 12:
		for s in por_sistema:
			if elegidos.size() >= 4:
				break
			var j: Dictionary = s.juegos[rng.randi_range(0, s.juegos.size() - 1)]
			if vistos.has(s.id + "|" + j.ruta) or elegidos.any(func(e): return e.juego.ruta == j.ruta):
				continue
			elegidos.append({"sistema": s.id, "juego": j})
		ronda += 1
	var huecos: Array = []
	var ids := Config.ids_sistemas()
	for i in 4:
		var id: String = elegidos[i].sistema if i < elegidos.size() else (ids[i % ids.size()] if not ids.is_empty() else "")
		huecos.append({"color": Tema.color_sistema(id).darkened(0.1 * (i % 2)), "sigla": Tema.sigla_sistema(id)})
	t.poner_mosaico(huecos, "%d %s" % [total, "juego" if total == 1 else "juegos"] if total > 0 else "Vacía: añade juegos")
	mosaico_claves.clear()
	tarjeta_biblio = t
	for i in elegidos.size():
		var clave := Medios.clave_de(elegidos[i].sistema, elegidos[i].juego)
		mosaico_claves[clave] = i
		var tex: Texture2D = app.medios.textura(clave)
		if tex:
			t.poner_textura_mosaico(i, tex)
		else:
			app.medios.pedir(elegidos[i].sistema, elegidos[i].juego)
	return t


func _agregar_juego(sistema_id: String, juego: Dictionary, total: int, reciente: bool) -> void:
	juego = AjustesJuego.con_nombre(sistema_id, juego)
	var t := Tarjeta.new(juego.nombre, Carrusel.TAM)
	t.poner_sistema(sistema_id)
	t.poner_favorito(Favoritos.es_favorito(sistema_id, juego.ruta))
	var clave := Medios.clave_de(sistema_id, juego)
	if not claves_tarjetas.has(clave):
		claves_tarjetas[clave] = []
	claves_tarjetas[clave].append(t)
	app.medios.pedir(sistema_id, juego)
	carrusel.agregar(t)
	juegos_carrusel.append({"tipo": "juego", "sistema": sistema_id, "juego": juego, "total": total, "reciente": reciente})


## Busca el juego en la caché del índice; si ya no está, lo reconstruye a partir de la ruta.
func _buscar_juego(sistema_id: String, ruta: String) -> Dictionary:
	for j in Indice.cargar(sistema_id):
		if j.ruta == ruta:
			return j
	return {"nombre": ruta.get_file().get_basename(), "archivo": ruta.get_file(), "ruta": ruta}


# ---------- Navegación ----------

## Para el fondo con la imagen del juego: {sistema, juego} o {}.
func juego_actual() -> Dictionary:
	var c := _sel_carrusel()
	if en_iconos or c.get("tipo") != "juego":
		return {}
	return {"sistema": c.sistema, "juego": c.juego}


func _sel_carrusel() -> Dictionary:
	if carrusel.vacio() or carrusel.seleccion >= juegos_carrusel.size():
		return {}
	return juegos_carrusel[carrusel.seleccion]


## ▲ desde el carrusel: el avatar de arriba (A abre «Mi perfil»).
var en_avatar := false


func _salir_avatar() -> void:
	en_avatar = false
	app.marcar_avatar(false)
	carrusel.activar(true)


func mover(d: Vector2i) -> void:
	if en_avatar:
		if d.y > 0:
			_salir_avatar()
			_actualizar_detalle()
		return
	if d.y < 0 and not en_iconos:
		en_avatar = true
		carrusel.activar(false)
		app.marcar_avatar(true)
		app.actualizar_ayuda()
		return
	if d.y > 0 and not en_iconos and not iconos.vacia():
		en_iconos = true
		carrusel.activar(false)
		iconos.activar(true)
	elif d.y < 0 and en_iconos:
		en_iconos = false
		iconos.activar(false)
		carrusel.activar(true)
	elif d.x != 0:
		if en_iconos:
			iconos.mover(d.x)
		else:
			carrusel.mover(d.x)
	_actualizar_detalle()


func entrada(event: InputEvent) -> bool:
	if en_avatar:
		if event.is_action_pressed("ui_accept"):
			app.abrir_perfiles()
			return true
		if event.is_action_pressed("ui_cancel"):
			_salir_avatar()
			_actualizar_detalle()
			return true
		return false
	if event.is_action_pressed("ui_accept"):
		if en_iconos:
			if iconos.seleccion < accesos.size():
				var a: Dictionary = accesos[iconos.seleccion]
				if a.tipo == "sistema":
					app.abrir_sistema(a.id)
				else:
					app.jugar_streaming(a.id)
		else:
			var c := _sel_carrusel()
			if c.get("tipo") == "juego":
				app.jugar(c.sistema, c.juego)
			elif c.get("tipo") == "biblioteca":
				app.abrir_biblioteca()
			elif c.get("tipo") == "disco":
				app.abrir_disco(c.disco)
		return true
	var sel := _sel_carrusel()
	if en_iconos or sel.get("tipo", "") != "juego":
		return false
	if event.is_action_pressed("accion_x"):
		var ahora := Favoritos.alternar(sel.sistema, sel.juego.ruta)
		app.mostrar_estado("%s %s favoritos." % [sel.juego.nombre, "añadido a" if ahora else "quitado de"])
		app.favoritos_cambiados.emit()
		return true
	if event.is_action_pressed("accion_y"):
		app.abrir_ficha(sel.sistema, sel.juego)
		return true
	if event.is_action_pressed("filtro"):
		# Start: las mismas opciones que en Juegos (jugar desde un estado, nombre, carátula, BIOS…).
		app.abrir_modal(MenuJuego.new(app, self, sel.sistema, sel.juego))
		return true
	return false


func rueda(paso: int) -> void:
	mover(Vector2i(paso, 0))


## Ratón: un clic selecciona; un clic sobre lo ya seleccionado lo abre o lo juega.
func _on_carrusel_pulsado(_i: int, ya: bool) -> void:
	if en_iconos:
		en_iconos = false
		iconos.activar(false)
		carrusel.activar(true)
	_actualizar_detalle()
	if ya:
		PistaBoton._pulsar("ui_accept")


func _on_icono_pulsado(_i: int, ya: bool) -> void:
	if not en_iconos:
		en_iconos = true
		carrusel.activar(false)
	iconos.activar(true)
	_actualizar_detalle()
	if ya:
		PistaBoton._pulsar("ui_accept")


func _actualizar_detalle() -> void:
	var c := _sel_carrusel()
	nombre_icono.text = ""
	if en_iconos and iconos.seleccion < accesos.size():
		var a: Dictionary = accesos[iconos.seleccion]
		nombre_icono.text = Config.sistemas[a.id].nombre if a.tipo == "sistema" else Streaming.nombre(a.id)
	if c.get("tipo") == "juego":
		nombre_sel.text = c.juego.nombre
		var partes: Array[String] = [Config.sistemas[c.sistema].nombre]
		if c.total > 0:
			partes.append("%s jugado" % Actividad.duracion(c.total))
		if Favoritos.es_favorito(c.sistema, c.juego.ruta):
			partes.append("favorito")
		detalle_sel.text = "  ·  ".join(partes)
	elif c.get("tipo") == "disco":
		nombre_sel.text = str(c.disco.etiqueta)
		detalle_sel.text = "%s en el lector  ·  A: %s" % [LectorDiscos.nombre_tipo(c.disco.tipo), "jugar" if LectorDiscos.es_juego(c.disco) else "reproducir"]
	elif c.get("tipo") == "biblioteca":
		nombre_sel.text = "Biblioteca"
		var total := 0
		for id in Config.ids_sistemas():
			total += Indice.cargar(id).size()
		detalle_sel.text = "%d juegos en %d sistemas" % [total, Config.ids_sistemas().size()]
	else:
		nombre_sel.text = ""
		detalle_sel.text = ""
	detalle_sel.get_parent().visible = detalle_sel.text != ""
	app.actualizar_ayuda()


func _on_caratula(clave: String, tex: Texture2D) -> void:
	if mosaico_claves.has(clave) and is_instance_valid(tarjeta_biblio):
		tarjeta_biblio.poner_textura_mosaico(mosaico_claves[clave], tex)
	for t in claves_tarjetas.get(clave, []):
		if is_instance_valid(t):
			t.poner_textura(tex)
