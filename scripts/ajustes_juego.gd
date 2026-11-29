class_name AjustesJuego
## Cambios que el usuario hace a un juego desde «Opciones del juego» (Start en Juegos): nombre
## propio (también se usa para buscar su carátula) y oculto. Se guardan en la biblioteca
## (<biblioteca>/juegos.json, con rutas portátiles) para que valgan en todos los dispositivos.

static var _datos := {}
static var _cargado := ""


static func archivo() -> String:
	var b := str(Config.obtener(["rutas", "biblioteca"], ""))
	return b.path_join("juegos.json") if b != "" and DirAccess.dir_exists_absolute(b) else ProjectSettings.globalize_path("user://juegos.json")


static func _cargar() -> void:
	var a := archivo()
	if _cargado == a:
		return
	_cargado = a
	_datos = {}
	if FileAccess.file_exists(a):
		var d = JSON.parse_string(FileAccess.get_file_as_string(a))
		if typeof(d) == TYPE_DICTIONARY:
			_datos = d


static func _guardar() -> void:
	var f := FileAccess.open(archivo(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_datos, "\t"))


static func _clave(sistema_id: String, juego: Dictionary) -> String:
	return sistema_id + "/" + Biblioteca.a_portable(str(juego.get("ruta", "")))


static func de(sistema_id: String, juego: Dictionary) -> Dictionary:
	_cargar()
	return _datos.get(_clave(sistema_id, juego), {})


static func poner(sistema_id: String, juego: Dictionary, campo: String, valor) -> void:
	_cargar()
	var k := _clave(sistema_id, juego)
	var d: Dictionary = _datos.get(k, {})
	if valor == null or (valor is String and valor == "") or (valor is bool and valor == false):
		d.erase(campo)
	else:
		d[campo] = valor
	if d.is_empty():
		_datos.erase(k)
	else:
		_datos[k] = d
	_guardar()


static func oculto(sistema_id: String, juego: Dictionary) -> bool:
	return bool(de(sistema_id, juego).get("oculto", false))


## Pone los nombres propios en la lista (copias) y la reordena si alguno cambió.
static func aplicar(sistema_id: String, lista: Array) -> Array:
	_cargar()
	if _datos.is_empty():
		return lista
	var res: Array = []
	var cambio := false
	for j in lista:
		var d: Dictionary = _datos.get(_clave(sistema_id, j), {})
		if d.has("nombre"):
			var c: Dictionary = j.duplicate()
			c["nombre_original"] = j.nombre
			c["nombre"] = str(d.nombre)
			res.append(c)
			cambio = true
		else:
			res.append(j)
	if cambio:
		res.sort_custom(func(a, b): return str(a.nombre).naturalnocasecmp_to(str(b.nombre)) < 0)
	return res


## El juego con su nombre propio, si se lo cambiaron (copia); si no, el mismo.
static func con_nombre(sistema_id: String, juego: Dictionary) -> Dictionary:
	var d := de(sistema_id, juego)
	if not d.has("nombre") or juego.has("nombre_original"):
		return juego
	var c: Dictionary = juego.duplicate()
	c["nombre_original"] = juego.get("nombre", "")
	c["nombre"] = str(d.nombre)
	return c
