class_name Emparejar
extends Node
## Pasar un perfil de un equipo a otro por la red de casa, sin cuenta ni servidor.
##  · Equipo que tiene el perfil: «Pasar mi perfil a otro equipo» → enseña un código de 8 letras.
##  · Equipo nuevo: «¿Quién juega?» → «Traer de otro equipo» → escribe el código.
## El nuevo pregunta por difusión UDP quién tiene ese código (solo manda su huella, no el código);
## el que lo tiene responde y le pasa por TCP el perfil cifrado (AES-256 con una clave sacada del
## código con 20 000 vueltas de SHA-256) y firmado (HMAC). Va todo: nombre, color, foto, favoritos,
## actividad, logros, botones, la nube YA CONECTADA (sus permisos van de un equipo tuyo a otro tuyo,
## no pasan por nadie) y las claves de las apps de nube (nube.json). La cuenta de Plaii no se copia:
## cada equipo entra con la suya propia (es un dispositivo distinto).
## El código caduca a los 10 minutos o tras el primer envío.

signal estado(texto: String)
signal terminado(ok: bool, mensaje: String)

const PUERTO_UDP := 47290
const PUERTO_TCP := 47291
const LETRAS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const VUELTAS := 20000
const CADUCA := 600.0
const ARCHIVOS := ["perfil.json", "favoritos.json", "actividad.json", "logros.json", "pendientes.json", "avatar.png", "plaza_perfil.json"]

var codigo := ""
var _udp: PacketPeerUDP
var _tcp: TCPServer
var _clientes: Array = []      # [{peer, buffer}]
var _hasta := 0.0
var _enviando := false
var _perfil_id := ""
var _paquete := PackedByteArray()   # el perfil, preparado al empezar


# ---------- Equipo que envía ----------

func empezar_envio() -> String:
	parar()
	var r := RandomNumberGenerator.new()
	r.randomize()
	codigo = ""
	for _i in 8:
		codigo += LETRAS[r.randi_range(0, LETRAS.length() - 1)]
	_perfil_id = str(Perfiles.actual.get("id", ""))
	_paquete = _empaquetar()
	_udp = PacketPeerUDP.new()
	if _udp.bind(PUERTO_UDP) != OK:
		_udp = null
		return ""
	_tcp = TCPServer.new()
	if _tcp.listen(PUERTO_TCP) != OK:
		parar()
		return ""
	_hasta = Time.get_unix_time_from_system() + CADUCA
	_enviando = true
	return codigo


func parar() -> void:
	_enviando = false
	if _udp:
		_udp.close()
		_udp = null
	if _tcp:
		_tcp.stop()
		_tcp = null
	for c in _clientes:
		c.peer.disconnect_from_host()
	_clientes.clear()


static func huella(c: String) -> String:
	return ("plaii-emparejar:" + c.to_upper()).sha256_text().substr(0, 24)


func _process(_d: float) -> void:
	if not _enviando:
		return
	if Time.get_unix_time_from_system() > _hasta:
		parar()
		terminado.emit(false, "El código caducó.")
		return
	# ¿Alguien pregunta por este código?
	while _udp and _udp.get_available_packet_count() > 0:
		var p := _udp.get_packet().get_string_from_utf8()
		if p == "PLAII?" + huella(codigo):
			_udp.set_dest_address(_udp.get_packet_ip(), _udp.get_packet_port())
			_udp.put_packet(("PLAII!%d" % PUERTO_TCP).to_utf8_buffer())
	if _tcp and _tcp.is_connection_available():
		var peer := _tcp.take_connection()
		_clientes.append({"peer": peer, "buffer": PackedByteArray()})
		estado.emit("Equipo conectado (%s)…" % peer.get_connected_host())
	for c in _clientes.duplicate():
		var peer: StreamPeerTCP = c.peer
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_clientes.erase(c)
			continue
		var n := peer.get_available_bytes()
		if n > 0:
			c.buffer.append_array(peer.get_data(n)[1])
		# El nuevo manda 16 bytes al azar (sal) y su huella; se responde con el paquete cifrado.
		if c.buffer.size() >= 16:
			var sal: PackedByteArray = c.buffer.slice(0, 16)
			var paquete := cifrar(_paquete, codigo, sal)
			peer.put_32(paquete.size())
			peer.put_data(paquete)
			_clientes.erase(c)
			estado.emit("Perfil enviado.")
			# Deja tiempo a que salga todo antes de cerrar.
			get_tree().create_timer(3.0).timeout.connect(func():
				peer.disconnect_from_host()
				parar()
				terminado.emit(true, "Perfil enviado al otro equipo."))


func _empaquetar() -> PackedByteArray:
	var p: Dictionary = {}
	for q in Perfiles.lista:
		if str(q.id) == _perfil_id:
			p = q
	var archivos := {}
	var dir := Perfiles.base().path_join(_perfil_id)
	for a in ARCHIVOS:
		var f := dir.path_join(a)
		if FileAccess.file_exists(f):
			archivos[a] = Marshalls.raw_to_base64(FileAccess.get_file_as_bytes(f))
	# La cuenta de Plaii no viaja (cada equipo es un dispositivo con su propia sesión).
	if archivos.has("perfil.json"):
		var d = JSON.parse_string(Marshalls.base64_to_raw(archivos["perfil.json"]).get_string_from_utf8())
		if typeof(d) == TYPE_DICTIONARY:
			d.erase("cuenta")
			archivos["perfil.json"] = Marshalls.raw_to_base64(JSON.stringify(d).to_utf8_buffer())
	var res := {"version": 1, "perfil": {"id": _perfil_id, "nombre": str(p.get("nombre", "")), "color": str(p.get("color", ""))}, "archivos": archivos}
	# Claves de servicios de este equipo (van directas al otro equipo, cifradas con el código).
	var claves := {}
	for k in ["iidb", "steamgriddb", "steam", "ra_web", "discord_app", "github"]:
		if Config.clave(k) != "":
			claves[k] = Config.clave(k)
	if not claves.is_empty():
		res["claves"] = claves
	for ruta in [OS.get_executable_path().get_base_dir().path_join("nube.json"), Datos.u("nube.json")]:
		if FileAccess.file_exists(ruta):
			res["nube_claves"] = FileAccess.get_file_as_string(ruta)
			break
	return JSON.stringify(res).to_utf8_buffer()


# ---------- Equipo que recibe ----------

## Busca el equipo con ese código, se trae el perfil y lo crea aquí. Devuelve "" o el motivo.
func recibir(c: String) -> String:
	c = c.strip_edges().to_upper().replace(" ", "").replace("-", "")
	if c.length() != 8:
		return "El código tiene 8 letras y números."
	var udp := PacketPeerUDP.new()
	udp.set_broadcast_enabled(true)
	udp.bind(0)
	var ip := ""
	estado.emit("Buscando el otro equipo en la red…")
	var limite := Time.get_ticks_msec() + 12000
	var ultimo := 0
	while Time.get_ticks_msec() < limite and ip == "":
		if Time.get_ticks_msec() - ultimo > 700:
			ultimo = Time.get_ticks_msec()
			for destino in ["255.255.255.255", "127.0.0.1"]:
				udp.set_dest_address(destino, PUERTO_UDP)
				udp.put_packet(("PLAII?" + huella(c)).to_utf8_buffer())
		while udp.get_available_packet_count() > 0:
			var p := udp.get_packet().get_string_from_utf8()
			if p.begins_with("PLAII!"):
				ip = udp.get_packet_ip()
		await get_tree().create_timer(0.1).timeout
	udp.close()
	if ip == "":
		return "No se encontró el otro equipo. ¿Está en la misma red con «Pasar mi perfil» abierto? (El cortafuegos de Windows puede pedir permiso a Plaii la primera vez.)"
	estado.emit("Conectando con %s…" % ip)
	var peer := StreamPeerTCP.new()
	if peer.connect_to_host(ip, PUERTO_TCP) != OK:
		return "No se pudo conectar con el otro equipo."
	var crypto := Crypto.new()
	var sal := crypto.generate_random_bytes(16)
	var buffer := PackedByteArray()
	var esperado := -1
	limite = Time.get_ticks_msec() + 20000
	var enviado := false
	while Time.get_ticks_msec() < limite:
		peer.poll()
		var st := peer.get_status()
		if st == StreamPeerTCP.STATUS_ERROR:
			return "Se cortó la conexión."
		if st == StreamPeerTCP.STATUS_CONNECTED:
			if not enviado:
				peer.put_data(sal)
				enviado = true
			var n := peer.get_available_bytes()
			if n > 0:
				buffer.append_array(peer.get_data(n)[1])
			if esperado < 0 and buffer.size() >= 4:
				esperado = buffer.decode_u32(0)
				# put_32 escribe en little-endian por defecto (big_endian = false).
			if esperado >= 0 and buffer.size() >= 4 + esperado:
				break
		await get_tree().process_frame
	peer.disconnect_from_host()
	if esperado < 0 or buffer.size() < 4 + esperado:
		return "El otro equipo no respondió a tiempo."
	estado.emit("Comprobando…")
	var claro := descifrar(buffer.slice(4, 4 + esperado), c, sal)
	if claro.is_empty():
		return "El código no coincide (o los datos llegaron mal)."
	var d = JSON.parse_string(claro.get_string_from_utf8())
	if typeof(d) != TYPE_DICTIONARY:
		return "Datos no válidos."
	_instalar(d)
	return ""


func _instalar(d: Dictionary) -> void:
	var info: Dictionary = d.get("perfil", {})
	var p := {}
	for q in Perfiles.lista:
		# Mismo perfil (mismo id y nombre) o uno recién creado sin usar: se reutiliza; si no, uno nuevo.
		if str(q.id) == str(info.get("id", "")):
			var dir_q := Perfiles.base().path_join(str(q.id))
			var sin_usar := not FileAccess.file_exists(dir_q.path_join("actividad.json")) and not FileAccess.file_exists(dir_q.path_join("favoritos.json"))
			if str(q.nombre) == str(info.get("nombre", "")) or sin_usar:
				p = q
	if p.is_empty():
		p = Perfiles.crear(str(info.get("nombre", "Jugador")), str(info.get("color", Perfiles.COLORES[0])))
	var dir := Perfiles.base().path_join(str(p.id))
	DirAccess.make_dir_recursive_absolute(dir)
	var archivos: Dictionary = d.get("archivos", {})
	for a in archivos:
		if not str(a) in ARCHIVOS:
			continue   # solo los nombres conocidos (nada de rutas raras)
		var f := FileAccess.open(dir.path_join(str(a)), FileAccess.WRITE)
		if f:
			f.store_buffer(Marshalls.base64_to_raw(str(archivos[a])))
	var cambio := false
	for k in d.get("claves", {}):
		if Config.clave(str(k)) == "":
			Config.poner(["claves", str(k)], str(d.claves[k]))
			cambio = true
	if cambio:
		Config.guardar()
	if d.has("nube_claves") and not FileAccess.file_exists(Datos.u("nube.json")):
		var fn := FileAccess.open(Datos.u("nube.json"), FileAccess.WRITE)
		if fn:
			fn.store_string(str(d.nube_claves))
	Perfiles.cambiar(str(p.id))
	Perfiles.editar(str(p.id), str(info.get("nombre", p.nombre)), str(info.get("color", p.color)))
	Perfiles.recargar_actual()
	Favoritos.recargar()


# ---------- Cifrado ----------

static func _claves(c: String, sal: PackedByteArray) -> Array:
	var k := (c.to_upper() + Marshalls.raw_to_base64(sal)).to_utf8_buffer()
	for _i in VUELTAS:
		var h := HashingContext.new()
		h.start(HashingContext.HASH_SHA256)
		h.update(k)
		h.update(sal)
		k = h.finish()
	var h2 := HashingContext.new()
	h2.start(HashingContext.HASH_SHA256)
	h2.update(k)
	h2.update("hmac".to_utf8_buffer())
	return [k, h2.finish()]


static func cifrar(datos: PackedByteArray, c: String, sal: PackedByteArray) -> PackedByteArray:
	var claves := _claves(c, sal)
	var iv := Crypto.new().generate_random_bytes(16)
	var rel := 16 - datos.size() % 16   # PKCS#7
	var bloque := datos.duplicate()
	for _i in rel:
		bloque.append(rel)
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT, claves[0], iv)
	var cifrado := aes.update(bloque)
	aes.finish()
	var cuerpo := iv + cifrado
	var mac := Crypto.new().hmac_digest(HashingContext.HASH_SHA256, claves[1], cuerpo)
	return mac + cuerpo


static func descifrar(paquete: PackedByteArray, c: String, sal: PackedByteArray) -> PackedByteArray:
	if paquete.size() < 32 + 16 + 16:
		return PackedByteArray()
	var claves := _claves(c, sal)
	var mac := paquete.slice(0, 32)
	var cuerpo := paquete.slice(32)
	var crypto := Crypto.new()
	if not crypto.constant_time_compare(mac, crypto.hmac_digest(HashingContext.HASH_SHA256, claves[1], cuerpo)):
		return PackedByteArray()
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_DECRYPT, claves[0], cuerpo.slice(0, 16))
	var claro := aes.update(cuerpo.slice(16))
	aes.finish()
	var rel := claro[claro.size() - 1] if claro.size() > 0 else 0
	if rel < 1 or rel > 16:
		return PackedByteArray()
	return claro.slice(0, claro.size() - rel)
