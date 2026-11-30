class_name MandoPC
extends Node
## Juegos de PC sin soporte de mando (Windows clásico): mientras el juego está abierto, Plaii convierte
## el mando en teclado y ratón con el esquema «PC» de Mandos (editable sobre el dibujo del teclado):
##   stick izquierdo → W A S D · stick derecho → ratón · cruceta → flechas · el resto, según el perfil
##   (por defecto A Espacio, B Ctrl, X E, Y R, View Tab, Start Esc, RT clic, LT clic derecho,
##    LB/RB rueda, L3 Shift, R3 botón lateral).

const VELOCIDAD_RATON := 1500.0
const ZONA_MUERTA := 0.22
const UMBRAL_WASD := 0.45

var sistema: Object
var activo := false
var _mapa := {}            # botón físico → acción PC
var _pulsados := {}        # botón físico → bool
var _teclas := {}          # nombre de tecla mantenida (wasd, flechas) → bool
var _resto := Vector2.ZERO
var mandos_prueba: Array = []
var enviado: Array = []    # pruebas: lo enviado


static func disponible() -> bool:
	return MandoTeclado.disponible()


## Por juego (Start → Opciones del juego): en Windows clásico, sí por defecto; en GOG, no.
static func usar_en(sistema_id: String, juego: Dictionary) -> bool:
	var d := AjustesJuego.de(sistema_id, juego)
	if not d.has("mando_pc"):
		return sistema_id == "windows"
	return str(d.mando_pc) == "si"


func empezar() -> bool:
	if not disponible() and mandos_prueba.is_empty():
		return false
	if sistema == null and ClassDB.class_exists("EntradaSistema"):
		sistema = ClassDB.instantiate("EntradaSistema")
	if Input.has_method("set_ignore_joypad_on_unfocused_application"):
		Input.call("set_ignore_joypad_on_unfocused_application", false)
	_mapa = Mandos.perfil("pc", Mandos.tipo_activo)
	_pulsados.clear()
	_teclas.clear()
	activo = true
	return true


func parar() -> void:
	if not activo:
		return
	for b in _pulsados:
		if _pulsados[b]:
			_accion(_mapa.get(b, -1), false)
	for t in _teclas:
		if _teclas[t]:
			_tecla(t, false)
	_pulsados.clear()
	_teclas.clear()
	activo = false


func _process(delta: float) -> void:
	if not activo:
		return
	var mandos: Array = mandos_prueba if not mandos_prueba.is_empty() else Input.get_connected_joypads()
	if mandos.is_empty():
		return
	for b in _mapa:
		var ahora := false
		for d in mandos:
			ahora = ahora or _pulsado(d, b)
		if ahora != _pulsados.get(b, false):
			_pulsados[b] = ahora
			_accion(_mapa[b], ahora)
	var izq := Vector2.ZERO
	var der := Vector2.ZERO
	var cruz := {"arriba": false, "abajo": false, "izquierda": false, "derecha": false}
	for d in mandos:
		var v := Vector2(Input.get_joy_axis(d, JOY_AXIS_LEFT_X), Input.get_joy_axis(d, JOY_AXIS_LEFT_Y))
		if v.length() > izq.length():
			izq = v
		var w := Vector2(Input.get_joy_axis(d, JOY_AXIS_RIGHT_X), Input.get_joy_axis(d, JOY_AXIS_RIGHT_Y))
		if w.length() > der.length():
			der = w
		cruz.arriba = cruz.arriba or Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_UP)
		cruz.abajo = cruz.abajo or Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_DOWN)
		cruz.izquierda = cruz.izquierda or Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_LEFT)
		cruz.derecha = cruz.derecha or Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_RIGHT)
	# Stick izquierdo → W A S D (mantenidas mientras el stick pase del umbral).
	_mantener("w", izq.y < -UMBRAL_WASD)
	_mantener("s", izq.y > UMBRAL_WASD)
	_mantener("a", izq.x < -UMBRAL_WASD)
	_mantener("d", izq.x > UMBRAL_WASD)
	for t in cruz:
		_mantener(t, cruz[t])
	# Stick derecho → ratón.
	if der.length() > ZONA_MUERTA:
		var f := (der.length() - ZONA_MUERTA) / (1.0 - ZONA_MUERTA)
		_resto += der.normalized() * f * f * VELOCIDAD_RATON * delta
		var paso := Vector2i(int(_resto.x), int(_resto.y))
		if paso != Vector2i.ZERO:
			if sistema:
				sistema.mover_raton(paso.x, paso.y)
			_resto -= Vector2(paso)


func _pulsado(d: int, b: int) -> bool:
	if b == Mandos.GATILLO_IZQ:
		return Input.get_joy_axis(d, JOY_AXIS_TRIGGER_LEFT) > 0.5
	if b == Mandos.GATILLO_DER:
		return Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT) > 0.5
	return Input.is_joy_button_pressed(d, b)


func _mantener(tecla: String, si: bool) -> void:
	if si != _teclas.get(tecla, false):
		_teclas[tecla] = si
		_tecla(tecla, si)


func _accion(accion: int, pulsada: bool) -> void:
	var e: Array = Mandos.PC_ENVIA.get(accion, [])
	if e.is_empty():
		return
	match e[0]:
		"tecla":
			_tecla(str(e[1]), pulsada)
		"raton":
			enviado.append(["raton", e[1], pulsada])
			if sistema:
				sistema.boton_raton(int(e[1]), pulsada)
		"rueda":
			if pulsada:
				enviado.append(["rueda", e[1]])
				if sistema:
					sistema.rueda(int(e[1]))


func _tecla(nombre: String, pulsada: bool) -> void:
	enviado.append(["tecla", nombre, pulsada])
	if sistema:
		sistema.tecla(nombre, pulsada)
