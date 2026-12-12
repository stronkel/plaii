class_name VigiaFallos
## Si Plaii se cierra de golpe al arrancar un núcleo integrado (p. ej. en la Steam Deck), al volver
## a abrirlo se sabe qué juego lo tiró: esa consola pasa a abrirse con su emulador instalado y se
## guarda el registro de esa vez para poder mandarlo.

const ARCHIVO := "partida_en_curso.json"
const ESTABLE_S := 10.0   # pasado este tiempo jugando, un cierre ya no se toma por fallo al arrancar


static func _ruta() -> String:
	return Datos.u(ARCHIVO)


static func empezar(sistema_id: String, juego: Dictionary, nucleo: String) -> void:
	var f := FileAccess.open(_ruta(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"sistema": sistema_id, "juego": str(juego.get("nombre", "")),
			"nucleo": nucleo, "fecha": Time.get_datetime_string_from_system(), "estable": false}))
		f.close()


static func estable() -> void:
	var d := _leer()
	if d.is_empty():
		return
	d["estable"] = true
	var f := FileAccess.open(_ruta(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))
		f.close()


static func terminar() -> void:
	if FileAccess.file_exists(_ruta()):
		DirAccess.remove_absolute(_ruta())


static func _leer() -> Dictionary:
	if not FileAccess.file_exists(_ruta()):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(_ruta()))
	return d if typeof(d) == TYPE_DICTIONARY else {}


## Al arrancar Plaii. Si la vez anterior se cerró sola al poco de abrir un juego integrado, devuelve
## {sistema, juego, nucleo, registro}; si no, {}. Deja esa consola con su emulador instalado.
static func revisar() -> Dictionary:
	var d := _leer()
	terminar()
	if d.is_empty() or bool(d.get("estable", false)):
		return {}
	var sistema := str(d.get("sistema", ""))
	if sistema == "":
		return {}
	Nucleos3D.poner_modo(sistema, "externo")
	d["registro"] = _guardar_registro_anterior()
	return d


## Godot guarda el registro de la sesión anterior como logs/godot<fecha>.log: se copia a
## ultimo_fallo.log, junto a los datos de Plaii, para encontrarlo fácil.
static func _guardar_registro_anterior() -> String:
	var dir := OS.get_user_data_dir().path_join("logs")
	var mejor := ""
	var t_mejor := 0
	for n in DirAccess.get_files_at(dir):
		if n == "godot.log" or not n.ends_with(".log"):
			continue
		var t := FileAccess.get_modified_time(dir.path_join(n))
		if t > t_mejor:
			t_mejor = t
			mejor = n
	if mejor == "":
		return ""
	var destino := Datos.u("ultimo_fallo.log")
	if DirAccess.copy_absolute(dir.path_join(mejor), destino) != OK:
		return dir.path_join(mejor)
	return destino
