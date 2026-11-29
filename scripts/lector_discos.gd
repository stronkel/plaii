class_name LectorDiscos
extends Node
## Lector de CD/DVD/Blu-ray conectado al equipo: mira cada pocos segundos si hay un disco y qué es.
##  · Juego: PlayStation (SYSTEM.CNF con BOOT) o PlayStation 2 (BOOT2).
##  · Película: DVD (VIDEO_TS) o Blu-ray (BDMV).
##  · Música: CD de audio (pistas .cda en Windows; pistas de audio según udev en Linux).
##  · Datos: cualquier otro disco con archivos.
## Los lectores de PC no leen discos de GameCube, Wii ni Dreamcast (formatos propios).
## Para probar sin lector: dispositivo.json → "disco_simulado": {"ruta": carpeta, "unidad": "/dev/sr9"}.

signal cambiado(disco: Dictionary)    # {} = sin disco

const CADA_S := 5.0

var disco := {}                       # {unidad, montaje, etiqueta, tipo, serie}
var _hilo: Thread
var _t := 0.0
var activo := true


func _process(delta: float) -> void:
	if not activo or _hilo != null:
		return
	_t -= delta
	if _t > 0:
		return
	_t = CADA_S
	_hilo = Thread.new()
	_hilo.start(_mirar)


func _mirar() -> void:
	var d := detectar()
	_listo.call_deferred(d)


func _listo(d: Dictionary) -> void:
	if _hilo:
		_hilo.wait_to_finish()
		_hilo = null
	var antes := str(disco.get("unidad", "")) + str(disco.get("etiqueta", "")) + str(disco.get("tipo", ""))
	var ahora := str(d.get("unidad", "")) + str(d.get("etiqueta", "")) + str(d.get("tipo", ""))
	disco = d
	if antes != ahora:
		cambiado.emit(d)


func _exit_tree() -> void:
	if _hilo:
		_hilo.wait_to_finish()


# ---------- Detección (en segundo plano) ----------

static func detectar() -> Dictionary:
	var sim = Config.obtener(["disco_simulado"], null)
	if typeof(sim) == TYPE_DICTIONARY:
		return _clasificar(str(sim.get("unidad", "/dev/sr9")), str(sim.get("ruta", "")), str(sim.get("etiqueta", "DISCO")), bool(sim.get("audio", false)))
	match OS.get_name():
		"Windows":
			return _windows()
		"Linux":
			return _linux()
	return {}


static func _windows() -> Dictionary:
	var salida := []
	var ps := "Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=5' | Select-Object DeviceID,VolumeName,FileSystem | ConvertTo-Json -Compress"
	if OS.execute("powershell", ["-NoProfile", "-NonInteractive", "-Command", ps], salida) != 0 or salida.is_empty():
		return {}
	var d = JSON.parse_string(str(salida[0]))
	if d == null:
		return {}
	var lista: Array = d if typeof(d) == TYPE_ARRAY else [d]
	for u in lista:
		var letra := str(u.get("DeviceID", ""))
		if letra == "" or u.get("FileSystem") == null:
			continue   # lector vacío
		var raiz := letra + "\\"
		var audio := FileAccess.file_exists(raiz + "Track01.cda")
		return _clasificar(letra, raiz, str(u.get("VolumeName", "")), audio)
	return {}


static func _linux() -> Dictionary:
	var salida := []
	if OS.execute("lsblk", ["-J", "-o", "NAME,TYPE,MOUNTPOINT,LABEL,FSTYPE"], salida) != 0 or salida.is_empty():
		return {}
	var d = JSON.parse_string(str(salida[0]))
	if typeof(d) != TYPE_DICTIONARY:
		return {}
	for b in d.get("blockdevices", []):
		if str(b.get("type", "")) != "rom":
			continue
		var unidad := "/dev/" + str(b.name)
		var montaje = b.get("mountpoint")
		var fs = b.get("fstype")
		if montaje == null and fs != null:
			# Disco de datos sin montar: se monta como haría el escritorio (udisks, sin contraseña).
			var m := []
			OS.execute("udisksctl", ["mount", "-b", unidad, "--no-user-interaction"], m)
			var otra := []
			OS.execute("lsblk", ["-J", "-o", "MOUNTPOINT", unidad], otra)
			var o = JSON.parse_string(str(otra[0])) if not otra.is_empty() else null
			if typeof(o) == TYPE_DICTIONARY and not o.get("blockdevices", []).is_empty():
				montaje = o.blockdevices[0].get("mountpoint")
		if montaje != null:
			return _clasificar(unidad, str(montaje), str(b.get("label", "")), false)
		if fs == null and _pistas_audio(unidad) > 0:
			return _clasificar(unidad, "", "CD de música", true)
	return {}


static func _pistas_audio(unidad: String) -> int:
	var salida := []
	OS.execute("udevadm", ["info", "--query=property", "--name=" + unidad], salida)
	for l in str(salida[0] if not salida.is_empty() else "").split("\n"):
		if l.begins_with("ID_CDROM_MEDIA_TRACK_COUNT_AUDIO="):
			return int(l.get_slice("=", 1))
	return 0


## Qué es el disco, por lo que tiene dentro.
static func _clasificar(unidad: String, raiz: String, etiqueta: String, audio: bool) -> Dictionary:
	var r := {"unidad": unidad, "montaje": raiz, "etiqueta": etiqueta.strip_edges(), "tipo": "datos", "serie": ""}
	if audio:
		r.tipo = "cd_audio"
		if r.etiqueta == "" or r.etiqueta.to_lower() == "audio cd":
			r.etiqueta = "CD de música"
		return r
	if raiz == "" or not DirAccess.dir_exists_absolute(raiz):
		return {}
	var cnf := _buscar(raiz, "SYSTEM.CNF")
	if cnf != "":
		var texto := FileAccess.get_file_as_string(cnf)
		r.tipo = "ps2" if texto.contains("BOOT2") else "ps1"
		var re := RegEx.create_from_string("cdrom0?:\\\\?([A-Z]{4}[_-][0-9]{3}\\.[0-9]{2})")
		var m := re.search(texto)
		if m:
			r.serie = m.get_string(1)
	elif _buscar(raiz, "BDMV") != "":
		r.tipo = "bluray"
	elif _buscar(raiz, "VIDEO_TS") != "":
		r.tipo = "dvd"
	if r.etiqueta == "":
		r.etiqueta = {"ps1": "Juego de PlayStation", "ps2": "Juego de PlayStation 2", "bluray": "Blu-ray", "dvd": "DVD", "datos": "Disco"}[r.tipo]
	return r


## Archivo o carpeta en la raíz sin importar mayúsculas.
static func _buscar(raiz: String, nombre: String) -> String:
	for f in DirAccess.get_files_at(raiz) + DirAccess.get_directories_at(raiz):
		if f.to_upper() == nombre:
			return raiz.path_join(f)
	return ""


static func nombre_tipo(tipo: String) -> String:
	return {"ps1": "PlayStation", "ps2": "PlayStation 2", "dvd": "DVD", "bluray": "Blu-ray", "cd_audio": "CD de música", "datos": "Disco de datos"}.get(tipo, "Disco")


static func es_juego(d: Dictionary) -> bool:
	return str(d.get("tipo", "")) in ["ps1", "ps2"]
