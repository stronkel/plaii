class_name VigiaBiblioteca
extends Node
## Nota los juegos que se añaden o quitan sin reescanear la biblioteca entera: cada poco mira solo la
## fecha de modificación de la carpeta de cada consola y de sus subcarpetas (cambia al añadir o
## borrar algo dentro) y reescanea solo la consola que ha cambiado. Parado mientras se juega.
## La huella de cada consola se recuerda entre sesiones (user://huellas.json): al abrir una consola
## que no ha cambiado no hace falta escanearla.

signal cambiado(sistema_id: String)

const CADA_S := 15.0
static var ARCHIVO := Datos.u("huellas.json")
const PROFUNDIDAD := 2

var activo := true
var _huellas: Dictionary = {}
var _t := CADA_S
var _hilo: Thread


func _ready() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string(ARCHIVO)) if FileAccess.file_exists(ARCHIVO) else null
	if typeof(d) == TYPE_DICTIONARY:
		_huellas = d


func _process(delta: float) -> void:
	if not activo or _hilo != null or not Config.configurado():
		return
	_t -= delta
	if _t > 0:
		return
	_t = CADA_S
	var raiz := Config.raiz_roms()
	var sistemas := Config.sistemas.duplicate(true)
	var antes := _huellas.duplicate()
	_hilo = Thread.new()
	_hilo.start(func(): return _revisar(raiz, sistemas, antes))


func _physics_process(_d: float) -> void:
	if _hilo and not _hilo.is_alive():
		var r: Dictionary = _hilo.wait_to_finish()
		_hilo = null
		for id in r.huellas:
			_huellas[id] = r.huellas[id]
		if not r.cambiados.is_empty():
			_guardar()
		for id in r.cambiados:
			cambiado.emit(id)


func _exit_tree() -> void:
	if _hilo:
		_hilo.wait_to_finish()


## ¿Ha cambiado la carpeta de esta consola desde la última vez que se escaneó? (rápido: solo fechas)
func cambio(sistema_id: String) -> bool:
	var h := huella(Config.raiz_roms(), sistema_id, Config.sistemas)
	return h == "" or str(_huellas.get(sistema_id, "")) != h


## Apunta que la consola se acaba de escanear tal como está ahora.
func escaneado(sistema_id: String, h := "") -> void:
	_huellas[sistema_id] = h if h != "" else huella(Config.raiz_roms(), sistema_id, Config.sistemas)
	_guardar()


func _guardar() -> void:
	var f := FileAccess.open(ARCHIVO, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_huellas))


## En un hilo: compara las huellas y reescanea las consolas que han cambiado.
static func _revisar(raiz: String, sistemas: Dictionary, antes: Dictionary) -> Dictionary:
	var res := {"huellas": {}, "cambiados": []}
	for id in sistemas:
		if str(sistemas[id].get("especial", "")) not in ["", "coleccion"]:
			continue   # tiendas y streaming: van por su lado
		var h := huella(raiz, id, sistemas)
		if h == "" or str(antes.get(id, "")) == h:
			continue
		res.huellas[id] = h
		if not antes.has(id):
			continue   # primera vez que se mira: se apunta, sin reescanear
		var r := Biblioteca.escanear_sistema(raiz, id, sistemas)
		if r.ok and not Indice.iguales(Indice.ver(id), r.juegos):
			Indice.guardar(id, r.juegos)
			res.cambiados.append(id)
	return res


## Fechas de modificación de la carpeta de la consola y sus subcarpetas, juntas. "" si no existe.
static func huella(raiz: String, sistema_id: String, sistemas: Dictionary) -> String:
	if raiz == "":
		return ""
	var dir := raiz.path_join(str(sistemas.get(sistema_id, {}).get("carpeta", sistema_id)))
	if not DirAccess.dir_exists_absolute(dir):
		return ""
	var partes: PackedStringArray = []
	_fechas(dir, partes, 0)
	# «n72»: cambia cuando cambia cómo se leen los nombres (v72, serie de OPL), para releer una vez.
	return "n72:" + str(partes.size()) + ":" + str(hash("|".join(partes)))


static func _fechas(dir: String, partes: PackedStringArray, nivel: int) -> void:
	partes.append(str(FileAccess.get_modified_time(dir)))
	if nivel >= PROFUNDIDAD:
		return
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with("."):
			_fechas(dir.path_join(d), partes, nivel + 1)
