class_name MiniaturasLibretro
extends RefCounted
## Carátulas sin clave ni cuenta: libretro-thumbnails (la base abierta que usa RetroArch), en
## thumbnails.libretro.com/<sistema>/Named_Boxarts/<juego>.png. Los nombres siguen No-Intro / Redump
## («Super Metroid (Japan, USA) (En,Ja)»): se prueba primero el nombre del archivo tal cual y, si
## no está, se busca el parecido en la lista de la carpeta (se guarda 30 días en caché).

const BASE := "https://thumbnails.libretro.com"
const DIAS_LISTA := 30
## Tipo de Plaii → carpeta de libretro. Los iconos cuadrados no existen allí: se usa la caja.
const CARPETAS := {"cover": "Named_Boxarts", "icon": "Named_Boxarts", "hero": "Named_Snaps",
	"logo": "Named_Logos", "titulo": "Named_Titles"}
const SISTEMAS := {
	"gb": "Nintendo - Game Boy", "gbc": "Nintendo - Game Boy Color", "gba": "Nintendo - Game Boy Advance",
	"nds": "Nintendo - Nintendo DS", "3ds": "Nintendo - Nintendo 3DS",
	"nes": "Nintendo - Nintendo Entertainment System", "snes": "Nintendo - Super Nintendo Entertainment System",
	"n64": "Nintendo - Nintendo 64", "gc": "Nintendo - GameCube", "wii": "Nintendo - Wii", "wiiu": "Nintendo - Wii U",
	"ms": "Sega - Master System - Mark III", "gg": "Sega - Game Gear", "md": "Sega - Mega Drive - Genesis",
	"saturn": "Sega - Saturn", "dc": "Sega - Dreamcast",
	"pce": "NEC - PC Engine - TurboGrafx 16", "pcecd": "NEC - PC Engine CD - TurboGrafx-CD",
	"neogeo": "SNK - Neo Geo", "arcade": "FBNeo - Arcade Games",
	"ps1": "Sony - PlayStation", "ps2": "Sony - PlayStation 2", "psp": "Sony - PlayStation Portable",
	"ps3": "Sony - PlayStation 3", "ps4": "Sony - PlayStation 4",
	"xbox": "Microsoft - Xbox", "xbox360": "Microsoft - Xbox 360",
}
## Caracteres que libretro cambia por «_» en los nombres de archivo.
const PROHIBIDOS := ["&", "*", "/", ":", "`", "<", ">", "?", "\\", "|", "\""]


static func base() -> String:
	return Config.url_servicio("libretro_miniaturas", BASE)


static func tiene(sistema_id: String) -> bool:
	return SISTEMAS.has(sistema_id)


static func nombre_archivo(n: String) -> String:
	for c in PROHIBIDOS:
		n = n.replace(c, "_")
	return n


static func url(sistema_id: String, tipo: String, nombre: String) -> String:
	return "%s/%s/%s/%s.png" % [base(), SISTEMAS[sistema_id].uri_encode(), CARPETAS.get(tipo, "Named_Boxarts"), nombre_archivo(nombre).uri_encode()]


## Nombres candidatos por orden: el del archivo (No-Intro), el limpio (arcade: la descripción).
static func nombres(sistema_id: String, juego: Dictionary) -> Array:
	var r: Array = []
	var archivo: String = str(juego.get("archivo", "")).get_basename()
	if sistema_id in ["arcade", "neogeo"]:
		r.append(str(juego.get("nombre", "")))
	if archivo != "":
		r.append(archivo)
	if str(juego.get("nombre", "")) not in r:
		r.append(str(juego.get("nombre", "")))
	return r.filter(func(x): return x != "")


## Forma comparable: sin paréntesis ni corchetes, sin artículos movidos, solo letras y números.
static func normalizar(n: String) -> String:
	var s := n.to_lower()
	var limpio := ""
	var nivel := 0
	for ch in s:
		if ch in "([":
			nivel += 1
		elif ch in ")]":
			nivel = maxi(nivel - 1, 0)
		elif nivel == 0:
			limpio += ch
	limpio = limpio.replace(", the", "").replace("the ", "").replace(" - ", " ")
	var res := ""
	for ch in limpio:
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			res += ch
	return res


## Elige en la lista el que mejor encaja: mismo nombre normalizado y, entre ellos, la región
## preferida (Europe, USA…), luego el más corto (sin «Beta», «Rev 1»…).
static func mejor(lista: PackedStringArray, buscado: String, region: String) -> String:
	var objetivo := normalizar(buscado)
	if objetivo == "":
		return ""
	var iguales: Array = []
	for n in lista:
		if normalizar(n) == objetivo:
			iguales.append(n)
	if iguales.is_empty():
		return ""
	var pref := region if region != "" else "Europe"
	iguales.sort_custom(func(a, b):
		var pa := int(a.contains(pref)) * 2 + int(a.contains("USA") or a.contains("World"))
		var pb := int(b.contains(pref)) * 2 + int(b.contains("USA") or b.contains("World"))
		if pa != pb:
			return pa > pb
		return a.length() < b.length())
	return iguales[0]


static func archivo_lista(sistema_id: String, tipo: String) -> String:
	return Datos.u("cache/libretro/%s_%s.txt" % [sistema_id, CARPETAS.get(tipo, "Named_Boxarts")])


## Nombres de la lista cacheada (vacío si no hay o caducó).
static func lista_cacheada(sistema_id: String, tipo: String) -> PackedStringArray:
	var ruta := archivo_lista(sistema_id, tipo)
	if not FileAccess.file_exists(ruta):
		return PackedStringArray()
	if Time.get_unix_time_from_system() - FileAccess.get_modified_time(ruta) > DIAS_LISTA * 86400:
		return PackedStringArray()
	return FileAccess.get_file_as_string(ruta).split("\n", false)


## De la página índice de la carpeta (HTML del servidor) a la lista de nombres sin «.png».
static func leer_indice(html: String) -> PackedStringArray:
	var res := PackedStringArray()
	var re := RegEx.create_from_string("href=\"([^\"?/]+)\\.png\"")
	for m in re.search_all(html):
		res.append(m.get_string(1).uri_decode())
	return res


static func guardar_lista(sistema_id: String, tipo: String, lista: PackedStringArray) -> void:
	DirAccess.make_dir_recursive_absolute(Datos.u("cache/libretro"))
	var f := FileAccess.open(archivo_lista(sistema_id, tipo), FileAccess.WRITE)
	if f:
		f.store_string("\n".join(lista))
