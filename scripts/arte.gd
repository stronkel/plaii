class_name Arte
## Composición de los iconos cuadrados de juego (en un hilo; sin nodos ni texturas).
## rutas: {cover, icon, logo, titulo, hero} (ruta del archivo o ""). Estilos: ver Medios.ESTILOS_ICONO.
## Devuelve {imagen: Image o null, necesita_extra: bool} (necesita_extra: vendría bien el logo o la
## pantalla de título de libretro y no están).

const APAISADA := 1.18   # ancho / alto a partir del cual una caja no se recorta bien en cuadrado


static func icono(rutas: Dictionary, estilo: String, lado: int) -> Dictionary:
	var cover := _abrir(rutas.get("cover", ""), lado * 2)
	var logo := _abrir(rutas.get("logo", ""), lado * 2)
	var titulo := _abrir(rutas.get("titulo", ""), lado * 2)
	var falta_extra := logo == null or titulo == null
	# Automático: primero lo elegido a mano o, si no, la caja del repositorio de Plaii (ya cuadrada,
	# pensada para el marco); luego el icono del repositorio. En «icono», el icono primero.
	if estilo == "auto":
		var primera := _abrir(rutas.get("primera", ""), lado * 2)
		if primera:
			var prop := float(primera.get_width()) / primera.get_height()
			if prop < 0.85:
				return {"imagen": recorte(primera, lado), "necesita_extra": false}   # caja alta: recortada
			return {"imagen": _cuadrar(primera, lado), "necesita_extra": false}
	if estilo in ["auto", "icono"]:
		var del_repo := _abrir(rutas.get("icono", ""), lado * 2)
		if del_repo:
			return {"imagen": _cuadrar(del_repo, lado), "necesita_extra": false}
	match estilo:
		"icono":
			var ic := _abrir(rutas.get("icon", ""), lado * 2)
			if ic:
				return {"imagen": _cuadrar(ic, lado), "necesita_extra": false}
		"caja":
			if cover:
				return {"imagen": Medios.icono_cuadrado(cover, lado), "necesita_extra": false}
		"logo":
			if logo:
				return {"imagen": con_logo(logo, _fondo_para_logo(rutas, titulo, cover, lado), lado), "necesita_extra": false}
		"titulo":
			if titulo:
				return {"imagen": pantalla(titulo, lado), "necesita_extra": false}
	# Automático (y lo que no se pudo con el estilo elegido).
	var pide := estilo in ["logo", "titulo"] and falta_extra
	if cover:
		if float(cover.get_width()) / cover.get_height() <= APAISADA:
			return {"imagen": recorte(cover, lado), "necesita_extra": pide}
		# Caja apaisada (SNES, N64…): recortada perdería el título y el personaje.
		if logo:
			return {"imagen": con_logo(logo, _fondo_para_logo(rutas, titulo, cover, lado), lado), "necesita_extra": false}
		if titulo:
			return {"imagen": pantalla(titulo, lado), "necesita_extra": logo == null}
		return {"imagen": Medios.icono_cuadrado(cover, lado), "necesita_extra": true}
	var ic2 := _abrir(rutas.get("icon", ""), lado * 2)
	if ic2:
		return {"imagen": _cuadrar(ic2, lado), "necesita_extra": pide}
	if logo:
		return {"imagen": con_logo(logo, _fondo_para_logo(rutas, titulo, null, lado), lado), "necesita_extra": false}
	if titulo:
		return {"imagen": pantalla(titulo, lado), "necesita_extra": false}
	return {"imagen": null, "necesita_extra": true}


static func _abrir(ruta: String, maximo: int) -> Image:
	if ruta == "" or not FileAccess.file_exists(ruta):
		return null
	var img := Image.load_from_file(ruta)
	if img == null or img.is_empty():
		return null
	img.convert(Image.FORMAT_RGBA8)
	var e := minf(1.0, float(maximo) / maxi(img.get_width(), img.get_height()))
	if e < 1.0:
		img.resize(maxi(1, int(img.get_width() * e)), maxi(1, int(img.get_height() * e)), Image.INTERPOLATE_LANCZOS)
	return img


## Cuadrado tal cual si ya lo es; si no, entero sobre su propio desenfoque.
static func _cuadrar(img: Image, lado: int) -> Image:
	var prop := float(img.get_width()) / img.get_height()
	if prop < 0.85 or prop > APAISADA:
		return Medios.icono_cuadrado(img, lado)
	img.resize(lado, lado, Image.INTERPOLATE_LANCZOS)
	return img


## La imagen escalada para cubrir el cuadrado y recortada al centro.
static func recorte(img: Image, lado: int, nitido := false) -> Image:
	var im := img.duplicate() as Image
	var e := maxf(float(lado) / im.get_width(), float(lado) / im.get_height())
	im.resize(maxi(lado, int(ceil(im.get_width() * e))), maxi(lado, int(ceil(im.get_height() * e))),
		Image.INTERPOLATE_NEAREST if nitido else Image.INTERPOLATE_LANCZOS)
	return im.get_region(Rect2i((im.get_width() - lado) / 2, (im.get_height() - lado) / 2, lado, lado))


## Pantalla de título: píxeles nítidos y un velo suave abajo.
static func pantalla(titulo: Image, lado: int) -> Image:
	var im := recorte(titulo, lado, true)
	_velo(im, 0.0, 0.28)
	return im


## Logo del juego centrado sobre un fondo desenfocado y oscurecido, con sombra.
static func con_logo(logo: Image, fondo: Image, lado: int) -> Image:
	var im: Image
	if fondo:
		im = recorte(fondo, lado)
		im.resize(18, 18, Image.INTERPOLATE_BILINEAR)   # desenfoque barato: reducir y ampliar
		im.resize(lado, lado, Image.INTERPOLATE_CUBIC)
	else:
		im = Image.create(lado, lado, false, Image.FORMAT_RGBA8)
		im.fill(Color("#1d2233"))
	_velo(im, 0.12, 0.6)
	var lg := logo.duplicate() as Image
	var usado := lg.get_used_rect()
	if usado.size.x > 0 and usado.size.y > 0:
		lg = lg.get_region(usado)
	var e := minf(lado * 0.82 / lg.get_width(), lado * 0.46 / lg.get_height())
	lg.resize(maxi(1, int(lg.get_width() * e)), maxi(1, int(lg.get_height() * e)), Image.INTERPOLATE_LANCZOS)
	var pos := Vector2i((lado - lg.get_width()) / 2, int(lado * 0.52 - lg.get_height() / 2.0))
	# Sombra: la silueta del logo en negro translúcido, un poco más abajo.
	var sombra := Image.create(lg.get_width(), lg.get_height(), false, Image.FORMAT_RGBA8)
	for y in lg.get_height():
		for x in lg.get_width():
			var a := lg.get_pixel(x, y).a
			if a > 0.02:
				sombra.set_pixel(x, y, Color(0, 0, 0, a * 0.5))
	im.blend_rect(sombra, Rect2i(Vector2i.ZERO, sombra.get_size()), pos + Vector2i(0, maxi(3, lado / 64)))
	im.blend_rect(lg, Rect2i(Vector2i.ZERO, lg.get_size()), pos)
	return im


static func _fondo_para_logo(rutas: Dictionary, titulo: Image, cover: Image, lado: int) -> Image:
	var hero := _abrir(rutas.get("hero", ""), lado * 2)
	return hero if hero else (cover if cover else titulo)


## Degradado oscuro de arriba (a0) a abajo (a1).
static func _velo(im: Image, a0: float, a1: float) -> void:
	var w := im.get_width()
	var h := im.get_height()
	var capa := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		capa.fill_rect(Rect2i(0, y, w, 1), Color(0.03, 0.04, 0.08, lerpf(a0, a1, float(y) / maxi(1, h - 1))))
	im.blend_rect(capa, Rect2i(0, 0, w, h), Vector2i.ZERO)
