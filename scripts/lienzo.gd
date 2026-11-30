class_name Lienzo
extends Control
## Dibujar para la Plaza, con el mando o el ratón (en la línea de las apps de dibujo de las portátiles
## de doble pantalla, con identidad propia):
##   stick izquierdo / cruceta mueven el pincel · A (o clic) pinta · X goma · Y siguiente color ·
##   LB/RB grosor · View borra todo · Start publica en la Plaza · B salir (pregunta si hay dibujo).

signal publicado

const ANCHO := 640
const ALTO := 480
const COLORES := [Color("#2b3140"), Color("#e5484d"), Color("#f08a24"), Color("#e0a42f"), Color("#2fa36b"),
	Color("#1f9e8f"), Color("#2f7fe0"), Color("#6d6af5"), Color("#c2448f"), Color("#8a5a3c")]
const GROSORES := [3, 6, 10, 18, 30]
const VELOCIDAD := 420.0

var app: Node
var imagen: Image
var textura: ImageTexture
var cursor := Vector2(ANCHO / 2.0, ALTO / 2.0)
var color_i := 0
var grosor_i := 1
var goma := false
var _previo := Vector2(-1, -1)
var _vista: TextureRect
var _puntero: Control
var _estado: Label
var _cambios := false
var _confirmar_salir := false


func _init(p_app: Node) -> void:
	app = p_app
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 30
	var velo := ColorRect.new()
	velo.color = Color(0.1, 0.1, 0.16, 0.85)
	velo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(velo)
	imagen = Image.create(ANCHO, ALTO, false, Image.FORMAT_RGBA8)
	imagen.fill(Color.WHITE)
	textura = ImageTexture.create_from_image(imagen)
	_vista = TextureRect.new()
	_vista.texture = textura
	_vista.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vista.stretch_mode = TextureRect.STRETCH_SCALE
	_vista.mouse_filter = MOUSE_FILTER_STOP
	_vista.gui_input.connect(_raton)
	add_child(_vista)
	_puntero = Control.new()
	_puntero.mouse_filter = MOUSE_FILTER_IGNORE
	_puntero.draw.connect(_dibujar_puntero)
	add_child(_puntero)
	_estado = Tema.etiqueta(16, Color.WHITE, true)
	add_child(_estado)
	resized.connect(_colocar)
	_pintar_estado()


func _colocar() -> void:
	var esc := minf((size.x - 80) / ANCHO, (size.y - 140) / ALTO)
	_vista.size = Vector2(ANCHO, ALTO) * esc
	_vista.position = (size - _vista.size) / 2 - Vector2(0, 20)
	_puntero.position = _vista.position
	_puntero.size = _vista.size
	_estado.position = Vector2(_vista.position.x, _vista.position.y + _vista.size.y + 14)


func _escala() -> float:
	return _vista.size.x / ANCHO if _vista.size.x > 0 else 1.0


func _dibujar_puntero() -> void:
	var r: float = GROSORES[grosor_i] * _escala() / 2.0 + 2
	var c: Color = Color.WHITE if goma else COLORES[color_i]
	_puntero.draw_arc(cursor * _escala(), r, 0, TAU, 24, Color.BLACK, 2.0)
	_puntero.draw_arc(cursor * _escala(), r + 2, 0, TAU, 24, c, 2.0)


func _pintar_estado() -> void:
	_estado.text = "%s · grosor %d · A pinta · X %s · Y color · LB/RB grosor · View borra todo · Start publica · B sale" % [
		"Goma" if goma else "Lápiz", GROSORES[grosor_i], "lápiz" if goma else "goma"]
	_puntero.queue_redraw()


## Traza de a hasta b con círculos (sin huecos aunque el pincel vaya rápido).
func _trazo(a: Vector2, b: Vector2) -> void:
	var c: Color = Color.WHITE if goma else COLORES[color_i]
	var r: int = GROSORES[grosor_i] / 2
	var pasos := maxi(1, int(a.distance_to(b) / maxf(1.0, r * 0.5)))
	for k in pasos + 1:
		var p := a.lerp(b, float(k) / pasos)
		for y in range(-r, r + 1):
			var dx := int(sqrt(maxf(0.0, r * r - y * y)))
			var yy := int(p.y) + y
			if yy < 0 or yy >= ALTO:
				continue
			var x0 := clampi(int(p.x) - dx, 0, ANCHO - 1)
			var x1 := clampi(int(p.x) + dx, 0, ANCHO - 1)
			if x1 >= x0:
				imagen.fill_rect(Rect2i(x0, yy, x1 - x0 + 1, 1), c)
	textura.update(imagen)
	_cambios = true


func _raton(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion or ev is InputEventMouseButton:
		cursor = (ev.position / _escala()).clamp(Vector2.ZERO, Vector2(ANCHO - 1, ALTO - 1))
		_puntero.queue_redraw()
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_trazo(_previo if _previo.x >= 0 else cursor, cursor)
			_previo = cursor
		else:
			_previo = Vector2(-1, -1)


func _process(delta: float) -> void:
	if app.tapado(self):
		return
	var v := Vector2.ZERO
	for d in Input.get_connected_joypads():
		var e := Vector2(Input.get_joy_axis(d, JOY_AXIS_LEFT_X), Input.get_joy_axis(d, JOY_AXIS_LEFT_Y))
		if e.length() > 0.18:
			v = e
	if Input.is_action_pressed("ui_left"): v.x = -1
	elif Input.is_action_pressed("ui_right"): v.x = 1
	if Input.is_action_pressed("ui_up"): v.y = -1
	elif Input.is_action_pressed("ui_down"): v.y = 1
	if v != Vector2.ZERO:
		var antes := cursor
		cursor = (cursor + v * VELOCIDAD * delta).clamp(Vector2.ZERO, Vector2(ANCHO - 1, ALTO - 1))
		if Input.is_action_pressed("ui_accept"):
			_trazo(antes, cursor)
		_puntero.queue_redraw()


func _publicar() -> void:
	var r := Plaza.publicar(imagen)
	app.mostrar_estado("Publicado en la Plaza." if r != "" else "No se pudo guardar el dibujo.", r == "")
	if r != "":
		_cambios = false
		publicado.emit()
		cerrar()


func cerrar() -> void:
	app.cerrar_modal(self)
	queue_free()


func titulo() -> String:
	return "Dibujar"


func ayuda() -> Array:
	return [["B", "Salir"], ["Start", "Publicar"], ["A", "Pintar"]]


func ocupado() -> bool:
	return true   # la cruceta la usa el pincel


func rueda(paso: int) -> void:
	grosor_i = clampi(grosor_i - paso, 0, GROSORES.size() - 1)
	_pintar_estado()


func mover(_d: Vector2i) -> void:
	pass


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		_trazo(cursor, cursor)
	elif event.is_action_pressed("accion_x"):
		goma = not goma
		_pintar_estado()
	elif event.is_action_pressed("accion_y"):
		color_i = wrapi(color_i + 1, 0, COLORES.size())
		goma = false
		_pintar_estado()
	elif event.is_action_pressed("seccion_anterior") or event.is_action_pressed("seccion_siguiente"):
		grosor_i = clampi(grosor_i + (1 if event.is_action_pressed("seccion_siguiente") else -1), 0, GROSORES.size() - 1)
		_pintar_estado()
	elif event.is_action_pressed("reescanear"):
		imagen.fill(Color.WHITE)
		textura.update(imagen)
	elif event.is_action_pressed("filtro"):
		_publicar()
	elif event.is_action_pressed("ui_cancel"):
		if _cambios and not _confirmar_salir:
			_confirmar_salir = true
			app.mostrar_estado("¿Salir sin publicar? B otra vez para salir, Start para publicar.")
			return
		cerrar()
