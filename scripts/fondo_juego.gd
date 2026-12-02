class_name FondoJuego
extends Control
## Fondo con la imagen del juego seleccionado (Inicio y Juegos): héroe de iiDB o SteamGridDB y,
## si no hay, su caja. Desenfocado, atenuado con el color del tema y con la trama de puntos encima.
## Cambia con un fundido y solo cuando la selección se queda quieta (RETARDO).

const RETARDO := 0.25
const FUNDIDO := 0.35
const LADO_MAX := 320            # la imagen se reduce a esto: barato de desenfocar
const INTENSIDAD := {"suave": 0.32, "marcado": 0.6}

var app: Node
var _capas: Array[TextureRect] = []
var _activa := 0
var _clave_pedida := ""          # clave de la imagen que se quiere mostrar
var _alternativa := ""           # caja si el héroe no llega
var _pendiente := {}
var _reloj: Timer
var _cache: Dictionary = {}      # clave → textura reducida (las últimas)
var _movimientos: Dictionary = {}  # capa → tween del movimiento lento
var _orden: Array = []


static func modo() -> String:
	var m := str(Config.obtener(["interfaz", "fondo"], "suave"))
	return m if m in ["liso", "suave", "marcado"] else "suave"


func _init(p_app: Node) -> void:
	app = p_app
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/fondo_juego.gdshader")
	for i in 2:
		var r := TextureRect.new()
		r.set_anchors_preset(PRESET_FULL_RECT)
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		r.mouse_filter = MOUSE_FILTER_IGNORE
		r.material = mat
		r.modulate.a = 0.0
		add_child(r)
		_capas.append(r)
	var puntos := Fondo.new()
	puntos.solo_puntos = true
	add_child(puntos)
	_reloj = Timer.new()
	_reloj.one_shot = true
	_reloj.wait_time = RETARDO
	_reloj.timeout.connect(_aplicar)
	add_child(_reloj)


func _ready() -> void:
	app.medios.caratula_lista.connect(_on_imagen)


## La App lo llama cuando cambia lo seleccionado. sistema "" = sin juego (fondo liso).
func mostrar(sistema_id: String, juego: Dictionary) -> void:
	var nuevo := {} if sistema_id == "" or modo() == "liso" else {"sistema": sistema_id, "juego": juego}
	if juego.is_empty() and not nuevo.is_empty():
		nuevo["consola"] = true   # solo la consola (tira de la Biblioteca): su héroe
	if nuevo.get("sistema") == _pendiente.get("sistema") and nuevo.get("juego", {}).get("ruta") == _pendiente.get("juego", {}).get("ruta") and not _pendiente.is_empty() == not nuevo.is_empty():
		return
	_pendiente = nuevo
	_reloj.start()


func _aplicar() -> void:
	if _pendiente.is_empty():
		_clave_pedida = ""
		_fundir(null)
		return
	var s: String = _pendiente.sistema
	if _pendiente.get("consola", false):
		_clave_pedida = "consola:" + s
		var pedida := _clave_pedida
		Emblemas.pedir_fondo(s, func(t: Texture2D):
			if _clave_pedida == pedida:
				_fundir(t))
		return
	var j: Dictionary = _pendiente.juego
	_clave_pedida = Medios.clave_de(s, j, "hero")
	_alternativa = Medios.clave_de(s, j, "cover")
	for clave in [_clave_pedida, _alternativa]:
		var tex: Texture2D = _cache.get(clave, app.medios.textura(clave))
		if tex:
			_on_imagen(clave, tex)
			if clave == _clave_pedida:
				return
	app.medios.pedir(s, j, "hero")
	app.medios.pedir(s, j, "cover")


func _on_imagen(clave: String, tex: Texture2D) -> void:
	if clave != _clave_pedida and clave != _alternativa:
		return
	if clave == _alternativa and _capas[_activa].texture == _cache.get(_clave_pedida):
		return   # ya está el héroe; la caja no lo sustituye
	if not _cache.has(clave):
		_cache[clave] = _reducir(tex)
		_orden.append(clave)
		if _orden.size() > 16:
			_cache.erase(_orden.pop_front())
	_fundir(_cache[clave], clave == _alternativa)


static func _reducir(tex: Texture2D) -> Texture2D:
	var img := tex.get_image()
	if img == null:
		return tex
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	var escala := float(LADO_MAX) / maxf(img.get_width(), img.get_height())
	if escala < 1.0:
		img.resize(maxi(1, int(img.get_width() * escala)), maxi(1, int(img.get_height() * escala)), Image.INTERPOLATE_BILINEAR)
	return ImageTexture.create_from_image(img)


func _fundir(tex: Texture2D, es_caja := false) -> void:
	var actual := _capas[_activa]
	if actual.texture == tex and actual.modulate.a > 0.0:
		return
	var otra := _capas[1 - _activa]
	otra.texture = tex
	(otra.material as ShaderMaterial).set_shader_parameter("radio", 4.0 if es_caja else 3.0)
	var alfa: float = 0.0 if tex == null else INTENSIDAD.get(modo(), 0.32) * (0.85 if es_caja else 1.0)
	var tw := create_tween().set_parallel()
	tw.tween_property(otra, "modulate:a", alfa, FUNDIDO)
	tw.tween_property(actual, "modulate:a", 0.0, FUNDIDO)
	move_child(otra, 1)   # la nueva encima de la vieja, debajo de los puntos
	_activa = 1 - _activa
	_mover_lento(otra)


## Movimiento muy lento (acercarse y desplazarse un poco), para que el fondo no parezca una foto fija.
func _mover_lento(capa: TextureRect) -> void:
	if _movimientos.has(capa):
		_movimientos[capa].kill()
	capa.pivot_offset = size / 2
	capa.scale = Vector2.ONE * 1.08
	capa.position = Vector2.ZERO
	if str(Config.obtener(["interfaz", "fondo_movimiento"], "si")) != "si":
		return
	var deriva := Vector2(randf_range(-1, 1), randf_range(-0.5, 0.5)).normalized() * size.x * 0.025
	var t := create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(capa, "scale", Vector2.ONE * 1.16, 22.0)
	t.parallel().tween_property(capa, "position", deriva, 22.0)
	t.tween_property(capa, "scale", Vector2.ONE * 1.08, 22.0)
	t.parallel().tween_property(capa, "position", Vector2.ZERO, 22.0)
	_movimientos[capa] = t
