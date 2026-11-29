class_name CopiaDisco
extends RefCounted
## Copia un disco de juego de PS2 (DVD de datos) a la biblioteca como .iso, para jugarlo con el
## núcleo o con PCSX2 y no tener que meter el disco cada vez. Es una copia exacta de los sectores
## de datos (2048 bytes): vale para PS2; los de PS1 llevan pistas de audio y necesitan bin/cue.
## Windows: lectura del volumen (\\.\D:) con PowerShell/.NET. Linux: lectura del dispositivo.

signal progreso(hecho: float)
signal terminado(ok: bool, ruta: String, error: String)

var _hilo: Thread
var _cancelar := false


static func destino(disco: Dictionary) -> String:
	var nombre := str(disco.get("etiqueta", "Juego")).strip_edges()
	if str(disco.get("serie", "")) != "":
		nombre += " [%s]" % disco.serie
	for c in ["/", "\\", ":", "*", "?", "\"", "<", ">", "|"]:
		nombre = nombre.replace(c, "_")
	var carpeta := Config.raiz_roms().path_join(str(Config.sistemas.get("ps2", {}).get("carpeta", "ps2")))
	return carpeta.path_join(nombre + ".iso")


func copiar(disco: Dictionary) -> void:
	_cancelar = false
	_hilo = Thread.new()
	_hilo.start(_copiar.bind(str(disco.unidad), destino(disco)))


func cancelar() -> void:
	_cancelar = true


func _copiar(unidad: String, salida: String) -> void:
	DirAccess.make_dir_recursive_absolute(salida.get_base_dir())
	var tmp := salida + ".parcial"
	var error := ""
	if OS.get_name() == "Windows":
		error = _copiar_windows(unidad, tmp)
	else:
		error = _copiar_ruta(unidad, tmp)
	if error == "" and not _cancelar:
		DirAccess.rename_absolute(tmp, salida)
	else:
		DirAccess.remove_absolute(tmp)
		if error == "":
			error = "Cancelado"
	_fin.call_deferred(error == "", salida, error)


## Lee el dispositivo (Linux /dev/sr0, o una imagen en pruebas) a trozos de 2 MB.
func _copiar_ruta(origen: String, tmp: String) -> String:
	var src := FileAccess.open(origen, FileAccess.READ)
	if src == null:
		return "No se pudo leer el disco (%s). En Linux tu usuario debe poder leer el lector (grupo «optical» o «cdrom»)." % origen
	var total := src.get_length()
	if total <= 0:
		var sys := "/sys/class/block/%s/size" % origen.get_file()
		total = int(FileAccess.get_file_as_string(sys).strip_edges()) * 512 if FileAccess.file_exists(sys) else 0
	var dst := FileAccess.open(tmp, FileAccess.WRITE)
	if dst == null:
		return "No se pudo escribir en la biblioteca."
	var hecho := 0
	while not _cancelar:
		var datos := src.get_buffer(2 * 1024 * 1024)
		if datos.is_empty():
			break
		dst.store_buffer(datos)
		hecho += datos.size()
		progreso.emit.call_deferred(float(hecho) / maxf(total, 1))
		if total > 0 and hecho >= total:
			break
	dst.close()
	return "" if hecho > 0 else "El disco no tiene datos legibles."


## Windows: .NET lee el volumen del lector sector a sector; el avance va a un archivo aparte.
func _copiar_windows(letra: String, tmp: String) -> String:
	var avance := tmp + ".avance"
	var ps := """
$ErrorActionPreference = 'Stop'
$src = New-Object System.IO.FileStream('\\\\.\\%s', [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
$total = (Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='%s'").Size
$dst = [System.IO.File]::Create('%s')
$buf = New-Object byte[] (2048*1024)
$hecho = 0
while (($n = $src.Read($buf, 0, $buf.Length)) -gt 0) {
  $dst.Write($buf, 0, $n); $hecho += $n
  if ($hecho %% (64MB) -lt $buf.Length) { Set-Content -Path '%s' -Value "$hecho $total" }
}
$dst.Close(); $src.Close()
""" % [letra.trim_suffix("\\"), letra.trim_suffix("\\"), tmp.replace("'", "''"), avance.replace("'", "''")]
	var pid := OS.create_process("powershell", ["-NoProfile", "-NonInteractive", "-Command", ps])
	if pid <= 0:
		return "No se pudo empezar la copia."
	while OS.is_process_running(pid):
		if _cancelar:
			OS.kill(pid)
			break
		if FileAccess.file_exists(avance):
			var p := FileAccess.get_file_as_string(avance).strip_edges().split(" ")
			if p.size() == 2 and float(p[1]) > 0:
				progreso.emit.call_deferred(float(p[0]) / float(p[1]))
		OS.delay_msec(500)
	DirAccess.remove_absolute(avance)
	var f := FileAccess.open(tmp, FileAccess.READ)
	return "" if f and f.get_length() > 0 else "No se pudo leer el disco."


func _fin(ok: bool, ruta: String, error: String) -> void:
	if _hilo:
		_hilo.wait_to_finish()
		_hilo = null
	terminado.emit(ok, ruta, error)
