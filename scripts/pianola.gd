class_name Pianola
extends Node
## «Pianola»: piano generativo de Plaii. Nunca suena igual, pero suena a música: tonalidad,
## progresiones de acordes (pop y jazz suave), mano izquierda con varios acompañamientos y una
## melodía por frases que repite y varía sus motivos, con dinámica y tiempo «humanos» y reverb.
## Muestras propias (herramientas/generar_pianola.py: sonidos/pianola_NN.ogg cada 3 semitonos;
## las notas de en medio, con pitch_scale).
## Misma forma de uso que tenía el ambiente: cargar(), iniciar(), parar(), poner_volumen(), sonando.

const MUESTRAS := [36, 39, 42, 45, 48, 51, 54, 57, 60, 63, 66, 69, 72, 75, 78, 81, 84]
const VOCES := 16
const BUS := "Pianola"

const ESCALA := [0, 2, 4, 5, 7, 9, 11]
const ACORDES := {
	"maj7": [0, 4, 7, 11], "m7": [0, 3, 7, 10], "7": [0, 4, 7, 10], "sus": [0, 5, 7, 10],
	"add9": [0, 4, 7, 14], "m9": [0, 3, 7, 10, 14], "6": [0, 4, 7, 9],
}
## Progresiones en grados (semitonos desde la tónica) y tipo de acorde; cada acorde dura 2 compases.
const PROGRESIONES := [
	[[0, "maj7"], [9, "m7"], [5, "maj7"], [7, "7"]],
	[[2, "m7"], [7, "7"], [0, "maj7"], [0, "6"]],
	[[0, "add9"], [4, "m7"], [9, "m9"], [5, "maj7"]],
	[[5, "maj7"], [7, "sus"], [4, "m7"], [9, "m7"]],
	[[9, "m9"], [5, "maj7"], [0, "add9"], [7, "sus"]],
	[[0, "maj7"], [5, "maj7"], [2, "m7"], [7, "7"]],
]
const TONOS := [0, 5, 7, 2, 10, 3]    # C, F, G, D, Bb, Eb (desde C)
## Ritmos de motivo (posiciones de corchea dentro de los 2 compases del acorde, 0–15).
const RITMOS := [[0, 3, 4, 6], [2, 4, 7, 8], [0, 6, 8, 10, 12], [4, 6, 7], [0, 2, 3, 8, 11], [1, 4, 8, 9, 12], [0, 8, 12]]

var sonando := false
var volumen_db := -14.0
var paquete := "pianola"

var _muestras := {}
var _voces: Array[AudioStreamPlayer] = []
var _siguiente_voz := 0
var _bpm := 70.0
var _acum := 0.0
var _paso := 0               # corchea dentro del acorde (0–15)
var _acorde := 0             # índice en la progresión
var _vueltas := 0
var _tono := 0
var _progresion: Array = PROGRESIONES[0]
var _patron_izq := "balada"
var _ritmo: Array = []
var _ritmo_previo: Array = []
var _melodia := 76
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_preparar_bus()
	for i in VOCES:
		var v := AudioStreamPlayer.new()
		v.bus = BUS
		add_child(v)
		_voces.append(v)
	set_process(false)


func _preparar_bus() -> void:
	if AudioServer.get_bus_index(BUS) >= 0:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, BUS)
	AudioServer.set_bus_send(i, "Master")
	var rev := AudioEffectReverb.new()
	rev.room_size = 0.62
	rev.damping = 0.55
	rev.spread = 0.8
	rev.wet = 0.26
	rev.dry = 0.85
	rev.predelay_msec = 18.0
	AudioServer.add_bus_effect(i, rev)


## Compatibilidad con el antiguo ambiente: siempre hay piano.
func cargar(_p: String) -> bool:
	if _muestras.is_empty():
		for m in MUESTRAS:
			var s = load("res://sonidos/pianola_%d.ogg" % m)
			if s:
				_muestras[m] = s
	return not _muestras.is_empty()


func iniciar(_animo := "") -> void:
	if sonando or not cargar(""):
		return
	sonando = true
	_nueva_pieza()
	_acum = 0.0
	set_process(true)


func cambiar_animo(_animo: String) -> void:
	pass   # una sola pieza para toda la app


func parar(fundido := 0.6) -> void:
	sonando = false
	set_process(false)
	for v in _voces:
		if v.playing:
			var t := create_tween()
			t.tween_property(v, "volume_db", -60.0, fundido)
			t.tween_callback(v.stop)


func poner_volumen(db: float) -> void:
	volumen_db = db


# ---------- Composición ----------

func _nueva_pieza() -> void:
	_tono = TONOS[_rng.randi() % TONOS.size()]
	_bpm = _rng.randf_range(64.0, 78.0)
	_progresion = PROGRESIONES[_rng.randi() % PROGRESIONES.size()]
	_acorde = 0
	_paso = 0
	_vueltas = 0
	_nuevo_acorde()


func _nuevo_acorde() -> void:
	_patron_izq = ["balada", "arpegio", "bloque", "balada", "arpegio"][_rng.randi() % 5]
	# Motivo: en los acordes pares se inventa, en los impares se repite (eso da forma de frase).
	if _acorde % 2 == 0 or _ritmo_previo.is_empty():
		_ritmo = [] if _rng.randf() < 0.18 else RITMOS[_rng.randi() % RITMOS.size()].duplicate()
		_ritmo_previo = _ritmo
	else:
		_ritmo = _ritmo_previo.duplicate()
		if _rng.randf() < 0.3 and _ritmo.size() > 2:
			_ritmo.pop_back()   # variación: la frase respira al final


func _process(delta: float) -> void:
	var corchea := 60.0 / _bpm / 2.0
	_acum += delta
	while _acum >= corchea:
		_acum -= corchea
		_tick()


func _tick() -> void:
	var grado: int = _progresion[_acorde][0]
	var tipo: String = _progresion[_acorde][1]
	var raiz := 48 + _tono + grado
	if raiz > 55:
		raiz -= 12
	var notas_acorde: Array = ACORDES[tipo].map(func(x): return raiz + x)
	_izquierda(_paso, raiz, notas_acorde)
	if _paso in _ritmo:
		_derecha(_paso, notas_acorde)
	_paso += 1
	if _paso >= 16:
		_paso = 0
		_acorde += 1
		if _acorde >= _progresion.size():
			_acorde = 0
			_vueltas += 1
			# Cada pocas vueltas, otra progresión; de vez en cuando, otro tono (como una pieza nueva).
			if _vueltas % 2 == 0:
				_progresion = PROGRESIONES[_rng.randi() % PROGRESIONES.size()]
			if _vueltas % 4 == 0 and _rng.randf() < 0.6:
				_tono = TONOS[_rng.randi() % TONOS.size()]
				_bpm = clampf(_bpm + _rng.randf_range(-5, 5), 62, 80)
		_nuevo_acorde()


func _izquierda(p: int, raiz: int, acorde: Array) -> void:
	var voz: Array = acorde.slice(1).map(func(x): return x + 12 if x < raiz + 7 else x)   # tercera, quinta, séptima arriba
	match _patron_izq:
		"balada":
			if p == 0:
				_tocar(raiz - 12 if raiz >= 46 else raiz, 0.62)
				_tocar(raiz + 7, 0.4, 0.03)
			elif p == 4 or p == 12:
				for n in voz.slice(0, 3):
					_tocar(n, 0.34, _rng.randf_range(0.0, 0.03))
			elif p == 8:
				_tocar(raiz + 7 - 12 if raiz + 7 >= 48 else raiz + 7, 0.45)
		"arpegio":
			if p % 2 == 0:
				var serie: Array = [raiz - 12, raiz - 5, raiz, voz[0], voz[1], voz[0], raiz, raiz - 5]
				_tocar(serie[(p / 2) % serie.size()], 0.38 if p != 0 else 0.55)
		"bloque":
			if p == 0 or p == 8:
				_tocar(raiz - 12 if raiz >= 46 else raiz, 0.55)
			if p == 2 or p == 10:
				for n in voz.slice(0, 3):
					_tocar(n, 0.3, _rng.randf_range(0.0, 0.025))


func _derecha(p: int, acorde: Array) -> void:
	var fuerte := p % 4 == 0
	# Paseo por la escala; en tiempos fuertes, a la nota del acorde más cercana.
	var escala: Array = []
	for o in [60, 72, 84]:
		for g in ESCALA:
			escala.append(o + _tono + g)
	var objetivo: int = _melodia + [-4, -2, -1, 1, 2, 3, 5][_rng.randi() % 7]
	objetivo = clampi(objetivo, 67, 86)
	var candidatas: Array = escala
	if fuerte:
		candidatas = []
		for n in acorde:
			for o in [12, 24, 36]:
				candidatas.append(n + o)
	var mejor: int = candidatas[0]
	for n in candidatas:
		if absi(n - objetivo) < absi(mejor - objetivo):
			mejor = n
	_melodia = mejor
	var fuerza := (0.62 if fuerte else 0.48) + _rng.randf_range(-0.08, 0.08)
	_tocar(_melodia, fuerza, _rng.randf_range(0.0, 0.025))
	# A veces, una tercera por debajo (dulce) en los tiempos fuertes.
	if fuerte and _rng.randf() < 0.25:
		_tocar(_melodia - 4 if (_melodia - 4 - _tono) % 12 in [0, 4, 7] else _melodia - 3, fuerza * 0.6, 0.01)


## Nota MIDI con fuerza 0–1 y un pequeño retraso (humano).
func _tocar(midi: int, fuerza: float, retraso := 0.0) -> void:
	if not sonando:
		return
	if retraso > 0.0:
		await get_tree().create_timer(retraso).timeout
		if not sonando:
			return
	var base: int = MUESTRAS[0]
	for m in MUESTRAS:
		if absi(m - midi) <= absi(base - midi):
			base = m
	var s = _muestras.get(base)
	if s == null:
		return
	var v := _voces[_siguiente_voz]
	_siguiente_voz = (_siguiente_voz + 1) % VOCES
	v.stream = s
	v.pitch_scale = pow(2.0, (midi - base) / 12.0)
	v.volume_db = volumen_db + linear_to_db(clampf(fuerza, 0.05, 1.0)) + 2.0
	v.play()
