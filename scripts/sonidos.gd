class_name Sonidos
extends Node
## Sonidos de navegación y música de menú (síntesis propia, ver herramientas/generar_sonidos.py).
## Se activan o silencian en Ajustes: interfaz.sonidos, interfaz.musica, interfaz.volumen.

const EFECTOS := ["mover", "aceptar", "atras", "seccion", "error", "logro", "intro"]
const VOLUMEN_EFECTOS_DB := -6.0
const VOLUMEN_MUSICA_DB := -14.0

var _streams: Dictionary = {}
var _reproductores: Array[AudioStreamPlayer] = []
var _musica: AudioStreamPlayer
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
	_musica = AudioStreamPlayer.new()
	var m: AudioStreamWAV = load("res://sonidos/menu.wav")
	if m:
		m = m.duplicate()
		m.loop_mode = AudioStreamWAV.LOOP_FORWARD
		m.loop_begin = 0
		m.loop_end = m.data.size() / 2   # 16 bits mono
		_musica.stream = m
	add_child(_musica)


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


## Arranca o para la música según Ajustes (y nunca mientras se juega).
func actualizar_musica(jugando := false) -> void:
	var quiere := activado("musica") and not jugando and _volumen() > 0.0 and _musica.stream != null
	_musica.volume_db = VOLUMEN_MUSICA_DB + linear_to_db(maxf(_volumen(), 0.001))
	if quiere and not _musica.playing:
		_musica.volume_db = -60.0
		_musica.play()
		create_tween().tween_property(_musica, "volume_db", VOLUMEN_MUSICA_DB + linear_to_db(_volumen()), 1.5)
	elif not quiere and _musica.playing:
		var t := create_tween()
		t.tween_property(_musica, "volume_db", -60.0, 0.4)
		t.tween_callback(_musica.stop)
