class_name BarraSecciones
extends CenterContainer
## Barra inferior con los nombres de las secciones; la activa va resaltada.

const COLOR_ACTIVA := Color("#7cc4ff")
const COLOR_INACTIVA := Color("#8a90a0")

var _pildoras: Array = []
var _etiquetas: Array = []


func _init(nombres: Array) -> void:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 12)
	add_child(fila)
	var izq := _pista("LT")
	fila.add_child(izq)
	for nombre in nombres:
		var pildora := PanelContainer.new()
		var etiqueta := Label.new()
		etiqueta.text = nombre
		etiqueta.add_theme_font_size_override("font_size", 22)
		pildora.add_child(etiqueta)
		fila.add_child(pildora)
		_pildoras.append(pildora)
		_etiquetas.append(etiqueta)
	fila.add_child(_pista("RT"))


func marcar(indice: int) -> void:
	for i in _pildoras.size():
		var activa: bool = i == indice
		var s := StyleBoxFlat.new()
		s.set_corner_radius_all(18)
		s.content_margin_left = 22
		s.content_margin_right = 22
		s.content_margin_top = 6
		s.content_margin_bottom = 6
		s.bg_color = Color("#2a3242") if activa else Color(0, 0, 0, 0)
		s.border_color = COLOR_ACTIVA
		s.set_border_width_all(2 if activa else 0)
		_pildoras[i].add_theme_stylebox_override("panel", s)
		_etiquetas[i].add_theme_color_override("font_color", Color.WHITE if activa else COLOR_INACTIVA)


func _pista(texto: String) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", Color("#5c6270"))
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l
