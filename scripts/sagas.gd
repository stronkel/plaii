class_name Sagas
extends RefCounted
## Carpetas de sagas: agrupa los juegos de un sistema que comparten el principio del nombre
## («Golden Sun», «Golden Sun: La Edad Perdida» → «Golden Sun»). Cada juego se puede corregir a mano
## desde su ficha (otra saga o ninguna); las correcciones se guardan en <biblioteca>/sagas.json,
## así valen para todos los perfiles y dispositivos que comparten la biblioteca.

const SIN_SAGA := "-"
## Palabras que solas no son una saga.
const VACIAS := ["super", "the", "new", "mega", "pro", "world", "street", "grand", "the", "el", "la", "los",
	"las", "a", "an", "de", "of", "big", "little", "my", "mi", "classic", "game", "games", "ultimate", "star",
	"neo", "real", "dr", "mr", "sega", "nintendo", "disney"]
const ARTICULOS := ["the", "a", "an", "el", "la", "los", "las"]
const CONECTORES := ["of", "de", "del", "the", "and", "y", "&", "-", "–", ":", "la", "el", "los", "las", "to"]

static var _manual: Dictionary = {}
static var _archivo_leido := ""


static func archivo() -> String:
	return Perfiles.base().get_base_dir().path_join("sagas.json")


static func _cargar() -> void:
	var ruta := archivo()
	if ruta == _archivo_leido:
		return
	_archivo_leido = ruta
	_manual = {}
	if FileAccess.file_exists(ruta):
		var d = JSON.parse_string(FileAccess.get_file_as_string(ruta))
		if typeof(d) == TYPE_DICTIONARY:
			_manual = d


static func _guardar() -> void:
	var f := FileAccess.open(archivo(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_manual, "\t"))


static func _clave(sistema: String, ruta: String) -> String:
	return "%s|%s" % [sistema, ruta.get_file()]


## Corrección manual de un juego: "" = automática, SIN_SAGA = ninguna, otro texto = esa saga.
static func manual(sistema: String, ruta: String) -> String:
	_cargar()
	return str(_manual.get(_clave(sistema, ruta), ""))


static func poner(sistema: String, ruta: String, valor: String) -> void:
	_cargar()
	if valor == "":
		_manual.erase(_clave(sistema, ruta))
	else:
		_manual[_clave(sistema, ruta)] = valor
	_guardar()


static func _palabras(nombre: String) -> PackedStringArray:
	var limpio := nombre.replace(":", " :").replace(" - ", " - ")
	return limpio.split(" ", false)


static func _norm(palabra: String) -> String:
	return palabra.to_lower().strip_edges().trim_suffix(",").trim_suffix(".")


## Saga automática de cada juego (ruta → nombre), solo si hay al menos dos juegos en ella.
static func automaticas(juegos: Array) -> Dictionary:
	var grupos := {}   # clave normalizada → [juego]
	var claves := {}   # ruta → clave
	# Primero por las dos primeras palabras (sin artículo); si no, por la primera si es distintiva.
	var por_dos := {}
	var por_una := {}
	for j in juegos:
		var p := _sin_articulo(_palabras(j.nombre))
		if p.size() >= 2:
			var k2 := _norm(p[0]) + " " + _norm(p[1])
			por_dos[k2] = por_dos.get(k2, 0) + 1
		if p.size() >= 1:
			por_una[_norm(p[0])] = por_una.get(_norm(p[0]), 0) + 1
	for j in juegos:
		var p := _sin_articulo(_palabras(j.nombre))
		var k := ""
		if p.size() >= 2 and por_dos.get(_norm(p[0]) + " " + _norm(p[1]), 0) >= 2:
			k = _norm(p[0]) + " " + _norm(p[1])
		elif p.size() >= 1:
			var w := _norm(p[0])
			if por_una.get(w, 0) >= 2 and w.length() >= 4 and not w in VACIAS and not w.is_valid_int():
				k = w
		if k != "":
			claves[j.ruta] = k
			if not grupos.has(k):
				grupos[k] = []
			grupos[k].append(j)
	var res := {}
	for k in grupos:
		if grupos[k].size() < 2:
			continue
		var nombre := _prefijo_comun(grupos[k])
		for j in grupos[k]:
			res[j.ruta] = nombre
	return res


static func _sin_articulo(p: PackedStringArray) -> PackedStringArray:
	if p.size() > 1 and _norm(p[0]) in ARTICULOS:
		return p.slice(1)
	return p


## Nombre de la saga: las palabras iniciales que comparten todos (con su forma original), sin conectores al final.
static func _prefijo_comun(grupo: Array) -> String:
	var base := _palabras(grupo[0].nombre)
	var n := base.size()
	for j in grupo:
		var p := _palabras(j.nombre)
		var i := 0
		while i < mini(n, p.size()) and _norm(p[i]) == _norm(base[i]):
			i += 1
		n = i
	var res := Array(base.slice(0, n))
	while not res.is_empty() and (_norm(res.back()) in CONECTORES or _norm(res.back()).is_valid_int()):
		res.pop_back()
	if res.is_empty():
		res = Array(base.slice(0, 1))
	return " ".join(res).trim_suffix(":").strip_edges()


## Saga final de cada juego (automática + correcciones), solo las que tienen dos o más juegos.
static func de(sistema: String, juegos: Array) -> Dictionary:
	_cargar()
	var auto := automaticas(juegos)
	var res := {}
	var cuenta := {}
	for j in juegos:
		var m := manual(sistema, j.ruta)
		var s: String = auto.get(j.ruta, "") if m == "" else ("" if m == SIN_SAGA else m)
		if s != "":
			res[j.ruta] = s
			cuenta[s] = cuenta.get(s, 0) + 1
	for r in res.keys():
		if cuenta[res[r]] < 2 and manual(sistema, r) == "":
			res.erase(r)
	return res


## Opciones para la ficha: automática, ninguna y las sagas que ya hay en el sistema.
static func opciones(sistema: String, juegos: Array) -> Array:
	var res: Array = ["", SIN_SAGA]
	var vistas := de(sistema, juegos).values()
	vistas.sort()
	for s in vistas:
		if not s in res:
			res.append(s)
	return res


## Sustituye los juegos de cada saga por una carpeta (en el sitio del primero de ellos).
## Entrada: {nombre, ruta, saga, miembros} para las carpetas.
static func agrupar(sistema: String, juegos: Array, todos: Array) -> Array:
	var mapa := de(sistema, todos)
	var res: Array = []
	var carpetas := {}
	for j in juegos:
		var s: String = mapa.get(j.ruta, "")
		if s == "":
			res.append(j)
		elif carpetas.has(s):
			carpetas[s].miembros.append(j)
		else:
			carpetas[s] = {"nombre": s, "ruta": "saga:" + s, "archivo": "", "saga": s, "miembros": [j]}
			res.append(carpetas[s])
	# Una «carpeta» con un solo juego visible (por el filtro) se muestra como el juego.
	for i in res.size():
		if res[i].has("saga") and res[i].miembros.size() == 1:
			res[i] = res[i].miembros[0]
	return res
