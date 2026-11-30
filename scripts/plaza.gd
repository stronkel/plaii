class_name Plaza
extends Control
## La Plaza: los dibujos e ilustraciones de los perfiles de esta biblioteca (en el NAS, los ven todos
## los equipos de casa). Se dibuja con el mando o el ratón (Lienzo) o se sube una imagen tuya.
## Compartir con amigos de fuera de casa irá con la capa social (Matrix), más adelante.
## ◀▶▲▼ elegir · A ver · X dibujar · Y subir imagen · Start opciones · B volver.

const COLUMNAS := 4
const ANCHO := 236
const ALTO := 177

var app: Node
var dibujos: Array = []   # [{ruta, perfil, nombre, fecha}]
var sel := 0
var _rejilla: GridContainer
var _scroll: ScrollContainer
var _celdas: Array = []
var _titulo: Label
var _grande: TextureRect


static func dir_base() -> String:
	var bib := str(Config.obtener(["rutas", "biblioteca"], ""))
	return bib.path_join("plaza") if bib != "" and DirAccess.dir_exists_absolute(bib) else ProjectSettings.globalize_path("user://plaza")


static func todos() -> Array:
	var res: Array = []
	var base := dir_base()
	if not DirAccess.dir_exists_absolute(base):
		return res
	var nombres := {}
	for p in Perfiles.lista:
		nombres[str(p.id)] = str(p.nombre)
	for pid in DirAccess.get_directories_at(base):
		for f in DirAccess.get_files_at(base.path_join(pid)):
			if f.get_extension().to_lower() in ["png", "jpg", "webp"]:
				var r := base.path_join(pid).path_join(f)
				res.append({"ruta": r, "perfil": pid, "nombre": nombres.get(pid, pid), "fecha": FileAccess.get_modified_time(r)})
	res.sort_custom(func(a, b): return a.fecha > b.fecha)
	return res


static func resumen() -> String:
	var t := todos()
	if t.is_empty():
		return "Dibuja algo para la familia"
	return "%d %s · el último de %s" % [t.size(), "dibujo" if t.size() == 1 else "dibujos", t[0].nombre]


## Guarda una imagen en la carpeta del perfil actual. Devuelve la ruta.
static func publicar(img: Image) -> String:
	var dir := dir_base().path_join(str(Perfiles.actual.get("id", "perfil")))
	DirAccess.make_dir_recursive_absolute(dir)
	var r := dir.path_join(Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_") + ".png")
	return r if img.save_png(r) == OK else ""


func _init(p_app: Node) -> void:
	app = p_app
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 20
	var velo := ColorRect.new()
	velo.color = Tema.velo()
	velo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(velo)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 28, 18, 0, Color("#c2448f"), 22))
	panel.set_anchors_preset(PRESET_FULL_RECT)
	panel.offset_left = 60
	panel.offset_right = -60
	panel.offset_top = 60
	panel.offset_bottom = -80
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	_titulo = Tema.etiqueta(24, Tema.TEXTO, true)
	col.add_child(_titulo)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	var centro := CenterContainer.new()
	centro.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.add_child(centro)
	_rejilla = GridContainer.new()
	_rejilla.columns = COLUMNAS
	_rejilla.add_theme_constant_override("h_separation", 16)
	_rejilla.add_theme_constant_override("v_separation", 16)
	centro.add_child(_rejilla)
	_grande = TextureRect.new()
	_grande.set_anchors_preset(PRESET_FULL_RECT)
	_grande.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_grande.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_grande.visible = false
	_grande.z_index = 2
	add_child(_grande)
	recargar()


func recargar() -> void:
	dibujos = todos()
	sel = clampi(sel, 0, maxi(dibujos.size() - 1, 0))
	for c in _celdas:
		c.queue_free()
	_celdas.clear()
	_titulo.text = "La Plaza · %d %s de la familia" % [dibujos.size(), "dibujo" if dibujos.size() == 1 else "dibujos"]
	if dibujos.is_empty():
		var v := Tema.etiqueta(18, Tema.TEXTO_SUAVE, true)
		v.text = "Aún no hay dibujos. X para dibujar con el mando o el ratón, Y para subir una ilustración tuya."
		_rejilla.add_child(v)
		_celdas.append(v)
		return
	for i in dibujos.size():
		var d: Dictionary = dibujos[i]
		var v := VBoxContainer.new()
		var marco := PanelContainer.new()
		marco.custom_minimum_size = Vector2(ANCHO, ALTO)
		marco.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		marco.mouse_filter = MOUSE_FILTER_IGNORE
		var img := TextureRect.new()
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.mouse_filter = MOUSE_FILTER_IGNORE
		var im := Image.load_from_file(d.ruta)
		if im:
			img.texture = ImageTexture.create_from_image(im)
		marco.add_child(img)
		v.add_child(marco)
		var pie := Tema.etiqueta(14, Tema.TEXTO_SUAVE, true)
		pie.text = str(d.nombre)
		pie.mouse_filter = MOUSE_FILTER_IGNORE
		v.add_child(pie)
		var k := i
		Tema.clicable(v, func():
			if sel == k:
				_ver()
			else:
				sel = k
				_marcar())
		_rejilla.add_child(v)
		_celdas.append(v)
	_marcar()


func _marcar() -> void:
	for i in _celdas.size():
		if _celdas[i] is VBoxContainer:
			var s := Tema.caja(Color.WHITE, 16, 8 if i == sel else 2)
			if i == sel:
				s.border_color = Color("#c2448f")
				s.set_border_width_all(5)
			_celdas[i].get_child(0).add_theme_stylebox_override("panel", s)
	if sel < _celdas.size():
		_scroll.ensure_control_visible.call_deferred(_celdas[sel])


func _ver() -> void:
	if sel >= dibujos.size():
		return
	var im := Image.load_from_file(dibujos[sel].ruta)
	if im:
		_grande.texture = ImageTexture.create_from_image(im)
		_grande.visible = true


func _dibujar() -> void:
	var l := EstudioDibujo.new(app)
	l.publicado.connect(func(): if is_inside_tree(): recargar())
	app.abrir_modal(l)


func _subir() -> void:
	app.elegir_carpeta("Imagen para la Plaza", OS.get_system_dir(OS.SYSTEM_DIR_PICTURES), func(ruta: String):
		var im := Image.load_from_file(ruta)
		if im == null:
			app.mostrar_estado("No se pudo leer esa imagen.", true)
			return
		if im.get_width() > 1280:
			im.resize(1280, int(1280.0 * im.get_height() / im.get_width()))
		Plaza.publicar(im)
		app.mostrar_estado("Publicada en la Plaza.")
		if is_inside_tree():
			recargar(), "archivo", PackedStringArray(["png", "jpg", "jpeg", "webp"]))


func _opciones() -> void:
	if sel >= dibujos.size():
		return
	var d: Dictionary = dibujos[sel]
	if Perfiles.poner_foto(Perfiles.actual, d.ruta):
		app._pintar_avatar()
		app.mostrar_estado("Ahora es tu foto de perfil. (Para borrar un dibujo tuyo: View)")


func cerrar() -> void:
	app.cerrar_modal(self)
	queue_free()
	if app.secciones[app.INICIO].has_method("refrescar"):
		app.secciones[app.INICIO].refrescar()


func titulo() -> String:
	return "La Plaza"


func ayuda() -> Array:
	return [["B", "Volver"], ["X", "Dibujar"], ["Y", "Subir imagen"], ["Start", "Foto de perfil"], ["View", "Borrar (tuyo)"], ["A", "Ver"]]


func ocupado() -> bool:
	return false


func rueda(paso: int) -> void:
	mover(Vector2i(0, paso))


func mover(d: Vector2i) -> void:
	if _grande.visible or dibujos.is_empty():
		return
	sel = clampi(sel + d.x + d.y * COLUMNAS, 0, dibujos.size() - 1)
	_marcar()


func entrada(event: InputEvent) -> void:
	if _grande.visible:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
			_grande.visible = false
		return
	if event.is_action_pressed("ui_cancel"):
		cerrar()
	elif event.is_action_pressed("ui_accept"):
		_ver()
	elif event.is_action_pressed("accion_x"):
		_dibujar()
	elif event.is_action_pressed("accion_y"):
		_subir()
	elif event.is_action_pressed("filtro"):
		_opciones()
	elif event.is_action_pressed("reescanear") and sel < dibujos.size() and dibujos[sel].perfil == str(Perfiles.actual.get("id", "")):
		OS.move_to_trash(ProjectSettings.globalize_path(dibujos[sel].ruta))
		app.mostrar_estado("Dibujo borrado (está en la papelera).")
		recargar()
