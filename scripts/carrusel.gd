class_name Carrusel
extends Control
## Fila horizontal de tarjetas en bucle: la seleccionada va a la izquierda (tras la anterior,
## que asoma) y al llegar al final se vuelve al principio. Las que dan la vuelta saltan sin animar.

const TAM := Vector2(240, 240)
const HUECO := 26
const X_SELECCION := 96.0
const DURACION := 0.22

signal pulsada(indice: int, ya_seleccionada: bool)

var tarjetas: Array = []
var seleccion := 0
var activo := true

var _tweens: Dictionary = {}   # Tarjeta -> Tween


func _init() -> void:
	custom_minimum_size.y = TAM.y * 1.25
	clip_contents = false
	resized.connect(_colocar.bind(false))


func limpiar() -> void:
	for t in tarjetas:
		t.queue_free()
	tarjetas.clear()
	_tweens.clear()
	seleccion = 0


func agregar(t: Tarjeta) -> void:
	t.escala_seleccion = 1.14
	Tema.clicable(t, _al_pulsar.bind(tarjetas.size()))
	add_child(t)
	tarjetas.append(t)


func vacio() -> bool:
	return tarjetas.is_empty()


func terminar() -> void:
	seleccion = clampi(seleccion, 0, maxi(tarjetas.size() - 1, 0))
	_colocar(false)
	activar(activo)


func activar(si: bool) -> void:
	activo = si
	if vacio():
		return
	tarjetas[seleccion].seleccionar(si)
	modulate.a = 1.0 if si else 0.75


func mover(paso: int) -> void:
	if tarjetas.size() < 2:
		return
	tarjetas[seleccion].seleccionar(false)
	seleccion = wrapi(seleccion + paso, 0, tarjetas.size())
	tarjetas[seleccion].seleccionar(true)
	_colocar(true)


func _al_pulsar(i: int) -> void:
	var ya := i == seleccion and activo
	if i != seleccion:
		tarjetas[seleccion].seleccionar(false)
		seleccion = i
		tarjetas[seleccion].seleccionar(activo)
		_colocar(true)
	pulsada.emit(i, ya)


## Posición relativa a la seleccionada: -1 (asoma a la izquierda), 0, 1, 2… dando la vuelta.
func _relativa(k: int) -> int:
	var n := tarjetas.size()
	if n <= 2:
		return k - seleccion
	return wrapi(k - seleccion, -1, n - 1)


func _colocar(animar: bool) -> void:
	var y := (size.y - TAM.y) / 2.0
	var ancho := TAM.x + HUECO
	for k in tarjetas.size():
		var t: Tarjeta = tarjetas[k]
		var rel := _relativa(k)
		var destino := Vector2(X_SELECCION + rel * ancho + (18.0 if rel > 0 else 0.0), y)
		var visible_ahora := destino.x > -ancho * 1.2 and destino.x < size.x + ancho
		if _tweens.has(t):
			_tweens[t].kill()
		var salto := absf(destino.x - t.position.x) > ancho * 1.5
		if not animar or salto or not t.visible:
			t.position = destino
		else:
			var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(t, "position", destino, DURACION)
			_tweens[t] = tw
		t.visible = visible_ahora
		t.modulate.a = 0.55 if rel < 0 else 1.0
