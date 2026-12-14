class_name OpcionesEmulador
## Opciones de cada emulador integrado, para Ajustes → Emuladores y la pausa del juego:
## agrupadas en pestañas (Sistema, Vídeo, Audio, Controles, Rendimiento), con nombre y explicación
## en español (config/opciones_emuladores.json, textos propios) y lo guardado para toda la consola
## (Config «nucleos») o solo para un juego (Config «nucleos_juego»).

const PESTANAS := ["Sistema", "Vídeo", "Audio", "Controles", "Rendimiento"]
const DE_CATEGORIA := {
	"system": "Sistema", "cd": "Sistema", "media": "Sistema", "storage": "Sistema",
	"video": "Vídeo", "gpu_neon": "Vídeo", "gpu": "Vídeo", "display": "Vídeo", "screen": "Vídeo", "graphics": "Vídeo",
	"audio": "Audio", "channel_volume": "Audio", "sound": "Audio",
	"input": "Controles", "lightgun": "Controles", "controls": "Controles",
	"performance": "Rendimiento", "hacks": "Rendimiento", "compat_hack": "Rendimiento", "speed_hack": "Rendimiento", "timing": "Rendimiento",
}
const PALABRAS := [
	["Vídeo", ["video", "render", "resolution", "aspect", "palette", "filter", "scale", "color", "colour", "overscan", "crop", "layer", "transp", "screen", "display", "blend", "mode7", "ntsc", "border", "dither", "gfx", "texture", "shader"]],
	["Audio", ["audio", "sound", "snd", "volume", "apu", "reverb", "interpolation", "fm", "psg", "msu", "spu", "cdda", "adpcm"]],
	["Controles", ["input", "joypad", "pad", "analog", "button", "turbo", "mouse", "gun", "scope", "justifier", "rifle", "zapper", "multitap", "rumble", "vibration", "crosshair", "directions"]],
	["Rendimiento", ["frameskip", "overclock", "speed", "thread", "cycles", "hack", "optimization", "idle", "drc", "dynarec", "jit", "cache", "unsafe"]],
]

static var _textos: Dictionary = {}


static func textos() -> Dictionary:
	if _textos.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://config/opciones_emuladores.json"))
		_textos = d if typeof(d) == TYPE_DICTIONARY else {"opciones": {}, "valores": {}, "patrones": [], "ocultas": []}
	return _textos


static func pestana(o: Dictionary) -> String:
	var cat := str(o.get("categoria", ""))
	var c := str(o.clave).to_lower()
	if cat == "advanced_av":   # snes9x mezcla capas (vídeo) y canales (audio)
		return "Audio" if "snd" in c else "Vídeo"
	if DE_CATEGORIA.has(cat):
		return DE_CATEGORIA[cat]
	var n := (c + " " + str(o.get("nombre", "")).to_lower())
	for p in PALABRAS:
		for w in p[1]:
			if w in n:
				return p[0]
	return "Sistema"


static func oculta(o: Dictionary) -> bool:
	for t in textos().get("ocultas", []):
		if str(t) in str(o.clave):
			return true
	return false


static func nombre(o: Dictionary) -> String:
	var t: Array = textos().opciones.get(str(o.clave), [])
	if not t.is_empty() and str(t[0]) != "":
		return str(t[0])
	for p in textos().get("patrones", []):
		var r := RegEx.create_from_string(str(p[0]))
		var m := r.search(str(o.clave))
		if m:
			return str(p[1]).replace("{1}", m.get_string(1).to_upper() if m.get_string(1).length() <= 4 else m.get_string(1))
	var n := str(o.get("nombre", o.clave))
	return n.replace("(Restart Required)", "").replace("(Requires Restart)", "").replace("(Restart)", "").replace("(Reload Core)", "").strip_edges()


static func reinicia(o: Dictionary) -> bool:
	var n := str(o.get("nombre", ""))
	return "Restart" in n or "Reload" in n


## Explicación en español si la hay; si no, la del emulador (en inglés).
static func explicacion(o: Dictionary) -> String:
	var t: Array = textos().opciones.get(str(o.clave), [])
	var e := str(t[1]) if t.size() > 1 else ""
	if e == "":
		e = str(o.get("info", ""))
		if e != "":
			e += "  (texto del emulador)"
	if reinicia(o) and not "reiniciar" in e:
		e += ("  " if e != "" else "") + "Se aplica al reiniciar el juego."
	return e


static func etiqueta_valor(o: Dictionary, v: String) -> String:
	var vals: Array = Array(o.get("valores", []))
	var etqs: Array = Array(o.get("etiquetas", []))
	var i := vals.find(v)
	var e: String = str(etqs[i]) if i >= 0 and i < etqs.size() else v
	return str(textos().valores.get(e, textos().valores.get(v, e)))


## Clave de un juego para sus opciones propias.
static func clave_juego(sistema_id: String, juego: Dictionary) -> String:
	return "%s/%s" % [sistema_id, str(juego.get("ruta", "")).get_file()]


## Valores guardados para arrancar: los de la consola y, encima, los de ese juego.
static func guardadas(sistema_id: String, juego: Dictionary = {}) -> Dictionary:
	var res := {}
	var de_consola = Config.obtener(["nucleos", Integrado.nombre_nucleo(sistema_id)], {})
	if typeof(de_consola) == TYPE_DICTIONARY:
		res.merge(de_consola, true)
	if not juego.is_empty():
		var del_juego = Config.obtener(["nucleos_juego", clave_juego(sistema_id, juego)], {})
		if typeof(del_juego) == TYPE_DICTIONARY:
			res.merge(del_juego, true)
	return res


static func poner(sistema_id: String, clave: String, valor: String, juego: Dictionary = {}) -> void:
	if juego.is_empty():
		Config.poner(["nucleos", Integrado.nombre_nucleo(sistema_id), clave], valor)
	else:
		Config.poner(["nucleos_juego", clave_juego(sistema_id, juego), clave], valor)
	Config.guardar()


## Quita lo propio de un juego (vuelve a lo de la consola) o lo de la consola (vuelve a lo del emulador).
static func restablecer(sistema_id: String, clave: String, juego: Dictionary = {}) -> void:
	var ruta: Array = ["nucleos_juego", clave_juego(sistema_id, juego)] if not juego.is_empty() else ["nucleos", Integrado.nombre_nucleo(sistema_id)]
	var d = Config.obtener(ruta, {})
	if typeof(d) == TYPE_DICTIONARY and d.has(clave):
		d.erase(clave)
		Config.poner(ruta, d)
		Config.guardar()


static func _cache(nucleo: String) -> String:
	return Datos.u("opciones_nucleos/%s.json" % nucleo)


## Al cargar un juego, el núcleo ya dio sus opciones: se guardan para enseñarlas en Ajustes.
static func recordar(nucleo: String, opciones: Array) -> void:
	if nucleo == "" or opciones.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(_cache(nucleo).get_base_dir())
	var f := FileAccess.open(_cache(nucleo), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"opciones": opciones}))


## Opciones del emulador de una consola, sin abrir un juego: de lo guardado o preguntando al núcleo
## (cargarlo sin juego; los 3D no, que pueden necesitar su contexto gráfico: esos al jugar una vez).
## Devuelve [] si no hay emulador integrado instalado.
static func catalogo(sistema_id: String) -> Array:
	var nucleo := Integrado.nombre_nucleo(sistema_id)
	var ruta := Integrado.ruta_nucleo(sistema_id)
	if nucleo == "" or ruta == "":
		return []
	var cache := _cache(nucleo)
	if FileAccess.file_exists(cache) and FileAccess.get_modified_time(cache) >= FileAccess.get_modified_time(ruta):
		var d = JSON.parse_string(FileAccess.get_file_as_string(cache))
		if typeof(d) == TYPE_DICTIONARY and d.has("opciones"):
			return d.opciones
	if Nucleos3D.NUCLEOS.has(sistema_id) or not ClassDB.class_exists("NucleoLibretro"):
		return []
	var n = ClassDB.instantiate("NucleoLibretro")
	var ops: Array = []
	if n.cargar_nucleo(ruta):
		ops = n.opciones()
	n.descargar()
	recordar(nucleo, ops)
	return ops


## Las opciones de una pestaña, con su valor actual (del juego si se da, si no de la consola).
static func de_pestana(ops: Array, cual: String, sistema_id: String, juego: Dictionary = {}) -> Array:
	var vals := guardadas(sistema_id, juego)
	var res: Array = []
	for o in ops:
		if oculta(o) or pestana(o) != cual:
			continue
		var c: Dictionary = o.duplicate()
		c["actual"] = str(vals.get(o.clave, o.get("por_defecto", "")))
		res.append(c)
	return res
