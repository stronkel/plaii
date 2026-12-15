class_name Lanzador
extends RefCounted
## Elige el comando adecuado para un sistema en este dispositivo y lanza el emulador.


static var _conocidos: Dictionary = {}


## Emulador listo para lanzar: el configurado en Ajustes o, si no hay, el que se encuentre instalado
## en los sitios habituales (config/emuladores.json). {} si no hay ninguno.
static func emulador(id: String) -> Dictionary:
	var emu: Dictionary = Config.dispositivo.get("emuladores", {}).get(id, {})
	if emu.has("ejecutable") and FileAccess.file_exists(emu.ejecutable):
		return emu
	return detectar(id)


static func conocidos() -> Dictionary:
	if _conocidos.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://config/emuladores.json"))
		_conocidos = d if typeof(d) == TYPE_DICTIONARY else {"_": {}}
	return _conocidos


static func _expandir(ruta: String) -> String:
	if ruta.begins_with("~"):
		ruta = OS.get_environment("HOME") + ruta.substr(1)
	var re := RegEx.create_from_string("%([A-Za-z_]+)%")
	for m in re.search_all(ruta):
		ruta = ruta.replace(m.get_string(), OS.get_environment(m.get_string(1)).replace("\\", "/"))
	return ruta


## Clave de config/emuladores.json para este sistema: windows, macos o linux.
static func plataforma() -> String:
	if Config.es_windows:
		return "windows"
	return "macos" if OS.get_name() == "macOS" else "linux"


static func _flatpak_instalado(app_id: String) -> bool:
	for base in ["/var/lib/flatpak/app/", _expandir("~/.local/share/flatpak/app/")]:
		if DirAccess.dir_exists_absolute(base + app_id):
			return true
	return false


## Busca el emulador en los sitios habituales: {ejecutable, args_previos, flatpak?, detectado: true}.
static func detectar(id: String) -> Dictionary:
	var def: Dictionary = conocidos().get(id, {})
	for cand in def.get(plataforma(), []):
		if typeof(cand) == TYPE_DICTIONARY and cand.has("flatpak"):
			if _flatpak_instalado(cand.flatpak):
				for fp in ["/usr/bin/flatpak", "/bin/flatpak"]:
					if FileAccess.file_exists(fp):
						return {"ejecutable": fp, "args_previos": ["run", cand.flatpak], "flatpak": cand.flatpak, "detectado": true}
		elif typeof(cand) == TYPE_STRING:
			var r := _expandir(cand)
			if FileAccess.file_exists(r):
				return {"ejecutable": r, "detectado": true}
	return {}


## Copia las BIOS de <biblioteca>/bios/<sistema> a la carpeta del emulador (sin sobrescribir).
static func copiar_bios(id: String, emu: Dictionary) -> void:
	var def: Dictionary = conocidos().get(id, {})
	if not def.has("dir_bios") or not def.has("bios_de"):
		return
	var origen := str(Config.obtener(["rutas", "bios"], "")).path_join(def.bios_de)
	if not DirAccess.dir_exists_absolute(origen) or DirAccess.get_files_at(origen).is_empty():
		return
	var clave := "flatpak" if emu.has("flatpak") else plataforma()
	var destino := _expandir(str(def.dir_bios.get(clave, "")))
	if destino == "":
		return
	DirAccess.make_dir_recursive_absolute(destino)
	for f in DirAccess.get_files_at(origen):
		if not FileAccess.file_exists(destino.path_join(f)):
			DirAccess.copy_absolute(origen.path_join(f), destino.path_join(f))


## Devuelve el primer comando del sistema cuyo emulador está configurado (o instalado) y existe.
## Respeta «preferido» de dispositivo.json si está definido.
static func elegir_comando(sistema_id: String) -> Dictionary:
	var sistema: Dictionary = Config.sistemas.get(sistema_id, {})
	var emus: Dictionary = Config.dispositivo.get("emuladores", {})
	var preferido: String = Config.dispositivo.get("preferido", {}).get(sistema_id, "")
	var comandos: Array = sistema.get("comandos", []).duplicate()
	if preferido != "":
		comandos.sort_custom(func(a, b): return a.emulador == preferido and b.emulador != preferido)
	for cmd in comandos:
		if not emulador(cmd.emulador).is_empty():
			return cmd
	return {}


## Devuelve { ok: bool, pid: int, error: String, etiqueta: String }
static func lanzar(sistema_id: String, juego: Dictionary) -> Dictionary:
	var cmd := elegir_comando(sistema_id)
	if cmd.is_empty():
		var nombre: String = Config.sistemas.get(sistema_id, {}).get("nombre", sistema_id)
		var falta: String = Config.sistemas.get(sistema_id, {}).get("comandos", [{}])[0].get("etiqueta", "un emulador")
		return {"ok": false, "pid": -1, "etiqueta": "",
			"error": "Para %s hace falta %s: instálalo (en la Deck, desde Discover) o indica dónde está en Ajustes." % [nombre, falta]}

	var emu: Dictionary = emulador(cmd.emulador)
	copiar_bios(cmd.emulador, emu)
	var args := PackedStringArray()
	for a in emu.get("args_previos", []):
		args.append(a)
	for a in cmd.get("args", []):
		args.append(_sustituir(a, cmd, emu, juego))

	var pid := OS.create_process(emu.ejecutable, args)
	if pid <= 0:
		return {"ok": false, "pid": -1, "etiqueta": cmd.etiqueta,
			"error": "No se pudo abrir %s (%s)." % [cmd.etiqueta, emu.ejecutable]}
	print("[lanzador] %s %s" % [emu.ejecutable, " ".join(args)])
	return {"ok": true, "pid": pid, "error": "", "etiqueta": cmd.etiqueta}


static func _sustituir(arg: String, cmd: Dictionary, emu: Dictionary, juego: Dictionary) -> String:
	var rom: String = juego.get("ruta_local", juego.ruta)
	if Config.es_windows:
		rom = rom.replace("/", "\\")
	var resultado := arg.replace("%ROM%", rom)
	if cmd.has("core"):
		var ext := "dll" if Config.es_windows else "so"
		var core: String = emu.get("dir_cores", "").path_join("%s_libretro.%s" % [cmd.core, ext])
		resultado = resultado.replace("%CORE%", core)
	return resultado
