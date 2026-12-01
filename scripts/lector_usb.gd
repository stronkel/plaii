class_name LectorUsb
extends Node
## Memorias USB y discos externos conectados: mira cada pocos segundos cuáles hay y cuántos juegos
## reconocibles tienen. Inicio enseña el último que se ha conectado; A abre el explorador (ExploradorUsb).
## No cuenta la microSD de la Steam Deck ni la unidad donde está la biblioteca.
## Para probar sin USB: dispositivo.json → "usb_simulado": {"ruta": carpeta, "etiqueta": "MI USB"}.

signal cambiado(usbs: Array)          # [{unidad, raiz, etiqueta, juegos}]
signal conectado(usb: Dictionary)     # uno nuevo (para avisar)

const CADA_S := 5.0
const MAX_ARCHIVOS := 4000            # al contar juegos no se recorre más que esto

var usbs: Array = []
var _hilo: Thread
var _t := 1.0
var activo := true


func _process(delta: float) -> void:
	if not activo or _hilo != null:
		return
	if get_parent() and get_parent().has_method("_jugando") and get_parent()._jugando():
		return   # mientras se juega no se lanza nada en segundo plano
	_t -= delta
	if _t > 0:
		return
	_t = CADA_S
	_hilo = Thread.new()
	var conocidos := {}
	for u in usbs:
		conocidos[u.raiz] = u
	var sis := Config.sistemas
	var raiz_bib := Config.raiz_roms()
	_hilo.start(func(): return detectar(conocidos, sis, raiz_bib))


func _physics_process(_d: float) -> void:
	if _hilo and not _hilo.is_alive():
		var nuevos: Array = _hilo.wait_to_finish()
		_hilo = null
		var antes := usbs.map(func(u): return u.raiz)
		var cambio := nuevos.size() != usbs.size()
		for u in nuevos:
			if not u.raiz in antes:
				cambio = true
				conectado.emit(u)
		usbs = nuevos
		if cambio:
			cambiado.emit(usbs)


func _exit_tree() -> void:
	if _hilo:
		_hilo.wait_to_finish()


## El último conectado (el que va en Inicio), o {}.
func ultimo() -> Dictionary:
	return usbs[-1] if not usbs.is_empty() else {}


# ---------- Detección (en segundo plano) ----------

static func detectar(conocidos: Dictionary, sistemas: Dictionary, raiz_bib: String) -> Array:
	var lista: Array = []
	var sim = Config.obtener(["usb_simulado"], null)
	if typeof(sim) == TYPE_DICTIONARY:
		if DirAccess.dir_exists_absolute(str(sim.get("ruta", ""))):
			lista.append({"unidad": "usb_simulado", "raiz": str(sim.ruta), "etiqueta": str(sim.get("etiqueta", "USB"))})
	else:
		match OS.get_name():
			"Windows":
				lista = _windows()
			"Linux":
				lista = _linux()
	var res: Array = []
	for u in lista:
		var r: String = u.raiz
		if raiz_bib != "" and (raiz_bib.begins_with(r) or r.begins_with(raiz_bib)):
			continue   # la biblioteca vive ahí: no es «un USB que traes»
		if conocidos.has(r):
			res.append(conocidos[r])   # ya contado
			continue
		u["juegos"] = contar_juegos(r, sistemas)
		res.append(u)
	return res


static func _windows() -> Array:
	var salida := []
	# Pen drives (unidades extraíbles) y discos duros externos por USB (Windows los ve como fijos).
	var ps := "$r = @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=2' | Select-Object DeviceID,VolumeName,FileSystem); " \
		+ "try { Get-Disk | Where-Object BusType -eq 'USB' | Get-Partition | Where-Object DriveLetter | ForEach-Object { " \
		+ "$v = Get-Volume -DriveLetter $_.DriveLetter; $r += [pscustomobject]@{DeviceID=('' + $_.DriveLetter + ':'); " \
		+ "VolumeName=$v.FileSystemLabel; FileSystem=$v.FileSystem; Externo=$true} } } catch {}; ConvertTo-Json -Compress -InputObject $r"
	if OS.execute("powershell", ["-NoProfile", "-NonInteractive", "-Command", ps], salida) != 0 or salida.is_empty():
		return []
	var d = JSON.parse_string(str(salida[0]))
	if d == null:
		return []
	var res: Array = []
	var vistos := {}
	for u in (d if typeof(d) == TYPE_ARRAY else [d]):
		if typeof(u) != TYPE_DICTIONARY:
			continue
		var letra := str(u.get("DeviceID", ""))
		if letra == "" or u.get("FileSystem") == null or vistos.has(letra):
			continue   # lector de tarjetas vacío (o repetido)
		vistos[letra] = true
		var etiqueta := str(u.get("VolumeName", "")) if u.get("VolumeName") != null else ""
		var por_defecto := ("Disco externo (%s)" if u.get("Externo", false) else "USB (%s)") % letra
		res.append({"unidad": letra, "raiz": letra + "\\", "etiqueta": etiqueta if etiqueta != "" else por_defecto})
	return res


static func _linux() -> Array:
	var salida := []
	if OS.execute("lsblk", ["-J", "-o", "NAME,TYPE,TRAN,HOTPLUG,RM,MOUNTPOINT,LABEL,FSTYPE"], salida) != 0 or salida.is_empty():
		return []
	var d = JSON.parse_string(str(salida[0]))
	if typeof(d) != TYPE_DICTIONARY:
		return []
	var res: Array = []
	for b in d.get("blockdevices", []):
		var es_usb := str(b.get("tran", "")) == "usb" or _verdad(b.get("hotplug")) or _verdad(b.get("rm"))
		if not es_usb or str(b.get("type", "")) == "rom" or str(b.name).begins_with("mmcblk"):
			continue   # sin lectores de disco ni la microSD (en la Deck es donde van los juegos)
		for p in ([b] + Array(b.get("children", []))):
			if p.get("fstype") == null or str(p.get("type", "")) == "disk" and b.has("children"):
				continue
			var montaje = p.get("mountpoint")
			if montaje == null:
				var dev := "/dev/" + str(p.name)
				OS.execute("udisksctl", ["mount", "-b", dev, "--no-user-interaction"], [])
				var otra := []
				OS.execute("lsblk", ["-J", "-o", "MOUNTPOINT", dev], otra)
				var o = JSON.parse_string(str(otra[0])) if not otra.is_empty() else null
				if typeof(o) == TYPE_DICTIONARY and not o.get("blockdevices", []).is_empty():
					montaje = o.blockdevices[0].get("mountpoint")
			if montaje == null or str(montaje) in ["/", "[SWAP]"] or str(montaje).begins_with("/boot"):
				continue
			var etiqueta := str(p.get("label", "")) if p.get("label") != null else ""
			res.append({"unidad": "/dev/" + str(p.name), "raiz": str(montaje), "etiqueta": etiqueta if etiqueta != "" else "USB"})
	return res


static func _verdad(v) -> bool:
	return v == true or str(v) in ["1", "true"]


## Cuántos archivos parecen juegos (por extensión), sin pasar de MAX_ARCHIVOS archivos mirados.
static func contar_juegos(raiz: String, sistemas: Dictionary) -> int:
	var exts := Organizador.extensiones_juego(sistemas)
	var cuenta := [0, 0]   # juegos, archivos mirados
	_contar(raiz, exts, cuenta, 0)
	return cuenta[0]


static func _contar(dir: String, exts: Dictionary, cuenta: Array, nivel: int) -> void:
	if nivel > 6 or cuenta[1] > MAX_ARCHIVOS:
		return
	for f in DirAccess.get_files_at(dir):
		cuenta[1] += 1
		var e := f.get_extension().to_lower()
		if exts.has(e) and not e in ["bin", "img"]:   # las pistas de un .cue no cuentan aparte
			cuenta[0] += 1
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with(".") and not d in ["$RECYCLE.BIN", "System Volume Information"]:
			_contar(dir.path_join(d), exts, cuenta, nivel + 1)
