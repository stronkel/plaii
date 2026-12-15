class_name ArteRemoto
extends Node
## Arte de consola descargado de un repositorio público (por defecto stronkel/plaii-arte), igual que
## las carátulas de libretro: Plaii no lo lleva dentro, cada equipo lo baja a su caché.
## Consolas: <tipo>/<id>.png|jpg (sistemas, marcos, heroes) y logos/<id>.svg.
## Juegos: juegos/<id>/cajas|iconos|logos|banners/<Nombre>.png|jpg, sonidos/<Nombre>.ogg y juegos/<id>/lista.json
## (Steam, Epic, GOG y Windows buscan en juegos/pc; lo que falte, en juegos/todas).
##   {"cajas": {"Super Metroid (Japan, USA).png": "<sha256>"}, "iconos": {…}, "logos": {…}}
## «indice.json» lleva la huella del arte de consola y de cada lista:
##   {"version": 1, "archivos": {"sistemas/gba.png": "<sha256>", "juegos/gba/lista.json": "…"}}
## Al arrancar se baja el índice y lo que falta o ha cambiado (arte de consola y listas). Las imágenes
## de juego no: las pide Medios al necesitarlas (primero aquí, luego libretro).
## Lo que ya no está en el índice se borra de la caché.
## Orden en Emblemas: biblioteca del usuario → paquete completo (privadas) → esta caché → paquete público.

signal cambiado

const BASE := "https://raw.githubusercontent.com/stronkel/plaii-arte/main"
const TIPOS := ["sistemas", "marcos", "heroes", "logos"]
## Carpeta del repositorio → tipo de Medios (se guarda como «<tipo>_plaii.<ext>» junto al juego).
const COMUN := "todas"   # juegos/todas/…: arte de juego sin separar por consola
const CARPETAS_JUEGO := {"cajas": "cover", "iconos": "icono", "logos": "logo", "banners": "hero", "sonidos": "sonido"}
const EXT_CARPETA := {"sonidos": ["ogg"]}   # el resto: png o jpg
## Sistemas de Plaii que en el repositorio van juntos en otra carpeta (todo el PC en «pc»).
const CARPETA_DE := {"steam": "pc", "epic": "pc", "gog": "pc", "windows": "pc"}
const PROHIBIDOS := ["/", "\\"]   # el nombre solo va en la URL; se guarda como cover_plaii.png…

static var _listas := {}   # sistema → {carpeta → {nombre normalizado → [archivos]}, "_crudo": {carpeta → {archivo → sha}}}
const ESPERA := 0.15   # entre descargas, para no aporrear el servidor

var _ocupado := false


static func base() -> String:
	return str(Config.obtener(["servicios", "arte_consolas"], BASE)).trim_suffix("/")


static func activo() -> bool:
	return str(Config.obtener(["interfaz", "arte_remoto"], "si")) == "si"


static func carpeta() -> String:
	return Datos.u("arte_consolas")


## Ruta de la caché para <tipo>/<id> (png o jpg), o «» si no está.
static func ruta(tipo: String, id: String) -> String:
	if not activo():
		return ""
	for ext in ["png", "jpg"]:
		var r := carpeta().path_join("%s/%s.%s" % [tipo, id, ext])
		if FileAccess.file_exists(r):
			return r
	return ""


static func _id_valido(id: String) -> bool:
	for ch in id:
		if not ((ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_" or ch == "-"):
			return false
	return id != ""


## Solo rutas del tipo «sistemas/gba.png», «logos/gba.svg» o «juegos/gba/lista.json»: nada de «..»,
## subcarpetas raras ni otras extensiones.
static func ruta_valida(rel: String) -> bool:
	var partes := rel.split("/")
	if partes.size() == 3 and partes[0] == "juegos":
		return _id_valido(partes[1]) and partes[2] == "lista.json"
	if partes.size() != 2 or partes[0] not in TIPOS:
		return false
	var nombre := partes[1]
	var exts := ["svg"] if partes[0] == "logos" else ["png", "jpg"]
	return nombre.get_extension() in exts and _id_valido(nombre.get_basename())


## Nombre de imagen de juego aceptable (lo que manda el repositorio, por si acaso).
static func nombre_juego_valido(n: String) -> bool:
	if n.get_extension().to_lower() not in ["png", "jpg", "ogg"] or n.get_basename().strip_edges() == "" or n.begins_with("."):
		return false
	for c in PROHIBIDOS:
		if n.contains(c):
			return false
	return not n.contains("..")


static func url(rel: String) -> String:
	var partes := PackedStringArray()
	for p in rel.split("/"):
		partes.append(p.uri_encode())
	return base() + "/" + "/".join(partes)


# ---------- Juegos ----------

static func _lista(sistema_id: String) -> Dictionary:
	if _listas.has(sistema_id):
		return _listas[sistema_id]
	var res := {}
	var r := carpeta().path_join("juegos/%s/lista.json" % sistema_id)
	if activo() and FileAccess.file_exists(r):
		var d = JSON.parse_string(FileAccess.get_file_as_string(r))
		if typeof(d) == TYPE_DICTIONARY:
			for c in CARPETAS_JUEGO:
				var crudo = d.get(c, {})
				if typeof(crudo) != TYPE_DICTIONARY:
					continue
				var por_nombre := {}
				var limpio := {}
				for archivo in crudo:
					var a := str(archivo)
					if not nombre_juego_valido(a) or a.get_extension().to_lower() not in EXT_CARPETA.get(c, ["png", "jpg"]):
						continue
					limpio[a] = str(crudo[archivo]).to_lower()
					var n := MiniaturasLibretro.normalizar(a.get_basename())
					if not por_nombre.has(n):
						por_nombre[n] = []
					por_nombre[n].append(a)
				res[c] = {"crudo": limpio, "nombres": por_nombre}
	_listas[sistema_id] = res
	return res


static func olvidar_listas() -> void:
	_listas.clear()


## Imágenes del repositorio para este juego: [{tipo, rel, sha, ext}] (tipo de Medios: cover, icono, logo).
## Se busca por el nombre exacto (No-Intro / Redump, como libretro) y, si no, por el nombre parecido
## (sin región ni paréntesis), prefiriendo la región del usuario.
## Primero la carpeta de la consola y, para lo que no esté, «juegos/todas» (arte sin separar por
## consola: se busca por el nombre del juego).
static func de_juego(sistema_id: String, juego: Dictionary, region := "") -> Array:
	var res: Array = _de_juego_en(CARPETA_DE.get(sistema_id, sistema_id), sistema_id, juego, region)
	if sistema_id != COMUN:
		var ya := res.map(func(x): return x.tipo)
		for it in _de_juego_en(COMUN, sistema_id, juego, region):
			if it.tipo not in ya:
				res.append(it)
	return res


static func _de_juego_en(carpeta_sis: String, sistema_id: String, juego: Dictionary, region: String) -> Array:
	var l := _lista(carpeta_sis)
	if l.is_empty():
		return []
	var candidatos: Array = MiniaturasLibretro.nombres(sistema_id, juego)
	var res: Array = []
	for c in CARPETAS_JUEGO:
		if not l.has(c):
			continue
		var crudo: Dictionary = l[c].crudo
		var elegido := ""
		for n in candidatos:
			var limpio := MiniaturasLibretro.nombre_archivo(str(n))
			for ext in EXT_CARPETA.get(c, ["png", "jpg"]):
				if crudo.has(limpio + "." + ext):
					elegido = limpio + "." + ext
					break
			if elegido != "":
				break
		if elegido == "":
			for n in candidatos:
				var iguales: Array = l[c].nombres.get(MiniaturasLibretro.normalizar(str(n)), [])
				if iguales.is_empty():
					continue
				var sin_ext := PackedStringArray()
				for a in iguales:
					sin_ext.append(str(a).get_basename())
				var m := MiniaturasLibretro.mejor(sin_ext, str(n), region)
				for a in iguales:
					if str(a).get_basename() == m:
						elegido = a
						break
				if elegido != "":
					break
		if elegido == "":
			# Nombre distinto (saga, guiones, serie de OPL…): el más parecido de la carpeta.
			var archivos: Array = crudo.keys()
			var nombres := PackedStringArray()
			for a in archivos:
				nombres.append(str(a).get_basename())
			for n in candidatos:
				var m := NombreJuego.mejor(nombres, str(n), region, "arte|%s|%s" % [carpeta_sis, c])
				if m != "":
					elegido = archivos[nombres.find(m)]
					break
		if elegido != "":
			res.append({"tipo": CARPETAS_JUEGO[c], "rel": "juegos/%s/%s/%s" % [carpeta_sis, c, elegido],
				"sha": crudo[elegido], "ext": elegido.get_extension().to_lower()})
	return res


## Todas las imágenes del repositorio que valen para elegir (caja o icono), de cualquier región:
## [rel]. Para «cover», primero cajas y luego iconos; para «icon», al revés.
static func alternativas(sistema_id: String, juego: Dictionary, tipo: String) -> Array:
	var res: Array = []
	var buscados := {}
	for n in MiniaturasLibretro.nombres(sistema_id, juego):
		buscados[MiniaturasLibretro.normalizar(str(n))] = true
	var carpetas_j: Array = ["cajas", "iconos"] if tipo != "icon" else ["iconos", "cajas"]
	for c in carpetas_j:
		for sis in [CARPETA_DE.get(sistema_id, sistema_id), COMUN]:
			var l := _lista(sis)
			if not l.has(c):
				continue
			for n in buscados:
				for a in l[c].nombres.get(n, []):
					var rel := "juegos/%s/%s/%s" % [sis, c, a]
					if rel not in res:
						res.append(rel)
	return res


## Logo de la consola (SVG) o null.
static func logo_consola(id: String, alto := 256) -> Texture2D:
	var r := carpeta().path_join("logos/%s.svg" % id)
	if not activo() or not FileAccess.file_exists(r):
		return null
	var img := Image.new()
	var texto := FileAccess.get_file_as_string(r)
	if img.load_svg_from_string(texto, 1.0) != OK or img.get_height() == 0:
		return null
	var escala := float(alto) / img.get_height()
	if absf(escala - 1.0) > 0.01:
		img.load_svg_from_string(texto, escala)
	return ImageTexture.create_from_image(img)


## Baja el índice y pone la caché al día. Devuelve cuántos archivos han cambiado (-1 si no se pudo).
func actualizar() -> int:
	if _ocupado or not activo():
		return 0
	_ocupado = true
	var n := await _actualizar()
	_ocupado = false
	if n > 0:
		cambiado.emit()
	return n


func _actualizar() -> int:
	var r := await _bajar(base() + "/indice.json")
	if r.is_empty():
		return -1
	var d = JSON.parse_string((r as PackedByteArray).get_string_from_utf8())
	if typeof(d) != TYPE_DICTIONARY or typeof(d.get("archivos")) != TYPE_DICTIONARY:
		push_warning("ArteRemoto: índice no válido")
		return -1
	var archivos: Dictionary = d["archivos"]
	var cambios := 0
	var hecho := 0
	for rel in archivos:
		hecho += 1
		var rel_s := str(rel)
		if not ruta_valida(rel_s):
			continue
		var huella := str(archivos[rel]).to_lower()
		var local := carpeta().path_join(rel_s)
		if FileAccess.file_exists(local) and FileAccess.get_sha256(local) == huella:
			continue
		ProgresoDescargas.contar("arte", "Arte de consolas (repositorio de Plaii)", hecho, archivos.size())
		var datos := await _bajar(url(rel_s))
		if datos.is_empty():
			continue
		var tmp := local + ".parcial"
		DirAccess.make_dir_recursive_absolute(local.get_base_dir())
		var f := FileAccess.open(tmp, FileAccess.WRITE)
		if f == null:
			continue
		f.store_buffer(datos)
		f.close()
		if FileAccess.get_sha256(tmp) != huella:
			push_warning("ArteRemoto: huella distinta en " + rel_s)
			DirAccess.remove_absolute(tmp)
			continue
		# Si antes era .jpg y ahora .png (o al revés), fuera la otra.
		if local.get_extension() in ["png", "jpg"]:
			var otra := local.get_basename() + (".jpg" if local.get_extension() == "png" else ".png")
			if FileAccess.file_exists(otra):
				DirAccess.remove_absolute(otra)
		DirAccess.rename_absolute(tmp, local)
		cambios += 1
		await get_tree().create_timer(ESPERA).timeout
	# Lo que ya no está en el índice, fuera.
	for tipo in TIPOS:
		var dir: String = carpeta().path_join(tipo)
		if not DirAccess.dir_exists_absolute(dir):
			continue
		for f in DirAccess.get_files_at(dir):
			if not archivos.has(tipo + "/" + f):
				DirAccess.remove_absolute(dir.path_join(f))
				cambios += 1
	var dj := carpeta().path_join("juegos")
	if DirAccess.dir_exists_absolute(dj):
		for sis in DirAccess.get_directories_at(dj):
			if not archivos.has("juegos/%s/lista.json" % sis):
				DirAccess.remove_absolute(dj.path_join(sis).path_join("lista.json"))
				cambios += 1
	ProgresoDescargas.terminar("arte")
	if cambios > 0:
		olvidar_listas()
	return cambios


func _bajar(url: String) -> PackedByteArray:
	var http := HTTPRequest.new()
	http.timeout = 30.0
	add_child(http)
	if http.request(url) != OK:
		http.queue_free()
		return PackedByteArray()
	var r: Array = await http.request_completed
	http.queue_free()
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
		return PackedByteArray()
	return r[3]
