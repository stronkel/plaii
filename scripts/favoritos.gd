class_name Favoritos
extends RefCounted
## Juegos favoritos de este dispositivo (user://favoritos.json), en el orden en que se marcaron.
## En la fase 2 pasarán al perfil de usuario, compartido entre dispositivos.

const ARCHIVO := "user://favoritos.json"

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
	var f := FileAccess.open(ARCHIVO, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_lista, "  "))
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
	if FileAccess.file_exists(ARCHIVO):
		var datos = JSON.parse_string(FileAccess.get_file_as_string(ARCHIVO))
		if typeof(datos) == TYPE_ARRAY:
			_lista = datos
