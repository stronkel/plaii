class_name Medios
extends Node
## Imágenes de los juegos, de dos tipos:
##   «icon»  → icono cuadrado (Inicio, cuadrícula, listas): el que iiDB prepara para pantallas de inicio.
##   «cover» → caja (ficha del juego).
## Orden: carpeta de medios (NAS o local) → iiDB (por hash; trae ambos tipos en una consulta)
## → SteamGridDB (por nombre; solo caja). Se guardan en /media/<sistema>/<juego>/icon.<ext> y cover.<ext>.
## Si falta un tipo, se usa el otro (la tarjeta lo recorta). Se decodifican en hilos de trabajo.

signal caratula_lista(clave: String, textura: Texture2D)
signal aviso(texto: String)

const API_IIDB := "https://iidb-api.iisu.network/api/v1"
const API_STEAMGRIDDB := "https://www.steamgriddb.com/api/v2"
const EXTENSIONES := ["png", "jpg", "webp"]
## «hero» y «banner» se ven a toda pantalla (vista Juego): se cargan grandes.
const TAMANOS := {"icon": Vector2i(256, 256), "cover": Vector2i(240, 360), "hero": Vector2i(1280, 720), "banner": Vector2i(1280, 720)}
const SLOT_IIDB := {"icon": "icon", "cover": "boxart", "hero": "hero", "banner": "banner"}
## Huecos opcionales de iiDB: si el servidor no acepta alguno, se deja de pedir (primero el banner).
const SLOTS_OPCIONALES := ["banner", "hero"]
static var _iidb_rechazados: Dictionary = {}
const MAX_DESCARGAS := 2
static var ARCHIVO_SIN_CARATULA := Datos.u("sin_caratula.json")
static var DIR_LOCAL := Datos.u("medios")
const INTERVALO_IIDB_MS := 1100  # la cuenta normal de iiDB admite 1 petición por segundo
const PAUSA_LIMITE_S := 3.0       # espera tras un 429 antes de reintentar

var _texturas: Dictionary = {}      # clave -> Texture2D
var _pedidas: Dictionary = {}       # clave -> true (en curso o hecha)
var _tareas: Dictionary = {}        # clave -> id de WorkerThreadPool
var _cola: Array = []               # [{base, sistema_id, juego, claves}]
var _en_cola: Dictionary = {}       # base -> tarea (una descarga por juego, aunque se pidan dos tipos)
var _descargando := 0
var _sin_caratula: Dictionary = {}  # base o base#tipo -> true (ninguna fuente lo tiene)
var _avisos_dados: Dictionary = {}
var _proximo_iidb_ms := 0
var _info: Dictionary = {}          # base -> datos del juego (info.json), en memoria
var _traducciones: Dictionary = {}  # nombre en otro idioma → nombre en inglés ("" = no se encontró)
var _series: Dictionary = {}        # ruta → serie leída de la imagen ("" = no tiene)
var _repo_mirado: Dictionary = {} # base -> true (ya se comparó con el repositorio de arte en esta sesión)
var _listados: Dictionary = {}   # carpeta -> {t: ms, f: {archivo: true}} (no preguntar archivo a archivo al NAS)
const VIDA_LISTADO_MS := 60000
var _repo_comprobando: Dictionary = {}  # base -> [[clave, tipo]] (comparando huellas en otro hilo)
## Imágenes del repositorio de arte de Plaii: se guardan aparte («cover_plaii.png»…) y mandan sobre las
## bajadas de libretro / iiDB, salvo que el usuario haya elegido otra a mano («cover.mano»).
const DEL_REPO := {"cover": "cover_plaii", "logo": "logo_plaii", "icono": "icono_plaii", "hero": "hero_plaii"}
const SONIDO := "sonido_plaii"   # clip .ogg del repositorio; se baja solo al quedarse un juego elegido
var _sonidos_mirados: Dictionary = {}   # base → ruta («» si el repositorio no tiene)
var _uso: Dictionary = {}           # clave -> último uso (ms), para soltar las menos usadas
const MAX_TEXTURAS := 400           # ~100 MB de iconos y cajas en memoria como mucho


func _ready() -> void:
	if FileAccess.file_exists(ARCHIVO_SIN_CARATULA):
		var d = JSON.parse_string(FileAccess.get_file_as_string(ARCHIVO_SIN_CARATULA))
		if typeof(d) == TYPE_DICTIONARY:
			_sin_caratula = d
	# Versión 72: el reconocimiento de nombres es más flexible (serie de OPL, saga, otro idioma): lo
	# que antes no se encontró se vuelve a buscar una vez.
	if int(Config.obtener(["medios", "busqueda_nombres"], 0)) < 72:
		_sin_caratula.clear()
		_guardar_sin_caratula()
		Config.poner(["medios", "busqueda_nombres"], 72)
		Config.guardar()


## Textura ya cargada en memoria, o null.
func textura(clave: String) -> Texture2D:
	if _texturas.has(clave):
		_uso[clave] = Time.get_ticks_msec()
	return _texturas.get(clave)


static func clave_de(sistema_id: String, juego: Dictionary, tipo: String = "icon") -> String:
	return "%s/%s#%s" % [sistema_id, juego.archivo, tipo]


static func _base_de(sistema_id: String, juego: Dictionary) -> String:
	return sistema_id + "/" + juego.archivo


func pedir(sistema_id: String, juego: Dictionary, tipo: String = "icon") -> void:
	var _t := Tirones.t()
	_pedir_medido(sistema_id, juego, tipo)
	Tirones.fin("pedir arte " + tipo, _t)


func _pedir_medido(sistema_id: String, juego: Dictionary, tipo: String = "icon") -> void:
	var clave := clave_de(sistema_id, juego, tipo)
	if _texturas.has(clave):
		_uso[clave] = Time.get_ticks_msec()
		caratula_lista.emit.call_deferred(clave, _texturas[clave])
		return
	if _pedidas.has(clave):
		return
	if _pedir_al_repo(sistema_id, juego, clave):
		return
	if tipo == "icon" and (_archivo_local(sistema_id, juego, "cover") != "" or _archivo_local(sistema_id, juego, "icon") != "" or _archivo_local(sistema_id, juego, "icono") != ""):
		_pedidas[clave] = true
		_cargar_icono(clave, sistema_id, juego)
		return
	var local := _buscar_local(sistema_id, juego, tipo)
	if local != "":
		_pedidas[clave] = true
		_cargar(clave, local, tipo)
		return
	var base := _base_de(sistema_id, juego)
	# Sin clave de API no se marca como pedida: así se reintenta cuando se configure.
	if not _api_disponible() or _sin_caratula.has(base):
		return
	_pedidas[clave] = true
	if _en_cola.has(base):
		_en_cola[base].claves.append(clave)
		return
	var t := {"base": base, "sistema_id": sistema_id, "juego": juego, "claves": [clave]}
	_en_cola[base] = t
	_cola.append(t)
	_siguiente_descarga()


## Datos del juego guardados de iiDB (año, desarrolladora, distribuidora, plataforma), o {}.
func info(sistema_id: String, juego: Dictionary) -> Dictionary:
	var base := _base_de(sistema_id, juego)
	if not _info.has(base):
		var datos := {}
		for carpeta in _carpetas_juego(sistema_id, juego):
			var ruta := carpeta.path_join("info.json")
			if FileAccess.file_exists(ruta):
				var d = JSON.parse_string(FileAccess.get_file_as_string(ruta))
				if typeof(d) == TYPE_DICTIONARY:
					datos = d
					break
		_info[base] = datos
	return _info[base]


## Vuelve a buscar las imágenes que antes no se encontraron (p. ej. tras poner una clave nueva).
func olvidar_sin_caratula() -> void:
	_sin_caratula.clear()
	_guardar_sin_caratula()
	for clave in _pedidas.keys():
		if not _texturas.has(clave) and not _tareas.has(clave):
			_pedidas.erase(clave)


## Hay alguna fuente: libretro-thumbnails no necesita clave (se puede apagar en Ajustes).
func _api_disponible() -> bool:
	return Config.clave("iidb") != "" or Config.clave("steamgriddb") != "" or _libretro_activo()


static func _libretro_activo() -> bool:
	return str(Config.obtener(["interfaz", "caratulas_libretro"], "si")) == "si"


# ---------- Disco ----------

func _carpetas_juego(sistema_id: String, juego: Dictionary) -> Array[String]:
	var nombre: String = juego.archivo.get_basename()
	var carpetas: Array[String] = []
	var nas := Config.dir_medios()
	if nas != "":
		carpetas.append(nas.path_join(sistema_id).path_join(nombre))
	carpetas.append(DIR_LOCAL.path_join(sistema_id).path_join(nombre))
	return carpetas


## Arte que el usuario ha encuadrado a mano para una tarjeta (p. ej. «tarjeta_2x1»): ruta o "".
func arte_propio(sistema_id: String, juego: Dictionary, nombre: String) -> String:
	for carpeta in _carpetas_juego(sistema_id, juego):
		var r := carpeta.path_join(nombre + ".png")
		if _existe(r):
			return ProjectSettings.globalize_path(r)
	return ""


## Guarda el encuadre en la carpeta del juego (en el NAS si se puede: lo ven todos los equipos).
func guardar_arte_propio(sistema_id: String, juego: Dictionary, nombre: String, img: Image) -> bool:
	_refrescar_listados()
	for carpeta in _carpetas_juego(sistema_id, juego):
		DirAccess.make_dir_recursive_absolute(carpeta)
		if img.save_png(carpeta.path_join(nombre + ".png")) == OK:
			return true
	return false


## ¿Existe este archivo de la carpeta de un juego? Se lista la carpeta una vez (un viaje al NAS) en
## vez de preguntar por cada nombre y extensión (decenas por juego). Lo que escribe Medios la refresca.
func _existe(ruta: String) -> bool:
	var carpeta := ruta.get_base_dir()
	var l: Dictionary = _listados.get(carpeta, {})
	var ahora := Time.get_ticks_msec()
	if l.is_empty() or ahora - int(l.t) > VIDA_LISTADO_MS:
		var f := {}
		var d := DirAccess.open(carpeta)   # sin carpeta: null sin quejarse (get_files_at avisa)
		if d:
			for n in d.get_files():
				f[n] = true
		l = {"t": ahora, "f": f}
		_listados[carpeta] = l
	return l.f.has(ruta.get_file())


func _refrescar_listados() -> void:
	_listados.clear()


func _archivo_local(sistema_id: String, juego: Dictionary, tipo: String) -> String:
	# El «banner» ancho de antes (iiDB) lo sustituye el banner del repositorio (guardado como héroe).
	if tipo == "banner" and ArteRemoto.activo() and not elegida_a_mano(sistema_id, juego, "banner"):
		var b := _archivo_crudo(sistema_id, juego, DEL_REPO["hero"])
		if b != "":
			return b
	if DEL_REPO.has(tipo) and ArteRemoto.activo() and not elegida_a_mano(sistema_id, juego, "icon" if tipo == "icono" else tipo):
		var r := _archivo_crudo(sistema_id, juego, DEL_REPO[tipo])
		if r != "":
			return r
	return _archivo_crudo(sistema_id, juego, tipo)


## ¿El usuario eligió a mano esta imagen (selector de carátulas, captura)? Entonces no la pisa el repositorio.
func elegida_a_mano(sistema_id: String, juego: Dictionary, tipo: String) -> bool:
	for carpeta in _carpetas_juego(sistema_id, juego):
		if _existe(carpeta.path_join(tipo + ".mano")):
			return true
	return false


## Fecha (mtime) de la marca «elegida a mano» de ese tipo, o 0.
func _fecha_mano(sistema_id: String, juego: Dictionary, tipo: String) -> int:
	for carpeta in _carpetas_juego(sistema_id, juego):
		var r := carpeta.path_join(tipo + ".mano")
		if _existe(r):
			return maxi(1, FileAccess.get_modified_time(r))
	return 0


func _marcar_a_mano(ruta: String, tipo: String) -> void:
	_refrescar_listados()
	var f := FileAccess.open(ruta.get_base_dir().path_join(tipo + ".mano"), FileAccess.WRITE)
	if f:
		f.store_string("Elegida a mano en Plaii: el repositorio de arte no la sustituye.\n")


func _archivo_crudo(sistema_id: String, juego: Dictionary, tipo: String) -> String:
	for carpeta in _carpetas_juego(sistema_id, juego):
		for ext in EXTENSIONES:
			var ruta := carpeta.path_join("%s.%s" % [tipo, ext])
			if _existe(ruta):
				return ruta
	return ""


## Ruta de la imagen del tipo pedido o, si se sabe que no existe (o no hay API), la del otro tipo.
func _buscar_local(sistema_id: String, juego: Dictionary, tipo: String) -> String:
	if sistema_id == "steam" and _archivo_local(sistema_id, juego, tipo) == "":
		var de_steam := SteamLocal.imagen_local(str(juego.get("appid", juego.archivo.get_basename())), tipo)
		if de_steam != "":
			return de_steam
	var propia := _archivo_local(sistema_id, juego, tipo)
	if propia != "" or tipo in ["hero", "banner"]:
		return propia
	var otro := "cover" if tipo == "icon" else "icon"
	var alterna := _archivo_local(sistema_id, juego, otro)
	var base := _base_de(sistema_id, juego)
	if alterna != "" and (_sin_caratula.has(base + "#" + tipo) or not _api_disponible()):
		return alterna
	return ""


func _guardar(sistema_id: String, juego: Dictionary, tipo: String, ext: String, datos: PackedByteArray) -> String:
	# Intenta guardar en el NAS (compartido entre dispositivos); si no se puede, en local.
	_refrescar_listados()
	for carpeta in _carpetas_juego(sistema_id, juego):
		DirAccess.make_dir_recursive_absolute(carpeta)
		var ruta := carpeta.path_join("%s.%s" % [tipo, ext])
		var f := FileAccess.open(ruta, FileAccess.WRITE)
		if f:
			f.store_buffer(datos)
			f.close()
			return ruta
	return ""


func _cargar(clave: String, ruta: String, tipo: String) -> void:
	_tareas[clave] = WorkerThreadPool.add_task(_cargar_en_hilo.bind(clave, ruta, TAMANOS.get(tipo, TAMANOS.icon)))


func _cargar_en_hilo(clave: String, ruta: String, objetivo: Vector2i) -> void:
	var img := Image.load_from_file(ruta)
	if img != null and not img.is_empty():
		# Reduce conservando la proporción, lo justo para cubrir el tamaño objetivo.
		var escala := maxf(float(objetivo.x) / img.get_width(), float(objetivo.y) / img.get_height())
		if escala < 1.0:
			img.resize(maxi(1, int(img.get_width() * escala)), maxi(1, int(img.get_height() * escala)), Image.INTERPOLATE_BILINEAR)
		# Un icono que no es cuadrado (una caja usada de icono, sin iiDB) se compone en cuadrado:
		# la misma imagen desenfocada de fondo y entera delante. Así todo el mosaico casa.
		if objetivo == TAMANOS.icon:
			var prop := float(img.get_width()) / img.get_height()
			if prop < 0.85 or prop > 1.18:
				img = icono_cuadrado(img, objetivo.x)
	_imagen_cargada.call_deferred(clave, img)


static func icono_cuadrado(img: Image, lado: int) -> Image:
	img.convert(Image.FORMAT_RGBA8)
	var fondo := img.duplicate() as Image
	var cubre := maxf(float(lado) / fondo.get_width(), float(lado) / fondo.get_height())
	fondo.resize(maxi(1, int(fondo.get_width() * cubre)), maxi(1, int(fondo.get_height() * cubre)), Image.INTERPOLATE_BILINEAR)
	fondo = fondo.get_region(Rect2i((fondo.get_width() - lado) / 2, (fondo.get_height() - lado) / 2, lado, lado))
	# Desenfoque barato: reducir mucho y volver a ampliar.
	fondo.resize(12, 12, Image.INTERPOLATE_BILINEAR)
	fondo.resize(lado, lado, Image.INTERPOLATE_CUBIC)
	var velo := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	velo.fill(Color(0, 0, 0, 0.18))
	fondo.blend_rect(velo, Rect2i(0, 0, lado, lado), Vector2i.ZERO)
	var cabe := minf(lado * 0.86 / img.get_width(), lado * 0.86 / img.get_height())
	var frente := img.duplicate() as Image
	frente.resize(maxi(1, int(img.get_width() * cabe)), maxi(1, int(img.get_height() * cabe)), Image.INTERPOLATE_BILINEAR)
	var pos := (Vector2i(lado, lado) - frente.get_size()) / 2
	# Sombra suave debajo de la caja.
	var sombra := Image.create(frente.get_width(), frente.get_height(), false, Image.FORMAT_RGBA8)
	sombra.fill(Color(0, 0, 0, 0.25))
	fondo.blend_rect(sombra, Rect2i(Vector2i.ZERO, sombra.get_size()), pos + Vector2i(3, 5))
	fondo.blend_rect(frente, Rect2i(Vector2i.ZERO, frente.get_size()), pos)
	return fondo


func _imagen_cargada(clave: String, img: Image) -> void:
	if _tareas.has(clave):
		WorkerThreadPool.wait_for_task_completion(_tareas[clave])
		_tareas.erase(clave)
	if img == null or img.is_empty():
		return
	var tex := ImageTexture.create_from_image(img)
	_texturas[clave] = tex
	_uso[clave] = Time.get_ticks_msec()
	_recortar_cache()
	caratula_lista.emit(clave, tex)


## Si hay demasiadas imágenes en memoria, suelta las que hace más tiempo que no se usan.
## Siguen en disco (NAS o user://medios): se vuelven a cargar al pedirlas.
func _recortar_cache() -> void:
	if _texturas.size() <= MAX_TEXTURAS:
		return
	var claves := _texturas.keys()
	claves.sort_custom(func(a, b): return _uso.get(a, 0) < _uso.get(b, 0))
	for i in _texturas.size() - MAX_TEXTURAS * 3 / 4:
		_texturas.erase(claves[i])
		_uso.erase(claves[i])
		_pedidas.erase(claves[i])


# ---------- Descargas: iiDB (por hash) → SteamGridDB (por nombre) ----------

## Mientras se juega no se descarga ni se decodifica nada nuevo (no roba CPU ni red al juego).
var en_pausa := false:
	set(v):
		en_pausa = v
		if not v:
			_siguiente_descarga.call_deferred()


func _siguiente_descarga() -> void:
	if en_pausa:
		return
	while _descargando < MAX_DESCARGAS and not _cola.is_empty():
		_descargando += 1
		_descargar(_cola.pop_front())


## Si el repositorio de arte tiene imágenes de este juego que aún no están (o han cambiado), se bajan
## antes que nada. Devuelve true si ha puesto la descarga en la cola (o ya estaba).
func _pedir_al_repo(sistema_id: String, juego: Dictionary, clave: String) -> bool:
	if not ArteRemoto.activo():
		return false
	var base := _base_de(sistema_id, juego) + "|repo"
	if _en_cola.has(base):
		_pedidas[clave] = true
		_en_cola[base].claves.append(clave)
		return true
	if _repo_comprobando.has(base):
		_pedidas[clave] = true
		_repo_comprobando[base].append(clave)
		return true
	if _repo_mirado.has(base):
		return false
	_repo_mirado[base] = true
	var items: Array = []
	for it in ArteRemoto.de_juego(sistema_id, con_nombres(sistema_id, juego), str(Config.obtener(["region_preferida"], ""))):
		if DEL_REPO.has(it.tipo):
			items.append(it)   # el sonido va aparte (sonido())
	if items.is_empty():
		return false
	# Comparar las huellas obliga a leer cada imagen entera (y en el NAS, por la red): en otro hilo,
	# para que pasar deprisa por la biblioteca no espere a leer el arte de cada juego.
	_pedidas[clave] = true
	_repo_comprobando[base] = [clave]
	var carpetas := _carpetas_juego(sistema_id, juego)
	WorkerThreadPool.add_task(func():
		var faltan: Array = []
		for it in items:
			var local := _crudo_en(carpetas, DEL_REPO[it.tipo])
			if local == "" or FileAccess.get_sha256(local) != it.sha:
				faltan.append(it)
		_repo_comprobado.call_deferred(base, sistema_id, juego, faltan))
	return true


## Lo mismo que _archivo_crudo con las carpetas ya calculadas (se puede llamar desde otro hilo).
static func _crudo_en(carpetas: Array[String], tipo: String) -> String:
	for carpeta in carpetas:
		for ext in EXTENSIONES:
			var ruta := carpeta.path_join("%s.%s" % [tipo, ext])
			if FileAccess.file_exists(ruta):
				return ruta
	return ""


func _repo_comprobado(base: String, sistema_id: String, juego: Dictionary, faltan: Array) -> void:
	var claves: Array = _repo_comprobando.get(base, [])
	_repo_comprobando.erase(base)
	if not faltan.is_empty():
		var t := {"base": base, "sistema_id": sistema_id, "juego": juego, "claves": claves, "repo": faltan}
		_en_cola[base] = t
		_cola.push_front(t)
		_siguiente_descarga()
		return
	# Ya estaba todo al día: se sigue por el camino normal (arte local, libretro…).
	for clave in claves:
		_pedidas.erase(clave)
		pedir(sistema_id, juego, str(clave).get_slice("#", 1))


## Clip de sonido del juego (repositorio de arte), bajándolo si hace falta. «» si no tiene.
func sonido(sistema_id: String, juego: Dictionary) -> String:
	if not ArteRemoto.activo():
		return ""
	var base := _base_de(sistema_id, juego)
	if _sonidos_mirados.has(base):
		return _sonidos_mirados[base]
	_sonidos_mirados[base] = ""
	var it := {}
	for x in ArteRemoto.de_juego(sistema_id, con_nombres(sistema_id, juego), str(Config.obtener(["region_preferida"], ""))):
		if x.tipo == "sonido":
			it = x
	var local := ""
	for carpeta in _carpetas_juego(sistema_id, juego):
		var r := carpeta.path_join(SONIDO + ".ogg")
		if FileAccess.file_exists(r):
			local = r
			break
	if it.is_empty():
		return local   # quitado del repositorio o sin lista: se usa lo que hubiera
	if local != "" and FileAccess.get_sha256(local) == it.sha:
		_sonidos_mirados[base] = local
		return local
	var d := await _http(ArteRemoto.url(it.rel), HTTPClient.METHOD_GET, PackedStringArray(), "")
	if not d.ok:
		return local
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(d.body)
	if h.finish().hex_encode() != it.sha:
		return local
	var ruta := _guardar(sistema_id, juego, SONIDO, "ogg", d.body)
	_sonidos_mirados[base] = ruta
	return ruta


func _descargar_repo(t: Dictionary) -> void:
	for it in t.repo:
		var d := await _http(ArteRemoto.url(it.rel), HTTPClient.METHOD_GET, PackedStringArray(), "")
		if not d.ok:
			continue
		var h := HashingContext.new()
		h.start(HashingContext.HASH_SHA256)
		h.update(d.body)
		if h.finish().hex_encode() != it.sha:
			push_warning("Repositorio de arte: huella distinta en " + it.rel)
			continue
		var nombre: String = DEL_REPO[it.tipo]
		for carpeta in _carpetas_juego(t.sistema_id, t.juego):
			for ext in EXTENSIONES:
				var vieja := carpeta.path_join("%s.%s" % [nombre, ext])
				if FileAccess.file_exists(vieja):
					DirAccess.remove_absolute(vieja)
					_refrescar_listados()
		_guardar(t.sistema_id, t.juego, nombre, it.ext, d.body)
	_en_cola.erase(t.base)
	_descargando -= 1
	# Se vuelve a pedir lo que se quería: ahora sale lo del repositorio (o, si no tenía, se busca fuera).
	var ci := clave_de(t.sistema_id, t.juego, "icon")
	_texturas.erase(ci)
	_pedidas.erase(ci)
	for clave in t.claves:
		_texturas.erase(clave)
		_pedidas.erase(clave)
		pedir.call_deferred(t.sistema_id, t.juego, clave.get_slice("#", 1))
	_siguiente_descarga()


func _descargar(t: Dictionary) -> void:
	if t.has("repo"):
		await _descargar_repo(t)
		return
	if t.get("extra", false):
		await _descargar_extra(t)
		return
	var hubo_error := false
	var urls: Dictionary = {}   # tipo -> {url, ext}
	var pedidos: Array = t.claves.map(func(c): return c.get_slice("#", 1))
	if Config.clave("iidb") != "":
		var r := await _buscar_en_iidb(t.juego)
		if r.estado == "no_encontrado":
			# Nombre del archivo raro (serie de OPL, otro idioma…): otra vez con el de la base de libretro.
			var otro := await _nombre_para_buscar(t.sistema_id, t.juego)
			if otro != "" and NombreJuego.clave(otro) != NombreJuego.clave(str(t.juego.nombre)):
				var j2: Dictionary = t.juego.duplicate()
				j2.nombre = Biblioteca.limpiar_nombre(otro)
				r = await _buscar_en_iidb(j2)
		if r.estado == "limite":
			# iiDB pide ir más despacio: se devuelve a la cola y se reintenta tras una pausa.
			await get_tree().create_timer(PAUSA_LIMITE_S).timeout
			_cola.push_front(t)
			_descargando -= 1
			_siguiente_descarga()
			return
		hubo_error = r.estado == "error"
		urls = r.urls
		if not r.get("info", {}).is_empty():
			_guardar_info(t.sistema_id, t.juego, r.info)
	# Sin clave: datos de la base de libretro (por hash: nombre exacto, año, género, saga…).
	var juego_lr: Dictionary = t.juego
	if _libretro_activo() and BaseLibretro.tiene(t.sistema_id):
		var e := await _en_base_libretro(t.sistema_id, t.juego)
		if not e.is_empty():
			# Se completa lo que hubiera (iiDB no da género ni saga) sin pisarlo.
			var datos: Dictionary = info(t.sistema_id, t.juego).duplicate()
			var nuevos := BaseLibretro.a_info(e)
			for k in nuevos:
				if not datos.has(k) or str(datos.get("fuente", "")) == "libretro":
					datos[k] = nuevos[k]
			if datos.hash() != info(t.sistema_id, t.juego).hash():
				_guardar_info(t.sistema_id, t.juego, datos)
			# Con el nombre exacto No-Intro/Redump las carátulas aciertan a la primera.
			juego_lr = t.juego.duplicate()
			juego_lr["archivo"] = str(e.get("name", "")) + ".x"
		elif _traducciones.get(str(t.juego.get("nombre", "")), "") != "":
			juego_lr = t.juego.duplicate()
			juego_lr["nombre_en"] = _traducciones[str(t.juego.nombre)]
	# Sin clave: libretro-thumbnails (cajas y capturas; también si iiDB no tenía el juego).
	if _libretro_activo() and MiniaturasLibretro.tiene(t.sistema_id):
		for tipo in ["cover", "hero"]:
			if urls.has(tipo) or (tipo == "hero" and not "hero" in pedidos):
				continue
			var u := await _buscar_en_libretro(t.sistema_id, juego_lr, tipo)
			if u != "":
				urls[tipo] = {"url": u, "ext": "png"}
	for tipo in ["cover", "hero"]:
		if not urls.has(tipo) and Config.clave("steamgriddb") != "" and (tipo == "cover" or "hero" in pedidos):
			var r := await _buscar_en_steamgriddb(t.juego.nombre, tipo)
			hubo_error = hubo_error or r.estado == "error"
			if r.url != "":
				urls[tipo] = {"url": r.url, "ext": ""}
	for tipo in urls:
		# Solo se baja lo pedido o lo que aún no hay (no se repiten las cajas al pedir un héroe).
		if not tipo in pedidos and _archivo_local(t.sistema_id, t.juego, tipo) != "":
			continue
		var d := await _http(urls[tipo].url, HTTPClient.METHOD_GET, PackedStringArray(), "")
		if d.ok:
			_guardar(t.sistema_id, t.juego, tipo, _extension(urls[tipo].url, urls[tipo].ext), d.body)
		else:
			hubo_error = true
	if not hubo_error:
		# Lo que ninguna fuente tiene se apunta, para no volver a preguntar.
		for tipo in TAMANOS:
			if not urls.has(tipo):
				_sin_caratula[t.base + "#" + tipo] = true
		if urls.is_empty():
			_sin_caratula[t.base] = true
		_guardar_sin_caratula()
	_en_cola.erase(t.base)
	for clave in t.claves:
		var tipo: String = clave.get_slice("#", 1)
		var ruta := _buscar_local(t.sistema_id, t.juego, tipo)
		if tipo == "icon" and ruta != "":
			_cargar_icono(clave, t.sistema_id, t.juego)
		elif ruta != "":
			_cargar(clave, ruta, tipo)
		else:
			_pedidas.erase(clave)  # se reintentará (si fue un error de red) la próxima vez
	_descargando -= 1
	_siguiente_descarga()


## Logo y pantalla de título de libretro (sin clave), para los iconos de cajas apaisadas o los estilos
## «logo» y «título». Lo que no está se apunta para no volver a preguntar.
func _descargar_extra(t: Dictionary) -> void:
	var juego_lr: Dictionary = t.juego
	var e: Dictionary = await _en_base_libretro(t.sistema_id, t.juego) if BaseLibretro.tiene(t.sistema_id) else {}
	if not e.is_empty():
		juego_lr = t.juego.duplicate()
		juego_lr["archivo"] = str(e.get("name", "")) + ".x"
	for tipo in ["logo", "titulo"]:
		if _archivo_local(t.sistema_id, t.juego, tipo) != "":
			continue
		var u := await _buscar_en_libretro(t.sistema_id, juego_lr, tipo)
		var ok := false
		if u != "":
			var d := await _http(u, HTTPClient.METHOD_GET, PackedStringArray(), "")
			if d.ok:
				ok = _guardar(t.sistema_id, t.juego, tipo, "png", d.body) != ""
		if not ok:
			_sin_caratula[t.base + "#" + tipo] = true
	_guardar_sin_caratula()
	_en_cola.erase(t.base)
	for clave in t.claves:
		_cargar_icono(clave, t.sistema_id, t.juego, false)
	_descargando -= 1
	_siguiente_descarga()


# ---------- Iconos cuadrados de juego ----------
## Estilo (Ajustes → «Estilo de los iconos»): auto (la caja recortada; si la caja es apaisada, logo
## sobre fondo, pantalla de título o caja entera), caja (entera), logo, titulo o icono (el de iiDB /
## SteamGridDB). Se compone en un hilo con lo que haya descargado; nada sale deformado.
const ESTILOS_ICONO := ["auto", "caja", "logo", "titulo", "icono"]
const NOMBRES_ESTILO := {"auto": "Caja recortada (apaisadas: logo o título)", "caja": "Caja entera",
	"logo": "Logo sobre fondo", "titulo": "Pantalla de título", "icono": "Icono de iiDB / SteamGridDB"}


static func estilo_icono() -> String:
	var e := str(Config.obtener(["interfaz", "estilo_iconos"], "auto"))
	return e if e in ESTILOS_ICONO else "auto"


func _cargar_icono(clave: String, sistema_id: String, juego: Dictionary, puede_pedir := true) -> void:
	var rutas := {}
	for tipo in ["cover", "icon", "logo", "titulo", "hero", "icono"]:
		rutas[tipo] = _archivo_local(sistema_id, juego, tipo)
	# Lo que manda en el estilo automático: lo elegido a mano (lo último que se eligió, caja o icono)
	# y, si no, la caja del repositorio de Plaii. El icono del repositorio va detrás.
	var mano_icon := _fecha_mano(sistema_id, juego, "icon") if rutas.icon != "" else 0
	var mano_cover := _fecha_mano(sistema_id, juego, "cover") if rutas.cover != "" else 0
	if mano_icon > 0 or mano_cover > 0:
		rutas["primera"] = rutas.icon if mano_icon >= mano_cover else rutas.cover
	elif ArteRemoto.activo():
		rutas["primera"] = _archivo_crudo(sistema_id, juego, "cover_plaii")
	if sistema_id == "steam" and rutas.cover == "":
		rutas.cover = _buscar_local(sistema_id, juego, "cover")
	var base := _base_de(sistema_id, juego)
	# ¿Haría falta el logo o el título de libretro y aún no se ha mirado?
	var falta: bool = puede_pedir and _libretro_activo() and MiniaturasLibretro.tiene(sistema_id) \
		and (rutas.logo == "" and not _sin_caratula.has(base + "#logo") or rutas.titulo == "" and not _sin_caratula.has(base + "#titulo"))
	_tareas[clave] = WorkerThreadPool.add_task(_componer_en_hilo.bind(clave, rutas, estilo_icono(), falta, sistema_id, juego))


func _componer_en_hilo(clave: String, rutas: Dictionary, estilo: String, falta: bool, sistema_id: String, juego: Dictionary) -> void:
	var r := Arte.icono(rutas, estilo, TAMANOS.icon.x)
	if r.necesita_extra and falta:
		_pedir_extra.call_deferred(clave, sistema_id, juego)
	_imagen_cargada.call_deferred(clave, r.imagen)


func _pedir_extra(clave: String, sistema_id: String, juego: Dictionary) -> void:
	var base := _base_de(sistema_id, juego)
	if _en_cola.has(base) or en_pausa:
		return
	var t := {"base": base, "sistema_id": sistema_id, "juego": juego, "claves": [clave], "extra": true}
	_en_cola[base] = t
	_cola.append(t)
	_siguiente_descarga()


## Ajustes: cambia el estilo de los iconos (se vuelven a componer al pedirlos).
## El repositorio de arte cambió: todo se vuelve a buscar (lo ya cargado de libretro/iiDB puede tener
## ahora una versión del repositorio).
func olvidar_arte() -> void:
	_texturas.clear()
	_pedidas.clear()
	olvidar_iconos()


func olvidar_iconos() -> void:
	_repo_mirado.clear()
	_repo_comprobando.clear()
	_sonidos_mirados.clear()
	for c in _texturas.keys():
		if str(c).ends_with("#icon"):
			_texturas.erase(c)
			_pedidas.erase(c)


func _guardar_info(sistema_id: String, juego: Dictionary, datos: Dictionary) -> void:
	for carpeta in _carpetas_juego(sistema_id, juego):
		DirAccess.make_dir_recursive_absolute(carpeta)
		var f := FileAccess.open(carpeta.path_join("info.json"), FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(datos, "  "))
			_info[_base_de(sistema_id, juego)] = datos
			return


func _extension(url: String, preferida: String) -> String:
	var ext := preferida if preferida != "" else url.get_file().get_extension().to_lower()
	ext = ext.trim_prefix("image/")
	if ext == "jpeg":
		ext = "jpg"
	return ext if ext in EXTENSIONES else "png"


## Entrada de la base de libretro para este juego ({} si no está). El índice se prepara en un hilo.
## Nombre del juego de un disco por su número de serie (base de libretro, sin claves). "" si no se sabe.
func nombre_por_serie(sistema_id: String, serie: String) -> String:
	if serie == "" or not BaseLibretro.tiene(sistema_id):
		return ""
	var idx: Dictionary = await BaseLibretro.indice(sistema_id, func(url: String):
		var r := await _http(url, HTTPClient.METHOD_GET, PackedStringArray(), "")
		return r)
	return str(BaseLibretro.por_serie(idx, serie).get("name", ""))


func _en_base_libretro(sistema_id: String, juego: Dictionary) -> Dictionary:
	var idx: Dictionary = await BaseLibretro.indice(sistema_id, func(url: String):
		var r := await _http(url, HTTPClient.METHOD_GET, PackedStringArray(), "")
		return r)
	if idx.is_empty():
		return {}
	var ident := await _calcular_identidad(str(juego.get("ruta", "")))
	var serie := await _serie_de(sistema_id, juego)
	await NombreJuego.preparar(BaseLibretro.nombres(idx), "rdb|" + sistema_id)
	var e := BaseLibretro.buscar(idx, ident, str(juego.get("nombre", "")), serie, sistema_id)
	if e.is_empty():
		# Título en otro idioma («La Leyenda de Zelda…»): su nombre en inglés, de Wikidata.
		var en := await nombre_en_ingles(str(juego.get("nombre", "")))
		if en != "":
			e = BaseLibretro.buscar(idx, {}, en, "", sistema_id)
	return e


## Nombre con el que buscar en otras fuentes: el exacto de la base de libretro o el traducido; "".
func _nombre_para_buscar(sistema_id: String, juego: Dictionary) -> String:
	if _libretro_activo() and BaseLibretro.tiene(sistema_id):
		var e := await _en_base_libretro(sistema_id, juego)
		if not e.is_empty():
			return str(e.get("name", ""))
	return await nombre_en_ingles(str(juego.get("nombre", "")))


## El juego con los nombres ya sabidos (exacto de libretro, en inglés) para buscar su arte.
func con_nombres(sistema_id: String, juego: Dictionary) -> Dictionary:
	var d := info(sistema_id, juego)
	var en := str(_traducciones.get(str(juego.get("nombre", "")), ""))
	if str(d.get("nombre_exacto", "")) == "" and en == "":
		return juego
	var j := juego.duplicate()
	if str(d.get("nombre_exacto", "")) != "":
		j["nombre_exacto"] = str(d.nombre_exacto)
	if en != "":
		j["nombre_en"] = en
	return j


const SISTEMAS_CON_SERIE := ["psx", "ps1", "ps2", "psp"]


## Serie del disco: la del nombre del archivo o, si no, la de dentro de la imagen (PS1/PS2/PSP).
func _serie_de(sistema_id: String, juego: Dictionary) -> String:
	var s := str(juego.get("serie", ""))
	if s == "":
		s = NombreJuego.serie(str(juego.get("archivo", "")).get_basename())
	if s != "" or sistema_id not in SISTEMAS_CON_SERIE:
		return s
	var ruta := str(juego.get("ruta", ""))
	if _series.has(ruta):
		return _series[ruta]
	var res := {}
	var tarea := WorkerThreadPool.add_task(func(): res["s"] = NombreJuego.serie_de_imagen(ruta))
	while not WorkerThreadPool.is_task_completed(tarea):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(tarea)
	_series[ruta] = str(res.get("s", ""))
	return _series[ruta]


## Nombre en inglés de un juego escrito en otro idioma (Wikidata: etiquetas y alias en español,
## francés e italiano de los elementos que son videojuegos). "" si no se sabe.
## Se guarda lo encontrado (y lo no encontrado) para no volver a preguntar.
func nombre_en_ingles(nombre: String) -> String:
	nombre = nombre.strip_edges()
	if nombre.length() < 4 or str(Config.obtener(["interfaz", "traducir_nombres"], "si")) == "no":
		return ""
	if _traducciones.is_empty():
		var c := Datos.u("traducciones_nombres.json")
		if FileAccess.file_exists(c):
			var d = JSON.parse_string(FileAccess.get_file_as_string(c))
			if typeof(d) == TYPE_DICTIONARY:
				_traducciones = d
	if _traducciones.has(nombre):
		return str(_traducciones[nombre])
	var cab := PackedStringArray(["User-Agent: Plaii (https://github.com/stronkel/plaii; frontend de emulación)", "Accept: application/json"])
	var ids: Array = []
	for idioma in ["es", "fr", "it"]:
		var wd := Config.url_servicio("wikidata", "https://www.wikidata.org")
		var url := wd + "/w/api.php?action=wbsearchentities&format=json&type=item&limit=7&language=%s&uselang=%s&search=%s" % [idioma, idioma, nombre.uri_encode()]
		var r := await _http(url, HTTPClient.METHOD_GET, cab, "")
		if not r.ok:
			return ""   # sin red: no se apunta nada, se probará otra vez
		var d = JSON.parse_string(r.body.get_string_from_utf8())
		if typeof(d) != TYPE_DICTIONARY:
			continue
		for it in d.get("search", []):
			# Solo si lo que coincide es la etiqueta o un alias en ese idioma, y parecido de verdad.
			var texto := str(it.get("match", {}).get("text", it.get("label", "")))
			if NombreJuego.parecido(texto, nombre) >= 0.9 and str(it.get("id", "")) not in ids:
				ids.append(str(it.id))
		if not ids.is_empty():
			break
	var en := ""
	if not ids.is_empty():
		var url2 := Config.url_servicio("wikidata", "https://www.wikidata.org") + "/w/api.php?action=wbgetentities&format=json&props=labels|claims&languages=en&ids=" + "|".join(ids.slice(0, 7))
		var r2 := await _http(url2, HTTPClient.METHOD_GET, cab, "")
		var d2 = JSON.parse_string(r2.body.get_string_from_utf8()) if r2.ok else null
		if typeof(d2) == TYPE_DICTIONARY:
			for id in ids:
				var ent: Dictionary = d2.get("entities", {}).get(id, {})
				var es_juego := false
				for c in ent.get("claims", {}).get("P31", []):
					if str(c.get("mainsnak", {}).get("datavalue", {}).get("value", {}).get("id", "")) == "Q7889":
						es_juego = true
				var etiqueta := str(ent.get("labels", {}).get("en", {}).get("value", ""))
				if es_juego and etiqueta != "":
					en = etiqueta
					break
	_traducciones[nombre] = en if NombreJuego.clave(en) != NombreJuego.clave(nombre) else ""
	DirAccess.make_dir_recursive_absolute(Datos.u(""))
	var f := FileAccess.open(Datos.u("traducciones_nombres.json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_traducciones))
		f.close()
	return str(_traducciones[nombre])


## URL de la imagen en libretro-thumbnails o "" (nombre exacto y, si no, el parecido de la lista).
func _buscar_en_libretro(sistema_id: String, juego: Dictionary, tipo: String) -> String:
	for n in MiniaturasLibretro.nombres(sistema_id, juego):
		var u := MiniaturasLibretro.url(sistema_id, tipo, n)
		var r := await _http(u, HTTPClient.METHOD_HEAD, PackedStringArray(), "")
		if r.ok:
			return u
	var lista := MiniaturasLibretro.lista_cacheada(sistema_id, tipo)
	if lista.is_empty():
		var carpeta := "%s/%s/%s/" % [MiniaturasLibretro.base(), MiniaturasLibretro.SISTEMAS[sistema_id].uri_encode(), MiniaturasLibretro.CARPETAS[tipo]]
		var d := await _http(carpeta, HTTPClient.METHOD_GET, PackedStringArray(), "")
		if not d.ok:
			return ""
		lista = MiniaturasLibretro.leer_indice((d.body as PackedByteArray).get_string_from_utf8())
		MiniaturasLibretro.guardar_lista(sistema_id, tipo, lista)
	var region := str(Config.obtener(["region_preferida"], ""))
	var id_lista := "thumb|%s|%s" % [sistema_id, tipo]
	await NombreJuego.preparar(lista, id_lista)
	for n in MiniaturasLibretro.nombres(sistema_id, juego):
		var m := MiniaturasLibretro.mejor(lista, n, region, id_lista)
		if m != "":
			return MiniaturasLibretro.url(sistema_id, tipo, m)
	return ""


## Devuelve { estado: "ok" | "no_encontrado" | "limite" | "error", urls: {tipo: {url, ext}} }
func _buscar_en_iidb(juego: Dictionary) -> Dictionary:
	var cuerpo := {
		"title": juego.nombre,
		"artwork": "recommended",
		"slots": SLOT_IIDB.values().filter(func(s): return not _iidb_rechazados.has(s)),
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
	if r.code == 400 or r.code == 422:
		# Este iiDB no conoce algún hueco opcional: se quita uno y se repite.
		for s in SLOTS_OPCIONALES:
			if not _iidb_rechazados.has(s):
				_iidb_rechazados[s] = true
				return await _buscar_en_iidb(juego)
	_avisar_si_clave_invalida(r.code, "iiDB")
	if r.code == 429:
		return {"estado": "limite", "urls": {}}
	if not r.ok:
		return {"estado": "no_encontrado" if r.code == 404 else "error", "urls": {}}
	var datos = JSON.parse_string(r.body.get_string_from_utf8())
	if typeof(datos) != TYPE_DICTIONARY or datos.get("match", {}).get("status", "") != "matched":
		return {"estado": "no_encontrado", "urls": {}}
	var padre: Dictionary = datos.get("match", {}).get("parent", {})
	var info := {}
	for campo in ["id", "name", "year", "developer", "publisher", "primary_platform"]:
		if padre.get(campo) != null:
			info[campo] = padre[campo]
	var urls := {}
	var arte: Dictionary = datos.get("artwork", {})
	for tipo in SLOT_IIDB:
		var lista: Array = arte.get(SLOT_IIDB[tipo], [])
		if not lista.is_empty():
			urls[tipo] = {"url": str(lista[0].url), "ext": str(lista[0].get("mime_type", ""))}
	return {"estado": "ok" if not urls.is_empty() else "no_encontrado", "urls": urls, "info": info}


## Candidatas para elegir otra imagen (ficha → «Carátula»): [{url, fuente}].
## iiDB primero (todas las que tenga para ese hueco) y SteamGridDB después.
## Imágenes para elegir: primero las del repositorio de arte de Plaii (cajas e iconos, todas las
## regiones), luego libretro (caja, pantalla de título y captura) y, solo si hay clave, iiDB/SteamGridDB.
func candidatas(sistema_id: String, juego: Dictionary, tipo: String) -> Array:
	var res: Array = []
	for rel in ArteRemoto.alternativas(sistema_id, juego, tipo):
		res.append({"url": ArteRemoto.url(rel), "fuente": "Plaii · " + ("icono" if "/iconos/" in rel else "caja")})
	if _libretro_activo() and MiniaturasLibretro.tiene(sistema_id):
		for t in ["cover", "titulo", "hero"]:
			var u := await _buscar_en_libretro(sistema_id, juego, t)
			if u != "":
				res.append({"url": u, "fuente": "libretro · " + {"cover": "caja", "titulo": "título", "hero": "captura"}[t]})
	if Config.clave("iidb") != "":
		var cuerpo := {"title": juego.nombre, "artwork": "all", "slots": [SLOT_IIDB[tipo]]}
		var identidad := await _calcular_identidad(juego.ruta)
		if not identidad.is_empty():
			cuerpo["identity"] = identidad
		var cab := PackedStringArray(["X-API-Key: %s" % Config.clave("iidb"), "Accept: application/json", "Content-Type: application/json"])
		for modo in ["all", "recommended"]:
			cuerpo.artwork = modo
			await _esperar_turno_iidb()
			var r := await _http(Config.url_servicio("iidb", API_IIDB) + "/resolve", HTTPClient.METHOD_POST, cab, JSON.stringify(cuerpo))
			if r.code == 400 or r.code == 422:
				continue   # este iiDB no acepta «all»: se pide lo recomendado
			if r.ok:
				var d = JSON.parse_string(r.body.get_string_from_utf8())
				if typeof(d) == TYPE_DICTIONARY:
					for a in d.get("artwork", {}).get(SLOT_IIDB[tipo], []):
						res.append({"url": str(a.url), "fuente": "iiDB"})
			break
	if Config.clave("steamgriddb") != "":
		var base := Config.url_servicio("steamgriddb", API_STEAMGRIDDB)
		var cab := PackedStringArray(["Authorization: Bearer %s" % Config.clave("steamgriddb")])
		var r := await _http(base + "/search/autocomplete/" + juego.nombre.uri_encode(), HTTPClient.METHOD_GET, cab, "")
		var d = JSON.parse_string(r.body.get_string_from_utf8()) if r.ok else null
		if typeof(d) == TYPE_DICTIONARY and not d.get("data", []).is_empty():
			var id := int(d.data[0].id)
			var ruta: String = {"cover": "/grids/game/%d?dimensions=600x900&types=static", "icon": "/icons/game/%d", "hero": "/heroes/game/%d?types=static"}[tipo] % id
			r = await _http(base + ruta, HTTPClient.METHOD_GET, cab, "")
			d = JSON.parse_string(r.body.get_string_from_utf8()) if r.ok else null
			if typeof(d) == TYPE_DICTIONARY:
				for a in d.get("data", []).slice(0, 16):
					res.append({"url": str(a.url), "fuente": "SteamGridDB"})
	return res


## Descarga una imagen (para las miniaturas del selector). null si falla.
func bajar_imagen(url: String) -> Image:
	var d := await _http(url, HTTPClient.METHOD_GET, PackedStringArray(), "")
	if not d.ok:
		return null
	var img := Image.new()
	for f in [img.load_png_from_buffer, img.load_jpg_from_buffer, img.load_webp_from_buffer]:
		if f.call(d.body) == OK:
			return img
	return null


## Guarda la imagen elegida (sustituye a la que hubiera, en el NAS si se usa) y la muestra ya.
func elegir(sistema_id: String, juego: Dictionary, tipo: String, url: String) -> bool:
	var d := await _http(url, HTTPClient.METHOD_GET, PackedStringArray(), "")
	if not d.ok:
		return false
	for carpeta in _carpetas_juego(sistema_id, juego):
		for ext in EXTENSIONES:
			var vieja := carpeta.path_join("%s.%s" % [tipo, ext])
			if FileAccess.file_exists(vieja):
				DirAccess.remove_absolute(vieja)
				_refrescar_listados()
	var ruta := _guardar(sistema_id, juego, tipo, _extension(url, ""), d.body)
	if ruta == "":
		return false
	_marcar_a_mano(ruta, tipo)
	var clave := clave_de(sistema_id, juego, tipo)
	_texturas.erase(clave)
	_sin_caratula.erase(_base_de(sistema_id, juego) + "#" + tipo)
	_pedidas[clave] = true
	if tipo in ["icon", "cover"]:
		var ci := clave_de(sistema_id, juego, "icon")
		_texturas.erase(ci)
		_pedidas[ci] = true
		_cargar_icono(ci, sistema_id, juego, false)
	if tipo != "icon":
		_cargar(clave, ruta, tipo)
	return true


## Una imagen del disco (p. ej. una captura de la Galería) como fondo («hero») o icono del juego.
func usar_archivo(sistema_id: String, juego: Dictionary, tipo: String, origen: String) -> bool:
	var datos := FileAccess.get_file_as_bytes(origen)
	if datos.is_empty():
		return false
	for carpeta in _carpetas_juego(sistema_id, juego):
		for ext in EXTENSIONES:
			var vieja := carpeta.path_join("%s.%s" % [tipo, ext])
			if FileAccess.file_exists(vieja):
				DirAccess.remove_absolute(vieja)
				_refrescar_listados()
	var ruta := _guardar(sistema_id, juego, tipo, origen.get_extension().to_lower(), datos)
	if ruta == "":
		return false
	_marcar_a_mano(ruta, tipo)
	var clave := clave_de(sistema_id, juego, tipo)
	_texturas.erase(clave)
	_sin_caratula.erase(_base_de(sistema_id, juego) + "#" + tipo)
	_pedidas[clave] = true
	if tipo in ["icon", "cover"]:
		var ci := clave_de(sistema_id, juego, "icon")
		_texturas.erase(ci)
		_pedidas[ci] = true
		_cargar_icono(ci, sistema_id, juego, false)
	if tipo != "icon":
		_cargar(clave, ruta, tipo)
	return true


## «Volver a identificar»: borra lo descargado de este juego y lo busca otra vez (con su nombre
## actual, que puede ser el que puso el usuario).
func reidentificar(sistema_id: String, juego: Dictionary) -> void:
	for carpeta in _carpetas_juego(sistema_id, juego):
		for tipo in ["icon", "cover", "hero"]:
			for ext in EXTENSIONES:
				var vieja := carpeta.path_join("%s.%s" % [tipo, ext])
				if FileAccess.file_exists(vieja):
					DirAccess.remove_absolute(vieja)
					_refrescar_listados()
		if FileAccess.file_exists(carpeta.path_join("info.json")):
			DirAccess.remove_absolute(carpeta.path_join("info.json"))
			_refrescar_listados()
	var base := _base_de(sistema_id, juego)
	_traducciones.erase(str(juego.get("nombre", "")))
	_series.erase(str(juego.get("ruta", "")))
	_sin_caratula.erase(base)
	for tipo in ["icon", "cover", "hero"]:
		var clave := clave_de(sistema_id, juego, tipo)
		_texturas.erase(clave)
		_pedidas.erase(clave)
		_sin_caratula.erase(base + "#" + tipo)
	_info.erase(base)
	_guardar_sin_caratula()
	pedir(sistema_id, juego, "icon")
	pedir(sistema_id, juego, "cover")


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
func _buscar_en_steamgriddb(nombre: String, tipo := "cover") -> Dictionary:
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
	var ruta := "/heroes/game/%d?types=static" % id if tipo == "hero" else "/grids/game/%d?dimensions=600x900&types=static" % id
	r = await _http(base + ruta, HTTPClient.METHOD_GET, cab, "")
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
