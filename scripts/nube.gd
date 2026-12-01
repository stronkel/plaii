class_name Nube
extends Node
## Nube de cada perfil: guarda sus datos (perfil/) y sus partidas y estados (saves/) en
## Plaii/perfiles/<perfil>/ de Google Drive, Dropbox o una carpeta sincronizada (OneDrive, Drive para
## escritorio, iCloud para Windows…). Sincroniza al cargar el perfil y al terminar cada partida.
## Gana la copia más reciente; si cambiaron las dos, la otra se guarda como «(conflicto)». No borra nada.
## Las claves de las apps de Google y Dropbox van en nube.json (fuera del repo).

signal estado(texto: String)
signal sesion_cambiada
signal codigo_google(codigo: String, url: String)

const ARCHIVOS_PERFIL := ["perfil.json", "favoritos.json", "actividad.json", "logros.json", "inicio.json", "claves.json"]
const NOMBRES := {"": "Ninguna", "carpeta": "Carpeta sincronizada", "google": "Google Drive", "dropbox": "Dropbox"}
const PUERTO_DROPBOX := 53682

var ocupada := false
var _claves: Dictionary = {}
var _ids_drive: Dictionary = {}   # carpeta remota relativa → id de Drive
var _servidor: TCPServer


func _ready() -> void:
	for ruta in [OS.get_executable_path().get_base_dir().path_join("nube.json"), Datos.u("nube.json"), "res://config/nube.json"]:
		if FileAccess.file_exists(ruta):
			var d = JSON.parse_string(FileAccess.get_file_as_string(ruta))
			if typeof(d) == TYPE_DICTIONARY:
				_claves = d
				break


static func proveedor() -> String:
	return str(Perfiles.obtener(["nube", "proveedor"], ""))


func tiene_claves(p: String) -> bool:
	match p:
		"google": return _clave("google_client_id") != "" and _clave("google_client_secret") != ""
		"dropbox": return _clave("dropbox_app_key") != ""
	return true


func _clave(k: String) -> String:
	var v := str(_claves.get(k, ""))
	return "" if v.contains("xxxx") or v.contains("XXXX") else v


func _url(servicio: String, por_defecto: String) -> String:
	return str(Config.obtener(["servicios", servicio], por_defecto))


func descripcion() -> String:
	var p := proveedor()
	if p == "":
		return "Ninguna"
	var cuenta := str(Perfiles.obtener(["nube", "cuenta"], ""))
	return NOMBRES[p] + (" · " + cuenta if cuenta != "" and cuenta != NOMBRES[p] else "")


## Carpeta remota de este perfil (puede ser la de otro dispositivo, elegida al conectar).
func _remoto() -> String:
	return "perfiles/" + str(Perfiles.obtener(["nube", "remoto"], Perfiles.actual.get("id", "principal")))


# ---------- Conectar ----------

func conectar_carpeta(ruta: String) -> void:
	var tipo := tipo_carpeta(ruta)
	Perfiles.poner(["nube"], {"proveedor": "carpeta", "carpeta": ruta, "tipo": tipo,
		"cuenta": str(TIPOS_CARPETA.get(tipo, ruta.get_file()))})
	sesion_cambiada.emit()


## Carpetas sincronizadas: con ellas la nube funciona SIN claves ni apps registradas (la app de
## escritorio de Google Drive, OneDrive o Dropbox, o el NAS por la red, ya sincronizan sola).
const TIPOS_CARPETA := {"google_escritorio": "Google Drive (app de escritorio)", "onedrive": "OneDrive",
	"dropbox_escritorio": "Dropbox (app de escritorio)", "icloud": "iCloud Drive", "red": "Carpeta en la red (NAS)"}


static func tipo_carpeta(ruta: String) -> String:
	var r := ruta.replace("\\", "/").to_lower()
	if "google drive" in r or "/mi unidad" in r or "/my drive" in r or "googledrive" in r:
		return "google_escritorio"
	if "onedrive" in r:
		return "onedrive"
	if "dropbox" in r:
		return "dropbox_escritorio"
	if "icloud" in r:
		return "icloud"
	if r.begins_with("//") or r.begins_with("/mnt/") or r.begins_with("/run/media/") or "/gvfs/" in r:
		return "red"
	return ""


## Las carpetas sincronizadas que hay en este equipo: [{tipo, nombre, ruta}].
static func carpetas_sincronizadas() -> Array:
	var res: Array = []
	var casa := OS.get_environment("USERPROFILE") if OS.get_name() == "Windows" else OS.get_environment("HOME")
	var candidatas: Array = []
	if OS.get_name() == "Windows":
		# Google Drive para escritorio monta una unidad (G: suele ser) con «Mi unidad» / «My Drive».
		for letra in "DEFGHIJKLMNOPQRSTUVWXYZ":
			for sub in ["Mi unidad", "My Drive"]:
				candidatas.append("%s:/%s" % [letra, sub])
		for v in ["OneDrive", "OneDriveConsumer", "OneDriveCommercial"]:
			if OS.get_environment(v) != "":
				candidatas.append(OS.get_environment(v).replace("\\", "/"))
		candidatas.append(casa.replace("\\", "/").path_join("iCloudDrive"))
	# Dropbox con la app de Plaii: su carpeta propia (Apps/Plaii) es la misma que usa la conexión directa.
	candidatas += [casa.path_join("Dropbox/Apps/Plaii"), casa.path_join("Dropbox/Aplicaciones/Plaii")]
	candidatas += [casa.path_join("Google Drive"), casa.path_join("Google Drive/My Drive"), casa.path_join("OneDrive"),
		casa.path_join("Dropbox"), casa.path_join("Library/Mobile Documents/com~apple~CloudDocs")]
	for c in candidatas:
		if DirAccess.dir_exists_absolute(c):
			var t := tipo_carpeta(c)
			if t == "" and "icloud" in c.to_lower() or "clouddocs" in c.to_lower():
				t = "icloud"
			res.append({"tipo": t, "nombre": str(TIPOS_CARPETA.get(t, c.get_file())), "ruta": c})
	return res


## En un equipo nuevo, con lo que dice la cuenta (proveedor carpeta de cierto tipo y perfil remoto),
## busca la misma carpeta aquí y la conecta sola. Devuelve la ruta o "".
func conectar_carpeta_como(pendiente: Dictionary) -> String:
	var remoto := str(pendiente.get("remoto", ""))
	var buscar: Array = []
	if DirAccess.dir_exists_absolute(str(pendiente.get("carpeta", ""))):
		buscar.append({"ruta": str(pendiente.carpeta)})
	buscar += carpetas_sincronizadas().filter(func(c): return str(pendiente.get("tipo", "")) == "" or c.tipo == str(pendiente.get("tipo", "")))
	for c in buscar:
		if remoto != "" and DirAccess.dir_exists_absolute(str(c.ruta).path_join("Plaii/perfiles").path_join(remoto)):
			conectar_carpeta(str(c.ruta))
			Perfiles.poner(["nube", "remoto"], remoto)
			Perfiles.poner(["nube_pendiente"], null)
			return str(c.ruta)
	return ""


func desconectar() -> void:
	Perfiles.poner(["nube"], null)
	_ids_drive.clear()
	sesion_cambiada.emit()


## Google: flujo para dispositivos (el código se escribe en el móvil o el PC en google.com/device).
func conectar_google() -> bool:
	var r := await _peticion(_url("google_oauth", "https://oauth2.googleapis.com") + "/device/code", HTTPClient.METHOD_POST,
		{"Content-Type": "application/x-www-form-urlencoded"},
		"client_id=%s&scope=%s" % [_clave("google_client_id").uri_encode(), "https://www.googleapis.com/auth/drive.file".uri_encode()])
	if r.codigo != 200:
		estado.emit("Google no respondió (%d)." % r.codigo)
		return false
	codigo_google.emit(r.json.user_code, r.json.verification_url)
	var espera := float(r.json.get("interval", 5))
	var limite := Time.get_ticks_msec() + int(r.json.get("expires_in", 600)) * 1000
	while Time.get_ticks_msec() < limite:
		await get_tree().create_timer(espera).timeout
		var t := await _peticion(_url("google_oauth", "https://oauth2.googleapis.com") + "/token", HTTPClient.METHOD_POST,
			{"Content-Type": "application/x-www-form-urlencoded"},
			"client_id=%s&client_secret=%s&device_code=%s&grant_type=urn:ietf:params:oauth:grant-type:device_code" % [
				_clave("google_client_id").uri_encode(), _clave("google_client_secret").uri_encode(), str(r.json.device_code).uri_encode()])
		if t.codigo == 200:
			Perfiles.poner(["nube"], {"proveedor": "google", "refresco": t.json.get("refresh_token", ""),
				"acceso": t.json.access_token, "caduca": Time.get_unix_time_from_system() + float(t.json.get("expires_in", 3600)) - 60,
				"cuenta": "Google Drive"})
			_ids_drive.clear()
			sesion_cambiada.emit()
			return true
		var err := str(t.json.get("error", "")) if t.json is Dictionary else ""
		if err == "slow_down":
			espera += 5
		elif err not in ["authorization_pending", ""]:
			estado.emit("Google: %s" % err)
			return false
	estado.emit("Se acabó el tiempo para escribir el código.")
	return false


## Dropbox: se abre el navegador; al aceptar, vuelve a Plaii por 127.0.0.1 (PKCE, sin secreto).
func conectar_dropbox() -> bool:
	var verificador := _aleatorio(64)
	var reto := Marshalls.raw_to_base64(verificador.sha256_buffer()).replace("+", "-").replace("/", "_").trim_suffix("=").trim_suffix("=")
	var redir := "http://127.0.0.1:%d/" % PUERTO_DROPBOX
	_servidor = TCPServer.new()
	if _servidor.listen(PUERTO_DROPBOX, "127.0.0.1") != OK:
		estado.emit("No se pudo esperar la respuesta de Dropbox (puerto ocupado).")
		return false
	var url := _url("dropbox_auth", "https://www.dropbox.com") + "/oauth2/authorize?client_id=%s&response_type=code&code_challenge=%s&code_challenge_method=S256&token_access_type=offline&redirect_uri=%s" % [
		_clave("dropbox_app_key"), reto, redir.uri_encode()]
	OS.shell_open(url)
	estado.emit("Se ha abierto el navegador: entra en Dropbox y acepta.")
	var codigo := ""
	var limite := Time.get_ticks_msec() + 300000
	while codigo == "" and Time.get_ticks_msec() < limite:
		await get_tree().create_timer(0.2).timeout
		if _servidor.is_connection_available():
			var con := _servidor.take_connection()
			await get_tree().create_timer(0.2).timeout
			var pet := con.get_utf8_string(con.get_available_bytes())
			var m := RegEx.create_from_string("[?&]code=([^& ]+)").search(pet)
			if m:
				codigo = m.get_string(1).uri_decode()
			var cuerpo := "<html><body style='font-family:sans-serif;text-align:center;padding:60px'><h2>Plaii conectado a Dropbox</h2><p>Ya puedes volver a Plaii.</p></body></html>"
			con.put_data(("HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: %d\r\nConnection: close\r\n\r\n%s" % [cuerpo.to_utf8_buffer().size(), cuerpo]).to_utf8_buffer())
			con.disconnect_from_host()
	_servidor.stop()
	if codigo == "":
		estado.emit("Dropbox no respondió.")
		return false
	var t := await _peticion(_url("dropbox_api", "https://api.dropboxapi.com") + "/oauth2/token", HTTPClient.METHOD_POST,
		{"Content-Type": "application/x-www-form-urlencoded"},
		"code=%s&grant_type=authorization_code&code_verifier=%s&client_id=%s&redirect_uri=%s" % [codigo.uri_encode(), verificador, _clave("dropbox_app_key"), redir.uri_encode()])
	if t.codigo != 200:
		estado.emit("Dropbox rechazó la conexión (%d)." % t.codigo)
		return false
	Perfiles.poner(["nube"], {"proveedor": "dropbox", "refresco": t.json.get("refresh_token", ""), "acceso": t.json.access_token,
		"caduca": Time.get_unix_time_from_system() + float(t.json.get("expires_in", 14400)) - 60, "cuenta": "Dropbox"})
	sesion_cambiada.emit()
	return true


func _aleatorio(n: int) -> String:
	var abc := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"
	var s := ""
	var c := Crypto.new()
	var bytes := c.generate_random_bytes(n)
	for b in bytes:
		s += abc[b % abc.length()]
	return s


## Token de acceso vigente (lo renueva con el de refresco si ha caducado).
func _token() -> String:
	var n: Dictionary = Perfiles.obtener(["nube"], {})
	if Time.get_unix_time_from_system() < float(n.get("caduca", 0)):
		return str(n.get("acceso", ""))
	var cuerpo := ""
	var url := ""
	if n.proveedor == "google":
		url = _url("google_oauth", "https://oauth2.googleapis.com") + "/token"
		cuerpo = "client_id=%s&client_secret=%s&refresh_token=%s&grant_type=refresh_token" % [
			_clave("google_client_id").uri_encode(), _clave("google_client_secret").uri_encode(), str(n.refresco).uri_encode()]
	else:
		url = _url("dropbox_api", "https://api.dropboxapi.com") + "/oauth2/token"
		cuerpo = "refresh_token=%s&grant_type=refresh_token&client_id=%s" % [str(n.refresco).uri_encode(), _clave("dropbox_app_key")]
	var t := await _peticion(url, HTTPClient.METHOD_POST, {"Content-Type": "application/x-www-form-urlencoded"}, cuerpo)
	if t.codigo != 200:
		return ""
	n.acceso = t.json.access_token
	n.caduca = Time.get_unix_time_from_system() + float(t.json.get("expires_in", 3600)) - 60
	Perfiles.poner(["nube"], n)
	return n.acceso


# ---------- Archivos locales ----------

## Archivos locales de este perfil: «perfil/x.json» y «saves/<sistema>/…» → ruta absoluta.
func _locales() -> Dictionary:
	var res := {}
	for a in ARCHIVOS_PERFIL:
		var r := Perfiles.archivo(a)
		if FileAccess.file_exists(r):
			res["perfil/" + a] = r
	var saves := _dir_saves()
	for sis in Config.sistemas:
		_recorrer(saves.path_join(sis), "saves/" + sis, res)
	return res


func _dir_saves() -> String:
	var base := str(Config.obtener(["rutas", "saves"], ""))
	if base == "":
		base = Datos.u("saves")
	return base.path_join(Perfiles.subcarpeta())


func _recorrer(dir: String, rel: String, res: Dictionary) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		res[rel + "/" + f] = dir.path_join(f)
	for d in DirAccess.get_directories_at(dir):
		_recorrer(dir.path_join(d), rel + "/" + d, res)


func _ruta_local(rel: String) -> String:
	if rel.begins_with("perfil/"):
		return Perfiles.archivo(rel.trim_prefix("perfil/"))
	return _dir_saves().path_join(rel.trim_prefix("saves/"))


# ---------- Sincronizar ----------

## Sincroniza el perfil actual con su nube. Devuelve {subidos, bajados, conflictos} o {} si no hay nube.
func sincronizar() -> Dictionary:
	var p := proveedor()
	if p == "" or ocupada or not tiene_claves(p):
		return {}
	ocupada = true
	estado.emit("Sincronizando con %s…" % NOMBRES[p])
	var res := {"subidos": 0, "bajados": 0, "conflictos": 0, "error": ""}
	var manifiesto := _leer_manifiesto()
	var remotos: Dictionary = await _listar()
	if remotos.has("_error"):
		res.error = remotos._error
		ocupada = false
		estado.emit("Nube: " + res.error)
		return res
	var locales := _locales()
	var claves := {}
	for k in locales: claves[k] = true
	for k in remotos: claves[k] = true
	for rel in claves:
		var l_mtime := FileAccess.get_modified_time(locales[rel]) if locales.has(rel) else 0
		var antes: Dictionary = manifiesto.get(rel, {})
		var local_cambio: bool = locales.has(rel) and int(antes.get("l", -1)) != l_mtime
		var remoto_cambio: bool = remotos.has(rel) and str(antes.get("r", "")) != str(remotos[rel].token)
		var accion := ""
		if locales.has(rel) and not remotos.has(rel):
			accion = "subir"
		elif remotos.has(rel) and not locales.has(rel):
			accion = "bajar"
		elif local_cambio and not remoto_cambio:
			accion = "subir"
		elif remoto_cambio and not local_cambio:
			accion = "bajar"
		elif local_cambio and remoto_cambio and antes.is_empty():
			# Primera vez que este dispositivo se une a este perfil de la nube: manda la nube.
			if rel.begins_with("saves/") and FileAccess.get_file_as_bytes(locales[rel]) != PackedByteArray():
				DirAccess.copy_absolute(locales[rel], _con_sufijo(locales[rel]))
				res.conflictos += 1
			accion = "bajar"
		elif local_cambio and remoto_cambio:
			# Las dos cambiaron: gana la más reciente; la otra se guarda aparte.
			res.conflictos += 1
			if int(remotos[rel].get("mtime", 0)) > l_mtime:
				DirAccess.copy_absolute(locales[rel], _con_sufijo(locales[rel]))
				accion = "bajar"
			else:
				accion = "subir"
		match accion:
			"subir":
				var token = await _subir(rel, locales[rel])
				if token == null:
					continue
				manifiesto[rel] = {"l": l_mtime, "r": str(token)}
				res.subidos += 1
			"bajar":
				var destino := _ruta_local(rel)
				DirAccess.make_dir_recursive_absolute(destino.get_base_dir())
				if not await _bajar(rel, remotos[rel], destino):
					continue
				manifiesto[rel] = {"l": FileAccess.get_modified_time(destino), "r": str(remotos[rel].token)}
				res.bajados += 1
			_:
				if locales.has(rel) and remotos.has(rel):
					manifiesto[rel] = {"l": l_mtime, "r": str(remotos[rel].token)}
	_guardar_manifiesto(manifiesto)
	ocupada = false
	estado.emit("Nube al día: %d subidos, %d bajados%s." % [res.subidos, res.bajados,
		(", %d en conflicto (guardados aparte)" % res.conflictos) if res.conflictos > 0 else ""])
	return res


func _con_sufijo(ruta: String) -> String:
	return "%s (conflicto %s).%s" % [ruta.get_basename(), Time.get_datetime_string_from_system().replace(":", "-"), ruta.get_extension()]


func _leer_manifiesto() -> Dictionary:
	var r := Perfiles.archivo("nube_estado.json")
	if FileAccess.file_exists(r):
		var d = JSON.parse_string(FileAccess.get_file_as_string(r))
		if typeof(d) == TYPE_DICTIONARY and d.get("_remoto", "") == _remoto() and d.get("_proveedor", "") == proveedor():
			return d.get("archivos", {})
	return {}


func _guardar_manifiesto(m: Dictionary) -> void:
	var f := FileAccess.open(Perfiles.archivo("nube_estado.json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"_remoto": _remoto(), "_proveedor": proveedor(), "archivos": m}))


## perfil.json se sube sin la sesión de la nube (cada dispositivo conecta la suya) y al bajarlo se
## conserva la sesión local.
func _preparar_subida(rel: String, ruta: String) -> PackedByteArray:
	if rel != "perfil/perfil.json":
		return FileAccess.get_file_as_bytes(ruta)
	var d = JSON.parse_string(FileAccess.get_file_as_string(ruta))
	if typeof(d) == TYPE_DICTIONARY:
		d.erase("nube")
	return JSON.stringify(d, "  ").to_utf8_buffer()


func _tras_bajar(rel: String, destino: String, datos: PackedByteArray) -> bool:
	if rel == "perfil/perfil.json":
		var d = JSON.parse_string(datos.get_string_from_utf8())
		if typeof(d) != TYPE_DICTIONARY:
			return false
		d["nube"] = Perfiles.obtener(["nube"], {})
		datos = JSON.stringify(d, "  ").to_utf8_buffer()
	var f := FileAccess.open(destino, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(datos)
	f.close()
	return true


# ---------- Proveedores ----------

## {rel: {token, mtime, id?}} de todo lo que hay en la carpeta remota del perfil.
func _listar() -> Dictionary:
	match proveedor():
		"carpeta":
			var raiz := str(Perfiles.obtener(["nube", "carpeta"], "")).path_join("Plaii").path_join(_remoto())
			var res := {}
			var archivos := {}
			_recorrer(raiz.path_join("perfil"), "perfil", archivos)
			_recorrer(raiz.path_join("saves"), "saves", archivos)
			for rel in archivos:
				var m := FileAccess.get_modified_time(archivos[rel])
				res[rel] = {"token": str(m), "mtime": m, "ruta": archivos[rel]}
			return res
		"google":
			return await _listar_drive()
		"dropbox":
			return await _listar_dropbox()
	return {}


func _subir(rel: String, ruta: String) -> Variant:
	var datos := _preparar_subida(rel, ruta)
	match proveedor():
		"carpeta":
			var destino := str(Perfiles.obtener(["nube", "carpeta"], "")).path_join("Plaii").path_join(_remoto()).path_join(rel)
			DirAccess.make_dir_recursive_absolute(destino.get_base_dir())
			var f := FileAccess.open(destino, FileAccess.WRITE)
			if f == null:
				return null
			f.store_buffer(datos)
			f.close()
			return str(FileAccess.get_modified_time(destino))
		"google":
			return await _subir_drive(rel, datos)
		"dropbox":
			var arg := JSON.stringify({"path": "/Plaii/%s/%s" % [_remoto(), rel], "mode": "overwrite", "mute": true})
			var r := await _peticion(_url("dropbox_content", "https://content.dropboxapi.com") + "/2/files/upload", HTTPClient.METHOD_POST,
				{"Authorization": "Bearer " + await _token(), "Dropbox-API-Arg": arg, "Content-Type": "application/octet-stream"}, "", datos)
			return r.json.get("rev") if r.codigo == 200 else null
	return null


func _bajar(rel: String, info: Dictionary, destino: String) -> bool:
	var datos := PackedByteArray()
	match proveedor():
		"carpeta":
			datos = FileAccess.get_file_as_bytes(info.ruta)
		"google":
			var r := await _peticion(_url("google_api", "https://www.googleapis.com") + "/drive/v3/files/%s?alt=media" % info.id,
				HTTPClient.METHOD_GET, {"Authorization": "Bearer " + await _token()})
			if r.codigo != 200:
				return false
			datos = r.cuerpo
		"dropbox":
			var r := await _peticion(_url("dropbox_content", "https://content.dropboxapi.com") + "/2/files/download", HTTPClient.METHOD_POST,
				{"Authorization": "Bearer " + await _token(), "Dropbox-API-Arg": JSON.stringify({"path": "/Plaii/%s/%s" % [_remoto(), rel]})})
			if r.codigo != 200:
				return false
			datos = r.cuerpo
	return _tras_bajar(rel, destino, datos)


# Google Drive: carpetas por id (con el permiso drive.file solo se ven los archivos de Plaii).
func _listar_drive() -> Dictionary:
	var raiz = await _carpeta_drive("Plaii/" + _remoto(), false)
	if raiz == null:
		return {}
	var res := {}
	var pendientes: Array = [[raiz, ""]]
	while not pendientes.is_empty():
		var p: Array = pendientes.pop_back()
		var token := ""
		while true:
			var q := "'%s' in parents and trashed=false" % p[0]
			var url := _url("google_api", "https://www.googleapis.com") + "/drive/v3/files?q=%s&fields=%s&pageSize=1000%s" % [
				q.uri_encode(), "nextPageToken,files(id,name,mimeType,modifiedTime,md5Checksum)".uri_encode(), ("&pageToken=" + token) if token != "" else ""]
			var r := await _peticion(url, HTTPClient.METHOD_GET, {"Authorization": "Bearer " + await _token()})
			if r.codigo != 200:
				return {"_error": "Google Drive no responde (%d)" % r.codigo}
			for f in r.json.get("files", []):
				var rel: String = (p[1] + "/" + f.name).trim_prefix("/")
				if f.mimeType == "application/vnd.google-apps.folder":
					_ids_drive["Plaii/" + _remoto() + "/" + rel] = f.id
					pendientes.append([f.id, rel])
				else:
					res[rel] = {"token": f.get("md5Checksum", f.modifiedTime), "mtime": Time.get_unix_time_from_datetime_string(str(f.modifiedTime).left(19)), "id": f.id}
			token = str(r.json.get("nextPageToken", ""))
			if token == "":
				break
	return res


## Id de una carpeta de Drive («Plaii/perfiles/x/saves/gba»), creándola si hace falta.
func _carpeta_drive(ruta: String, crear := true) -> Variant:
	if _ids_drive.has(ruta):
		return _ids_drive[ruta]
	var padre := "root"
	var hecho := ""
	for parte in ruta.split("/"):
		hecho = (hecho + "/" + parte).trim_prefix("/")
		if _ids_drive.has(hecho):
			padre = _ids_drive[hecho]
			continue
		var q := "name='%s' and '%s' in parents and mimeType='application/vnd.google-apps.folder' and trashed=false" % [parte.replace("'", "\\\\'"), padre]
		var r := await _peticion(_url("google_api", "https://www.googleapis.com") + "/drive/v3/files?q=%s&fields=files(id)" % q.uri_encode(),
			HTTPClient.METHOD_GET, {"Authorization": "Bearer " + await _token()})
		if r.codigo == 200 and not r.json.get("files", []).is_empty():
			padre = r.json.files[0].id
		elif crear:
			var c := await _peticion(_url("google_api", "https://www.googleapis.com") + "/drive/v3/files?fields=id", HTTPClient.METHOD_POST,
				{"Authorization": "Bearer " + await _token(), "Content-Type": "application/json"},
				JSON.stringify({"name": parte, "mimeType": "application/vnd.google-apps.folder", "parents": [padre]}))
			if c.codigo != 200:
				return null
			padre = c.json.id
		else:
			return null
		_ids_drive[hecho] = padre
	return padre


func _subir_drive(rel: String, datos: PackedByteArray) -> Variant:
	var carpeta = await _carpeta_drive(("Plaii/%s/%s" % [_remoto(), rel]).get_base_dir())
	if carpeta == null:
		return null
	var nombre := rel.get_file()
	# ¿Existe ya? Entonces se actualiza su contenido.
	var q := "name='%s' and '%s' in parents and trashed=false" % [nombre.replace("'", "\\\\'"), carpeta]
	var r := await _peticion(_url("google_api", "https://www.googleapis.com") + "/drive/v3/files?q=%s&fields=files(id)" % q.uri_encode(),
		HTTPClient.METHOD_GET, {"Authorization": "Bearer " + await _token()})
	var subida := _url("google_upload", "https://www.googleapis.com") + "/upload/drive/v3/files"
	var resp: Dictionary
	if r.codigo == 200 and not r.json.get("files", []).is_empty():
		resp = await _peticion(subida + "/%s?uploadType=media&fields=md5Checksum,modifiedTime" % r.json.files[0].id, HTTPClient.METHOD_PATCH,
			{"Authorization": "Bearer " + await _token(), "Content-Type": "application/octet-stream"}, "", datos)
	else:
		var limite := "plaii" + _aleatorio(16)
		var meta := JSON.stringify({"name": nombre, "parents": [carpeta]})
		var cuerpo := ("--%s\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n%s\r\n--%s\r\nContent-Type: application/octet-stream\r\n\r\n" % [limite, meta, limite]).to_utf8_buffer()
		cuerpo.append_array(datos)
		cuerpo.append_array(("\r\n--%s--" % limite).to_utf8_buffer())
		resp = await _peticion(subida + "?uploadType=multipart&fields=md5Checksum,modifiedTime", HTTPClient.METHOD_POST,
			{"Authorization": "Bearer " + await _token(), "Content-Type": "multipart/related; boundary=" + limite}, "", cuerpo)
	if resp.codigo != 200:
		return null
	return resp.json.get("md5Checksum", resp.json.get("modifiedTime", ""))


func _listar_dropbox() -> Dictionary:
	var res := {}
	var url := _url("dropbox_api", "https://api.dropboxapi.com") + "/2/files/list_folder"
	var cuerpo := JSON.stringify({"path": "/Plaii/" + _remoto(), "recursive": true})
	while true:
		var r := await _peticion(url, HTTPClient.METHOD_POST, {"Authorization": "Bearer " + await _token(), "Content-Type": "application/json"}, cuerpo)
		if r.codigo == 409:
			return {}   # todavía no hay carpeta
		if r.codigo != 200:
			return {"_error": "Dropbox no responde (%d)" % r.codigo}
		var prefijo := ("/Plaii/" + _remoto() + "/").to_lower()
		for e in r.json.get("entries", []):
			if e.get(".tag") == "file":
				var rel: String = str(e.path_display).substr(prefijo.length())
				res[rel] = {"token": e.rev, "mtime": Time.get_unix_time_from_datetime_string(str(e.server_modified).left(19))}
		if not r.json.get("has_more", false):
			break
		url = _url("dropbox_api", "https://api.dropboxapi.com") + "/2/files/list_folder/continue"
		cuerpo = JSON.stringify({"cursor": r.json.cursor})
	return res


## Perfiles que hay en esta nube: [{id, nombre, color}] (para elegir el tuyo en un dispositivo nuevo).
func perfiles_remotos() -> Array:
	var res: Array = []
	var guardado := str(Perfiles.obtener(["nube", "remoto"], ""))
	var ids: Array = []
	match proveedor():
		"carpeta":
			var base := str(Perfiles.obtener(["nube", "carpeta"], "")).path_join("Plaii/perfiles")
			if DirAccess.dir_exists_absolute(base):
				ids = Array(DirAccess.get_directories_at(base))
		"google":
			var raiz = await _carpeta_drive("Plaii/perfiles", false)
			if raiz != null:
				var r := await _peticion(_url("google_api", "https://www.googleapis.com") + "/drive/v3/files?q=%s&fields=files(id,name)" % (
					"'%s' in parents and mimeType='application/vnd.google-apps.folder' and trashed=false" % raiz).uri_encode(),
					HTTPClient.METHOD_GET, {"Authorization": "Bearer " + await _token()})
				for f in r.json.get("files", []) if r.codigo == 200 else []:
					ids.append(f.name)
					_ids_drive["Plaii/perfiles/" + f.name] = f.id
		"dropbox":
			var r := await _peticion(_url("dropbox_api", "https://api.dropboxapi.com") + "/2/files/list_folder", HTTPClient.METHOD_POST,
				{"Authorization": "Bearer " + await _token(), "Content-Type": "application/json"}, JSON.stringify({"path": "/Plaii/perfiles"}))
			for e in r.json.get("entries", []) if r.codigo == 200 else []:
				if e.get(".tag") == "folder":
					ids.append(e.name)
	for id in ids:
		Perfiles.poner(["nube", "remoto"], id)
		var lista: Dictionary = await _listar()
		var nombre: String = id
		var color := "#6d6af5"
		if lista.has("perfil/perfil.json"):
			var tmp := Datos.u("nube_tmp.json")
			if await _bajar("perfil/perfil.json", lista["perfil/perfil.json"], tmp):
				var d = JSON.parse_string(FileAccess.get_file_as_string(tmp))
				if typeof(d) == TYPE_DICTIONARY:
					nombre = str(d.get("nombre", id))
					color = str(d.get("color", color))
		res.append({"id": id, "nombre": nombre, "color": color})
	Perfiles.poner(["nube", "remoto"], guardado if guardado != "" else null)
	return res


# ---------- HTTP ----------

func _peticion(url: String, metodo: int, cabeceras: Dictionary = {}, texto := "", binario := PackedByteArray()) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 60.0
	add_child(http)
	var cab := PackedStringArray()
	for k in cabeceras:
		cab.append("%s: %s" % [k, cabeceras[k]])
	var err: int
	if binario.size() > 0:
		err = http.request_raw(url, cab, metodo, binario)
	else:
		err = http.request(url, cab, metodo, texto)
	if err != OK:
		http.queue_free()
		return {"codigo": 0, "json": {}, "cuerpo": PackedByteArray()}
	var r: Array = await http.request_completed
	http.queue_free()
	var cuerpo: PackedByteArray = r[3]
	# Solo se interpreta como JSON lo que lo parece (las descargas son binarias).
	var json = JSON.parse_string(cuerpo.get_string_from_utf8()) if cuerpo.size() < 2000000 and cuerpo.size() > 0 and cuerpo[0] == 0x7B else null
	return {"codigo": r[1] if r[0] == HTTPRequest.RESULT_SUCCESS else 0, "json": json if typeof(json) == TYPE_DICTIONARY else {}, "cuerpo": cuerpo}
