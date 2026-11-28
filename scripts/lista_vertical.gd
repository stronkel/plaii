class_name ListaVertical
extends Control
## Columna vertical de tarjetas (estilo XMB): la seleccionada, grande y centrada; las demás,
## pequeñas y cada vez más transparentes por encima y por debajo. Animada al moverse.
## Virtual: solo existen las tarjetas cerca de la seleccionada (con 3000 juegos hay ~10 nodos de
## tarjeta, no 3000). `fabrica(i)` crea la del índice i cuando hace falta.

const GRANDE := 250.0
const ESCALA_PEQUENA := 0.46
const HUECO := 18.0
const VISIBLES := 3          # tarjetas pequeñas visibles a cada lado
const DURACION := 0.2
const MARGEN := 2            # tarjetas de más a cada lado (entran ya colocadas)

var x_centro := 200.0
var horizontal := false      # vista «Carrusel»: la misma tira, de lado (estilo 3DS)
var y_centro := 200.0
var visibles := VISIBLES
signal pulsada(indice: int, ya_seleccionada: bool)
signal creada(indice: int, tarjeta: Tarjeta)

var tarjetas: Array = []     # tamaño = total; null donde no hay tarjeta creada
var seleccion := 0
var fabrica: Callable
var _tweens: Dictionary = {}


func _init() -> void:
	clip_contents = true
	resized.connect(_colocar.bind(false))


func limpiar() -> void:
	for t in tarjetas:
		if t != null and is_instance_valid(t):
			t.queue_free()
	tarjetas.clear()
	_tweens.clear()
	seleccion = 0


## Prepara `total` tarjetas virtuales y deja elegida la `indice`.
func preparar(total: int, p_fabrica: Callable, indice: int = 0) -> void:
	limpiar()
	fabrica = p_fabrica
	tarjetas.resize(total)
	tarjetas.fill(null)
	terminar(indice)


func vacia() -> bool:
	return tarjetas.is_empty()


func total() -> int:
	return tarjetas.size()


func terminar(indice: int = 0) -> void:
	seleccion = clampi(indice, 0, maxi(tarjetas.size() - 1, 0))
	_sincronizar()
	for i in tarjetas.size():
		if tarjetas[i] != null:
			tarjetas[i].seleccionar(i == seleccion)
	_colocar(false)


func mover(paso: int) -> bool:
	var nueva := clampi(seleccion + paso, 0, tarjetas.size() - 1)
	if vacia() or nueva == seleccion:
		return false
	if tarjetas[seleccion] != null:
		tarjetas[seleccion].seleccionar(false)
	seleccion = nueva
	_sincronizar()
	tarjetas[seleccion].seleccionar(true)
	_colocar(true)
	return true


## Crea las tarjetas que entran en la ventana y suelta las que salen.
func _sincronizar() -> void:
	if tarjetas.is_empty() or not fabrica.is_valid():
		return
	var desde := maxi(0, seleccion - visibles - MARGEN)
	var hasta := mini(tarjetas.size() - 1, seleccion + visibles + MARGEN)
	for i in tarjetas.size():
		var t = tarjetas[i]
		if t != null and (i < desde - MARGEN or i > hasta + MARGEN):
			if _tweens.has(t):
				_tweens[t].kill()
				_tweens.erase(t)
			t.queue_free()
			tarjetas[i] = null
	for i in range(desde, hasta + 1):
		if tarjetas[i] == null:
			var nueva: Tarjeta = fabrica.call(i)
			nueva.escalar_al_seleccionar = false
			nueva.visible = false    # se coloca sin animar la primera vez
			Tema.clicable(nueva, _al_pulsar.bind(i))
			add_child(nueva)
			tarjetas[i] = nueva
			creada.emit(i, nueva)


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
		if tarjetas[k] == null:
			continue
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
