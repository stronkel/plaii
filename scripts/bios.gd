class_name Bios
## BIOS de las consolas que la necesitan: qué falta, reconocer un archivo, buscarlas en este equipo
## (Descargas, Escritorio, carpetas de PCSX2, RetroArch, DuckStation, EmuDeck…) y ponerlas en su
## carpeta (<biblioteca>/bios/<sistema>). Plaii no descarga BIOS: son las de tus consolas.

## Lo que se reconoce por nombre. «obligatoria»: sin ella el núcleo integrado no arranca.
const CONOCIDAS := {
	"ps1": {"nombre": "PlayStation", "obligatoria": false,
		"archivos": ["scph5501.bin", "scph5500.bin", "scph5502.bin", "scph1001.bin", "scph7001.bin",
			"scph7502.bin", "scph101.bin", "ps1_rom.bin"]},
	"ps2": {"nombre": "PlayStation 2", "obligatoria": true, "archivos": []},   # por contenido (ROMVER)
	"saturn": {"nombre": "Saturn", "obligatoria": true, "archivos": ["sega_101.bin", "mpr-17933.bin", "saturn_bios.bin"]},
	"pcecd": {"nombre": "PC Engine CD", "obligatoria": true, "archivos": ["syscard3.pce", "syscard2.pce", "syscard1.pce"]},
	"dc": {"nombre": "Dreamcast", "obligatoria": false, "archivos": ["dc_boot.bin", "dc_flash.bin"]},
	"nds": {"nombre": "Nintendo DS", "obligatoria": false, "archivos": ["bios7.bin", "bios9.bin", "firmware.bin"]},
	"gba": {"nombre": "Game Boy Advance", "obligatoria": false, "archivos": ["gba_bios.bin"]},
	"neogeo": {"nombre": "Neo Geo", "obligatoria": true, "archivos": ["neogeo.zip"]},
}
const TAM_PS2 := 4194304


static func sistemas() -> Array:
	return CONOCIDAS.keys()


## {estado: "bien"|"falta"|"opcional", archivos: [los que hay]}
static func estado(id: String) -> Dictionary:
	var dir := Integrado.dir_bios(id)
	var hay: Array = []
	for f in DirAccess.get_files_at(dir):
		if es_bios_de(dir.path_join(f)) == id:
			hay.append(f)
	if id == "ps2" and DirAccess.dir_exists_absolute(dir.path_join("pcsx2/bios")):
		for f in DirAccess.get_files_at(dir.path_join("pcsx2/bios")):
			if not f in hay and es_bios_de(dir.path_join("pcsx2/bios").path_join(f)) == "ps2":
				hay.append(f)
	var oblig: bool = CONOCIDAS.get(id, {}).get("obligatoria", false)
	return {"estado": "bien" if not hay.is_empty() else ("falta" if oblig else "opcional"), "archivos": hay}


## Sistema al que pertenece el archivo como BIOS, o "".
static func es_bios_de(ruta: String) -> String:
	var n := ruta.get_file().to_lower()
	for id in CONOCIDAS:
		if n in CONOCIDAS[id].archivos:
			return id
	if n.get_extension() == "bin" and FileAccess.file_exists(ruta):
		var f := FileAccess.open(ruta, FileAccess.READ)
		if f and f.get_length() == TAM_PS2:
			var datos := f.get_buffer(TAM_PS2)
			if _contiene(datos, "ROMVER".to_ascii_buffer()):
				return "ps2"
	return ""


static func _contiene(datos: PackedByteArray, que: PackedByteArray) -> bool:
	# Búsqueda simple por el primer byte (los 4 MB se recorren en milisegundos).
	var i := datos.find(que[0])
	while i >= 0 and i + que.size() <= datos.size():
		if datos.slice(i, i + que.size()) == que:
			return true
		i = datos.find(que[0], i + 1)
	return false


## Carpetas donde suele haber BIOS en este equipo.
static func carpetas_habituales() -> Array:
	var casa := OS.get_environment("USERPROFILE") if OS.get_name() == "Windows" else OS.get_environment("HOME")
	var r: Array = []
	for d in [OS.SYSTEM_DIR_DOWNLOADS, OS.SYSTEM_DIR_DESKTOP, OS.SYSTEM_DIR_DOCUMENTS]:
		var p := OS.get_system_dir(d)
		if p != "":
			r.append(p)
	if casa != "":
		for rel in ["Downloads", "Descargas", "Desktop", "Escritorio", "Documents", "Documentos", "bios", "BIOS",
				"Emulation/bios", "retrodeck/bios", ".config/retroarch/system",
				".var/app/org.libretro.RetroArch/config/retroarch/system", ".local/share/duckstation/bios",
				".var/app/org.duckstation.DuckStation/config/duckstation/bios", "Documents/DuckStation/bios"]:
			r.append(casa.path_join(rel))
	if OS.get_name() == "Windows":
		r.append(OS.get_environment("APPDATA").path_join("RetroArch/system"))
		r.append("C:/RetroArch-Win64/system")
		r.append("C:/RetroArch/system")
	r += Nucleos3D.carpetas_bios_pcsx2()
	for clave in ["bandeja", "biblioteca", "bios"]:
		var b := str(Config.obtener(["rutas", clave], ""))
		if b != "":
			r.append(b)
	var vistas := {}
	var res: Array = []
	for d in r:
		var limpia := str(d).replace("\\", "/").simplify_path()
		if limpia != "" and not vistas.has(limpia) and DirAccess.dir_exists_absolute(limpia):
			vistas[limpia] = true
			res.append(limpia)
	return res


## Busca BIOS en las carpetas habituales (y una subcarpeta más). [{ruta, sistema}]
## Las que ya están en su sitio no se cuentan.
static func buscar(carpetas: Array = []) -> Array:
	if carpetas.is_empty():
		carpetas = carpetas_habituales()
	var base_bios := str(Config.obtener(["rutas", "bios"], "")).replace("\\", "/")
	var res: Array = []
	var vistos := {}
	var revisados := 0
	for c in carpetas:
		for ruta in _archivos(c, 2):
			revisados += 1
			if revisados > 20000:
				return res
			var r := str(ruta).replace("\\", "/")
			if base_bios != "" and r.begins_with(base_bios + "/"):
				continue
			var id := es_bios_de(r)
			if id == "":
				continue
			var clave := id + "/" + r.get_file().to_lower()
			if vistos.has(clave):
				continue
			vistos[clave] = true
			if FileAccess.file_exists(Integrado.dir_bios(id).path_join(r.get_file())):
				continue
			res.append({"ruta": r, "sistema": id})
	return res


static func _archivos(dir: String, niveles: int) -> Array:
	var r: Array = []
	for f in DirAccess.get_files_at(dir):
		var ext := f.get_extension().to_lower()
		if ext in ["bin", "pce", "zip", "rom"]:
			r.append(dir.path_join(f))
	if niveles > 1:
		for d in DirAccess.get_directories_at(dir):
			if d.begins_with(".") or d in ["node_modules", "roms", "media", "saves", "capturas"]:
				continue
			r += _archivos(dir.path_join(d), niveles - 1)
	return r


## Copia la BIOS a su carpeta. Devuelve "" o el error.
static func instalar(ruta: String, id: String = "") -> String:
	if id == "":
		id = es_bios_de(ruta)
	if id == "":
		return "«%s» no parece una BIOS que Plaii conozca." % ruta.get_file()
	var destino := Integrado.dir_bios(id).path_join(ruta.get_file())
	if FileAccess.file_exists(destino):
		return ""
	var err := DirAccess.copy_absolute(ruta, destino)
	return "" if err == OK else "No se pudo copiar %s: %s" % [ruta.get_file(), error_string(err)]
