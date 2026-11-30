class_name DetalleLogro
extends Control
## Detalle de un logro: insignia grande, descripción, puntos, cuándo se consiguió (y en qué modo)
## o lo que falta, y lo raro que es (con la API web). ◀▶ pasa al anterior/siguiente · B cierra.

var app: Node
var lista: Array
var indice := 0
var juego_titulo := ""
var _caja: VBoxContainer
var _insignia: TextureRect


func _init(p_app: Node, p_lista: Array, p_indice: int, p_juego := "") -> void:
	app = p_app
	lista = p_lista
	indice = p_indice
	juego_titulo = p_juego
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 20
	var velo := ColorRect.new()
	velo.color = Tema.velo()
	velo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(velo)
	Tema.clicable(velo, cerrar)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(PRESET_FULL_RECT)
	centro.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(centro)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 28, 18, 0, Tema.FAVORITO, 26))
	panel.custom_minimum_size = Vector2(620, 0)
	centro.add_child(panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	panel.add_child(h)
	_insignia = TextureRect.new()
	_insignia.custom_minimum_size = Vector2(128, 128)
	_insignia.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_insignia.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_insignia.size_flags_vertical = SIZE_SHRINK_BEGIN
	h.add_child(_insignia)
	_caja = VBoxContainer.new()
	_caja.size_flags_horizontal = SIZE_EXPAND_FILL
	_caja.add_theme_constant_override("separation", 8)
	h.add_child(_caja)
	_pintar()


func _pintar() -> void:
	for c in _caja.get_children():
		c.queue_free()
	var l: Dictionary = lista[indice]
	var hecho: bool = l.get("desbloqueado", false)
	_insignia.texture = null
	_insignia.modulate = Color.WHITE if hecho else Color(1, 1, 1, 0.75)
	app.logros.insignia(str(l.get("insignia" if hecho else "insignia_bloqueada", "")), func(t): if is_instance_valid(_insignia): _insignia.texture = t)
	var cab := Tema.etiqueta(13, Tema.TEXTO_SUAVE, true)
	cab.text = "%s · LOGRO %d DE %d" % [juego_titulo.to_upper(), indice + 1, lista.size()]
	_caja.add_child(cab)
	var t := Tema.etiqueta(24, Tema.TEXTO, true)
	t.text = str(l.get("titulo", ""))
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caja.add_child(t)
	var d := Tema.etiqueta(17, Tema.TEXTO)
	d.text = str(l.get("descripcion", ""))
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caja.add_child(d)
	var datos: Array = []
	if l.has("puntos"):
		datos.append("%d puntos" % int(l.puntos))
	match str(l.get("tipo", "")):
		"progression": datos.append("de progreso")
		"win_condition": datos.append("de final del juego")
		"missable": datos.append("¡se puede perder!")
	if l.has("rareza"):
		datos.append("lo tiene el %s de los jugadores" % l.rareza)
	if not datos.is_empty():
		var dl := Tema.etiqueta(15, Tema.TEXTO_SUAVE, true)
		dl.text = " · ".join(datos)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_caja.add_child(dl)
	var e := Tema.etiqueta(17, Tema.FAVORITO if hecho else Tema.ACENTO, true)
	if hecho:
		var f := int(l.get("fecha", 0))
		e.text = "Conseguido" + ((" el " + _fecha(f)) if f > 0 else "") + (" · hardcore" if l.get("hardcore", false) else "")
	elif str(l.get("progreso", "")) != "":
		e.text = "Aún no · progreso %s" % l.progreso
	else:
		e.text = "Aún no conseguido"
	_caja.add_child(e)
	var pie := Tema.etiqueta(13, Tema.TEXTO_TENUE, true)
	pie.text = "◀ ▶ otros logros · B cerrar"
	_caja.add_child(pie)


static func _fecha(unix: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(unix + int(Time.get_time_zone_from_system().get("bias", 0)) * 60)
	return "%02d/%02d/%d a las %02d:%02d" % [d.day, d.month, d.year, d.hour, d.minute]


func cerrar() -> void:
	app.cerrar_modal(self)
	queue_free()


func titulo() -> String:
	return "Logro"


func ayuda() -> Array:
	return [["B", "Cerrar"]]


func ocupado() -> bool:
	return false


func mover(dir: Vector2i) -> void:
	var paso := dir.x if dir.x != 0 else dir.y
	if paso != 0:
		indice = wrapi(indice + paso, 0, lista.size())
		_pintar()


func rueda(paso: int) -> void:
	mover(Vector2i(paso, 0))


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
		cerrar()
