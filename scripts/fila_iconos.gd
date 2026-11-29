class_name FilaIconos
extends HBoxContainer
## Fila centrada de botones redondos (sistemas, streaming, biblioteca). El seleccionado crece
## y lleva anillo de acento.

const TAM := 78

signal pulsado(indice: int, ya_seleccionado: bool)

var botones: Array = []    # [Control]
var seleccion := 0
var activo := false
var _tweens: Dictionary = {}


func _init() -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 22)


func limpiar() -> void:
	for b in botones:
		b.queue_free()
	botones.clear()
	seleccion = 0


## sigla: texto corto dentro del círculo (si icono == ""); icono: nombre de icono SVG.
## glifo: dibujo pequeño encima de la sigla (emblema de la consola).
func agregar(color: Color, sigla: String, icono: String = "", glifo: String = "") -> void:
	var envoltorio := Control.new()
	envoltorio.custom_minimum_size = Vector2(TAM, TAM)
	envoltorio.pivot_offset = Vector2(TAM, TAM) / 2

	var anillo := Panel.new()
	anillo.add_theme_stylebox_override("panel", Tema.seleccion(TAM / 2 - 4))
	anillo.set_anchors_preset(PRESET_FULL_RECT)
	anillo.visible = false
	anillo.name = "Anillo"
	anillo.mouse_filter = MOUSE_FILTER_IGNORE
	envoltorio.add_child(anillo)

	var circulo := PanelContainer.new()
	circulo.add_theme_stylebox_override("panel", Tema.caja(color, TAM / 2, 8))
	if glifo != "":
		# Fondo con degradado, como el emblema grande.
		var g := Gradient.new()
		g.set_color(0, color.lightened(0.25))
		g.set_color(1, color.darkened(0.2))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.3, 0.25)
		gt.fill_to = Vector2(1.0, 1.0)
		var fondo := TextureRect.new()
		fondo.texture = gt
		fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fondo.set_anchors_preset(PRESET_FULL_RECT)
		fondo.mouse_filter = MOUSE_FILTER_IGNORE
		var recorte := Panel.new()
		recorte.add_theme_stylebox_override("panel", Tema.caja(color, TAM / 2, 0))
		recorte.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		recorte.set_anchors_preset(PRESET_FULL_RECT)
		recorte.mouse_filter = MOUSE_FILTER_IGNORE
		recorte.add_child(fondo)
		circulo.add_child(recorte)
	circulo.set_anchors_preset(PRESET_FULL_RECT)
	circulo.mouse_filter = MOUSE_FILTER_IGNORE
	envoltorio.add_child(circulo)
	if glifo != "":
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 0)
		v.mouse_filter = MOUSE_FILTER_IGNORE
		var gi := Tema.icono(glifo, 30, Color.WHITE)
		gi.size_flags_horizontal = SIZE_SHRINK_CENTER
		v.add_child(gi)
		var ls := Tema.etiqueta(15 if sigla.length() <= 4 else 12, Color.WHITE, true)
		ls.text = sigla
		ls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(ls)
		circulo.add_child(v)
	elif icono != "":
		var ic := Tema.icono(icono, 36, Color.WHITE)
		ic.size_flags_horizontal = SIZE_SHRINK_CENTER
		ic.size_flags_vertical = SIZE_SHRINK_CENTER
		circulo.add_child(ic)
	else:
		var l := Tema.etiqueta(20 if sigla.length() <= 3 else 16, Color.WHITE, true)
		l.text = sigla
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		circulo.add_child(l)
	Tema.clicable(envoltorio, _al_pulsar.bind(botones.size()))
	add_child(envoltorio)
	botones.append(envoltorio)


func vacia() -> bool:
	return botones.is_empty()


func activar(si: bool) -> void:
	activo = si
	_marcar()


func mover(paso: int) -> void:
	if vacia():
		return
	seleccion = clampi(seleccion + paso, 0, botones.size() - 1)
	_marcar()


func _al_pulsar(i: int) -> void:
	var ya := activo and i == seleccion
	seleccion = i
	pulsado.emit(i, ya)


func _marcar() -> void:
	for i in botones.size():
		var b: Control = botones[i]
		var sel: bool = activo and i == seleccion
		b.get_node("Anillo").visible = sel
		if _tweens.has(b):
			_tweens[b].kill()
		var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "scale", Vector2.ONE * (1.15 if sel else 1.0), 0.18)
		_tweens[b] = tw
