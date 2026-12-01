class_name BarraSecciones
extends VBoxContainer
## Dock de secciones: píldora del color de las tarjetas con los iconos en relieve de iconos/dock/
## (cada uno con su color). El elegido sube y crece, con un halo difuminado de su color que late
## despacio y un punto debajo; el nombre de la sección va encima, del mismo color.
## Los iconos se generan con herramientas/generar_iconos_dock.py.

const TAM := 60            # lado de cada icono
const SEPARACION := 12
const SUBIDA := 9.0        # px que sube el elegido
const ESCALA := 1.16       # tamaño del elegido
const HALO := 1.55         # diámetro del halo respecto al icono
## Color de cada icono (el de la cara, en el generador). Tiñe el halo, el punto y el nombre.
const COLORES := {"inicio": "#ff7f1f", "juegos": "#1bb4da", "galeria": "#f2477f", "trofeo": "#ffb21f",
	"descargas": "#3279f2", "ajustes": "#7a5cf2", "usuario": "#3fbf3c", "play": "#f0493b", "mando": "#1bb4da"}

signal pulsada(indice: int)

var _huecos: Array = []    # [Control] sitio fijo de cada icono dentro de la fila
var _iconos: Array = []    # [TextureRect]
var _colores: Array = []   # [Color]
var _nombres: Array = []
var _nombre: Label
var _fila: HBoxContainer
var _capa: Control         # halo y punto, detrás de los iconos
var _halo: TextureRect
var _punto: Panel
var _activa := -1
var _latido: Tween


func _init(nombres: Array, iconos: Array) -> void:
	_nombres = nombres
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 6)

	_nombre = Tema.etiqueta(15, Tema.ACENTO, true)
	_nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_nombre)

	# La píldora: un PanelContainer con la capa del halo debajo y la fila de iconos encima.
	var pildora := PanelContainer.new()
	pildora.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var s := Tema.caja(Tema.SUPERFICIE, 999, 12, 2, Color(Tema.TEXTO, 0.06))
	s.content_margin_left = 22
	s.content_margin_right = 22
	s.content_margin_top = 10
	s.content_margin_bottom = 16
	pildora.add_theme_stylebox_override("panel", s)
	add_child(pildora)

	_capa = Control.new()
	_capa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pildora.add_child(_capa)

	_halo = TextureRect.new()
	_halo.texture = _textura_halo()
	_halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_halo.stretch_mode = TextureRect.STRETCH_SCALE
	_halo.size = Vector2.ONE * TAM * HALO
	_halo.pivot_offset = _halo.size / 2
	_halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_halo.modulate.a = 0.0
	_capa.add_child(_halo)

	_punto = Panel.new()
	_punto.size = Vector2(8, 8)
	_punto.pivot_offset = _punto.size / 2
	_punto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_punto.scale = Vector2.ZERO
	_capa.add_child(_punto)

	_fila = HBoxContainer.new()
	_fila.alignment = BoxContainer.ALIGNMENT_CENTER
	_fila.add_theme_constant_override("separation", SEPARACION)
	_fila.sort_children.connect(_colocar_marca)
	pildora.add_child(_fila)

	for i in nombres.size():
		var hueco := Control.new()
		hueco.custom_minimum_size = Vector2(TAM, TAM)
		Tema.clicable(hueco, func(): pulsada.emit(i))
		_fila.add_child(hueco)
		var ic := TextureRect.new()
		var ruta := "res://iconos/dock/%s.svg" % iconos[i]
		ic.texture = load(ruta) if ResourceLoader.exists(ruta) else load("res://iconos/%s.svg" % iconos[i])
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.size = Vector2(TAM, TAM)
		ic.pivot_offset = ic.size / 2
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hueco.add_child(ic)
		_huecos.append(hueco)
		_iconos.append(ic)
		_colores.append(Color(COLORES.get(iconos[i], Tema.ACENTO.to_html())))


## Degradado circular blanco → transparente; se tiñe con modulate.
func _textura_halo() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.6, Color(1, 1, 1, 0.4))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 128
	t.height = 128
	return t


## Opacidad del centro del halo: más suave en los temas claros.
func _intensidad_halo() -> float:
	return 0.7 if Tema.oscuro() else 0.38


func marcar(indice: int) -> void:
	if indice < 0 or indice >= _huecos.size():
		return
	var cambio := indice != _activa
	_activa = indice
	var col: Color = _colores[indice]
	for i in _iconos.size():
		var ic: TextureRect = _iconos[i]
		var activa := i == indice
		var t := ic.create_tween().set_parallel()
		if activa and cambio:
			# Al llegar: salta por encima y se asienta.
			t.tween_property(ic, "position:y", -SUBIDA, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			var ts := ic.create_tween()
			ts.tween_property(ic, "scale", Vector2.ONE * (ESCALA + 0.08), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			ts.tween_property(ic, "scale", Vector2.ONE * ESCALA, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		elif not activa:
			t.tween_property(ic, "position:y", 0.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			t.tween_property(ic, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		# Los no elegidos, algo apagados para que destaque el elegido.
		t.tween_property(ic, "modulate", Color.WHITE if activa else Color(1, 1, 1, 0.78), 0.2)

	# Halo y punto del color del elegido.
	var punto := StyleBoxFlat.new()
	punto.bg_color = col
	punto.set_corner_radius_all(4)
	punto.anti_aliasing = true
	_punto.add_theme_stylebox_override("panel", punto)
	_colocar_marca()
	if cambio:
		_halo.self_modulate = Color(col, 1.0)
		_halo.modulate.a = 0.0
		_halo.scale = Vector2.ONE * 0.6
		_punto.scale = Vector2.ZERO
		var th := _halo.create_tween().set_parallel()
		th.tween_property(_halo, "modulate:a", _intensidad_halo(), 0.2)
		th.tween_property(_halo, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		th.tween_property(_punto, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if _latido:
			_latido.kill()
		# Latido lento: crece un poco y se aclara, y vuelve.
		_latido = _halo.create_tween().set_loops()
		_latido.tween_interval(0.25)
		_latido.tween_property(_halo, "scale", Vector2.ONE * 1.12, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_latido.parallel().tween_property(_halo, "modulate:a", _intensidad_halo() * 0.75, 1.2).set_trans(Tween.TRANS_SINE)
		_latido.tween_property(_halo, "scale", Vector2.ONE, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_latido.parallel().tween_property(_halo, "modulate:a", _intensidad_halo(), 1.2).set_trans(Tween.TRANS_SINE)

	_nombre.add_theme_color_override("font_color", col.darkened(0.15) if not Tema.oscuro() else col.lightened(0.15))
	_nombre.text = ("%s  ·  %s  ·  %s" % [Mandos.etiqueta("LB"), _nombres[indice], Mandos.etiqueta("RB")]) \
		if str(Config.obtener(["interfaz", "pistas"], "minimas")) == "todas" else _nombres[indice]


## Pone el halo detrás del elegido y el punto debajo (también al cambiar el tamaño de la ventana).
func _colocar_marca() -> void:
	if _activa < 0 or _activa >= _huecos.size():
		return
	var hueco: Control = _huecos[_activa]
	var centro := hueco.position + hueco.size / 2 - Vector2(0, SUBIDA)   # _capa y _fila ocupan lo mismo
	_halo.position = centro - _halo.size / 2
	_punto.position = Vector2(centro.x - _punto.size.x / 2, _fila.size.y + 4)
