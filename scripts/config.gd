extends Node
## Autoload «Config»: carga la configuración compartida (sistemas) y la del dispositivo.

const RUTA_SISTEMAS := "res://config/sistemas.json"
const NOMBRE_DISPOSITIVO := "dispositivo.json"

var sistemas: Dictionary = {}     # id -> definición
var dispositivo: Dictionary = {}  # rutas y emuladores de este equipo
var ruta_dispositivo := ""        # de dónde se leyó (para mostrar errores)
var es_windows := false


func _ready() -> void:
	es_windows = OS.get_name() == "Windows"
	sistemas = _leer_json(RUTA_SISTEMAS).get("sistemas", {})
	for ruta in _candidatas_dispositivo():
		if FileAccess.file_exists(ruta):
			ruta_dispositivo = ruta
			dispositivo = _leer_json(ruta)
			break


## Orden de búsqueda: user:// → junto al ejecutable → res://config (modo editor).
func _candidatas_dispositivo() -> Array[String]:
	return [
		"user://" + NOMBRE_DISPOSITIVO,
		OS.get_executable_path().get_base_dir().path_join(NOMBRE_DISPOSITIVO),
		"res://config/" + NOMBRE_DISPOSITIVO,
	]


func dispositivo_cargado() -> bool:
	return not dispositivo.is_empty()


## Sistemas que tienen carpeta definida, en orden alfabético de id.
func ids_sistemas() -> Array:
	var ids := sistemas.keys()
	ids.sort()
	return ids


func ruta_roms(sistema_id: String) -> String:
	var raiz: String = dispositivo.get("rutas", {}).get("roms", "")
	return raiz.path_join(sistemas[sistema_id].get("carpeta", sistema_id))


## Carpeta /retro/media del NAS (opcional; si no hay, las carátulas se guardan en user://medios).
func dir_medios() -> String:
	return dispositivo.get("rutas", {}).get("media", "")


func clave(servicio: String) -> String:
	return dispositivo.get("claves", {}).get(servicio, "")


func region_preferida() -> String:
	return dispositivo.get("region_preferida", "")


## Permite apuntar a otro servidor (pruebas). Sin valor, se usa la URL oficial.
func url_servicio(servicio: String, por_defecto: String) -> String:
	return dispositivo.get("servicios", {}).get(servicio, por_defecto)


func nombre_dispositivo() -> String:
	return dispositivo.get("nombre", OS.get_name().to_lower())


func _leer_json(ruta: String) -> Dictionary:
	var texto := FileAccess.get_file_as_string(ruta)
	if texto.is_empty():
		push_warning("No se pudo leer %s" % ruta)
		return {}
	var datos = JSON.parse_string(texto)
	if typeof(datos) != TYPE_DICTIONARY:
		push_error("JSON no válido en %s" % ruta)
		return {}
	return datos
