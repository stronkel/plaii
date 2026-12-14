class_name BibliotecaMusica
extends RefCounted
## Lo que hay en las carpetas de música enlazadas (NAS, disco, USB): cada carpeta con canciones es un
## disco (Artista/Disco/pistas o Disco/pistas), lo suelto en la raíz va a «Sueltas» y cada .m3u es una
## lista. La portada es cover/folder/front.jpg|png de la carpeta (o la primera imagen que haya).
## Se guarda lo leído para enseñarlo al momento la próxima vez; se vuelve a leer en otro hilo.

const EXT_LISTAS := ["m3u", "m3u8"]
const EXT_IMAGEN := ["jpg", "jpeg", "png", "webp"]
const PORTADAS := ["cover", "folder", "front", "portada", "album"]
const PROFUNDIDAD := 5


## Carpetas de música: la de «Mi música» (si existe) y las añadidas en Música.
static func fuentes() -> Array:
	var res: Array = []
	var personal := Sonidos.carpeta_personal()
	if DirAccess.dir_exists_absolute(personal):
		res.append({"nombre": "Mi música", "ruta": personal})
	var extra = Config.obtener(["musica", "carpetas"], [])
	if typeof(extra) == TYPE_ARRAY:
		for r in extra:
			if str(r) != personal:
				res.append({"nombre": _nombre_fuente(str(r)), "ruta": str(r)})
	return res


static func _nombre_fuente(ruta: String) -> String:
	var limpio := ruta.rstrip("/\\")
	var n := limpio.get_file()
	return n if n != "" else limpio


static func anadir_fuente(ruta: String) -> void:
	var extra = Config.obtener(["musica", "carpetas"], [])
	if typeof(extra) != TYPE_ARRAY:
		extra = []
	if ruta not in extra:
		extra.append(ruta)
	Config.poner(["musica", "carpetas"], extra)
	Config.guardar()


static func quitar_fuente(ruta: String) -> void:
	var extra = Config.obtener(["musica", "carpetas"], [])
	if typeof(extra) == TYPE_ARRAY:
		extra.erase(ruta)
		Config.poner(["musica", "carpetas"], extra)
		Config.guardar()


static func _cache(ruta: String) -> String:
	return Datos.u("musica/%s.json" % ruta.md5_text())


## Lo último leído de esa carpeta ({discos, listas}) o {} si nunca se leyó.
static func guardado(ruta: String) -> Dictionary:
	var c := _cache(ruta)
	if not FileAccess.file_exists(c):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(c))
	return d if typeof(d) == TYPE_DICTIONARY else {}


## Lee la carpeta entera (llamar desde otro hilo: en un NAS tarda). Devuelve {discos, listas} y lo guarda.
static func escanear(raiz: String) -> Dictionary:
	var discos: Array = []
	var listas: Array = []
	_recorrer(raiz, raiz, 0, discos, listas)
	discos.sort_custom(func(a, b): return (str(a.artista) + str(a.nombre)).naturalnocasecmp_to(str(b.artista) + str(b.nombre)) < 0)
	listas.sort_custom(func(a, b): return str(a.nombre).naturalnocasecmp_to(str(b.nombre)) < 0)
	var res := {"discos": discos, "listas": listas}
	var c := _cache(raiz)
	DirAccess.make_dir_recursive_absolute(c.get_base_dir())
	var f := FileAccess.open(c, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(res))
	return res


static func _recorrer(raiz: String, carpeta: String, nivel: int, discos: Array, listas: Array) -> void:
	var d := DirAccess.open(carpeta)
	if d == null:
		return
	d.include_hidden = false
	var pistas: Array = []
	var imagenes: Array = []
	for f in d.get_files():
		var ext := f.get_extension().to_lower()
		var ruta := carpeta.path_join(f)
		if ext in Sonidos.EXT_MUSICA:
			pistas.append(ruta)
		elif ext in EXT_IMAGEN:
			imagenes.append(ruta)
		elif ext in EXT_LISTAS:
			var l := _leer_lista(ruta)
			if not l.is_empty():
				listas.append({"nombre": f.get_basename(), "ruta": ruta, "pistas": l})
	if not pistas.is_empty():
		pistas.sort_custom(func(a, b): return str(a).get_file().naturalnocasecmp_to(str(b).get_file()) < 0)
		var es_raiz := carpeta == raiz
		var padre := carpeta.get_base_dir()
		discos.append({
			"nombre": "Sueltas" if es_raiz else carpeta.get_file(),
			"artista": "" if es_raiz or padre == raiz or nivel < 2 else padre.get_file(),
			"ruta": carpeta,
			"pistas": pistas,
			"portada": _portada(imagenes),
		})
	if nivel >= PROFUNDIDAD:
		return
	for sub in d.get_directories():
		if not sub.begins_with("."):
			_recorrer(raiz, carpeta.path_join(sub), nivel + 1, discos, listas)


static func _portada(imagenes: Array) -> String:
	for nombre in PORTADAS:
		for r in imagenes:
			if str(r).get_file().get_basename().to_lower() == nombre:
				return r
	return imagenes[0] if not imagenes.is_empty() else ""


## Pistas de un .m3u (rutas relativas a la lista o absolutas; las que no existen se saltan).
static func _leer_lista(ruta: String) -> Array:
	var res: Array = []
	var base := ruta.get_base_dir()
	for linea in FileAccess.get_file_as_string(ruta).split("\n"):
		var l := linea.strip_edges()
		if l == "" or l.begins_with("#"):
			continue
		l = l.replace("\\", "/")
		var r := l if l.is_absolute_path() or l.begins_with("/") else base.path_join(l)
		if r.get_extension().to_lower() in Sonidos.EXT_MUSICA and FileAccess.file_exists(r):
			res.append(r)
	return res


## Artistas de una lista de discos: [{nombre, discos: [índices]}], ordenados.
static func artistas(discos: Array) -> Array:
	var por := {}
	for i in discos.size():
		var a := str(discos[i].get("artista", ""))
		if a == "":
			a = "Sin artista"
		if not por.has(a):
			por[a] = []
		por[a].append(i)
	var res: Array = []
	for a in por:
		res.append({"nombre": a, "discos": por[a]})
	res.sort_custom(func(x, y): return str(x.nombre).naturalnocasecmp_to(str(y.nombre)) < 0)
	return res


## Todas las pistas de todos los discos (para «Todo aleatorio»).
static func todas(discos: Array) -> Array:
	var res: Array = []
	for d in discos:
		res.append_array(d.pistas)
	return res
