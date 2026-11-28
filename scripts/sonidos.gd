class_name Sonidos
extends Node
## Sonidos de navegación y música de menú (síntesis propia, ver herramientas/generar_sonidos.py).
## Se activan o silencian en Ajustes: interfaz.sonidos, interfaz.musica, interfaz.volumen.

const EFECTOS := ["mover", "aceptar", "atras", "seccion", "error", "logro", "intro"]
const VOLUMEN_EFECTOS_DB := -6.0
const VOLUMEN_MUSICA_DB := -14.0

## Temas de música (originales, ver herramientas/generar_musica.py). Por defecto cada sección tiene el suyo
## y al cambiar de sección se funden; en Ajustes se puede fijar uno.
const TEMAS := ["plaza", "galerias", "vitrina", "estudio", "calma"]
const NOMBRES_TEMA := {"seccion": "Según la sección", "plaza": "Plaza (bossa)", "galerias": "Galerías (jazz)",
	"vitrina": "Vitrina (campanitas)", "estudio": "Estudio (ambiental)", "calma": "Calma (el de siempre)"}
## Sección de la App (Inicio, Juegos, Galería, Trofeos, Ajustes) → tema.
const POR_SECCION := ["plaza", "plaza", "estudio", "vitrina", "galerias"]
const FUNDIDO := 1.2

var _streams: Dictionary = {}
var _reproductores: Array[AudioStreamPlayer] = []
var _musica: AudioStreamPlayer        # el que suena (o el último que sonó)
var _otro: AudioStreamPlayer          # para el fundido
var _temas: Dictionary = {}           # nombre → AudioStream
var _posiciones: Dictionary = {}      # dónde se quedó cada tema
var _tema := ""
var _seccion := 0
var _quiere := false
var _ultimo_mover := 0


func _ready() -> void:
	for nombre in EFECTOS:
		var s = load("res://sonidos/%s.wav" % nombre)
		if s:
			_streams[nombre] = s
	for i in 4:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_reproductores.append(p)
	for t in TEMAS:
		var m = load("res://sonidos/musica_%s.ogg" % t)
		if m:
			m = m.duplicate()
			m.loop = true
			_temas[t] = m
	_musica = AudioStreamPlayer.new()
	_otro = AudioStreamPlayer.new()
	add_child(_musica)
	add_child(_otro)


static func eleccion() -> String:
	var e := str(Config.obtener(["interfaz", "tema_musica"], "seccion"))
	return e if e == "seccion" or e in TEMAS else "seccion"


func _tema_deseado() -> String:
	var e := eleccion()
	return POR_SECCION[clampi(_seccion, 0, POR_SECCION.size() - 1)] if e == "seccion" else e


## La App avisa al cambiar de sección.
func seccion(indice: int) -> void:
	_seccion = indice
	if _quiere:
		_poner(_tema_deseado())


func tema_actual() -> String:
	return _tema if _musica.playing else ""


func _volumen() -> float:
	return clampf(float(str(Config.obtener(["interfaz", "volumen"], "75"))) / 100.0, 0.0, 1.0)


static func activado(clave: String) -> bool:
	return str(Config.obtener(["interfaz", clave], "si")) == "si"


## Toca un efecto; «mover» se limita para que mantener pulsado no sea una ametralladora.
func tocar(nombre: String) -> void:
	if not activado("sonidos") or not _streams.has(nombre) or _volumen() <= 0.0:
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
	libre.stream = _streams[nombre]
	libre.volume_db = VOLUMEN_EFECTOS_DB + linear_to_db(_volumen())
	libre.play()


func musica_activa() -> bool:
	return _musica.playing


func _db() -> float:
	return VOLUMEN_MUSICA_DB + linear_to_db(maxf(_volumen(), 0.001))


## Fundido al tema `t` (sigue donde se quedó la última vez).
func _poner(t: String) -> void:
	if not _temas.has(t):
		return
	if t == _tema and _musica.playing:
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
	_tema = t
	_musica.stream = _temas[t]
	_musica.volume_db = -60.0
	_musica.play(float(_posiciones.get(t, 0.0)))
	create_tween().tween_property(_musica, "volume_db", _db(), FUNDIDO)


## Arranca o para la música según Ajustes (y nunca mientras se juega).
func actualizar_musica(jugando := false) -> void:
	_quiere = activado("musica") and not jugando and _volumen() > 0.0 and not _temas.is_empty()
	if _quiere:
		_poner(_tema_deseado())
	elif _musica.playing:
		_posiciones[_tema] = _musica.get_playback_position()
		var m := _musica
		var t := create_tween()
		t.tween_property(m, "volume_db", -60.0, 0.4)
		t.tween_callback(m.stop)
