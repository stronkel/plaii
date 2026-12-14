class_name Tirones
extends Node
## Registro de tirones: cada fotograma que tarda más de UMBRAL_MS se apunta en tirones.log (junto a
## los datos de Plaii) con lo que Plaii estaba haciendo en ese fotograma y cuánto tardó cada cosa.
## Sirve para saber, en el equipo de cada uno (NAS, Steam, Deck…), qué es lo que traba.
## Si en la lista no sale nada, el tiempo se fue en dibujar o en el propio motor.

const UMBRAL_MS := 90
const MINIMO_US := 2000          # lo que tarda menos de 2 ms no se apunta
const MAX_LINEAS := 400

static var _ops: Array = []      # [nombre, µs] del fotograma en curso
static var _seccion := ""

var _ultimo := 0
var _lineas := 0
var _arranque := 0


static func t() -> int:
	return Time.get_ticks_usec()


static func fin(nombre: String, desde: int) -> void:
	var d := Time.get_ticks_usec() - desde
	if d >= MINIMO_US and _ops.size() < 40:
		_ops.append([nombre, d])


static func seccion(nombre: String) -> void:
	_seccion = nombre


static func ruta() -> String:
	return Datos.u("tirones.log")


func _ready() -> void:
	process_priority = 1000   # el último del fotograma: mide todo lo de antes
	_arranque = Time.get_ticks_msec()
	var f := FileAccess.open(ruta(), FileAccess.WRITE)
	if f:
		f.store_line("# Plaii %s · %s · %s · %s" % [ProjectSettings.get_setting("plaii/version_publica", "?"),
			OS.get_name(), RenderingServer.get_video_adapter_name(), Time.get_datetime_string_from_system()])
		f.close()


func _process(_delta: float) -> void:
	var ahora := Time.get_ticks_msec()
	var paso := ahora - _ultimo if _ultimo > 0 else 0
	_ultimo = ahora
	if paso >= UMBRAL_MS and _lineas < MAX_LINEAS:
		_lineas += 1
		var ops := _ops.duplicate()
		ops.sort_custom(func(a, b): return a[1] > b[1])
		var texto := "%7.1f s · %4d ms · %s · " % [(ahora - _arranque) / 1000.0, paso, _seccion]
		if ops.is_empty():
			texto += "(dibujo o motor)"
		else:
			texto += ", ".join(ops.slice(0, 8).map(func(o): return "%s %.0f ms" % [o[0], o[1] / 1000.0]))
		var f := FileAccess.open(ruta(), FileAccess.READ_WRITE)
		if f:
			f.seek_end()
			f.store_line(texto)
			f.close()
	_ops.clear()
