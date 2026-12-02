class_name Steam
extends Node
## Logros de Steam para Trofeos, con la Steam Web API: clave de cada usuario (Ajustes, en este
## dispositivo) y la cuenta de Steam de cada perfil (ID de 17 cifras, nombre de la URL o la URL entera).
## El perfil de Steam tiene que tener los «Detalles del juego» públicos.
## Se guarda una copia en el perfil (steam.json) para verlo al instante y se refresca cada 30 min.

signal cambiado
signal biblioteca_cambiada   # hay comprados nuevos que mostrar en PC · Steam

const API := "https://api.steampowered.com"
const REFRESCO_S := 30 * 60
const MAX_JUEGOS := 60
const IMG := "https://media.steampowered.com/steamcommunity/public/images/apps/%s/%s.jpg"

var datos: Dictionary = {}       # {usuario: {nombre, avatar}, juegos: [...], fecha}
var cargando := false
var ultimo_error := ""
var _detalles: Dictionary = {}   # appid → logros con icono (esquema del juego)


func _ready() -> void:
	cambiar_perfil()


func cambiar_perfil() -> void:
	datos = {}
	_detalles = {}
	var f := Perfiles.archivo("steam.json")
	if FileAccess.file_exists(f):
		var d = JSON.parse_string(FileAccess.get_file_as_string(f))
		if typeof(d) == TYPE_DICTIONARY:
			datos = d


## Hay logros de Steam: con la Web API (clave + cuenta) o, sin nada que configurar, con el Steam
## instalado en este equipo (su cuenta, tiempo jugado y la caché de logros).
static func configurado() -> bool:
	return con_api() or local()


static func con_api() -> bool:
	return Config.clave("steam") != "" and cuenta() != ""


static func local() -> bool:
	return str(Config.obtener(["interfaz", "steam_local"], "si")) == "si" and SteamLocal.cuenta_local().has("id64")


## La cuenta del perfil; si no se puso, la del Steam de este equipo.
static func cuenta() -> String:
	var c := str(Perfiles.obtener(["steam", "cuenta"], "")).strip_edges()
	if c == "" and str(Config.obtener(["interfaz", "steam_local"], "si")) == "si":
		c = str(SteamLocal.cuenta_local().get("id64", ""))
	return c


func _url(ruta: String) -> String:
	return Config.url_servicio("steam", API) + ruta


func _pedir(ruta: String, params: Dictionary) -> Variant:
	params["key"] = Config.clave("steam")
	params["format"] = "json"
	var q := "&".join(params.keys().map(func(k): return "%s=%s" % [k, str(params[k]).uri_encode()]))
	var http := HTTPRequest.new()
	http.timeout = 20
	add_child(http)
	if http.request(_url(ruta) + "?" + q) != OK:
		http.queue_free()
		return null
	var r: Array = await http.request_completed
	http.queue_free()
	if OS.has_environment("PLAII_DEPURAR"):
		print("steam ", ruta, " → ", r[0], " ", r[1])
	if r[0] != HTTPRequest.RESULT_SUCCESS:
		ultimo_error = "No se pudo conectar con Steam."
		return null
	if r[1] == 401 or r[1] == 403:
		ultimo_error = "Steam rechaza la clave de la API (Ajustes)."
		return null
	if r[1] != 200:
		return null
	return JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())


## SteamID64 a partir de lo que haya puesto el usuario (ID, nombre personalizado o URL del perfil).
func _id64() -> String:
	var c := cuenta().trim_suffix("/")
	if "/profiles/" in c:
		c = c.get_slice("/profiles/", 1).get_slice("/", 0)
	elif "/id/" in c:
		c = c.get_slice("/id/", 1).get_slice("/", 0)
	if c.length() == 17 and c.is_valid_int():
		return c
	var guardado := str(Perfiles.obtener(["steam", "id64"], ""))
	if guardado != "" and str(Perfiles.obtener(["steam", "resuelto_de"], "")) == c:
		return guardado
	var r = await _pedir("/ISteamUser/ResolveVanityURL/v1/", {"vanityurl": c})
	if typeof(r) == TYPE_DICTIONARY and int(r.get("response", {}).get("success", 0)) == 1:
		var id := str(r.response.steamid)
		Perfiles.poner(["steam", "id64"], id)
		Perfiles.poner(["steam", "resuelto_de"], c)
		return id
	if ultimo_error == "":
		ultimo_error = "No se encuentra la cuenta de Steam «%s»." % c
	return ""


func necesita_refresco() -> bool:
	return configurado() and (datos.is_empty() or Time.get_unix_time_from_system() - float(datos.get("fecha", 0)) > REFRESCO_S)


## Descarga cuenta, juegos jugados y progreso de logros. Devuelve true si fue bien.
func actualizar() -> bool:
	if cargando or not configurado():
		return false
	if not con_api():
		return await actualizar_local()
	cargando = true
	ultimo_error = ""
	var id := await _id64()
	if id == "":
		cargando = false
		cambiado.emit()
		return false
	var res := {"usuario": {}, "juegos": [], "fecha": Time.get_unix_time_from_system()}
	var p = await _pedir("/ISteamUser/GetPlayerSummaries/v2/", {"steamids": id})
	if typeof(p) == TYPE_DICTIONARY and not p.get("response", {}).get("players", []).is_empty():
		var j: Dictionary = p.response.players[0]
		res.usuario = {"nombre": str(j.get("personaname", "")), "avatar": str(j.get("avatarfull", j.get("avatar", "")))}
	var o = await _pedir("/IPlayerService/GetOwnedGames/v1/", {"steamid": id, "include_appinfo": 1, "include_played_free_games": 1})
	if typeof(o) != TYPE_DICTIONARY or not o.get("response", {}).has("games"):
		if ultimo_error == "":
			ultimo_error = "Steam no deja ver tus juegos: pon «Detalles del juego» en público en tu perfil de Steam."
		cargando = false
		cambiado.emit()
		return false
	_guardar_biblioteca(o.response.games)
	var jugados: Array = o.response.games.filter(func(g): return int(g.get("playtime_forever", 0)) > 0)
	jugados.sort_custom(func(a, b): return int(a.get("rtime_last_played", 0)) > int(b.get("rtime_last_played", 0)))
	for g in jugados.slice(0, MAX_JUEGOS):
		var a = await _pedir("/ISteamUserStats/GetPlayerAchievements/v1/", {"steamid": id, "appid": int(g.appid), "l": "spanish"})
		if typeof(a) != TYPE_DICTIONARY or not a.get("playerstats", {}).get("success", false):
			continue
		var lista: Array = a.playerstats.get("achievements", [])
		if lista.is_empty():
			continue
		var hechos := lista.filter(func(x): return int(x.get("achieved", 0)) == 1).size()
		res.juegos.append({
			"appid": int(g.appid), "titulo": str(g.get("name", "")),
			"insignia": IMG % [int(g.appid), g.img_icon_url] if str(g.get("img_icon_url", "")) != "" else "",
			"total": lista.size(), "desbloqueados": hechos,
			"minutos": int(g.get("playtime_forever", 0)), "ultima": int(g.get("rtime_last_played", 0)),
			"logros": lista.map(func(x): return {"id": str(x.apiname), "titulo": str(x.get("name", x.apiname)),
				"descripcion": str(x.get("description", "")), "desbloqueado": int(x.get("achieved", 0)) == 1,
				"fecha": int(x.get("unlocktime", 0))}),
		})
	datos = res
	var f := FileAccess.open(Perfiles.archivo("steam.json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(datos))
	cargando = false
	cambiado.emit()
	return true


## Lista de juegos comprados (para mostrar también los no instalados en «PC · Steam»).
static func archivo_biblioteca() -> String:
	return Perfiles.archivo("steam_biblioteca.json")


func _guardar_biblioteca(juegos: Array) -> void:
	var lista := juegos.map(func(g): return {"appid": str(int(g.appid)), "nombre": str(g.get("name", ""))})
	var f := FileAccess.open(archivo_biblioteca(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"fecha": Time.get_unix_time_from_system(), "juegos": lista}))


## Solo la lista de comprados (una petición): al arrancar, si hace más de un día.
func actualizar_biblioteca() -> void:
	if not configurado() or cargando:
		return
	if not con_api():
		await _biblioteca_local()
		return
	if FileAccess.file_exists(archivo_biblioteca()):
		var d = JSON.parse_string(FileAccess.get_file_as_string(archivo_biblioteca()))
		if typeof(d) == TYPE_DICTIONARY and Time.get_unix_time_from_system() - float(d.get("fecha", 0)) < 86400:
			return
	var id := await _id64()
	if id == "":
		return
	var o = await _pedir("/IPlayerService/GetOwnedGames/v1/", {"steamid": id, "include_appinfo": 1, "include_played_free_games": 1})
	if typeof(o) == TYPE_DICTIONARY and o.get("response", {}).has("games"):
		_guardar_biblioteca(o.response.games)


## Sin clave: los juegos que el Steam de este equipo tiene en su biblioteca (también los no
## instalados), con el nombre de la tienda de Steam (pública, sin clave; se guarda para siempre).
static var NOMBRES_CACHE := Datos.u("steam_nombres.json")
const TIENDA := "https://store.steampowered.com/api/appdetails?filters=basic&appids=%s"
var _leyendo_biblioteca := false
var estado_biblioteca := {}   # {total, leidos}: para Ajustes → Diagnóstico


func _biblioteca_local() -> void:
	if _leyendo_biblioteca:
		return
	_leyendo_biblioteca = true
	var nombres := {}
	if FileAccess.file_exists(NOMBRES_CACHE):
		var d = JSON.parse_string(FileAccess.get_file_as_string(NOMBRES_CACHE))
		if typeof(d) == TYPE_DICTIONARY:
			nombres = d
	var instalados := {}
	for j in SteamLocal.juegos():
		if j.get("instalado", true):
			instalados[str(j.appid)] = true
	var c := SteamLocal.cuenta_local()
	var ids: Array = SteamLocal.ids_biblioteca()
	for id in SteamLocal.jugados(str(c.get("id64", ""))):
		if not id in ids:
			ids.append(id)
	var nuevos := 0
	estado_biblioteca = {"total": ids.size(), "leidos": 0}
	for id in ids:
		estado_biblioteca.leidos += 1
		if instalados.has(id) or nombres.has(id):
			continue
		var r: Variant = await _get_json(Config.url_servicio("steam_tienda", TIENDA) % id)
		var e: Dictionary = r.get(id, {}) if typeof(r) == TYPE_DICTIONARY else {}
		var dd: Dictionary = e.get("data", {}) if e.get("success", false) else {}
		# Solo juegos (no DLC, bandas sonoras ni herramientas); "" = no es un juego o no existe.
		nombres[id] = str(dd.get("name", "")) if str(dd.get("type", "")) == "game" else ""
		nuevos += 1
		if nuevos % 20 == 0:
			_guardar_nombres_locales(nombres, ids)
		await get_tree().create_timer(1.6).timeout   # la tienda limita a ~200 peticiones / 5 min
	_guardar_nombres_locales(nombres, ids)
	_leyendo_biblioteca = false


func _guardar_nombres_locales(nombres: Dictionary, ids: Array) -> void:
	var f := FileAccess.open(NOMBRES_CACHE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(nombres))
	var lista: Array = []
	for id in ids:
		if str(nombres.get(id, "")) != "":
			lista.append({"appid": int(id), "name": str(nombres[id])})
	_guardar_biblioteca(lista)
	biblioteca_cambiada.emit()


func _get_json(url: String) -> Variant:
	var http := HTTPRequest.new()
	http.timeout = 20
	add_child(http)
	if http.request(url) != OK:
		http.queue_free()
		return null
	var r: Array = await http.request_completed
	http.queue_free()
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
		return null
	return JSON.parse_string(r[3].get_string_from_utf8())


## Logros de un juego con sus iconos (pide el esquema la primera vez).
## Sin clave: cuenta, juegos con tiempo y logros de lo que el Steam de este equipo tiene guardado.
var _local_en_curso := false


## Sin clave: lee lo que guarda Steam en este equipo. Leer los logros de cada juego jugado es lento
## (muchos archivos): se hace en otro hilo, para que entrar o salir de Trofeos no dé un tirón.
func actualizar_local() -> bool:
	if _local_en_curso:
		return false
	var c := SteamLocal.cuenta_local()
	if c.is_empty():
		return false
	_local_en_curso = true
	var caja := {}
	var tarea := WorkerThreadPool.add_task(func(): caja["res"] = _leer_local(c))
	while not WorkerThreadPool.is_task_completed(tarea):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(tarea)
	_local_en_curso = false
	datos = caja.get("res", {})
	var f := FileAccess.open(Perfiles.archivo("steam.json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(datos))
	cambiado.emit()
	return true


static func _leer_local(c: Dictionary) -> Dictionary:
	var id64 := str(c.id64)
	var res := {"usuario": {"nombre": str(c.get("nombre", "Steam")), "avatar": SteamLocal.avatar_local(id64)},
		"juegos": [], "fecha": Time.get_unix_time_from_system(), "local": true}
	var nombres := _nombres_conocidos()
	var jugados := SteamLocal.jugados(id64)
	for appid in jugados:
		var lista := SteamLocal.logros_locales(id64, str(appid))
		if lista.is_empty():
			continue
		var icono := SteamLocal.imagen_local(str(appid), "icon")
		res.juegos.append({"appid": int(appid), "titulo": str(nombres.get(str(appid), "Juego %s" % appid)),
			"insignia": icono, "total": lista.size(), "desbloqueados": lista.filter(func(x): return x.desbloqueado).size(),
			"minutos": int(jugados[appid].minutos), "ultima": int(jugados[appid].ultima), "logros": lista, "local": true})
	res.juegos.sort_custom(func(a, b): return int(a.ultima) > int(b.ultima))
	return res


## appid → nombre: de los juegos instalados y de la lista de comprados ya guardada.
static func _nombres_conocidos() -> Dictionary:
	var res := {}
	for j in SteamLocal.juegos():
		res[str(j.appid)] = str(j.nombre)
	return res


func logros_de(juego: Dictionary) -> Array:
	if juego.get("local", false):
		var propios: Array = juego.get("logros", []).duplicate(true)
		for e in propios:
			if e.descripcion == "" and not e.desbloqueado:
				e.descripcion = "Logro oculto"
		propios.sort_custom(func(a, b):
			if a.desbloqueado != b.desbloqueado:
				return a.desbloqueado
			return a.fecha > b.fecha)
		return propios
	var appid := int(juego.get("appid", 0))
	if not _detalles.has(appid):
		var s = await _pedir("/ISteamUserStats/GetSchemaForGame/v2/", {"appid": appid, "l": "spanish"})
		var iconos := {}
		if typeof(s) == TYPE_DICTIONARY:
			for x in s.get("game", {}).get("availableGameStats", {}).get("achievements", []):
				iconos[str(x.name)] = x
		_detalles[appid] = iconos
	var iconos: Dictionary = _detalles[appid]
	var res: Array = []
	for l in juego.get("logros", []):
		var e: Dictionary = l.duplicate()
		var x: Dictionary = iconos.get(l.id, {})
		e["insignia"] = str(x.get("icon", ""))
		e["insignia_bloqueada"] = str(x.get("icongray", ""))
		if e.descripcion == "" and not bool(int(x.get("hidden", 0))):
			e.descripcion = str(x.get("description", ""))
		if e.descripcion == "" and not e.desbloqueado:
			e.descripcion = "Logro oculto"
		res.append(e)
	# Primero los conseguidos (los más recientes arriba), luego los que faltan.
	res.sort_custom(func(a, b):
		if a.desbloqueado != b.desbloqueado:
			return a.desbloqueado
		return a.fecha > b.fecha)
	return res
