class_name Favoritos
extends RefCounted
## Juegos favoritos del perfil actual (favoritos.json en su carpeta), en el orden en que se marcaron.

static var _lista: Array = []   # [{sistema, ruta}]
static var _cargado := false


static func lista() -> Array:
	_cargar()
	return _lista


static func es_favorito(sistema_id: String, ruta: String) -> bool:
	_cargar()
	return _indice(sistema_id, ruta) >= 0


## Marca o desmarca. Devuelve el estado nuevo.
static func alternar(sistema_id: String, ruta: String) -> bool:
	_cargar()
	var i := _indice(sistema_id, ruta)
	if i >= 0:
		_lista.remove_at(i)
	else:
		_lista.append({"sistema": sistema_id, "ruta": ruta})
	var f := FileAccess.open(Perfiles.archivo("favoritos.json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_lista.map(func(x): return {"sistema": x.sistema, "ruta": Biblioteca.a_portable(x.ruta)}), "  "))
	return i < 0


static func _indice(sistema_id: String, ruta: String) -> int:
	for i in _lista.size():
		if _lista[i].sistema == sistema_id and _lista[i].ruta == ruta:
			return i
	return -1


static func _cargar() -> void:
	if _cargado:
		return
	_cargado = true
	var archivo := Perfiles.archivo("favoritos.json")
	if FileAccess.file_exists(archivo):
		var datos = JSON.parse_string(FileAccess.get_file_as_string(archivo))
		if typeof(datos) == TYPE_ARRAY:
			_lista = datos
			for x in _lista:
				x.ruta = Biblioteca.a_local(str(x.ruta))


## Al cambiar de perfil.
static func recargar() -> void:
	_cargado = false
	_lista = []
