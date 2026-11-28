class_name SteamLocal
extends RefCounted
## Juegos de Steam instalados en este equipo, como un sistema más («PC · Steam»).
## Lee las bibliotecas de Steam (libraryfolders.vdf) y sus appmanifest_*.acf; las imágenes salen de la
## caché de Steam (librarycache) o de SteamGridDB. Se abren con steam://rungameid/<id>.

const NO_JUEGOS := ["Proton", "Steam Linux Runtime", "Steamworks Common", "Redistributable", "SteamVR", "Steam Audio"]


static func raiz() -> String:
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
		candidatas += [home + "/.steam/steam", home + "/.local/share/Steam", home + "/.var/app/com.valvesoftware.Steam/.local/share/Steam"]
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
