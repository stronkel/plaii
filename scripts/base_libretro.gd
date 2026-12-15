class_name BaseLibretro
extends RefCounted
## Datos de juegos SIN CLAVE: la base de datos de libretro (libretro-database, la que usa RetroArch),
## un archivo .rdb por consola en GitHub. Por hash (MD5 o CRC32 del ZIP) o, si no, por nombre, da el
## nombre exacto No-Intro/Redump, año, desarrolladora, distribuidora, género, saga, región, idiomas y
## serie. Con el nombre exacto, las carátulas de libretro-thumbnails aciertan mucho más.
## Se baja una vez por consola (y se renueva al mes) a user://libretro_db/, y se guarda un índice JSON.

const URL := "https://raw.githubusercontent.com/libretro/libretro-database/master/rdb/%s.rdb"
const CADUCA := 30 * 86400
const CAMPOS := ["name", "genre", "developer", "publisher", "releaseyear", "releasemonth", "franchise", "region", "language", "serial", "users", "esrb_rating"]

static var _indices := {}   # sistema → {md5: {}, crc: {}, nombre: {}}


static func dir() -> String:
	return Datos.u("libretro_db")


static func tiene(sistema_id: String) -> bool:
	return MiniaturasLibretro.SISTEMAS.has(sistema_id)


## Índice de la consola (lo baja si hace falta). `http` es un Callable(url) -> {ok, body} (Medios._http).
static func indice(sistema_id: String, http: Callable) -> Dictionary:
	if _indices.has(sistema_id):
		return _indices[sistema_id]
	var json := dir().path_join(sistema_id + ".json")
	if FileAccess.file_exists(json) and Time.get_unix_time_from_system() - FileAccess.get_modified_time(json) < CADUCA:
		var d = JSON.parse_string(FileAccess.get_file_as_string(json))
		if typeof(d) == TYPE_DICTIONARY:
			_indices[sistema_id] = d
			return d
	var nombre: String = MiniaturasLibretro.SISTEMAS[sistema_id]
	var r: Dictionary = await http.call(URL % nombre.uri_encode())
	if not r.get("ok", false):
		# Sin red: lo que hubiera, aunque sea viejo.
		if FileAccess.file_exists(json):
			var d2 = JSON.parse_string(FileAccess.get_file_as_string(json))
			if typeof(d2) == TYPE_DICTIONARY:
				_indices[sistema_id] = d2
				return d2
		return {}
	# Leer el .rdb lleva un rato: en un hilo, sin parar la interfaz.
	var cuerpo: PackedByteArray = r.body
	var res := [{}]
	var tarea := WorkerThreadPool.add_task(func(): res[0] = leer_rdb(cuerpo))
	var arbol := Engine.get_main_loop() as SceneTree
	while not WorkerThreadPool.is_task_completed(tarea):
		await arbol.process_frame
	WorkerThreadPool.wait_for_task_completion(tarea)
	var idx: Dictionary = res[0]
	DirAccess.make_dir_recursive_absolute(dir())
	var f := FileAccess.open(json, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(idx))
	_indices[sistema_id] = idx
	return idx


## Datos de un juego: {} si no está. Por hash; si no, por la serie (de disco o del nombre); si no,
## por el nombre (exacto y, si no, parecido: ver NombreJuego).
static func buscar(idx: Dictionary, identidad: Dictionary, nombre: String, serie := "", sistema_id := "") -> Dictionary:
	if idx.is_empty():
		return {}
	var v := str(identidad.get("value", "")).to_lower()
	if v != "":
		var tabla: Dictionary = idx.get("md5" if identidad.get("kind") == "md5" else "crc", {})
		if tabla.has(v):
			return idx.entradas[int(tabla[v])]
	if serie != "":
		var e := por_serie(idx, serie)
		if not e.is_empty():
			return e
	if nombre == "":
		return {}
	var lista := nombres(idx)
	var m := NombreJuego.mejor(lista, nombre, str(Config.obtener(["region_preferida"], "")), "rdb|" + sistema_id)
	if m == "":
		return {}
	return idx.entradas[lista.find(m)]


## Nombres de todas las entradas (en el orden de `entradas`).
static func nombres(idx: Dictionary) -> PackedStringArray:
	if not idx.has("_nombres"):
		var ns := PackedStringArray()
		for e in idx.get("entradas", []):
			ns.append(str(e.get("name", "")))
		idx["_nombres"] = ns
	return idx._nombres


## Juego por su número de serie de disco («SLES_503.30» → «SLES-50330»): {} si no está.
static func por_serie(idx: Dictionary, serie: String) -> Dictionary:
	if idx.is_empty() or serie == "":
		return {}
	if not idx.has("_series"):
		var t := {}
		for i in idx.get("entradas", []).size():
			var s := _limpiar_serie(str(idx.entradas[i].get("serial", "")))
			if s != "":
				t[s] = i
		idx["_series"] = t
	var k := _limpiar_serie(serie)
	return idx.entradas[int(idx._series[k])] if idx._series.has(k) else {}


static func _limpiar_serie(s: String) -> String:
	var r := ""
	for c in s.to_upper():
		if (c >= "A" and c <= "Z") or (c >= "0" and c <= "9"):
			r += c
	return r


## Forma comparable de un nombre (ver NombreJuego).
static func normalizar(n: String) -> String:
	return NombreJuego.clave(n)


## Convierte el .rdb (cabecera «RARCHDB» + entradas MessagePack) en el índice.
static func leer_rdb(datos: PackedByteArray) -> Dictionary:
	var entradas: Array = []
	var md5 := {}
	var crc := {}
	var nombres := {}
	if datos.size() < 16 or datos.slice(0, 7).get_string_from_ascii() != "RARCHDB":
		return {}
	var p := [16]
	while p[0] < datos.size():
		var o = _leer(datos, p)
		if typeof(o) != TYPE_DICTIONARY:
			break
		var e := {}
		for k in CAMPOS:
			if o.has(k):
				e[k] = o[k]
		if e.is_empty():
			continue
		var i := entradas.size()
		entradas.append(e)
		if o.has("md5") and typeof(o.md5) == TYPE_PACKED_BYTE_ARRAY:
			md5[(o.md5 as PackedByteArray).hex_encode()] = i
		if o.has("crc") and typeof(o.crc) == TYPE_PACKED_BYTE_ARRAY:
			crc[(o.crc as PackedByteArray).hex_encode()] = i
		if e.has("name"):
			var n := normalizar(str(e.name))
			# Para el nombre, la primera que aparezca de la región preferida o cualquiera.
			if not nombres.has(n):
				nombres[n] = i
	return {"entradas": entradas, "md5": md5, "crc": crc, "nombre": nombres}


## Lector mínimo de MessagePack (lo que usan los .rdb).
static func _leer(d: PackedByteArray, p: Array) -> Variant:
	if p[0] >= d.size():
		return null
	var b := d[p[0]]
	p[0] += 1
	if b <= 0x7f:
		return b
	if b >= 0x80 and b <= 0x8f:
		return _mapa(d, p, b & 0x0f)
	if b >= 0x90 and b <= 0x9f:
		return _lista(d, p, b & 0x0f)
	if b >= 0xa0 and b <= 0xbf:
		return _texto(d, p, b & 0x1f)
	if b >= 0xe0:
		return b - 256
	match b:
		0xc0: return null
		0xc2: return false
		0xc3: return true
		0xc4: return _bytes(d, p, _entero(d, p, 1))
		0xc5: return _bytes(d, p, _entero(d, p, 2))
		0xc6: return _bytes(d, p, _entero(d, p, 4))
		0xcc: return _entero(d, p, 1)
		0xcd: return _entero(d, p, 2)
		0xce: return _entero(d, p, 4)
		0xcf: return _entero(d, p, 8)
		0xd0: return _entero(d, p, 1) - (256 if d[p[0] - 1] >= 128 else 0)
		0xd1: return _entero(d, p, 2)
		0xd2: return _entero(d, p, 4)
		0xd3: return _entero(d, p, 8)
		0xd9: return _texto(d, p, _entero(d, p, 1))
		0xda: return _texto(d, p, _entero(d, p, 2))
		0xdb: return _texto(d, p, _entero(d, p, 4))
		0xdc: return _lista(d, p, _entero(d, p, 2))
		0xdd: return _lista(d, p, _entero(d, p, 4))
		0xde: return _mapa(d, p, _entero(d, p, 2))
		0xdf: return _mapa(d, p, _entero(d, p, 4))
	return null


static func _entero(d: PackedByteArray, p: Array, n: int) -> int:
	var v := 0
	for i in n:
		v = (v << 8) | d[p[0] + i]
	p[0] += n
	return v


static func _texto(d: PackedByteArray, p: Array, n: int) -> String:
	var s := d.slice(p[0], p[0] + n).get_string_from_utf8()
	p[0] += n
	return s


static func _bytes(d: PackedByteArray, p: Array, n: int) -> PackedByteArray:
	var s := d.slice(p[0], p[0] + n)
	p[0] += n
	return s


static func _mapa(d: PackedByteArray, p: Array, n: int) -> Dictionary:
	var m := {}
	for _i in n:
		var k = _leer(d, p)
		m[str(k)] = _leer(d, p)
	return m


static func _lista(d: PackedByteArray, p: Array, n: int) -> Array:
	var a: Array = []
	for _i in n:
		a.append(_leer(d, p))
	return a


## Datos en el formato de info.json de Plaii (los mismos campos que daba iiDB y alguno más).
static func a_info(e: Dictionary) -> Dictionary:
	var res := {"fuente": "libretro"}
	if e.has("name"): res["nombre_exacto"] = e.name
	if e.has("releaseyear"): res["year"] = e.releaseyear
	if e.has("developer"): res["developer"] = e.developer
	if e.has("publisher"): res["publisher"] = e.publisher
	if e.has("genre"): res["genre"] = e.genre
	if e.has("franchise"): res["franchise"] = e.franchise
	if e.has("region"): res["region"] = e.region
	if e.has("language"): res["language"] = e.language
	if e.has("users"): res["players"] = e.users
	if e.has("serial"): res["serial"] = e.serial
	return res
