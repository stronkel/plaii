class_name AjusteVentana
extends Node
## Que ninguna ventana se salga de la pantalla (la última opción se cortaba si el menú era largo o
## la pantalla baja): mete el contenido del panel en un desplazamiento, limita su alto a lo que cabe
## entre la barra de arriba y la de abajo, recoloca el panel dentro de la pantalla y lleva a la vista
## la opción elegida. Se pone con una línea: AjusteVentana.aplicar(self, panel).

const ARRIBA := 86.0      # bajo la barra de título
const ABAJO := 96.0       # sobre las pistas y el dock

var ventana: Control
var panel: Control
var scroll: ScrollContainer
var _ultima: Control


static func aplicar(p_ventana: Control, p_panel: Control) -> AjusteVentana:
	var a := AjusteVentana.new()
	a.ventana = p_ventana
	a.panel = p_panel
	p_ventana.add_child(a)
	return a


func _ready() -> void:
	if panel.get_child_count() == 0:
		return
	var contenido: Control = panel.get_child(0)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	panel.remove_child(contenido)
	scroll.add_child(contenido)
	contenido.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(scroll)
	panel.move_child(scroll, 0)


func _process(_d: float) -> void:
	if scroll == null or not is_instance_valid(panel):
		return
	var vp := panel.get_viewport_rect().size
	var margen := 0.0
	var sb := panel.get_theme_stylebox("panel")
	if sb:
		margen = sb.get_minimum_size().y
	var maximo := maxf(vp.y - ARRIBA - ABAJO - margen, 120.0)
	var contenido: Control = scroll.get_child(0) if scroll.get_child_count() > 0 else null
	if contenido == null:
		return
	var alto := minf(contenido.get_combined_minimum_size().y, maximo)
	if absf(scroll.custom_minimum_size.y - alto) > 0.5:
		scroll.custom_minimum_size.y = alto
		panel.reset_size()
	# Dentro de la pantalla, entre las dos barras.
	var g := panel.global_position
	var y := clampf(g.y, ARRIBA, maxf(ARRIBA, vp.y - ABAJO - panel.size.y))
	if absf(y - g.y) > 0.5:
		panel.global_position = Vector2(g.x, y)
	# La opción elegida, siempre a la vista.
	var elegida := _elegida()
	if elegida and elegida != _ultima and scroll.is_ancestor_of(elegida):
		_ultima = elegida
		if ventana.get("sel") == 0:
			scroll.scroll_vertical = 0   # la primera: arriba del todo (con el título a la vista)
		else:
			scroll.ensure_control_visible(elegida)


## La opción elegida de la ventana, venga como venga guardada (filas[sel].panel, _paneles[sel]…).
func _elegida() -> Control:
	var sel = ventana.get("sel")
	if typeof(sel) != TYPE_INT:
		return null
	for nombre in ["filas", "_paneles", "_botones", "_items"]:
		var lista = ventana.get(nombre)
		if typeof(lista) != TYPE_ARRAY or sel < 0 or sel >= lista.size():
			continue
		var e = lista[sel]
		if e is Control and is_instance_valid(e):
			return e
		if typeof(e) == TYPE_DICTIONARY and e.get("panel") is Control and is_instance_valid(e.panel):
			return e.panel
	return null
