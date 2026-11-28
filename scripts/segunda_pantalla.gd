class_name SegundaPantalla
extends Node
## Segunda pantalla de las portátiles de doble pantalla (AYN Thor, AYANEO Pocket DS / Flip DS,
## accesorio de Retroid) o de un PC con dos pantallas, si se activa.
##  · En los menús muestra un panel (PanelSegundo): el juego elegido en grande, su tiempo y la hora.
##  · En DS y 3DS, la otra pantalla del juego (con su táctil).
##  · En el resto de juegos, un menú rápido táctil.
## Dos maneras de pintarla:
##  · PC y Linux: una ventana de Godot a pantalla completa en la otra pantalla.
##  · Android: Godot pinta solo en una pantalla; el plugin PlaiiPantallas abre una vista en la
##    segunda (API Presentation) y Plaii le pasa la imagen de un SubViewport en cada frame.
##    Los toques vuelven por la señal «toque» del plugin.

signal cambiada                  # se activó, se apagó o cambió de pantalla

const PLUGIN := "PlaiiPantallas"
const FPS_MENU := 30.0           # en Android, cuántas veces por segundo se manda el panel

var app: Node
var ventana: Window              # PC / Linux
var _vista: SubViewport          # Android
var _plugin: Object
var _contenido: Control          # lo que se ve ahora
var panel: Control               # el panel de los menús (siempre el mismo)
var _desde_envio := 0.0
var _tam_android := Vector2i.ZERO
static var instancia: SegundaPantalla


func _init(p_app: Node) -> void:
	app = p_app
	name = "SegundaPantalla"
	instancia = self


func _ready() -> void:
	if Engine.has_singleton(PLUGIN):
		_plugin = Engine.get_singleton(PLUGIN)
		_plugin.connect("toque", _toque_android)
		_plugin.connect("pantallas_cambiadas", func(): actualizar())
	panel = PanelSegundo.new(app)
	actualizar()
	# Una pantalla que se conecta o se desconecta (PC) no avisa: se mira cada pocos segundos.
	if _plugin == null:
		var t := Timer.new()
		t.wait_time = 3.0
		t.autostart = true
		t.timeout.connect(actualizar)
		add_child(t)


# ---------- Ajustes y detección ----------

## "auto", "si" o "no" (Ajustes → Pantalla).
static func modo() -> String:
	var m := str(Config.obtener(["interfaz", "doble_pantalla"], "auto"))
	return m if m in ["auto", "si", "no"] else "auto"


## Dónde está físicamente la segunda pantalla respecto a la principal: "abajo" o "arriba".
## En la AYN Thor el sistema toma como principal la de arriba (la segunda es la de abajo); en la
## AYANEO Pocket DS y el accesorio de Retroid, al revés.
static func posicion() -> String:
	var p := str(Config.obtener(["interfaz", "segunda_pantalla"], ""))
	if p in ["arriba", "abajo"]:
		return p
	return str(PerfilDispositivo.actual().get("segunda", "arriba"))


## Cuántas pantallas hay (en Android, las que ve el plugin).
func pantallas() -> int:
	if _plugin:
		return int(_plugin.call("pantallas"))
	if OS.has_feature("android") or DisplayServer.get_name() == "headless":
		return 1
	return DisplayServer.get_screen_count()


## Índice de la otra pantalla (PC y Linux).
func _otra() -> int:
	var mia := DisplayServer.window_get_current_screen()
	for i in DisplayServer.get_screen_count():
		if i != mia:
			return i
	return -1


## En «auto» solo se enciende en dispositivos de doble pantalla: con el plugin en Android, o en PC
## si hay dos pantallas y una es pequeña (las de las portátiles). Dos monitores normales no cuentan.
func deberia_estar() -> bool:
	if pantallas() < 2:
		return false
	match modo():
		"si": return true
		"no": return false
	if _plugin:
		return true
	if PerfilDispositivo.actual().get("doble", false):
		return true
	var otra := _otra()
	if otra < 0:
		return false
	var t := DisplayServer.screen_get_size(otra)
	return t.x * t.y <= 1280 * 800


func activa() -> bool:
	return ventana != null or (_plugin != null and _vista != null)


## La parte del juego de DS/3DS que va a la segunda pantalla: la que está físicamente en su sitio.
func pantalla_de_ds() -> String:
	return "inferior" if posicion() == "abajo" else "superior"


# ---------- Encender / apagar ----------

func actualizar() -> void:
	var quiero := deberia_estar()
	if quiero and not activa():
		_encender()
		cambiada.emit()
	elif not quiero and activa():
		_apagar()
		cambiada.emit()


func _encender() -> void:
	if _plugin:
		var t: Vector2i = Vector2i(int(_plugin.call("ancho")), int(_plugin.call("alto")))
		_tam_android = t if t.x > 0 and t.y > 0 else Vector2i(640, 480)
		_vista = SubViewport.new()
		_vista.size = _tam_android
		_vista.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_vista.gui_embed_subwindows = true
		add_child(_vista)
		_plugin.call("mostrar")
	else:
		ventana = Window.new()
		ventana.title = "Plaii · segunda pantalla"
		ventana.borderless = true
		ventana.unfocusable = true        # el mando y el teclado siguen en la ventana principal
		ventana.transient = false
		ventana.wrap_controls = false
		ventana.close_requested.connect(func(): Config.poner(["interfaz", "doble_pantalla"], "no"); actualizar())
		add_child(ventana)
		var otra := _otra()
		ventana.current_screen = otra
		ventana.position = DisplayServer.screen_get_position(otra)
		ventana.size = DisplayServer.screen_get_size(otra)
		ventana.mode = Window.MODE_FULLSCREEN
		# Que nada salga diminuto en pantallas con mucha resolución.
		ventana.content_scale_factor = maxf(1.0, ventana.size.y / 560.0)
	poner(panel if _contenido == null or _contenido == panel else _contenido)


func _apagar() -> void:
	var c := _contenido
	_quitar_de_padre(c)
	if ventana:
		ventana.queue_free()
		ventana = null
	if _vista:
		_vista.queue_free()
		_vista = null
		if _plugin:
			_plugin.call("ocultar")
	_contenido = c


func _raiz() -> Node:
	return ventana if ventana else _vista


static func _quitar_de_padre(c: Node) -> void:
	if c and c.get_parent():
		c.get_parent().remove_child(c)


## Pone algo en la segunda pantalla (la pantalla de abajo de un juego de DS, el menú rápido…).
## Sin segunda pantalla solo se recuerda.
func poner(c: Control) -> void:
	if _contenido and _contenido != c:
		_quitar_de_padre(_contenido)
	_contenido = c
	if c == null or _raiz() == null:
		return
	_quitar_de_padre(c)
	_raiz().add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Vuelve al panel de los menús.
func quitar(c: Control) -> void:
	if _contenido == c:
		_quitar_de_padre(c)
		_contenido = null
		poner(panel)


# ---------- Android ----------

func _process(delta: float) -> void:
	if _vista == null or _plugin == null:
		return
	if _contenido:
		_contenido.size = Vector2(_vista.size)
	_desde_envio += delta
	var cada: float = 1.0 / (60.0 if _contenido != panel else FPS_MENU)
	if _desde_envio < cada:
		return
	_desde_envio = 0.0
	var img := _vista.get_texture().get_image()
	if img == null:
		return
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	_plugin.call("poner_imagen", img.get_data(), img.get_width(), img.get_height())


## El plugin manda los toques en píxeles de la segunda pantalla; accion: 0 abajo, 1 mover, 2 arriba.
func _toque_android(x: float, y: float, accion: int) -> void:
	if _vista == null:
		return
	var pos := Vector2(x, y) * Vector2(_vista.size) / Vector2(maxi(int(_plugin.call("ancho")), 1), maxi(int(_plugin.call("alto")), 1))
	var ev: InputEvent
	if accion == 1:
		var m := InputEventMouseMotion.new()
		m.position = pos
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		ev = m
	else:
		var b := InputEventMouseButton.new()
		b.position = pos
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = accion == 0
		ev = b
	_vista.push_input(ev)
