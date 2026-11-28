class_name Tarjeta
extends Control
## Tarjeta de juego o de sistema: blanca, redondeada (la imagen también se recorta en redondo),
## con sombra suave. Al seleccionarse crece y gana un halo de color de acento.

const TAM := Vector2(170, 170)
const ESCALA_SELECCION := 1.1
const RADIO := Tema.RADIO
const COLOR_FONDO := Tema.SUPERFICIE_2
const COLOR_MARCO := Tema.ACENTO
const COLOR_FAVORITO := Tema.FAVORITO

var pedida := false  # ya se pidió su imagen a Medios
var tam := TAM
var escala_seleccion := ESCALA_SELECCION
var escalar_al_seleccionar := true   # la lista vertical gestiona la escala por su cuenta

var _base: Panel
var _mascara: Panel
var _imagen: TextureRect
var _etiqueta: Label
var _marco: Panel
var _favorito: PanelContainer
var _tween: Tween


## tam: tamaño de la tarjeta (por defecto cuadrada, como los iconos de una consola).
func _init(nombre: String, p_tam: Vector2 = TAM) -> void:
	tam = p_tam
	custom_minimum_size = tam
	size = tam
	pivot_offset = tam / 2
	mouse_filter = MOUSE_FILTER_IGNORE

	_base = Panel.new()
	_base.add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE, RADIO, 10))
	_base.set_anchors_preset(PRESET_FULL_RECT)
	_base.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_base)

	# La máscara recorta la imagen con las mismas esquinas redondeadas.
	_mascara = Panel.new()
	_mascara.add_theme_stylebox_override("panel", Tema.caja(COLOR_FONDO, RADIO, 0))
	_mascara.set_anchors_preset(PRESET_FULL_RECT)
	_mascara.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_mascara.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_mascara)

	_etiqueta = Tema.etiqueta(17, Tema.TEXTO_SUAVE, true)
	_etiqueta.text = nombre
	_etiqueta.set_anchors_preset(PRESET_FULL_RECT)
	_etiqueta.offset_left = 12
	_etiqueta.offset_right = -12
	_etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_etiqueta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mascara.add_child(_etiqueta)

	_imagen = TextureRect.new()
	_imagen.set_anchors_preset(PRESET_FULL_RECT)
	_imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_imagen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_imagen.mouse_filter = MOUSE_FILTER_IGNORE
	_mascara.add_child(_imagen)

	_marco = Panel.new()
	_marco.add_theme_stylebox_override("panel", Tema.seleccion(RADIO))
	_marco.set_anchors_preset(PRESET_FULL_RECT)
	_marco.visible = false
	_marco.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_marco)

	# Favorito: estrella blanca sobre un círculo dorado en la esquina.
	_favorito = PanelContainer.new()
	var sf := Tema.caja(COLOR_FAVORITO, 16, 4)
	sf.set_content_margin_all(5)
	_favorito.add_theme_stylebox_override("panel", sf)
	_favorito.add_child(Tema.icono("estrella", 18, Color.WHITE))
	_favorito.position = Vector2(tam.x - 26, -8)
	_favorito.visible = false
	_favorito.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_favorito)


func poner_texto(texto: String) -> void:
	_etiqueta.text = texto


## Tarjeta de sistema: fondo del color del sistema y la sigla grande en blanco.
func poner_insignia(sigla: String, color: Color, subtitulo: String = "") -> void:
	_mascara.add_theme_stylebox_override("panel", Tema.caja(color, RADIO, 0))
	_etiqueta.add_theme_color_override("font_color", Color.WHITE)
	_etiqueta.add_theme_font_size_override("font_size", int(tam.y * 0.22))
	_etiqueta.text = sigla if subtitulo == "" else "%s\n%s" % [sigla, subtitulo]


func poner_color(color: Color) -> void:
	_mascara.add_theme_stylebox_override("panel", Tema.caja(color, RADIO, 0))


func poner_icono(nombre: String, color_fondo: Color) -> void:
	poner_color(color_fondo)
	_etiqueta.visible = false
	var ic := Tema.icono(nombre, 0, Color.WHITE)
	ic.custom_minimum_size = Vector2.ZERO
	ic.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var margen := tam.y * 0.28
	ic.offset_left = margen
	ic.offset_top = margen
	ic.offset_right = -margen
	ic.offset_bottom = -margen
	_mascara.add_child(ic)


func poner_textura(tex: Texture2D) -> void:
	_imagen.texture = tex
	_etiqueta.visible = tex == null


## Suelta la imagen (para ahorrar memoria fuera de pantalla); se vuelve a pedir al acercarse.
func soltar_textura() -> void:
	if _imagen.texture != null:
		poner_textura(null)
	pedida = false


func poner_favorito(si: bool) -> void:
	_favorito.visible = si


func tiene_textura() -> bool:
	return _imagen.texture != null


func seleccionar(activa: bool) -> void:
	_marco.visible = activa
	z_index = 1 if activa else 0
	if not escalar_al_seleccionar:
		return
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var objetivo := Vector2.ONE * (escala_seleccion if activa else 1.0)
	_tween.tween_property(self, "scale", objetivo, 0.2)
