class_name Infantil
extends RefCounted
## Perfil infantil: tiempo de juego al día, solo los juegos permitidos (si hay lista; si no, todo menos
## PC y tiendas), sin Ajustes ni Media, y un PIN del adulto para cambiar de perfil o quitarlo.
## Todo va en el perfil.json del niño (el PIN, como huella SHA-256, nunca en claro).

const SIN_LIMITE := 0
const BLOQUEADOS_PC := ["windows", "steam", "epic", "gog"]


static func es_actual() -> bool:
	return bool(Perfiles.obtener(["infantil", "activo"], false))


static func minutos_dia() -> int:
	return int(Perfiles.obtener(["infantil", "minutos"], 60))


static func _hoy() -> String:
	return Time.get_date_string_from_system()


static func usados_hoy() -> int:
	var u = Perfiles.obtener(["infantil_uso"], {})
	if typeof(u) != TYPE_DICTIONARY or str(u.get("fecha", "")) != _hoy():
		return 0
	return int(u.get("segundos", 0))


static func sumar(segundos: int) -> void:
	if not es_actual() or segundos <= 0:
		return
	Perfiles.poner(["infantil_uso"], {"fecha": _hoy(), "segundos": usados_hoy() + segundos})


## Segundos que quedan hoy (-1 = sin límite).
static func quedan() -> int:
	if not es_actual() or minutos_dia() == SIN_LIMITE:
		return -1
	return maxi(minutos_dia() * 60 - usados_hoy(), 0)


static func permitidos() -> Array:
	var l = Perfiles.obtener(["infantil", "juegos"], [])
	return l if typeof(l) == TYPE_ARRAY else []


static func puede_jugar(sistema_id: String, juego: Dictionary) -> bool:
	if not es_actual():
		return true
	if quedan() == 0:
		return false
	var l := permitidos()
	if l.is_empty():
		return not sistema_id in BLOQUEADOS_PC
	return l.any(func(e): return e[0] == sistema_id and e[1] == str(juego.get("ruta", "")))


static func motivo_bloqueo() -> String:
	if quedan() == 0:
		return "Se acabó el tiempo de juego de hoy. ¡Mañana más!"
	return "Este juego no está en la lista de juegos de este perfil."


static func huella(pin: String) -> String:
	return pin.strip_edges().sha256_text()


static func pin_ok(pin: String) -> bool:
	return huella(pin) == str(Perfiles.obtener(["infantil", "pin"], ""))


## Activar (desde el perfil del niño, con el PIN que pone el adulto).
static func activar(pin: String, minutos: int) -> void:
	Perfiles.poner(["infantil"], {"activo": true, "pin": huella(pin), "minutos": minutos, "juegos": permitidos()})


static func desactivar() -> void:
	Perfiles.poner(["infantil"], null)
	Perfiles.poner(["infantil_uso"], null)


## Perfiles infantiles que hay (para «Permitir a…» desde el perfil de un adulto): [{id, nombre}].
static func perfiles_infantiles() -> Array:
	var res: Array = []
	for p in Perfiles.lista:
		var d = JSON.parse_string(FileAccess.get_file_as_string(Perfiles.base().path_join(str(p.id)).path_join("perfil.json"))) \
			if FileAccess.file_exists(Perfiles.base().path_join(str(p.id)).path_join("perfil.json")) else null
		if typeof(d) == TYPE_DICTIONARY and typeof(d.get("infantil")) == TYPE_DICTIONARY and d.infantil.get("activo", false):
			res.append({"id": str(p.id), "nombre": str(p.nombre)})
	return res


static func _ruta_perfil(id: String) -> String:
	return Perfiles.base().path_join(id).path_join("perfil.json")


static func permitido_en(perfil_id: String, sistema_id: String, ruta: String) -> bool:
	var d = JSON.parse_string(FileAccess.get_file_as_string(_ruta_perfil(perfil_id)))
	if typeof(d) != TYPE_DICTIONARY:
		return false
	return Array(d.get("infantil", {}).get("juegos", [])).any(func(e): return e[0] == sistema_id and e[1] == ruta)


## Pone o quita un juego en la lista de un perfil infantil (desde Start en el perfil de un adulto).
static func alternar_permitido(perfil_id: String, sistema_id: String, ruta: String) -> bool:
	var f := _ruta_perfil(perfil_id)
	var d = JSON.parse_string(FileAccess.get_file_as_string(f))
	if typeof(d) != TYPE_DICTIONARY or typeof(d.get("infantil")) != TYPE_DICTIONARY:
		return false
	var l: Array = d.infantil.get("juegos", [])
	var antes := l.size()
	l = l.filter(func(e): return not (e[0] == sistema_id and e[1] == ruta))
	var queda := l.size() == antes
	if queda:
		l.append([sistema_id, ruta])
	d.infantil["juegos"] = l
	var fa := FileAccess.open(f, FileAccess.WRITE)
	if fa:
		fa.store_string(JSON.stringify(d, "\t"))
	return queda
