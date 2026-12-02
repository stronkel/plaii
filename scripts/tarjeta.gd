class_name Tarjeta
extends Control
## Tarjeta de juego o de sistema: blanca, redondeada (la imagen también se recorta en redondo),
## con sombra suave. Al seleccionarse crece y gana un halo de color de acento.

const TAM := Vector2(170, 170)
const ESCALA_SELECCION := 1.1
const RADIO := Tema.RADIO
static var COLOR_FONDO: Color:
	get: return Tema.SUPERFICIE_2
static var COLOR_MARCO: Color:
	get: return Tema.ACENTO
const COLOR_FAVORITO := Tema.FAVORITO

var _mosaico: Array = []   # TextureRects del mosaico «Biblioteca»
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


## Juego sin carátula todavía: fondo con el emblema de su consola (no una tarjeta en blanco) y,
## si está activado, la medalla de la consola en la esquina (también con carátula).
func poner_sistema(id: String, con_medalla := true) -> void:
	var fondo := TextureRect.new()
	fondo.texture = Emblemas.degradado(id)
	fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fondo.stretch_mode = TextureRect.STRETCH_SCALE
	fondo.set_anchors_preset(PRESET_FULL_RECT)
	fondo.mouse_filter = MOUSE_FILTER_IGNORE
	_mascara.add_child(fondo)
	_mascara.move_child(fondo, 0)
	var dibujo := Tema.icono(Emblemas.glifo(id), 0, Color(1, 1, 1, 0.16))
	dibujo.custom_minimum_size = Vector2.ZERO
	dibujo.position = tam * Vector2(0.42, 0.36)
	dibujo.size = tam * 0.78
	_mascara.add_child(dibujo)
	_mascara.move_child(dibujo, 1)
	_etiqueta.add_theme_color_override("font_color", Color.WHITE)
	# Marco de la consola (iiDB o propio) encima de la imagen, en las tarjetas cuadradas: hace de
	# medalla, así que entonces no se pone la otra.
	var m_tex := Emblemas.marco(id) if absf(tam.x - tam.y) < 2.0 else null
	if m_tex:
		var borde := TextureRect.new()
		borde.texture = m_tex
		borde.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		borde.stretch_mode = TextureRect.STRETCH_SCALE
		borde.set_anchors_preset(PRESET_FULL_RECT)
		borde.mouse_filter = MOUSE_FILTER_IGNORE
		_mascara.add_child(borde)
		# Las esquinas de la tarjeta, las del marco (7,7 % del lado): si no, el recorte redondeado de
		# la tarjeta se come las esquinas del marco.
		var r := int(round(tam.x * Emblemas.RADIO_ICONO))
		_mascara.add_theme_stylebox_override("panel", Tema.caja(COLOR_FONDO, r, 0))
		_base.add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE, r, 10))
		_marco.add_theme_stylebox_override("panel", Tema.seleccion(r))
		return
	if con_medalla and Emblemas.con_medalla():
		var alto := clampf(tam.y * 0.15, 20.0, 30.0)
		var m := Emblemas.medalla(id, alto)
		m.position = Vector2(8, tam.y - alto - 12)
		add_child(m)
		move_child(m, _marco.get_index())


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


## Mosaico 2×2 (tarjeta «Biblioteca»): cada hueco empieza con el color y las siglas de su sistema y
## luego recibe la imagen con poner_textura_mosaico(i, tex). Abajo, una banda con el texto `pie`.
func poner_mosaico(huecos: Array, pie: String, texto_titulo := "Biblioteca", icono := "juegos") -> void:
	poner_color(Tema.ACENTO)
	_etiqueta.visible = false
	_mosaico.clear()
	var hueco_px := 4.0
	var lado := (tam.x - hueco_px) / 2.0
	for i in mini(huecos.size(), 4):
		var celda := Panel.new()
		var estilo := StyleBoxFlat.new()
		estilo.bg_color = huecos[i].color
		celda.add_theme_stylebox_override("panel", estilo)
		celda.position = Vector2((i % 2) * (lado + hueco_px), (i / 2) * (lado + hueco_px))
		celda.size = Vector2(lado, lado)
		celda.clip_contents = true
		celda.mouse_filter = MOUSE_FILTER_IGNORE
		var sigla := Tema.etiqueta(int(lado * 0.22), Color(1, 1, 1, 0.85), true)
		sigla.text = huecos[i].sigla
		sigla.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		sigla.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sigla.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		celda.add_child(sigla)
		var img := TextureRect.new()
		img.set_anchors_preset(PRESET_FULL_RECT)
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		img.mouse_filter = MOUSE_FILTER_IGNORE
		celda.add_child(img)
		_mascara.add_child(celda)
		_mosaico.append(img)
	# Banda inferior con degradado y el texto.
	var banda := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0))
	grad.set_color(1, Color(0.08, 0.08, 0.16, 0.85))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	banda.texture = gt
	banda.stretch_mode = TextureRect.STRETCH_SCALE
	banda.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	banda.position = Vector2(0, tam.y * 0.52)
	banda.size = Vector2(tam.x, tam.y * 0.48)
	banda.mouse_filter = MOUSE_FILTER_IGNORE
	_mascara.add_child(banda)
	var ic := Tema.icono(icono, 26, Color.WHITE)
	ic.position = Vector2(16, tam.y - 48)
	_mascara.add_child(ic)
	var titulo := Tema.etiqueta(22 if texto_titulo.length() <= 10 else 17, Color.WHITE, true)
	titulo.text = texto_titulo
	titulo.position = Vector2(50, tam.y - 54)
	titulo.size.x = tam.x - 60
	titulo.clip_text = true
	titulo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_mascara.add_child(titulo)
	var sub := Tema.etiqueta(14, Color(1, 1, 1, 0.8), true)
	sub.text = pie
	sub.position = Vector2(50, tam.y - 28)
	_mascara.add_child(sub)


func poner_textura_mosaico(i: int, tex: Texture2D) -> void:
	if i < _mosaico.size():
		_mosaico[i].texture = tex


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
