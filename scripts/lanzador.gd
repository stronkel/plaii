class_name Lanzador
extends RefCounted
## Elige el comando adecuado para un sistema en este dispositivo y lanza el emulador.


## Devuelve el primer comando del sistema cuyo emulador está configurado y existe.
## Respeta «preferido» de dispositivo.json si está definido.
static func elegir_comando(sistema_id: String) -> Dictionary:
	var sistema: Dictionary = Config.sistemas.get(sistema_id, {})
	var emus: Dictionary = Config.dispositivo.get("emuladores", {})
	var preferido: String = Config.dispositivo.get("preferido", {}).get(sistema_id, "")
	var comandos: Array = sistema.get("comandos", []).duplicate()
	if preferido != "":
		comandos.sort_custom(func(a, b): return a.emulador == preferido and b.emulador != preferido)
	for cmd in comandos:
		var emu: Dictionary = emus.get(cmd.emulador, {})
		if emu.has("ejecutable") and FileAccess.file_exists(emu.ejecutable):
			return cmd
	return {}


## Devuelve { ok: bool, pid: int, error: String, etiqueta: String }
static func lanzar(sistema_id: String, juego: Dictionary) -> Dictionary:
	var cmd := elegir_comando(sistema_id)
	if cmd.is_empty():
		var nombre: String = Config.sistemas.get(sistema_id, {}).get("nombre", sistema_id)
		return {"ok": false, "pid": -1, "etiqueta": "",
			"error": "No hay ningún emulador de %s configurado en este dispositivo." % nombre}

	var emu: Dictionary = Config.dispositivo.emuladores[cmd.emulador]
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
	var rom: String = juego.ruta
	if Config.es_windows:
		rom = rom.replace("/", "\\")
	var resultado := arg.replace("%ROM%", rom)
	if cmd.has("core"):
		var ext := "dll" if Config.es_windows else "so"
		var core: String = emu.get("dir_cores", "").path_join("%s_libretro.%s" % [cmd.core, ext])
		resultado = resultado.replace("%CORE%", core)
	return resultado
