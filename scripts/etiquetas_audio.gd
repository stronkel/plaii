class_name EtiquetasAudio
extends RefCounted
## Título y artista de una canción para el cartel de «Mi música»: etiquetas ID3v2 (mp3) o comentarios
## Vorbis (ogg); si no tiene, el nombre del archivo arreglado («01 - mi_cancion» → «Mi cancion»).


static func titulo(ruta: String) -> String:
	var t := {}
	match ruta.get_extension().to_lower():
		"mp3":
			t = _id3(ruta)
		"ogg", "flac":
			t = _vorbis(ruta)   # FLAC guarda las etiquetas igual que Ogg (comentarios Vorbis)
	var nombre := str(t.get("titulo", "")).strip_edges()
	if nombre == "":
		nombre = _limpiar(ruta.get_file().get_basename())
	var artista := str(t.get("artista", "")).strip_edges()
	return nombre if artista == "" else "%s · %s" % [nombre, artista]


static func _limpiar(n: String) -> String:
	n = n.replace("_", " ").strip_edges()
	var re := RegEx.create_from_string("^\\d{1,3}\\s*[-.]?\\s*")
	n = re.sub(n, "")
	return n.capitalize() if n == n.to_lower() else n


## ID3v2.3 / 2.4: marcos TIT2 (título) y TPE1 (artista).
static func _id3(ruta: String) -> Dictionary:
	var f := FileAccess.open(ruta, FileAccess.READ)
	if f == null or f.get_length() < 10:
		return {}
	var cab := f.get_buffer(10)
	if cab.slice(0, 3).get_string_from_ascii() != "ID3":
		return {}
	var version := cab[3]
	var tam := (cab[6] << 21) | (cab[7] << 14) | (cab[8] << 7) | cab[9]
	var datos := f.get_buffer(mini(tam, 512 * 1024))
	var res := {}
	var i := 0
	while i + 10 <= datos.size():
		var id := datos.slice(i, i + 4).get_string_from_ascii()
		if id.strip_edges() == "" or datos[i] == 0:
			break
		var t := 0
		if version >= 4:
			t = (datos[i + 4] << 21) | (datos[i + 5] << 14) | (datos[i + 6] << 7) | datos[i + 7]
		else:
			t = (datos[i + 4] << 24) | (datos[i + 5] << 16) | (datos[i + 6] << 8) | datos[i + 7]
		if t <= 0 or i + 10 + t > datos.size():
			break
		if id == "TIT2" or id == "TPE1":
			res["titulo" if id == "TIT2" else "artista"] = _texto_id3(datos.slice(i + 10, i + 10 + t))
		i += 10 + t
	return res


static func _texto_id3(b: PackedByteArray) -> String:
	if b.is_empty():
		return ""
	var cuerpo := b.slice(1)
	match b[0]:
		1, 2:
			return cuerpo.get_string_from_utf16().replace(char(0xFEFF), "").replace(char(0xFFFE), "")
		3:
			return cuerpo.get_string_from_utf8()
	var s := ""
	for c in cuerpo:
		if c == 0:
			break
		s += char(c)
	return s


## Comentarios Vorbis: TITLE= y ARTIST= en el principio del archivo.
static func _vorbis(ruta: String) -> Dictionary:
	var f := FileAccess.open(ruta, FileAccess.READ)
	if f == null:
		return {}
	var b := f.get_buffer(mini(int(f.get_length()), 64 * 1024))
	var res := {}
	for par in [["TITLE=", "titulo"], ["ARTIST=", "artista"]]:
		for variante in [par[0], par[0].to_lower()]:
			var aguja: PackedByteArray = variante.to_ascii_buffer()
			var p := _buscar(b, aguja)
			if p >= 4:
				var largo := b[p - 4] | (b[p - 3] << 8) | (b[p - 2] << 16) | (b[p - 1] << 24)
				var ini := p + aguja.size()
				var fin := mini(p + largo, b.size())
				if fin > ini:
					res[par[1]] = b.slice(ini, fin).get_string_from_utf8()
					break
	return res


static func _buscar(b: PackedByteArray, aguja: PackedByteArray) -> int:
	var n := aguja.size()
	for i in range(0, b.size() - n):
		if b[i] == aguja[0] and b.slice(i, i + n) == aguja:
			return i
	return -1
