class_name Biblioteca
extends RefCounted
## Escanea la carpeta de un sistema y devuelve la lista de juegos.
## Pensado para ejecutarse en un hilo (no toca nodos).

const PROFUNDIDAD_MAX := 3


## Devuelve { ok: bool, error: String, juegos: Array[Dictionary] }
static func escanear(ruta_raiz: String, extensiones: PackedStringArray) -> Dictionary:
	if not DirAccess.dir_exists_absolute(ruta_raiz):
		return {"ok": false, "error": "No existe la carpeta: %s" % ruta_raiz, "juegos": []}
	var juegos: Array = []
	var limpiador := RegEx.create_from_string("\\s*[\\(\\[][^\\)\\]]*[\\)\\]]")
	_recorrer(ruta_raiz, extensiones, juegos, limpiador, 0)
	juegos.sort_custom(func(a, b): return a.nombre.naturalnocasecmp_to(b.nombre) < 0)
	return {"ok": true, "error": "", "juegos": juegos}


static func _recorrer(ruta: String, exts: PackedStringArray, juegos: Array, limpiador: RegEx, nivel: int) -> void:
	if nivel > PROFUNDIDAD_MAX:
		return
	var dir := DirAccess.open(ruta)
	if dir == null:
		return
	for archivo in dir.get_files():
		if archivo.get_extension().to_lower() in exts:
			juegos.append({
				"nombre": _nombre_bonito(archivo.get_basename(), limpiador),
				"archivo": archivo,
				"ruta": ruta.path_join(archivo),
			})
	for sub in dir.get_directories():
		_recorrer(ruta.path_join(sub), exts, juegos, limpiador, nivel + 1)


## «Golden_Sun (USA) [!]» → «Golden Sun»
static func _nombre_bonito(base: String, limpiador: RegEx) -> String:
	var limpio := limpiador.sub(base, "", true).replace("_", " ").strip_edges()
	return limpio if not limpio.is_empty() else base
