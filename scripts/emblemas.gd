class_name Emblemas
## Emblemas propios de cada consola (dibujos genéricos de Plaii: portátil, de dos pantallas, mando,
## disco, recreativa, PC) y la «medalla» que se pone en la esquina de cada carátula para saber de
## qué consola es sin depender del logo de la caja. Sin logos de marcas.
## Cada perfil puede usar sus propias imágenes: <biblioteca>/temas/sistemas/<id>.png (o .jpg/.webp).

const GLIFO := {
	"gb": "sis_portatil_v", "gbc": "sis_portatil_v",
	"gba": "sis_portatil_h", "gg": "sis_portatil_h", "psp": "sis_portatil_h",
	"nds": "sis_doble", "3ds": "sis_doble",
	"nes": "sis_mando_clasico", "snes": "sis_mando_clasico", "md": "sis_mando_clasico",
	"ms": "sis_mando_clasico", "pce": "sis_mando_clasico",
	"n64": "sis_mando_moderno", "gc": "sis_mando_moderno", "wiiu": "sis_mando_moderno", "switch": "sis_mando_moderno", "switch2": "sis_mando_moderno",
	"xbox": "sis_mando_moderno", "xbox360": "sis_mando_moderno", "xboxone": "sis_mando_moderno", "xboxseries": "sis_mando_moderno",
	"ps4": "sis_cd", "ps5": "sis_cd",
	"wii": "sis_mando_vertical",
	"ps1": "sis_cd", "psx": "sis_cd", "ps2": "sis_cd", "ps3": "sis_cd", "pcecd": "sis_cd", "saturn": "sis_cd", "dc": "sis_cd",
	"arcade": "sis_arcade", "neogeo": "sis_arcade",
	"windows": "sis_pc", "steam": "sis_pc", "epic": "sis_pc", "gog": "sis_pc",
}

static var _propias := {}   # id → Texture2D o null (ya buscada)


static func glifo(id: String) -> String:
	return GLIFO.get(id, "juegos")


## ¿Se ponen medallas en las carátulas? Ajustes → Pantalla.
static func con_medalla() -> bool:
	return str(Config.obtener(["interfaz", "medallas"], "si")) == "si"


## Icono de la consola, o null. Orden: repositorio de arte de Plaii (ArteRemoto) → <biblioteca>/temas →
## paquete incluido → iiDB. El repositorio va primero para que el arte antiguo que quedó en la biblioteca
## (paquetes importados o copiados por versiones anteriores) no lo tape; quien quiera el suyo apaga el
## repositorio en Ajustes → Pantalla.
static func imagen_propia(id: String) -> Texture2D:
	if _propias.has(id):
		return _propias[id]
	var de_iidb := str(Config.obtener(["interfaz", "arte_iidb"], "si")) == "si"
	# Primero el repositorio de arte de Plaii (manda sobre lo que hubiera en la biblioteca de antes),
	# salvo que se haya elegido a mano otro de iiDB.
	var t: Texture2D = null if de_iidb and ArtePlataforma.elegido_a_mano(id, "icono") else _cargar(ArteRemoto.ruta("sistemas", id))
	var base := PaqueteArte.dir_temas().get_base_dir()
	if t == null and base != "":
		for ext in ["png", "jpg", "webp"]:
			var r := base.path_join("temas/sistemas/%s.%s" % [id, ext])
			if FileAccess.file_exists(r):
				var img := Image.load_from_file(r)
				if img:
					t = ImageTexture.create_from_image(img)
					break
	# Si no hay propia: la incluida en Plaii, salvo que se haya elegido a mano otra de iiDB.
	if t == null and not (de_iidb and ArtePlataforma.elegido_a_mano(id, "icono")):
		t = incluida("sistemas", id)
	if t == null and de_iidb:
		t = _cargar(ArtePlataforma.ruta("icono", id))
	_propias[id] = t
	return t


static var _marcos := {}


## Marco de la consola para poner encima de las imágenes cuadradas de sus juegos, o null.
## Manda el del usuario (<biblioteca>/temas/marcos/<id>.png); si no, el de iiDB.
static func marco(id: String) -> Texture2D:
	if str(Config.obtener(["interfaz", "marcos"], "si")) != "si":
		return null
	if _marcos.has(id):
		return _marcos[id]
	var de_iidb := str(Config.obtener(["interfaz", "arte_iidb"], "si")) == "si"
	var t: Texture2D = null if de_iidb and ArtePlataforma.elegido_a_mano(id, "marco") else _cargar(ArteRemoto.ruta("marcos", id))
	var base := PaqueteArte.dir_temas().get_base_dir()
	if t == null and base != "":
		t = _cargar(base.path_join("temas/marcos/%s.png" % id))
	if t == null and not (de_iidb and ArtePlataforma.elegido_a_mano(id, "marco")):
		t = incluida("marcos", id)
	if t == null and de_iidb:
		t = _cargar(ArtePlataforma.ruta("marco", id))
	_marcos[id] = t
	return t


## Arte de consola que viene con Plaii: suelto junto al programa (<carpeta de Plaii>/incluido/…/
## <tipo>/<id>.png|jpg; así una actualización que no lo traiga no lo borra) o dentro (res://incluido/…).
## Primero el paquete completo (consolas: versiones privadas) y luego el público (consolas_publico:
## el que va en todas las versiones); entre los dos, el bajado del repositorio de arte (ArteRemoto).
## Van en carpetas distintas para que una actualización pública
## no pise el paquete completo.
const PAQUETES := ["consolas", "consolas_publico"]


static func incluida(tipo: String, id: String) -> Texture2D:
	for paquete in PAQUETES:
		# Entre el completo y el público: el descargado del repositorio de arte (ArteRemoto).
		if paquete == "consolas_publico":
			var remota := ArteRemoto.ruta(tipo, id)
			if remota != "":
				var tr := _cargar(remota)
				if tr:
					return tr
		var junto: String = OS.get_executable_path().get_base_dir().path_join("incluido").path_join(paquete)
		if not OS.has_feature("editor") and DirAccess.dir_exists_absolute(junto):
			for ext in ["png", "jpg"]:
				var t := _cargar(junto.path_join("%s/%s.%s" % [tipo, id, ext]))
				if t:
					return t
		for ext in ["png", "jpg"]:
			var r: String = "res://incluido/%s/%s/%s.%s" % [paquete, tipo, id, ext]
			if ResourceLoader.exists(r):
				return load(r) as Texture2D
	return null


## Copia a la biblioteca (<biblioteca>/temas/sistemas|marcos|heroes) el arte de consola que tiene
## este equipo. Como Plaii mira primero en la biblioteca, cualquier equipo que use la misma biblioteca
## (el NAS) lo tiene aunque su Plaii no lo traiga. Copia lo que falta y SUSTITUYE lo que copió el
## propio Plaii antes (anotado en temas/.plaii_copiado.json, o del paquete anterior: sus huellas en
## config/arte_reemplazable.json). Lo que el usuario haya puesto a mano no se toca.
## Devuelve cuántos archivos ha copiado.
static func llevar_a_biblioteca() -> int:
	var bib := str(Config.obtener(["rutas", "biblioteca"], ""))
	if bib == "" or not DirAccess.dir_exists_absolute(bib):
		return 0
	var temas := bib.path_join("temas")
	var registro_ruta := temas.path_join(".plaii_copiado.json")
	var registro := {}
	if FileAccess.file_exists(registro_ruta):
		var r = JSON.parse_string(FileAccess.get_file_as_string(registro_ruta))
		if typeof(r) == TYPE_DICTIONARY:
			registro = r
	var antiguas := {}
	var aj = JSON.parse_string(FileAccess.get_file_as_string("res://config/arte_reemplazable.json")) if FileAccess.file_exists("res://config/arte_reemplazable.json") else null
	if typeof(aj) == TYPE_DICTIONARY:
		for h in aj.get("huellas", []):
			antiguas[str(h)] = true
	var copiados := 0
	var junto := OS.get_executable_path().get_base_dir().path_join("incluido/consolas")
	for tipo in ["sistemas", "marcos", "heroes"]:
		var destino: String = temas.path_join(tipo)
		var suelto: String = junto.path_join(tipo)
		var desde_suelto: bool = not OS.has_feature("editor") and DirAccess.dir_exists_absolute(suelto)
		var archivos: Array = []
		if desde_suelto:
			for f in DirAccess.get_files_at(suelto):
				if f.get_extension().to_lower() in ["png", "jpg"]:
					archivos.append(f)
		else:
			for f in ResourceLoader.list_directory("res://incluido/consolas/" + tipo):
				if f.get_extension().to_lower() in ["png", "jpg"]:
					archivos.append(f)
		for f in archivos:
			var nombre: String = f.get_basename()
			var existente := _existente(destino, nombre)
			if existente != "":
				var h := FileAccess.get_sha256(existente)
				var clave: String = tipo + "/" + existente.get_file()
				var es_nuestra: bool = antiguas.has(h) or str(registro.get(clave, "")) == h
				if not es_nuestra:
					continue   # la puso el usuario
				if desde_suelto and FileAccess.get_sha256(suelto.path_join(f)) == h:
					continue   # ya es la misma
				if not desde_suelto and not antiguas.has(h):
					continue   # (editor) ya la copió este mecanismo
			DirAccess.make_dir_recursive_absolute(destino)
			# Fuera la versión anterior (puede tener otra extensión: .jpg / .png).
			if existente != "" and existente.get_file() != f:
				DirAccess.remove_absolute(existente)
				registro.erase(tipo + "/" + existente.get_file())
			var ok := false
			var final := destino.path_join(f)
			if desde_suelto:
				ok = DirAccess.copy_absolute(suelto.path_join(f), final) == OK
			else:
				var t := load("res://incluido/consolas/" + tipo + "/" + f) as Texture2D
				var img := t.get_image() if t else null
				final = destino.path_join(nombre + ".png")
				ok = img != null and img.save_png(final) == OK
			if ok:
				registro[tipo + "/" + final.get_file()] = FileAccess.get_sha256(final)
				copiados += 1
	if copiados > 0:
		var w := FileAccess.open(registro_ruta, FileAccess.WRITE)
		if w:
			w.store_string(JSON.stringify(registro, "  "))
	return copiados


static func _existente(carpeta: String, nombre: String) -> String:
	for ext in ["png", "jpg", "webp"]:
		var r := carpeta.path_join(nombre + "." + ext)
		if FileAccess.file_exists(r):
			return r
	return ""


## Ruta del fondo ancho de la consola (repositorio → biblioteca → incluido), o «».
## Puede ser res://… (incluido dentro de Plaii): entonces se carga con load().
static func ruta_fondo(id: String) -> String:
	var remota := ArteRemoto.ruta("heroes", id)
	if remota != "":
		return remota
	var base := PaqueteArte.dir_temas()
	for ext in ["png", "jpg", "webp"]:
		var r := base.path_join("heroes/%s.%s" % [id, ext])
		if FileAccess.file_exists(r):
			return r
	for paquete in PAQUETES:
		var junto: String = OS.get_executable_path().get_base_dir().path_join("incluido").path_join(paquete)
		for ext in ["png", "jpg"]:
			var r2 := junto.path_join("heroes/%s.%s" % [id, ext])
			if not OS.has_feature("editor") and FileAccess.file_exists(r2):
				return r2
			var r3 := "res://incluido/%s/heroes/%s.%s" % [paquete, id, ext]
			if ResourceLoader.exists(r3):
				return r3
	return ""


## Imagen (reducida a `max_lado`) de una ruta de disco o res://; se puede llamar desde otro hilo.
static func imagen_de(ruta: String, max_lado := 1920) -> Image:
	if ruta == "":
		return null
	if ruta.begins_with("res://"):
		var t := load(ruta) as Texture2D
		var img: Image = t.get_image() if t else null
		if img and img.is_compressed():
			img.decompress()
		if img and maxi(img.get_width(), img.get_height()) > max_lado:
			var e := float(max_lado) / maxi(img.get_width(), img.get_height())
			img.resize(int(img.get_width() * e), int(img.get_height() * e), Image.INTERPOLATE_BILINEAR)
		return img
	return CargaImagenes.leer(ruta, max_lado)


static var _fondos := {}


## Fondo ancho de la consola, o null. Con caché; si no está en caché se lee ahora (mejor pedir_fondo).
static func fondo(id: String) -> Texture2D:
	if _fondos.has(id):
		return _fondos[id]
	var img := imagen_de(ruta_fondo(id), 1600)
	var t: Texture2D = ImageTexture.create_from_image(img) if img else null
	_guardar_fondo(id, t)
	return t


## Fondo de la consola sin parar la interfaz: se lee en otro hilo y llega a `listo`.
static func pedir_fondo(id: String, listo: Callable) -> void:
	if _fondos.has(id):
		listo.call(_fondos[id])
		return
	var ruta := ruta_fondo(id)
	CargaImagenes.pedir("fondo:" + id, func(): return imagen_de(ruta, 1600), func(t: Texture2D):
		_guardar_fondo(id, t)
		listo.call(t))


## Como mucho 8 fondos de consola en memoria (cada uno son varios MB).
static var _orden_fondos: Array = []


static func _guardar_fondo(id: String, t: Texture2D) -> void:
	_fondos[id] = t
	_orden_fondos.erase(id)
	_orden_fondos.append(id)
	while _orden_fondos.size() > 8:
		_fondos.erase(_orden_fondos.pop_front())


## Iconos y marcos: reducidos a 512 px (se ven a 340 como mucho): menos memoria y menos tiempo.
static func _cargar(r: String) -> Texture2D:
	var _t := Tirones.t()
	var _r := __cargar_medido(r)
	Tirones.fin("leer imagen " + r.get_file(), _t)
	return _r


static func __cargar_medido(r: String) -> Texture2D:
	var img: Image = null
	_cerrojo.lock()
	var previa := _previas.has(r)
	if previa:
		img = _previas[r]
		_previas.erase(r)
	_cerrojo.unlock()
	if not previa:
		img = CargaImagenes.leer(r, 512)
	return ImageTexture.create_from_image(img) if img else null


static var _previas: Dictionary = {}   # ruta → Image ya leída en otro hilo (precargar)
static var _cerrojo := Mutex.new()


## Deja leídos los iconos y marcos de todas las consolas para que la Biblioteca no tenga que
## leerlos de disco al abrirse. Leer y reducir cada PNG (10–40 ms) se hace en otro hilo; aquí solo
## se crea la textura, una consola por fotograma.
static func precargar(arbol: SceneTree) -> void:
	for id in Config.sistemas:
		var rutas := [ArteRemoto.ruta("sistemas", id), ArteRemoto.ruta("marcos", id)]
		var tarea := WorkerThreadPool.add_task(func():
			for r in rutas:
				if r == "":
					continue
				var img := CargaImagenes.leer(r, 512)
				_cerrojo.lock()
				_previas[r] = img
				_cerrojo.unlock())
		while not WorkerThreadPool.is_task_completed(tarea):
			await arbol.process_frame
		WorkerThreadPool.wait_for_task_completion(tarea)
		imagen_propia(id)
		marco(id)
		_cerrojo.lock()
		for r in rutas:
			_previas.erase(r)   # lo que no se usó (había otra elegida a mano) no se queda en memoria
		_cerrojo.unlock()
		await arbol.process_frame


## Tras descargar arte o cambiar ajustes: se vuelven a buscar las imágenes.
static func olvidar() -> void:
	_propias.clear()
	_marcos.clear()
	_fondos.clear()
	CargaImagenes.olvidar()


static func olvidar_propias() -> void:
	olvidar()


## Degradado del color del sistema (más claro arriba a la izquierda), para el fondo del emblema.
static func degradado(id: String) -> GradientTexture2D:
	var c := Tema.color_sistema(id)
	var g := Gradient.new()
	g.set_color(0, c.lightened(0.22))
	g.set_color(1, c.darkened(0.25))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = Vector2(0, 0)
	t.fill_to = Vector2(1, 1)
	t.width = 64
	t.height = 64
	return t


## Proporción del redondeo de los iconos de consola del repositorio de arte (7,7 % del lado).
const RADIO_ICONO := 0.077


## Prepara el panel que lleva el icono de la consola. Si es una imagen (repositorio o propia), la
## forma la pone la propia imagen (ya viene redondeada): sin fondo ni recorte, y el borde de selección
## por fuera, con el mismo redondeo. Así no asoma nada por las esquinas.
static func preparar_panel(panel: Control, st: StyleBoxFlat, id: String, lado: float) -> StyleBoxFlat:
	if imagen_propia(id) != null:
		var r := int(round(lado * RADIO_ICONO))
		st.draw_center = false
		var b := st.border_width_left
		st.set_corner_radius_all(r + b)
		st.expand_margin_left = b
		st.expand_margin_right = b
		st.expand_margin_top = b
		st.expand_margin_bottom = b
		st.anti_aliasing = true
		panel.clip_children = CanvasItem.CLIP_CHILDREN_DISABLED
	return st


## Emblema a pantalla completa de un control (tarjeta de sistema): degradado, el dibujo grande y
## medio transparente a la derecha y la sigla. Si hay imagen propia, solo la imagen.
static func llenar(dentro: Control, id: String, lado: float, subtitulo := "") -> void:
	var _t := Tirones.t()
	_llenar_medido(dentro, id, lado, subtitulo)
	Tirones.fin("emblema " + id, _t)


static func _llenar_medido(dentro: Control, id: String, lado: float, subtitulo := "") -> void:
	var propia := imagen_propia(id)
	if propia:
		var tr := TextureRect.new()
		tr.texture = propia
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dentro.add_child(tr)
		return
	var fondo := TextureRect.new()
	fondo.texture = degradado(id)
	fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fondo.stretch_mode = TextureRect.STRETCH_SCALE
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dentro.add_child(fondo)
	var dibujo := Tema.icono(glifo(id), 0, Color(1, 1, 1, 0.22))
	dibujo.custom_minimum_size = Vector2.ZERO
	dibujo.position = Vector2(lado * 0.38, lado * 0.3)
	dibujo.size = Vector2(lado * 0.8, lado * 0.8)
	dentro.add_child(dibujo)
	var chico := Tema.icono(glifo(id), 0, Color.WHITE)
	chico.custom_minimum_size = Vector2.ZERO
	chico.position = Vector2(lado * 0.1, lado * 0.1)
	chico.size = Vector2(lado * 0.24, lado * 0.24)
	dentro.add_child(chico)
	var l := Tema.etiqueta(int(lado * (0.2 if Tema.sigla_sistema(id).length() <= 4 else 0.15)), Color.WHITE, true)
	l.text = Tema.sigla_sistema(id)
	l.position = Vector2(lado * 0.1, lado * 0.5)
	l.size = Vector2(lado * 0.85, lado * 0.3)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dentro.add_child(l)
	if subtitulo != "":
		var s := Tema.etiqueta(int(maxf(11, lado * 0.075)), Color(1, 1, 1, 0.85))
		s.text = subtitulo
		s.position = Vector2(lado * 0.1, lado * 0.76)
		s.size = Vector2(lado * 0.85, lado * 0.15)
		s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dentro.add_child(s)


## Medalla pequeña (color del sistema, dibujo y sigla) para la esquina de una carátula.
static func medalla(id: String, alto := 24.0) -> PanelContainer:
	var p := PanelContainer.new()
	var st := Tema.caja(Tema.color_sistema(id), int(alto / 2), 3)
	st.content_margin_left = alto * 0.28
	st.content_margin_right = alto * 0.36
	st.content_margin_top = 2
	st.content_margin_bottom = 2
	st.border_color = Color(1, 1, 1, 0.9)
	st.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", st)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	var ic := Tema.icono(glifo(id), int(alto * 0.62), Color.WHITE)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var l := Tema.etiqueta(int(alto * 0.5), Color.WHITE, true)
	l.text = Tema.sigla_sistema(id)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	return p
