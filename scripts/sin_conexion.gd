class_name SinConexion
extends RefCounted
## Copia sin conexión: llevar juegos de la biblioteca (NAS) a este dispositivo para jugar fuera de
## casa (portátil, móvil, Deck de viaje). La copia va a <sin_conexion>/<carpeta del sistema>/…,
## con los archivos que la acompañan (.bin de un .cue, discos de un .m3u…).
## Plaii juega la copia si existe, aunque el NAS esté a mano (es más rápido). Sin la biblioteca,
## Juegos enseña lo que hay copiado. Partidas y estados siguen su camino de siempre (nube del perfil).

signal progreso(hecho: float)    # 0..1
signal terminado(ok: bool, error: String)

const TROZO := 4 * 1024 * 1024

var _hilo: Thread
var _cancelar := false


static func carpeta() -> String:
	var propia := str(Config.obtener(["rutas", "sin_conexion"], ""))
	return propia if propia != "" else ProjectSettings.globalize_path("user://sin_conexion")


## Ruta relativa del juego dentro de la biblioteca (gba/Zelda.gba), o "" si no está en ella.
static func _relativa(sistema_id: String, ruta: String) -> String:
	var p := Biblioteca.a_portable(ruta)
	if p.begins_with("@roms/"):
		return p.trim_prefix("@roms/")
	var def: Dictionary = Config.sistemas.get(sistema_id, {})
	return str(def.get("carpeta", sistema_id)).path_join(ruta.get_file())


static func ruta_local(sistema_id: String, juego: Dictionary) -> String:
	var r := carpeta().path_join(_relativa(sistema_id, str(juego.get("ruta", ""))))
	return r if FileAccess.file_exists(r) else ""


static func copiado(sistema_id: String, juego: Dictionary) -> bool:
	return ruta_local(sistema_id, juego) != ""


## La ruta con la que se juega: la copia local si la hay.
static func ruta_para_jugar(sistema_id: String, juego: Dictionary) -> String:
	var l := ruta_local(sistema_id, juego)
	return l if l != "" else str(juego.get("ruta", ""))


## Juegos copiados de un sistema (para cuando no hay biblioteca).
static func juegos(sistema_id: String) -> Array:
	var def: Dictionary = Config.sistemas.get(sistema_id, {})
	var dir := carpeta().path_join(str(def.get("carpeta", sistema_id)))
	if not DirAccess.dir_exists_absolute(dir):
		return []
	var r := Biblioteca.escanear(dir, PackedStringArray(def.get("extensiones", [])))
	for j in r.juegos:
		j["local"] = true
	return r.juegos


## Archivos a copiar: el juego y sus compañeros.
static func archivos(ruta: String) -> Array:
	var res := [ruta]
	if ruta.get_extension().to_lower() == "m3u":
		for linea in FileAccess.get_file_as_string(ruta).split("\n"):
			var l := linea.strip_edges()
			if l != "" and not l.begins_with("#"):
				var d := ruta.get_base_dir().path_join(l)
				if FileAccess.file_exists(d):
					res.append(d)
					res.append_array(DetectorDisco.companeros(d))
	res.append_array(DetectorDisco.companeros(ruta))
	var unicos := []
	for a in res:
		if not a in unicos:
			unicos.append(a)
	return unicos


static func tamano(sistema_id: String, juego: Dictionary) -> int:
	var t := 0
	for a in archivos(str(juego.ruta)):
		var f := FileAccess.open(a, FileAccess.READ)
		if f:
			t += f.get_length()
	return t


static func borrar(sistema_id: String, juego: Dictionary) -> void:
	var destino := carpeta().path_join(_relativa(sistema_id, str(juego.ruta))).get_base_dir()
	for a in archivos(str(juego.ruta)):
		var d := destino.path_join(a.get_file())
		if FileAccess.file_exists(d):
			DirAccess.remove_absolute(d)


## Copia en segundo plano (los juegos de disco pesan GB). Avisa con progreso/terminado.
func copiar(sistema_id: String, juego: Dictionary) -> void:
	var destino := carpeta().path_join(_relativa(sistema_id, str(juego.ruta))).get_base_dir()
	_cancelar = false
	_hilo = Thread.new()
	_hilo.start(_copiar_hilo.bind(archivos(str(juego.ruta)), destino))


func cancelar() -> void:
	_cancelar = true


func _copiar_hilo(lista: Array, destino: String) -> void:
	var total := 0
	for a in lista:
		var f := FileAccess.open(a, FileAccess.READ)
		total += f.get_length() if f else 0
	DirAccess.make_dir_recursive_absolute(destino)
	var hecho := 0
	var error := ""
	for a in lista:
		var src := FileAccess.open(a, FileAccess.READ)
		if src == null:
			error = "No se pudo leer %s" % a.get_file()
			break
		var tmp: String = destino.path_join(a.get_file()) + ".parcial"
		var dst := FileAccess.open(tmp, FileAccess.WRITE)
		if dst == null:
			error = "No se pudo escribir en %s (¿falta espacio?)" % destino
			break
		while src.get_position() < src.get_length() and not _cancelar:
			var datos := src.get_buffer(TROZO)
			dst.store_buffer(datos)
			if dst.get_error() != OK:
				error = "Falta espacio en este dispositivo"
				break
			hecho += datos.size()
			progreso.emit.call_deferred(float(hecho) / maxf(total, 1))
		dst.close()
		if error != "" or _cancelar:
			DirAccess.remove_absolute(tmp)
			break
		DirAccess.rename_absolute(tmp, destino.path_join(a.get_file()))
	if _cancelar and error == "":
		error = "Cancelado"
	_fin.call_deferred(error)


func _fin(error: String) -> void:
	if _hilo:
		_hilo.wait_to_finish()
		_hilo = null
	terminado.emit(error == "", error)
