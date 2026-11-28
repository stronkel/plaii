class_name Indice
extends RefCounted
## Caché local del índice de cada sistema: permite mostrar la biblioteca al instante
## mientras se reescanea el NAS en segundo plano.
## Se guarda en JSON; pasará a SQLite cuando el índice necesite consultas (filtros, favoritos).


static func _ruta(sistema_id: String) -> String:
	return "user://indice_%s.json" % sistema_id


## Copia compartida en la biblioteca (<biblioteca>/indice), con rutas portables: un dispositivo nuevo
## ve los juegos al momento, sin escanear.
static func _ruta_compartida(sistema_id: String) -> String:
	var bib := str(Config.obtener(["rutas", "biblioteca"], ""))
	return "" if bib == "" else bib.path_join("indice").path_join(sistema_id + ".json")


static func cargar(sistema_id: String) -> Array:
	var ruta := _ruta(sistema_id)
	if not FileAccess.file_exists(ruta):
		var compartida := _ruta_compartida(sistema_id)
		if compartida == "" or not FileAccess.file_exists(compartida):
			return []
		var d = JSON.parse_string(FileAccess.get_file_as_string(compartida))
		if typeof(d) != TYPE_ARRAY:
			return []
		for j in d:
			j.ruta = Biblioteca.a_local(str(j.ruta))
		return d
	var datos = JSON.parse_string(FileAccess.get_file_as_string(ruta))
	return datos if typeof(datos) == TYPE_ARRAY else []


static func guardar(sistema_id: String, juegos: Array) -> void:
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
