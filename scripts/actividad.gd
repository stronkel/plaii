class_name Actividad
extends RefCounted
## Registro de partidas (juego, sistema, fecha, duración, dispositivo) del perfil actual (actividad.json).


static func cargar() -> Array:
	if not FileAccess.file_exists(Perfiles.archivo("actividad.json")):
		return []
	var datos = JSON.parse_string(FileAccess.get_file_as_string(Perfiles.archivo("actividad.json")))
	if typeof(datos) != TYPE_ARRAY:
		return []
	for r in datos:
		r.juego = Biblioteca.a_local(str(r.juego))
	return datos


static func registrar(sistema_id: String, juego: Dictionary, segundos: int) -> void:
	var registros := cargar()
	registros.append({
		"juego": juego.ruta,
		"sistema": sistema_id,
		"fecha": Time.get_datetime_string_from_system(),
		"segundos": segundos,
		"dispositivo": Config.nombre_dispositivo(),
	})
	var f := FileAccess.open(Perfiles.archivo("actividad.json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(registros.map(func(r):
			var c: Dictionary = r.duplicate()
			c.juego = Biblioteca.a_portable(str(r.juego))
			return c), "  "))


## Tiempo total, número de partidas y última fecha de un juego: { total, partidas, ultima }.
static func de_juego(sistema_id: String, ruta: String) -> Dictionary:
	var res := {"total": 0, "partidas": 0, "ultima": ""}
	for r in cargar():
		if r.sistema == sistema_id and r.juego == ruta:
			res.total += int(r.get("segundos", 0))
			res.partidas += 1
			if str(r.fecha) > res.ultima:
				res.ultima = str(r.fecha)
	return res


## «1 h 30 min», «12 min», «40 s»
static func duracion(segundos: int) -> String:
	if segundos < 60:
		return "%d s" % segundos
	if segundos < 3600:
		return "%d min" % (segundos / 60)
	return "%d h %d min" % [segundos / 3600, (segundos % 3600) / 60]


## Juegos jugados, del más reciente al más antiguo, sin repetir.
## Devuelve [{ sistema, ruta, ultima, total }] (total en segundos).
static func recientes(maximo: int) -> Array:
	var por_juego: Dictionary = {}
	for r in cargar():
		var clave: String = r.sistema + "|" + r.juego
		var previo: Dictionary = por_juego.get(clave, {"sistema": r.sistema, "ruta": r.juego, "ultima": "", "total": 0})
		previo.total += int(r.get("segundos", 0))
		if str(r.fecha) > previo.ultima:
			previo.ultima = str(r.fecha)
		por_juego[clave] = previo
	var lista := por_juego.values()
	lista.sort_custom(func(a, b): return a.ultima > b.ultima)
	return lista.slice(0, maximo)
