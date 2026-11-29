class_name AppsMedia
## «Apps» de Media: webs de streaming y servicios abiertos como si fueran aplicaciones (navegador
## a pantalla completa, sin barras), más Jellyfin del NAS y las que añada cada perfil.
## Sin logos de terceros: cada una con su nombre y un color neutro.

const PREDETERMINADAS := [
	{"id": "youtube", "nombre": "YouTube", "url": "https://www.youtube.com"},
	{"id": "netflix", "nombre": "Netflix", "url": "https://www.netflix.com"},
	{"id": "prime", "nombre": "Prime Video", "url": "https://www.primevideo.com"},
	{"id": "disney", "nombre": "Disney+", "url": "https://www.disneyplus.com"},
	{"id": "max", "nombre": "Max", "url": "https://play.max.com"},
	{"id": "movistar", "nombre": "Movistar Plus+", "url": "https://ver.movistarplus.es"},
	{"id": "rtve", "nombre": "RTVE Play", "url": "https://www.rtve.es/play/"},
	{"id": "twitch", "nombre": "Twitch", "url": "https://www.twitch.tv"},
	{"id": "spotify", "nombre": "Spotify", "url": "https://open.spotify.com"},
	{"id": "discord", "nombre": "Discord", "url": "https://discord.com/app"},
]


## Lista visible: Jellyfin (si está configurado) primero, las predeterminadas que no se hayan
## quitado y las propias del perfil.
static func lista() -> Array:
	var r: Array = []
	var jelly := str(Config.obtener(["rutas", "jellyfin"], ""))
	if jelly != "":
		r.append({"id": "jellyfin", "nombre": "Jellyfin", "url": jelly})
	var quitadas = Perfiles.obtener(["media", "quitadas"], [])
	for a in PREDETERMINADAS:
		if not a.id in quitadas:
			r.append(a)
	for a in Perfiles.obtener(["media", "propias"], []):
		r.append({"id": "propia:" + str(a.url), "nombre": str(a.nombre), "url": str(a.url), "propia": true})
	return r


static func anadir(nombre: String, url: String) -> void:
	var p: Array = Perfiles.obtener(["media", "propias"], []).duplicate()
	if not url.begins_with("http"):
		url = "https://" + url
	p.append({"nombre": nombre, "url": url})
	Perfiles.poner(["media", "propias"], p)


static func quitar(app: Dictionary) -> void:
	if app.get("propia", false):
		var p: Array = Perfiles.obtener(["media", "propias"], []).filter(func(a): return str(a.url) != str(app.url))
		Perfiles.poner(["media", "propias"], p)
	elif app.id == "jellyfin":
		Config.poner(["rutas", "jellyfin"], "")
		Config.guardar()
	else:
		var q: Array = Perfiles.obtener(["media", "quitadas"], []).duplicate()
		q.append(app.id)
		Perfiles.poner(["media", "quitadas"], q)


static func color(id: String) -> Color:
	var h := float(hash(id) % 360) / 360.0
	return Color.from_hsv(h, 0.35, 0.55)


# ---------- Navegador a pantalla completa ----------

## Chrome, Edge, Chromium o Brave (modo app, sin barras). {ruta, flatpak} o {}.
static func navegador() -> Dictionary:
	var propio := str(Config.obtener(["rutas", "navegador"], ""))
	if propio != "" and FileAccess.file_exists(propio):
		return {"ruta": propio}
	if OS.get_name() == "Windows":
		for base in [OS.get_environment("ProgramFiles"), OS.get_environment("ProgramFiles(x86)"), OS.get_environment("LOCALAPPDATA")]:
			for rel in ["Google/Chrome/Application/chrome.exe", "Microsoft/Edge/Application/msedge.exe", "BraveSoftware/Brave-Browser/Application/brave.exe"]:
				var r := str(base).path_join(rel)
				if base != "" and FileAccess.file_exists(r):
					return {"ruta": r}
		return {}
	for n in ["google-chrome", "google-chrome-stable", "chromium", "chromium-browser", "microsoft-edge", "brave-browser"]:
		var s := []
		if OS.execute("which", [n], s) == 0 and str(s[0]).strip_edges() != "":
			return {"ruta": str(s[0]).strip_edges()}
	for f in ["com.google.Chrome", "org.chromium.Chromium", "com.microsoft.Edge", "com.brave.Browser"]:
		var s2 := []
		if OS.execute("flatpak", ["info", f], s2) == 0:
			return {"ruta": "flatpak", "flatpak": f}
	return {}


## Abre la web como app a pantalla completa, con un perfil propio de Plaii (las sesiones de
## Netflix, Jellyfin… se quedan guardadas ahí y no se mezclan con tu navegador). {ok, pid, error}
static func abrir(url: String) -> Dictionary:
	var nav := navegador()
	if nav.is_empty():
		return {"ok": false, "pid": -1, "error": "Hace falta Chrome, Edge, Chromium o Brave para abrir las apps de Media."}
	var args := ["--app=" + url, "--start-fullscreen", "--kiosk", "--no-first-run", "--no-default-browser-check"]
	var pid := -1
	if nav.get("ruta") == "flatpak":
		pid = OS.create_process("flatpak", ["run", nav.flatpak] + args)
	else:
		args.append("--user-data-dir=" + ProjectSettings.globalize_path("user://navegador"))
		pid = OS.create_process(nav.ruta, args)
	return {"ok": pid > 0, "pid": pid, "error": "" if pid > 0 else "No se pudo abrir el navegador."}
