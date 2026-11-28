class_name Biblioteca
extends RefCounted
## Escanea la carpeta de un sistema y devuelve la lista de juegos.
## Pensado para ejecutarse en un hilo (no toca nodos).

const PROFUNDIDAD_MAX := 3


const CONTENEDORES := ["zip", "7z"]
const PROFUNDIDAD_SUELTAS := 1   # en la carpeta raíz con ROMs sueltas, solo un nivel de subcarpetas


## Escanea un sistema. Lo normal es una subcarpeta por sistema (<raíz>/gba, <raíz>/snes…).
## Si no existe pero la raíz sí, busca en la raíz las ROMs sueltas de ese sistema: por extensión
## y, en los ZIP, por la extensión del juego que hay dentro. Los 7z sueltos no se pueden asignar.
## sistemas: copia de Config.sistemas (no se lee Config desde el hilo).
## Devuelve { ok, error, juegos, modo: "carpeta" | "sueltas" }
static func escanear_sistema(raiz: String, sistema_id: String, sistemas: Dictionary) -> Dictionary:
	var def: Dictionary = sistemas[sistema_id]
	match def.get("especial", ""):
		"steam":
			return {"ok": true, "error": "", "juegos": SteamLocal.juegos(), "modo": "steam"}
		"epic":
			return {"ok": true, "error": "", "juegos": TiendasPC.epic(), "modo": "epic"}
		"gog":
			return {"ok": true, "error": "", "juegos": TiendasPC.gog(), "modo": "gog"}
	var exts := PackedStringArray(def.extensiones)
	if raiz == "":
		return {"ok": false, "error": "Falta la carpeta de ROMs: configúrala en Ajustes.", "juegos": [], "modo": ""}
	var propia := raiz.path_join(def.get("carpeta", sistema_id))
	if DirAccess.dir_exists_absolute(propia):
		var r := escanear(propia, exts)
		r["modo"] = "carpeta"
		_quitar_partes(r)
		_ajustar(r, def)
		return r
	var filtro := func(ruta: String) -> bool: return sistema_de_archivo(ruta, sistemas) == sistema_id
	var r := escanear(raiz, exts, filtro, PROFUNDIDAD_SUELTAS)
	r["modo"] = "sueltas"
	_quitar_partes(r)
	_ajustar(r, def)
	return r


static var _nombres_arcade: Dictionary = {}


static func _arcade() -> Dictionary:
	if _nombres_arcade.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://config/arcade_nombres.json"))
		_nombres_arcade = d if typeof(d) == TYPE_DICTIONARY else {"nombres": {}}
	return _nombres_arcade


## Reglas de algunos sistemas: BIOS que no son juegos (neogeo.zip) y juegos que son carpetas
## (PS3: PS3_GAME/USRDIR/EBOOT.BIN, con el nombre de la carpeta del juego).
static func _ajustar(r: Dictionary, def: Dictionary) -> void:
	if not r.get("ok", false):
		return
	var ocultar: Array = def.get("ocultar", [])
	var arcade: Dictionary = _arcade() if def.get("nombres_arcade", false) else {}
	if not arcade.is_empty():
		ocultar = ocultar + arcade.get("bios", [])
	var limpiador := RegEx.create_from_string("\\s*[\\(\\[][^\\)\\]]*[\\)\\]]")
	var solo_bin := str(def.get("solo_bin", ""))
	var res: Array = []
	for j in r.juegos:
		var archivo: String = j.archivo
		if archivo.to_lower() in ocultar:
			continue
		# Arcade: «mslug.zip» → «Metal Slug - Super Vehicle-001» (nombres de FinalBurn Neo).
		var real: String = arcade.get("nombres", {}).get(archivo.get_basename().to_lower(), "")
		if real != "":
			j.nombre = _nombre_bonito(real, limpiador)
		if solo_bin != "" and archivo.get_extension().to_lower() == "bin":
			if archivo.to_upper() != solo_bin:
				continue
			var partes: PackedStringArray = j.ruta.split("/")
			var i := partes.find("PS3_GAME")
			if i > 0:
				j.nombre = _nombre_bonito(partes[i - 1], RegEx.create_from_string("\\s*[\\(\\[][^\\)\\]]*[\\)\\]]"))
		res.append(j)
	if not arcade.is_empty():
		res.sort_custom(func(a, b): return a.nombre.naturalnocasecmp_to(b.nombre) < 0)
	r.juegos = res


## Juegos de varios discos: los .cue/.chd/.iso que ya están en un .m3u, y los .bin/.iso que ya
## están en un .cue, no salen como juegos aparte.
static func _quitar_partes(r: Dictionary) -> void:
	if not r.get("ok", false):
		return
	var partes := {}
	for j in r.juegos:
		var ext: String = j.ruta.get_extension().to_lower()
		if ext != "m3u" and ext != "cue":
			continue
		var dir: String = j.ruta.get_base_dir()
		for linea in FileAccess.get_file_as_string(j.ruta).split("\n"):
			linea = linea.strip_edges()
			if linea == "" or linea.begins_with("#"):
				continue
			if ext == "cue":
				if not linea.to_upper().begins_with("FILE"):
					continue
				var a := linea.find("\"")
				var b := linea.rfind("\"")
				linea = linea.substr(a + 1, b - a - 1) if a >= 0 and b > a else linea.split(" ")[1]
			partes[dir.path_join(linea.replace("\\", "/")).simplify_path()] = true
	if not partes.is_empty():
		r.juegos = r.juegos.filter(func(j): return not partes.has(j.ruta.simplify_path()))


## Sistema al que pertenece un archivo por su extensión, o "" si es ambiguo o desconocido.
static func sistema_de_archivo(ruta: String, sistemas: Dictionary) -> String:
	var ext := ruta.get_extension().to_lower()
	if ext == "zip":
		ext = str(Hashes.zip_mayor(ruta).get("nombre", "")).get_extension().to_lower()
	if ext == "" or ext in CONTENEDORES:
		return ""
	var candidatos: Array = []
	for id in sistemas:
		if ext in sistemas[id].get("extensiones", []):
			candidatos.append(id)
	return candidatos[0] if candidatos.size() == 1 else ""


## Devuelve { ok: bool, error: String, juegos: Array[Dictionary] }
## filtro (opcional): Callable(ruta) -> bool para descartar archivos.
static func escanear(ruta_raiz: String, extensiones: PackedStringArray, filtro: Callable = Callable(),
		profundidad: int = PROFUNDIDAD_MAX) -> Dictionary:
	if not DirAccess.dir_exists_absolute(ruta_raiz):
		return {"ok": false, "error": "No existe la carpeta: %s" % ruta_raiz, "juegos": []}
	var juegos: Array = []
	var limpiador := RegEx.create_from_string("\\s*[\\(\\[][^\\)\\]]*[\\)\\]]")
	_recorrer(ruta_raiz, extensiones, juegos, limpiador, 0, filtro, profundidad)
	juegos.sort_custom(func(a, b): return a.nombre.naturalnocasecmp_to(b.nombre) < 0)
	return {"ok": true, "error": "", "juegos": juegos}


static func _recorrer(ruta: String, exts: PackedStringArray, juegos: Array, limpiador: RegEx, nivel: int,
		filtro: Callable, profundidad: int) -> void:
	if nivel > profundidad:
		return
	var dir := DirAccess.open(ruta)
	if dir == null:
		return
	for archivo in dir.get_files():
		if archivo.get_extension().to_lower() in exts:
			if filtro.is_valid() and not filtro.call(ruta.path_join(archivo)):
				continue
			juegos.append({
				"nombre": _nombre_bonito(archivo.get_basename(), limpiador),
				"archivo": archivo,
				"ruta": ruta.path_join(archivo),
			})
	for sub in dir.get_directories():
		_recorrer(ruta.path_join(sub), exts, juegos, limpiador, nivel + 1, filtro, profundidad)


## «Golden_Sun (USA) [!]» → «Golden Sun»
## «Metroid Fusion (Europe) [!]» → «Metroid Fusion».
static func limpiar_nombre(base: String) -> String:
	return _nombre_bonito(base, RegEx.create_from_string("\\s*[\\(\\[][^\\)\\]]*[\\)\\]]"))


static func _nombre_bonito(base: String, limpiador: RegEx) -> String:
	var limpio := limpiador.sub(base, "", true).replace("_", " ").strip_edges()
	return limpio if not limpio.is_empty() else base
