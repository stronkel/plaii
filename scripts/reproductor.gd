class_name Reproductor
## Películas, música y vídeos: Plaii abre un reproductor instalado a pantalla completa (como hace
## con los emuladores) y vuelve al cerrarlo. Godot no reproduce vídeo de verdad (solo Theora), así
## que se usa mpv (preferido: se maneja con el mando) o VLC. Home (Guía) lo cierra y vuelve.

## Busca mpv y VLC instalados. {"id", "ruta", "flatpak"} o {}.
static func encontrar() -> Dictionary:
	var propio := str(Config.obtener(["rutas", "reproductor"], ""))
	if propio != "" and FileAccess.file_exists(propio):
		return {"id": "vlc" if propio.to_lower().contains("vlc") else "mpv", "ruta": propio}
	if OS.get_name() == "Windows":
		var pf := [OS.get_environment("ProgramFiles"), OS.get_environment("ProgramFiles(x86)"), OS.get_environment("LOCALAPPDATA").path_join("Programs")]
		for base in pf:
			for par in [["mpv", "mpv/mpv.exe"], ["vlc", "VideoLAN/VLC/vlc.exe"]]:
				var r: String = str(base).path_join(par[1])
				if base != "" and FileAccess.file_exists(r):
					return {"id": par[0], "ruta": r}
		var scoop := OS.get_environment("USERPROFILE").path_join("scoop/apps/mpv/current/mpv.exe")
		if FileAccess.file_exists(scoop):
			return {"id": "mpv", "ruta": scoop}
		return {}
	if OS.get_name() == "macOS":
		for par in [["vlc", "/Applications/VLC.app/Contents/MacOS/VLC"], ["mpv", "/Applications/mpv.app/Contents/MacOS/mpv"],
				["mpv", "/opt/homebrew/bin/mpv"], ["mpv", "/usr/local/bin/mpv"]]:
			if FileAccess.file_exists(par[1]):
				return {"id": par[0], "ruta": par[1]}
		return {}
	for par in [["mpv", "mpv"], ["vlc", "vlc"]]:
		var salida := []
		if OS.execute("which", [par[1]], salida) == 0 and str(salida[0]).strip_edges() != "":
			return {"id": par[0], "ruta": str(salida[0]).strip_edges()}
	for par in [["mpv", "io.mpv.Mpv"], ["vlc", "org.videolan.VLC"]]:
		var s2 := []
		if OS.execute("flatpak", ["info", par[1]], s2) == 0:
			return {"id": par[0], "ruta": "flatpak", "flatpak": par[1]}
	return {}


## Argumentos para abrir un disco (dvd, bluray, cd_audio) o un archivo/URL.
static func argumentos(rep: Dictionary, que: String, unidad: String) -> Array:
	var u := unidad if unidad.begins_with("/") else unidad.trim_suffix("\\")
	if rep.id == "mpv":
		var base := ["--fs", "--force-window=yes", "--input-gamepad=yes", "--idle=no"]
		match que:
			"dvd": return base + ["--dvd-device=" + u, "dvd://"]
			"bluray": return base + ["--bluray-device=" + u, "bd://"]
			"cd_audio": return base + ["--cdrom-device=" + u, "cdda://"]
			_: return base + [que]
	var v := ["--fullscreen", "--play-and-exit", "--no-video-title-show"]
	var disp := u if u.begins_with("/") else u + "/"
	match que:
		"dvd": return v + ["dvd://" + disp]
		"bluray": return v + ["bluray://" + disp]
		"cd_audio": return v + ["cdda://" + disp]
		_: return v + [que]


## Lanza el reproductor. {ok, pid, error, etiqueta}
static func abrir(que: String, unidad := "") -> Dictionary:
	var rep := encontrar()
	if rep.is_empty():
		return {"ok": false, "pid": -1, "error": "Para ver películas y escuchar CD hace falta mpv o VLC instalados (gratis). Plaii los abre a pantalla completa.", "etiqueta": ""}
	var args := argumentos(rep, que, unidad)
	var pid := -1
	if rep.get("ruta") == "flatpak":
		pid = OS.create_process("flatpak", ["run", rep.flatpak] + args)
	else:
		pid = OS.create_process(rep.ruta, args)
	if pid <= 0:
		return {"ok": false, "pid": -1, "error": "No se pudo abrir %s." % rep.id, "etiqueta": rep.id}
	return {"ok": true, "pid": pid, "error": "", "etiqueta": "mpv" if rep.id == "mpv" else "VLC"}
