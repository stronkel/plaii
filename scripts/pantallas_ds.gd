class_name PantallasDS
extends Control
## Las dos pantallas de DS y 3DS. El núcleo las da apiladas en una sola imagen (arriba la superior,
## abajo la táctil; en 3DS la de abajo es más estrecha y va centrada). Aquí se cortan y se colocan:
##  · apiladas: una encima de otra (como la consola)
##  · lado: una al lado de otra
##  · grande: una grande y la otra pequeña al lado (pantallas anchas: tele, PC, Deck)
##  · una: solo una; L3 o F9 cambia cuál
## Con segunda pantalla (portátiles de doble pantalla), cada una va a su pantalla física.
## El táctil se traduce a coordenadas del frame entero, que es lo que espera el núcleo.

signal toque_externo(cursor: Vector2, pulsado: bool)

const DISTRIBUCIONES := ["auto", "apiladas", "lado", "grande", "una"]
const NOMBRES := {"auto": "Automática", "apiladas": "Una encima de otra", "lado": "Lado a lado",
	"grande": "Grande y pequeña", "una": "Solo una (L3 cambia)"}
const PEQUENA := 0.34            # tamaño de la pequeña en «grande»

var tex: Texture2D
var region := {"superior": Rect2(), "inferior": Rect2()}   # en píxeles del frame
var tam_frame := Vector2.ZERO
var vistas := {}                 # "superior"/"inferior" → TextureRect en esta pantalla
var externa := ""                # cuál va a la segunda pantalla ("" = ninguna)
var vista_externa: TextureRect
var intercambiadas := false      # la principal es la de abajo (en «una» y «grande»)


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	for nombre in ["superior", "inferior"]:
		var r := TextureRect.new()
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_SCALE
		r.mouse_filter = MOUSE_FILTER_IGNORE
		r.texture = AtlasTexture.new()
		add_child(r)
		vistas[nombre] = r
	resized.connect(colocar)


static func distribucion_elegida() -> String:
	var d := str(Config.obtener(["interfaz", "pantallas_ds"], "auto"))
	return d if d in DISTRIBUCIONES else "auto"


func distribucion() -> String:
	var d := distribucion_elegida()
	return PerfilDispositivo.distribucion_ds(size) if d == "auto" else d


## ¿La imagen trae las dos pantallas apiladas? (si el núcleo da otra cosa, se muestra tal cual)
func valida() -> bool:
	return region.inferior.size.x > 0


## Lee el tamaño del frame y recalcula los cortes (el núcleo puede cambiarlo, p. ej. en 3DS).
func actualizar(p_tex: Texture2D) -> void:
	if p_tex == null:
		return
	var t := Vector2(p_tex.get_width(), p_tex.get_height())
	if p_tex == tex and t == tam_frame:
		return
	tex = p_tex
	tam_frame = t
	region.superior = Rect2()
	region.inferior = Rect2()
	if t.y >= t.x * 1.2:   # más alta que ancha: dos pantallas apiladas
		var media := floorf(t.y / 2.0)
		region.superior = Rect2(0, 0, t.x, media)
		var ancho_inf := minf(t.x, roundf(media * 4.0 / 3.0))   # 3DS: 320 de 400
		region.inferior = Rect2(floorf((t.x - ancho_inf) / 2.0), t.y - media, ancho_inf, media)
	for nombre in vistas:
		var a: AtlasTexture = vistas[nombre].texture
		a.atlas = tex
		a.region = region[nombre]
	if vista_externa:
		var ae: AtlasTexture = vista_externa.texture
		ae.atlas = tex
		ae.region = region.get(externa, Rect2())
	colocar()


func poner_material(mat: Material, filtro: int) -> void:
	for v in vistas.values():
		v.material = mat
		v.texture_filter = filtro
	if vista_externa:
		vista_externa.texture_filter = filtro


func intercambiar() -> void:
	intercambiadas = not intercambiadas
	colocar()


# ---------- Segunda pantalla ----------

## Crea la vista para la segunda pantalla con la pantalla del juego que le toca.
func vista_para_segunda(cual: String) -> TextureRect:
	externa = cual
	vista_externa = TextureRect.new()
	vista_externa.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vista_externa.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vista_externa.mouse_filter = MOUSE_FILTER_STOP
	var a := AtlasTexture.new()
	a.atlas = tex
	a.region = region.get(cual, Rect2())
	vista_externa.texture = a
	vista_externa.gui_input.connect(_entrada_externa)
	var negro := ColorRect.new()
	negro.color = Color.BLACK
	negro.show_behind_parent = true
	negro.set_anchors_preset(PRESET_FULL_RECT)
	negro.mouse_filter = MOUSE_FILTER_IGNORE
	vista_externa.add_child(negro)
	colocar()
	return vista_externa


func sin_segunda() -> void:
	externa = ""
	vista_externa = null
	colocar()


func _entrada_externa(event: InputEvent) -> void:
	if externa != "inferior" or not (event is InputEventMouse):
		return
	var r := _rect_imagen(vista_externa)
	var local: Vector2 = (event.position - r.position) / r.size
	if local.x < 0 or local.y < 0 or local.x > 1 or local.y > 1:
		if event is InputEventMouseButton and not event.pressed:
			toque_externo.emit(_a_frame(local.clamp(Vector2.ZERO, Vector2.ONE)), false)
		return
	var pulsado: bool = (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0 if event is InputEventMouseMotion else event.pressed
	toque_externo.emit(_a_frame(local), pulsado)


## Rectángulo que ocupa de verdad la imagen dentro de un TextureRect con proporción mantenida.
static func _rect_imagen(t: TextureRect) -> Rect2:
	var ts: Vector2 = t.texture.get_size() if t.texture else Vector2.ONE
	if ts.x <= 0 or ts.y <= 0:
		return Rect2(Vector2.ZERO, t.size)
	var e := minf(t.size.x / ts.x, t.size.y / ts.y)
	var s := ts * e
	return Rect2((t.size - s) / 2, s)


# ---------- Colocación ----------

func colocar() -> void:
	if not valida() or size.x <= 0:
		return
	var sup: TextureRect = vistas.superior
	var inf: TextureRect = vistas.inferior
	var rs: Rect2 = region.superior
	var ri: Rect2 = region.inferior
	var a_sup: float = rs.size.x / rs.size.y
	var a_inf: float = ri.size.x / ri.size.y
	sup.visible = externa != "superior"
	inf.visible = externa != "inferior"
	if externa != "":
		# Con segunda pantalla, aquí solo queda la otra, a todo lo que quepa.
		var queda: TextureRect = inf if externa == "superior" else sup
		_encajar(queda, a_inf if queda == inf else a_sup, Rect2(Vector2.ZERO, size))
		return
	var primera: TextureRect = inf if intercambiadas else sup
	var segunda: TextureRect = sup if intercambiadas else inf
	var a1: float = a_inf if intercambiadas else a_sup
	var a2: float = a_sup if intercambiadas else a_inf
	match distribucion():
		"lado":
			var alto: float = minf(size.y, size.x / (a1 + a2))
			var x0: float = (size.x - alto * (a1 + a2)) / 2
			var y0: float = (size.y - alto) / 2
			_poner(primera, Rect2(x0, y0, alto * a1, alto))
			_poner(segunda, Rect2(x0 + alto * a1, y0, alto * a2, alto))
		"grande":
			var alto_g: float = minf(size.y, size.x / (a1 + PEQUENA * a2))
			var alto_p: float = alto_g * PEQUENA
			var x1: float = (size.x - (alto_g * a1 + alto_p * a2)) / 2
			var y1: float = (size.y - alto_g) / 2
			_poner(primera, Rect2(x1, y1, alto_g * a1, alto_g))
			_poner(segunda, Rect2(x1 + alto_g * a1, y1 + alto_g - alto_p, alto_p * a2, alto_p))
		"una":
			segunda.visible = false
			_encajar(primera, a1, Rect2(Vector2.ZERO, size))
		_:   # apiladas
			var ancho: float = minf(size.x, size.y / (1.0 / a1 + 1.0 / a2))
			# la de 3DS de abajo es más estrecha: se centra
			var ancho1: float = ancho if a1 >= a2 else ancho * a1 / a2
			var ancho2: float = ancho if a2 >= a1 else ancho * a2 / a1
			var alto1: float = ancho1 / a1
			var alto2: float = ancho2 / a2
			var y2: float = (size.y - alto1 - alto2) / 2
			_poner(primera, Rect2((size.x - ancho1) / 2, y2, ancho1, alto1))
			_poner(segunda, Rect2((size.x - ancho2) / 2, y2 + alto1, ancho2, alto2))


func _encajar(t: TextureRect, aspecto: float, caja: Rect2) -> void:
	var alto := minf(caja.size.y, caja.size.x / aspecto)
	var s := Vector2(alto * aspecto, alto)
	_poner(t, Rect2(caja.position + (caja.size - s) / 2, s))


func _poner(t: TextureRect, r: Rect2) -> void:
	t.position = r.position.round()
	t.size = r.size.round()


# ---------- Táctil ----------

## Punto de esta pantalla (coordenadas globales) → cursor del núcleo (-1..1 sobre el frame entero),
## o null si no cae en la pantalla táctil.
func a_cursor(global: Vector2) -> Variant:
	var inf: TextureRect = vistas.inferior
	if not inf.visible:
		return null
	var r := inf.get_global_rect()
	if not r.has_point(global):
		return null
	return _a_frame((global - r.position) / r.size)


## De posición dentro de la pantalla de abajo (0..1) al cursor del núcleo.
func _a_frame(local: Vector2) -> Vector2:
	var reg: Rect2 = region.inferior
	var en_frame := (reg.position + local * reg.size) / tam_frame
	return en_frame * 2.0 - Vector2.ONE


## Límites del cursor (el stick no debe salirse de la pantalla táctil).
func limites() -> Rect2:
	var reg: Rect2 = region.inferior
	var a := reg.position / tam_frame * 2.0 - Vector2.ONE
	var b := reg.end / tam_frame * 2.0 - Vector2.ONE
	return Rect2(a, b - a)


## Dónde dibujar el cursor (global) o null si la táctil no está en esta pantalla.
func de_cursor(c: Vector2) -> Variant:
	var inf: TextureRect = vistas.inferior
	if not inf.visible:
		return null
	var reg: Rect2 = region.inferior
	var en_frame := (c + Vector2.ONE) / 2.0 * tam_frame
	var local := (en_frame - reg.position) / reg.size
	var r := inf.get_global_rect()
	return r.position + local * r.size
