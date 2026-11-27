class_name Indice
extends RefCounted
## Caché local del índice de cada sistema: permite mostrar la biblioteca al instante
## mientras se reescanea el NAS en segundo plano.
## Se guarda en JSON; pasará a SQLite cuando el índice necesite consultas (filtros, favoritos).


static func _ruta(sistema_id: String) -> String:
	return "user://indice_%s.json" % sistema_id


static func cargar(sistema_id: String) -> Array:
	var ruta := _ruta(sistema_id)
	if not FileAccess.file_exists(ruta):
		return []
	var datos = JSON.parse_string(FileAccess.get_file_as_string(ruta))
	return datos if typeof(datos) == TYPE_ARRAY else []


static func guardar(sistema_id: String, juegos: Array) -> void:
	var f := FileAccess.open(_ruta(sistema_id), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(juegos))


static func iguales(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if a[i].ruta != b[i].ruta:
			return false
	return true
