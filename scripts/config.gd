extends Node
## Autoload «Config»: carga la configuración compartida (sistemas) y la del dispositivo.

const RUTA_SISTEMAS := "res://config/sistemas.json"
const RUTA_STREAMING := "res://config/streaming.json"
const NOMBRE_DISPOSITIVO := "dispositivo.json"

var sistemas: Dictionary = {}     # id -> definición
var streaming: Dictionary = {}    # id -> definición (Moonlight, Chiaki-ng)
var dispositivo: Dictionary = {}  # rutas y emuladores de este equipo
var ruta_dispositivo := ""        # de dónde se leyó (y dónde se guarda desde Ajustes)
var es_windows := false


func _ready() -> void:
	es_windows = OS.get_name() == "Windows"
	sistemas = _leer_json(RUTA_SISTEMAS).get("sistemas", {})
	streaming = _leer_json(RUTA_STREAMING).get("streaming", {})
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


## ¿Hay carpeta de ROMs configurada? (lo mínimo para que haya biblioteca)
func configurado() -> bool:
	return dispositivo.get("rutas", {}).get("roms", "") != ""


## Lee un valor anidado: obtener(["claves", "iidb"]) → dispositivo.claves.iidb
func obtener(ruta: Array, por_defecto = "") -> Variant:
	var nodo: Variant = dispositivo
	for parte in ruta:
		if typeof(nodo) != TYPE_DICTIONARY or not nodo.has(parte):
			return por_defecto
		nodo = nodo[parte]
	return nodo


## Escribe un valor anidado, creando los diccionarios intermedios. Un valor vacío borra la clave.
func poner(ruta: Array, valor: Variant) -> void:
	var nodo: Dictionary = dispositivo
	for i in ruta.size() - 1:
		if typeof(nodo.get(ruta[i])) != TYPE_DICTIONARY:
			nodo[ruta[i]] = {}
		nodo = nodo[ruta[i]]
	if typeof(valor) == TYPE_STRING and valor == "":
		nodo.erase(ruta[-1])
	else:
		nodo[ruta[-1]] = valor


## Guarda dispositivo.json donde se leyó; si allí no se puede escribir (p. ej. res:// en una
## versión exportada), en user://. Devuelve la ruta usada, o "" si falló.
func guardar() -> String:
	var candidatas: Array[String] = []
	var editable := ruta_dispositivo != "" and not (ruta_dispositivo.begins_with("res://") and not OS.has_feature("editor"))
	if editable:
		candidatas.append(ruta_dispositivo)
	candidatas.append("user://" + NOMBRE_DISPOSITIVO)
	for ruta in candidatas:
		var f := FileAccess.open(ruta, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(dispositivo, "  "))
			ruta_dispositivo = ruta
			return ruta
	return ""


## Sistemas que tienen carpeta definida, en orden alfabético de id.
## En el orden de sistemas.json (por generaciones).
func ids_sistemas() -> Array:
	return sistemas.keys()


## Los sistemas con juegos (para la fila de Inicio y la barra de Juegos); si no hay ninguno, todos.
## `tambien` se incluye siempre (p. ej. el sistema que se está viendo).
func ids_con_juegos(tambien := "") -> Array:
	var res: Array = []
	for id in sistemas.keys():
		if id == tambien or not Indice.cargar(id).is_empty():
			res.append(id)
	return res if not res.is_empty() else sistemas.keys()


func raiz_roms() -> String:
	return dispositivo.get("rutas", {}).get("roms", "")


func ruta_roms(sistema_id: String) -> String:
	var raiz: String = dispositivo.get("rutas", {}).get("roms", "")
	if raiz == "":
		return ""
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
