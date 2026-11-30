class_name EstudioDibujo
extends Control
## Estudio de dibujo de la Plaza: capas, pinceles, relleno, formas, selección, colores y deshacer.
## Se maneja igual con mando, ratón o pantalla táctil (con tableta, la presión cambia el grosor).
## En portátiles de doble pantalla, las herramientas van en la otra pantalla y el lienzo ocupa esta.
##
## Mando, en el lienzo: stick izq. (o cruceta) mueve el pincel · A pinta (mantener) · B cancela ·
##   X deshacer · View rehacer · LB/RB grosor · LT/RT zoom · stick der. desplaza · Y herramientas ·
##   Start publicar.
## Mando, en las herramientas: cruceta elige · A pulsa · ◀▶ en los deslizadores · Y o B vuelve al lienzo.
## Ratón: izquierdo pinta, derecho toma un color, rueda zoom, botón central desplaza.

signal publicado

const ANCHO := 960
const ALTO := 720
const MAX_CAPAS := 8
const MAX_DESHACER := 20
const ANCHO_PANEL := 340
const VELOCIDAD := 380.0   # px del lienzo por segundo con el stick a fondo
const TRANSPARENTE := Color(0, 0, 0, 0)

const PALETA := ["#1d2230", "#596075", "#a3a9b8", "#ffffff", "#7a1f2b", "#e5484d", "#f59aa5", "#f6d1c1",
	"#a24c12", "#f08a24", "#f6c177", "#8a5a3c", "#e0a42f", "#f5e26b", "#2fa36b", "#9bd770",
	"#1f6e5c", "#1f9e8f", "#7fd8d0", "#2f7fe0", "#9cc7f5", "#3b2f8f", "#6d6af5", "#c2448f"]

const HERRAMIENTAS := [
	["pincel", "Pincel", "dib_pincel"], ["lapiz", "Lápiz", "dib_lapiz"], ["acuarela", "Acuarela", "dib_rotulador"],
	["aerografo", "Aerógrafo", "dib_aerografo"], ["ceras", "Ceras", "dib_ceras"], ["caligrafia", "Plumilla", "dib_caligrafia"],
	["goma", "Goma", "dib_goma"], ["cubo", "Relleno", "dib_cubo"], ["cuentagotas", "Cuentagotas", "dib_cuentagotas"],
	["linea", "Línea", "dib_linea"], ["rectangulo", "Rectángulo", "dib_rectangulo"], ["elipse", "Elipse", "dib_elipse"],
	["seleccion", "Selección", "dib_seleccion"]]
const PINCELES := ["pincel", "lapiz", "acuarela", "aerografo", "ceras", "caligrafia"]
const FORMAS := ["linea", "rectangulo", "elipse"]

var app: Node
var capas: Array = []        # [{img, tex, vista, visible, opacidad, nombre}] de abajo arriba
var actual := 0
var herramienta := "pincel"
var color := Color("#1d2230")
var tamano := 8.0
var opacidad := 1.0
var relleno := false         # formas rellenas o solo contorno
var tolerancia := 40         # del bote de relleno (0–255)
var recientes: Array = []

var cursor := Vector2(ANCHO / 2.0, ALTO / 2.0)
var zoom := 1.0
var _pan := Vector2.ZERO

var _deshacer: Array = []
var _rehacer: Array = []
var _trazo: Image            # lo que se está pintando ahora, encima de la capa actual
var _trazo_tex: ImageTexture
var _trazo_vista: TextureRect
var _caja := Rect2i()        # zona tocada por el trazo
var _pintando := false
var _ultimo := Vector2.ZERO
var _inicio := Vector2.ZERO
var _a_antes := false
var _presion := 1.0

var seleccion := Rect2i()
var _flotante: Image          # pegado o movido, aún sin fijar
var _flotante_pos := Vector2i.ZERO
var _flotante_vista: TextureRect
var _arrastrando_flotante := false
var _agarre := Vector2.ZERO
var _portapapeles: Image

var en_panel := false
var _controles: Array = []   # [{clave, nodo, accion: Callable, ajuste: Callable}]
var _foco := 0
var _clave_foco := ""

var _marco: Control          # recorta la vista del lienzo
var _lienzo: Control         # capas escaladas
var _encima: Control         # cursor y selección
var _panel_raiz: PanelContainer
var _panel_caja: VBoxContainer
var _panel_scroll: ScrollContainer
var _estado: Label
var _en_segunda := false
var _cambios := false
var _confirmar := ""         # "salir" o "publicar": segunda pulsación confirma
var _estampas := {}
var _rng := RandomNumberGenerator.new()
var _desplazando_raton := false


func _init(p_app: Node) -> void:
	app = p_app
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 30
	var fondo := ColorRect.new()
	fondo.color = Color("#2a2f3d")
	fondo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(fondo)
	_marco = Control.new()
	_marco.clip_contents = true
	_marco.mouse_filter = MOUSE_FILTER_STOP
	_marco.gui_input.connect(_raton)
	add_child(_marco)
	var cuadros := ColorRect.new()   # se ve si el fondo se oculta
	cuadros.color = Color("#c9ccd6")
	cuadros.mouse_filter = MOUSE_FILTER_IGNORE
	_lienzo = Control.new()
	_lienzo.mouse_filter = MOUSE_FILTER_IGNORE
	_lienzo.size = Vector2(ANCHO, ALTO)
	_marco.add_child(_lienzo)
	cuadros.size = Vector2(ANCHO, ALTO)
	_lienzo.add_child(cuadros)
	_encima = Control.new()
	_encima.mouse_filter = MOUSE_FILTER_IGNORE
	_encima.draw.connect(_dibujar_encima)
	_marco.add_child(_encima)
	_estado = Tema.etiqueta(15, Color.WHITE, true)
	_estado.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_estado)
	_panel_raiz = PanelContainer.new()
	_panel_raiz.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 0, 0, 0, Tema.ACENTO, 12))
	add_child(_panel_raiz)
	_panel_scroll = ScrollContainer.new()
	_panel_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel_raiz.add_child(_panel_scroll)
	_panel_caja = VBoxContainer.new()
	_panel_caja.size_flags_horizontal = SIZE_EXPAND_FILL
	_panel_caja.add_theme_constant_override("separation", 8)
	_panel_scroll.add_child(_panel_caja)
	_trazo = Image.create(ANCHO, ALTO, false, Image.FORMAT_RGBA8)
	_trazo_tex = ImageTexture.create_from_image(_trazo)
	_trazo_vista = _vista_capa(_trazo_tex)
	_flotante_vista = TextureRect.new()
	_flotante_vista.mouse_filter = MOUSE_FILTER_IGNORE
	_flotante_vista.visible = false
	_rng.randomize()
	if not _cargar_borrador():
		_nuevo()
	resized.connect(_colocar)


func _ready() -> void:
	var sp := SegundaPantalla.instancia
	if sp and sp.activa():
		remove_child(_panel_raiz)
		sp.poner(_panel_raiz)
		_en_segunda = true
	_construir_panel()
	_colocar()


# ---------- Capas ----------

func _vista_capa(tex: Texture2D) -> TextureRect:
	var v := TextureRect.new()
	v.texture = tex
	v.size = Vector2(ANCHO, ALTO)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	v.stretch_mode = TextureRect.STRETCH_SCALE
	return v


func _capa_nueva(nombre: String, fondo := false) -> Dictionary:
	var img := Image.create(ANCHO, ALTO, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE if fondo else TRANSPARENTE)
	var tex := ImageTexture.create_from_image(img)
	return {"img": img, "tex": tex, "vista": _vista_capa(tex), "visible": true, "opacidad": 1.0, "nombre": nombre}


func _nuevo() -> void:
	for c in capas:
		c.vista.queue_free()
	capas = [_capa_nueva("Fondo", true), _capa_nueva("Capa 1")]
	actual = 1
	_deshacer.clear()
	_rehacer.clear()
	seleccion = Rect2i()
	_flotante = null
	_cambios = false
	_rehacer_vistas()


## Vuelve a ordenar las vistas: capas de abajo arriba, con el trazo encima de la actual.
func _rehacer_vistas() -> void:
	for c in _lienzo.get_children():
		if c is TextureRect:
			_lienzo.remove_child(c)
	for i in capas.size():
		var c: Dictionary = capas[i]
		c.vista.visible = c.visible
		c.vista.modulate = Color(1, 1, 1, c.opacidad)
		_lienzo.add_child(c.vista)
		if i == actual:
			_trazo_vista.modulate = Color(1, 1, 1, c.opacidad)
			_lienzo.add_child(_trazo_vista)
			_lienzo.add_child(_flotante_vista)


func _refrescar(i: int) -> void:
	capas[i].tex.update(capas[i].img)


func _capa() -> Dictionary:
	return capas[actual]


# ---------- Deshacer ----------

func _guardar_deshacer() -> void:
	_deshacer.append({"tipo": "capa", "i": actual, "img": _capa().img.duplicate()})
	_tras_cambio()


func _guardar_deshacer_todo() -> void:
	_deshacer.append({"tipo": "todo", "capas": _foto_capas(), "actual": actual})
	_tras_cambio()


func _tras_cambio() -> void:
	while _deshacer.size() > MAX_DESHACER:
		_deshacer.pop_front()
	_rehacer.clear()
	_cambios = true
	_confirmar = ""


func _foto_capas() -> Array:
	return capas.map(func(c): return {"img": c.img.duplicate(), "visible": c.visible, "opacidad": c.opacidad, "nombre": c.nombre})


func _poner_foto(foto: Array, p_actual: int) -> void:
	for c in capas:
		c.vista.queue_free()
	capas = []
	for f in foto:
		var tex := ImageTexture.create_from_image(f.img)
		capas.append({"img": f.img, "tex": tex, "vista": _vista_capa(tex), "visible": f.visible, "opacidad": f.opacidad, "nombre": f.nombre})
	actual = clampi(p_actual, 0, capas.size() - 1)
	_rehacer_vistas()


func _deshacer_uno(desde: Array, hacia: Array) -> void:
	_fijar_flotante()
	if desde.is_empty():
		app.mostrar_estado("No hay nada más que deshacer." if is_same(desde, _deshacer) else "No hay nada que rehacer.")
		return
	var e: Dictionary = desde.pop_back()
	if e.tipo == "capa" and int(e.i) < capas.size():
		hacia.append({"tipo": "capa", "i": e.i, "img": capas[e.i].img.duplicate()})
		capas[e.i].img = e.img
		capas[e.i].tex.set_image(e.img)
	else:
		hacia.append({"tipo": "todo", "capas": _foto_capas(), "actual": actual})
		_poner_foto(e.capas, int(e.actual))
	_cambios = true
	_construir_panel()


# ---------- Colocación y vista ----------

func _colocar() -> void:
	var panel := 0.0 if _en_segunda else float(ANCHO_PANEL)
	_marco.position = Vector2.ZERO
	_marco.size = Vector2(size.x - panel, size.y - 34)
	_encima.size = _marco.size
	_estado.position = Vector2(16, size.y - 30)
	_estado.size.x = size.x - panel - 32
	if not _en_segunda:
		_panel_raiz.position = Vector2(size.x - panel, 0)
		_panel_raiz.size = Vector2(panel, size.y)
	_aplicar_vista()


func _escala() -> float:
	var base := minf((_marco.size.x - 24) / ANCHO, (_marco.size.y - 24) / ALTO)
	return maxf(base, 0.05) * zoom


func _aplicar_vista() -> void:
	var esc := _escala()
	_lienzo.scale = Vector2.ONE * esc
	var tam := Vector2(ANCHO, ALTO) * esc
	# Con zoom, el desplazamiento no deja salir el lienzo de la vista.
	var holgura := ((tam - _marco.size) / 2.0).max(Vector2.ZERO) + Vector2(40, 40)
	_pan = _pan.clamp(-holgura, holgura)
	_lienzo.position = (_marco.size - tam) / 2.0 + _pan
	_lienzo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if zoom >= 2.0 else CanvasItem.TEXTURE_FILTER_LINEAR
	_encima.queue_redraw()
	_pintar_estado()


func _a_lienzo(p: Vector2) -> Vector2:
	return (p - _lienzo.position) / _escala()


func _a_pantalla(p: Vector2) -> Vector2:
	return _lienzo.position + p * _escala()


func _cambiar_zoom(paso: int) -> void:
	var niveles := [1.0, 1.5, 2.0, 3.0, 4.0, 6.0]
	var i := niveles.find(zoom)
	i = clampi((i if i >= 0 else 0) + paso, 0, niveles.size() - 1)
	# Acerca hacia el cursor.
	var antes := _a_pantalla(cursor)
	zoom = niveles[i]
	_aplicar_vista()
	_pan += antes - _a_pantalla(cursor)
	_aplicar_vista()


func _dibujar_encima() -> void:
	var esc := _escala()
	# Selección.
	var r := seleccion
	if _flotante:
		r = Rect2i(_flotante_pos, _flotante.get_size())
	if r.size.x > 0 and r.size.y > 0:
		var rr := Rect2(_a_pantalla(Vector2(r.position)), Vector2(r.size) * esc)
		_encima.draw_rect(rr, Color.BLACK, false, 3.0)
		_encima.draw_dashed_line(rr.position, rr.position + Vector2(rr.size.x, 0), Color.WHITE, 2.0, 8.0)
		_encima.draw_dashed_line(rr.position + Vector2(0, rr.size.y), rr.end, Color.WHITE, 2.0, 8.0)
		_encima.draw_dashed_line(rr.position, rr.position + Vector2(0, rr.size.y), Color.WHITE, 2.0, 8.0)
		_encima.draw_dashed_line(rr.position + Vector2(rr.size.x, 0), rr.end, Color.WHITE, 2.0, 8.0)
	# Cursor: el tamaño del pincel, con el color.
	var c := _a_pantalla(cursor)
	var radio := maxf(3.0, _radio() * esc)
	if herramienta in PINCELES or herramienta == "goma" or herramienta in FORMAS:
		_encima.draw_arc(c, radio + 1, 0, TAU, 32, Color.BLACK, 2.0)
		_encima.draw_arc(c, radio + 3, 0, TAU, 32, Color.WHITE if herramienta == "goma" else color, 2.0)
	_encima.draw_line(c - Vector2(8, 0), c + Vector2(8, 0), Color.BLACK, 1.5)
	_encima.draw_line(c - Vector2(0, 8), c + Vector2(0, 8), Color.BLACK, 1.5)


func _radio() -> float:
	match herramienta:
		"lapiz":
			return maxf(1.0, tamano * 0.25)
	return tamano / 2.0 * _presion


func _pintar_estado() -> void:
	var nombre := ""
	for h in HERRAMIENTAS:
		if h[0] == herramienta:
			nombre = h[1]
	var extra := ""
	if _confirmar == "publicar":
		extra = " · Start otra vez para publicar en la Plaza"
	elif _confirmar == "salir":
		extra = " · B otra vez para salir (el dibujo se guarda como borrador)"
	elif _flotante:
		extra = " · arrastra para colocar · A fuera o «Fijar» para soltarlo"
	_estado.text = "%s · %d px · %d %% · %s · zoom ×%s%s" % [nombre, int(tamano), int(opacidad * 100), _capa().nombre if not capas.is_empty() else "",
		str(zoom).trim_suffix(".0"), extra]


# ---------- Ratón y táctil ----------

func _raton(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var b := ev as InputEventMouseButton
		match b.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if b.pressed:
					cursor = _a_lienzo(b.position)
					_cambiar_zoom(1 if b.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
			MOUSE_BUTTON_MIDDLE:
				_desplazando_raton = b.pressed
			MOUSE_BUTTON_RIGHT:
				if b.pressed:
					_tomar_color(_a_lienzo(b.position))
			MOUSE_BUTTON_LEFT:
				en_panel = false
				cursor = _a_lienzo(b.position)
				if b.pressed:
					_empezar(cursor)
				else:
					_terminar()
		_encima.queue_redraw()
	elif ev is InputEventMouseMotion:
		var m := ev as InputEventMouseMotion
		if _desplazando_raton:
			_pan += m.relative
			_aplicar_vista()
			return
		cursor = _a_lienzo(m.position)
		_presion = clampf(m.pressure, 0.15, 1.0) if m.pressure > 0.0 and m.pen_inverted == false and m.pressure < 0.999 else 1.0
		if _pintando:
			_continuar(cursor)
		_encima.queue_redraw()


# ---------- Mando ----------

func _process(delta: float) -> void:
	if app.tapado(self):
		_a_antes = false
		return
	# Stick derecho: desplazar la vista.
	var der := Vector2.ZERO
	for d in Input.get_connected_joypads():
		var e := Vector2(Input.get_joy_axis(d, JOY_AXIS_RIGHT_X), Input.get_joy_axis(d, JOY_AXIS_RIGHT_Y))
		if e.length() > 0.2:
			der = e
	if der != Vector2.ZERO:
		_pan -= der * 700.0 * delta
		_aplicar_vista()
	if en_panel:
		return
	var v := Vector2.ZERO
	for d in Input.get_connected_joypads():
		var e := Vector2(Input.get_joy_axis(d, JOY_AXIS_LEFT_X), Input.get_joy_axis(d, JOY_AXIS_LEFT_Y))
		if e.length() > 0.18:
			v = e * e.length()   # curva: suave al principio, rápido a fondo
	var lento := 0.25
	if Input.is_action_pressed("ui_left"): v.x = -lento
	elif Input.is_action_pressed("ui_right"): v.x = lento
	if Input.is_action_pressed("ui_up"): v.y = -lento
	elif Input.is_action_pressed("ui_down"): v.y = lento
	if v != Vector2.ZERO:
		cursor = (cursor + v * VELOCIDAD * delta / sqrt(zoom)).clamp(Vector2.ZERO, Vector2(ANCHO - 1, ALTO - 1))
		_seguir_cursor()
		if _pintando:
			_continuar(cursor)
		_encima.queue_redraw()
	var a := Input.is_action_pressed("ui_accept")
	if a and not _a_antes:
		_presion = 1.0
		_empezar(cursor)
	elif not a and _a_antes:
		_terminar()
	_a_antes = a


## Con zoom, la vista sigue al pincel cuando se acerca al borde.
func _seguir_cursor() -> void:
	var p := _a_pantalla(cursor)
	var borde := 60.0
	var mover := Vector2.ZERO
	if p.x < borde: mover.x = borde - p.x
	elif p.x > _marco.size.x - borde: mover.x = _marco.size.x - borde - p.x
	if p.y < borde: mover.y = borde - p.y
	elif p.y > _marco.size.y - borde: mover.y = _marco.size.y - borde - p.y
	if mover != Vector2.ZERO:
		_pan += mover
		_aplicar_vista()


# ---------- Pintar ----------

func _empezar(p: Vector2) -> void:
	_confirmar = ""
	if not _capa().visible and herramienta not in ["cuentagotas", "seleccion"]:
		app.mostrar_estado("La capa «%s» está oculta: enséñala (ojo) para pintar en ella." % _capa().nombre, true)
		return
	_ultimo = p
	_inicio = p
	match herramienta:
		"cuentagotas":
			_tomar_color(p)
		"cubo":
			_fijar_flotante()
			_rellenar(Vector2i(p))
		"seleccion":
			if _flotante and Rect2(Vector2(_flotante_pos), Vector2(_flotante.get_size())).has_point(p):
				_arrastrando_flotante = true
				_agarre = p - Vector2(_flotante_pos)
			else:
				_fijar_flotante()
				seleccion = Rect2i(Vector2i(p), Vector2i.ZERO)
			_pintando = true
		"goma":
			_fijar_flotante()
			_guardar_deshacer()
			_pintando = true
			_borrar_segmento(p, p)
		_:
			_fijar_flotante()
			_trazo.fill(TRANSPARENTE)
			_caja = Rect2i()
			_pintando = true
			if herramienta in PINCELES:
				_estampar(p, p)
			_trazo_tex.update(_trazo)
	_encima.queue_redraw()


func _continuar(p: Vector2) -> void:
	if not _pintando:
		return
	match herramienta:
		"seleccion":
			if _arrastrando_flotante:
				_flotante_pos = Vector2i(p - _agarre)
				_colocar_flotante()
			else:
				seleccion = Rect2i(Vector2i(_inicio.min(p)), Vector2i((p - _inicio).abs()))
		"goma":
			_borrar_segmento(_ultimo, p)
		"linea", "rectangulo", "elipse":
			_trazo.fill(TRANSPARENTE)
			_caja = Rect2i()
			_forma(_inicio, p)
			_trazo_tex.update(_trazo)
		_:
			if herramienta in PINCELES:
				_estampar(_ultimo, p)
				_trazo_tex.update(_trazo)
	_ultimo = p


func _terminar() -> void:
	if not _pintando:
		return
	_pintando = false
	match herramienta:
		"seleccion":
			_arrastrando_flotante = false
			if not _flotante and (seleccion.size.x < 2 or seleccion.size.y < 2):
				seleccion = Rect2i()
			_construir_panel()
		"goma":
			pass
		_:
			if _caja.size.x > 0 and _caja.size.y > 0:
				_guardar_deshacer()
				var r := _caja.intersection(Rect2i(0, 0, ANCHO, ALTO))
				_capa().img.blend_rect(_trazo, r, r.position)
				_refrescar(actual)
			_trazo.fill(TRANSPARENTE)
			_trazo_tex.update(_trazo)
			_anotar_color()
	_encima.queue_redraw()


func _anotar_color() -> void:
	if herramienta == "goma":
		return
	recientes.erase(color.to_html(false))
	recientes.push_front(color.to_html(false))
	if recientes.size() > 8:
		recientes.resize(8)


func _ampliar_caja(r: Rect2i) -> void:
	_caja = r if _caja.size == Vector2i.ZERO else _caja.merge(r)


## Pinta un segmento con la herramienta actual en el búfer del trazo.
func _estampar(a: Vector2, b: Vector2) -> void:
	var r := _radio()
	var paso := maxf(1.0, r * (0.35 if herramienta != "aerografo" else 0.8))
	var n := maxi(1, int(a.distance_to(b) / paso))
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		match herramienta:
			"pincel", "lapiz":
				_disco(_trazo, p, r, Color(color, opacidad))
			"acuarela":
				var est := _estampa("suave", int(r))
				var pos := Vector2i(p) - Vector2i(int(r), int(r))
				_trazo.blend_rect(est, Rect2i(Vector2i.ZERO, est.get_size()), pos)
				_ampliar_caja(Rect2i(pos, est.get_size()))
			"aerografo":
				var c := Color(color, opacidad)
				for _i in int(r * 1.2) + 2:
					var ang := _rng.randf() * TAU
					var dist := sqrt(_rng.randf()) * r
					var q := Vector2i(p + Vector2(cos(ang), sin(ang)) * dist)
					if q.x >= 0 and q.y >= 0 and q.x < ANCHO and q.y < ALTO:
						_trazo.set_pixelv(q, c)
				_ampliar_caja(Rect2i(Vector2i(p) - Vector2i(int(r), int(r)), Vector2i(int(r) * 2 + 1, int(r) * 2 + 1)))
			"ceras", "caligrafia":
				var masc := _estampa(herramienta, int(r))
				var solido := Image.create(masc.get_width(), masc.get_height(), false, Image.FORMAT_RGBA8)
				solido.fill(Color(color, opacidad))
				var pos := Vector2i(p) - Vector2i(masc.get_width() / 2, masc.get_height() / 2)
				_trazo.blit_rect_mask(solido, masc, Rect2i(Vector2i.ZERO, masc.get_size()), pos)
				_ampliar_caja(Rect2i(pos, masc.get_size()))


## Círculo macizo por líneas (rápido): fija el color, no lo mezcla (no se oscurece al repasar).
func _disco(img: Image, p: Vector2, r: float, c: Color) -> void:
	var ri := int(ceil(r))
	for y in range(-ri, ri + 1):
		var yy := int(round(p.y)) + y
		if yy < 0 or yy >= ALTO:
			continue
		var dx := int(sqrt(maxf(0.0, r * r - y * y)))
		var x0 := clampi(int(round(p.x)) - dx, 0, ANCHO - 1)
		var x1 := clampi(int(round(p.x)) + dx, 0, ANCHO - 1)
		if x1 >= x0:
			img.fill_rect(Rect2i(x0, yy, x1 - x0 + 1, 1), c)
	_ampliar_caja(Rect2i(int(p.x) - ri - 1, int(p.y) - ri - 1, ri * 2 + 3, ri * 2 + 3))


## Estampas precalculadas: «suave» (acuarela, borde difuminado), «ceras» (con grano) y
## «caligrafia» (plumilla inclinada).
func _estampa(tipo: String, r: int) -> Image:
	r = maxi(r, 1)
	var clave := "%s_%d_%s_%.2f" % [tipo, r, color.to_html(false), opacidad]
	if tipo != "suave":
		clave = "%s_%d" % [tipo, r]
	if _estampas.has(clave):
		return _estampas[clave]
	var lado := r * 2 + 1
	var img := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	for y in lado:
		for x in lado:
			var d := Vector2(x - r, y - r)
			var a := 0.0
			match tipo:
				"suave":
					var t := d.length() / r
					a = clampf(1.0 - t, 0.0, 1.0)
					a = a * a * 0.18 * opacidad
					if a > 0.0:
						img.set_pixel(x, y, Color(color, a))
					continue
				"ceras":
					a = 1.0 if d.length() <= r and _rng.randf() < 0.55 else 0.0
				"caligrafia":
					var g := d.rotated(-PI / 4.0)
					a = 1.0 if (g.x * g.x) / float(r * r) + (g.y * g.y) / maxf(1.0, (r * 0.22) * (r * 0.22)) <= 1.0 else 0.0
			if a > 0.0:
				img.set_pixel(x, y, Color(1, 1, 1, a))
	if _estampas.size() > 60:
		_estampas.clear()
	_estampas[clave] = img
	return img


func _borrar_segmento(a: Vector2, b: Vector2) -> void:
	var r := _radio()
	var vacio := Color.WHITE if actual == 0 else TRANSPARENTE
	var n := maxi(1, int(a.distance_to(b) / maxf(1.0, r * 0.35)))
	_caja = Rect2i()
	for k in n + 1:
		_disco(_capa().img, a.lerp(b, float(k) / n), r, vacio)
	_refrescar(actual)


func _forma(a: Vector2, b: Vector2) -> void:
	var c := Color(color, opacidad)
	var r := maxf(1.0, _radio())
	match herramienta:
		"linea":
			_linea(a, b, r, c)
		"rectangulo":
			var mn := a.min(b)
			var mx := a.max(b)
			if relleno:
				_trazo.fill_rect(Rect2i(Vector2i(mn), Vector2i(mx - mn) + Vector2i.ONE), c)
				_ampliar_caja(Rect2i(Vector2i(mn), Vector2i(mx - mn) + Vector2i.ONE))
			else:
				_linea(mn, Vector2(mx.x, mn.y), r, c)
				_linea(Vector2(mx.x, mn.y), mx, r, c)
				_linea(mx, Vector2(mn.x, mx.y), r, c)
				_linea(Vector2(mn.x, mx.y), mn, r, c)
		"elipse":
			var centro := (a + b) / 2.0
			var rad := ((b - a) / 2.0).abs()
			if rad.x < 1 or rad.y < 1:
				return
			if relleno:
				for y in range(int(-rad.y), int(rad.y) + 1):
					var yy := int(centro.y) + y
					if yy < 0 or yy >= ALTO:
						continue
					var dx := int(rad.x * sqrt(maxf(0.0, 1.0 - float(y * y) / (rad.y * rad.y))))
					var x0 := clampi(int(centro.x) - dx, 0, ANCHO - 1)
					var x1 := clampi(int(centro.x) + dx, 0, ANCHO - 1)
					if x1 >= x0:
						_trazo.fill_rect(Rect2i(x0, yy, x1 - x0 + 1, 1), c)
				_ampliar_caja(Rect2i(Vector2i(centro - rad) - Vector2i.ONE, Vector2i(rad * 2) + Vector2i(3, 3)))
			else:
				var pasos := maxi(24, int((rad.x + rad.y) * 1.2))
				var antes := centro + Vector2(rad.x, 0)
				for k in range(1, pasos + 1):
					var ang := TAU * k / pasos
					var p := centro + Vector2(cos(ang) * rad.x, sin(ang) * rad.y)
					_linea(antes, p, r, c)
					antes = p


func _linea(a: Vector2, b: Vector2, r: float, c: Color) -> void:
	var n := maxi(1, int(a.distance_to(b) / maxf(1.0, r * 0.4)))
	for k in n + 1:
		_disco(_trazo, a.lerp(b, float(k) / n), r, c)


func _tomar_color(p: Vector2) -> void:
	var q := Vector2i(p)
	if q.x < 0 or q.y < 0 or q.x >= ANCHO or q.y >= ALTO:
		return
	var c := _compuesta(false).get_pixelv(q)
	if c.a < 0.05:
		return
	color = Color(c, 1.0)
	app.mostrar_estado("Color tomado: #%s" % color.to_html(false))
	_construir_panel()


## Las capas visibles juntas (con su opacidad si `exacta`; para muestrear basta sin ella).
func _compuesta(exacta: bool) -> Image:
	var res := Image.create(ANCHO, ALTO, false, Image.FORMAT_RGBA8)
	res.fill(TRANSPARENTE)
	for c in capas:
		if not c.visible:
			continue
		var img: Image = c.img
		if exacta and c.opacidad < 0.999:
			img = _con_opacidad(img, c.opacidad)
		res.blend_rect(img, Rect2i(0, 0, ANCHO, ALTO), Vector2i.ZERO)
	return res


static func _con_opacidad(img: Image, f: float) -> Image:
	var datos := img.get_data()
	var i := 3
	var n := datos.size()
	while i < n:
		datos[i] = int(datos[i] * f)
		i += 4
	return Image.create_from_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, datos)


## Bote de relleno: rellena la zona del color tocado (mirando todas las capas visibles, así se
## puede pintar en una capa nueva lo que se dibujó en otra) con el color y la opacidad elegidos.
func _rellenar(p: Vector2i) -> void:
	if p.x < 0 or p.y < 0 or p.x >= ANCHO or p.y >= ALTO:
		return
	var datos := _compuesta(false).get_data()
	var w := ANCHO
	var h := ALTO
	var i0 := (p.y * w + p.x) * 4
	var tr := datos[i0]
	var tg := datos[i0 + 1]
	var tb := datos[i0 + 2]
	var ta := datos[i0 + 3]
	var tol := tolerancia * 3
	var hecho := PackedByteArray()
	hecho.resize(w * h)
	var salida := PackedByteArray()
	salida.resize(w * h * 4)
	var cr := int(color.r8)
	var cg := int(color.g8)
	var cb := int(color.b8)
	var ca := int(opacidad * 255)
	var pila := PackedInt32Array([p.y * w + p.x])
	var mn := Vector2i(p)
	var mx := Vector2i(p)
	var cuenta := 0
	while not pila.is_empty():
		var idx := pila[pila.size() - 1]
		pila.resize(pila.size() - 1)
		var y := idx / w
		var x := idx % w
		if hecho[idx]:
			continue
		var xl := x
		while xl >= 0:
			var j := (y * w + xl)
			if hecho[j]:
				break
			var k := j * 4
			if absi(datos[k] - tr) + absi(datos[k + 1] - tg) + absi(datos[k + 2] - tb) + absi(datos[k + 3] - ta) > tol:
				break
			xl -= 1
		xl += 1
		var xr := x
		while xr < w:
			var j := (y * w + xr)
			if hecho[j]:
				break
			var k := j * 4
			if absi(datos[k] - tr) + absi(datos[k + 1] - tg) + absi(datos[k + 2] - tb) + absi(datos[k + 3] - ta) > tol:
				break
			xr += 1
		if xr <= xl:
			continue
		mn.x = mini(mn.x, xl)
		mx.x = maxi(mx.x, xr - 1)
		mn.y = mini(mn.y, y)
		mx.y = maxi(mx.y, y)
		var arriba := false
		var abajo := false
		for xx in range(xl, xr):
			var j := y * w + xx
			hecho[j] = 1
			var o := j * 4
			salida[o] = cr
			salida[o + 1] = cg
			salida[o + 2] = cb
			salida[o + 3] = ca
			cuenta += 1
			# Semillas en las filas de arriba y abajo (una por tramo).
			if y > 0:
				var ja := j - w
				var ka := ja * 4
				var dentro := not hecho[ja] and absi(datos[ka] - tr) + absi(datos[ka + 1] - tg) + absi(datos[ka + 2] - tb) + absi(datos[ka + 3] - ta) <= tol
				if dentro and not arriba:
					pila.append(ja)
				arriba = dentro
			if y < h - 1:
				var jb := j + w
				var kb := jb * 4
				var dentro_b := not hecho[jb] and absi(datos[kb] - tr) + absi(datos[kb + 1] - tg) + absi(datos[kb + 2] - tb) + absi(datos[kb + 3] - ta) <= tol
				if dentro_b and not abajo:
					pila.append(jb)
				abajo = dentro_b
	if cuenta == 0:
		return
	_guardar_deshacer()
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, salida)
	# Un píxel de más alrededor tapa el borde de las líneas.
	var r := Rect2i(mn, mx - mn + Vector2i.ONE)
	_capa().img.blend_rect(img, r, r.position)
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var rd := Rect2i(r.position, r.size).intersection(Rect2i(-d, Vector2i(w, h)))
		_capa().img.blend_rect(img, rd, rd.position + d)
	_refrescar(actual)
	_anotar_color()


# ---------- Selección ----------

func _sel_valida() -> Rect2i:
	return seleccion.intersection(Rect2i(0, 0, ANCHO, ALTO))


func _copiar(cortar: bool) -> void:
	var r := _sel_valida()
	if _flotante:
		_portapapeles = _flotante.duplicate()
		if cortar:
			_flotante = null
			_flotante_vista.visible = false
		return
	if r.size.x < 1 or r.size.y < 1:
		app.mostrar_estado("Primero elige una zona con la herramienta Selección.", true)
		return
	_portapapeles = _capa().img.get_region(r)
	if cortar:
		_guardar_deshacer()
		_capa().img.fill_rect(r, Color.WHITE if actual == 0 else TRANSPARENTE)
		_refrescar(actual)
	app.mostrar_estado("Cortado." if cortar else "Copiado.")


func _pegar() -> void:
	if _portapapeles == null:
		app.mostrar_estado("No hay nada copiado.", true)
		return
	_fijar_flotante()
	_flotante = _portapapeles.duplicate()
	var pos := Vector2i(cursor) - _flotante.get_size() / 2
	_flotante_pos = pos
	herramienta = "seleccion"
	_colocar_flotante()
	_construir_panel()


## Levanta lo seleccionado para moverlo (como «cortar + pegar» en el mismo sitio).
func _levantar() -> void:
	var r := _sel_valida()
	if r.size.x < 1 or r.size.y < 1:
		return
	_guardar_deshacer()
	_flotante = _capa().img.get_region(r)
	_capa().img.fill_rect(r, Color.WHITE if actual == 0 else TRANSPARENTE)
	_refrescar(actual)
	_flotante_pos = r.position
	_colocar_flotante()


func _colocar_flotante() -> void:
	if _flotante == null:
		_flotante_vista.visible = false
		return
	_flotante_vista.texture = ImageTexture.create_from_image(_flotante)
	_flotante_vista.position = Vector2(_flotante_pos)
	_flotante_vista.size = Vector2(_flotante.get_size())
	_flotante_vista.visible = true
	_encima.queue_redraw()


func _fijar_flotante() -> void:
	if _flotante == null:
		return
	if _deshacer.is_empty() or _deshacer.back().get("i", -1) != actual:
		_guardar_deshacer()
	_capa().img.blend_rect(_flotante, Rect2i(Vector2i.ZERO, _flotante.get_size()), _flotante_pos)
	_refrescar(actual)
	seleccion = Rect2i(_flotante_pos, _flotante.get_size())
	_flotante = null
	_flotante_vista.visible = false
	_encima.queue_redraw()


func _voltear() -> void:
	if _flotante:
		_flotante.flip_x()
		_colocar_flotante()
		return
	var r := _sel_valida()
	if r.size.x < 1:
		r = Rect2i(0, 0, ANCHO, ALTO)
	_guardar_deshacer()
	var trozo: Image = _capa().img.get_region(r)
	trozo.flip_x()
	_capa().img.blit_rect(trozo, Rect2i(Vector2i.ZERO, trozo.get_size()), r.position)
	_refrescar(actual)


func _borrar_sel() -> void:
	if _flotante:
		_flotante = null
		_flotante_vista.visible = false
		_encima.queue_redraw()
		return
	var r := _sel_valida()
	if r.size.x < 1:
		return
	_guardar_deshacer()
	_capa().img.fill_rect(r, Color.WHITE if actual == 0 else TRANSPARENTE)
	_refrescar(actual)


# ---------- Capas (acciones) ----------

func _capa_mas() -> void:
	if capas.size() >= MAX_CAPAS:
		app.mostrar_estado("Como mucho %d capas." % MAX_CAPAS, true)
		return
	_fijar_flotante()
	_guardar_deshacer_todo()
	var n := 1
	var nombres := capas.map(func(c): return c.nombre)
	while ("Capa %d" % n) in nombres:
		n += 1
	capas.insert(actual + 1, _capa_nueva("Capa %d" % n))
	actual += 1
	_rehacer_vistas()


func _capa_borrar() -> void:
	if capas.size() <= 1:
		return
	_fijar_flotante()
	_guardar_deshacer_todo()
	capas[actual].vista.queue_free()
	capas.remove_at(actual)
	actual = clampi(actual - 1, 0, capas.size() - 1)
	_rehacer_vistas()


func _capa_mover(paso: int) -> void:
	var j := actual + paso
	if j < 0 or j >= capas.size():
		return
	_fijar_flotante()
	_guardar_deshacer_todo()
	var c: Dictionary = capas[actual]
	capas[actual] = capas[j]
	capas[j] = c
	actual = j
	_rehacer_vistas()


func _capa_combinar() -> void:
	if actual == 0:
		return
	_fijar_flotante()
	_guardar_deshacer_todo()
	var arriba: Dictionary = capas[actual]
	var abajo: Dictionary = capas[actual - 1]
	var img: Image = arriba.img if arriba.opacidad >= 0.999 else _con_opacidad(arriba.img, arriba.opacidad)
	if arriba.visible:
		abajo.img.blend_rect(img, Rect2i(0, 0, ANCHO, ALTO), Vector2i.ZERO)
		abajo.tex.update(abajo.img)
	arriba.vista.queue_free()
	capas.remove_at(actual)
	actual -= 1
	_rehacer_vistas()


func _capa_visible(i: int) -> void:
	capas[i].visible = not capas[i].visible
	_rehacer_vistas()


func _capa_opacidad(d: int) -> void:
	_capa().opacidad = clampf(_capa().opacidad + d * 0.1, 0.0, 1.0)
	_rehacer_vistas()


# ---------- Panel de herramientas ----------

func _construir_panel() -> void:
	if en_panel and _foco < _controles.size():
		_clave_foco = _controles[_foco].clave
	for c in _panel_caja.get_children():
		_panel_caja.remove_child(c)
		c.queue_free()
	_controles.clear()
	_seccion("Herramientas")
	var rej := GridContainer.new()
	rej.columns = 5
	rej.add_theme_constant_override("h_separation", 6)
	rej.add_theme_constant_override("v_separation", 6)
	_panel_caja.add_child(rej)
	for h in HERRAMIENTAS:
		var id: String = h[0]
		rej.add_child(_boton("h_" + id, h[2], "", func():
			_fijar_flotante()
			herramienta = id
			_construir_panel(), herramienta == id, h[1]))
	_seccion("Pincel")
	_deslizador("tamano", "Grosor", func(): return "%d px" % int(tamano), func(d: int):
		tamano = clampf(tamano + d * maxf(1.0, tamano * 0.15), 1.0, 120.0)
		_encima.queue_redraw())
	_deslizador("opacidad", "Opacidad", func(): return "%d %%" % int(opacidad * 100), func(d: int):
		opacidad = clampf(opacidad + d * 0.05, 0.05, 1.0)
		_estampas.clear())
	if herramienta in FORMAS:
		var f := HBoxContainer.new()
		f.add_theme_constant_override("separation", 6)
		_panel_caja.add_child(f)
		f.add_child(_boton("contorno", "dib_contorno", "Contorno", func(): relleno = false; _construir_panel(), not relleno))
		f.add_child(_boton("relleno", "dib_relleno", "Relleno", func(): relleno = true; _construir_panel(), relleno))
	if herramienta == "cubo":
		_deslizador("tolerancia", "Tolerancia", func(): return str(tolerancia), func(d: int): tolerancia = clampi(tolerancia + d * 8, 0, 255))
	if herramienta == "seleccion" or _flotante or seleccion.size.x > 0:
		var s := GridContainer.new()
		s.columns = 3
		s.add_theme_constant_override("h_separation", 6)
		s.add_theme_constant_override("v_separation", 6)
		_panel_caja.add_child(s)
		s.add_child(_boton("copiar", "lista", "Copiar", func(): _copiar(false)))
		s.add_child(_boton("cortar", "dib_borrar", "Cortar", func(): _copiar(true); _construir_panel()))
		s.add_child(_boton("pegar", "archivo", "Pegar", _pegar))
		s.add_child(_boton("levantar", "dib_mover", "Mover", func(): _levantar(); _construir_panel()))
		s.add_child(_boton("voltear", "dib_voltear", "Voltear", _voltear))
		s.add_child(_boton("fijar", "mas", "Fijar", func(): _fijar_flotante(); seleccion = Rect2i(); _construir_panel()))
	_seccion("Color")
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 10)
	_panel_caja.add_child(fila)
	var muestra := PanelContainer.new()
	muestra.custom_minimum_size = Vector2(54, 54)
	muestra.add_theme_stylebox_override("panel", Tema.caja(color, 12, 0, 2, Tema.TEXTO_TENUE, 0))
	fila.add_child(muestra)
	var col_hsv := VBoxContainer.new()
	col_hsv.size_flags_horizontal = SIZE_EXPAND_FILL
	fila.add_child(col_hsv)
	_deslizador("matiz", "Tono", func(): return "%d°" % int(color.h * 360), func(d: int):
		color = Color.from_hsv(fposmod(color.h + d * 0.02, 1.0), maxf(color.s, 0.01), maxf(color.v, 0.01))
		_construir_panel(), col_hsv)
	_deslizador("satur", "Intensidad", func(): return "%d %%" % int(color.s * 100), func(d: int):
		color = Color.from_hsv(color.h, clampf(color.s + d * 0.05, 0, 1), color.v)
		_construir_panel(), col_hsv)
	_deslizador("brillo", "Luz", func(): return "%d %%" % int(color.v * 100), func(d: int):
		color = Color.from_hsv(color.h, color.s, clampf(color.v + d * 0.05, 0, 1))
		_construir_panel(), col_hsv)
	var pal := GridContainer.new()
	pal.columns = 8
	pal.add_theme_constant_override("h_separation", 5)
	pal.add_theme_constant_override("v_separation", 5)
	_panel_caja.add_child(pal)
	var todos: Array = PALETA.duplicate()
	for r in recientes:
		if not ("#" + r) in todos:
			todos.append("#" + r)
	for i in todos.size():
		var c := Color(todos[i])
		pal.add_child(_muestra_color("c_%d" % i, c))
	_seccion("Capas")
	for i in range(capas.size() - 1, -1, -1):
		_fila_capa(i)
	var acc := GridContainer.new()
	acc.columns = 5
	acc.add_theme_constant_override("h_separation", 6)
	_panel_caja.add_child(acc)
	acc.add_child(_boton("capa_mas", "mas", "", _capa_mas, false, "Capa nueva"))
	acc.add_child(_boton("capa_sube", "dib_subir", "", func(): _capa_mover(1); _construir_panel(), false, "Subir capa"))
	acc.add_child(_boton("capa_baja", "dib_bajar", "", func(): _capa_mover(-1); _construir_panel(), false, "Bajar capa"))
	acc.add_child(_boton("capa_comb", "dib_combinar", "", func(): _capa_combinar(); _construir_panel(), false, "Combinar con la de abajo"))
	acc.add_child(_boton("capa_borra", "dib_borrar", "", func(): _capa_borrar(); _construir_panel(), false, "Borrar capa"))
	_deslizador("capa_op", "Opacidad de la capa", func(): return "%d %%" % int(_capa().opacidad * 100), func(d: int): _capa_opacidad(d))
	_seccion("Dibujo")
	var ed := GridContainer.new()
	ed.columns = 3
	ed.add_theme_constant_override("h_separation", 6)
	ed.add_theme_constant_override("v_separation", 6)
	_panel_caja.add_child(ed)
	ed.add_child(_boton("deshacer", "dib_deshacer", "Deshacer", func(): _deshacer_uno(_deshacer, _rehacer)))
	ed.add_child(_boton("rehacer", "dib_rehacer", "Rehacer", func(): _deshacer_uno(_rehacer, _deshacer)))
	ed.add_child(_boton("zoom", "dib_zoom", "Zoom ×%s" % str(zoom).trim_suffix(".0"), func(): _cambiar_zoom(1 if zoom < 6.0 else -10); _construir_panel()))
	ed.add_child(_boton("publicar", "galeria", "Publicar", _publicar))
	ed.add_child(_boton("exportar", "carpeta", "Exportar", _exportar))
	ed.add_child(_boton("nuevo", "archivo", "Nuevo", func():
		_guardar_deshacer_todo()
		_nuevo()
		_construir_panel()))
	ed.add_child(_boton("salir", "volver", "Salir", _salir))
	# Foco donde estaba.
	_foco = 0
	for i in _controles.size():
		if _controles[i].clave == _clave_foco:
			_foco = i
	_marcar_foco()
	_rehacer_vistas()
	_pintar_estado()


func _seccion(texto: String) -> void:
	var l := Tema.etiqueta(14, Tema.TEXTO_SUAVE, true)
	l.text = texto.to_upper()
	_panel_caja.add_child(l)


func _boton(clave: String, icono: String, texto: String, accion: Callable, activo := false, ayuda_txt := "") -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Tema.caja(Tema.ACENTO if activo else Tema.SUPERFICIE, 12, 0, 0, Tema.ACENTO, 6))
	p.tooltip_text = ayuda_txt if ayuda_txt != "" else texto
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(v)
	var ic := Tema.icono(icono, 30, Color.WHITE if activo else Tema.TEXTO)
	ic.size_flags_horizontal = SIZE_SHRINK_CENTER
	v.add_child(ic)
	if texto != "":
		var l := Tema.etiqueta(12, Color.WHITE if activo else Tema.TEXTO, true)
		l.text = texto
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = MOUSE_FILTER_IGNORE
		v.add_child(l)
	p.custom_minimum_size = Vector2(56, 52 if texto == "" else 64)
	if texto != "":
		p.size_flags_horizontal = SIZE_EXPAND_FILL
	_registrar(clave, p, accion, Callable())
	return p


func _muestra_color(clave: String, c: Color) -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(32, 32)
	var igual := c.to_html(false) == color.to_html(false)
	p.add_theme_stylebox_override("panel", Tema.caja(c, 8, 0, 3 if igual else 1, Tema.ACENTO if igual else Tema.TEXTO_TENUE, 0))
	_registrar(clave, p, func():
		color = c
		if herramienta in ["goma", "cuentagotas", "seleccion"]:
			herramienta = "pincel"
		_construir_panel(), Callable())
	return p


func _deslizador(clave: String, nombre: String, valor: Callable, ajuste: Callable, dentro: Control = null) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	(dentro if dentro else _panel_caja).add_child(h)
	var menos := _flecha("◀", func(): ajuste.call(-1); _refrescar_panel())
	h.add_child(menos)
	var p := PanelContainer.new()
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE, 10, 0, 0, Tema.ACENTO, 6))
	var l := Tema.etiqueta(14, Tema.TEXTO, true)
	l.text = "%s: %s" % [nombre, valor.call()]
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(l)
	h.add_child(p)
	h.add_child(_flecha("▶", func(): ajuste.call(1); _refrescar_panel()))
	_registrar(clave, p, func(): ajuste.call(1); _refrescar_panel(), func(d: int): ajuste.call(d); _refrescar_panel())


func _flecha(t: String, accion: Callable) -> Control:
	var b := PanelContainer.new()
	b.custom_minimum_size = Vector2(30, 30)
	b.add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE, 10, 0))
	var l := Tema.etiqueta(14, Tema.TEXTO, true)
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(l)
	Tema.clicable(b, accion)
	return b


func _fila_capa(i: int) -> void:
	var c: Dictionary = capas[i]
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	_panel_caja.add_child(h)
	var ojo := _boton("ojo_%d" % i, "dib_ojo" if c.visible else "dib_ojo_no", "", func(): _capa_visible(i); _construir_panel(), false, "Mostrar u ocultar")
	ojo.custom_minimum_size = Vector2(44, 40)
	h.add_child(ojo)
	var p := PanelContainer.new()
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", Tema.caja(Tema.ACENTO if i == actual else Tema.SUPERFICIE, 10, 0, 0, Tema.ACENTO, 8))
	var l := Tema.etiqueta(15, Color.WHITE if i == actual else Tema.TEXTO, true)
	l.text = "%s%s" % [c.nombre, ("  · %d %%" % int(c.opacidad * 100)) if c.opacidad < 0.999 else ""]
	l.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(l)
	h.add_child(p)
	_registrar("capa_%d" % i, p, func():
		_fijar_flotante()
		actual = i
		_construir_panel(), Callable())


func _registrar(clave: String, nodo: Control, accion: Callable, ajuste: Callable) -> void:
	var i := _controles.size()
	_controles.append({"clave": clave, "nodo": nodo, "accion": accion, "ajuste": ajuste})
	Tema.clicable(nodo, func():
		_foco = i
		accion.call())


## Tras un deslizador, basta con repintar el panel (sin perder el foco).
func _refrescar_panel() -> void:
	_construir_panel()


func _marcar_foco() -> void:
	for i in _controles.size():
		var n: Control = _controles[i].nodo
		var aro: Panel = n.get_node_or_null("aro")
		if aro == null:
			aro = Panel.new()
			aro.name = "aro"
			var s := StyleBoxFlat.new()
			s.draw_center = false
			s.border_color = Tema.FAVORITO
			s.set_border_width_all(3)
			s.set_corner_radius_all(12)
			aro.add_theme_stylebox_override("panel", s)
			aro.mouse_filter = MOUSE_FILTER_IGNORE
			aro.set_anchors_preset(PRESET_FULL_RECT)
			n.add_child(aro)
		aro.visible = en_panel and i == _foco
	if en_panel and _foco < _controles.size():
		var n: Control = _controles[_foco].nodo
		(func():
			if is_instance_valid(n) and n.is_inside_tree() and _panel_scroll.is_ancestor_of(n):
				_panel_scroll.ensure_control_visible(n)).call_deferred()


## Cruceta en el panel: al control más cercano en esa dirección.
func _mover_foco(d: Vector2i) -> void:
	if _controles.is_empty():
		return
	var actual_r: Rect2 = _controles[_foco].nodo.get_global_rect()
	var c := actual_r.get_center()
	var mejor := -1
	var mejor_p := INF
	for i in _controles.size():
		if i == _foco:
			continue
		var r: Rect2 = _controles[i].nodo.get_global_rect()
		var o := r.get_center() - c
		var adelante := o.x * d.x + o.y * d.y
		if adelante <= 2.0:
			continue
		var p := adelante + (absf(o.x * d.y) + absf(o.y * d.x)) * 2.5
		if p < mejor_p:
			mejor_p = p
			mejor = i
	if mejor >= 0:
		_foco = mejor
		_marcar_foco()


# ---------- Guardar, publicar, salir ----------

static func dir_borrador() -> String:
	return Perfiles.archivo("dibujo_borrador")


func _guardar_borrador() -> void:
	_fijar_flotante()
	var dir := dir_borrador()
	DirAccess.make_dir_recursive_absolute(dir)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	var meta: Array = []
	for i in capas.size():
		capas[i].img.save_png(dir.path_join("capa_%d.png" % i))
		meta.append({"nombre": capas[i].nombre, "visible": capas[i].visible, "opacidad": capas[i].opacidad})
	var fa := FileAccess.open(dir.path_join("dibujo.json"), FileAccess.WRITE)
	if fa:
		fa.store_string(JSON.stringify({"capas": meta, "actual": actual, "color": color.to_html(), "tamano": tamano,
			"herramienta": herramienta, "recientes": recientes}))


func _cargar_borrador() -> bool:
	var dir := dir_borrador()
	var f := dir.path_join("dibujo.json")
	if not FileAccess.file_exists(f):
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(f))
	if typeof(d) != TYPE_DICTIONARY:
		return false
	var foto: Array = []
	var meta: Array = d.get("capas", [])
	for i in meta.size():
		var img := Image.load_from_file(dir.path_join("capa_%d.png" % i))
		if img == null:
			return false
		img.convert(Image.FORMAT_RGBA8)
		if img.get_size() != Vector2i(ANCHO, ALTO):
			img.resize(ANCHO, ALTO)
		foto.append({"img": img, "visible": bool(meta[i].get("visible", true)), "opacidad": float(meta[i].get("opacidad", 1.0)), "nombre": str(meta[i].get("nombre", "Capa"))})
	if foto.is_empty():
		return false
	_poner_foto(foto, int(d.get("actual", 0)))
	color = Color(str(d.get("color", "#1d2230")))
	tamano = float(d.get("tamano", 8.0))
	herramienta = str(d.get("herramienta", "pincel"))
	recientes = Array(d.get("recientes", []))
	app.mostrar_estado("Sigues con tu dibujo de antes (Nuevo para empezar otro).")
	return true


static func hay_borrador() -> bool:
	return FileAccess.file_exists(dir_borrador().path_join("dibujo.json"))


func _borrar_borrador() -> void:
	var dir := dir_borrador()
	if DirAccess.dir_exists_absolute(dir):
		for f in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(f))


func _publicar() -> void:
	if _confirmar != "publicar":
		_confirmar = "publicar"
		_pintar_estado()
		app.mostrar_estado("¿Publicar en la Plaza? Start (o Publicar) otra vez para confirmar.")
		return
	_fijar_flotante()
	var img := _compuesta(true)
	var r := Plaza.publicar(img)
	app.mostrar_estado("Publicado en la Plaza." if r != "" else "No se pudo guardar el dibujo.", r == "")
	if r != "":
		_borrar_borrador()
		_cambios = false
		publicado.emit()
		cerrar()


func _exportar() -> void:
	_fijar_flotante()
	var dir := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("Plaii")
	DirAccess.make_dir_recursive_absolute(dir)
	var r := dir.path_join("dibujo_%s.png" % Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_"))
	var ok := _compuesta(true).save_png(r) == OK
	app.mostrar_estado(("Guardado en %s" % r) if ok else "No se pudo exportar.", not ok)


func _salir() -> void:
	if _cambios and _confirmar != "salir":
		_confirmar = "salir"
		_pintar_estado()
		app.mostrar_estado("¿Salir? Se guarda como borrador para seguir luego. B (o Salir) otra vez.")
		return
	if _cambios:
		_guardar_borrador()
	cerrar()


func cerrar() -> void:
	var sp := SegundaPantalla.instancia
	if _en_segunda and sp:
		sp.quitar(_panel_raiz)
		_panel_raiz.queue_free()
	app.cerrar_modal(self)
	queue_free()


# ---------- Interfaz de ventana para App ----------

func titulo() -> String:
	return "Estudio de dibujo"


func ayuda() -> Array:
	if en_panel:
		return [["B", "Lienzo"], ["◀▶", "Ajustar"], ["A", "Pulsar"]]
	return [["B", "Salir"], ["Y", "Herramientas"], ["X", "Deshacer"], ["Start", "Publicar"], ["A", "Pintar"]]


func ocupado() -> bool:
	return not en_panel   # en el lienzo, la cruceta mueve el pincel


func rueda(paso: int) -> void:
	if en_panel:
		_mover_foco(Vector2i(0, paso))


func mover(d: Vector2i) -> void:
	if not en_panel:
		return
	var aj: Callable = _controles[_foco].ajuste if _foco < _controles.size() else Callable()
	if d.x != 0 and aj.is_valid():
		aj.call(d.x)
		return
	_mover_foco(d)


func _cambiar_panel(si: bool) -> void:
	en_panel = si
	if si and _pintando:
		_terminar()
	_marcar_foco()
	app.actualizar_ayuda()


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("accion_y"):
		_cambiar_panel(not en_panel)
	elif event.is_action_pressed("ui_cancel"):
		if en_panel:
			_cambiar_panel(false)
		elif _pintando:
			_pintando = false
			_trazo.fill(TRANSPARENTE)
			_trazo_tex.update(_trazo)
		elif _flotante or seleccion.size.x > 0:
			_fijar_flotante()
			seleccion = Rect2i()
			_construir_panel()
		else:
			_salir()
	elif event.is_action_pressed("ui_accept") and en_panel:
		if _foco < _controles.size():
			_controles[_foco].accion.call()
	elif event.is_action_pressed("accion_x"):
		_deshacer_uno(_deshacer, _rehacer)
	elif event.is_action_pressed("reescanear"):
		_deshacer_uno(_rehacer, _deshacer)
	elif event.is_action_pressed("seccion_anterior") or event.is_action_pressed("seccion_siguiente"):
		var mas := event.is_action_pressed("seccion_siguiente")
		tamano = clampf(tamano * (1.25 if mas else 0.8), 1.0, 120.0)
		_encima.queue_redraw()
		_pintar_estado()
		if en_panel:
			_construir_panel()
	elif event.is_action_pressed("sistema_anterior") or event.is_action_pressed("sistema_siguiente"):
		_cambiar_zoom(1 if event.is_action_pressed("sistema_siguiente") else -1)
	elif event.is_action_pressed("filtro"):
		_publicar()
	_encima.queue_redraw()
