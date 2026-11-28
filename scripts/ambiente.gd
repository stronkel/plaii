class_name Ambiente
extends Node
## Música ambiental generativa (paquetes «Cristal» y «Piano»): capas de acorde largas que se funden
## entre sí y notas sueltas a intervalos al azar. Nunca suena igual. Cada sección tiene su ánimo:
## qué acordes usa, qué notas y cada cuánto suenan.

const CAPAS := 6
const NOTAS := 12
const FUNDIDO_CAPA := 6.0
## ánimo → [acordes posibles, notas posibles (índices), segundos entre notas (mín, máx)]
const ANIMOS := {
	"base": [[0, 1, 2, 3], [0, 1, 2, 3, 4, 5, 6, 7], Vector2(1.6, 5.0)],
	"brillante": [[0, 2, 3, 5], [3, 4, 5, 6, 7, 8, 9, 10], Vector2(1.0, 3.5)],
	"suave": [[1, 2, 4], [0, 1, 2, 3, 4], Vector2(3.5, 8.0)],
	"grave": [[1, 4, 5], [0, 1, 2, 3, 11], Vector2(2.5, 6.5)],
}

var paquete := ""
var animo := "base"
var volumen_db := -14.0
var sonando := false
var _capas: Array = []
var _notas: Array = []
var _capa_a: AudioStreamPlayer
var _capa_b: AudioStreamPlayer
var _voces: Array[AudioStreamPlayer] = []
var _capa_actual := -1
var _reloj_capa: Timer
var _reloj_nota: Timer


func _ready() -> void:
	_capa_a = AudioStreamPlayer.new()
	_capa_b = AudioStreamPlayer.new()
	add_child(_capa_a)
	add_child(_capa_b)
	for i in 4:
		var v := AudioStreamPlayer.new()
		add_child(v)
		_voces.append(v)
	_reloj_capa = Timer.new()
	_reloj_capa.one_shot = true
	_reloj_capa.timeout.connect(_siguiente_capa)
	add_child(_reloj_capa)
	_reloj_nota = Timer.new()
	_reloj_nota.one_shot = true
	_reloj_nota.timeout.connect(_nota)
	add_child(_reloj_nota)


func cargar(p: String) -> bool:
	if p == paquete and not _capas.is_empty():
		return true
	paquete = p
	_capas.clear()
	_notas.clear()
	for i in CAPAS:
		var s = load("res://sonidos/amb_%s_capa%d.ogg" % [p, i])
		if s:
			_capas.append(s)
	for i in NOTAS:
		var s = load("res://sonidos/amb_%s_nota%d.ogg" % [p, i])
		if s:
			_notas.append(s)
	return not _capas.is_empty()


func iniciar(p_animo: String) -> void:
	animo = p_animo if ANIMOS.has(p_animo) else "base"
	if sonando:
		return
	sonando = true
	_siguiente_capa()
	_reloj_nota.start(randf_range(0.8, 2.0))


func cambiar_animo(p_animo: String) -> void:
	if p_animo == animo or not ANIMOS.has(p_animo):
		return
	animo = p_animo
	if sonando:
		_siguiente_capa()   # el nuevo ánimo se nota enseguida, con fundido


func parar(fundido := 0.6) -> void:
	sonando = false
	_reloj_capa.stop()
	_reloj_nota.stop()
	for p in [_capa_a, _capa_b] + _voces:
		if p.playing:
			var t := create_tween()
			t.tween_property(p, "volume_db", -60.0, fundido)
			t.tween_callback(p.stop)


func poner_volumen(db: float) -> void:
	volumen_db = db
	if _capa_a.playing:
		_capa_a.volume_db = db


func _siguiente_capa() -> void:
	if not sonando or _capas.is_empty():
		return
	var posibles: Array = ANIMOS[animo][0].filter(func(i): return i < _capas.size() and i != _capa_actual)
	if posibles.is_empty():
		posibles = [0]
	_capa_actual = posibles.pick_random()
	var vieja := _capa_a
	_capa_a = _capa_b
	_capa_b = vieja
	if vieja.playing:
		var t := create_tween()
		t.tween_property(vieja, "volume_db", -60.0, FUNDIDO_CAPA)
		t.tween_callback(vieja.stop)
	_capa_a.stream = _capas[_capa_actual]
	_capa_a.volume_db = -40.0
	_capa_a.play()
	create_tween().tween_property(_capa_a, "volume_db", volumen_db, FUNDIDO_CAPA * 0.8)
	# Las capas duran 24 s y se apagan solas al final: la siguiente entra antes.
	_reloj_capa.start(randf_range(13.0, 17.0))


func _nota() -> void:
	if not sonando or _notas.is_empty():
		return
	var conf: Array = ANIMOS[animo]
	var cuantas := 1 if randf() < 0.75 else 2   # a veces dos notas casi juntas
	for k in cuantas:
		var libre: AudioStreamPlayer = _voces[0]
		for v in _voces:
			if not v.playing:
				libre = v
				break
		var i: int = conf[1].filter(func(x): return x < _notas.size()).pick_random()
		libre.stream = _notas[i]
		libre.volume_db = volumen_db - randf_range(2.0, 9.0)
		if k == 1:
			await get_tree().create_timer(randf_range(0.15, 0.45)).timeout
			if not sonando:
				return
		libre.play()
	var r: Vector2 = conf[2]
	_reloj_nota.start(randf_range(r.x, r.y))
