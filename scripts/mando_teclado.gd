class_name MandoTeclado
extends Node
## Con una app de Media abierta (Netflix, YouTube… en el navegador a pantalla completa), Plaii sigue
## leyendo el mando y lo convierte en teclado y ratón del sistema, para no quedarse «vendido»:
##   cruceta → flechas (con repetición) · A → clic izquierdo (Intro en las de tele) · B → Atrás · X → pausa (espacio) · Y → pantalla completa (F)
##   LB/RB → elemento anterior/siguiente (Mayús+Tab / Tab) · stick izquierdo → ratón · RT o R3 → clic
##   LT → clic derecho · stick derecho → desplazar · View+Start (1 s) o Home → cerrar y volver a Plaii.
## En YouTube se abre su interfaz de tele, que se maneja entera con flechas, Intro y Atrás.

signal cerrar_pedido

const REPETIR_PRIMERO := 0.4
const REPETIR_CADA := 0.09
const VELOCIDAD_RATON := 1400.0   # píxeles por segundo con el stick a tope
const ZONA_MUERTA := 0.2

var sistema: Object                # EntradaSistema (extensión)
var atras := "atras"               # tecla de B: «atras» (navegador) o «escape» (interfaz de tele)
## En las webs normales (Netflix, Prime…) A es clic izquierdo donde está el puntero (stick izquierdo):
## no tienen un foco que se mueva con flechas. En las de tele (YouTube TV) A es Intro.
var a_es_clic := true
var activo := false
var _pulsados := {}                # botón Godot → bool (para detectar flancos)
var _dir := Vector2i.ZERO
var _rep := 0.0
var _resto_raton := Vector2.ZERO
var _resto_rueda := 0.0
var _cerrar_t := 0.0
var mandos_prueba: Array = []      # pruebas sin mando de verdad


static func disponible() -> bool:
	return ClassDB.class_exists("EntradaSistema") and OS.get_name() in ["Windows", "Linux", "FreeBSD"]


func empezar(tecla_atras := "atras", p_a_es_clic := true) -> bool:
	a_es_clic = p_a_es_clic
	if not disponible():
		return false
	if sistema == null:
		sistema = ClassDB.instantiate("EntradaSistema")
	if not sistema.disponible():
		return false
	atras = tecla_atras
	# El mando se sigue leyendo aunque la ventana activa sea la del navegador.
	if Input.has_method("set_ignore_joypad_on_unfocused_application"):
		Input.call("set_ignore_joypad_on_unfocused_application", false)
	_pulsados.clear()
	_dir = Vector2i.ZERO
	_cerrar_t = 0.0
	activo = true
	return true


func parar() -> void:
	if activo and sistema:
		for b in _pulsados:
			if _pulsados[b]:
				_soltar(b)
	_pulsados.clear()
	activo = false


func _process(delta: float) -> void:
	if not activo:
		return
	var mandos: Array = mandos_prueba if not mandos_prueba.is_empty() else Input.get_connected_joypads()
	if mandos.is_empty():
		return
	# Botones: el que esté pulsado en cualquier mando.
	for b in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER,
			JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_RIGHT_STICK, Mandos.GATILLO_IZQ, Mandos.GATILLO_DER]:
		var ahora := false
		for d in mandos:
			ahora = ahora or _pulsado(d, b)
		var antes: bool = _pulsados.get(b, false)
		if ahora != antes:
			_pulsados[b] = ahora
			if ahora:
				_pulsar(b)
			else:
				_soltar(b)
	# View + Start un segundo: cerrar (por si Home lo coge el sistema, como la Xbox Game Bar).
	var los_dos := false
	for d in mandos:
		los_dos = los_dos or (Input.is_joy_button_pressed(d, JOY_BUTTON_BACK) and Input.is_joy_button_pressed(d, JOY_BUTTON_START))
	_cerrar_t = _cerrar_t + delta if los_dos else 0.0
	if _cerrar_t > 1.0:
		_cerrar_t = -100.0
		cerrar_pedido.emit()
	# Cruceta → flechas, con repetición al mantener.
	var dir := Vector2i.ZERO
	var raton := Vector2.ZERO
	var rueda := 0.0
	for d in mandos:
		if Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_UP): dir.y = -1
		elif Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_DOWN): dir.y = 1
		if Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_LEFT): dir.x = -1
		elif Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_RIGHT): dir.x = 1
		var izq := Vector2(Input.get_joy_axis(d, JOY_AXIS_LEFT_X), Input.get_joy_axis(d, JOY_AXIS_LEFT_Y))
		if izq.length() > raton.length():
			raton = izq
		var der := Input.get_joy_axis(d, JOY_AXIS_RIGHT_Y)
		if absf(der) > absf(rueda):
			rueda = der
	if dir.y != 0:
		dir.x = 0
	if dir != _dir:
		_dir = dir
		_rep = REPETIR_PRIMERO
		_flecha(dir)
	elif dir != Vector2i.ZERO:
		_rep -= delta
		if _rep <= 0.0:
			_rep = REPETIR_CADA
			_flecha(dir)
	# Stick izquierdo → ratón (curva suave para afinar con poco recorrido).
	if raton.length() > ZONA_MUERTA:
		var fuerza := (raton.length() - ZONA_MUERTA) / (1.0 - ZONA_MUERTA)
		_resto_raton += raton.normalized() * fuerza * fuerza * VELOCIDAD_RATON * delta
		var paso := Vector2i(int(_resto_raton.x), int(_resto_raton.y))
		if paso != Vector2i.ZERO:
			sistema.mover_raton(paso.x, paso.y)
			_resto_raton -= Vector2(paso)
	# Stick derecho → rueda.
	if absf(rueda) > ZONA_MUERTA * 2:
		_resto_rueda += -rueda * 12.0 * delta
		var pasos := int(_resto_rueda)
		if pasos != 0:
			sistema.rueda(pasos)
			_resto_rueda -= pasos
	else:
		_resto_rueda = 0.0


func _pulsado(d: int, b: int) -> bool:
	if b == Mandos.GATILLO_IZQ:
		return Input.get_joy_axis(d, JOY_AXIS_TRIGGER_LEFT) > 0.5
	if b == Mandos.GATILLO_DER:
		return Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT) > 0.5
	return Input.is_joy_button_pressed(d, b)


func _flecha(dir: Vector2i) -> void:
	var t := ""
	if dir.y < 0: t = "arriba"
	elif dir.y > 0: t = "abajo"
	elif dir.x < 0: t = "izquierda"
	elif dir.x > 0: t = "derecha"
	if t != "":
		sistema.tecla(t, true)
		sistema.tecla(t, false)


func _pulsar(b: int) -> void:
	match b:
		JOY_BUTTON_A:
			if a_es_clic:
				sistema.boton_raton(1, true)
			else:
				sistema.tecla("intro", true)
		JOY_BUTTON_B: sistema.tecla(atras, true)
		JOY_BUTTON_X: sistema.tecla("espacio", true)
		JOY_BUTTON_Y: sistema.tecla("f", true)
		JOY_BUTTON_LEFT_SHOULDER:
			sistema.tecla("shift", true)
			sistema.tecla("tab", true)
		JOY_BUTTON_RIGHT_SHOULDER: sistema.tecla("tab", true)
		JOY_BUTTON_RIGHT_STICK, Mandos.GATILLO_DER: sistema.boton_raton(1, true)
		Mandos.GATILLO_IZQ: sistema.boton_raton(2, true)


func _soltar(b: int) -> void:
	match b:
		JOY_BUTTON_A:
			if a_es_clic:
				sistema.boton_raton(1, false)
			else:
				sistema.tecla("intro", false)
		JOY_BUTTON_B: sistema.tecla(atras, false)
		JOY_BUTTON_X: sistema.tecla("espacio", false)
		JOY_BUTTON_Y: sistema.tecla("f", false)
		JOY_BUTTON_LEFT_SHOULDER:
			sistema.tecla("tab", false)
			sistema.tecla("shift", false)
		JOY_BUTTON_RIGHT_SHOULDER: sistema.tecla("tab", false)
		JOY_BUTTON_RIGHT_STICK, Mandos.GATILLO_DER: sistema.boton_raton(1, false)
		Mandos.GATILLO_IZQ: sistema.boton_raton(2, false)
