class_name ArteRemoto
extends Node
## Arte de consola descargado de un repositorio público (por defecto stronkel/plaii-arte), igual que
## las carátulas de libretro: Plaii no lo lleva dentro, cada equipo lo baja a su caché.
## El repositorio tiene <tipo>/<id>.png|jpg (tipo: sistemas, marcos, heroes) e «indice.json»:
##   {"version": 1, "archivos": {"sistemas/gba.png": "<sha256>", …}}
## Se baja el índice al arrancar y solo lo que falta o ha cambiado (comprobando la huella).
## Lo que ya no está en el índice se borra de la caché.
## Orden en Emblemas: biblioteca del usuario → paquete completo (privadas) → esta caché → paquete público.

signal cambiado

const BASE := "https://raw.githubusercontent.com/stronkel/plaii-arte/main"
const TIPOS := ["sistemas", "marcos", "heroes"]
const ESPERA := 0.15   # entre descargas, para no aporrear el servidor

var _ocupado := false


static func base() -> String:
	return str(Config.obtener(["servicios", "arte_consolas"], BASE)).trim_suffix("/")


static func activo() -> bool:
	return str(Config.obtener(["interfaz", "arte_remoto"], "si")) == "si"


static func carpeta() -> String:
	return Datos.u("arte_consolas")


## Ruta de la caché para <tipo>/<id> (png o jpg), o «» si no está.
static func ruta(tipo: String, id: String) -> String:
	if not activo():
		return ""
	for ext in ["png", "jpg"]:
		var r := carpeta().path_join("%s/%s.%s" % [tipo, id, ext])
		if FileAccess.file_exists(r):
			return r
	return ""


## Solo rutas del tipo «sistemas/gba.png»: nada de «..», subcarpetas raras ni otras extensiones.
static func ruta_valida(rel: String) -> bool:
	var partes := rel.split("/")
	if partes.size() != 2 or partes[0] not in TIPOS:
		return false
	var nombre := partes[1]
	if nombre.get_extension() not in ["png", "jpg"]:
		return false
	for ch in nombre.get_basename():
		if not ((ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_" or ch == "-"):
			return false
	return nombre.get_basename() != ""


## Baja el índice y pone la caché al día. Devuelve cuántos archivos han cambiado (-1 si no se pudo).
func actualizar() -> int:
	if _ocupado or not activo():
		return 0
	_ocupado = true
	var n := await _actualizar()
	_ocupado = false
	if n > 0:
		cambiado.emit()
	return n


func _actualizar() -> int:
	var r := await _bajar(base() + "/indice.json")
	if r.is_empty():
		return -1
	var d = JSON.parse_string((r as PackedByteArray).get_string_from_utf8())
	if typeof(d) != TYPE_DICTIONARY or typeof(d.get("archivos")) != TYPE_DICTIONARY:
		push_warning("ArteRemoto: índice no válido")
		return -1
	var archivos: Dictionary = d["archivos"]
	var cambios := 0
	for rel in archivos:
		var rel_s := str(rel)
		if not ruta_valida(rel_s):
			continue
		var huella := str(archivos[rel]).to_lower()
		var local := carpeta().path_join(rel_s)
		if FileAccess.file_exists(local) and FileAccess.get_sha256(local) == huella:
			continue
		var datos := await _bajar(base() + "/" + rel_s)
		if datos.is_empty():
			continue
		var tmp := local + ".parcial"
		DirAccess.make_dir_recursive_absolute(local.get_base_dir())
		var f := FileAccess.open(tmp, FileAccess.WRITE)
		if f == null:
			continue
		f.store_buffer(datos)
		f.close()
		if FileAccess.get_sha256(tmp) != huella:
			push_warning("ArteRemoto: huella distinta en " + rel_s)
			DirAccess.remove_absolute(tmp)
			continue
		# Si antes era .jpg y ahora .png (o al revés), fuera la otra.
		var otra := local.get_basename() + (".jpg" if local.get_extension() == "png" else ".png")
		if FileAccess.file_exists(otra):
			DirAccess.remove_absolute(otra)
		DirAccess.rename_absolute(tmp, local)
		cambios += 1
		await get_tree().create_timer(ESPERA).timeout
	# Lo que ya no está en el índice, fuera.
	for tipo in TIPOS:
		var dir: String = carpeta().path_join(tipo)
		if not DirAccess.dir_exists_absolute(dir):
			continue
		for f in DirAccess.get_files_at(dir):
			if not archivos.has(tipo + "/" + f):
				DirAccess.remove_absolute(dir.path_join(f))
				cambios += 1
	return cambios


func _bajar(url: String) -> PackedByteArray:
	var http := HTTPRequest.new()
	http.timeout = 30.0
	add_child(http)
	if http.request(url) != OK:
		http.queue_free()
		return PackedByteArray()
	var r: Array = await http.request_completed
	http.queue_free()
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
		return PackedByteArray()
	return r[3]
