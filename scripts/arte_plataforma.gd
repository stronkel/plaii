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
const VERSION_ESTADO := 2            # 2: se guardan todas las alternativas de cada consola
const CLAVES_AUTOR := ["author", "creator", "artist", "uploader", "username", "user", "submitted_by", "pack", "style", "set", "collection"]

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
		if int(e.get("version", 1)) < VERSION_ESTADO and not e.is_empty():
			faltan.append(id)
		elif not tiene and ahora - float(e.get("fecha", 0)) > REINTENTAR_CADA:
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
				var e: Dictionary = estado.get(ids_p[i], {})
				var cands := {}
				for tipo in SLOTS:
					cands[tipo] = candidatos(res[i], SLOTS[tipo])
				e["candidatos"] = cands
				estado[ids_p[i]] = e
		# Elección coherente: el autor (o pack) que más consolas cubre, para que todo case.
		var autor := autor_comun(estado)
		for id in ids_p:
			var e: Dictionary = estado[id]
			for tipo in SLOTS:
				var lista: Array = e.get("candidatos", {}).get(tipo, [])
				if lista.is_empty():
					continue
				var idx := int(e.get("eleccion", {}).get(tipo, -2))
				if idx == -2:
					idx = 0
					for k in lista.size():
						if autor != "" and str(lista[k].get("autor", "")) == autor:
							idx = k
							break
				await _descargar(id, tipo, lista, idx)
				if not e.has("eleccion"):
					e["eleccion"] = {}
				e["eleccion"][tipo] = idx
	for id in faltan:
		var e: Dictionary = estado.get(id, {})
		e["fecha"] = ahora
		e["plataforma"] = plataformas.get(id, 0)
		e["version"] = VERSION_ESTADO
		estado[id] = e
	_guardar_estado(estado)
	Emblemas.olvidar()
	_pidiendo = false
	listo.emit()


func _descargar(id: String, tipo: String, lista: Array, idx: int) -> bool:
	if idx < 0 or idx >= lista.size():
		DirAccess.remove_absolute(ruta(tipo, id))
		return true
	var b := await medios._http(str(lista[idx].url), HTTPClient.METHOD_GET, PackedStringArray(), "")
	if not b.ok:
		return false
	var img := Image.new()
	if img.load_png_from_buffer(b.body) == OK or img.load_webp_from_buffer(b.body) == OK or img.load_jpg_from_buffer(b.body) == OK:
		DirAccess.make_dir_recursive_absolute(dir_cache())
		img.save_png(ruta(tipo, id))
		return true
	return false


## ¿Se eligió a mano una alternativa de iiDB (que entonces manda sobre el arte incluido)?
static func elegido_a_mano(id: String, tipo: String) -> bool:
	return bool(_estado().get(id, {}).get("a_mano", {}).get(tipo, false))


## Cuántas alternativas hay y cuál está puesta (−1 = el dibujo de Plaii / sin marco).
static func info(id: String, tipo: String) -> Dictionary:
	var e: Dictionary = _estado().get(id, {})
	var lista: Array = e.get("candidatos", {}).get(tipo, [])
	var idx := int(e.get("eleccion", {}).get(tipo, 0 if not lista.is_empty() else -1))
	return {"total": lista.size(), "indice": idx, "autor": str(lista[idx].get("autor", "")) if idx >= 0 and idx < lista.size() else ""}


## Pasa a la alternativa siguiente (o anterior) del icono o el marco de una consola. Tras la
## última viene «ninguno» (el dibujo propio de Plaii o sin marco).
func cambiar(id: String, tipo: String, paso: int) -> String:
	var estado := _estado()
	var e: Dictionary = estado.get(id, {})
	var lista: Array = e.get("candidatos", {}).get(tipo, [])
	var idx := int(e.get("eleccion", {}).get(tipo, 0 if not lista.is_empty() else -1))
	idx = wrapi(idx + 1 + paso, 0, lista.size() + 1) - 1   # −1 … total−1
	if idx >= 0:
		await medios._esperar_turno_iidb()
	if not await _descargar(id, tipo, lista, idx):
		return "No se pudo bajar esa imagen."
	if not e.has("eleccion"):
		e["eleccion"] = {}
	e["eleccion"][tipo] = idx
	if not e.has("a_mano"):
		e["a_mano"] = {}
	e["a_mano"][tipo] = true
	estado[id] = e
	_guardar_estado(estado)
	Emblemas.olvidar()
	listo.emit()
	if idx < 0:
		return "Sin %s de iiDB" % ("marco" if tipo == "marco" else "icono (dibujo de Plaii)")
	var aut := str(lista[idx].get("autor", ""))
	return "%s %d de %d%s" % ["Marco" if tipo == "marco" else "Icono", idx + 1, lista.size(), (" · de " + aut) if aut != "" else ""]


## Todas las alternativas bajo la clave `slot`: [{url, autor}].
static func candidatos(nodo: Variant, slot: String) -> Array:
	var res: Array = []
	_juntar(nodo, slot, res, false)
	var vistos := {}
	return res.filter(func(c):
		if vistos.has(c.url):
			return false
		vistos[c.url] = true
		return true)


static func _juntar(nodo: Variant, slot: String, res: Array, dentro: bool) -> void:
	if typeof(nodo) == TYPE_DICTIONARY:
		if dentro and nodo.has("url") and str(nodo.url).begins_with("http"):
			res.append({"url": str(nodo.url), "autor": _autor(nodo)})
		for k in nodo:
			_juntar(nodo[k], slot, res, dentro or str(k) == slot or str(nodo.get("slot", "")) == slot)
	elif typeof(nodo) == TYPE_ARRAY:
		for x in nodo:
			_juntar(x, slot, res, dentro)


static func _autor(n: Dictionary) -> String:
	for k in CLAVES_AUTOR:
		if n.has(k):
			var v = n[k]
			if typeof(v) == TYPE_DICTIONARY:
				for kk in ["name", "username", "display_name", "title"]:
					if v.has(kk):
						return str(v[kk])
			elif typeof(v) == TYPE_STRING and v != "":
				return v
	return ""


## El autor que aparece en más consolas (para elegir un juego de iconos que case).
static func autor_comun(estado: Dictionary) -> String:
	var cuenta := {}
	for id in estado:
		var vistos := {}
		for tipo in SLOTS:
			for c in estado[id].get("candidatos", {}).get(tipo, []):
				var a := str(c.get("autor", ""))
				if a != "" and not vistos.has(a):
					vistos[a] = true
					cuenta[a] = int(cuenta.get(a, 0)) + 1
	var mejor := ""
	for a in cuenta:
		if mejor == "" or cuenta[a] > cuenta[mejor]:
			mejor = a
	return mejor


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
