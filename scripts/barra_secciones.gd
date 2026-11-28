class_name BarraSecciones
extends VBoxContainer
## Dock de secciones: botones redondos con icono (Inicio, Juegos, Ajustes) y el nombre
## de la activa debajo. La activa va en color de acento.

const TAM := 60

signal pulsada(indice: int)

var _botones: Array = []   # [PanelContainer]
var _iconos: Array = []    # [TextureRect]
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
		var b := PanelContainer.new()
		b.custom_minimum_size = Vector2(TAM, TAM)
		var ic := Tema.icono(iconos[i], 30, Tema.TEXTO)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_child(ic)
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
		var s := Tema.caja(Tema.ACENTO if activa else Tema.SUPERFICIE, TAM / 2, 8 if activa else 5)
		if activa:
			s.shadow_color = Color(Tema.ACENTO, 0.4)
		_botones[i].add_theme_stylebox_override("panel", s)
		_iconos[i].modulate = Color.WHITE if activa else Tema.TEXTO_SUAVE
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
