class_name Medios
extends Node
## Carátulas, por orden: carpeta de medios (NAS o local) → iiDB (identifica el juego por hash)
## → SteamGridDB (por nombre). Lo descargado se guarda en /media/<sistema>/<juego>/cover.<ext>.
## Las imágenes se decodifican en hilos de trabajo para no congelar la interfaz.

signal caratula_lista(clave: String, textura: Texture2D)
signal aviso(texto: String)

const API_IIDB := "https://iidb-api.iisu.network/api/v1"
const API_STEAMGRIDDB := "https://www.steamgriddb.com/api/v2"
const EXTENSIONES := ["png", "jpg", "webp"]
const TAM_TEXTURA := Vector2i(200, 300)
const MAX_DESCARGAS := 2
const ARCHIVO_SIN_CARATULA := "user://sin_caratula.json"
const DIR_LOCAL := "user://medios"
const INTERVALO_IIDB_MS := 1100  # la cuenta normal de iiDB admite 1 petición por segundo
const PAUSA_LIMITE_S := 3.0       # espera tras un 429 antes de reintentar

var _texturas: Dictionary = {}      # clave -> Texture2D
var _pedidas: Dictionary = {}       # clave -> true (en curso o hecha)
var _tareas: Dictionary = {}        # clave -> id de WorkerThreadPool
var _cola: Array = []               # [{clave, sistema_id, juego}]
var _descargando := 0
var _sin_caratula: Dictionary = {}  # clave -> true (SteamGridDB no la tiene)
var _avisos_dados: Dictionary = {}
var _proximo_iidb_ms := 0


func _ready() -> void:
	if FileAccess.file_exists(ARCHIVO_SIN_CARATULA):
		var d = JSON.parse_string(FileAccess.get_file_as_string(ARCHIVO_SIN_CARATULA))
		if typeof(d) == TYPE_DICTIONARY:
			_sin_caratula = d


## Textura ya cargada en memoria, o null.
func textura(clave: String) -> Texture2D:
	return _texturas.get(clave)


static func clave_de(sistema_id: String, juego: Dictionary) -> String:
	return sistema_id + "/" + juego.archivo


func pedir(sistema_id: String, juego: Dictionary) -> void:
	var clave := clave_de(sistema_id, juego)
	if _texturas.has(clave):
		caratula_lista.emit.call_deferred(clave, _texturas[clave])
		return
	if _pedidas.has(clave):
		return
	var local := _buscar_local(sistema_id, juego)
	if local != "":
		_pedidas[clave] = true
		_cargar(clave, local)
	elif _api_disponible() and not _sin_caratula.has(clave):
		# Sin clave de API no se marca como pedida: así se reintenta cuando se configure.
		_pedidas[clave] = true
		_cola.append({"clave": clave, "sistema_id": sistema_id, "juego": juego})
		_siguiente_descarga()


## Vuelve a buscar las carátulas que antes no se encontraron (p. ej. tras poner una clave nueva).
func olvidar_sin_caratula() -> void:
	for clave in _sin_caratula.keys():
		_pedidas.erase(clave)
	_sin_caratula.clear()
	_guardar_sin_caratula()


func _api_disponible() -> bool:
	return Config.clave("iidb") != "" or Config.clave("steamgriddb") != ""


# ---------- Disco ----------

func _carpetas_juego(sistema_id: String, juego: Dictionary) -> Array[String]:
	var nombre: String = juego.archivo.get_basename()
	var carpetas: Array[String] = []
	var nas := Config.dir_medios()
	if nas != "":
		carpetas.append(nas.path_join(sistema_id).path_join(nombre))
	carpetas.append(DIR_LOCAL.path_join(sistema_id).path_join(nombre))
	return carpetas


func _buscar_local(sistema_id: String, juego: Dictionary) -> String:
	for carpeta in _carpetas_juego(sistema_id, juego):
		for ext in EXTENSIONES:
			var ruta := carpeta.path_join("cover." + ext)
			if FileAccess.file_exists(ruta):
				return ruta
	return ""


func _guardar(sistema_id: String, juego: Dictionary, ext: String, datos: PackedByteArray) -> String:
	# Intenta guardar en el NAS (compartido entre dispositivos); si no se puede, en local.
	for carpeta in _carpetas_juego(sistema_id, juego):
		DirAccess.make_dir_recursive_absolute(carpeta)
		var ruta := carpeta.path_join("cover." + ext)
		var f := FileAccess.open(ruta, FileAccess.WRITE)
		if f:
			f.store_buffer(datos)
			f.close()
			return ruta
	return ""


func _cargar(clave: String, ruta: String) -> void:
	_tareas[clave] = WorkerThreadPool.add_task(_cargar_en_hilo.bind(clave, ruta))


func _cargar_en_hilo(clave: String, ruta: String) -> void:
	var img := Image.load_from_file(ruta)
	if img != null and not img.is_empty():
		img.resize(TAM_TEXTURA.x, TAM_TEXTURA.y, Image.INTERPOLATE_BILINEAR)
	_imagen_cargada.call_deferred(clave, img)


func _imagen_cargada(clave: String, img: Image) -> void:
	if _tareas.has(clave):
		WorkerThreadPool.wait_for_task_completion(_tareas[clave])
		_tareas.erase(clave)
	if img == null or img.is_empty():
		return
	var tex := ImageTexture.create_from_image(img)
	_texturas[clave] = tex
	caratula_lista.emit(clave, tex)


# ---------- Descargas: iiDB (por hash) → SteamGridDB (por nombre) ----------

func _siguiente_descarga() -> void:
	while _descargando < MAX_DESCARGAS and not _cola.is_empty():
		_descargando += 1
		_descargar(_cola.pop_front())


func _descargar(t: Dictionary) -> void:
	var hubo_error := false
	var url := ""
	var ext_preferida := ""
	if Config.clave("iidb") != "":
		var r := await _buscar_en_iidb(t.juego)
		if r.estado == "limite":
			# iiDB pide ir más despacio: se devuelve a la cola y se reintenta tras una pausa.
			await get_tree().create_timer(PAUSA_LIMITE_S).timeout
			_cola.push_front(t)
			_descargando -= 1
			_siguiente_descarga()
			return
		hubo_error = r.estado == "error"
		url = r.url
		ext_preferida = r.ext
	if url == "" and Config.clave("steamgriddb") != "":
		var r := await _buscar_en_steamgriddb(t.juego.nombre)
		hubo_error = hubo_error or r.estado == "error"
		url = r.url
	var guardada := false
	if url != "":
		var d := await _http(url, HTTPClient.METHOD_GET, PackedStringArray(), "")
		if d.ok:
			var ruta := _guardar(t.sistema_id, t.juego, _extension(url, ext_preferida), d.body)
			if ruta != "":
				guardada = true
				_cargar(t.clave, ruta)
	if guardada:
		pass
	elif url == "" and not hubo_error:
		_sin_caratula[t.clave] = true  # ninguna fuente la tiene: no volver a buscar
		_guardar_sin_caratula()
	else:
		_pedidas.erase(t.clave)  # error de red: se reintentará la próxima vez
	_descargando -= 1
	_siguiente_descarga()


func _extension(url: String, preferida: String) -> String:
	var ext := preferida if preferida != "" else url.get_file().get_extension().to_lower()
	ext = ext.trim_prefix("image/")
	if ext == "jpeg":
		ext = "jpg"
	return ext if ext in EXTENSIONES else "png"


## Devuelve { estado: "ok" | "no_encontrado" | "limite" | "error", url, ext }
func _buscar_en_iidb(juego: Dictionary) -> Dictionary:
	var cuerpo := {
		"title": juego.nombre,
		"artwork": "recommended",
		"slots": ["boxart"],
	}
	var identidad := await _calcular_identidad(juego.ruta)
	if not identidad.is_empty():
		cuerpo["identity"] = identidad
	var region := Config.region_preferida()
	if region != "":
		cuerpo["preferred_region"] = region
	var cab := PackedStringArray([
		"X-API-Key: %s" % Config.clave("iidb"),
		"Accept: application/json",
		"Content-Type: application/json",
	])
	await _esperar_turno_iidb()
	var r := await _http(Config.url_servicio("iidb", API_IIDB) + "/resolve", HTTPClient.METHOD_POST, cab, JSON.stringify(cuerpo))
	_avisar_si_clave_invalida(r.code, "iiDB")
	if r.code == 429:
		return {"estado": "limite", "url": "", "ext": ""}
	if not r.ok:
		return {"estado": "no_encontrado" if r.code == 404 else "error", "url": "", "ext": ""}
	var datos = JSON.parse_string(r.body.get_string_from_utf8())
	if typeof(datos) != TYPE_DICTIONARY or datos.get("match", {}).get("status", "") != "matched":
		return {"estado": "no_encontrado", "url": "", "ext": ""}
	var cajas: Array = datos.get("artwork", {}).get("boxart", [])
	if cajas.is_empty():
		return {"estado": "no_encontrado", "url": "", "ext": ""}
	return {"estado": "ok", "url": str(cajas[0].url), "ext": str(cajas[0].get("mime_type", ""))}


## Reparte las peticiones a iiDB a un máximo de una por segundo, aunque haya varias descargas en curso.
func _esperar_turno_iidb() -> void:
	var ahora := Time.get_ticks_msec()
	var turno := maxi(ahora, _proximo_iidb_ms)
	_proximo_iidb_ms = turno + INTERVALO_IIDB_MS
	if turno > ahora:
		await get_tree().create_timer((turno - ahora) / 1000.0).timeout


## Calcula el hash en un hilo de trabajo sin bloquear la interfaz.
func _calcular_identidad(ruta: String) -> Dictionary:
	var res := {}
	var id := WorkerThreadPool.add_task(func(): res.merge(Hashes.identidad(ruta)))
	while not WorkerThreadPool.is_task_completed(id):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(id)
	return res


## Devuelve { estado: "ok" | "no_encontrado" | "error", url }
func _buscar_en_steamgriddb(nombre: String) -> Dictionary:
	var base := Config.url_servicio("steamgriddb", API_STEAMGRIDDB)
	var cab := PackedStringArray(["Authorization: Bearer %s" % Config.clave("steamgriddb")])
	var r := await _http(base + "/search/autocomplete/" + nombre.uri_encode(), HTTPClient.METHOD_GET, cab, "")
	_avisar_si_clave_invalida(r.code, "SteamGridDB")
	if not r.ok:
		return {"estado": "no_encontrado" if r.code == 404 else "error", "url": ""}
	var datos = JSON.parse_string(r.body.get_string_from_utf8())
	if typeof(datos) != TYPE_DICTIONARY or datos.get("data", []).is_empty():
		return {"estado": "no_encontrado", "url": ""}
	var id := int(datos.data[0].id)
	r = await _http(base + "/grids/game/%d?dimensions=600x900&types=static" % id, HTTPClient.METHOD_GET, cab, "")
	if not r.ok:
		return {"estado": "no_encontrado" if r.code == 404 else "error", "url": ""}
	datos = JSON.parse_string(r.body.get_string_from_utf8())
	if typeof(datos) != TYPE_DICTIONARY or datos.get("data", []).is_empty():
		return {"estado": "no_encontrado", "url": ""}
	return {"estado": "ok", "url": str(datos.data[0].url)}


## Devuelve { ok: bool, code: int, body: PackedByteArray }
func _http(url: String, metodo: int, cabeceras: PackedStringArray, cuerpo: String) -> Dictionary:
	var req := HTTPRequest.new()
	req.timeout = 20.0
	add_child(req)
	if req.request(url, cabeceras, metodo, cuerpo) != OK:
		req.queue_free()
		return {"ok": false, "code": 0, "body": PackedByteArray()}
	var res: Array = await req.request_completed
	req.queue_free()
	return {"ok": res[0] == HTTPRequest.RESULT_SUCCESS and res[1] == 200, "code": res[1], "body": res[3]}


func _avisar_si_clave_invalida(code: int, servicio: String) -> void:
	if (code == 401 or code == 403) and not _avisos_dados.has(servicio):
		_avisos_dados[servicio] = true
		aviso.emit("La clave de %s no es válida (revisa dispositivo.json)." % servicio)


func _guardar_sin_caratula() -> void:
	var f := FileAccess.open(ARCHIVO_SIN_CARATULA, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_sin_caratula))


func _exit_tree() -> void:
	for id in _tareas.values():
		WorkerThreadPool.wait_for_task_completion(id)
