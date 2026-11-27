class_name Actividad
extends RefCounted
## Registro de partidas (juego, sistema, fecha, duración, dispositivo) en user://actividad.json.

const ARCHIVO := "user://actividad.json"


static func cargar() -> Array:
	if not FileAccess.file_exists(ARCHIVO):
		return []
	var datos = JSON.parse_string(FileAccess.get_file_as_string(ARCHIVO))
	return datos if typeof(datos) == TYPE_ARRAY else []


static func registrar(sistema_id: String, juego: Dictionary, segundos: int) -> void:
	var registros := cargar()
	registros.append({
		"juego": juego.ruta,
		"sistema": sistema_id,
		"fecha": Time.get_datetime_string_from_system(),
		"segundos": segundos,
		"dispositivo": Config.nombre_dispositivo(),
	})
	var f := FileAccess.open(ARCHIVO, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(registros, "  "))


## Juegos jugados, del más reciente al más antiguo, sin repetir.
## Devuelve [{ sistema, ruta, ultima, total }] (total en segundos).
static func recientes(maximo: int) -> Array:
	var por_juego: Dictionary = {}
	for r in cargar():
		var clave: String = r.sistema + "|" + r.juego
		var previo: Dictionary = por_juego.get(clave, {"sistema": r.sistema, "ruta": r.juego, "ultima": "", "total": 0})
		previo.total += int(r.get("segundos", 0))
		if str(r.fecha) > previo.ultima:
			previo.ultima = str(r.fecha)
		por_juego[clave] = previo
	var lista := por_juego.values()
	lista.sort_custom(func(a, b): return a.ultima > b.ultima)
	return lista.slice(0, maximo)
