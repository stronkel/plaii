class_name Indice
extends RefCounted
## Caché local del índice de cada sistema: permite mostrar la biblioteca al instante
## mientras se reescanea el NAS en segundo plano.
## Se guarda en JSON; pasará a SQLite cuando el índice necesite consultas (filtros, favoritos).


static func _ruta(sistema_id: String) -> String:
	return Datos.u("indice_%s.json" % sistema_id)


## Copia compartida en la biblioteca (<biblioteca>/indice), con rutas portables: un dispositivo nuevo
## ve los juegos al momento, sin escanear.
static func _ruta_compartida(sistema_id: String) -> String:
	var bib := str(Config.obtener(["rutas", "biblioteca"], ""))
	return "" if bib == "" else bib.path_join("indice").path_join(sistema_id + ".json")


## Índices ya leídos, por archivo: [fecha de modificación, juegos]. Leer un índice de 3000 juegos
## cuesta ~8 ms (más en la Deck) y se pedía muchas veces seguidas (tira de consolas, Inicio…).
## Si el archivo cambia (otro equipo reescanea en el NAS), se vuelve a leer.
static var _cache: Dictionary = {}
static var _cerrojo := Mutex.new()


static func cargar(sistema_id: String) -> Array:
	var _t := Tirones.t()
	var _r := _cargar_medido(sistema_id)
	Tirones.fin("índice " + sistema_id, _t)
	return _r


static func _cargar_medido(sistema_id: String) -> Array:
	return _leer(sistema_id).duplicate(true)   # copia: quien la recibe puede cambiarla


## Solo para leer (no cambiar): la lista compartida, sin copiarla.
static func ver(sistema_id: String) -> Array:
	return _leer(sistema_id)


## Un juego por su ruta (copia), o {}.
static func buscar(sistema_id: String, ruta: String) -> Dictionary:
	for j in _leer(sistema_id):
		if j.ruta == ruta:
			return j.duplicate(true)
	return {}


## Cuántos juegos tiene (sin copiar nada).
static func cuantos(sistema_id: String) -> int:
	return _leer(sistema_id).size()


static func _leer(sistema_id: String) -> Array:
	var ruta := _ruta(sistema_id)
	var compartida := false
	if not FileAccess.file_exists(ruta):
		ruta = _ruta_compartida(sistema_id)
		compartida = true
		if ruta == "" or not FileAccess.file_exists(ruta):
			return []
	var fecha := FileAccess.get_modified_time(ruta)
	_cerrojo.lock()
	var e = _cache.get(ruta)
	_cerrojo.unlock()
	if e != null and e[0] == fecha:
		return e[1]
	var d = JSON.parse_string(FileAccess.get_file_as_string(ruta))
	var lista: Array = d if typeof(d) == TYPE_ARRAY else []
	if compartida:
		for j in lista:
			j.ruta = Biblioteca.a_local(str(j.ruta))
	_cerrojo.lock()
	_cache[ruta] = [fecha, lista]
	_cerrojo.unlock()
	return lista


static func guardar(sistema_id: String, juegos: Array) -> void:
	_cerrojo.lock()
	_cache.erase(_ruta(sistema_id))
	var rc := _ruta_compartida(sistema_id)
	if rc != "":
		_cache.erase(rc)
	_cerrojo.unlock()
	var f := FileAccess.open(_ruta(sistema_id), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(juegos))
	var compartida := _ruta_compartida(sistema_id)
	if compartida != "" and Config.sistemas.get(sistema_id, {}).get("especial", "") == "":
		DirAccess.make_dir_recursive_absolute(compartida.get_base_dir())
		var portable: Array = []
		for j in juegos:
			var c: Dictionary = j.duplicate()
			c.ruta = Biblioteca.a_portable(str(j.ruta))
			portable.append(c)
		var fc := FileAccess.open(compartida, FileAccess.WRITE)
		if fc:
			fc.store_string(JSON.stringify(portable))


static func iguales(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if a[i].ruta != b[i].ruta:
			return false
	return true
