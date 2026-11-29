class_name Grabadora
extends RefCounted
## Grabación de vídeo de la partida (pulsación larga de «Captura»): los frames van por una tubería a
## ffmpeg (H.264) desde un hilo aparte y el sonido a un WAV; al parar se juntan en un .mp4 en la
## Galería, con una miniatura «.video.png» al lado. Hace falta ffmpeg instalado (no viene con Plaii).

const MAX_ANCHO := 1280
const MAX_ALTO := 720
const FPS := 30

var ruta_final := ""
var ancho := 0
var alto := 0
var _tmp_video := ""
var _tmp_audio := ""
var _proceso := {}
var _hilo: Thread
var _cola: Array = []
var _mutex := Mutex.new()
var _sem := Semaphore.new()
var _fin := false
var _audio := StreamPeerBuffer.new()
var _frecuencia := 44100
var miniatura: Image
var escritos := 0
var recibidos := 0
static var vivas: Array = []   # las que están terminando (que no se liberen a medias)


## Ruta de ffmpeg, o "".
static func ffmpeg() -> String:
	var propio := str(Config.obtener(["rutas", "ffmpeg"], ""))
	if propio != "" and FileAccess.file_exists(propio):
		return propio
	var salida := []
	if OS.get_name() == "Windows":
		var winget := OS.get_environment("LOCALAPPDATA").path_join("Microsoft/WinGet/Links/ffmpeg.exe")
		if FileAccess.file_exists(winget):
			return winget
		if OS.execute("where", ["ffmpeg"], salida) == 0 and str(salida[0]).strip_edges() != "":
			return str(salida[0]).strip_edges().get_slice("\n", 0).strip_edges()
		return ""
	if OS.execute("which", ["ffmpeg"], salida) == 0 and str(salida[0]).strip_edges() != "":
		return str(salida[0]).strip_edges()
	return ""


## Empieza. `primera`: el primer frame (fija el tamaño del vídeo). "" o el error.
func empezar(ruta_png_base: String, primera: Image, frecuencia_audio: int) -> String:
	var ff := ffmpeg()
	if ff == "":
		return "Para grabar vídeo hace falta ffmpeg (Windows: «winget install ffmpeg»; Linux: el gestor de paquetes)."
	if primera == null or primera.is_empty():
		return "No hay imagen que grabar."
	var esc := minf(1.0, minf(float(MAX_ANCHO) / primera.get_width(), float(MAX_ALTO) / primera.get_height()))
	ancho = int(primera.get_width() * esc) & ~1
	alto = int(primera.get_height() * esc) & ~1
	ruta_final = ruta_png_base.get_basename() + ".mp4"
	_tmp_video = ruta_png_base.get_basename() + ".tmp.mp4"
	_tmp_audio = ruta_png_base.get_basename() + ".tmp.wav"
	_frecuencia = frecuencia_audio if frecuencia_audio > 0 else 44100
	miniatura = primera.duplicate()
	_proceso = OS.execute_with_pipe(ff, ["-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgba",
		"-s", "%dx%d" % [ancho, alto], "-r", str(FPS), "-i", "-", "-c:v", "libx264", "-preset", "veryfast",
		"-crf", "20", "-pix_fmt", "yuv420p", _tmp_video], true)
	if _proceso.is_empty() or not _proceso.has("stdio"):
		return "No se pudo arrancar ffmpeg."
	_hilo = Thread.new()
	_hilo.start(_escribir)
	return ""


## Un frame (se descarta si el disco o ffmpeg no dan abasto).
func frame(img: Image) -> void:
	if _hilo == null or img == null:
		return
	recibidos += 1
	_mutex.lock()
	var lleno := _cola.size() > 6
	if not lleno:
		_cola.append(img)
	_mutex.unlock()
	if not lleno:
		_sem.post()


func audio(muestras: PackedVector2Array) -> void:
	if _hilo == null:
		return
	for m in muestras:
		_audio.put_16(int(clampf(m.x, -1.0, 1.0) * 32767.0))
		_audio.put_16(int(clampf(m.y, -1.0, 1.0) * 32767.0))


func _escribir() -> void:
	var tubo: FileAccess = _proceso.stdio
	while true:
		_sem.wait()
		_mutex.lock()
		var img: Image = _cola.pop_front() if not _cola.is_empty() else null
		var fin := _fin and _cola.is_empty()
		_mutex.unlock()
		if img:
			if img.get_width() != ancho or img.get_height() != alto:
				img.resize(ancho, alto, Image.INTERPOLATE_BILINEAR)
			if img.get_format() != Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			tubo.store_buffer(img.get_data())
			escritos += 1
		if fin:
			break


## Para y monta el .mp4 (en un hilo; `al_terminar(ruta_o_error, ok)` se llama en el hilo principal).
func terminar(al_terminar: Callable) -> void:
	if _hilo == null:
		return
	_mutex.lock()
	_fin = true
	_mutex.unlock()
	_sem.post()
	var hilo := _hilo
	_hilo = null
	vivas.append(self)
	var datos := _audio.data_array
	var tmp_v := _tmp_video
	var tmp_a := _tmp_audio
	var final := ruta_final
	var frec := _frecuencia
	var proceso := _proceso
	var mini := miniatura
	var t := Thread.new()
	t.start(func():
		hilo.wait_to_finish()
		(proceso.stdio as FileAccess).close()
		var pid: int = proceso.pid
		while OS.is_process_running(pid):
			OS.delay_msec(50)
		var ok := false
		if datos.size() > 0:
			_guardar_wav(tmp_a, datos, frec)
			ok = OS.execute(Grabadora.ffmpeg(), ["-y", "-loglevel", "error", "-i", tmp_v, "-i", tmp_a, "-c:v", "copy",
				"-c:a", "aac", "-b:a", "160k", final]) == 0
		if ok:
			DirAccess.remove_absolute(tmp_v)
			if mini:
				mini.save_png(final.get_basename() + ".video.png")
		else:
			DirAccess.rename_absolute(tmp_v, final)   # al menos el vídeo sin sonido
			if mini:
				mini.save_png(final.get_basename() + ".video.png")
		DirAccess.remove_absolute(tmp_a)
		al_terminar.call_deferred(final, ok)
		t.wait_to_finish.call_deferred()
		Grabadora._soltar.call_deferred(self))


static func _soltar(g: Grabadora) -> void:
	vivas.erase(g)


static func _guardar_wav(ruta: String, datos: PackedByteArray, frecuencia: int) -> void:
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	if f == null:
		return
	f.store_buffer("RIFF".to_ascii_buffer())
	f.store_32(36 + datos.size())
	f.store_buffer("WAVEfmt ".to_ascii_buffer())
	f.store_32(16)
	f.store_16(1)
	f.store_16(2)
	f.store_32(frecuencia)
	f.store_32(frecuencia * 4)
	f.store_16(4)
	f.store_16(16)
	f.store_buffer("data".to_ascii_buffer())
	f.store_32(datos.size())
	f.store_buffer(datos)
	f.close()
