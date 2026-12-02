class_name CuentaPlaii
extends Node
## Cuenta de Plaii: una cuenta de Matrix (por defecto en matrix.org; vale cualquier servidor) que
## identifica al perfil en cualquier equipo. Será también la cuenta de la Plaza.
##
## Entrar: con QR (OAuth 2.0 «código de dispositivo», RFC 8628, en servidores con Matrix
## Authentication Service como matrix.org): se escanea con el móvil y se aprueba allí, sin escribir
## contraseñas con el mando. En servidores antiguos, usuario y contraseña (la contraseña no se guarda).
##
## Qué guarda en la cuenta (datos de cuenta, solo los ve el dueño; el servidor los guarda sin cifrar):
##   · «net.plaii.perfil»: nombre, color, foto, tema, favoritos, «Jugar a continuación», páginas de
##     Inicio, dónde está la biblioteca y dónde está la nube del perfil.
##   · «net.plaii.actividad»: el historial de partidas (se juntan las de todos los equipos).
##   · «net.plaii.logros»: los trofeos de RetroAchievements que ya conoce el perfil.
##   · «net.plaii.secretos» (decisión de Antonio, 2-12: «que la cuenta lo lleve todo»): claves de
##     servicios, sesión de RetroAchievements y el permiso de la nube (Google Drive / Dropbox), para
##     que en un equipo nuevo baste con entrar en la cuenta.
## Los bloques van comprimidos (gzip + base64) y troceados si pasan de BLOQUE.
## Cada equipo trae lo de la cuenta al arrancar si es más nuevo que lo suyo (gana lo último guardado;
## el historial se suma).

signal codigo(url_completa: String, codigo_usuario: String, url: String)
signal estado(texto: String)
signal cambiada

const TIPO_DATOS := "net.plaii.perfil"
const SERVIDOR := "matrix.org"
const CLIENTE_URI := "https://github.com/stronkel/plaii"
const ARCHIVOS := ["favoritos.json", "pendientes.json", "inicio.json"]
const BLOQUES := ["actividad", "logros", "secretos"]   # net.plaii.<bloque>
const BLOQUE := 48000   # caracteres por trozo (los datos de cuenta de Matrix admiten ~64 KB por tipo)

var _cancelado := false


# ---------- Sesión (en perfil.json del perfil, como la de RetroAchievements) ----------

static func sesion() -> Dictionary:
	var s = Perfiles.obtener(["cuenta"], {})
	return s if typeof(s) == TYPE_DICTIONARY else {}


static func conectada() -> bool:
	return str(sesion().get("acceso", "")) != ""


static func usuario() -> String:
	return str(sesion().get("usuario", ""))


func cerrar_sesion() -> void:
	var s := sesion()
	if not s.is_empty() and str(s.get("revocar", "")) != "":
		_http(str(s.revocar), HTTPClient.METHOD_POST, {"Content-Type": "application/x-www-form-urlencoded"},
			"token=%s&client_id=%s" % [str(s.get("acceso", "")).uri_encode(), str(s.get("cliente", "")).uri_encode()])
	Perfiles.poner(["cuenta"], null)
	cambiada.emit()


func cancelar() -> void:
	_cancelado = true


# ---------- Descubrir el servidor ----------

## «matrix.org» → https://matrix-client.matrix.org (por .well-known). Ajustes → «servicios.matrix»
## lo cambia (pruebas o servidor propio).
func base_url(servidor: String) -> String:
	var fijo := str(Config.obtener(["servicios", "matrix"], ""))
	if fijo != "":
		return fijo.trim_suffix("/")
	var s := servidor.strip_edges().trim_prefix("https://").trim_prefix("http://").trim_suffix("/")
	if s == "":
		s = SERVIDOR
	var r := await _http("https://%s/.well-known/matrix/client" % s, HTTPClient.METHOD_GET)
	if r.codigo == 200 and typeof(r.json) == TYPE_DICTIONARY:
		var b = r.json.get("m.homeserver", {}).get("base_url", "")
		if str(b) != "":
			return str(b).trim_suffix("/")
	return "https://" + s


func _metadatos(base: String) -> Dictionary:
	for ruta in ["/_matrix/client/v1/auth_metadata", "/_matrix/client/unstable/org.matrix.msc2965/auth_metadata"]:
		var r := await _http(base + ruta, HTTPClient.METHOD_GET)
		if r.codigo == 200 and typeof(r.json) == TYPE_DICTIONARY:
			return r.json
	return {}


# ---------- Entrar ----------

## Devuelve "" si entró, o el motivo. Con QR emite `codigo` para enseñarlo.
func entrar(servidor := "") -> String:
	_cancelado = false
	estado.emit("Buscando el servidor…")
	var base := await base_url(servidor)
	var meta := await _metadatos(base)
	if meta.is_empty():
		return "clave"   # servidor sin OAuth: usuario y contraseña
	if not "urn:ietf:params:oauth:grant-type:device_code" in Array(meta.get("grant_types_supported", [])) or str(meta.get("device_authorization_endpoint", "")) == "":
		return "Ese servidor no permite entrar con código desde otro dispositivo."
	# Registro del cliente (dinámico: cada instalación de Plaii se registra a sí misma).
	var reg := await _http(str(meta.registration_endpoint), HTTPClient.METHOD_POST, {"Content-Type": "application/json"}, JSON.stringify({
		"client_name": "Plaii", "client_uri": CLIENTE_URI, "application_type": "native",
		"grant_types": ["urn:ietf:params:oauth:grant-type:device_code", "refresh_token"],
		"token_endpoint_auth_method": "none", "response_types": []}))
	if reg.codigo >= 300 or typeof(reg.json) != TYPE_DICTIONARY or str(reg.json.get("client_id", "")) == "":
		return "El servidor no aceptó a Plaii como aplicación (%d)." % reg.codigo
	var cliente := str(reg.json.client_id)
	var disp := _id_dispositivo()
	var estables := "urn:matrix:client:api:*" in Array(meta.get("scopes_supported", []))
	var ambito := ("urn:matrix:client:api:* urn:matrix:client:device:%s" if estables else
		"urn:matrix:org.matrix.msc2967.client:api:* urn:matrix:org.matrix.msc2967.client:device:%s") % disp
	var dc := await _http(str(meta.device_authorization_endpoint), HTTPClient.METHOD_POST, {"Content-Type": "application/x-www-form-urlencoded"},
		"client_id=%s&scope=%s" % [cliente.uri_encode(), ambito.uri_encode()])
	if dc.codigo != 200 or typeof(dc.json) != TYPE_DICTIONARY:
		return "El servidor no dio código (%d)." % dc.codigo
	codigo.emit(str(dc.json.get("verification_uri_complete", dc.json.get("verification_uri", ""))), str(dc.json.get("user_code", "")), str(dc.json.get("verification_uri", "")))
	estado.emit("Escanea el código con el móvil y acepta allí.")
	var espera := float(dc.json.get("interval", 5))
	var limite := Time.get_ticks_msec() + int(dc.json.get("expires_in", 600)) * 1000
	while Time.get_ticks_msec() < limite:
		await get_tree().create_timer(espera).timeout
		if _cancelado:
			return "Cancelado."
		var t := await _http(str(meta.token_endpoint), HTTPClient.METHOD_POST, {"Content-Type": "application/x-www-form-urlencoded"},
			"grant_type=urn:ietf:params:oauth:grant-type:device_code&device_code=%s&client_id=%s" % [str(dc.json.device_code).uri_encode(), cliente.uri_encode()])
		if t.codigo == 200 and typeof(t.json) == TYPE_DICTIONARY:
			return await _guardar_sesion(base, {"acceso": str(t.json.access_token), "refresco": str(t.json.get("refresh_token", "")),
				"caduca": Time.get_unix_time_from_system() + float(t.json.get("expires_in", 300)) - 30, "cliente": cliente,
				"token_url": str(meta.token_endpoint), "revocar": str(meta.get("revocation_endpoint", "")), "dispositivo": disp})
		var err := str(t.json.get("error", "")) if typeof(t.json) == TYPE_DICTIONARY else ""
		if err == "slow_down":
			espera += 5
		elif err not in ["authorization_pending", ""]:
			return "No se aceptó (%s)." % err
	return "Se acabó el tiempo para aceptar."


## Servidores sin OAuth (los de antes): usuario y contraseña; la contraseña no se guarda.
func entrar_clave(servidor: String, usuario_t: String, clave: String) -> String:
	var base := await base_url(servidor)
	var r := await _http(base + "/_matrix/client/v3/login", HTTPClient.METHOD_POST, {"Content-Type": "application/json"}, JSON.stringify({
		"type": "m.login.password", "identifier": {"type": "m.id.user", "user": usuario_t}, "password": clave,
		"initial_device_display_name": "Plaii (%s)" % OS.get_name()}))
	if r.codigo != 200 or typeof(r.json) != TYPE_DICTIONARY:
		return "Usuario o contraseña incorrectos." if r.codigo == 403 else "El servidor no respondió (%d)." % r.codigo
	return await _guardar_sesion(base, {"acceso": str(r.json.access_token), "dispositivo": str(r.json.get("device_id", ""))})


func _guardar_sesion(base: String, s: Dictionary) -> String:
	s["base"] = base
	var w := await _http(base + "/_matrix/client/v3/account/whoami", HTTPClient.METHOD_GET, {"Authorization": "Bearer " + str(s.acceso)})
	if w.codigo != 200 or typeof(w.json) != TYPE_DICTIONARY:
		return "El servidor no confirmó la cuenta (%d)." % w.codigo
	s["usuario"] = str(w.json.user_id)
	_sesion_temporal = s
	return ""


## Tras entrar, la sesión se guarda en el perfil que toque (el actual o uno nuevo).
var _sesion_temporal := {}


func sesion_pendiente() -> Dictionary:
	return _sesion_temporal


func guardar_en_perfil_actual(s: Dictionary = {}) -> void:
	Perfiles.poner(["cuenta"], s if not s.is_empty() else _sesion_temporal)
	_sesion_temporal = {}
	cambiada.emit()


static func _id_dispositivo() -> String:
	const LETRAS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var r := RandomNumberGenerator.new()
	r.randomize()
	var s := "PLAII"
	for _i in 8:
		s += LETRAS[r.randi_range(0, LETRAS.length() - 1)]
	return s


# ---------- Token ----------

func _acceso(s: Dictionary) -> String:
	if str(s.get("refresco", "")) != "" and Time.get_unix_time_from_system() >= float(s.get("caduca", 0)):
		var t := await _http(str(s.token_url), HTTPClient.METHOD_POST, {"Content-Type": "application/x-www-form-urlencoded"},
			"grant_type=refresh_token&refresh_token=%s&client_id=%s" % [str(s.refresco).uri_encode(), str(s.cliente).uri_encode()])
		if t.codigo == 200 and typeof(t.json) == TYPE_DICTIONARY:
			s["acceso"] = str(t.json.access_token)
			s["refresco"] = str(t.json.get("refresh_token", s.refresco))
			s["caduca"] = Time.get_unix_time_from_system() + float(t.json.get("expires_in", 300)) - 30
			if is_same(s, sesion()) or str(s.get("usuario", "")) == usuario():
				Perfiles.poner(["cuenta"], s)
		else:
			return ""
	return str(s.get("acceso", ""))


# ---------- Datos del perfil en la cuenta ----------

## Lo que viaja: nada secreto. La nube, solo dónde está.
static func datos_locales() -> Dictionary:
	var d := {"nombre": str(Perfiles.actual.get("nombre", "")), "color": str(Perfiles.actual.get("color", "")),
		"tema": Perfiles.obtener(["tema"], null), "musica": Perfiles.obtener(["musica"], null), "fecha": int(Time.get_unix_time_from_system())}
	var n = Perfiles.obtener(["nube"], {})
	if typeof(n) == TYPE_DICTIONARY and str(n.get("proveedor", "")) != "":
		d["nube"] = {"proveedor": str(n.proveedor), "cuenta": str(n.get("cuenta", "")), "tipo": str(n.get("tipo", Nube.tipo_carpeta(str(n.get("carpeta", ""))))),
			"remoto": str(n.get("remoto", Perfiles.actual.get("id", ""))), "carpeta": str(n.get("carpeta", ""))}
	for a in ARCHIVOS:
		var f := Perfiles.archivo(a)
		if FileAccess.file_exists(f):
			d[a.get_basename()] = JSON.parse_string(FileAccess.get_file_as_string(f))
	var bib := str(Config.obtener(["rutas", "biblioteca"], ""))
	if bib != "":
		d["biblioteca"] = bib
	return d


## Sube el perfil actual a su cuenta (y la foto, si cambió). Devuelve "" si fue bien.
func subir(s: Dictionary = {}) -> String:
	if s.is_empty():
		s = sesion()
	var tok := await _acceso(s)
	if tok == "":
		return "La sesión de la cuenta caducó: vuelve a entrar en Mi perfil."
	var d := datos_locales()
	var foto := Perfiles.ruta_foto(Perfiles.actual)
	if FileAccess.file_exists(foto):
		var bytes := FileAccess.get_file_as_bytes(foto)
		var huella := Marshalls.raw_to_base64(bytes).sha256_text()
		if huella != str(s.get("foto_huella", "")) or str(s.get("foto_mxc", "")) == "":
			var up := await _http(str(s.base) + "/_matrix/media/v3/upload?filename=avatar.png", HTTPClient.METHOD_POST,
				{"Authorization": "Bearer " + tok, "Content-Type": "image/png"}, "", bytes)
			if up.codigo == 200 and typeof(up.json) == TYPE_DICTIONARY:
				s["foto_mxc"] = str(up.json.content_uri)
				s["foto_huella"] = huella
				Perfiles.poner(["cuenta"], s)
		d["foto"] = str(s.get("foto_mxc", ""))
	var r := await _http(str(s.base) + "/_matrix/client/v3/user/%s/account_data/%s" % [str(s.usuario).uri_encode(), TIPO_DATOS],
		HTTPClient.METHOD_PUT, {"Authorization": "Bearer " + tok, "Content-Type": "application/json"}, JSON.stringify(d))
	if r.codigo != 200:
		return "No se pudo guardar en la cuenta (%d)." % r.codigo
	s["fecha_sync"] = int(d.fecha)
	Perfiles.poner(["cuenta"], s)
	await subir_bloques(s, tok)
	return ""


# ---------- Bloques: historial, trofeos y secretos ----------

## Contenido actual de cada bloque en este equipo.
static func bloque_local(nombre: String) -> Variant:
	match nombre:
		"actividad":
			return _leer_json(Perfiles.archivo("actividad.json"), [])
		"logros":
			return _leer_json(Perfiles.archivo("logros.json"), {})
		"secretos":
			var claves := {}
			var en_perfil := ClavesViajeras._leer_perfil()
			for k in ClavesViajeras.VIAJAN:
				var v := Config.clave(k)
				if v == "":
					v = str(en_perfil.get(k, ""))
				if v != "":
					claves[k] = v
			var sec := {"claves": claves}
			if str(Perfiles.obtener(["ra_token"], "")) != "":
				sec["ra"] = {"usuario": str(Perfiles.obtener(["ra_usuario"], "")), "token": str(Perfiles.obtener(["ra_token"], ""))}
			var n = Perfiles.obtener(["nube"], {})
			if typeof(n) == TYPE_DICTIONARY and str(n.get("proveedor", "")) in ["google", "dropbox"] and str(n.get("refresco", "")) != "":
				var c: Dictionary = n.duplicate()
				c.erase("acceso")   # el de acceso caduca en una hora; con el de refresco basta
				c.erase("caduca")
				sec["nube"] = c
			return sec
	return null


static func _leer_json(ruta: String, vacio: Variant) -> Variant:
	if not FileAccess.file_exists(ruta):
		return vacio
	var v = JSON.parse_string(FileAccess.get_file_as_string(ruta))
	return v if typeof(v) == typeof(vacio) else vacio


## Sube los bloques que hayan cambiado desde la última vez (huella en la sesión).
func subir_bloques(s: Dictionary, tok: String) -> void:
	var huellas: Dictionary = s.get("huellas", {}) if typeof(s.get("huellas", {})) == TYPE_DICTIONARY else {}
	for nombre in BLOQUES:
		var v = bloque_local(nombre)
		var texto := JSON.stringify(v)
		var h := texto.sha256_text()
		if h == str(huellas.get(nombre, "")) or (nombre != "secretos" and (v as Variant) in [[], {}]):
			continue
		var empaquetado := Marshalls.raw_to_base64(texto.to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP))
		var partes := ceili(float(empaquetado.length()) / BLOQUE)
		var ok := true
		var fecha := int(Time.get_unix_time_from_system())
		for i in range(partes - 1, -1, -1):   # el trozo 0 (con la cuenta de partes) el último
			var cont := {"d": empaquetado.substr(i * BLOQUE, BLOQUE)}
			if i == 0:
				cont.merge({"v": 1, "partes": partes, "fecha": fecha, "huella": h})
			var tipo := "net.plaii.%s%s" % [nombre, "" if i == 0 else ".%d" % i]
			var r := await _http(str(s.base) + "/_matrix/client/v3/user/%s/account_data/%s" % [str(s.usuario).uri_encode(), tipo],
				HTTPClient.METHOD_PUT, {"Authorization": "Bearer " + tok, "Content-Type": "application/json"}, JSON.stringify(cont))
			if r.codigo != 200:
				ok = false
				break
		if ok:
			huellas[nombre] = h
			var fechas: Dictionary = s.get("fechas", {}) if typeof(s.get("fechas", {})) == TYPE_DICTIONARY else {}
			fechas[nombre] = fecha
			s["fechas"] = fechas
	s["huellas"] = huellas
	Perfiles.poner(["cuenta"], s)


## Baja un bloque: {"fecha", "huella", "datos"} o {} si no hay.
func bajar_bloque(s: Dictionary, tok: String, nombre: String) -> Dictionary:
	var url := str(s.base) + "/_matrix/client/v3/user/%s/account_data/" % str(s.usuario).uri_encode()
	var r := await _http(url + "net.plaii." + nombre, HTTPClient.METHOD_GET, {"Authorization": "Bearer " + tok})
	if r.codigo != 200 or typeof(r.json) != TYPE_DICTIONARY or not r.json.has("d"):
		return {}
	var cab: Dictionary = r.json
	var texto := str(cab.d)
	for i in range(1, int(cab.get("partes", 1))):
		var ri := await _http(url + "net.plaii.%s.%d" % [nombre, i], HTTPClient.METHOD_GET, {"Authorization": "Bearer " + tok})
		if ri.codigo != 200 or typeof(ri.json) != TYPE_DICTIONARY:
			return {}
		texto += str(ri.json.get("d", ""))
	var bytes := Marshalls.base64_to_raw(texto).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var datos = JSON.parse_string(bytes.get_string_from_utf8())
	if datos == null:
		return {}
	return {"fecha": int(cab.get("fecha", 0)), "huella": str(cab.get("huella", "")), "datos": datos}


## Trae los bloques más nuevos que lo que este equipo vio. Devuelve los nombres aplicados.
func traer_bloques(s: Dictionary = {}) -> Array:
	if s.is_empty():
		s = sesion()
	var tok := await _acceso(s)
	if tok == "":
		return []
	s = sesion() if not sesion().is_empty() else s
	var fechas: Dictionary = s.get("fechas", {}) if typeof(s.get("fechas", {})) == TYPE_DICTIONARY else {}
	var huellas: Dictionary = s.get("huellas", {}) if typeof(s.get("huellas", {})) == TYPE_DICTIONARY else {}
	var hechos: Array = []
	for nombre in BLOQUES:
		var b := await bajar_bloque(s, tok, nombre)
		if b.is_empty() or b.fecha <= int(fechas.get(nombre, 0)):
			continue
		aplicar_bloque(nombre, b.datos)
		fechas[nombre] = b.fecha
		# Si lo aplicado es justo lo del servidor, no hace falta volver a subirlo.
		huellas[nombre] = b.huella if JSON.stringify(bloque_local(nombre)).sha256_text() == b.huella else ""
		hechos.append(nombre)
	s["fechas"] = fechas
	s["huellas"] = huellas
	Perfiles.poner(["cuenta"], s)
	return hechos


static func aplicar_bloque(nombre: String, datos: Variant) -> void:
	match nombre:
		"actividad":
			if typeof(datos) != TYPE_ARRAY:
				return
			# Se suman: cada partida es única por fecha, juego y equipo.
			var local: Array = _leer_json(Perfiles.archivo("actividad.json"), [])
			var vistas := {}
			for r in local:
				vistas["%s|%s|%s" % [r.get("fecha"), r.get("juego"), r.get("dispositivo")]] = true
			for r in datos:
				if typeof(r) == TYPE_DICTIONARY and not vistas.has("%s|%s|%s" % [r.get("fecha"), r.get("juego"), r.get("dispositivo")]):
					local.append(r)
			local.sort_custom(func(a, b): return str(a.get("fecha", "")) < str(b.get("fecha", "")))
			_escribir(Perfiles.archivo("actividad.json"), JSON.stringify(local, "  "))
		"logros":
			if typeof(datos) == TYPE_DICTIONARY and not datos.is_empty():
				var local: Dictionary = _leer_json(Perfiles.archivo("logros.json"), {})
				local.merge(datos, true)
				_escribir(Perfiles.archivo("logros.json"), JSON.stringify(local))
		"secretos":
			if typeof(datos) != TYPE_DICTIONARY:
				return
			var claves = datos.get("claves", {})
			if typeof(claves) == TYPE_DICTIONARY and not claves.is_empty():
				var perfil := ClavesViajeras._leer_perfil()
				for k in claves:
					if str(k) in ClavesViajeras.VIAJAN and str(claves[k]) != "":
						perfil[str(k)] = str(claves[k])
				_escribir(Perfiles.archivo(ClavesViajeras.ARCHIVO), JSON.stringify(perfil, "  "))
			var ra = datos.get("ra", {})
			if typeof(ra) == TYPE_DICTIONARY and str(ra.get("token", "")) != "" and str(Perfiles.obtener(["ra_token"], "")) == "":
				Perfiles.poner(["ra_usuario"], str(ra.get("usuario", "")))
				Perfiles.poner(["ra_token"], str(ra.token))
			var n = datos.get("nube", {})
			var local_n = Perfiles.obtener(["nube"], {})
			var sin_nube: bool = typeof(local_n) != TYPE_DICTIONARY or str(local_n.get("proveedor", "")) == ""
			if typeof(n) == TYPE_DICTIONARY and str(n.get("refresco", "")) != "" and sin_nube:
				Perfiles.poner(["nube"], n)
				Perfiles.poner(["nube_pendiente"], null)


static func _escribir(ruta: String, texto: String) -> void:
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	if f:
		f.store_string(texto)


## Trae a este equipo lo de la cuenta si es más nuevo que lo último que este equipo subió o trajo.
## Devuelve true si ha cambiado algo.
func traer() -> bool:
	var s := sesion()
	if str(s.get("acceso", "")) == "":
		return false
	var d := await bajar(s)
	var fecha := int(d.get("fecha", 0))
	var cambia := false
	if not d.is_empty() and fecha > int(s.get("fecha_sync", 0)):
		_aplicar_datos(d)
		s = sesion()   # bajar() puede haber renovado el acceso
		s["fecha_sync"] = fecha
		Perfiles.poner(["cuenta"], s)
		cambia = true
	var bloques := await traer_bloques()
	return cambia or not bloques.is_empty()


## Lo ligero del perfil que viene de la cuenta (sin foto ni nube: eso solo al entrar).
static func _aplicar_datos(d: Dictionary) -> void:
	for clave in ["tema", "musica"]:
		if d.get(clave) != null:
			Perfiles.poner([clave], d[clave])
	for a in ARCHIVOS:
		var v = d.get(a.get_basename())
		if v != null:
			var f := FileAccess.open(Perfiles.archivo(a), FileAccess.WRITE)
			if f:
				f.store_string(JSON.stringify(v))
	# La biblioteca: solo si este equipo no tiene y la misma ruta existe aquí (NAS montado igual).
	var bib := str(d.get("biblioteca", ""))
	if bib != "" and str(Config.obtener(["rutas", "biblioteca"], "")) == "" and DirAccess.dir_exists_absolute(bib):
		Config.poner(["rutas", "biblioteca"], bib)
		Config.guardar()


## Baja lo guardado en la cuenta: {} si no hay nada.
func bajar(s: Dictionary) -> Dictionary:
	var tok := await _acceso(s)
	if tok == "":
		return {}
	var r := await _http(str(s.base) + "/_matrix/client/v3/user/%s/account_data/%s" % [str(s.usuario).uri_encode(), TIPO_DATOS],
		HTTPClient.METHOD_GET, {"Authorization": "Bearer " + tok})
	return r.json if r.codigo == 200 and typeof(r.json) == TYPE_DICTIONARY else {}


## Crea (o reutiliza, si ya hay uno con esta cuenta) el perfil de este equipo con lo de la cuenta,
## lo activa y le guarda la sesión. Devuelve el perfil.
func aplicar_en_equipo(s: Dictionary, d: Dictionary) -> Dictionary:
	var p := {}
	for q in Perfiles.lista:
		Perfiles.cambiar(q.id)
		if str(Perfiles.obtener(["cuenta", "usuario"], "")) == str(s.usuario):
			p = q
			break
	# Un perfil sin usar (el que se crea solo en un equipo nuevo) se aprovecha.
	if p.is_empty():
		for q in Perfiles.lista:
			var dq := Perfiles.base().path_join(str(q.id))
			if not FileAccess.file_exists(dq.path_join("actividad.json")) and not FileAccess.file_exists(dq.path_join("favoritos.json")):
				Perfiles.cambiar(q.id)
				if str(Perfiles.obtener(["cuenta", "usuario"], "")) == "":
					p = q
					break
	if p.is_empty():
		var nombre := str(d.get("nombre", ""))
		if nombre == "":
			nombre = str(s.usuario).get_slice(":", 0).trim_prefix("@")
		p = Perfiles.crear(nombre, str(d.get("color", Perfiles.COLORES[Perfiles.lista.size() % Perfiles.COLORES.size()])))
	Perfiles.cambiar(p.id)
	if str(d.get("nombre", "")) != "" or str(d.get("color", "")) != "":
		Perfiles.editar(p.id, str(d.get("nombre", p.nombre)), str(d.get("color", p.color)))
	_aplicar_datos(d)
	s["fecha_sync"] = int(d.get("fecha", 0))
	# La nube: solo dónde está (falta autorizarla en este equipo).
	var n = d.get("nube", {})
	var nube_local = Perfiles.obtener(["nube"], {})
	if typeof(n) == TYPE_DICTIONARY and str(n.get("proveedor", "")) != "" and (typeof(nube_local) != TYPE_DICTIONARY or str(nube_local.get("proveedor", "")) == ""):
		Perfiles.poner(["nube_pendiente"], n)
	# Foto.
	var mxc := str(d.get("foto", ""))
	if mxc.begins_with("mxc://"):
		var partes := mxc.trim_prefix("mxc://").split("/", true, 1)
		var tok := await _acceso(s)
		var r := await _http(str(s.base) + "/_matrix/client/v1/media/download/%s/%s" % [partes[0], partes[1]], HTTPClient.METHOD_GET, {"Authorization": "Bearer " + tok})
		if r.codigo == 200 and r.cuerpo.size() > 0:
			var tmp := Datos.u("avatar_cuenta.png")
			var fa := FileAccess.open(tmp, FileAccess.WRITE)
			if fa:
				fa.store_buffer(r.cuerpo)
				fa.close()
				Perfiles.poner_foto(p, tmp)
				DirAccess.remove_absolute(tmp)
	s["foto_mxc"] = mxc
	Perfiles.poner(["cuenta"], s)
	await traer_bloques(s)
	Perfiles.recargar_actual()
	Favoritos.recargar()
	cambiada.emit()
	return p


## ¿El perfil actual sabe dónde está su nube pero aún no está conectada en este equipo?
static func nube_pendiente() -> Dictionary:
	var n = Perfiles.obtener(["nube_pendiente"], {})
	return n if typeof(n) == TYPE_DICTIONARY else {}


# ---------- HTTP ----------

func _http(url: String, metodo: int, cabeceras: Dictionary = {}, texto := "", binario := PackedByteArray()) -> Dictionary:
	var h := HTTPRequest.new()
	h.timeout = 30
	add_child(h)
	var cab := PackedStringArray()
	for k in cabeceras:
		cab.append("%s: %s" % [k, cabeceras[k]])
	cab.append("Accept: application/json")
	var err: int
	if binario.size() > 0:
		err = h.request_raw(url, cab, metodo, binario)
	else:
		err = h.request(url, cab, metodo, texto)
	if err != OK:
		h.queue_free()
		return {"codigo": 0, "json": null, "cuerpo": PackedByteArray()}
	var r: Array = await h.request_completed
	h.queue_free()
	var cuerpo: PackedByteArray = r[3]
	var j = null
	if cuerpo.size() > 0 and cuerpo.size() < 2_000_000 and (cuerpo[0] == 0x7B or cuerpo[0] == 0x5B):   # { o [
		j = JSON.parse_string(cuerpo.get_string_from_utf8())
	return {"codigo": int(r[1]), "json": j, "cuerpo": cuerpo}
