class_name Amigos
extends Node
## Social sin servidor propio: amigos y su actividad desde RetroAchievements (a quién sigues, con la
## clave de la API web de cada uno) y desde Steam (lista de amigos, con la clave que ya usa Trofeos).
## Nada pasa por Plaii ni por el NAS: se pregunta a esos servicios y se guarda una copia en el perfil
## (amigos.json) para enseñarlo al instante. Se refresca al entrar en Social si han pasado 5 minutos.

signal cambiado

const RA := "https://retroachievements.org"
const REFRESCO_S := 5 * 60
const MAX_RA := 25               # amigos de RA a consultar (dos peticiones por amigo)
const HORAS_ACTIVIDAD := 72

var app: Node
var lista: Array = []            # [{origen, nombre, avatar, estado, jugando, juego, puntos}]
var actividad: Array = []        # [{fecha, nombre, origen, texto, juego, sistema, icono}]
var fecha := 0.0
var cargando := false
var errores: Array = []


func _init(p_app: Node) -> void:
	app = p_app
	name = "Amigos"


func _ready() -> void:
	cambiar_perfil()


func cambiar_perfil() -> void:
	lista = []
	actividad = []
	fecha = 0.0
	var f := Perfiles.archivo("amigos.json")
	if FileAccess.file_exists(f):
		var d = JSON.parse_string(FileAccess.get_file_as_string(f))
		if typeof(d) == TYPE_DICTIONARY:
			lista = d.get("lista", [])
			actividad = d.get("actividad", [])
			fecha = float(d.get("fecha", 0))


## Social apagado para este perfil (p. ej. el de un niño).
static func activado() -> bool:
	return str(Perfiles.obtener(["social"], "si")) == "si"


static func ra_configurado() -> bool:
	return Config.clave("ra_web") != ""


static func configurado() -> bool:
	return ra_configurado() or Steam.configurado()


func necesita_refresco() -> bool:
	return configurado() and activado() and Time.get_unix_time_from_system() - fecha > REFRESCO_S


func refrescar() -> void:
	if cargando or not configurado():
		return
	cargando = true
	errores = []
	var nueva: Array = []
	var act: Array = []
	if ra_configurado():
		await _de_ra(nueva, act)
	if Steam.configurado():
		await _de_steam(nueva)
	# Primero quien está jugando, luego en línea, luego el resto, por nombre.
	nueva.sort_custom(func(a, b):
		if a.jugando != b.jugando:
			return a.jugando
		if a.en_linea != b.en_linea:
			return a.en_linea
		return str(a.nombre).naturalnocasecmp_to(b.nombre) < 0)
	act.sort_custom(func(a, b): return a.fecha > b.fecha)
	if not nueva.is_empty() or errores.is_empty():
		lista = nueva
		actividad = act.slice(0, 80)
		fecha = Time.get_unix_time_from_system()
		var f := FileAccess.open(Perfiles.archivo("amigos.json"), FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify({"fecha": fecha, "lista": lista, "actividad": actividad}))
	cargando = false
	cambiado.emit()


# ---------- RetroAchievements (API web) ----------

func _ra(api: String, params: Dictionary) -> Variant:
	params["y"] = Config.clave("ra_web")
	var q := "&".join(params.keys().map(func(k): return "%s=%s" % [k, str(params[k]).uri_encode()]))
	var r = await _pedir_json(Config.url_servicio("ra_web", RA) + "/API/" + api + "?" + q)
	if r == null:
		if not "RetroAchievements" in str(errores):
			errores.append("RetroAchievements no responde o rechaza la clave de la API web.")
		return null
	return r


func _de_ra(nueva: Array, act: Array) -> void:
	var sigo = await _ra("API_GetUsersIFollow.php", {"c": MAX_RA})
	if typeof(sigo) != TYPE_DICTIONARY:
		return
	var limite := Time.get_unix_time_from_system() - HORAS_ACTIVIDAD * 3600
	for u in sigo.get("Results", sigo.get("results", [])):
		var nombre := str(u.get("User", u.get("user", "")))
		if nombre == "":
			continue
		var p = await _ra("API_GetUserProfile.php", {"u": nombre})
		var rp := ""
		var avatar := ""
		if typeof(p) == TYPE_DICTIONARY:
			rp = str(p.get("RichPresenceMsg", ""))
			avatar = _absoluta(str(p.get("UserPic", "")))
		var logros = await _ra("API_GetUserRecentAchievements.php", {"u": nombre, "m": HORAS_ACTIVIDAD * 60})
		var reciente := false
		if typeof(logros) == TYPE_ARRAY:
			for l in logros:
				var t := _fecha_ra(str(l.get("Date", "")))
				if t < limite:
					continue
				reciente = reciente or t > Time.get_unix_time_from_system() - 3600
				act.append({"fecha": t, "nombre": nombre, "origen": "ra",
					"texto": "«%s» (%d pts)%s" % [str(l.get("Title", "")), int(l.get("Points", 0)), " · hardcore" if int(l.get("HardcoreMode", 0)) == 1 else ""],
					"juego": str(l.get("GameTitle", "")), "sistema": str(l.get("ConsoleName", "")),
					"icono": _absoluta(str(l.get("BadgeURL", "")))})
		nueva.append({"origen": "ra", "nombre": nombre, "avatar": avatar,
			# RA no dice si está conectado: «jugando» si ha sacado un logro en la última hora.
			"jugando": reciente, "en_linea": reciente, "juego": rp,
			"estado": ("Ahora: " if reciente else "Último: ") + rp if rp != "" else "Sin actividad reciente",
			"puntos": int(u.get("Points", u.get("points", 0))), "te_sigue": bool(u.get("IsFollowingMe", false))})


static func _absoluta(ruta: String) -> String:
	if ruta == "" or ruta.begins_with("http"):
		return ruta
	return Config.url_servicio("ra_web_medios", "https://media.retroachievements.org") + ruta


## "2026-11-28 20:15:03" (UTC) → segundos Unix.
static func _fecha_ra(s: String) -> float:
	if s.length() < 19:
		return 0.0
	return float(Time.get_unix_time_from_datetime_string(s.replace(" ", "T")))


# ---------- Steam ----------

func _de_steam(nueva: Array) -> void:
	var st: Steam = app.steam if app and "steam" in app else null
	if st == null:
		return
	var id: String = await st._id64()
	if id == "":
		return
	var r = await st._pedir("/ISteamUser/GetFriendList/v1/", {"steamid": id, "relationship": "friend"})
	if typeof(r) != TYPE_DICTIONARY or not r.has("friendslist"):
		errores.append("Steam no da tu lista de amigos (tiene que ser pública en tu perfil de Steam).")
		return
	var ids: Array = r.friendslist.get("friends", []).map(func(f): return str(f.steamid))
	for i in range(0, ids.size(), 100):
		var s = await st._pedir("/ISteamUser/GetPlayerSummaries/v2/", {"steamids": ",".join(ids.slice(i, i + 100))})
		if typeof(s) != TYPE_DICTIONARY:
			continue
		for p in s.get("response", {}).get("players", []):
			var estado := int(p.get("personastate", 0))
			var juego := str(p.get("gameextrainfo", ""))
			nueva.append({"origen": "steam", "nombre": str(p.get("personaname", "")), "avatar": str(p.get("avatarmedium", "")),
				"jugando": juego != "", "en_linea": estado > 0, "juego": juego,
				"estado": ("Jugando a " + juego) if juego != "" else ("En línea" if estado > 0 else "Desconectado"),
				"puntos": 0, "te_sigue": true})


# ---------- Red e imágenes ----------

func _pedir_json(url: String) -> Variant:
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
	return JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())


var _imagenes := {}              # url → Texture2D (o null mientras se baja)
signal imagen_lista(url: String, tex: Texture2D)


## Avatar o insignia: caché en user://cache/social; avisa con imagen_lista.
func imagen(url: String) -> Texture2D:
	if url == "":
		return null
	if _imagenes.has(url):
		return _imagenes[url]
	_imagenes[url] = null
	var ruta := "user://cache/social/%s.img" % url.md5_text()
	if FileAccess.file_exists(ruta):
		var t := _textura(FileAccess.get_file_as_bytes(ruta))
		_imagenes[url] = t
		return t
	_bajar(url, ruta)
	return null


func _bajar(url: String, ruta: String) -> void:
	var http := HTTPRequest.new()
	http.timeout = 20
	add_child(http)
	if http.request(url) != OK:
		http.queue_free()
		return
	var r: Array = await http.request_completed
	http.queue_free()
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://cache/social"))
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	if f:
		f.store_buffer(r[3])
	var t := _textura(r[3])
	_imagenes[url] = t
	if t:
		imagen_lista.emit(url, t)


static func _textura(datos: PackedByteArray) -> Texture2D:
	var img := Image.new()
	if img.load_png_from_buffer(datos) != OK and img.load_jpg_from_buffer(datos) != OK and img.load_webp_from_buffer(datos) != OK:
		return null
	return ImageTexture.create_from_image(img)


## «hace 5 min», «hace 3 h», «ayer»…
static func hace(t: float) -> String:
	var s := int(Time.get_unix_time_from_system() - t)
	if s < 90:
		return "ahora"
	if s < 3600:
		return "hace %d min" % (s / 60)
	if s < 86400:
		return "hace %d h" % (s / 3600)
	return "ayer" if s < 172800 else "hace %d días" % (s / 86400)
