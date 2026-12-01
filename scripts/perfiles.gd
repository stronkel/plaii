class_name Perfiles
extends RefCounted
## Perfiles de usuario. Viven en <biblioteca>/perfiles (compartidos entre PC y Deck si la biblioteca
## está en el NAS) o, sin biblioteca, en user://perfiles. Cada perfil tiene carpeta propia con
## perfil.json (nombre, color, cuenta de RetroAchievements, botones), favoritos.json, actividad.json
## y logros.json. El perfil principal (el primero) usa las carpetas de partidas y capturas de siempre;
## los demás, una subcarpeta con su id dentro de saves/ y capturas/.

const COLORES := ["#6d6af5", "#e5484d", "#2fa36b", "#e0a42f", "#2f7fe0", "#c2448f", "#1f9e8f", "#e0662f"]

static var lista: Array = []         # [{id, nombre, color, principal}]
static var actual: Dictionary = {}
static var _datos: Dictionary = {}   # perfil.json del actual
static var _base := ""


static func base() -> String:
	var bib := str(Config.obtener(["rutas", "biblioteca"], ""))
	if bib != "" and DirAccess.dir_exists_absolute(bib):
		return bib.path_join("perfiles")
	return ProjectSettings.globalize_path("user://perfiles")


## Lee la lista (o crea el perfil principal con los datos que ya hubiera) y elige el último usado.
static func cargar() -> void:
	_base = base()
	DirAccess.make_dir_recursive_absolute(_base)
	var indice := _base.path_join("perfiles.json")
	# Si la biblioteca se creó después, se traen los perfiles que había en este equipo.
	var local := ProjectSettings.globalize_path("user://perfiles")
	if not FileAccess.file_exists(indice) and _base != local and FileAccess.file_exists(local.path_join("perfiles.json")):
		_copiar_carpeta(local, _base)
	lista = []
	if FileAccess.file_exists(indice):
		var d = JSON.parse_string(FileAccess.get_file_as_string(indice))
		if typeof(d) == TYPE_ARRAY:
			lista = d
	if lista.is_empty():
		_crear_principal()
	var ultimo := str(Config.obtener(["interfaz", "perfil"], ""))
	var elegido: Dictionary = lista[0]
	for p in lista:
		if p.id == ultimo:
			elegido = p
	_activar(elegido)


static func _crear_principal() -> void:
	var nombre := OS.get_environment("USERNAME") if OS.get_name() == "Windows" else OS.get_environment("USER")
	if nombre == "" or nombre in ["root", "deck"]:
		nombre = "Jugador 1"
	var p := {"id": "principal", "nombre": nombre.capitalize(), "color": COLORES[0], "principal": true}
	lista = [p]
	_guardar_lista()
	var dir := _base.path_join(p.id)
	DirAccess.make_dir_recursive_absolute(dir)
	# Lo que ya había en este equipo pasa a este perfil.
	for archivo in ["favoritos.json", "actividad.json", "logros.json"]:
		var viejo := ProjectSettings.globalize_path("user://" + archivo)
		if FileAccess.file_exists(viejo) and not FileAccess.file_exists(dir.path_join(archivo)):
			DirAccess.copy_absolute(viejo, dir.path_join(archivo))
	var datos := {}
	if str(Config.obtener(["claves", "ra_token"], "")) != "":
		datos["ra_usuario"] = Config.obtener(["claves", "ra_usuario"], "")
		datos["ra_token"] = Config.obtener(["claves", "ra_token"], "")
	if typeof(Config.obtener(["mandos"], null)) == TYPE_DICTIONARY:
		datos["mandos"] = Config.obtener(["mandos"], {})
	_escribir(dir.path_join("perfil.json"), datos)


static func _activar(p: Dictionary) -> void:
	actual = p
	_datos = {}
	var ruta := archivo("perfil.json")
	if FileAccess.file_exists(ruta):
		var d = JSON.parse_string(FileAccess.get_file_as_string(ruta))
		if typeof(d) == TYPE_DICTIONARY:
			_datos = d
	Favoritos.recargar()
	if not _datos.has("nombre"):
		_datos["nombre"] = p.nombre
		_datos["color"] = p.color
		_escribir(archivo("perfil.json"), _datos)
	if str(Config.obtener(["interfaz", "perfil"], "")) != p.id:
		Config.poner(["interfaz", "perfil"], p.id)
		Config.guardar()


## Vuelve a leer el perfil actual (tras bajar sus datos de la nube): nombre y color incluidos.
static func recargar_actual() -> void:
	_activar(actual)
	var cambio := false
	for clave in ["nombre", "color"]:
		if _datos.has(clave) and str(_datos[clave]) != str(actual.get(clave)):
			actual[clave] = _datos[clave]
			cambio = true
	if cambio:
		_guardar_lista()


static func cambiar(id: String) -> void:
	for p in lista:
		if p.id == id:
			_activar(p)
			return


## Archivo del perfil actual (favoritos.json, actividad.json, logros.json, perfil.json).
static func archivo(nombre: String) -> String:
	if actual.is_empty():
		cargar()
	var dir := _base.path_join(str(actual.id))
	DirAccess.make_dir_recursive_absolute(dir)
	return dir.path_join(nombre)


## ¿Algún perfil de este equipo tiene ya su cuenta de Plaii conectada?
static func alguno_con_cuenta() -> bool:
	if actual.is_empty():
		cargar()
	for p in lista:
		var r := _base.path_join(str(p.id)).path_join("perfil.json")
		var d = JSON.parse_string(FileAccess.get_file_as_string(r)) if FileAccess.file_exists(r) else null
		if typeof(d) == TYPE_DICTIONARY and typeof(d.get("cuenta")) == TYPE_DICTIONARY and str(d.cuenta.get("acceso", "")) != "":
			return true
	return false


## Subcarpeta de partidas y capturas: "" para el principal, el id para los demás.
static func subcarpeta() -> String:
	if actual.is_empty():
		cargar()
	return "" if actual.get("principal", false) else str(actual.id)


static func obtener(ruta: Array, por_defecto: Variant = null) -> Variant:
	if actual.is_empty():
		cargar()
	var nodo: Variant = _datos
	for clave in ruta:
		if typeof(nodo) != TYPE_DICTIONARY or not nodo.has(clave):
			return por_defecto
		nodo = nodo[clave]
	return nodo


static func poner(ruta: Array, valor: Variant) -> void:
	var nodo: Dictionary = _datos
	for i in ruta.size() - 1:
		if typeof(nodo.get(ruta[i])) != TYPE_DICTIONARY:
			nodo[ruta[i]] = {}
		nodo = nodo[ruta[i]]
	if valor == null or (typeof(valor) == TYPE_STRING and valor == ""):
		nodo.erase(ruta[-1])
	else:
		nodo[ruta[-1]] = valor
	_escribir(archivo("perfil.json"), _datos)


static func crear(nombre: String, color: String) -> Dictionary:
	var id := nombre.to_lower().validate_filename().replace(" ", "-").left(20)
	if id == "" or id == "principal":
		id = "perfil"
	var base_id := id
	var n := 2
	while lista.any(func(p): return p.id == id):
		id = "%s-%d" % [base_id, n]
		n += 1
	var p := {"id": id, "nombre": nombre, "color": color, "principal": false}
	lista.append(p)
	_guardar_lista()
	return p


static func editar(id: String, nombre: String, color: String) -> void:
	for p in lista:
		if p.id == id:
			p.nombre = nombre
			p.color = color
	_guardar_lista()
	if actual.get("id") == id:
		poner(["nombre"], nombre)
		poner(["color"], color)


## Quita el perfil de la lista (su carpeta se conserva, por si acaso). El principal no se borra.
static func borrar(id: String) -> bool:
	for i in lista.size():
		if lista[i].id == id and not lista[i].get("principal", false):
			lista.remove_at(i)
			_guardar_lista()
			if actual.get("id") == id:
				_activar(lista[0])
			return true
	return false


## Foto del perfil (avatar.png en su carpeta; viaja con el perfil por el NAS o la nube), o null.
static var _fotos: Dictionary = {}   # ruta → [mtime, textura]


static func ruta_foto(p: Dictionary) -> String:
	if _base == "":
		cargar()
	return _base.path_join(str(p.get("id", ""))).path_join("avatar.png")


static func foto(p: Dictionary) -> Texture2D:
	var r := ruta_foto(p)
	if not FileAccess.file_exists(r):
		return null
	var mt := FileAccess.get_modified_time(r)
	if _fotos.has(r) and _fotos[r][0] == mt:
		return _fotos[r][1]
	var img := Image.load_from_file(r)
	if img == null:
		return null
	var t := ImageTexture.create_from_image(img)
	_fotos[r] = [mt, t]
	return t


## Recorta al centro en cuadrado y la guarda a 256×256.
static func poner_foto(p: Dictionary, origen: String) -> bool:
	var img := Image.load_from_file(origen)
	if img == null or img.is_empty():
		return false
	var lado := mini(img.get_width(), img.get_height())
	img = img.get_region(Rect2i((img.get_width() - lado) / 2, (img.get_height() - lado) / 2, lado, lado))
	img.resize(256, 256, Image.INTERPOLATE_LANCZOS)
	var r := ruta_foto(p)
	DirAccess.make_dir_recursive_absolute(r.get_base_dir())
	return img.save_png(r) == OK


static func quitar_foto(p: Dictionary) -> void:
	var r := ruta_foto(p)
	if FileAccess.file_exists(r):
		DirAccess.remove_absolute(r)
	_fotos.erase(r)


## Círculo con la foto (o la inicial sobre el color del perfil).
static func circulo(p: Dictionary, tam: int, borde := 0, color_borde := Color.WHITE) -> PanelContainer:
	var c := PanelContainer.new()
	c.custom_minimum_size = Vector2(tam, tam)
	var s := Tema.caja(Color(str(p.get("color", "#6d6af5"))), tam / 2, 0)
	if borde > 0:
		s.border_color = color_borde
		s.set_border_width_all(borde)
	c.add_theme_stylebox_override("panel", s)
	c.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var t := foto(p)
	if t:
		var tr := TextureRect.new()
		tr.texture = t
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(tr)
	else:
		var l := Tema.etiqueta(int(tam * 0.46), Color.WHITE, true)
		l.text = inicial(p)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(l)
	return c


static func inicial(p: Dictionary) -> String:
	return str(p.get("nombre", "?")).left(1).to_upper()


static func _guardar_lista() -> void:
	_escribir(_base.path_join("perfiles.json"), lista)


static func _escribir(ruta: String, datos: Variant) -> void:
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(datos, "  "))


static func _copiar_carpeta(desde: String, hasta: String) -> void:
	DirAccess.make_dir_recursive_absolute(hasta)
	for f in DirAccess.get_files_at(desde):
		DirAccess.copy_absolute(desde.path_join(f), hasta.path_join(f))
	for d in DirAccess.get_directories_at(desde):
		_copiar_carpeta(desde.path_join(d), hasta.path_join(d))
