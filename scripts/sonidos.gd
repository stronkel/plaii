class_name Sonidos
extends Node
## Sonidos de navegación y música de menú. Cada perfil elige un «paquete»: qué suena en cada sección
## y con qué efectos de menú.
##   · temas      → un tema por sección (herramientas/generar_musica.py), con fundido al cambiar.
##   · ambiente   → música generativa (Ambiente): capas y notas al azar, nunca igual.
##   · personal   → «Mi música»: archivos del usuario (ogg, mp3, wav) en <biblioteca>/musica/<sección>/
##                  o sueltos en <biblioteca>/musica/ (valen para todas). Se barajan.
## Ajustes: interfaz.sonidos, interfaz.musica, interfaz.volumen (dispositivo); paquete y tema fijo (perfil).

const EFECTOS := ["mover", "aceptar", "atras", "seccion", "error", "logro", "intro"]
const VOLUMEN_EFECTOS_DB := -6.0
const VOLUMEN_MUSICA_DB := -14.0
const FUNDIDO := 1.2

const TEMAS := ["plaza", "galerias", "vitrina", "estudio", "calma",
	"plaza_salon", "plaza_saltarina", "plaza_8bits", "plaza_swing"]
const NOMBRES_TEMA := {"seccion": "Según el paquete", "plaza": "Plaza (bossa)", "galerias": "Galerías (jazz)",
	"vitrina": "Vitrina (campanitas)", "estudio": "Estudio (ambiental)", "calma": "Calma (el primero)",
	"plaza_salon": "Plaza de salón", "plaza_saltarina": "Plaza saltarina", "plaza_8bits": "Plaza 8 bits",
	"plaza_swing": "Plaza con swing"}

## Secciones de la App: Inicio, Juegos, Galería, Trofeos, Ajustes.
const CARPETAS_SECCION := ["inicio", "juegos", "galeria", "trofeos", "ajustes"]
const PAQUETES := {
	"plaza": {"nombre": "Plaza", "tipo": "temas", "temas": ["plaza", "plaza", "estudio", "vitrina", "galerias"], "efectos": ""},
	"fiesta": {"nombre": "Fiesta", "tipo": "temas", "temas": ["plaza_saltarina", "plaza_saltarina", "plaza_salon", "vitrina", "plaza_swing"], "efectos": ""},
	"salon": {"nombre": "Salón", "tipo": "temas", "temas": ["plaza_salon", "plaza_swing", "estudio", "vitrina", "galerias"], "efectos": "_cristal"},
	"8bits": {"nombre": "8 bits", "tipo": "temas", "temas": ["plaza_8bits", "plaza_8bits", "plaza_8bits", "plaza_8bits", "plaza_8bits"], "efectos": "_8bits"},
	"cristal": {"nombre": "Cristal (ambiental)", "tipo": "ambiente", "ambiente": "cristal", "efectos": "_cristal",
		"animos": ["base", "base", "suave", "brillante", "grave"]},
	"piano": {"nombre": "Piano (ambiental)", "tipo": "ambiente", "ambiente": "calma", "efectos": "",
		"animos": ["base", "base", "suave", "brillante", "grave"]},
	"personal": {"nombre": "Mi música", "tipo": "personal", "efectos": ""},
}
const EXT_MUSICA := ["ogg", "mp3", "wav"]

const VOLUMEN_CLIP_DB := -8.0
const ATENUACION_CLIP_DB := -16.0
var _clip: AudioStreamPlayer
var _atenuada := false
var _efectos: Dictionary = {}         # sufijo → {nombre → stream}
var _reproductores: Array[AudioStreamPlayer] = []
var _musica: AudioStreamPlayer        # el que suena (o el último que sonó)
var _otro: AudioStreamPlayer          # para el fundido
var _temas: Dictionary = {}           # nombre → AudioStream
var _posiciones: Dictionary = {}      # dónde se quedó cada tema
var _tema := ""
var _seccion := 0
var _quiere := false
var _ultimo_mover := 0
var ambiente: Ambiente
var _lista_personal: Array = []       # rutas por sonar (barajadas)
var _carpeta_personal := ""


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
	for t in TEMAS:
		var ruta := "res://sonidos/musica_%s.ogg" % t
		if ResourceLoader.exists(ruta):
			var m = load(ruta).duplicate()
			m.loop = true
			_temas[t] = m
	_musica = AudioStreamPlayer.new()
	_otro = AudioStreamPlayer.new()
	_musica.finished.connect(_al_acabar)
	_otro.finished.connect(_al_acabar)
	add_child(_musica)
	add_child(_otro)
	ambiente = Ambiente.new()
	add_child(ambiente)
	_clip = AudioStreamPlayer.new()
	_clip.finished.connect(_atenuar.bind(false))
	add_child(_clip)


# ---------- Elección (perfil) ----------

static func paquete() -> String:
	var p := str(Perfiles.obtener(["sonido", "paquete"], "plaza"))
	return p if PAQUETES.has(p) else "plaza"


static func eleccion() -> String:
	var e := str(Config.obtener(["interfaz", "tema_musica"], "seccion"))
	return e if e == "seccion" or e in TEMAS else "seccion"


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
	for c in CARPETAS_SECCION:
		DirAccess.make_dir_recursive_absolute(base.path_join(c))
	return base


func _tema_deseado() -> String:
	var e := eleccion()
	if e != "seccion":
		return e
	var temas: Array = PAQUETES[paquete()].get("temas", PAQUETES.plaza.temas)
	return temas[clampi(_seccion, 0, temas.size() - 1)]


## La App avisa al cambiar de sección.
func seccion(indice: int) -> void:
	_seccion = indice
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
	var paq: Dictionary = PAQUETES[paquete()]
	var tipo: String = paq.tipo if eleccion() == "seccion" else "temas"
	if tipo == "ambiente":
		_parar_temas()
		ambiente.poner_volumen(_db())
		if ambiente.cargar(paq.ambiente):
			var animos: Array = paq.animos
			ambiente.cambiar_animo(animos[clampi(_seccion, 0, animos.size() - 1)])
			ambiente.iniciar(animos[clampi(_seccion, 0, animos.size() - 1)])
		return
	ambiente.parar()
	if tipo == "personal":
		_sonar_personal()
	else:
		_poner(_temas.get(_tema_deseado()), _tema_deseado())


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


## Mi música: la carpeta de la sección o, si no tiene archivos, la general. Barajada; al acabar, la siguiente.
func _sonar_personal() -> void:
	var base := carpeta_personal()
	var carpeta := base.path_join(CARPETAS_SECCION[clampi(_seccion, 0, 4)])
	if _archivos(carpeta).is_empty():
		carpeta = base
	if carpeta == _carpeta_personal and _musica.playing:
		return
	_carpeta_personal = carpeta
	_lista_personal = _archivos(carpeta)
	_lista_personal.shuffle()
	if _lista_personal.is_empty():
		_parar_temas()
		return
	_siguiente_personal()


func _siguiente_personal() -> void:
	while not _lista_personal.is_empty():
		var ruta: String = _lista_personal.pop_front()
		_lista_personal.append(ruta)   # vuelve al final: la lista no se acaba
		var s := cargar_archivo(ruta)
		if s:
			_posiciones.erase(ruta)
			_poner(s, ruta)
			return


static func _archivos(carpeta: String) -> Array:
	var res: Array = []
	if DirAccess.dir_exists_absolute(carpeta):
		for f in DirAccess.get_files_at(carpeta):
			if f.get_extension().to_lower() in EXT_MUSICA:
				res.append(carpeta.path_join(f))
	return res


static func cargar_archivo(ruta: String) -> AudioStream:
	match ruta.get_extension().to_lower():
		"ogg":
			return AudioStreamOggVorbis.load_from_file(ruta)
		"mp3":
			return AudioStreamMP3.load_from_file(ruta)
		"wav":
			return AudioStreamWAV.load_from_file(ruta)
	return null


func _al_acabar() -> void:
	# Solo «Mi música» acaba (los temas van en bucle): pasa a la siguiente.
	if _quiere and PAQUETES[paquete()].tipo == "personal" and eleccion() == "seccion":
		_siguiente_personal()


## Arranca o para la música según Ajustes (y nunca mientras se juega). También tras cambiar de paquete.
func actualizar_musica(jugando := false) -> void:
	_quiere = activado("musica") and not jugando and _volumen() > 0.0
	if _quiere:
		_carpeta_personal = "" if PAQUETES[paquete()].tipo != "personal" else _carpeta_personal
		_sonar()
	else:
		_parar_temas()
		ambiente.parar(0.4)
