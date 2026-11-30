class_name TiendasPC
extends RefCounted
## Juegos instalados de Epic Games y GOG, como sistemas «PC · Epic» y «PC · GOG».
##   Epic: manifiestos del lanzador (Windows) o de Heroic/legendary (Linux, Steam Deck).
##   GOG: registro de Windows (GOG Galaxy o instaladores de GOG); se abre su .exe y se mide el tiempo.
## Las carátulas salen de SteamGridDB (por nombre).


static func epic() -> Array:
	var res: Array = []
	if OS.get_name() == "Windows":
		var dir := OS.get_environment("PROGRAMDATA").replace("\\", "/").path_join("Epic/EpicGamesLauncher/Data/Manifests")
		if DirAccess.dir_exists_absolute(dir):
			for f in DirAccess.get_files_at(dir):
				if not f.ends_with(".item"):
					continue
				var d = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(f)))
				if typeof(d) != TYPE_DICTIONARY or d.get("bIsIncompleteInstall", false):
					continue
				var categorias: Array = d.get("AppCategories", [])
				if not categorias.is_empty() and not "games" in categorias:
					continue   # Unreal Engine y otras aplicaciones
				var app := str(d.get("AppName", ""))
				var uri := "com.epicgames.launcher://apps/%s%%3A%s%%3A%s?action=launch&silent=true" % [d.get("CatalogNamespace", ""), d.get("CatalogItemId", ""), app] \
					if str(d.get("CatalogNamespace", "")) != "" else "com.epicgames.launcher://apps/%s?action=launch&silent=true" % app
				res.append({"nombre": str(d.get("DisplayName", app)), "archivo": app + ".epic", "ruta": "epic://" + app, "uri": uri})
		# Comprados sin instalar: el lanzador guarda el catálogo de la cuenta en catcache.bin (JSON en
		# base64). A abre su ventana de instalación.
		if str(Config.obtener(["interfaz", "no_instalados"], "si")) == "si":
			var instalados := {}
			for j in res:
				instalados[str(j.archivo).get_basename()] = true
			var cache := OS.get_environment("PROGRAMDATA").replace("\\", "/").path_join("Epic/EpicGamesLauncher/Data/Catalog/catcache.bin")
			for item in catalogo_epic(cache):
				var app := str(item.app)
				if app == "" or instalados.has(app):
					continue
				instalados[app] = true
				res.append({"nombre": str(item.nombre), "archivo": app + ".epic", "ruta": "epic://" + app, "instalado": false,
					"uri": "com.epicgames.launcher://apps/%s%%3A%s%%3A%s?action=install" % [item.ns, item.id, app]})
	else:
		var home := OS.get_environment("HOME")
		for base in [home + "/.config/heroic", home + "/.var/app/com.heroicgameslauncher.hgl/config/heroic"]:
			var ruta: String = base.path_join("legendaryConfig/legendary/installed.json")
			if FileAccess.file_exists(ruta):
				var d = JSON.parse_string(FileAccess.get_file_as_string(ruta))
				var instalados := {}
				if typeof(d) == TYPE_DICTIONARY:
					for app in d:
						instalados[app] = true
						res.append({"nombre": str(d[app].get("title", app)), "archivo": str(app) + ".epic", "ruta": "epic://" + str(app),
							"uri": "heroic://launch/legendary/" + str(app)})
				# Comprados sin instalar (metadatos de legendary): Heroic ofrece instalarlos al abrirlos.
				var meta: String = base.path_join("legendaryConfig/legendary/metadata")
				if str(Config.obtener(["interfaz", "no_instalados"], "si")) == "si" and DirAccess.dir_exists_absolute(meta):
					for f in DirAccess.get_files_at(meta):
						var m = JSON.parse_string(FileAccess.get_file_as_string(meta.path_join(f)))
						if typeof(m) != TYPE_DICTIONARY:
							continue
						var app := str(m.get("app_name", f.get_basename()))
						var cats: Array = m.get("metadata", {}).get("categories", []).map(func(c): return str(c.get("path", "")))
						if instalados.has(app) or (not cats.is_empty() and not "games" in cats):
							continue
						res.append({"nombre": str(m.get("app_title", app)), "archivo": app + ".epic", "ruta": "epic://" + app,
							"uri": "heroic://launch/legendary/" + app, "instalado": false})
				break
	res.sort_custom(func(a, b): return a.nombre.naturalnocasecmp_to(b.nombre) < 0)
	return res


## Juegos del catálogo de la cuenta de Epic guardado por su lanzador: [{app, nombre, ns, id}].
static func catalogo_epic(ruta: String) -> Array:
	var res: Array = []
	if not FileAccess.file_exists(ruta):
		return res
	var texto := FileAccess.get_file_as_string(ruta).strip_edges()
	var crudo := Marshalls.base64_to_raw(texto)
	var d = JSON.parse_string(crudo.get_string_from_utf8()) if not crudo.is_empty() else JSON.parse_string(texto)
	if typeof(d) != TYPE_ARRAY:
		return res
	for e in d:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var cats: Array = e.get("categories", []).map(func(c): return str(c.get("path", "")) if typeof(c) == TYPE_DICTIONARY else "")
		if not "games" in cats or e.get("mainGameItem") != null:
			continue   # DLC, complementos y aplicaciones
		var app := ""
		for r in e.get("releaseInfo", []):
			if typeof(r) == TYPE_DICTIONARY and str(r.get("appId", "")) != "":
				app = str(r.appId)
				break
		if app != "":
			res.append({"app": app, "nombre": str(e.get("title", app)), "ns": str(e.get("namespace", "")), "id": str(e.get("id", ""))})
	return res


static func gog() -> Array:
	var res: Array = []
	if OS.get_name() != "Windows":
		return res
	var salida := []
	for clave in ["HKLM\\SOFTWARE\\WOW6432Node\\GOG.com\\Games", "HKLM\\SOFTWARE\\GOG.com\\Games"]:
		salida.clear()
		if OS.execute("reg", ["query", clave, "/s"], salida) == 0 and not salida.is_empty():
			break
	if salida.is_empty():
		return res
	var actual := {}
	for linea in str(salida[0]).split("\n"):
		linea = linea.strip_edges()
		if linea.begins_with("HKEY_"):
			_cerrar_gog(actual, res)
			actual = {"id": linea.get_file()}
			continue
		var m := RegEx.create_from_string("^(\\w+)\\s+REG_\\w+\\s+(.*)$").search(linea)
		if m:
			actual[m.get_string(1)] = m.get_string(2).strip_edges()
	_cerrar_gog(actual, res)
	res.sort_custom(func(a, b): return a.nombre.naturalnocasecmp_to(b.nombre) < 0)
	return res


static func _cerrar_gog(d: Dictionary, res: Array) -> void:
	var exe := str(d.get("exe", "")).replace("\\", "/")
	if exe == "" or str(d.get("gameName", "")) == "" or not FileAccess.file_exists(exe):
		return
	res.append({"nombre": str(d.gameName), "archivo": str(d.id) + ".gog", "ruta": "gog://" + str(d.id), "exe": exe,
		"dir": str(d.get("workingDir", d.get("path", exe.get_base_dir()))).replace("\\", "/")})


static func lanzar(sistema_id: String, juego: Dictionary) -> Dictionary:
	if sistema_id == "epic":
		var err := OS.shell_open(str(juego.get("uri", "")))
		return {"ok": err == OK, "pid": -1, "etiqueta": "Epic", "error": "" if err == OK else "No se pudo abrir el lanzador de Epic."}
	return WindowsClasico.abrir_exe(str(juego.get("exe", "")), str(juego.get("dir", "")), [], "GOG")
