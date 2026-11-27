class_name Fila
extends VBoxContainer
## Fila horizontal de tarjetas con título (para Inicio). Se desplaza para mostrar la seleccionada.

const SEP := 24
const RELLENO := 16  # margen para que la tarjeta seleccionada (que crece) no se corte

var titulo: Label
var tam := Tarjeta.TAM
var tarjetas: Array = []
var seleccion := 0

var _scroll: ScrollContainer
var _caja: HBoxContainer
var _tween: Tween


func _init(texto: String, p_tam: Vector2 = Tarjeta.TAM) -> void:
	tam = p_tam
	add_theme_constant_override("separation", 4)
	titulo = Label.new()
	titulo.text = texto
	titulo.add_theme_font_size_override("font_size", 20)
	titulo.add_theme_color_override("font_color", Color("#c8ccd6"))
	add_child(titulo)

	_scroll = ScrollContainer.new()
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.custom_minimum_size.y = tam.y + 2 * RELLENO
	_scroll.focus_mode = Control.FOCUS_NONE
	add_child(_scroll)

	var relleno := MarginContainer.new()
	for lado in ["left", "right", "top", "bottom"]:
		relleno.add_theme_constant_override("margin_" + lado, RELLENO)
	_scroll.add_child(relleno)

	_caja = HBoxContainer.new()
	_caja.add_theme_constant_override("separation", SEP)
	relleno.add_child(_caja)


func limpiar() -> void:
	for t in tarjetas:
		t.queue_free()
	tarjetas.clear()
	seleccion = 0
	_scroll.scroll_horizontal = 0


func agregar(t: Tarjeta) -> void:
	_caja.add_child(t)
	tarjetas.append(t)


func vacia() -> bool:
	return tarjetas.is_empty()


## Marca o desmarca la tarjeta seleccionada (al entrar o salir de la fila).
func activar(si: bool) -> void:
	if vacia():
		return
	tarjetas[seleccion].seleccionar(si)
	if si:
		_asegurar_visible()


func mover(paso: int) -> void:
	if vacia():
		return
	var nuevo := clampi(seleccion + paso, 0, tarjetas.size() - 1)
	if nuevo == seleccion:
		return
	tarjetas[seleccion].seleccionar(false)
	seleccion = nuevo
	tarjetas[seleccion].seleccionar(true)
	_asegurar_visible()


func _asegurar_visible() -> void:
	var ancho := tam.x + SEP
	var izq := seleccion * ancho
	var der := izq + ancho + 2 * RELLENO
	var actual := _scroll.scroll_horizontal
	var objetivo := actual
	if izq < actual:
		objetivo = izq
	elif der > actual + _scroll.size.x:
		objetivo = int(der - _scroll.size.x)
	if objetivo == actual:
		return
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_scroll, "scroll_horizontal", objetivo, 0.18)
