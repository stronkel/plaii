class_name CapturasSistema
extends Node
## Capturas que hace Windows durante una partida (botón Compartir del mando de Xbox, que Windows
## no deja llegar a las apps: lo usa la Barra de juego). Mientras se juega, Plaii mira la carpeta
## de capturas de Windows y se lleva a la Galería del juego lo nuevo (fotos .png y vídeos .mp4).
## Por defecto las mueve (no quedan duplicadas en Windows); se puede copiar o desactivar en Ajustes.

const CADA := 2.0
const EXTENSIONES := ["png", "jpg", "mp4"]

var sistema_id := ""
var juego: Dictionary = {}
var imagen_actual: Callable      # devuelve una Image del juego (la captura buena, y miniatura de vídeos)
var recorte: Callable            # devuelve Rect2 normalizado (0–1) de la imagen del juego en la ventana
var avisar: Callable

var _carpeta := ""
var _vistos := {}                # nombre → tamaño (los que ya estaban o se están escribiendo)
var _t := 0.0


static func modo() -> String:
	var m := str(Config.obtener(["interfaz", "capturas_windows"], "mover"))
	return m if m in ["mover", "copiar", "no"] else "mover"


## La carpeta de capturas de Windows (Vídeos\Capturas), o la elegida en Ajustes.
static func carpeta() -> String:
	var propia := str(Config.obtener(["rutas", "capturas_windows"], ""))
	if propia != "":
		return propia
	if OS.get_name() != "Windows":
		return ""
	var videos := OS.get_system_dir(OS.SYSTEM_DIR_MOVIES)
	for n in ["Captures", "Capturas"]:
		if DirAccess.dir_exists_absolute(videos.path_join(n)):
			return videos.path_join(n)
	return videos.path_join("Captures")


func empezar(p_sistema: String, p_juego: Dictionary) -> bool:
	sistema_id = p_sistema
	juego = p_juego
	_carpeta = carpeta() if modo() != "no" else ""
	if _carpeta == "":
		return false
	_vistos.clear()
	if DirAccess.dir_exists_absolute(_carpeta):
		for f in DirAccess.get_files_at(_carpeta):
			_vistos[f] = -1    # ya estaba antes de jugar: no se toca
	return true


func _process(delta: float) -> void:
	if _carpeta == "":
		return
	_t += delta
	if _t < CADA:
		return
	_t = 0.0
	revisar()


## También se llama al salir del juego (por si la última captura llegó justo antes).
func revisar() -> void:
	if _carpeta == "" or not DirAccess.dir_exists_absolute(_carpeta):
		return
	for f in DirAccess.get_files_at(_carpeta):
		if not f.get_extension().to_lower() in EXTENSIONES:
			continue
		var ruta := _carpeta.path_join(f)
		var tam := _tamano(ruta)
		var antes: int = _vistos.get(f, -2)
		if antes == -1 or antes == -3:
			continue
		if antes != tam or tam <= 0:
			_vistos[f] = tam       # todavía se está escribiendo: se mira en la próxima vuelta
			continue
		_vistos[f] = -3
		_traer(ruta)


static func _tamano(ruta: String) -> int:
	var fa := FileAccess.open(ruta, FileAccess.READ)
	if fa == null:
		return -2              # bloqueado (Windows aún lo está escribiendo)
	var t := fa.get_length()
	fa.close()
	return t


func _traer(origen: String) -> void:
	var ext := origen.get_extension().to_lower()
	# Foto: la de Windows es la pantalla entera (bordes negros, textos de Plaii…). Sirve de aviso:
	# se guarda la imagen limpia del juego en ese momento, como Select + R1.
	if ext != "mp4" and imagen_actual.is_valid():
		var img: Image = imagen_actual.call()
		if img and not img.is_empty() and Integrado.guardar_captura(sistema_id, juego, img) != "":
			if modo() == "mover":
				DirAccess.remove_absolute(origen)
			if avisar.is_valid():
				avisar.call("Captura guardada en la Galería")
			return
	var destino := Integrado.guardar_captura(sistema_id, juego, null, true).get_basename() + "." + ext
	var i := 2
	while FileAccess.file_exists(destino):
		destino = destino.get_basename().trim_suffix("_%d" % (i - 1)) + "_%d.%s" % [i, ext]
		i += 1
	# Vídeo: con ffmpeg se recorta a la imagen del juego.
	if ext == "mp4" and recorte.is_valid() and Grabadora.ffmpeg() != "":
		var r: Rect2 = recorte.call()
		if r.size.x > 0.05 and r.size.y > 0.05 and (r.size.x < 0.98 or r.size.y < 0.98):
			var filtro := "crop=trunc(iw*%f/2)*2:trunc(ih*%f/2)*2:trunc(iw*%f):trunc(ih*%f)" % [r.size.x, r.size.y, r.position.x, r.position.y]
			var salida := []
			if OS.execute(Grabadora.ffmpeg(), ["-y", "-loglevel", "error", "-i", origen, "-vf", filtro, "-c:v", "libx264",
					"-preset", "veryfast", "-crf", "18", "-c:a", "copy", destino], salida) == 0 and FileAccess.file_exists(destino):
				if modo() == "mover":
					DirAccess.remove_absolute(origen)
				_miniatura(destino)
				if avisar.is_valid():
					avisar.call("Vídeo guardado en la Galería")
				return
	var ok := false
	if modo() == "mover":
		ok = DirAccess.rename_absolute(origen, destino) == OK
		if not ok and DirAccess.copy_absolute(origen, destino) == OK:
			ok = DirAccess.remove_absolute(origen) == OK or true
	else:
		ok = DirAccess.copy_absolute(origen, destino) == OK
	if not ok:
		return
	if ext == "mp4":
		_miniatura(destino)
	if avisar.is_valid():
		avisar.call("Vídeo de Windows llevado a la Galería" if ext == "mp4" else "Captura llevada a la Galería")


## Miniatura «.video.png» para la Galería: un fotograma con ffmpeg o, sin él, la imagen del juego.
func _miniatura(video: String) -> void:
	var mini := video.get_basename() + ".video.png"
	var ff := Grabadora.ffmpeg()
	if ff != "":
		OS.execute(ff, ["-y", "-loglevel", "error", "-ss", "1", "-i", video, "-frames:v", "1", "-vf", "scale=480:-2", mini])
		if FileAccess.file_exists(mini):
			return
	if imagen_actual.is_valid():
		var img: Image = imagen_actual.call()
		if img and not img.is_empty():
			img.resize(480, int(480.0 * img.get_height() / maxf(img.get_width(), 1)))
			img.save_png(mini)
