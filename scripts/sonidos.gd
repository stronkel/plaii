class_name Sonidos
extends Node
## Sonidos de navegación y música de menú. Cada perfil elige un tema musical («paquete»): una sola pista
## para toda la app (no cambia por sección), y con sus efectos de menú.
##   · pista     → una de las canciones de Plaii (res://musica/<id>.mp3), en bucle.
##   · ambiente  → «Pianola»: piano generativo (Pianola), nunca suena igual.
##   · personal  → «Mi música»: la lista de canciones del perfil (una o varias, elegidas en Ajustes) y
##                 lo que haya en la carpeta de Mi música. Al empezar cada una sale un cartel con su título.
## Ajustes: interfaz.sonidos, interfaz.musica, interfaz.volumen (dispositivo); paquete y lista (perfil).

signal cancion(titulo: String)   # Mi música: empieza una canción (la App enseña el cartel)
signal reproductor_cambio        # Música: empieza otra pista, pausa, para… (mini reproductor y pantalla)

const EFECTOS := ["mover", "aceptar", "atras", "seccion", "error", "logro", "intro"]
const VOLUMEN_EFECTOS_DB := -6.0
const VOLUMEN_MUSICA_DB := -14.0
const FUNDIDO := 1.2
const POR_DEFECTO := "breath_of_glass"

const PAQUETES := {
	"afternoon_save_point": {"nombre": "Afternoon Save Point", "tipo": "pista", "efectos": ""},
	"the_loading_screen": {"nombre": "The Loading Screen", "tipo": "pista", "efectos": ""},
	"a_quiet_carousel": {"nombre": "A Quiet Carousel", "tipo": "pista", "efectos": ""},
	"window_seat_serenade": {"nombre": "Window Seat Serenade", "tipo": "pista", "efectos": ""},
	"breath_of_glass": {"nombre": "Breath of Glass", "tipo": "pista", "efectos": "_cristal"},
	"velvet_drive": {"nombre": "Velvet Drive", "tipo": "pista", "efectos": ""},
	"rainy_console_afternoon": {"nombre": "Rainy Console Afternoon", "tipo": "pista", "efectos": ""},
	"sunday_morning_carousel": {"nombre": "Sunday Morning Carousel", "tipo": "pista", "efectos": ""},
	"pianola": {"nombre": "Pianola (piano que nunca se repite)", "tipo": "ambiente", "efectos": "_cristal"},
	"personal": {"nombre": "Mi música", "tipo": "personal", "efectos": ""},
}
const EXT_MUSICA := ["ogg", "mp3", "wav", "flac"]

const VOLUMEN_CLIP_DB := -8.0
const ATENUACION_CLIP_DB := -16.0
var _clip: AudioStreamPlayer
var _atenuada := false
var _efectos: Dictionary = {}         # sufijo → {nombre → stream}
var _reproductores: Array[AudioStreamPlayer] = []
var _musica: AudioStreamPlayer        # el que suena (o el último que sonó)
var _otro: AudioStreamPlayer          # para el fundido
var _pistas: Dictionary = {}          # id → AudioStream
var _posiciones: Dictionary = {}      # dónde se quedó cada pista
var _tema := ""
var _quiere := false
var _ultimo_mover := 0
var ambiente: Pianola
var _lista_personal: Array = []       # rutas por sonar
var _firma_personal := ""             # para no rehacer la lista si no ha cambiado

# Reproductor de «Música»: un disco o una lista que suena en lugar de la música de ambiente.
var cola: Array = []                  # rutas de las pistas
var cola_i := -1                      # la que suena
var cola_info: Dictionary = {}        # {nombre, artista, portada} del disco o la lista
var pausado := false
var cargando := false
var _jugando := false
var _carga_id := 0


func _ready() -> void:
	for sufijo in ["", "_cristal", "_8bits"]:
		_efectos[sufijo] = {}
		for nombre in EFECTOS:
			var ruta := "res://sonidos/%s%s.wav" % [nombre, sufijo]
			if ResourceLoader.exists(ruta):
				_efectos[sufijo][nombre] = load(ruta)
	for i in 4:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_reproductores.append(p)
	_musica = AudioStreamPlayer.new()
	_otro = AudioStreamPlayer.new()
	_musica.finished.connect(_al_acabar)
	_otro.finished.connect(_al_acabar)
	add_child(_musica)
	add_child(_otro)
	ambiente = Pianola.new()
	add_child(ambiente)
	_clip = AudioStreamPlayer.new()
	_clip.finished.connect(_atenuar.bind(false))
	add_child(_clip)


# ---------- Elección (perfil) ----------

static func paquete() -> String:
	var p := str(Perfiles.obtener(["sonido", "paquete"], POR_DEFECTO))
	return p if PAQUETES.has(p) else POR_DEFECTO


## Carpeta de «Mi música»: la de Ajustes o <biblioteca>/musica (o la de datos de Plaii).
static func carpeta_personal() -> String:
	var c := str(Config.obtener(["rutas", "musica"], ""))
	if c != "":
		return c
	var bib := str(Config.obtener(["rutas", "biblioteca"], ""))
	if bib != "":
		return bib.path_join("musica")
	return Datos.u("musica")


static func preparar_carpeta_personal() -> String:
	var base := carpeta_personal()
	DirAccess.make_dir_recursive_absolute(base)
	return base


## Lista de «Mi música» del perfil (rutas de canciones elegidas una a una).
static func lista_personal() -> Array:
	var l = Perfiles.obtener(["sonido", "mi_musica"], [])
	return l if typeof(l) == TYPE_ARRAY else []


static func poner_lista_personal(l: Array) -> void:
	Perfiles.poner(["sonido", "mi_musica"], l)


## La App avisa al cambiar de sección (la música ya no cambia por sección).
func seccion(_indice: int) -> void:
	if _quiere:
		_sonar()


func tema_actual() -> String:
	return _tema if _musica.playing else ""


func _volumen() -> float:
	return clampf(float(str(Config.obtener(["interfaz", "volumen"], "75"))) / 100.0, 0.0, 1.0)


static func activado(clave: String) -> bool:
	return str(Config.obtener(["interfaz", clave], "si")) == "si"


## Toca un efecto (del juego de efectos del paquete); «mover» se limita para que mantener pulsado no ametralle.
func tocar(nombre: String) -> void:
	var juego: Dictionary = _efectos.get(PAQUETES[paquete()].efectos, _efectos[""])
	var s = juego.get(nombre, _efectos[""].get(nombre))
	if not activado("sonidos") or s == null or _volumen() <= 0.0:
		return
	if nombre == "mover":
		var ahora := Time.get_ticks_msec()
		if ahora - _ultimo_mover < 60:
			return
		_ultimo_mover = ahora
	var libre: AudioStreamPlayer = _reproductores[0]
	for p in _reproductores:
		if not p.playing:
			libre = p
			break
	libre.stream = s
	libre.volume_db = VOLUMEN_EFECTOS_DB + linear_to_db(_volumen())
	libre.play()


# ---------- Clip del juego elegido (repositorio de arte) ----------

## Suena una vez el clip del juego (hasta ~15 s) y la música baja mientras tanto.
## Ajuste «sonido_juego» (Ajustes → Sonido); también calla si los efectos están apagados.
func tocar_clip(ruta: String) -> void:
	parar_clip(0.0)
	if ruta == "" or not activado("sonidos") or not activado("sonido_juego") or _volumen() <= 0.0:
		return
	var s := cargar_archivo(ruta)
	if s == null:
		return
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = false
	_clip.stream = s
	_clip.volume_db = -40.0
	_clip.play()
	create_tween().tween_property(_clip, "volume_db", VOLUMEN_CLIP_DB + linear_to_db(_volumen()), 0.3)
	_atenuar(true)


func parar_clip(fundido := 0.4) -> void:
	if not _clip.playing:
		return
	if fundido <= 0.0:
		_clip.stop()
	else:
		var tw := create_tween()
		tw.tween_property(_clip, "volume_db", -60.0, fundido)
		tw.tween_callback(_clip.stop)
	_atenuar(false)


func _atenuar(si: bool) -> void:
	_atenuada = si
	var db := _db() + (ATENUACION_CLIP_DB if si else 0.0)
	if _musica.playing:
		create_tween().tween_property(_musica, "volume_db", db, 0.4)
	if ambiente.sonando:
		ambiente.poner_volumen(db)


func musica_activa() -> bool:
	return _musica.playing or ambiente.sonando


func _db() -> float:
	return VOLUMEN_MUSICA_DB + linear_to_db(maxf(_volumen(), 0.001))


# ---------- Qué suena ----------

func _sonar() -> void:
	if reproduciendo():
		return
	var paq: Dictionary = PAQUETES[paquete()]
	if paq.tipo == "ambiente":
		_parar_temas()
		ambiente.poner_volumen(_db())
		ambiente.iniciar()
		return
	ambiente.parar()
	if paq.tipo == "personal":
		_sonar_personal()
	else:
		_poner(_pista(paquete()), paquete())


func _pista(id: String) -> AudioStream:
	if not _pistas.has(id):
		var ruta := "res://musica/%s.mp3" % id
		var m: AudioStream = load(ruta).duplicate() if ResourceLoader.exists(ruta) else null
		if m is AudioStreamMP3:
			(m as AudioStreamMP3).loop = true
		_pistas[id] = m
	return _pistas[id]


## Fundido al stream `s` (sigue donde se quedó la última vez si es un tema).
func _poner(s: AudioStream, nombre: String) -> void:
	if s == null:
		return
	if nombre == _tema and _musica.playing:
		_musica.volume_db = _db()
		return
	if _musica.playing:
		_posiciones[_tema] = _musica.get_playback_position()
		var viejo := _musica
		var tw := create_tween()
		tw.tween_property(viejo, "volume_db", -60.0, FUNDIDO)
		tw.tween_callback(viejo.stop)
		_musica = _otro
		_otro = viejo
	_tema = nombre
	_musica.stream = s
	_musica.volume_db = -60.0
	_musica.play(float(_posiciones.get(nombre, 0.0)))
	create_tween().tween_property(_musica, "volume_db", _db() + (ATENUACION_CLIP_DB if _atenuada else 0.0), FUNDIDO)


func _parar_temas() -> void:
	if _musica.playing:
		_posiciones[_tema] = _musica.get_playback_position()
		var m := _musica
		var t := create_tween()
		t.tween_property(m, "volume_db", -60.0, 0.6)
		t.tween_callback(m.stop)


## Mi música: la lista del perfil y, detrás, lo que haya en la carpeta. En orden (o barajada, si se
## eligió); al acabar una, la siguiente, y vuelta a empezar.
func _sonar_personal() -> void:
	var todas: Array = lista_personal().filter(func(r): return FileAccess.file_exists(str(r)))
	for r in _archivos(carpeta_personal()):
		if r not in todas:
			todas.append(r)
	var firma := str(todas.hash()) + str(Config.obtener(["interfaz", "musica_aleatoria"], "no"))
	if firma == _firma_personal and _musica.playing:
		return
	_firma_personal = firma
	_lista_personal = todas.duplicate()
	if str(Config.obtener(["interfaz", "musica_aleatoria"], "no")) == "si":
		_lista_personal.shuffle()
	if _lista_personal.is_empty():
		_parar_temas()
		return
	_siguiente_personal()


func _siguiente_personal() -> void:
	var intentos := _lista_personal.size()
	while intentos > 0:
		intentos -= 1
		var ruta: String = _lista_personal.pop_front()
		_lista_personal.append(ruta)   # vuelve al final: la lista no se acaba
		var s := cargar_archivo(ruta)
		if s:
			_posiciones.erase(ruta)
			_poner(s, ruta)
			cancion.emit(EtiquetasAudio.titulo(ruta))
			return


static func _archivos(carpeta: String) -> Array:
	var res: Array = []
	if DirAccess.dir_exists_absolute(carpeta):
		for f in DirAccess.get_files_at(carpeta):
			if f.get_extension().to_lower() in EXT_MUSICA:
				res.append(carpeta.path_join(f))
	res.sort()
	return res


static func cargar_archivo(ruta: String) -> AudioStream:
	match ruta.get_extension().to_lower():
		"ogg":
			return AudioStreamOggVorbis.load_from_file(ruta)
		"mp3":
			return AudioStreamMP3.load_from_file(ruta)
		"wav":
			return AudioStreamWAV.load_from_file(ruta)
		"flac":
			return cargar_flac(ruta)
	return null


## FLAC: lo decodifica la extensión de Plaii (Godot no lo lee) a PCM de 16 bits.
static func cargar_flac(ruta: String) -> AudioStream:
	if not ClassDB.class_exists("DecodificadorFlac"):
		return null
	var d: Dictionary = ClassDB.class_call_static("DecodificadorFlac", "decodificar", ruta)
	if d.is_empty():
		return null
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.stereo = int(d.canales) == 2
	w.mix_rate = int(d.frecuencia)
	w.data = d.datos
	return w


func _al_acabar() -> void:
	if reproduciendo():
		if not pausado and not cargando and not _musica.playing:
			_pasar(1, true)
		return
	# Solo «Mi música» acaba (las pistas van en bucle): pasa a la siguiente.
	if _quiere and PAQUETES[paquete()].tipo == "personal":
		_siguiente_personal()


## Arranca o para la música según Ajustes (y nunca mientras se juega). También tras cambiar de paquete.
func actualizar_musica(jugando := false) -> void:
	_jugando = jugando
	if reproduciendo():
		_aplicar_al_jugar()
		return
	_quiere = activado("musica") and not jugando and _volumen() > 0.0
	if _quiere:
		_firma_personal = "" if PAQUETES[paquete()].tipo != "personal" else _firma_personal
		_sonar()
	else:
		_parar_temas()
		ambiente.parar(0.4)


# ---------- Reproductor de «Música» ----------

static func ajuste_musica(clave: String, defecto: String) -> String:
	return str(Config.obtener(["musica", clave], defecto))


func reproduciendo() -> bool:
	return not cola.is_empty() and cola_i >= 0


## Pone a sonar `pistas` desde la `inicio` (barajadas si el orden es aleatorio), en lugar del ambiente.
func reproducir(pistas: Array, inicio := 0, info := {}) -> void:
	if pistas.is_empty():
		return
	cola = pistas.duplicate()
	cola_info = info
	if ajuste_musica("orden", "disco") == "aleatorio":
		var primera = cola[clampi(inicio, 0, cola.size() - 1)]
		cola.shuffle()
		cola.erase(primera)
		cola.push_front(primera)
		inicio = 0
	ambiente.parar(0.4)
	pausado = false
	_ir_a(clampi(inicio, 0, cola.size() - 1))


func siguiente() -> void:
	_pasar(1, false)


func anterior() -> void:
	# Como en cualquier reproductor: pasados 3 s, ⏮ vuelve al principio de la misma.
	if _musica.playing and _musica.get_playback_position() > 3.0:
		_musica.seek(0.0)
		return
	_pasar(-1, false)


func _pasar(paso: int, solo: bool) -> void:
	if not reproduciendo():
		return
	var n := cola_i + paso
	if n >= cola.size() or n < 0:
		if solo and ajuste_musica("al_acabar", "ambiente") == "ambiente":
			parar()
			return
		n = wrapi(n, 0, cola.size())
	_ir_a(n)


func alternar_pausa() -> void:
	if not reproduciendo():
		return
	pausado = not pausado
	_musica.stream_paused = pausado
	reproductor_cambio.emit()


## Para el reproductor y vuelve la música de ambiente.
func parar() -> void:
	cola = []
	cola_i = -1
	cola_info = {}
	pausado = false
	_carga_id += 1
	cargando = false
	_parar_temas()
	_tema = ""
	reproductor_cambio.emit()
	if _quiere:
		_firma_personal = ""
		_sonar()


func _ir_a(i: int) -> void:
	cola_i = i
	cargando = true
	_carga_id += 1
	var id := _carga_id
	var ruta: String = cola[i]
	reproductor_cambio.emit()
	# Se carga en otro hilo: un FLAC del NAS tarda (y no debe trabar la interfaz).
	var res := {}
	var tarea := WorkerThreadPool.add_task(func(): res["s"] = cargar_archivo(ruta))
	while not WorkerThreadPool.is_task_completed(tarea):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(tarea)
	if id != _carga_id:
		return   # mientras cargaba se pidió otra
	cargando = false
	var st: AudioStream = res.get("s")
	if st == null:
		push_warning("Música: no se pudo abrir " + ruta)
		_pasar(1, true)
		return
	if st is AudioStreamMP3:
		(st as AudioStreamMP3).loop = false
	elif st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = false
	elif st is AudioStreamWAV:
		(st as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_DISABLED
	_posiciones.erase(ruta)
	_tema = ""
	_poner(st, ruta)
	_musica.stream_paused = pausado
	_aplicar_al_jugar()
	cancion.emit(EtiquetasAudio.titulo(ruta))
	reproductor_cambio.emit()


## Al jugar: pausa (por defecto), sigue bajito o sigue igual.
func _aplicar_al_jugar() -> void:
	if not reproduciendo():
		return
	var modo := ajuste_musica("al_jugar", "pausa")
	if _jugando and modo == "pausa":
		_musica.stream_paused = true
	else:
		_musica.stream_paused = pausado
	var db := _db() + (-14.0 if _jugando and modo == "bajito" else 0.0)
	if _musica.playing:
		create_tween().tween_property(_musica, "volume_db", db, 0.5)


## {pos, dur} de la pista que suena (segundos).
func progreso() -> Dictionary:
	if not reproduciendo() or _musica.stream == null:
		return {"pos": 0.0, "dur": 0.0}
	return {"pos": _musica.get_playback_position(), "dur": _musica.stream.get_length()}


func pista_actual() -> String:
	return str(cola[cola_i]) if reproduciendo() else ""
