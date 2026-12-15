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
	# Sin biblioteca (fuera de casa): lo copiado a este dispositivo.
	if raiz == "" or not DirAccess.dir_exists_absolute(raiz):
		var locales := SinConexion.juegos(sistema_id)
		if not locales.is_empty():
			return {"ok": true, "error": "", "juegos": locales, "modo": "sin_conexion"}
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


## Rutas que valen en cualquier dispositivo: lo que está dentro de la carpeta de ROMs se guarda como
## «@roms/gba/juego.gba» (el PC puede verla como Z:/retro/roms y la Deck como /mnt/nas/retro/roms).
static func a_portable(ruta: String) -> String:
	var raiz := Config.raiz_roms().trim_suffix("/")
	if raiz != "" and ruta.begins_with(raiz + "/"):
		return "@roms/" + ruta.substr(raiz.length() + 1)
	return ruta


static func a_local(ruta: String) -> String:
	if ruta.begins_with("@roms/"):
		return Config.raiz_roms().path_join(ruta.substr(6))
	return ruta


## Busca bibliotecas de Plaii ya creadas (con plaii.json) en discos, USB, microSD y unidades de red montadas.
static func buscar_bibliotecas() -> Array:
	var bases: Array = []
	if OS.get_name() == "Windows":
		for letra in "CDEFGHIJKLMNOPQRSTUVWXYZ":
			if DirAccess.dir_exists_absolute(letra + ":/"):
				bases.append(letra + ":/")
	else:
		var home := OS.get_environment("HOME")
		bases.append(home)
		for raiz in ["/run/media", "/media", "/mnt", "/Volumes"]:
			if DirAccess.dir_exists_absolute(raiz):
				bases.append(raiz)
				for d in DirAccess.get_directories_at(raiz):
					bases.append(raiz.path_join(d))   # /run/media/deck, /media/usuario…
	var res: Array = []
	for b in bases:
		var candidatas: Array = [b]
		for d in DirAccess.get_directories_at(b):
			if not d.begins_with(".") and not d in ["Windows", "Program Files", "Program Files (x86)", "proc", "sys", "AppData"]:
				candidatas.append(b.path_join(d))
				for d2 in DirAccess.get_directories_at(b.path_join(d)):
					if d2.to_lower() in ["plaii", "retro", "biblioteca", "juegos", "emulacion", "emulación", "games"]:
						candidatas.append(b.path_join(d).path_join(d2))
		for c in candidatas:
			var marca: String = c.path_join("plaii.json")
			if FileAccess.file_exists(marca) and not c in res.map(func(x): return x.ruta):
				var d = JSON.parse_string(FileAccess.get_file_as_string(marca))
				res.append({"ruta": c, "nombre": str(d.get("nombre", c.get_file())) if typeof(d) == TYPE_DICTIONARY else c.get_file()})
	return res


## Reglas de algunos sistemas: BIOS que no son juegos (neogeo.zip) y juegos que son carpetas
## (PS3: PS3_GAME/USRDIR/EBOOT.BIN; PS4: <Juego>/[CUSA…/]eboot.bin; con el nombre de la carpeta del juego).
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
			elif partes.size() >= 2:
				# PS4: <Juego>/eboot.bin o <Juego>/CUSA00900/eboot.bin → el nombre de la carpeta del juego.
				var k := partes.size() - 2
				if RegEx.create_from_string("^[A-Z]{4}\\d{5}").search(partes[k].to_upper()) and k > 0:
					k -= 1
				j.nombre = _nombre_bonito(partes[k], limpiador)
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
			var j := {
				"nombre": _nombre_bonito(archivo.get_basename(), limpiador),
				"archivo": archivo,
				"ruta": ruta.path_join(archivo),
			}
			# Serie en el nombre (archivos preparados para OPL: «SLUS_209.46.Juego.iso»).
			var serie := NombreJuego.serie(archivo.get_basename())
			if serie != "":
				j["serie"] = serie
			juegos.append(j)
	for sub in dir.get_directories():
		_recorrer(ruta.path_join(sub), exts, juegos, limpiador, nivel + 1, filtro, profundidad)


## «Golden_Sun (USA) [!]» → «Golden Sun»
## «Metroid Fusion (Europe) [!]» → «Metroid Fusion».
static func limpiar_nombre(base: String) -> String:
	return _nombre_bonito(base, RegEx.create_from_string("\\s*[\\(\\[][^\\)\\]]*[\\)\\]]"))


static func _nombre_bonito(base: String, limpiador: RegEx) -> String:
	var limpio := limpiador.sub(NombreJuego.sin_serie(base), "", true).replace("_", " ").strip_edges()
	return limpio if not limpio.is_empty() else base
