class_name ArtePlataforma
extends Node
## Marcos («platform border»: cuadrado transparente que va encima de la imagen del juego) e iconos de
## cada consola, de iiDB con la clave de cada usuario. Se piden una vez (2 peticiones para todas las
## consolas con juegos) y se guardan en <biblioteca>/temas/iidb/ (o user://temas/iidb).
## Los propios del usuario mandan: <biblioteca>/temas/marcos/<id>.png y temas/sistemas/<id>.png.

const SLOTS := {"marco": "platform_border", "icono": "platform_icon"}
## Las tiendas también tienen marco en iiDB (su documentación habla de «storefront»): por su nombre.
const TIENDAS := {"steam": "Steam", "epic": "Epic Games Store", "gog": "GOG", "windows": "PC"}
const REINTENTAR_CADA := 7 * 86400   # las consolas sin arte se vuelven a mirar a la semana

signal listo   # hay arte nuevo: repintar

var medios: Medios
var _pidiendo := false


static func dir_cache() -> String:
	var bib := str(Config.obtener(["rutas", "biblioteca"], ""))
	var d := bib.path_join("temas/iidb") if bib != "" and DirAccess.dir_exists_absolute(bib) else ProjectSettings.globalize_path("user://temas/iidb")
	return d


static func ruta(tipo: String, id: String) -> String:
	return dir_cache().path_join("%s_%s.png" % [tipo, id])


static func _estado() -> Dictionary:
	var f := dir_cache().path_join("estado.json")
	if not FileAccess.file_exists(f):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(f))
	return d if typeof(d) == TYPE_DICTIONARY else {}


static func _guardar_estado(e: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(dir_cache())
	var fa := FileAccess.open(dir_cache().path_join("estado.json"), FileAccess.WRITE)
	if fa:
		fa.store_string(JSON.stringify(e))


## Pide a iiDB el arte de las consolas que aún no lo tienen.
func actualizar(ids: Array) -> void:
	if _pidiendo or Config.clave("iidb") == "" or str(Config.obtener(["interfaz", "arte_iidb"], "si")) != "si":
		return
	var estado := _estado()
	var ahora := Time.get_unix_time_from_system()
	var faltan: Array = []
	for id in ids:
		var e: Dictionary = estado.get(id, {})
		var tiene := FileAccess.file_exists(ruta("marco", id)) or FileAccess.file_exists(ruta("icono", id))
		if not tiene and ahora - float(e.get("fecha", 0)) > REINTENTAR_CADA:
			faltan.append(id)
	if faltan.is_empty():
		return
	_pidiendo = true
	var cab := PackedStringArray(["X-API-Key: %s" % Config.clave("iidb"), "Accept: application/json", "Content-Type: application/json"])
	var base := Config.url_servicio("iidb", Medios.API_IIDB)
	# 1) Qué plataforma de iiDB es cada consola (por su id y su nombre).
	var lookups: Array = faltan.map(func(id): return {"console_id": id, "title": TIENDAS.get(id, str(Config.sistemas[id].get("nombre", id)))})
	await medios._esperar_turno_iidb()
	var r := await medios._http(base + "/resolve/platforms/batch", HTTPClient.METHOD_POST, cab, JSON.stringify({"lookups": lookups}))
	var plataformas := {}   # id → platform_id
	if r.ok:
		var d = JSON.parse_string(r.body.get_string_from_utf8())
		var res: Array = d.get("results", d.get("lookups", [])) if typeof(d) == TYPE_DICTIONARY else (d if typeof(d) == TYPE_ARRAY else [])
		for i in mini(res.size(), faltan.size()):
			var m = res[i].get("match", res[i]) if typeof(res[i]) == TYPE_DICTIONARY else {}
			if typeof(m) == TYPE_DICTIONARY and str(m.get("status", "")) == "matched":
				var pid = m.get("platform", {}).get("id")
				if pid != null:
					plataformas[faltan[i]] = int(pid)
	# 2) Su marco e icono recomendados.
	if not plataformas.is_empty():
		var ids_p: Array = plataformas.keys()
		var cuerpo := {"lookups": ids_p.map(func(id): return {"platform_id": plataformas[id], "slots": SLOTS.values()})}
		await medios._esperar_turno_iidb()
		var a := await medios._http(base + "/assets/batch", HTTPClient.METHOD_POST, cab, JSON.stringify(cuerpo))
		if a.ok:
			var d = JSON.parse_string(a.body.get_string_from_utf8())
			var res: Array = d.get("results", d.get("lookups", [])) if typeof(d) == TYPE_DICTIONARY else []
			for i in mini(res.size(), ids_p.size()):
				for tipo in SLOTS:
					var url := _buscar_url(res[i], SLOTS[tipo])
					if url != "":
						var b := await medios._http(url, HTTPClient.METHOD_GET, PackedStringArray(), "")
						if b.ok:
							var img := Image.new()
							if img.load_png_from_buffer(b.body) == OK or img.load_webp_from_buffer(b.body) == OK or img.load_jpg_from_buffer(b.body) == OK:
								DirAccess.make_dir_recursive_absolute(dir_cache())
								img.save_png(ruta(tipo, ids_p[i]))
	for id in faltan:
		estado[id] = {"fecha": ahora, "plataforma": plataformas.get(id, 0)}
	_guardar_estado(estado)
	Emblemas.olvidar()
	_pidiendo = false
	listo.emit()


## La primera url bajo la clave `slot` (la forma exacta de la respuesta puede variar).
static func _buscar_url(nodo: Variant, slot: String) -> String:
	if typeof(nodo) == TYPE_DICTIONARY:
		if nodo.has(slot):
			var v = nodo[slot]
			if typeof(v) == TYPE_ARRAY and not v.is_empty() and typeof(v[0]) == TYPE_DICTIONARY:
				return str(v[0].get("url", ""))
			if typeof(v) == TYPE_DICTIONARY:
				return str(v.get("url", ""))
		for k in nodo:
			var u := _buscar_url(nodo[k], slot)
			if u != "":
				return u
	elif typeof(nodo) == TYPE_ARRAY:
		for x in nodo:
			var u := _buscar_url(x, slot)
			if u != "":
				return u
	return ""
