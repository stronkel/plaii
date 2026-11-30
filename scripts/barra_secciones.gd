class_name BarraSecciones
extends VBoxContainer
## Dock de secciones: burbujas de color con brillo (cada sección el suyo, como los iconos de una
## consola) y el nombre de la activa debajo. La activa crece y lleva aro blanco.

const TAM := 60
## Color de cada sección, por su icono.
const COLORES := {"inicio": "#6d6af5", "juegos": "#f08a24", "play": "#e5484d", "galeria": "#1f9e8f",
	"trofeo": "#e0a42f", "usuario": "#c2448f", "mando": "#2f7fe0", "ajustes": "#5b6478"}

signal pulsada(indice: int)

var _botones: Array = []   # [PanelContainer]
var _iconos: Array = []    # [TextureRect]
var _colores: Array = []   # [Color]
var _dentros: Array = []   # [PanelContainer] círculo interior de cada botón
var _nombres: Array = []
var _nombre: Label


func _init(nombres: Array, iconos: Array) -> void:
	_nombres = nombres
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 4)
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 16)
	add_child(fila)
	for i in nombres.size():
		# Fuera: el círculo con su sombra; dentro: el mismo círculo recortando el volumen y el brillo
		# (si recortara el de fuera, la sombra saldría cuadrada).
		var b := PanelContainer.new()
		b.custom_minimum_size = Vector2(TAM, TAM)
		b.pivot_offset = Vector2(TAM, TAM) / 2
		var dentro := PanelContainer.new()
		dentro.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		dentro.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(dentro)
		_dentros.append(dentro)
		_colores.append(Color(COLORES.get(iconos[i], "#6d6af5")))
		# Volumen: degradado de arriba (más claro) a abajo (más oscuro) y un brillo en la parte alta.
		var vol := TextureRect.new()
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.38))
		g.set_color(1, Color(0, 0, 0, 0.22))
		g.add_point(0.5, Color(1, 1, 1, 0.0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill_from = Vector2(0.5, 0.0)
		gt.fill_to = Vector2(0.5, 1.0)
		gt.width = 8
		gt.height = 64
		vol.texture = gt
		vol.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		vol.stretch_mode = TextureRect.STRETCH_SCALE
		vol.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dentro.add_child(vol)
		var brillo := TextureRect.new()
		var gb := Gradient.new()
		gb.set_color(0, Color(1, 1, 1, 0.55))
		gb.set_color(1, Color(1, 1, 1, 0.0))
		var gbt := GradientTexture2D.new()
		gbt.gradient = gb
		gbt.fill = GradientTexture2D.FILL_RADIAL
		gbt.fill_from = Vector2(0.5, 0.5)
		gbt.fill_to = Vector2(0.5, 1.0)
		gbt.width = 64
		gbt.height = 32
		brillo.texture = gbt
		brillo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		brillo.stretch_mode = TextureRect.STRETCH_SCALE
		brillo.custom_minimum_size = Vector2(TAM * 0.7, TAM * 0.32)
		brillo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		brillo.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		brillo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dentro.add_child(brillo)
		var ic := Tema.icono(iconos[i], 30, Color.WHITE)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dentro.add_child(ic)
		Tema.clicable(b, func(): pulsada.emit(i))
		fila.add_child(b)
		_botones.append(b)
		_iconos.append(ic)
	_nombre = Tema.etiqueta(15, Tema.ACENTO, true)
	_nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_nombre)


func marcar(indice: int) -> void:
	for i in _botones.size():
		var activa: bool = i == indice
		var col: Color = _colores[i]
		var fondo := col if activa else col.lerp(Tema.SUPERFICIE, 0.18)
		var s := Tema.caja(fondo, TAM / 2, 10 if activa else 4)
		s.shadow_color = Color(col, 0.55 if activa else 0.25)
		if activa:
			s.border_color = Color.WHITE
			s.set_border_width_all(4)
		_botones[i].add_theme_stylebox_override("panel", s)
		var s2 := Tema.caja(fondo, TAM / 2, 0)
		s2.shadow_size = 0
		if activa:
			s2.border_color = Color.WHITE
			s2.set_border_width_all(4)
		_dentros[i].add_theme_stylebox_override("panel", s2)
		_botones[i].modulate = Color.WHITE if activa else Color(1, 1, 1, 0.82)
		var b: Control = _botones[i]
		var t := b.create_tween()
		t.tween_property(b, "scale", Vector2.ONE * (1.14 if activa else 1.0), 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_nombre.add_theme_color_override("font_color", _colores[indice].darkened(0.1))
	_nombre.text = ("%s  ·  %s  ·  %s" % [Mandos.etiqueta("LB"), _nombres[indice], Mandos.etiqueta("RB")]) \
		if str(Config.obtener(["interfaz", "pistas"], "minimas")) == "todas" else _nombres[indice]


func _pista(texto: String) -> PanelContainer:
	var p := PanelContainer.new()
	var s := Tema.caja(Tema.SUPERFICIE, 8, 3)
	s.content_margin_left = 7
	s.content_margin_right = 7
	s.content_margin_top = 1
	s.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := Tema.etiqueta(13, Tema.TEXTO_SUAVE, true)
	l.text = texto
	p.add_child(l)
	return p
