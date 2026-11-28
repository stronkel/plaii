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
	var exts := PackedStringArray(def.extensiones)
	if raiz == "":
		return {"ok": false, "error": "Falta la carpeta de ROMs: configúrala en Ajustes.", "juegos": [], "modo": ""}
	var propia := raiz.path_join(def.get("carpeta", sistema_id))
	if DirAccess.dir_exists_absolute(propia):
		var r := escanear(propia, exts)
		r["modo"] = "carpeta"
		return r
	var filtro := func(ruta: String) -> bool: return sistema_de_archivo(ruta, sistemas) == sistema_id
	var r := escanear(raiz, exts, filtro, PROFUNDIDAD_SUELTAS)
	r["modo"] = "sueltas"
	return r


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
