class_name Tarjeta
extends Control
## Una carátula de la cuadrícula. Sin imagen muestra el nombre; al seleccionarse crece y se enmarca.

const TAM := Vector2(160, 240)
const ESCALA_SELECCION := 1.12
const COLOR_FONDO := Color("#232834")
const COLOR_MARCO := Color("#7cc4ff")
const COLOR_FAVORITO := Color("#ffc94d")

var pedida := false  # ya se pidió su carátula a Medios

var _imagen: TextureRect
var _etiqueta: Label
var _fondo: Panel
var _marco: Panel
var _favorito: Panel
var _tween: Tween


var tam := TAM


## tam: tamaño de la tarjeta (por defecto, carátula vertical; los sistemas usan una apaisada).
func _init(nombre: String, p_tam: Vector2 = TAM) -> void:
	tam = p_tam
	custom_minimum_size = tam
	pivot_offset = tam / 2
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true

	_fondo = Panel.new()
	_fondo.add_theme_stylebox_override("panel", _estilo(COLOR_FONDO, true, 0))
	_fondo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_fondo)

	_etiqueta = Label.new()
	_etiqueta.text = nombre
	_etiqueta.set_anchors_preset(PRESET_FULL_RECT)
	_etiqueta.offset_left = 12
	_etiqueta.offset_right = -12
	_etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_etiqueta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_etiqueta.add_theme_font_size_override("font_size", 18)
	_etiqueta.add_theme_color_override("font_color", Color("#c8ccd6"))
	add_child(_etiqueta)

	_imagen = TextureRect.new()
	_imagen.set_anchors_preset(PRESET_FULL_RECT)
	_imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_imagen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(_imagen)

	# Marca de favorito: una pestaña dorada en la esquina superior derecha.
	_favorito = Panel.new()
	var sf := _estilo(COLOR_FAVORITO, true, 0)
	sf.set_corner_radius_all(0)
	sf.corner_radius_bottom_left = 10
	sf.corner_radius_top_right = 10
	_favorito.add_theme_stylebox_override("panel", sf)
	_favorito.size = Vector2(26, 26)
	_favorito.position = Vector2(tam.x - 26, 0)
	_favorito.visible = false
	add_child(_favorito)

	_marco = Panel.new()
	_marco.add_theme_stylebox_override("panel", _estilo(COLOR_MARCO, false, 4))
	_marco.set_anchors_preset(PRESET_FULL_RECT)
	_marco.visible = false
	add_child(_marco)


func poner_texto(texto: String) -> void:
	_etiqueta.text = texto


func poner_textura(tex: Texture2D) -> void:
	_imagen.texture = tex
	_etiqueta.visible = false


func poner_color(color: Color) -> void:
	_fondo.add_theme_stylebox_override("panel", _estilo(color, true, 0))


func poner_favorito(si: bool) -> void:
	_favorito.visible = si


func tiene_textura() -> bool:
	return _imagen.texture != null


func seleccionar(activa: bool) -> void:
	_marco.visible = activa
	z_index = 1 if activa else 0
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var objetivo := Vector2.ONE * (ESCALA_SELECCION if activa else 1.0)
	_tween.tween_property(self, "scale", objetivo, 0.15)


func _estilo(color: Color, relleno: bool, borde: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.draw_center = relleno
	s.bg_color = color
	s.border_color = color
	s.set_border_width_all(borde)
	s.set_corner_radius_all(10)
	return s
