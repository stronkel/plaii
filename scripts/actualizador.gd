class_name Actualizador
extends Node
## Actualizaciones de Plaii desde el propio programa, para cualquiera que lo tenga. GitHub Actions
## publica cada versión en el repo PÚBLICO stronkel/plaii-versiones (solo los zips; el código sigue
## privado), que se lee sin claves. Si ahí no hay nada y hay un token de GitHub de solo lectura
## (claves.github), se mira también el repo privado (versiones con el paquete de consolas).
## Instalar: se baja el zip, se descomprime aparte y, al cerrar Plaii, un pequeño guion copia los
## archivos nuevos encima y vuelve a abrir Plaii. Las partidas, perfiles y ajustes no se tocan
## (viven en la carpeta de datos del usuario, no junto al programa).

signal estado(texto: String)
signal hay_nueva(version: String)

const REPO := "stronkel/plaii-versiones"      # público: sin token
const REPO_PRIVADO := "stronkel/plaii"          # con token (claves.github)

var nueva := {}          # {version, asset_url, nombre, tam, notas} si hay una más nueva
var ocupado := false
var fase := ""           # "" | "descargando" | "preparando" | "reiniciando" | "al_cerrar"
var ultima_comprobacion := 0      # Time.get_unix_time_from_system() de la última comprobación
var ultimo_resultado := ""
var _al_cerrar := {}     # {carpeta, destino, programa}: se instala cuando Plaii se cierre
var _token := false      # si la versión encontrada es del repo privado (hace falta el token)


func repo() -> String:
	return str(Config.obtener(["interfaz", "repo_versiones"], REPO))


static func version_actual() -> int:
	return str(ProjectSettings.get_setting("plaii/version_publica", "0")).to_int()


static func _numero(tag: String) -> int:
	return tag.trim_prefix("v").get_slice(".", 0).to_int()   # «v44.34» → 44 (el .34 es la compilación)


func _cabeceras(binario := false) -> PackedStringArray:
	var c := PackedStringArray(["User-Agent: Plaii", "Accept: " + ("application/octet-stream" if binario else "application/vnd.github+json")])
	var t := Config.clave("github")
	if t != "" and _token:   # al repo público no se le manda nunca el token
		c.append("Authorization: Bearer " + t)
	return c


## Mira la última versión publicada. Devuelve un texto para enseñar.
func comprobar() -> String:
	var t := await _comprobar_en(repo(), false)
	if nueva.is_empty() and Config.clave("github") != "":
		var t2 := await _comprobar_en(REPO_PRIVADO, true)
		if not nueva.is_empty() or t.begins_with("Sin") or t.begins_with("Aún"):
			t = t2
	ultima_comprobacion = int(Time.get_unix_time_from_system())
	ultimo_resultado = t
	return t


func _comprobar_en(repositorio: String, con_token: bool) -> String:
	_token = con_token
	var http := HTTPRequest.new()
	http.timeout = 15.0
	add_child(http)
	var api := str(Config.obtener(["servicios", "github"], "https://api.github.com"))   # local en pruebas
	http.request("%s/repos/%s/releases/latest" % [api, repositorio], _cabeceras())
	var r: Array = await http.request_completed
	http.queue_free()
	if r[0] != HTTPRequest.RESULT_SUCCESS:
		return "Sin conexión con GitHub."
	if r[1] == 404 or r[1] == 401:
		if con_token:
			return "El token de GitHub no sirve para el repositorio (¿caducado o sin permiso de lectura?)."
		return "Aún no hay versiones publicadas para actualizar desde Plaii."
	if r[1] != 200:
		return "GitHub respondió %d." % r[1]
	var d = JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())
	if typeof(d) != TYPE_DICTIONARY:
		return "Respuesta rara de GitHub."
	var v := _numero(str(d.get("tag_name", "")))
	nueva = {}
	if v <= version_actual():
		return "Tienes la última versión (%d)." % version_actual()
	var buscar: String = {"Windows": "windows", "macOS": "macos"}.get(OS.get_name(), "linux")
	for a in d.get("assets", []):
		var n := str(a.get("name", ""))
		if n.ends_with(".zip") and buscar in n:
			nueva = {"version": str(v), "asset_url": str(a.get("url", "")), "nombre": n, "tam": int(a.get("size", 0)),
				"notas": _resumen_notas(str(d.get("body", "")))}
	if nueva.is_empty():
		return "Hay una versión %d, pero sin archivo para este sistema." % v
	hay_nueva.emit(str(v))
	return "Hay una versión nueva: %d (%s)." % [v, String.humanize_size(int(nueva.tam))]


## Primeras líneas útiles de las notas de la versión (sin títulos ni enlaces de descarga).
static func _resumen_notas(cuerpo: String) -> String:
	var lineas: Array = []
	for l in cuerpo.split("\n"):
		var t := l.strip_edges().trim_prefix("- ").trim_prefix("* ")
		if t == "" or t.begins_with("#") or "Plaii-" in t or t.begins_with("**"):
			continue
		lineas.append(t)
		if lineas.size() >= 3:
			break
	return " · ".join(lineas)


## Baja e instala la versión nueva. al_cerrar = false: Plaii se cierra y se vuelve a abrir ya;
## true: se deja preparada y se instala cuando cierres Plaii (sin reabrirlo).
func instalar(app: Node, al_cerrar := false) -> void:
	if nueva.is_empty() or ocupado:
		return
	if OS.has_feature("editor"):
		estado.emit("Desde el editor no se instala nada.")
		return
	ocupado = true
	fase = "descargando"
	ProgresoDescargas.empezar("plaii", "Plaii %s" % nueva.version, null, int(nueva.get("tam", 0)))
	estado.emit("Bajando la versión %s…" % nueva.version)
	var zip := Datos.u("actualizacion/%s" % nueva.nombre)
	DirAccess.make_dir_recursive_absolute(zip.get_base_dir())
	# GitHub contesta con una redirección a un enlace firmado: se pide sin seguirla y se baja el
	# archivo de ese enlace sin el token (el almacén rechaza peticiones que lo llevan).
	var http := HTTPRequest.new()
	http.max_redirects = 0
	http.timeout = 30.0
	add_child(http)
	http.request(str(nueva.asset_url), _cabeceras(true))
	var r: Array = await http.request_completed
	http.queue_free()
	var destino := ""
	for h in r[2]:
		if str(h).to_lower().begins_with("location:"):
			destino = str(h).substr(9).strip_edges()
	var baja := HTTPRequest.new()
	baja.download_file = zip
	baja.download_chunk_size = 256 * 1024
	add_child(baja)
	ProgresoDescargas.usar("plaii", baja)
	if destino != "":
		baja.request(destino, PackedStringArray(["User-Agent: Plaii"]))
	elif r[1] == 200:
		baja.request(str(nueva.asset_url), _cabeceras(true))
	else:
		baja.queue_free()
		_fallo("No se pudo bajar (GitHub respondió %d)." % r[1])
		return
	var rb: Array = await baja.request_completed
	baja.queue_free()
	if rb[0] != HTTPRequest.RESULT_SUCCESS or rb[1] != 200:
		_fallo("No se pudo bajar la versión nueva.")
		return
	fase = "preparando"
	ProgresoDescargas.fase("plaii", "Preparando la instalación")
	estado.emit("Preparando la instalación…")
	var carpeta := zip.get_base_dir().path_join("v" + str(nueva.version))
	var e := _descomprimir_mac(zip, carpeta) if OS.get_name() == "macOS" else _descomprimir(zip, carpeta)
	if e != "":
		_fallo(e)
		return
	# Mac: si el zip trae la carpeta «Plaii» por encima de Plaii.app, se copia lo de dentro.
	if OS.get_name() == "macOS" and not DirAccess.dir_exists_absolute(carpeta.path_join("Plaii.app")):
		for d in DirAccess.get_directories_at(carpeta):
			if DirAccess.dir_exists_absolute(carpeta.path_join(d).path_join("Plaii.app")):
				carpeta = carpeta.path_join(d)
				break
	var programa := OS.get_executable_path()
	var dir_programa := Datos.dir_programa()
	if OS.get_name() == "macOS":
		programa = dir_programa.path_join("Plaii.app")
	if not _escribible(dir_programa):
		_fallo("No se puede escribir en %s. Descomprime a mano: %s" % [dir_programa, carpeta])
		return
	ProgresoDescargas.terminar("plaii")
	if al_cerrar:
		_al_cerrar = {"carpeta": carpeta, "destino": dir_programa, "programa": programa}
		fase = "al_cerrar"
		ocupado = false
		estado.emit("La versión %s se instalará al cerrar Plaii." % nueva.version)
		return
	fase = "reiniciando"
	for s in [3, 2, 1]:
		estado.emit("Versión %s lista: Plaii se reinicia en %d…" % [nueva.version, s])
		await get_tree().create_timer(1.0).timeout
	_lanzar_guion(carpeta, dir_programa, programa, true)
	MenuEncendido.antes_de_apagar(app)   # guarda configuración y nube antes de cerrar
	get_tree().quit()


func _fallo(texto: String) -> void:
	ocupado = false
	fase = ""
	ProgresoDescargas.terminar("plaii")
	estado.emit(texto)


## Si quedó una versión preparada para «al cerrar», se instala ahora (sin volver a abrir Plaii).
func _notification(what: int) -> void:
	if (what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE) and not _al_cerrar.is_empty():
		var a := _al_cerrar
		_al_cerrar = {}
		_lanzar_guion(a.carpeta, a.destino, a.programa, false)


## Mac: con ditto, que guarda los permisos de ejecución y la firma de Plaii.app (ZIPReader no).
static func _descomprimir_mac(zip: String, carpeta: String) -> String:
	DirAccess.make_dir_recursive_absolute(carpeta)
	if OS.execute("/usr/bin/ditto", ["-x", "-k", zip, carpeta]) != 0:
		return "No se pudo descomprimir la versión nueva."
	return ""


static func _descomprimir(zip: String, carpeta: String) -> String:
	var z := ZIPReader.new()
	if z.open(zip) != OK:
		return "El archivo bajado no es un zip válido."
	for f in z.get_files():
		if f.ends_with("/"):
			continue
		# Por si el zip trae una carpeta de primer nivel (Plaii-windows/…), se quita.
		var rel := f
		var primero := f.get_slice("/", 0)
		if f.count("/") >= 1 and primero.begins_with("Plaii-"):
			rel = f.substr(primero.length() + 1)
		var ruta := carpeta.path_join(rel)
		DirAccess.make_dir_recursive_absolute(ruta.get_base_dir())
		var a := FileAccess.open(ruta, FileAccess.WRITE)
		if a == null:
			z.close()
			return "No se pudo descomprimir %s." % rel
		a.store_buffer(z.read_file(f))
	z.close()
	return ""


static func _escribible(dir: String) -> bool:
	var prueba := dir.path_join(".plaii_prueba")
	var f := FileAccess.open(prueba, FileAccess.WRITE)
	if f == null:
		return false
	f.close()
	DirAccess.remove_absolute(prueba)
	return true


## Guion que espera a que Plaii se cierre, copia lo nuevo encima y lo vuelve a abrir.
static func _lanzar_guion(origen: String, destino: String, programa: String, reabrir := true) -> void:
	var pid := OS.get_process_id()
	if OS.get_name() == "Windows":
		var bat := origen.get_base_dir().path_join("instalar.bat")
		var o := origen.replace("/", "\\")
		var d := destino.replace("/", "\\")
		var p := programa.replace("/", "\\")
		var f := FileAccess.open(bat, FileAccess.WRITE)
		f.store_string("@echo off\r\n:esperar\r\ntasklist /FI \"PID eq %d\" | find \"%d\" >nul\r\nif not errorlevel 1 (timeout /t 1 /nobreak >nul & goto esperar)\r\n" % [pid, pid]
			+ "robocopy \"%s\" \"%s\" /E /NFL /NDL /NJH /NJS >nul\r\n" % [o, d] + ("start \"\" \"%s\"\r\n" % p if reabrir else ""))
		f.close()
		OS.create_process("cmd.exe", ["/c", bat.replace("/", "\\")])
	elif OS.get_name() == "macOS":
		# Se copia encima (Plaii.app, nucleos, incluido…) y se abre la app con «open».
		var sh := origen.get_base_dir().path_join("instalar.sh")
		var f := FileAccess.open(sh, FileAccess.WRITE)
		f.store_string("#!/bin/sh\nwhile kill -0 %d 2>/dev/null; do sleep 1; done\n/bin/cp -Rf \"%s\"/. \"%s\"/\n" % [pid, origen, destino]
			+ ("/usr/bin/open \"%s\"\n" % programa if reabrir else ""))
		f.close()
		OS.execute("/bin/chmod", ["+x", sh])
		OS.create_process("/bin/sh", [sh])
	else:
		var sh := origen.get_base_dir().path_join("instalar.sh")
		var f := FileAccess.open(sh, FileAccess.WRITE)
		f.store_string("#!/bin/sh\nwhile kill -0 %d 2>/dev/null; do sleep 1; done\ncp -rf \"%s\"/. \"%s\"/\nchmod +x \"%s\"\n" % [pid, origen, destino, programa] + ("\"%s\" &\n" % programa if reabrir else ""))
		f.close()
		OS.execute("chmod", ["+x", sh])
		OS.create_process("/bin/sh", [sh])
