# Prueba interactiva: deslizadores de altura, peso y cabeza (ratón o mando). Postura con ◀ ▶ del botón.
# Uso: godot --path . res://piips/prueba/editor_cuerpo.tscn
extends Node3D

const DESLIZADORES := [["altura", "Altura"], ["peso", "Peso"], ["cabeza", "Tamaño de cabeza"], ["cabeza_ancho", "Ancho de cabeza"]]
var p: Piip
var postura := 0


func _ready() -> void:
	var e := PiipEstudio.new()
	add_child(e)
	e.camara.position = Vector3(0, 1.05, 0) + Vector3(0.3, 0.25, 1.0).normalized() * 7.0
	e.camara.look_at(Vector3(0, 1.05, 0))
	p = Piip.new()
	add_child(p)
	p.position.x = -0.5
	await p.construir({"base": "plaii", "prendas": ["camiseta_amarilla", "peto_vaquero", "zapatillas_naranja"], "piezas": ["pelo_revuelto"]})
	var capa := CanvasLayer.new()
	add_child(capa)
	var caja := VBoxContainer.new()
	caja.position = Vector2(820, 120)
	caja.custom_minimum_size = Vector2(380, 0)
	caja.add_theme_constant_override("separation", 14)
	capa.add_child(caja)
	for d in DESLIZADORES:
		var l := Label.new()
		l.text = d[1]
		l.add_theme_color_override("font_color", Color("#2b3140"))
		caja.add_child(l)
		var s := HSlider.new()
		s.min_value = -1.0
		s.max_value = 1.0
		s.step = 0.05
		s.value = 0.0
		s.custom_minimum_size = Vector2(380, 32)
		s.value_changed.connect(func(v): p.poner_cuerpo({d[0]: v}))
		caja.add_child(s)
	var b := Button.new()
	b.text = "Cambiar postura"
	b.pressed.connect(_siguiente_postura)
	caja.add_child(b)
	caja.get_child(1).grab_focus()


func _siguiente_postura() -> void:
	postura = (postura + 1) % Piip.POSTURAS.size()
	p.poner_postura(Piip.POSTURAS[postura])
