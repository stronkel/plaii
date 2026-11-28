class_name ListaVertical
extends Control
## Columna vertical de tarjetas (estilo XMB): la seleccionada, grande y centrada; las demás,
## pequeñas y cada vez más transparentes por encima y por debajo. Animada al moverse.

const GRANDE := 250.0
const ESCALA_PEQUENA := 0.46
const HUECO := 18.0
const VISIBLES := 3          # tarjetas pequeñas visibles a cada lado
const DURACION := 0.2

var x_centro := 200.0
var horizontal := false      # vista «Carrusel»: la misma tira, de lado (estilo 3DS)
var y_centro := 200.0
var visibles := VISIBLES
signal pulsada(indice: int, ya_seleccionada: bool)

var tarjetas: Array = []
var seleccion := 0
var _tweens: Dictionary = {}


func _init() -> void:
	clip_contents = true
	resized.connect(_colocar.bind(false))


func limpiar() -> void:
	for t in tarjetas:
		t.queue_free()
	tarjetas.clear()
	_tweens.clear()
	seleccion = 0


func agregar(t: Tarjeta) -> void:
	t.escalar_al_seleccionar = false
	Tema.clicable(t, _al_pulsar.bind(tarjetas.size()))
	add_child(t)
	tarjetas.append(t)


func vacia() -> bool:
	return tarjetas.is_empty()


func terminar(indice: int = 0) -> void:
	seleccion = clampi(indice, 0, maxi(tarjetas.size() - 1, 0))
	for i in tarjetas.size():
		tarjetas[i].seleccionar(i == seleccion)
	_colocar(false)


func mover(paso: int) -> bool:
	var nueva := clampi(seleccion + paso, 0, tarjetas.size() - 1)
	if vacia() or nueva == seleccion:
		return false
	tarjetas[seleccion].seleccionar(false)
	seleccion = nueva
	tarjetas[seleccion].seleccionar(true)
	_colocar(true)
	return true


func _al_pulsar(i: int) -> void:
	var ya := i == seleccion
	if not ya:
		mover(i - seleccion)
	pulsada.emit(i, ya)


## Índices que están a la vista (para pedir solo esas imágenes).
func indices_visibles() -> Array:
	var res: Array = []
	for i in range(maxi(0, seleccion - visibles - 1), mini(tarjetas.size(), seleccion + visibles + 2)):
		res.append(i)
	return res


func _colocar(animar: bool) -> void:
	var centro_y := size.x / 2.0 if horizontal else size.y / 2.0
	var peq := GRANDE * ESCALA_PEQUENA
	for k in tarjetas.size():
		var t: Tarjeta = tarjetas[k]
		var rel := k - seleccion
		var distancia := absi(rel)
		var cy := centro_y
		if rel != 0:
			cy += signf(rel) * (GRANDE / 2.0 + HUECO + peq / 2.0 + (distancia - 1) * (peq + HUECO))
		var escala := 1.0 if rel == 0 else ESCALA_PEQUENA
		# Las pequeñas se alinean por abajo en horizontal (como una balda) y se centran en vertical.
		var destino := (Vector2(cy, y_centro + (t.tam.y * (1.0 - escala)) / 2.0) if horizontal else Vector2(x_centro, cy)) - t.tam / 2.0
		var alfa := 1.0 if rel == 0 else clampf(1.0 - distancia * (0.12 if horizontal else 0.22), 0.0, 1.0)
		var mostrar := distancia <= visibles
		if _tweens.has(t):
			_tweens[t].kill()
		if not animar or not t.visible or not mostrar:
			t.position = destino
			t.scale = Vector2.ONE * escala
			t.modulate.a = alfa
		else:
			var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(t, "position", destino, DURACION)
			tw.tween_property(t, "scale", Vector2.ONE * escala, DURACION)
			tw.tween_property(t, "modulate:a", alfa, DURACION)
			_tweens[t] = tw
		t.visible = mostrar
