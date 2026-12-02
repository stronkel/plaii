class_name EditorArte
extends Control
## Encuadre del arte de una tarjeta de Inicio: eliges la imagen (caja, fondo, icono, banner o una
## captura tuya) y la parte que se ve, con el marco que tiene la forma exacta de la tarjeta.
## Se guarda en la carpeta del juego (NAS si lo hay): la ven todos los equipos.
## Cruceta/stick mueve · LT/RT zoom · LB/RB otra imagen · X encuadre automático · Y quitar el tuyo ·
## A guardar · B cancelar.

signal guardado

const PASO := 0.04

var app: Node
var sistema_id: String
var juego: Dictionary
var nombre: String
var proporcion := 1.0
var fuentes: Array = []       # [{texto, ruta}]
var actual := 0
var _img: Image
var _tex: Texture2D
var _centro := Vector2(0.5, 0.5)   # centro del marco, en fracción de la imagen
var _zoom := 1.0                   # 1 = el marco más grande que cabe
var _area: Control
var _vista: TextureRect
var _velos: Array = []
var _marco: Panel
var _rotulo: Label


func _init(p_app: Node, p_sistema: String, p_juego: Dictionary, p_nombre: String, p_proporcion: float) -> void:
	app = p_app
	sistema_id = p_sistema
	juego = p_juego
	nombre = p_nombre
	proporcion = maxf(0.2, p_proporcion)
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 22
	var fondo := ColorRect.new()
	fondo.color = Color(0.06, 0.07, 0.1, 0.94)
	fondo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(fondo)
	var col := VBoxContainer.new()
	col.set_anchors_preset(PRESET_FULL_RECT)
	col.offset_left = 60
	col.offset_right = -60
	col.offset_top = 30
	col.offset_bottom = -96
	col.add_theme_constant_override("separation", 12)
	add_child(col)
	var t := Tema.etiqueta(24, Color.WHITE, true)
	t.text = "Encuadre de «%s»" % str(juego.get("nombre", ""))
	col.add_child(t)
	_rotulo = Tema.etiqueta(15, Color(1, 1, 1, 0.75), true)
	col.add_child(_rotulo)
	_area = Control.new()
	_area.size_flags_vertical = SIZE_EXPAND_FILL
	_area.clip_contents = true
	_area.resized.connect(_pintar)
	col.add_child(_area)
	_vista = TextureRect.new()
	_vista.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vista.stretch_mode = TextureRect.STRETCH_SCALE
	_vista.mouse_filter = MOUSE_FILTER_IGNORE
	_area.add_child(_vista)
	for i in 4:
		var v := ColorRect.new()
		v.color = Color(0, 0, 0, 0.6)
		v.mouse_filter = MOUSE_FILTER_IGNORE
		_area.add_child(v)
		_velos.append(v)
	_marco = Panel.new()
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.border_color = Color.WHITE
	s.set_border_width_all(3)
	s.set_corner_radius_all(14)
	_marco.add_theme_stylebox_override("panel", s)
	_marco.mouse_filter = MOUSE_FILTER_IGNORE
	_area.add_child(_marco)
	_buscar_fuentes()
	_cargar(0)


func _buscar_fuentes() -> void:
	# Todas las imágenes que tiene el juego: las del repositorio de arte de Plaii primero y luego las
	# de antes (libretro, iiDB…), sin repetir.
	var vistas := {}
	for par in [["hero_plaii", "Banner (Plaii)"], ["cover_plaii", "Caja (Plaii)"], ["icono_plaii", "Icono (Plaii)"],
			["banner", "Banner"], ["hero", "Fondo"], ["cover", "Caja"], ["icon", "Icono"], ["titulo", "Pantalla de título"]]:
		var r: String = app.medios._archivo_crudo(sistema_id, juego, par[0])
		if r != "" and not vistas.has(r):
			vistas[r] = true
			fuentes.append({"texto": par[1], "ruta": ProjectSettings.globalize_path(r)})
	for c in SeccionGaleria.capturas_de(sistema_id, juego).slice(0, 8):
		if str(c.ruta).get_extension().to_lower() in ["png", "jpg", "jpeg", "webp"]:
			fuentes.append({"texto": "Captura", "ruta": str(c.ruta)})


func _cargar(i: int) -> void:
	if fuentes.is_empty():
		_rotulo.text = "Este juego aún no tiene imágenes: se bajan solas al verlo, o haz capturas mientras juegas."
		return
	actual = wrapi(i, 0, fuentes.size())
	_img = Image.load_from_file(str(fuentes[actual].ruta))
	if _img == null:
		_tex = null
	else:
		if _img.is_compressed():
			_img.decompress()
		_tex = ImageTexture.create_from_image(_img)
	_vista.texture = _tex
	_automatico()


func _automatico() -> void:
	_centro = Vector2(0.5, 0.5)
	_zoom = 1.0
	_pintar()


## Tamaño del marco en píxeles de la imagen (lo más grande que cabe, por el zoom).
func _marco_px() -> Vector2:
	if _img == null:
		return Vector2.ONE
	var iw := float(_img.get_width())
	var ih := float(_img.get_height())
	var w := iw
	var h := w / proporcion
	if h > ih:
		h = ih
		w = h * proporcion
	return Vector2(w, h) / _zoom


func _pintar() -> void:
	var nf := fuentes.size()
	if nf > 0:
		_rotulo.text = "%s (%d de %d) · LB/RB otra imagen · View subir la tuya · LT/RT zoom · X automático · Y quitar el tuyo · A guardar · B cancelar" % [fuentes[actual].texto, actual + 1, nf]
	if _img == null or _area.size.x < 10:
		return
	var iw := float(_img.get_width())
	var ih := float(_img.get_height())
	var esc := minf(_area.size.x / iw, _area.size.y / ih)
	var mostrado := Vector2(iw, ih) * esc
	var o := (_area.size - mostrado) / 2.0
	_vista.position = o
	_vista.size = mostrado
	var m := _marco_px()
	# El marco no se sale de la imagen.
	var mitad := m / 2.0
	var c := Vector2(clampf(_centro.x * iw, mitad.x, iw - mitad.x), clampf(_centro.y * ih, mitad.y, ih - mitad.y))
	_centro = Vector2(c.x / iw, c.y / ih)
	var r := Rect2(o + (c - mitad) * esc, m * esc)
	_marco.position = r.position
	_marco.size = r.size
	var a := _area.size
	_velos[0].position = Vector2.ZERO
	_velos[0].size = Vector2(a.x, r.position.y)
	_velos[1].position = Vector2(0, r.end.y)
	_velos[1].size = Vector2(a.x, a.y - r.end.y)
	_velos[2].position = Vector2(0, r.position.y)
	_velos[2].size = Vector2(r.position.x, r.size.y)
	_velos[3].position = Vector2(r.end.x, r.position.y)
	_velos[3].size = Vector2(a.x - r.end.x, r.size.y)


func _guardar() -> void:
	if _img == null:
		return
	var m := _marco_px()
	var iw := float(_img.get_width())
	var ih := float(_img.get_height())
	var esquina := Vector2(_centro.x * iw, _centro.y * ih) - m / 2.0
	var region := Rect2i(Vector2i(esquina.round()), Vector2i(m.round()))
	region = region.intersection(Rect2i(0, 0, _img.get_width(), _img.get_height()))
	if region.size.x < 8 or region.size.y < 8:
		return
	var recorte := _img.get_region(region)
	if recorte.get_width() > 1280:
		recorte.resize(1280, maxi(1, int(1280.0 * recorte.get_height() / recorte.get_width())), Image.INTERPOLATE_LANCZOS)
	if app.medios.guardar_arte_propio(sistema_id, juego, nombre, recorte):
		app.mostrar_estado("Encuadre guardado.")
		guardado.emit()
		cerrar()
	else:
		app.mostrar_estado("No se pudo guardar el encuadre.", true)


func _quitar_propio() -> void:
	var r: String = app.medios.arte_propio(sistema_id, juego, nombre)
	if r != "":
		DirAccess.remove_absolute(r)
		app.mostrar_estado("Quitado: vuelve el arte automático.")
		guardado.emit()
	cerrar()


func cerrar() -> void:
	app.cerrar_modal(self)
	queue_free()


# ---------- Interfaz de ventana para App ----------

func titulo() -> String:
	return "Encuadre"


## Una imagen del equipo (o del USB) como fuente más; luego se encuadra y se guarda como las demás.
func _subir() -> void:
	var al_elegir := func(ruta: String):
		fuentes.append({"texto": "Tuya · " + ruta.get_file(), "ruta": ruta})
		_cargar(fuentes.size() - 1)
	app.elegir_carpeta("Imagen para la tarjeta", OS.get_system_dir(OS.SYSTEM_DIR_PICTURES), al_elegir,
		"archivo", PackedStringArray(["png", "jpg", "jpeg", "webp"]))


func ayuda() -> Array:
	return [["B", "Cancelar"], ["View", "Subir la tuya"], ["X", "Automático"], ["A", "Guardar"]]


func ocupado() -> bool:
	return false


func mover(d: Vector2i) -> void:
	_centro += Vector2(d) * PASO / _zoom
	_pintar()


func rueda(paso: int) -> void:
	_zoom = clampf(_zoom * (1.1 if paso < 0 else 1.0 / 1.1), 1.0, 6.0)
	_pintar()


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		cerrar()
	elif event.is_action_pressed("ui_accept"):
		_guardar()
	elif event.is_action_pressed("accion_x"):
		_automatico()
	elif event.is_action_pressed("reescanear"):
		_subir()
	elif event.is_action_pressed("accion_y"):
		_quitar_propio()
	elif event.is_action_pressed("sistema_siguiente"):
		rueda(-1)
	elif event.is_action_pressed("sistema_anterior"):
		rueda(1)
	elif event.is_action_pressed("seccion_anterior"):
		_cargar(actual - 1)
	elif event.is_action_pressed("seccion_siguiente"):
		_cargar(actual + 1)
