class_name Streaming
extends RefCounted
## Entradas de streaming (Moonlight → PC, Chiaki-ng → PS5), lanzadas como si fueran un sistema.
## Definición compartida en config/streaming.json; datos del equipo en dispositivo.json → streaming.<id>.


## Ids de las entradas que tienen ejecutable configurado y existente en este dispositivo.
static func configuradas() -> Array:
	var ids: Array = []
	for id in Config.streaming.keys():
		var exe: String = str(Config.obtener(["streaming", id, "ejecutable"], ""))
		if exe != "" and FileAccess.file_exists(exe):
			ids.append(id)
	return ids


static func nombre(id: String) -> String:
	var def: Dictionary = Config.streaming.get(id, {})
	return "%s · %s" % [def.get("nombre", id), def.get("programa", "")]


## Devuelve { ok, pid, error, etiqueta } como Lanzador.lanzar.
static func lanzar(id: String) -> Dictionary:
	var def: Dictionary = Config.streaming.get(id, {})
	var datos: Dictionary = Config.obtener(["streaming", id], {})
	var etiqueta: String = def.get("programa", id)
	var exe: String = datos.get("ejecutable", "")
	if exe == "" or not FileAccess.file_exists(exe):
		return {"ok": false, "pid": -1, "etiqueta": etiqueta, "error": "%s no está configurado en este dispositivo (Ajustes)." % etiqueta}
	var args := PackedStringArray()
	for a in datos.get("args_previos", []):
		args.append(a)
	var campos: Dictionary = def.get("campos", {})
	for a in def.get("args", []):
		var valor: String = a
		for campo in campos.keys():
			var marca: String = "%" + campo.to_upper() + "%"
			if not valor.contains(marca):
				continue
			var v: String = str(datos.get(campo, def.get("por_defecto", {}).get(campo, ""))).strip_edges()
			if v == "":
				return {"ok": false, "pid": -1, "etiqueta": etiqueta,
					"error": "Falta «%s» de %s en Ajustes." % [campos[campo].etiqueta, etiqueta]}
			valor = valor.replace(marca, v)
		args.append(valor)
	var pid := OS.create_process(exe, args)
	if pid <= 0:
		return {"ok": false, "pid": -1, "etiqueta": etiqueta, "error": "No se pudo abrir %s (%s)." % [etiqueta, exe]}
	print("[streaming] %s %s" % [exe, " ".join(args)])
	return {"ok": true, "pid": pid, "error": "", "etiqueta": etiqueta}
