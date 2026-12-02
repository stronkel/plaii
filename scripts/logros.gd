class_name Logros
extends Node
## RetroAchievements: sesión, peticiones HTTP del cliente de rcheevos (extensión), registro local de
## logros por juego (user://logros.json) e insignias en caché (user://logros/insignias).
## La contraseña solo se usa para pedir el token; se guarda el token en el perfil (ra_usuario / ra_token).

signal sesion_cambiada
signal logro_conseguido(datos: Dictionary)
signal juego_listo(datos: Dictionary)      # {} si el juego no tiene logros o no hay sesión
signal registro_cambiado
var aviso_emulador := false   # el servidor no conoce a Plaii como emulador: solo modo normal (sin hardcore)

const CONSOLAS := {"gb": 4, "gbc": 6, "gba": 5, "nes": 7, "snes": 3, "md": 1, "ms": 11, "gg": 15,
	"pce": 8, "pcecd": 76, "ps1": 12, "ps2": 21, "gc": 16, "psp": 41,
	"n64": 2, "nds": 18, "dc": 40, "saturn": 39, "neogeo": 27, "arcade": 27}
static var DIR_INSIGNIAS := Datos.u("logros/insignias")
const VERSION := "0.11"

var cliente   # ClienteLogros (de la extensión) o null
var conectado := false
var usuario: Dictionary = {}
var _clave_juego := ""          # «sistema|ruta» del juego en marcha
var _juego_info: Dictionary = {}
var _registro: Dictionary = {}
var diagnostico := ""          # última partida: hash, consola, memoria (Ajustes → Diagnóstico)
var _ruta_juego := ""
var _consola_juego := 0
var _nombre_juego := ""
var _texturas: Dictionary = {}  # url -> Texture2D
var _descargando: Dictionary = {}  # url -> [Callable]


func _ready() -> void:
	_registro = _leer_registro()
	if not ClassDB.class_exists("ClienteLogros"):
		return
	cliente = ClassDB.instantiate("ClienteLogros")
	cliente.peticion.connect(_on_peticion)
	cliente.sesion.connect(_on_sesion)
	cliente.juego_cargado.connect(_on_juego_cargado)
	cliente.evento.connect(_on_evento)
	var host := str(Config.obtener(["servicios", "ra"], ""))
	if host != "":
		cliente.poner_servidor(host)
	cliente.poner_hardcore(hardcore())
	_conectar_perfil()


## Al arrancar y al cambiar de perfil: cierra la sesión anterior y abre la del perfil (si tiene).
func cambiar_perfil() -> void:
	_registro = _leer_registro()
	if cliente:
		cliente.cerrar_sesion()
	conectado = false
	usuario = {}
	sesion_cambiada.emit()
	registro_cambiado.emit()
	_conectar_perfil()


func _conectar_perfil() -> void:
	if not cliente:
		return
	var u := str(Perfiles.obtener(["ra_usuario"], ""))
	var t := str(Perfiles.obtener(["ra_token"], ""))
	if u != "" and t != "":
		cliente.iniciar_sesion_token(u, t)


func disponible() -> bool:
	return cliente != null


static func hardcore() -> bool:
	return str(Config.obtener(["interfaz", "ra_hardcore"], "no")) == "si"


func iniciar_sesion(u: String, clave: String) -> void:
	if cliente:
		cliente.iniciar_sesion_clave(u, clave)


func cerrar_sesion() -> void:
	if cliente:
		cliente.cerrar_sesion()
	conectado = false
	usuario = {}
	Perfiles.poner(["ra_token"], "")
	sesion_cambiada.emit()


func aplicar_hardcore() -> void:
	if cliente:
		cliente.poner_hardcore(hardcore())


var ultimo_error := ""

func _on_sesion(ok: bool, mensaje: String) -> void:
	conectado = ok
	ultimo_error = "" if ok else mensaje
	if ok:
		usuario = cliente.usuario()
		Perfiles.poner(["ra_usuario"], usuario.usuario)
		Perfiles.poner(["ra_token"], usuario.token)
	sesion_cambiada.emit()


# ---------- Juego en marcha ----------

func empezar_juego(nucleo, sistema_id: String, ruta_rom: String, juego: Dictionary) -> void:
	_juego_info = {}
	diagnostico = "RetroAchievements: esperando respuesta para %s" % ruta_rom.get_file()
	if not cliente:
		return
	if not conectado:
		juego_listo.emit({"motivo": "Este perfil no tiene cuenta de RetroAchievements: conéctala en Perfil (o en Trofeos con A)."})
		return
	if not CONSOLAS.has(sistema_id):
		juego_listo.emit({"motivo": "RetroAchievements no tiene logros para esta consola."})
		return
	_clave_juego = sistema_id + "|" + str(juego.ruta)
	_nombre_juego = str(juego.get("nombre", ruta_rom.get_file().get_basename()))
	_ruta_juego = ruta_rom
	_consola_juego = CONSOLAS[sistema_id]
	cliente.cargar_juego(nucleo, CONSOLAS[sistema_id], ruta_rom)


func terminar_juego() -> void:
	if not cliente:
		return
	if _clave_juego != "" and not _juego_info.is_empty():
		_guardar_juego()
	cliente.descargar_juego()
	_clave_juego = ""
	_juego_info = {}


func hay_juego() -> bool:
	return not _juego_info.is_empty()


func _hash() -> String:
	return str(cliente.hash_de(_consola_juego, _ruta_juego)) if cliente and _ruta_juego != "" else ""


func _on_juego_cargado(ok: bool, mensaje: String) -> void:
	if not ok or _clave_juego == "":
		var h := _hash()
		diagnostico = "RetroAchievements: no reconocido. Consola %d · archivo %s · hash %s · mensaje: %s" % [_consola_juego, _ruta_juego.get_file(), h if h != "" else "(no se pudo calcular)", mensaje]
		print("[logros] ", diagnostico)
		juego_listo.emit({"motivo": "RetroAchievements no reconoce este archivo (hash %s%s). Compáralo en la ficha del juego en retroachievements.org → «Supported Game Files»." % [h if h != "" else "?", (" · " + mensaje) if mensaje != "" else ""]})
		_decir_versiones(_consola_juego, _nombre_juego)
		return
	_juego_info = cliente.juego()
	if _juego_info.is_empty() or int(_juego_info.get("total", 0)) == 0:
		var h := _hash()
		diagnostico = "RetroAchievements: reconocido como «%s» (id %d) pero sin logros activos · archivo %s · hash %s · mensaje: %s" % [
			_juego_info.get("titulo", "?"), int(_juego_info.get("id", 0)), _ruta_juego.get_file(), h, mensaje]
		var titulo := str(_juego_info.get("titulo", ""))
		_juego_info = {}
		juego_listo.emit({"motivo": "RetroAchievements reconoce el archivo%s, pero ese archivo no tiene logros activos (hash %s). Suele ser una versión o región sin soporte: compáralo con «Supported Game Files» en su ficha de retroachievements.org." % [
			(" como «%s»" % titulo) if titulo != "" else "", h]})
		return
	_guardar_juego()
	diagnostico = "RetroAchievements: %s (id %d) · hash %s · memoria: %s" % [_juego_info.get("titulo", ""), int(_juego_info.get("id", 0)), _hash(), str(cliente.regiones_info())]
	print("[logros] cargado: ", diagnostico, " · ", int(_juego_info.get("desbloqueados", 0)), "/", int(_juego_info.get("total", 0)))
	juego_listo.emit(_juego_info)


## La memoria del núcleo puede llegar tarde (PPSSPP la da al arrancar el juego); el aviso se
## comprueba pasados unos segundos.
func sin_memoria() -> bool:
	var r := str(cliente.regiones_info()) if cliente else ""
	diagnostico = diagnostico.get_slice(" · memoria:", 0) + " · memoria: " + r
	print("[logros] memoria a los 15 s: ", r)
	return r.begins_with("0 regiones") or " total 0" in r


func _on_evento(tipo: String, datos: Dictionary) -> void:
	match tipo:
		"logro":
			print("[logros] conseguido: ", datos.get("titulo", ""), " (", datos.get("id", ""), ")")
			# Puntos al día: se suman ya y, cuando el servidor confirma, se leen los suyos.
			var clave_pts := "puntos" if hardcore() else "puntos_casual"
			usuario[clave_pts] = int(usuario.get(clave_pts, 0)) + int(datos.get("puntos", 0))
			get_tree().create_timer(6.0).timeout.connect(refrescar_usuario)
			_forzar_historial = true
			if _clave_juego != "":
				_juego_info = cliente.juego()
				_guardar_juego()
			logro_conseguido.emit(datos)
		"aviso":
			if "Unknown Emulator" in str(datos.get("titulo", "")):
				aviso_emulador = true
		"completado":
			logro_conseguido.emit({"titulo": "¡Juego completado!", "descripcion": "Tienes todos los logros de %s" % _juego_info.get("titulo", "este juego"), "puntos": 0, "insignia": _juego_info.get("insignia", "")})


# ---------- Registro local (para la sección Trofeos) ----------

func _leer_registro() -> Dictionary:
	if not FileAccess.file_exists(Perfiles.archivo("logros.json")):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(Perfiles.archivo("logros.json")))
	if typeof(d) != TYPE_DICTIONARY:
		return {}
	# Quita los avisos del servidor que guardaron versiones anteriores.
	for k in d:
		if typeof(d[k]) == TYPE_DICTIONARY and d[k].has("logros"):
			d[k]["logros"] = Array(d[k].logros).filter(func(l): return not es_aviso(l))
	return d


## «Warning: Unknown Emulator» y compañía: el servidor los manda como logros con id ≥ 101000000.
static func es_aviso(l) -> bool:
	return typeof(l) == TYPE_DICTIONARY and int(l.get("id", 0)) >= 101000000


func _guardar_juego() -> void:
	var e: Dictionary = _juego_info.duplicate()
	e["logros"] = cliente.logros()
	e["ultima"] = int(Time.get_unix_time_from_system())
	e["clave"] = _clave_juego
	_registro[_clave_juego] = e
	var f := FileAccess.open(Perfiles.archivo("logros.json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_registro))
	registro_cambiado.emit()


## Juegos con logros, del más reciente al más antiguo.
func juegos_registrados() -> Array:
	var lista := _registro.values()
	lista.sort_custom(func(a, b): return int(a.get("ultima", 0)) > int(b.get("ultima", 0)))
	return lista


# ---------- Historial de la cuenta (API web de RetroAchievements) ----------
## Con la clave de la API web (Ajustes → Cuentas, se guarda solo en este equipo) se ven todos los
## juegos con logros de la cuenta, también los jugados fuera de Plaii.

const RA_WEB := "https://retroachievements.org"
const RA_MEDIOS := "https://media.retroachievements.org"
var historial: Array = []
var historial_error := ""
var _pidiendo_historial := false
signal historial_cambiado

static func con_web() -> bool:
	return Config.clave("ra_web") != ""


func _ra_web(api: String, params: Dictionary) -> Variant:
	params["y"] = Config.clave("ra_web")
	var q := "&".join(params.keys().map(func(k): return "%s=%s" % [k, str(params[k]).uri_encode()]))
	var http := HTTPRequest.new()
	http.timeout = 25
	add_child(http)
	if http.request(Config.url_servicio("ra_web", RA_WEB) + "/API/" + api + "?" + q, PackedStringArray(["User-Agent: Plaii/%s" % VERSION])) != OK:
		http.queue_free()
		return null
	var r: Array = await http.request_completed
	http.queue_free()
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
		historial_error = "RetroAchievements no responde o no acepta la clave de la API web (código %d)." % r[1]
		return null
	return JSON.parse_string(r[3].get_string_from_utf8())


## Con la clave web: qué archivos admite RetroAchievements para ese juego (para decir qué versión
## hace falta cuando la tuya no está). Lista de juegos de la consola en caché una semana.
func versiones_admitidas(consola: int, nombre: String) -> Array:
	if not con_web():
		return []
	var cache := Datos.u("ra_listas/%d.json" % consola)
	var lista = null
	if FileAccess.file_exists(cache) and Time.get_unix_time_from_system() - FileAccess.get_modified_time(cache) < 7 * 86400:
		lista = JSON.parse_string(FileAccess.get_file_as_string(cache))
	if typeof(lista) != TYPE_ARRAY:
		lista = await _ra_web("API_GetGameList.php", {"i": consola, "f": 1})
		if typeof(lista) != TYPE_ARRAY:
			return []
		DirAccess.make_dir_recursive_absolute(Datos.u("ra_listas"))
		var f := FileAccess.open(cache, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(lista.map(func(g): return {"ID": g.get("ID"), "Title": g.get("Title")})))
	var buscado := BaseLibretro.normalizar(nombre)
	var gid := 0
	for g in lista:
		var t := BaseLibretro.normalizar(str(g.get("Title", "")))
		if t == buscado or (buscado.length() > 6 and (t.begins_with(buscado) or buscado.begins_with(t))):
			gid = int(g.get("ID", 0))
			break
	if gid == 0:
		return []
	var r = await _ra_web("API_GetGameHashes.php", {"i": gid})
	if typeof(r) != TYPE_DICTIONARY:
		return []
	return Array(r.get("Results", [])).map(func(x): return str(x.get("Name", "")))


func _decir_versiones(consola: int, nombre: String) -> void:
	var v := await versiones_admitidas(consola, nombre)
	if not v.is_empty():
		diagnostico += " · versiones admitidas: " + "; ".join(v)
		juego_listo.emit({"motivo": "RetroAchievements admite para este juego: %s." % "; ".join(v.slice(0, 4))})


## Vuelve a leer la cuenta (puntos) del cliente, que el servidor actualiza al conceder cada logro.
func refrescar_usuario() -> void:
	if cliente and conectado:
		var u: Dictionary = cliente.usuario()
		if not u.is_empty():
			usuario = u
			sesion_cambiada.emit()


func _medio(ruta: String) -> String:
	return "" if ruta == "" else Config.url_servicio("ra_web_medios", RA_MEDIOS) + ruta


## Todos los juegos de la cuenta con su progreso (caché de 1 h en el perfil).
var _forzar_historial := false   # tras conseguir un logro, el historial web se vuelve a pedir


func actualizar_historial(forzar := false) -> void:
	if not conectado or not con_web() or _pidiendo_historial:
		return
	forzar = forzar or _forzar_historial
	_forzar_historial = false
	var f := Perfiles.archivo("ra_historial.json")
	if historial.is_empty() and FileAccess.file_exists(f):
		var d = JSON.parse_string(FileAccess.get_file_as_string(f))
		if typeof(d) == TYPE_DICTIONARY:
			historial = d.get("juegos", [])
			if not forzar and Time.get_unix_time_from_system() - float(d.get("fecha", 0)) < 3600:
				historial_cambiado.emit()
				return
	_pidiendo_historial = true
	historial_error = ""
	var nombre := str(usuario.get("usuario", Perfiles.obtener(["ra_usuario"], "")))
	var lista: Array = []
	var desde := 0
	while true:
		var r = await _ra_web("API_GetUserCompletionProgress.php", {"u": nombre, "c": 500, "o": desde})
		if typeof(r) != TYPE_DICTIONARY:
			break
		var res: Array = r.get("Results", [])
		for g in res:
			var hc := int(g.get("NumAwardedHardcore", 0))
			var total := int(g.get("MaxPossible", 0))
			var fecha := str(g.get("MostRecentAwardedDate", ""))
			lista.append({"gid": int(g.get("GameID", 0)), "titulo": str(g.get("Title", "")), "consola": str(g.get("ConsoleName", "")),
				"insignia": _medio(str(g.get("ImageIcon", ""))), "total": total,
				"desbloqueados": hc if hardcore() else int(g.get("NumAwarded", 0)),
				"ultima": int(Time.get_unix_time_from_datetime_string(fecha.substr(0, 19))) if fecha != "" else 0, "web": true})
		desde += res.size()
		if res.is_empty() or desde >= int(r.get("Total", 0)):
			break
	_pidiendo_historial = false
	if not lista.is_empty() or historial_error == "":
		historial = lista
		var fa := FileAccess.open(f, FileAccess.WRITE)
		if fa:
			fa.store_string(JSON.stringify({"fecha": Time.get_unix_time_from_system(), "juegos": lista}))
	historial_cambiado.emit()


## Logros de un juego del historial, con lo conseguido por la cuenta.
func logros_web(gid: int) -> Array:
	var nombre := str(usuario.get("usuario", Perfiles.obtener(["ra_usuario"], "")))
	var r = await _ra_web("API_GetGameInfoAndUserProgress.php", {"g": gid, "u": nombre})
	if typeof(r) != TYPE_DICTIONARY:
		return []
	var res: Array = []
	var logros = r.get("Achievements", {})
	var valores: Array = logros.values() if typeof(logros) == TYPE_DICTIONARY else []
	valores.sort_custom(func(a, b): return int(a.get("DisplayOrder", 0)) < int(b.get("DisplayOrder", 0)))
	for a in valores:
		var fecha := str(a.get("DateEarnedHardcore" if hardcore() else "DateEarned", ""))
		var badge := str(a.get("BadgeName", ""))
		var e := {"titulo": str(a.get("Title", "")), "descripcion": str(a.get("Description", "")), "puntos": int(a.get("Points", 0)),
			"desbloqueado": fecha != "", "insignia": _medio("/Badge/%s.png" % badge), "insignia_bloqueada": _medio("/Badge/%s_lock.png" % badge),
			"tipo": str(a.get("type", "")), "hardcore": str(a.get("DateEarnedHardcore", "")) != ""}
		if fecha != "":
			e["fecha"] = int(Time.get_unix_time_from_datetime_string(fecha.substr(0, 19).replace(" ", "T")))
		var jugadores := int(r.get("NumDistinctPlayers", 0))
		if jugadores > 0:
			e["rareza"] = "%.1f %%" % (100.0 * int(a.get("NumAwarded", 0)) / jugadores)
		res.append(e)
	return res


## Lista de Trofeos: lo jugado en Plaii y, si hay API web, el resto de la cuenta (sin repetir).
func juegos_con_historial() -> Array:
	var lista := juegos_registrados()
	var vistos := {}
	for e in lista:
		vistos[str(e.get("titulo", "")).to_lower()] = true
	for e in historial:
		if not vistos.has(str(e.titulo).to_lower()) and int(e.get("desbloqueados", 0)) + int(e.get("total", 0)) > 0:
			lista.append(e)
	lista.sort_custom(func(a, b): return int(a.get("ultima", 0)) > int(b.get("ultima", 0)))
	return lista


# ---------- HTTP para rcheevos ----------

func _on_peticion(id: int, url: String, post: String, tipo: String) -> void:
	var http := HTTPRequest.new()
	http.timeout = 30.0
	add_child(http)
	var cabeceras := PackedStringArray(["User-Agent: Plaii/%s (%s) %s" % [VERSION, OS.get_name(), cliente.agente()]])
	if post != "":
		cabeceras.append("Content-Type: " + (tipo if tipo != "" else "application/x-www-form-urlencoded"))
	http.request_completed.connect(func(resultado: int, codigo: int, _h, cuerpo: PackedByteArray):
		# Sin respuesta (sin red, DNS…): error que se puede reintentar.
		var estado := codigo if resultado == HTTPRequest.RESULT_SUCCESS else -2
		cliente.responder(id, cuerpo, estado)
		http.queue_free())
	var err := http.request(url, cabeceras, HTTPClient.METHOD_POST if post != "" else HTTPClient.METHOD_GET, post)
	if err != OK:
		cliente.responder(id, PackedByteArray(), -2)
		http.queue_free()


# ---------- Insignias ----------

## Llama a `al_tener(tex)` con la insignia (de la caché, del disco o descargada).
func _insignia_leida(url: String, im: Image) -> void:
	var esperando: Array = _descargando.get(url, [])
	_descargando.erase(url)
	if im == null or im.is_empty():
		return
	_texturas[url] = ImageTexture.create_from_image(im)
	for cb in esperando:
		if cb.is_valid():
			cb.call(_texturas[url])


func insignia(url: String, al_tener: Callable) -> void:
	if url == "":
		return
	if _texturas.has(url):
		al_tener.call(_texturas[url])
		return
	if _descargando.has(url):
		_descargando[url].append(al_tener)
		return
	# Del disco (la caché de Steam de este equipo o las ya bajadas): se leen en otro hilo, que una
	# lista de trofeos son decenas de imágenes y leerlas aquí daba tirones al entrar y salir.
	var archivo := DIR_INSIGNIAS.path_join(url.get_file().validate_filename())
	var en_disco := url if not url.begins_with("http") else ProjectSettings.globalize_path(archivo)
	if FileAccess.file_exists(en_disco):
		_descargando[url] = [al_tener]
		WorkerThreadPool.add_task(func():
			var im := Image.load_from_file(en_disco)
			_insignia_leida.call_deferred(url, im))
		return
	if not url.begins_with("http"):
		return
	_descargando[url] = [al_tener]
	DirAccess.make_dir_recursive_absolute(DIR_INSIGNIAS)
	var http := HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(func(resultado: int, codigo: int, _h, cuerpo: PackedByteArray):
		http.queue_free()
		var esperando: Array = _descargando.get(url, [])
		_descargando.erase(url)
		if resultado != HTTPRequest.RESULT_SUCCESS or codigo != 200:
			return
		var img := Image.new()
		if img.load_png_from_buffer(cuerpo) != OK and img.load_jpg_from_buffer(cuerpo) != OK:
			return
		img.save_png(ProjectSettings.globalize_path(archivo))
		_texturas[url] = ImageTexture.create_from_image(img)
		for cb in esperando:
			if cb.is_valid():
				cb.call(_texturas[url]))
	http.request(url, PackedStringArray(["User-Agent: Plaii/%s" % VERSION]))
