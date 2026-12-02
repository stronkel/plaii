class_name PaqueteArte
extends RefCounted
## Importa un paquete de iconos y marcos de consola (un .zip o una carpeta) con archivos como
## «Platform icon 692 (GameCube).png», «Platform border 4725 (GameCube).png» o
## «Platform hero 1195 (Valve Steam).jpg» (así se llaman al bajarlos de iiDB). Los pone en
## <biblioteca>/temas/sistemas/<id>.png (icono), temas/marcos/<id>.png (marco) y temas/heroes/<id>.*
## (fondo del selector de consolas), que mandan sobre todo lo demás. Todo el paquete se guarda además
## en temas/paquete/ para las consolas que Plaii aún no tiene.

## Nombre de plataforma (en minúsculas) → consolas de Plaii. Los primeros nombres de cada lista ganan.
const NOMBRES := {
	"game boy": ["gb"], "game boy color": ["gbc"], "game boy advance": ["gba"],
	"nintendo ds": ["nds"], "nintendo 3ds": ["3ds"], "nintendo entertainment system": ["nes"], "nes": ["nes"],
	"famicom": ["nes"], "super nintendo entertainment system": ["snes"], "super nintendo": ["snes"], "snes": ["snes"],
	"nintendo 64": ["n64"], "gamecube": ["gc"], "nintendo gamecube": ["gc"], "wii": ["wii"], "wii u": ["wiiu"],
	"nintendo switch": ["switch"], "master system": ["ms"], "sega master system": ["ms"], "game gear": ["gg"],
	"sega game gear": ["gg"], "sega mega drive": ["md"], "mega drive": ["md"], "sega genesis": ["md"], "genesis": ["md"],
	"sega saturn": ["saturn"], "saturn": ["saturn"], "dreamcast": ["dc"], "sega dreamcast": ["dc"],
	"pc engine": ["pce", "pcecd"], "turbografx-16": ["pce", "pcecd"], "pc engine cd": ["pcecd"], "turbografx-cd": ["pcecd"],
	"neo geo": ["neogeo"], "arcade": ["arcade"], "playstation": ["ps1"], "playstation 2": ["ps2"], "playstation 3": ["ps3"],
	"playstation 4": ["ps4"], "playstation 5": ["ps5"], "xbox": ["xbox"], "microsoft xbox": ["xbox"], "xbox 360": ["xbox360"],
	"xbox one": ["xboxone"], "xbox series x": ["xboxseries"], "xbox series": ["xboxseries"], "nintendo switch 2": ["switch2"], "switch 2": ["switch2"],
	"playstation portable": ["psp"], "psp": ["psp"], "pc": ["windows"], "windows": ["windows"], "valve steam": ["steam"],
	"steam": ["steam"], "epic games store": ["epic"], "gog": ["gog"], "gog.com": ["gog"]}
## Cuando dos nombres llevan a la misma consola, gana este (versión europea antes que la americana).
const PREFERIDOS := {"md": "sega mega drive"}
const TIPOS := {"icon": "sistemas", "border": "marcos", "hero": "heroes"}


static func dir_temas() -> String:
	var bib := str(Config.obtener(["rutas", "biblioteca"], ""))
	return bib.path_join("temas") if bib != "" and DirAccess.dir_exists_absolute(bib) else Datos.u("temas")


## «Platform border 4725 (GameCube).png» → {tipo: "border", id: 4725, plataforma: "gamecube"} o {}.
static func leer_nombre(archivo: String) -> Dictionary:
	var re := RegEx.create_from_string("(?i)^platform\\s+(icon|border|hero)\\s+(\\d+)\\s*\\((.+)\\)\\.(png|jpe?g|webp)$")
	var m := re.search(archivo.get_file())
	if m == null:
		return {}
	return {"tipo": m.get_string(1).to_lower(), "id": int(m.get_string(2)), "plataforma": m.get_string(3).strip_edges().to_lower(), "ext": m.get_string(4).to_lower()}


## Importa y devuelve {puestos: ["GameCube: icono, marco", …], faltan: [consolas de Plaii sin algo],
## dudas: ["Wii: 2 iconos (usado 56714)"], otras: [plataformas que Plaii aún no tiene]}.
static func importar(origen: String) -> Dictionary:
	var archivos := {}   # nombre → bytes
	if origen.get_extension().to_lower() == "zip":
		var z := ZIPReader.new()
		if z.open(origen) != OK:
			return {"error": "No se pudo abrir el zip."}
		for f in z.get_files():
			if not leer_nombre(f).is_empty():
				archivos[f.get_file()] = z.read_file(f)
		z.close()
	else:
		for f in DirAccess.get_files_at(origen):
			if not leer_nombre(f).is_empty():
				archivos[f] = FileAccess.get_file_as_bytes(origen.path_join(f))
	if archivos.is_empty():
		return {"error": "No hay archivos con nombres como «Platform icon 692 (GameCube).png»."}
	var base := dir_temas()
	for t in TIPOS.values():
		DirAccess.make_dir_recursive_absolute(base.path_join(t))
	DirAccess.make_dir_recursive_absolute(base.path_join("paquete"))
	# Elegir uno por consola y tipo.
	var elegido := {}    # "id|tipo" → {archivo, info}
	var candidatos := {} # "id|tipo" → [archivos]
	var otras := {}
	for f in archivos:
		var fa := FileAccess.open(base.path_join("paquete").path_join(f), FileAccess.WRITE)
		if fa:
			fa.store_buffer(archivos[f])
		var info := leer_nombre(f)
		var ids: Array = NOMBRES.get(info.plataforma, [])
		if ids.is_empty():
			otras[info.plataforma] = true
			continue
		for id in ids:
			var k := "%s|%s" % [id, info.tipo]
			if not candidatos.has(k):
				candidatos[k] = []
			candidatos[k].append(f)
			var actual: Dictionary = elegido.get(k, {})
			var gana := actual.is_empty()
			if not gana:
				var pref := str(PREFERIDOS.get(id, ""))
				var este_pref: bool = pref != "" and info.plataforma == pref
				var otro_pref: bool = pref != "" and actual.info.plataforma == pref
				# Prefiere el nombre preferido; si empatan, el de id más alto (el más reciente en iiDB).
				gana = (este_pref and not otro_pref) or (este_pref == otro_pref and info.id > int(actual.info.id))
			if gana:
				elegido[k] = {"archivo": f, "info": info}
	var puestos := {}
	for k in elegido:
		var id: String = k.get_slice("|", 0)
		var tipo: String = k.get_slice("|", 1)
		var e: Dictionary = elegido[k]
		var destino := base.path_join(TIPOS[tipo]).path_join(id + ("." + str(e.info.ext).replace("jpeg", "jpg") if tipo == "hero" else ".png"))
		var img := Image.new()
		var bytes: PackedByteArray = archivos[e.archivo]
		if tipo != "hero" and (img.load_png_from_buffer(bytes) == OK or img.load_webp_from_buffer(bytes) == OK or img.load_jpg_from_buffer(bytes) == OK):
			img.save_png(destino)
		else:
			var fd := FileAccess.open(destino, FileAccess.WRITE)
			if fd:
				fd.store_buffer(bytes)
		if not puestos.has(id):
			puestos[id] = []
		puestos[id].append({"icon": "icono", "border": "marco", "hero": "fondo"}[tipo])
	var res := {"puestos": [], "faltan": [], "dudas": [], "otras": otras.keys()}
	for id in Config.sistemas:
		var nombre := str(Config.sistemas[id].get("nombre", id))
		var tiene: Array = puestos.get(id, [])
		if not tiene.is_empty():
			res.puestos.append("%s: %s" % [nombre, ", ".join(tiene)])
		var sin: Array = []
		if not "icono" in tiene: sin.append("icono")
		if not "marco" in tiene: sin.append("marco")
		if not sin.is_empty():
			res.faltan.append("%s (%s)" % [nombre, " y ".join(sin)])
	for k in candidatos:
		if candidatos[k].size() > 1:
			var id: String = k.get_slice("|", 0)
			res.dudas.append("%s: %d %s, he usado «%s»" % [str(Config.sistemas.get(id, {}).get("nombre", id)), candidatos[k].size(),
				{"icon": "iconos", "border": "marcos", "hero": "fondos"}[k.get_slice("|", 1)], elegido[k].archivo])
	Emblemas.olvidar()
	return res
