class_name Jugadores
## Qué mando es cada jugador (multijugador local, sea cual sea la consola emulada).
## Por defecto todos los mandos llevan al jugador 1 (cómodo con la Deck y un mando externo).
## En Mandos → «Cambiar orden» cada mando pulsa L + R y se queda con su número; desde entonces
## cada mando de la lista es un jugador. El orden es de este dispositivo y se recuerda por mando.

const MAX := 4
const COLORES := [Color("#e5484d"), Color("#2f7fe0"), Color("#e0a42f"), Color("#2fa36b")]

## El teclado y los controles táctiles son siempre del jugador 1.

## Pruebas automáticas: mandos simulados {dispositivo: [nombre, guid]} (sin mandos de verdad).
static var simulados := {}


static func conectados() -> Array:
	return simulados.keys() if not simulados.is_empty() else Array(Input.get_connected_joypads())


static func _guid(d: int) -> String:
	return simulados[d][1] if simulados.has(d) else Input.get_joy_guid(d)

## Clave estable de un mando: su GUID y, si hay dos iguales, cuál de ellos (por orden de conexión).
static func clave(dispositivo: int) -> String:
	var guid := _guid(dispositivo)
	var n := 0
	for d in conectados():
		if d == dispositivo:
			break
		if _guid(d) == guid:
			n += 1
	return "%s#%d" % [guid, n]


static func orden() -> Array:
	var o = Config.obtener(["interfaz", "orden_mandos"], [])
	return o if typeof(o) == TYPE_ARRAY else []


static func poner_orden(claves: Array) -> void:
	Config.poner(["interfaz", "orden_mandos"], claves.slice(0, MAX))
	Config.guardar()


static func multijugador() -> bool:
	return not orden().is_empty()


## Jugador (0 = jugador 1) de un mando. Los que no están en el orden van al jugador 1.
static func jugador_de(dispositivo: int) -> int:
	var i := orden().find(clave(dispositivo))
	return i if i >= 0 else 0


## Mando de cada jugador ahora mismo: [[dispositivos del J1], [J2], …].
static func por_jugador() -> Array:
	var res := []
	for i in MAX:
		res.append([])
	for d in conectados():
		res[jugador_de(d)].append(d)
	return res


## Cuántos jugadores hay con mando (para el juego: puertos a rellenar).
static func cuantos() -> int:
	var n := 1
	for d in conectados():
		n = maxi(n, jugador_de(d) + 1)
	return n


static func nombre_mando(dispositivo: int) -> String:
	var n: String = simulados[dispositivo][0] if simulados.has(dispositivo) else Input.get_joy_name(dispositivo).strip_edges()
	return n if n != "" else "Mando %d" % (dispositivo + 1)
