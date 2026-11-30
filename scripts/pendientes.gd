class_name Pendientes
extends RefCounted
## «Jugar a continuación»: juegos apuntados para jugar, por perfil (pendientes.json en su carpeta).

static func lista() -> Array:
	var f := Perfiles.archivo("pendientes.json")
	if not FileAccess.file_exists(f):
		return []
	var d = JSON.parse_string(FileAccess.get_file_as_string(f))
	return d if typeof(d) == TYPE_ARRAY else []


static func esta(sistema_id: String, ruta: String) -> bool:
	return lista().any(func(e): return e.sistema == sistema_id and e.ruta == ruta)


## Pone o quita; devuelve true si queda en la lista.
static func alternar(sistema_id: String, juego: Dictionary) -> bool:
	var l := lista()
	var antes := l.size()
	l = l.filter(func(e): return not (e.sistema == sistema_id and e.ruta == juego.ruta))
	var queda := l.size() == antes
	if queda:
		l.append({"sistema": sistema_id, "ruta": str(juego.ruta), "nombre": str(juego.get("nombre", "")), "fecha": int(Time.get_unix_time_from_system())})
	var fa := FileAccess.open(Perfiles.archivo("pendientes.json"), FileAccess.WRITE)
	if fa:
		fa.store_string(JSON.stringify(l))
	return queda


## Al jugar, sale de la lista.
static func quitar(sistema_id: String, ruta: String) -> void:
	if esta(sistema_id, ruta):
		alternar(sistema_id, {"ruta": ruta})


## Los juegos de la lista que siguen en la biblioteca: [{sistema, juego}].
static func juegos() -> Array:
	var res: Array = []
	for e in lista():
		for j in Indice.cargar(str(e.sistema)):
			if j.ruta == e.ruta:
				res.append({"sistema": str(e.sistema), "juego": j})
				break
	return res
