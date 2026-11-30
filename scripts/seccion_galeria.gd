class_name SeccionGaleria
extends Seccion
## Galería: capturas de los juegos integrados, de la más reciente a la más antigua.
## ▲▼◀▶ elegir · A ver a pantalla completa (allí ◀▶ pasa, Y borra) · Start opciones · B Inicio.

const COLUMNAS := 4
const ANCHO := 268
const ALTO := 178

var capturas: Array = []      # [{ruta, sistema, juego, fecha}]
var seleccion := 0
var _scroll: ScrollContainer
var _rejilla: GridContainer
var _celdas: Array = []
var _vacio: Label
var _texturas: Dictionary = {}  # ruta -> Texture2D (miniatura)


func _ready() -> void:
	_scroll = ScrollContainer.new()
	_scroll.set_anchors_preset(PRESET_FULL_RECT)
	_scroll.offset_left = 40
	_scroll.offset_right = -40
	_scroll.offset_top = 8
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_child(_scroll)
	var centro := CenterContainer.new()
	centro.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.add_child(centro)
	_rejilla = GridContainer.new()
	_rejilla.columns = COLUMNAS
	_rejilla.add_theme_constant_override("h_separation", 20)
	_rejilla.add_theme_constant_override("v_separation", 18)
	centro.add_child(_rejilla)
	_vacio = Tema.etiqueta(19, Tema.TEXTO_SUAVE, true)
	_vacio.set_anchors_preset(PRESET_FULL_RECT)
	_vacio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vacio.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_vacio.text = "Aún no hay capturas.\nEn el juego: clic en el stick derecho (F12), o «Hacer captura» en el menú de pausa."
	add_child(_vacio)


func al_mostrar() -> void:
	recargar()


func titulo() -> String:
	if seleccion < capturas.size():
		return capturas[seleccion].juego
	return "Galería"


func ayuda() -> Array:
	return [["B", "Inicio"], ["Start", "Opciones"], ["A", "Ver"]] if not capturas.is_empty() else [["B", "Inicio"]]


## Capturas de un juego, de la más reciente a la más antigua: [{ruta, video}] (para la biblioteca).
static func capturas_de(sistema_id: String, juego: Dictionary) -> Array:
	var dir := Integrado.dir_capturas_juego(sistema_id, juego)
	var res: Array = []
	if not DirAccess.dir_exists_absolute(dir):
		return res
	for f in DirAccess.get_files_at(dir):
		if f.get_extension().to_lower() != "png":
			continue
		var video := ""
		if f.ends_with(".video.png"):
			video = dir.path_join(f.trim_suffix(".video.png") + ".mp4")
			if not FileAccess.file_exists(video):
				continue
		res.append({"ruta": dir.path_join(f), "video": video, "fecha": FileAccess.get_modified_time(dir.path_join(f))})
	res.sort_custom(func(a, b): return a.fecha > b.fecha)
	return res


## Busca las capturas: <capturas>/<sistema>/<juego>/*.png
func recargar() -> void:
	var lista: Array = []
	var base := Integrado.dir_capturas()
	if DirAccess.dir_exists_absolute(base):
		for sis in DirAccess.get_directories_at(base):
			if not Config.sistemas.has(sis):
				continue   # carpetas de otros perfiles
			for jg in DirAccess.get_directories_at(base.path_join(sis)):
				var dir := base.path_join(sis).path_join(jg)
				var marca = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("juego.json"))) if FileAccess.file_exists(dir.path_join("juego.json")) else null
				var de: Dictionary = marca if typeof(marca) == TYPE_DICTIONARY else {}
				for f in DirAccess.get_files_at(dir):
					if f.get_extension().to_lower() == "png":
						var video := ""
						if f.ends_with(".video.png"):
							video = dir.path_join(f.trim_suffix(".video.png") + ".mp4")
							if not FileAccess.file_exists(video):
								continue
						lista.append({"ruta": dir.path_join(f), "sistema": sis, "juego": str(de.get("nombre", Biblioteca.limpiar_nombre(jg))), "carpeta": jg,
							"juego_ruta": str(de.get("ruta", "")), "juego_archivo": str(de.get("archivo", "")),
							"fecha": FileAccess.get_modified_time(dir.path_join(f)), "video": video})
	lista.sort_custom(func(a, b): return a.fecha > b.fecha)
	capturas = lista
	seleccion = clampi(seleccion, 0, maxi(capturas.size() - 1, 0))
	_construir()


func _construir() -> void:
	for c in _celdas:
		c.queue_free()
	_celdas.clear()
	_vacio.visible = capturas.is_empty()
	for i in capturas.size():
		var c: Dictionary = capturas[i]
		var celda := VBoxContainer.new()
		celda.add_theme_constant_override("separation", 6)
		var marco := PanelContainer.new()
		marco.custom_minimum_size = Vector2(ANCHO, ALTO)
		marco.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		var img := TextureRect.new()
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		marco.add_child(img)
		if c.get("video", "") != "":
			var play := Tema.icono("play", 54, Color(1, 1, 1, 0.9))
			play.size_flags_horizontal = SIZE_SHRINK_CENTER
			play.size_flags_vertical = SIZE_SHRINK_CENTER
			marco.add_child(play)
		celda.add_child(marco)
		var pie := Tema.etiqueta(14, Tema.TEXTO_SUAVE, true)
		var f := Time.get_datetime_dict_from_unix_time(int(c.fecha) + int(Time.get_time_zone_from_system().bias) * 60)
		pie.text = "%s · %02d/%02d %02d:%02d" % [Tema.sigla_sistema(c.sistema), f.day, f.month, f.hour, f.minute]
		celda.add_child(pie)
		# Los hijos no se quedan el clic (antes el marco lo tragaba y con ratón no se podía elegir).
		for h in [marco, img, pie]:
			h.mouse_filter = MOUSE_FILTER_IGNORE
		for h in marco.get_children():
			h.mouse_filter = MOUSE_FILTER_IGNORE
		Tema.clicable(celda, func(): _clic(i))
		_rejilla.add_child(celda)
		_celdas.append(celda)
		_miniatura(c.ruta, img)
	_marcar()


func _miniatura(ruta: String, destino: TextureRect) -> void:
	if _texturas.has(ruta):
		destino.texture = _texturas[ruta]
		return
	var resultado := {}
	var tarea := WorkerThreadPool.add_task(func(): resultado["img"] = Image.load_from_file(ruta))
	while not WorkerThreadPool.is_task_completed(tarea):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(tarea)
	if resultado.get("img") and is_instance_valid(destino):
		_texturas[ruta] = ImageTexture.create_from_image(resultado.img)
		destino.texture = _texturas[ruta]


func _marcar() -> void:
	for i in _celdas.size():
		var activa: bool = i == seleccion
		var marco: PanelContainer = _celdas[i].get_child(0)
		var s := Tema.caja(Color("#20242f"), 14, 8 if activa else 3)
		if activa:
			s.border_color = Tema.ACENTO
			s.set_border_width_all(4)
		marco.add_theme_stylebox_override("panel", s)
	if seleccion < _celdas.size():
		var fila := seleccion / COLUMNAS
		var y := fila * (ALTO + 40)
		if y < _scroll.scroll_vertical or y + ALTO + 40 > _scroll.scroll_vertical + _scroll.size.y:
			_scroll.scroll_vertical = int(y - _scroll.size.y / 2 + ALTO / 2)
	app.actualizar_ayuda()


func mover(d: Vector2i) -> void:
	if capturas.is_empty():
		return
	seleccion = clampi(seleccion + d.x + d.y * COLUMNAS, 0, capturas.size() - 1)
	_marcar()


func _clic(i: int) -> void:
	if i == seleccion:
		_abrir()
	else:
		seleccion = i
		_marcar()


func entrada(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_accept") and not capturas.is_empty():
		_abrir()
		return true
	if (event.is_action_pressed("filtro") or event.is_action_pressed("accion_y")) and not capturas.is_empty():
		app.abrir_modal(MenuCaptura.new(app, self, seleccion))
		return true
	return false


func _abrir() -> void:
	var video: String = capturas[seleccion].get("video", "")
	if video != "":
		# Vídeo: con mpv/VLC a pantalla completa (Home vuelve) o con el programa del sistema.
		if not Reproductor.encontrar().is_empty():
			app._lanzar_medio(Reproductor.abrir(video), "Vídeo", "Viendo un vídeo")
		else:
			OS.shell_open(video)
		return
	var v := VisorCaptura.new(app, self)
	app.abrir_modal(v)


## Lo usa el visor al borrar.
func borrar(i: int) -> void:
	if i >= capturas.size():
		return
	# A la papelera del sistema (se puede recuperar); el vídeo con su miniatura.
	for r in [capturas[i].ruta, capturas[i].get("video", "")]:
		if r != "" and FileAccess.file_exists(r) and OS.move_to_trash(ProjectSettings.globalize_path(r)) != OK:
			DirAccess.remove_absolute(r)
	_texturas.erase(capturas[i].ruta)
	recargar()
