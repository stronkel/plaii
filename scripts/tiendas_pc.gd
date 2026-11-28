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
