class_name CargaImagenes
extends RefCounted
## Carga de imágenes en segundo plano (WorkerThreadPool) con caché: nada de leer y descomprimir un
## JPG de 1920 px en el hilo principal mientras se navega. Quien pide da una clave, un trabajo que
## devuelve una Image (o null) y se ejecuta en otro hilo, y qué hacer con la textura cuando llegue.
## Si ya está en caché, la respuesta es inmediata (en la misma llamada).

const MAX_CACHE := 12   # fondos grandes: pocas en memoria

static var _cache := {}          # clave → Texture2D (o null: «no hay»)
static var _orden: Array = []
static var _esperando := {}      # clave → [Callable]


## Devuelve true si ya estaba (y se ha llamado a `listo` al momento).
static func pedir(clave: String, trabajo: Callable, listo: Callable) -> bool:
	if _cache.has(clave):
		listo.call(_cache[clave])
		return true
	if _esperando.has(clave):
		_esperando[clave].append(listo)
		return false
	_esperando[clave] = [listo]
	WorkerThreadPool.add_task(func():
		var img = trabajo.call()
		_terminado.call_deferred(clave, img))
	return false


static func en_cache(clave: String) -> bool:
	return _cache.has(clave)


static func textura(clave: String) -> Texture2D:
	return _cache.get(clave)


static func olvidar() -> void:
	_cache.clear()
	_orden.clear()


static func _terminado(clave: String, img: Variant) -> void:
	var tex: Texture2D = null
	if img is Image and not (img as Image).is_empty():
		tex = ImageTexture.create_from_image(img)
	_cache[clave] = tex
	_orden.append(clave)
	if _orden.size() > MAX_CACHE:
		_cache.erase(_orden.pop_front())
	for f in _esperando.get(clave, []):
		if f.is_valid():
			f.call(tex)
	_esperando.erase(clave)


## Lee una imagen de disco y la reduce a `max_lado` (en el hilo que la llame).
static func leer(ruta: String, max_lado := 1920) -> Image:
	if ruta == "" or not FileAccess.file_exists(ruta):
		return null
	var img := Image.load_from_file(ruta)
	if img == null or img.is_empty():
		return null
	var m := maxi(img.get_width(), img.get_height())
	if m > max_lado:
		var e := float(max_lado) / m
		img.resize(maxi(1, int(img.get_width() * e)), maxi(1, int(img.get_height() * e)), Image.INTERPOLATE_BILINEAR)
	return img
