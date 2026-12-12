class_name Integrado
## Emulación integrada (experimental): núcleos libretro dentro de Plaii mediante la extensión
## addons/plaii_libretro. Si la extensión o el núcleo no están, se usa el emulador externo.

const EXT_LIB := {"Windows": "dll", "Linux": "so", "macOS": "dylib", "Android": "so"}
const COMPRIMIDOS := ["zip"]


## ¿Está la extensión cargada en esta plataforma?
static func extension_lista() -> bool:
	return ClassDB.class_exists("NucleoLibretro")


static func activado() -> bool:
	return str(Config.obtener(["interfaz", "integrado"], "si")) == "si"


static func nombre_nucleo(sistema_id: String) -> String:
	return str(Config.sistemas.get(sistema_id, {}).get("nucleo", ""))


## Carpetas donde buscar núcleos: la configurada, «nucleos» junto al ejecutable y user://nucleos.
static func carpetas_nucleos() -> Array[String]:
	var res: Array[String] = []
	var propia := str(Config.obtener(["integrado", "dir_nucleos"], ""))
	if propia != "":
		res.append(propia)
	res.append(OS.get_executable_path().get_base_dir().path_join("nucleos"))
	res.append(Datos.u("nucleos"))
	return res


static func ruta_nucleo(sistema_id: String) -> String:
	var nombre := nombre_nucleo(sistema_id)
	if nombre == "":
		return ""
	var archivo := "%s_libretro.%s" % [nombre, EXT_LIB.get(OS.get_name(), "so")]
	for carpeta in carpetas_nucleos():
		if FileAccess.file_exists(carpeta.path_join(archivo)):
			return carpeta.path_join(archivo)
	return ""


## ¿Se puede jugar este sistema dentro de Plaii?
static func puede(sistema_id: String) -> bool:
	if Nucleos3D.NUCLEOS.has(sistema_id) and Nucleos3D.modo_externo(sistema_id):
		return false
	# Cualquier consola puede quedar «con su emulador siempre» (a mano o tras un cierre al arrancar).
	if str(Config.obtener(["interfaz", "modo_3d_sistema", sistema_id], "")) == "externo":
		return false
	return activado() and extension_lista() and ruta_nucleo(sistema_id) != ""


static func etiqueta(sistema_id: String) -> String:
	return "integrado (%s)" % nombre_nucleo(sistema_id)


## Carpeta de BIOS del sistema (<biblioteca>/bios/<sistema> o user://bios/<sistema>).
static func dir_bios(sistema_id: String) -> String:
	var base := str(Config.obtener(["rutas", "bios"], ""))
	if base == "":
		base = Datos.u("bios")
	var dir := base.path_join(sistema_id)
	DirAccess.make_dir_recursive_absolute(dir)
	return dir


## Primera BIOS obligatoria que no está en su carpeta («bios» en sistemas.json), o "".
static func bios_que_falta(sistema_id: String) -> String:
	var dir := dir_bios(sistema_id)
	for b in Config.sistemas.get(sistema_id, {}).get("bios", []):
		if not FileAccess.file_exists(dir.path_join(b)):
			return b
	# «bios_una»: vale cualquiera de la lista (p. ej. Saturn europea o japonesa).
	var una: Array = Config.sistemas.get(sistema_id, {}).get("bios_una", [])
	if not una.is_empty() and not una.any(func(b): return FileAccess.file_exists(dir.path_join(b))):
		return " o ".join(una)
	return ""


## Carpeta de partidas guardadas (<biblioteca>/saves/<sistema> o user://saves/<sistema>).
static func dir_guardado(sistema_id: String) -> String:
	var base := str(Config.obtener(["rutas", "saves"], ""))
	if base == "":
		base = Datos.u("saves")
	var dir := base.path_join(Perfiles.subcarpeta()).path_join(sistema_id)
	DirAccess.make_dir_recursive_absolute(dir)
	return dir


## Los .zip se descomprimen a user://temporal (el núcleo integrado los quiere sueltos).
## Devuelve la ruta lista para el núcleo o "" si no se pudo.
static func preparar_rom(ruta: String) -> String:
	if ruta.get_extension().to_lower() not in COMPRIMIDOS:
		return ruta
	var mayor := Hashes.zip_mayor(ruta)
	if mayor.is_empty():
		return ""
	var zip := ZIPReader.new()
	if zip.open(ruta) != OK:
		return ""
	var datos := zip.read_file(mayor.nombre)
	zip.close()
	var dir := Datos.u("temporal")
	DirAccess.make_dir_recursive_absolute(dir)
	# Mismo nombre base que el .zip, para que la partida guardada se llame igual.
	var destino := dir.path_join(ruta.get_file().get_basename() + "." + mayor.nombre.get_extension())
	var f := FileAccess.open(destino, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_buffer(datos)
	f.close()
	return destino


## Carpeta de estados guardados de un juego: <saves>/<sistema>/estados/<juego>/
static func dir_estados(sistema_id: String, juego: Dictionary) -> String:
	var dir := dir_guardado(sistema_id).path_join("estados").path_join(str(juego.ruta).get_file().get_basename())
	DirAccess.make_dir_recursive_absolute(dir)
	return dir


## Datos de una ranura («1»…«4» o «auto»): {existe, fecha, miniatura (Texture2D o null)}.
static func info_ranura(sistema_id: String, juego: Dictionary, ranura: String, con_miniatura := true) -> Dictionary:
	var base := dir_estados(sistema_id, juego).path_join("ranura_" + ranura)
	if not FileAccess.file_exists(base + ".state"):
		return {"existe": false, "fecha": "", "miniatura": null}
	var t := FileAccess.get_modified_time(base + ".state")
	var f := Time.get_datetime_dict_from_unix_time(t + int(Time.get_time_zone_from_system().bias) * 60)
	var tex: Texture2D = null
	if con_miniatura and FileAccess.file_exists(base + ".png"):
		var img := Image.load_from_file(base + ".png")
		if img:
			tex = ImageTexture.create_from_image(img)
	return {"existe": true, "fecha": "%02d/%02d %02d:%02d" % [f.day, f.month, f.hour, f.minute], "miniatura": tex}


## Carpeta raíz de capturas: rutas.capturas, <biblioteca>/capturas o user://capturas.
static func dir_capturas() -> String:
	var base := str(Config.obtener(["rutas", "capturas"], ""))
	if base == "" and str(Config.obtener(["rutas", "biblioteca"], "")) != "":
		base = str(Config.obtener(["rutas", "biblioteca"], "")).path_join("capturas")
	if base == "":
		base = Datos.u("capturas")
	return base.path_join(Perfiles.subcarpeta())


## Carpeta de capturas de un juego: con el nombre con el que está catalogado (no el del archivo).
## Si existía la carpeta antigua (nombre de la ROM), se renombra. Dentro va juego.json para saber de
## qué juego son (ruta y nombre), aunque el nombre cambie después.
static func dir_capturas_juego(sistema_id: String, juego: Dictionary) -> String:
	var base := dir_capturas().path_join(sistema_id)
	var con_nombre := AjustesJuego.con_nombre(sistema_id, juego)
	var nombre := nombre_carpeta(str(con_nombre.get("nombre", "")))
	var antigua := base.path_join(str(juego.get("ruta", "")).get_file().get_basename())
	if nombre == "":
		return antigua
	var nueva := base.path_join(nombre)
	if nueva != antigua and DirAccess.dir_exists_absolute(antigua) and not DirAccess.dir_exists_absolute(nueva):
		DirAccess.rename_absolute(antigua, nueva)
	return nueva


static func nombre_carpeta(n: String) -> String:
	for c in ["<", ">", ":", "\"", "/", "\\", "|", "?", "*"]:
		n = n.replace(c, " -" if c == ":" else "")
	return n.strip_edges().trim_suffix(".")


## Apunta en la carpeta de qué juego son las capturas.
static func marcar_carpeta(dir: String, sistema_id: String, juego: Dictionary) -> void:
	var f := dir.path_join("juego.json")
	if FileAccess.file_exists(f):
		return
	var fa := FileAccess.open(f, FileAccess.WRITE)
	if fa:
		fa.store_string(JSON.stringify({"sistema": sistema_id, "ruta": str(juego.get("ruta", "")), "archivo": str(juego.get("archivo", "")),
			"nombre": str(AjustesJuego.con_nombre(sistema_id, juego).get("nombre", ""))}))


## Guarda una captura de `img` para el juego y devuelve su ruta ("" si falla).
## Con solo_ruta, devuelve dónde iría (para el vídeo) sin guardar nada.
static func guardar_captura(sistema_id: String, juego: Dictionary, img: Image, solo_ruta := false) -> String:
	if img == null and not solo_ruta:
		return ""
	var dir := dir_capturas_juego(sistema_id, juego)
	DirAccess.make_dir_recursive_absolute(dir)
	marcar_carpeta(dir, sistema_id, juego)
	var ruta := dir.path_join(Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_") + ".png")
	if solo_ruta:
		return ruta
	return ruta if img.save_png(ruta) == OK else ""
