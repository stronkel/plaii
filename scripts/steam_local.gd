class_name SteamLocal
extends RefCounted
## Juegos de Steam instalados en este equipo, como un sistema más («PC · Steam»).
## Lee las bibliotecas de Steam (libraryfolders.vdf) y sus appmanifest_*.acf; las imágenes salen de la
## caché de Steam (librarycache) o de SteamGridDB. Se abren con steam://rungameid/<id>.

const NO_JUEGOS := ["Proton", "Steam Linux Runtime", "Steamworks Common", "Redistributable", "SteamVR", "Steam Audio"]


static var _raiz := "-"   # «-» = sin mirar todavía


## Carpeta de Steam. Se mira una vez (en Windows, preguntar al registro lanza un proceso: 50–100 ms
## que, repetidos por cada imagen de cada juego de Steam, trababan la Biblioteca).
static func raiz() -> String:
	if _raiz == "-":
		_raiz = _buscar_raiz()
	return _raiz


static func _buscar_raiz() -> String:
	var candidatas: Array = []
	if OS.get_name() == "Windows":
		var salida := []
		if OS.execute("reg", ["query", "HKCU\\Software\\Valve\\Steam", "/v", "SteamPath"], salida) == 0 and not salida.is_empty():
			var m := RegEx.create_from_string("SteamPath\\s+REG_SZ\\s+(.+)").search(str(salida[0]))
			if m:
				candidatas.append(m.get_string(1).strip_edges().replace("\\", "/"))
		candidatas.append("C:/Program Files (x86)/Steam")
	else:
		var home := OS.get_environment("HOME")
		candidatas += [home + "/.steam/steam", home + "/.local/share/Steam", home + "/.var/app/com.valvesoftware.Steam/.local/share/Steam",
			home + "/Library/Application Support/Steam"]
	for c in candidatas:
		if DirAccess.dir_exists_absolute(c.path_join("steamapps")):
			return c
	return ""


static func bibliotecas(r: String) -> Array:
	var res: Array = [r]
	var vdf := r.path_join("steamapps/libraryfolders.vdf")
	if FileAccess.file_exists(vdf):
		for m in RegEx.create_from_string("\"path\"\\s+\"([^\"]+)\"").search_all(FileAccess.get_file_as_string(vdf)):
			var p := m.get_string(1).replace("\\\\", "/").replace("\\", "/")
			if not p in res and DirAccess.dir_exists_absolute(p):
				res.append(p)
	return res


## [{nombre, archivo: "<id>.steam", ruta: "steam://<id>", appid}] ordenados por nombre.
static func juegos() -> Array:
	var r := raiz()
	if r == "":
		return []
	var res: Array = []
	var vistos := {}
	var re_nombre := RegEx.create_from_string("\"name\"\\s+\"([^\"]+)\"")
	var re_id := RegEx.create_from_string("\"appid\"\\s+\"(\\d+)\"")
	for lib in bibliotecas(r):
		var dir: String = lib.path_join("steamapps")
		for f in DirAccess.get_files_at(dir):
			if not (f.begins_with("appmanifest_") and f.ends_with(".acf")):
				continue
			var txt := FileAccess.get_file_as_string(dir.path_join(f))
			var mn := re_nombre.search(txt)
			var mi := re_id.search(txt)
			if mn == null or mi == null:
				continue
			var nombre := mn.get_string(1)
			var id := mi.get_string(1)
			if vistos.has(id) or NO_JUEGOS.any(func(x): return nombre.contains(x)):
				continue
			vistos[id] = true
			res.append({"nombre": nombre, "archivo": id + ".steam", "ruta": "steam://" + id, "appid": id})
	# Comprados pero no instalados (de la Steam Web API, si está configurada): se instalan desde Plaii.
	if str(Config.obtener(["interfaz", "no_instalados"], "si")) == "si":
		var ruta := Steam.archivo_biblioteca()
		if FileAccess.file_exists(ruta):
			var d = JSON.parse_string(FileAccess.get_file_as_string(ruta))
			if typeof(d) == TYPE_DICTIONARY:
				for g in d.get("juegos", []):
					if not vistos.has(g.appid) and not NO_JUEGOS.any(func(x): return str(g.nombre).contains(x)):
						vistos[g.appid] = true
						res.append({"nombre": g.nombre, "archivo": g.appid + ".steam", "ruta": "steam://" + g.appid, "appid": g.appid, "instalado": false})
	res.sort_custom(func(a, b): return a.nombre.naturalnocasecmp_to(b.nombre) < 0)
	return res


## Imagen de la caché de Steam: tipo "cover" (600×900), "hero" o "icon" (cabecera). "" si no está.
static func imagen_local(appid: String, tipo: String) -> String:
	var r := raiz()
	if r == "":
		return ""
	var cache := r.path_join("appcache/librarycache")
	var nombres: Array = {"cover": ["library_600x900.jpg", "library_600x900_2x.jpg"], "hero": ["library_hero.jpg"],
		"icon": ["header.jpg", "library_600x900.jpg"]}.get(tipo, [])
	for n in nombres:
		for ruta in [cache.path_join("%s_%s" % [appid, n]), cache.path_join(appid).path_join(n)]:
			if FileAccess.file_exists(ruta):
				return ruta
	return ""


static func lanzar(juego: Dictionary) -> Dictionary:
	var id := str(juego.get("appid", juego.archivo.get_basename()))
	# Sin instalar: Steam abre su ventana de instalación (en Big Picture, a pantalla completa).
	var err := OS.shell_open(("steam://install/" if juego.get("instalado", true) == false else "steam://rungameid/") + id)
	return {"ok": err == OK, "pid": -1, "etiqueta": "Steam", "error": "" if err == OK else "No se pudo abrir Steam."}


# ---------- Sin clave: lo que guarda el propio Steam en este equipo ----------

const BASE_ID64 := 76561197960265728
const CDN_ICONO := "https://cdn.cloudflare.steamstatic.com/steamcommunity/public/images/apps/%s/%s"


## Cuenta con la que se entró en Steam en este equipo (la última usada): {id64, nombre, usuario}.
static var _cuenta := {}
static var _cuenta_fecha := -1


## La cuenta de Steam de este equipo (la última que entró). Se relee solo si cambia el archivo.
static func cuenta_local() -> Dictionary:
	var r := raiz()
	if r == "":
		return {}
	var f := r.path_join("config/loginusers.vdf")
	if not FileAccess.file_exists(f):
		return {}
	var fecha := FileAccess.get_modified_time(f)
	if fecha == _cuenta_fecha:
		return _cuenta
	_cuenta_fecha = fecha
	_cuenta = _leer_cuenta(f)
	return _cuenta


static func _leer_cuenta(f: String) -> Dictionary:
	var d: Dictionary = vdf(FileAccess.get_file_as_string(f)).get("users", {})
	var elegido := {}
	for id in d:
		var u: Dictionary = d[id]
		if elegido.is_empty() or str(u.get("MostRecent", u.get("mostrecent", "0"))) == "1":
			elegido = {"id64": str(id), "nombre": str(u.get("PersonaName", "")), "usuario": str(u.get("AccountName", ""))}
	return elegido


static func id_cuenta(id64: String) -> int:
	return int(id64) - BASE_ID64


## Avatar guardado por Steam (config/avatarcache/<id64>.png), o "".
static func avatar_local(id64: String) -> String:
	var a := raiz().path_join("config/avatarcache/%s.png" % id64)
	return a if FileAccess.file_exists(a) else ""


## Juegos con tiempo jugado en este equipo: appid → {minutos, ultima}.
static func jugados(id64: String) -> Dictionary:
	var f := raiz().path_join("userdata/%d/config/localconfig.vdf" % id_cuenta(id64))
	if not FileAccess.file_exists(f):
		return {}
	var d := vdf(FileAccess.get_file_as_string(f))
	var apps: Dictionary = _bajar(d, ["UserLocalConfigStore", "Software", "Valve", "Steam", "apps"])
	if apps.is_empty():
		apps = _bajar(d, ["UserLocalConfigStore", "Software", "valve", "Steam", "apps"])
	var res := {}
	for id in apps:
		var a: Dictionary = apps[id] if apps[id] is Dictionary else {}
		var minutos := int(a.get("Playtime", a.get("playtime", 0)))
		var ultima := int(a.get("LastPlayed", 0))
		if minutos > 0 or ultima > 0:
			res[str(id)] = {"minutos": minutos, "ultima": ultima}
	return res


## Juegos de la cuenta que Steam ya tiene en su caché de biblioteca (comprados, instalados o no).
static func ids_biblioteca() -> Array:
	var cache := raiz().path_join("appcache/librarycache")
	var ids := {}
	if DirAccess.dir_exists_absolute(cache):
		for d in DirAccess.get_directories_at(cache):
			if d.is_valid_int():
				ids[d] = true
		for f in DirAccess.get_files_at(cache):
			var p := f.get_slice("_", 0)
			if p.is_valid_int():
				ids[p] = true
	return ids.keys()


## Logros de un juego con lo conseguido por la cuenta, de la caché de estadísticas de Steam
## (appcache/stats). Solo están los juegos que Steam ha abierto en este equipo.
static func logros_locales(id64: String, appid: String) -> Array:
	var dir := raiz().path_join("appcache/stats")
	var f_esquema := dir.path_join("UserGameStatsSchema_%s.bin" % appid)
	if not FileAccess.file_exists(f_esquema):
		return []
	var esquema := kv_binario(FileAccess.get_file_as_bytes(f_esquema))
	var juego: Dictionary = {}
	if esquema.get(appid) is Dictionary:
		juego = esquema[appid]
	elif esquema.size() == 1 and esquema.values()[0] is Dictionary:
		juego = esquema.values()[0]
	var stats: Dictionary = juego.get("stats", {})
	var f_usuario := dir.path_join("UserGameStats_%d_%s.bin" % [id_cuenta(id64), appid])
	var usuario: Dictionary = kv_binario(FileAccess.get_file_as_bytes(f_usuario)) if FileAccess.file_exists(f_usuario) else {}
	if usuario.has("cache") and usuario.cache is Dictionary:
		usuario = usuario.cache
	var res: Array = []
	for sid in stats:
		var st = stats[sid]
		if not st is Dictionary or not st.has("bits"):
			continue
		var mio: Dictionary = usuario.get(str(sid), {}) if usuario.get(str(sid), {}) is Dictionary else {}
		var bits_hechos := int(mio.get("data", 0))
		var tiempos: Dictionary = mio.get("AchievementTimes", {}) if mio.get("AchievementTimes", {}) is Dictionary else {}
		for b in st.bits:
			var a = st.bits[b]
			if not a is Dictionary:
				continue
			var bit := int(a.get("bit", b))
			var disp: Dictionary = a.get("display", {}) if a.get("display", {}) is Dictionary else {}
			var hecho := ((bits_hechos >> bit) & 1) == 1
			var icono := str(disp.get("icon", ""))
			var gris := str(disp.get("icon_gray", ""))
			res.append({"id": str(a.get("name", b)), "titulo": _texto(disp.get("name", a.get("name", ""))),
				"descripcion": "" if (str(disp.get("hidden", "0")) == "1" and not hecho) else _texto(disp.get("desc", "")),
				"desbloqueado": hecho, "fecha": int(tiempos.get(str(bit), 0)) if hecho else 0,
				"insignia": CDN_ICONO % [appid, icono] if icono != "" else "",
				"insignia_bloqueada": CDN_ICONO % [appid, gris] if gris != "" else ""})
	return res


## Texto en el idioma del usuario (los esquemas traen {english, spanish, latam…} o un texto).
static func _texto(v: Variant) -> String:
	if v is Dictionary:
		for k in ["spanish", "latam", "english"]:
			if v.has(k) and str(v[k]) != "":
				return str(v[k])
		for k in v:
			if k != "token":
				return str(v[k])
		return ""
	return str(v)


static func _bajar(d: Dictionary, ruta: Array) -> Dictionary:
	var n: Variant = d
	for k in ruta:
		if not n is Dictionary:
			return {}
		var siguiente: Variant = null
		for clave in n:
			if str(clave).to_lower() == str(k).to_lower():
				siguiente = n[clave]
				break
		n = siguiente
	return n if n is Dictionary else {}


## VDF de texto de Valve ("clave" "valor" y "clave" { … }) a diccionario.
static func vdf(texto: String) -> Dictionary:
	var pila: Array = [{}]
	var clave: Variant = null
	var i := 0
	var n := texto.length()
	while i < n:
		var c := texto[i]
		if c == "\"":
			var j := i + 1
			var s := ""
			while j < n and texto[j] != "\"":
				if texto[j] == "\\" and j + 1 < n:
					j += 1
				s += texto[j]
				j += 1
			i = j + 1
			if clave == null:
				clave = s
			else:
				pila[-1][clave] = s
				clave = null
			continue
		if c == "{":
			var nuevo := {}
			if clave != null:
				pila[-1][clave] = nuevo
			pila.append(nuevo)
			clave = null
		elif c == "}":
			if pila.size() > 1:
				pila.pop_back()
		elif c == "/" and i + 1 < n and texto[i + 1] == "/":
			while i < n and texto[i] != "\n":
				i += 1
		i += 1
	return pila[0]


## KeyValues binario de Valve (cachés de appcache) a diccionario.
static func kv_binario(b: PackedByteArray) -> Dictionary:
	var pos := [0]
	return _kv_nodo(b, pos)


static func _kv_cadena(b: PackedByteArray, pos: Array) -> String:
	var ini: int = pos[0]
	var fin := ini
	while fin < b.size() and b[fin] != 0:
		fin += 1
	pos[0] = fin + 1
	return b.slice(ini, fin).get_string_from_utf8()


static func _kv_nodo(b: PackedByteArray, pos: Array) -> Dictionary:
	var d := {}
	while pos[0] < b.size():
		var tipo: int = b[pos[0]]
		pos[0] += 1
		if tipo == 8 or tipo == 11:
			break
		var nombre := _kv_cadena(b, pos)
		match tipo:
			0:
				d[nombre] = _kv_nodo(b, pos)
			1:
				d[nombre] = _kv_cadena(b, pos)
			2, 4:
				d[nombre] = b.decode_s32(pos[0])
				pos[0] += 4
			3:
				d[nombre] = b.decode_float(pos[0])
				pos[0] += 4
			6:
				pos[0] += 4
			7, 10:
				d[nombre] = b.decode_s64(pos[0])
				pos[0] += 8
			5:
				# Cadena ancha (UTF-16) terminada en dos ceros.
				var ini: int = pos[0]
				while pos[0] + 1 < b.size() and not (b[pos[0]] == 0 and b[pos[0] + 1] == 0):
					pos[0] += 2
				d[nombre] = b.slice(ini, pos[0]).get_string_from_utf16()
				pos[0] += 2
			_:
				return d   # tipo desconocido: se para aquí
	return d
