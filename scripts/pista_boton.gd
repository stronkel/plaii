class_name PistaBoton
extends HBoxContainer
## Pista de mando: un círculo con la letra del botón y el texto de la acción («Ⓐ Jugar»).

const COLORES := {"A": Color("#2fa36b"), "B": Color("#e5484d"), "X": Color("#2f7fe0"), "Y": Color("#e0a42f")}
## Acción que dispara cada pista al pulsarla con el ratón.
const ACCIONES := {"A": "ui_accept", "B": "ui_cancel", "X": "accion_x", "Y": "accion_y", "View": "reescanear", "Start": "filtro"}


func _init(boton: String, texto: String) -> void:
	add_theme_constant_override("separation", 6)
	var circulo := PanelContainer.new()
	var es_letra := boton.length() == 1
	var s := StyleBoxFlat.new()
	s.bg_color = COLORES.get(boton, Tema.TEXTO) if es_letra else Tema.TEXTO
	s.set_corner_radius_all(14)
	s.content_margin_left = 7 if es_letra else 9
	s.content_margin_right = 7 if es_letra else 9
	s.content_margin_top = 1
	s.content_margin_bottom = 1
	s.anti_aliasing = true
	circulo.add_theme_stylebox_override("panel", s)
	circulo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	circulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var letra := Tema.etiqueta(15, Color.WHITE, true)
	letra.text = boton
	letra.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letra.custom_minimum_size.x = 12
	circulo.add_child(letra)
	add_child(circulo)
	var etiqueta := Tema.etiqueta(16, Tema.TEXTO, true)
	etiqueta.text = texto
	add_child(etiqueta)
	if ACCIONES.has(boton):
		Tema.clicable(self, _pulsar.bind(ACCIONES[boton]))


## Simula el botón del mando, para que todo se pueda hacer también con el ratón.
static func _pulsar(accion: String) -> void:
	for pulsado in [true, false]:
		var e := InputEventAction.new()
		e.action = accion
		e.pressed = pulsado
		Input.parse_input_event(e)
