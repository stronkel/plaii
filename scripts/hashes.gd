class_name Hashes
extends RefCounted
## Identidad de una ROM para buscarla en bases de datos (iiDB; más adelante RetroAchievements).
## - Archivos sueltos: MD5 del archivo completo.
## - ZIP: CRC32 del archivo más grande de dentro, leído del directorio del ZIP (sin descomprimir).
## - 7z, CHD, RVZ, ISO…: sin hash (su hash de contenedor no coincide con las bases de datos); se busca por título.
## Pensado para ejecutarse en un hilo.

const TAM_MAX_MD5 := 64 * 1024 * 1024  # evita leer ISOs enteras por la red
const SIN_HASH := ["7z", "chd", "rvz", "iso", "cso", "wbfs", "gcz", "pbp", "cue", "m3u", "bin"]


## Devuelve { kind, value } o {} si no se puede identificar por hash.
static func identidad(ruta: String) -> Dictionary:
	var ext := ruta.get_extension().to_lower()
	if ext in SIN_HASH:
		return {}
	if ext == "zip":
		var crc := crc32_zip(ruta)
		return {"kind": "crc32", "value": crc} if crc != "" else {}
	var f := FileAccess.open(ruta, FileAccess.READ)
	if f == null or f.get_length() > TAM_MAX_MD5:
		return {}
	f.close()
	var md5 := FileAccess.get_md5(ruta)
	return {"kind": "md5", "value": md5} if md5 != "" else {}


## CRC32 (8 hex, con ceros a la izquierda) del archivo más grande de un ZIP, o "".
static func crc32_zip(ruta: String) -> String:
	return zip_mayor(ruta).get("crc", "")


## Nombre y CRC32 del archivo más grande de un ZIP, leídos del directorio central sin descomprimir.
## Devuelve { nombre, crc } o {} si no es un ZIP válido.
static func zip_mayor(ruta: String) -> Dictionary:
	var f := FileAccess.open(ruta, FileAccess.READ)
	if f == null:
		return {}
	var tam := f.get_length()
	var leer := mini(tam, 22 + 65535)  # registro final + comentario máximo
	f.seek(tam - leer)
	var cola := f.get_buffer(leer)
	for i in range(cola.size() - 22, -1, -1):
		if cola.decode_u32(i) != 0x06054b50:  # fin del directorio central
			continue
		var entradas := cola.decode_u16(i + 10)
		f.seek(cola.decode_u32(i + 16))
		var mejor_crc := 0
		var mejor_tam := -1
		var mejor_nombre := ""
		for _k in entradas:
			var cab := f.get_buffer(46)
			if cab.size() < 46 or cab.decode_u32(0) != 0x02014b50:
				break
			var crc := cab.decode_u32(16)
			var sin_comprimir := cab.decode_u32(24)
			var largo_nombre := cab.decode_u16(28)
			var nombre := f.get_buffer(largo_nombre).get_string_from_utf8()
			f.seek(f.get_position() + cab.decode_u16(30) + cab.decode_u16(32))
			if sin_comprimir > mejor_tam:
				mejor_tam = sin_comprimir
				mejor_crc = crc
				mejor_nombre = nombre
		return {"nombre": mejor_nombre, "crc": "%08x" % mejor_crc} if mejor_tam >= 0 else {}
	return {}
