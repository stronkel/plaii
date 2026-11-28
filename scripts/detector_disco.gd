class_name DetectorDisco
extends RefCounted
## Reconoce de qué consola es una imagen de disco mirando su contenido (no solo la extensión):
## .iso/.bin/.img/.cue/.gdi/.cdi/.cso → ps1, ps2, psp, gc, wii, saturn, dc o pcecd. "" si no lo sabe.

const EXTENSIONES := ["iso", "bin", "img", "cue", "gdi", "cdi", "cso", "mdf", "gcm", "ccd"]


static func sistema(ruta: String) -> String:
	var ext := ruta.get_extension().to_lower()
	match ext:
		"gdi", "cdi":
			return "dc"
		"gcm":
			return "gc"
		"cso":
			# CSO se usa en PSP y en PS2; las de PS2 suelen pasar de 1,8 GB.
			return "ps2" if _tam(ruta) > 1800 * 1024 * 1024 else "psp"
		"cue":
			var bin := pista_de_datos(ruta)
			return _imagen(bin, true) if bin != "" else ""
		"ccd":
			var img := ruta.get_basename() + ".img"
			return _imagen(img, true) if FileAccess.file_exists(img) else ""
		"iso", "bin", "img", "mdf":
			return _imagen(ruta, false)
	return ""


## Primer archivo de datos de un .cue (o el primero si no hay pista de datos).
static func pista_de_datos(cue: String) -> String:
	var texto := FileAccess.get_file_as_string(cue)
	var archivo := ""
	var primero := ""
	for linea in texto.split("\n"):
		var l := linea.strip_edges()
		if l.to_upper().begins_with("FILE"):
			var m := RegEx.create_from_string("\"([^\"]+)\"").search(l)
			archivo = cue.get_base_dir().path_join(m.get_string(1) if m else l.get_slice(" ", 1))
			if primero == "":
				primero = archivo
		elif l.to_upper().begins_with("TRACK") and "MODE" in l.to_upper() and archivo != "":
			return archivo
	return primero


## Archivos que acompañan a un .cue/.gdi (sus pistas), para moverlos juntos.
static func companeros(ruta: String) -> Array:
	var res: Array = []
	var ext := ruta.get_extension().to_lower()
	if ext == "cue" or ext == "gdi":
		var texto := FileAccess.get_file_as_string(ruta)
		var re := RegEx.create_from_string("\"([^\"]+)\"|(\\S+\\.(?:bin|raw|iso))")
		for m in re.search_all(texto):
			var nombre := m.get_string(1) if m.get_string(1) != "" else m.get_string(2)
			var c: String = ruta.get_base_dir().path_join(nombre)
			if FileAccess.file_exists(c) and not c in res:
				res.append(c)
	elif ext == "ccd":
		for e in ["img", "sub"]:
			var c: String = ruta.get_basename() + "." + e
			if FileAccess.file_exists(c):
				res.append(c)
	return res


static func _tam(ruta: String) -> int:
	var f := FileAccess.open(ruta, FileAccess.READ)
	return f.get_length() if f else 0


static func _leer(f: FileAccess, desde: int, n: int) -> PackedByteArray:
	if desde + n > f.get_length():
		return PackedByteArray()
	f.seek(desde)
	return f.get_buffer(n)


static func _texto(b: PackedByteArray) -> String:
	return b.get_string_from_ascii()


## ¿Aparece `texto` en los bytes? (con ceros por medio, por eso se busca en hexadecimal)
static func _hay(b: PackedByteArray, texto: String) -> bool:
	var hex := b.hex_encode()
	var aguja := texto.to_ascii_buffer().hex_encode()
	var i := hex.find(aguja)
	while i >= 0:
		if i % 2 == 0:
			return true
		i = hex.find(aguja, i + 1)
	return false


static func _imagen(ruta: String, es_cd: bool) -> String:
	var f := FileAccess.open(ruta, FileAccess.READ)
	if f == null:
		return ""
	var cab := _leer(f, 0, 64)
	if cab.size() < 64:
		return ""
	# GameCube y Wii: «números mágicos» en la cabecera del disco.
	if cab.slice(0x1C, 0x20) == PackedByteArray([0xC2, 0x33, 0x9F, 0x3D]):
		return "gc"
	if cab.slice(0x18, 0x1C) == PackedByteArray([0x5D, 0x1C, 0x9E, 0xA3]):
		return "wii"
	# Sectores de CD en bruto (2352) o de 2048.
	var sinc := cab.slice(0, 12) == PackedByteArray([0, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 0])
	var tam_sector := 2352 if sinc else 2048
	var datos := 0
	if sinc:
		datos = 16 if cab[15] == 1 else 24   # modo 1 o modo 2
	var sector := func(n: int, bytes: int) -> PackedByteArray: return _leer(f, n * tam_sector + datos, bytes)
	var s0: PackedByteArray = sector.call(0, 256)
	if _hay(s0, "SEGA SEGASATURN"):
		return "saturn"
	if _hay(s0, "SEGA SEGAKATANA"):
		return "dc"
	if _hay(sector.call(1, 128), "PC Engine CD-ROM SYSTEM"):
		return "pcecd"
	var pvd: PackedByteArray = sector.call(16, 64)
	if pvd.size() == 64 and _texto(pvd.slice(1, 6)) == "CD001":
		var id_sistema := _texto(pvd.slice(8, 40)).strip_edges()
		if id_sistema.begins_with("PSP GAME"):
			return "psp"
		if id_sistema.begins_with("PLAYSTATION"):
			# SYSTEM.CNF dice BOOT2 en PS2 y BOOT en PS1: se busca en los primeros sectores.
			var trozo := _leer(f, 0, mini(f.get_length(), 1200 * tam_sector))
			if _hay(trozo, "BOOT2"):
				return "ps2"
			if _hay(trozo, "BOOT"):
				return "ps1"
			return "ps1" if es_cd or sinc else "ps2"
	return ""
