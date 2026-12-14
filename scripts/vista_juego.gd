class_name VistaJuego
extends Control
## Vista «Juego» de la Biblioteca: el juego elegido a toda pantalla con su imagen, una fila con los
## demás juegos de la consola arriba, «Jugar» y «Seguir donde lo dejé», y debajo sus tarjetas:
## Trofeos, Capturas, Partidas y Datos. A en una tarjeta la abre (TarjetaJuego) en esa pestaña.
## Zonas: fila de juegos (◀▶) → botones (▼) → tarjetas (▼). ▲ vuelve.

const TAM_FILA := 112.0
const TAM_ELEGIDO := 150.0
const TAM_COLUMNA := 260.0          # vista en columna: la carátula elegida, más grande

var columna := false                # vista en columna: carátulas en vertical a la izquierda
const TARJETAS := ["trofeos", "capturas", "partidas", "datos"]

var app: Node
var seccion: Node            # SeccionJuegos
var zona := "fila"           # "fila" | "botones" | "tarjetas"
var boton := 0
var tarjeta := 0
var _fondo: TextureRect
var _velo: TextureRect
var _fila: Control
var _info: VBoxContainer
var _lado := TAM_ELEGIDO
var _tam_tarjetas := Vector2.ZERO
var _meta: Label
var _titulo: Label
var _botones: HBoxContainer
var _linea: Label
var _tarjetas: HBoxContainer
var _acciones_botones: Array = []   # ["jugar" | "seguir" | "opciones" | "instalar"]
var _turno := 0
var _claves_fondo: Dictionary = {}   # claves de imagen que puede usar el fondo del juego elegido
var _fichas: Dictionary = {}      # clave de su icono → Tarjeta de la fila (se reutilizan al moverse)
var _lado_fichas := -1.0
var _sistema_fichas := ""
var _columna_fichas := false
var _reloj: Timer                 # el detalle (tarjetas, botones…) espera a que pares de pasar juegos
var _ultimo_paso_ms := -100000
const PASO_RAPIDO_MS := 260       # pasos más seguidos que esto = botón dejado pulsado o pasada rápida


func _init(p_app: Node, p_seccion: Node) -> void:
	app = p_app
	seccion = p_seccion
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_fondo = TextureRect.new()
	_fondo.set_anchors_preset(PRESET_FULL_RECT)
	_fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fondo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_fondo.mouse_filter = MOUSE_FILTER_IGNORE
	_fondo.material = _material_fundido()
	add_child(_fondo)
	# Velo: oscuro a la izquierda (texto) y abajo (tarjetas), transparente arriba a la derecha.
	_velo = TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.04, 0.05, 0.09, 0.92))
	g.set_color(1, Color(0.04, 0.05, 0.09, 0.15))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0.0, 0.8)
	gt.fill_to = Vector2(0.85, 0.15)
	_velo.texture = gt
	_velo.set_anchors_preset(PRESET_FULL_RECT)
	_velo.stretch_mode = TextureRect.STRETCH_SCALE
	_velo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_velo.mouse_filter = MOUSE_FILTER_IGNORE
	_velo.visible = false   # el velo lo hace ya el sombreado del fondo (medido en pantalla)
	add_child(_velo)
	_fila = Control.new()
	_fila.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_fila)
	var info := VBoxContainer.new()
	_info = info
	info.position = Vector2(40, 240)
	info.custom_minimum_size.x = 760
	info.add_theme_constant_override("separation", 6)
	info.alignment = BoxContainer.ALIGNMENT_END
	info.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(info)
	_meta = _blanca(15, 0.8)
	info.add_child(_meta)
	_titulo = _blanca(42, 1.0)
	_titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_titulo.max_lines_visible = 2
	info.add_child(_titulo)
	_botones = HBoxContainer.new()
	_botones.add_theme_constant_override("separation", 12)
	info.add_child(_botones)
	_linea = _blanca(15, 0.85)
	info.add_child(_linea)
	_tarjetas = HBoxContainer.new()
	_tarjetas.add_theme_constant_override("separation", 16)
	add_child(_tarjetas)
	resized.connect(func(): _colocar(); _pintar_fila())
	_reloj = Timer.new()
	_reloj.one_shot = true
	_reloj.wait_time = 0.16
	_reloj.timeout.connect(func(): if visible: pintar())
	add_child(_reloj)


## La imagen llega hasta los bordes de la pantalla y abajo del todo, se difumina por arriba y se
## oscurece a la izquierda (texto) y abajo (tarjetas). Todo medido en la PANTALLA (SCREEN_UV), no en
## la imagen: con KEEP_ASPECT_COVERED en una pantalla muy ancha la imagen se recorta por arriba y
## por abajo, y medido en la imagen el difuminado y el velo desaparecían (lo que se veía en 32:9).
static func _material_fundido() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float arriba = 0.0;      // borde de arriba del fondo (fracción de la pantalla)
uniform float fundido = 0.2;     // alto del difuminado de arriba
uniform float izquierda = 0.5;   // hasta dónde llega el velo de la izquierda
uniform float abajo = 0.55;      // desde dónde empieza el velo de abajo
uniform bool velo = true;
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	c.a *= smoothstep(arriba, arriba + fundido, SCREEN_UV.y);
	if (velo) {
		float izq = 1.0 - smoothstep(0.0, izquierda, SCREEN_UV.x);
		float baj = smoothstep(abajo, 1.0, SCREEN_UV.y);
		float d = clamp(0.14 + max(izq * 0.78, baj * 0.8), 0.0, 0.9);
		c.rgb = mix(c.rgb, vec3(0.04, 0.05, 0.09), d);
	}
	COLOR = c;
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


func _blanca(tam: int, alfa: float) -> Label:
	var l := Tema.etiqueta(tam, Color(1, 1, 1, alfa), true)
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.35))
	l.mouse_filter = MOUSE_FILTER_IGNORE
	return l


## Todo se coloca según el alto disponible: tarjetas abajo, el título y los botones encima y la
## fila de juegos arriba con el hueco que quede (en pantallas bajas, más pequeña).
func _colocar() -> void:
	if size.y < 10:
		return
	# Fondo a sangre: de un poco por encima de la vista hasta el borde de abajo y de lado a lado.
	var pantalla := get_viewport_rect().size
	var g := get_global_rect().position
	var arriba_fondo := -minf(g.y, 70.0)
	for n in [_fondo, _velo]:
		n.set_anchors_preset(PRESET_TOP_LEFT)
		n.position = Vector2(-g.x, arriba_fondo)
		n.size = Vector2(pantalla.x, pantalla.y - g.y - arriba_fondo)
	var m := _fondo.material as ShaderMaterial
	m.set_shader_parameter("arriba", (g.y + arriba_fondo) / pantalla.y)
	m.set_shader_parameter("fundido", 150.0 / pantalla.y)
	# El velo de la izquierda cubre el bloque de texto (unos 1000 px), sea cual sea el ancho.
	m.set_shader_parameter("izquierda", clampf(1050.0 / pantalla.x, 0.3, 0.95))
	if columna:
		_colocar_columna(m, g, pantalla)
		return
	_tarjetas.visible = true
	_fila.clip_contents = false
	var alto_t := clampf(size.y * 0.3, 128.0, 196.0)
	var y_t := size.y - alto_t - 14
	var ancho := size.x - 80
	var n := _tarjetas.get_child_count()
	var suma := 0.0
	for c in _tarjetas.get_children():
		suma += float(c.get_meta("peso", 1.0))
	_tarjetas.position = Vector2(40, y_t)
	for c in _tarjetas.get_children():
		var w := (ancho - 16.0 * (n - 1)) * float(c.get_meta("peso", 1.0)) / maxf(suma, 1.0)
		c.custom_minimum_size = Vector2(w, alto_t)
		for l in c.find_children("*", "Label", true, false):
			if (l as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
				l.custom_minimum_size.x = w - 34
	_tarjetas.size = Vector2(ancho, alto_t)
	_tam_tarjetas = Vector2(ancho, alto_t)
	# Los textos con ajuste de línea piden mucho alto mientras no saben su ancho: el contenedor
	# crece y no vuelve a encoger solo. Se recoloca en el fotograma siguiente.
	var tam_info := _info.size
	(func():
		if is_instance_valid(_tarjetas):
			_tarjetas.size = _tam_tarjetas
			_info.size = tam_info).call_deferred()
	_titulo.max_lines_visible = 2 if size.y > 600 else 1
	var alto_info := _info.get_combined_minimum_size().y
	if _titulo.get_line_count() > _titulo.max_lines_visible:
		alto_info -= (_titulo.get_line_count() - _titulo.max_lines_visible) * _titulo.get_line_height()
	_lado = clampf(y_t - 14 - alto_info - 34, 72.0, TAM_ELEGIDO)
	# El bloque de texto llena el hueco entre la fila y las tarjetas, pegado abajo.
	var arriba := 14 + _lado + 14
	_info.position = Vector2(40, arriba)
	_info.size = Vector2(760, maxf(y_t - 14 - arriba, 10.0))
	(_fondo.material as ShaderMaterial).set_shader_parameter("abajo", clampf((g.y + y_t - 120.0) / pantalla.y, 0.3, 0.9))


## Vista en columna: la carátula elegida grande a la izquierda (en vertical, la anterior encima y la
## siguiente debajo), el título y los botones en el centro y el fondo del juego entero.
func _colocar_columna(m: ShaderMaterial, g: Vector2, pantalla: Vector2) -> void:
	_tarjetas.visible = false
	# La columna no se sale por arriba (ahí están la tira de consolas y la barra de Plaii).
	_fila.position = Vector2.ZERO
	_fila.size = size
	_fila.clip_contents = true
	if zona == "tarjetas":
		zona = "botones"
	_lado = clampf(size.y * 0.46, 120.0, TAM_COLUMNA)
	_titulo.max_lines_visible = 2
	var alto_info := _info.get_combined_minimum_size().y
	var x := 40.0 + _lado + 70.0
	_info.position = Vector2(x, maxf((size.y - alto_info) * 0.5, 10.0))
	_info.size = Vector2(minf(760.0, size.x - x - 40.0), alto_info)
	m.set_shader_parameter("abajo", 0.97)


## Fondo de la consola (leído en otro hilo la primera vez): se pone cuando llega si sigues en la tira.
func _fondo_consola(id: String) -> void:
	var turno := _turno
	Emblemas.pedir_fondo(id, func(t: Texture2D):
		if t and turno == _turno and seccion.en_barra and is_instance_valid(_fondo):
			_fondo.texture = t)


## Fondo: el banner del juego; si no, su héroe, una captura tuya o la caja. Con `pedir` falso solo
## usa lo que ya está en memoria (al pasar juegos deprisa: nada de ir al disco ni a la red).
func _poner_fondo(id: String, real: Dictionary, pedir: bool) -> void:
	_claves_fondo.clear()
	for t in ["hero", "banner", "cover"]:
		_claves_fondo[Medios.clave_de(id, real, t)] = true
	var tex: Texture2D = app.medios.textura(Medios.clave_de(id, real, "banner"))
	if tex == null:
		if pedir:
			app.medios.pedir(id, real, "banner")
		tex = app.medios.textura(Medios.clave_de(id, real, "hero"))
	if tex == null and pedir:
		var caps_fondo: Array = SeccionGaleria.capturas_de(id, real)
		if not caps_fondo.is_empty():
			# Una captura tuya de fondo: se carga en segundo plano (y queda guardada).
			tex = seccion._miniaturas.get(str(caps_fondo[0].ruta) + "#fondo")
			if tex == null:
				_cargar_imagen(str(caps_fondo[0].ruta), 1280, _turno, func(t): _fondo.texture = t, "#fondo")
	if tex == null:
		tex = app.medios.textura(Medios.clave_de(id, real, "cover"))
		if pedir:
			app.medios.pedir(id, real, "hero")
	if tex != null or pedir:
		_fondo.texture = tex
	# En la tira de consolas, el fondo es el de la consola (su héroe), no el del primer juego.
	if seccion.en_barra:
		_fondo_consola(id)


## Otro juego elegido en la fila. Si vienes pasando juegos deprisa (botón dejado pulsado), solo se
## mueve la fila y cambia el título; el resto (tarjetas, botones, fondo nuevo, disco y red) se pinta
## cuando paras.
func elegido() -> void:
	var _t := Tirones.t()
	_elegido_medido()
	Tirones.fin("paso de juego", _t)


func _elegido_medido() -> void:
	var ahora := Time.get_ticks_msec()
	var rapido := ahora - _ultimo_paso_ms < PASO_RAPIDO_MS
	_ultimo_paso_ms = ahora
	if not rapido:
		pintar()
		return
	_turno += 1
	var j := _juego()
	if j.is_empty():
		pintar()
		return
	var id: String = seccion._sistema_actual()
	var real: Dictionary = j.miembros[0] if j.has("saga") else j
	_titulo.text = str(j.get("saga", j.nombre))
	_meta.text = str(Config.sistemas.get(id, {}).get("nombre", id))
	_botones.modulate.a = 0.0
	_tarjetas.modulate.a = 0.0
	_linea.modulate.a = 0.0
	_poner_fondo(id, real, false)
	_pintar_fila()
	_marcar_fila()
	_reloj.start()


## Pasando consolas deprisa (tira de arriba): se aparta lo del juego y se pone el fondo de la consola.
func pasando_consolas(id: String) -> void:
	_reloj.stop()
	_turno += 1
	for n in [_fila, _info, _tarjetas]:
		n.modulate.a = 0.0
	_claves_fondo.clear()
	_fondo_consola(id)


## Si el detalle está a la espera, se pinta ya (antes de bajar a los botones o de pulsar A).
func _al_dia() -> void:
	if not _reloj.is_stopped():
		pintar()



func _juego() -> Dictionary:
	var i: int = seccion.seleccion
	return seccion.juegos[i] if i < seccion.juegos.size() else {}


## Rehace todo para el juego elegido.
func pintar() -> void:
	var _t := Tirones.t()
	_pintar_medido()
	Tirones.fin("pintar juego", _t)


func _pintar_medido() -> void:
	_reloj.stop()
	_fila.modulate.a = 1.0
	_info.modulate.a = 1.0
	_turno += 1
	_botones.modulate.a = 1.0
	_tarjetas.modulate.a = 1.0
	_linea.modulate.a = 1.0
	var j := _juego()
	var id: String = seccion._sistema_actual()
	if j.is_empty():
		_titulo.text = ""
		_meta.text = ""
		_linea.text = ""
		for c in _botones.get_children():
			c.queue_free()
		for c in _tarjetas.get_children():
			c.queue_free()
		_fondo.texture = null
		_claves_fondo.clear()
		if seccion.en_barra:
			_fondo_consola(id)
		_pintar_fila()
		return
	var es_saga: bool = j.has("saga")
	var real: Dictionary = j.miembros[0] if es_saga else j
	_titulo.text = str(j.get("saga", j.nombre))
	var datos: Dictionary = app.medios.info(id, real)
	var meta: Array = [str(Config.sistemas.get(id, {}).get("nombre", id))]
	if datos.get("year") != null:
		meta.append(str(int(datos.year)))
	for k in ["developer", "genre"]:
		if str(datos.get(k, "")) != "":
			meta.append(str(datos[k]))
	_meta.text = " · ".join(meta)
	_poner_fondo(id, real, true)
	# Botones.
	for c in _botones.get_children():
		_botones.remove_child(c)
		c.queue_free()
	_acciones_botones.clear()
	if es_saga:
		_boton("abrir", "Abrir saga (%d juegos)" % j.miembros.size(), true)
	elif j.get("instalado", true) == false:
		_boton("jugar", "Instalar", true)
	else:
		_boton("jugar", "▶  Jugar", true)
		if Integrado.puede(id) and Integrado.info_ranura(id, j, "auto", false).existe:
			_boton("seguir", "Seguir donde lo dejé", false)
	_boton("opciones", "⋯", false)
	boton = clampi(boton, 0, _acciones_botones.size() - 1)
	var stats := Actividad.de_juego(id, str(real.get("ruta", "")))
	var linea: Array = []
	linea.append(("%s jugado" % Actividad.duracion(stats.total)) if stats.partidas > 0 else "Sin jugar")
	if Favoritos.es_favorito(id, str(real.get("ruta", ""))):
		linea.append("★ favorito")
	if Pendientes.esta(id, str(real.get("ruta", ""))):
		linea.append("en «Jugar a continuación»")
	_linea.text = " · ".join(linea)
	_pintar_tarjetas(id, real, es_saga)
	_colocar()
	_pintar_fila()
	_marcar()


func _boton(accion: String, texto: String, principal: bool) -> void:
	var p := PanelContainer.new()
	var l := Tema.etiqueta(20 if principal else 17, Color.WHITE, true)
	l.text = texto
	l.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(l)
	p.set_meta("principal", principal)
	var k := _acciones_botones.size()
	Tema.clicable(p, func():
		zona = "botones"
		boton = k
		_marcar()
		activar())
	_botones.add_child(p)
	_acciones_botones.append(accion)


func _pintar_fila() -> void:
	var id: String = seccion._sistema_actual()
	if _lado_fichas != _lado or _sistema_fichas != id or _columna_fichas != columna:
		for c in _fila.get_children():
			_fila.remove_child(c)
			c.queue_free()
		_fichas.clear()
		_lado_fichas = _lado
		_sistema_fichas = id
		_columna_fichas = columna
	var sel: int = seccion.seleccion
	var desde := maxi(sel - (3 if columna else 1), 0)
	var escala := TAM_FILA / TAM_ELEGIDO
	var x := 40.0
	var vivas := {}
	var en_columna: Array = []   # [Tarjeta, lado] para colocarlas en vertical al final
	for i in range(desde, mini(seccion.juegos.size(), desde + (9 if columna else 10))):
		var g: Dictionary = seccion.juegos[i]
		var real: Dictionary = g.miembros[0] if g.has("saga") else g
		var clave := Medios.clave_de(id, real)
		var t: Tarjeta = _fichas.get(clave)
		if t == null or vivas.has(clave):
			# Cada ficha se hace una vez al tamaño grande; las de al lado se ven a escala.
			t = Tarjeta.new(str(g.get("saga", g.nombre)), Vector2(_lado, _lado))
			t.escalar_al_seleccionar = false
			t.pivot_offset = Vector2.ZERO
			t.poner_sistema(id)
			var ficha := t
			Tema.clicable(t, func():
				var k := int(ficha.get_meta("indice", -1))
				if k < 0:
					return
				if k == seccion.seleccion:
					_al_dia()
					zona = "botones"
					boton = 0
					activar()
				else:
					seccion.elegir_juego(k))
			_fila.add_child(t)
			_fichas[clave] = t
		if not t.tiene_textura():
			var tx: Texture2D = app.medios.textura(clave)
			if tx:
				t.poner_textura(tx)
			elif not t.pedida:
				t.pedida = true
				app.medios.pedir(id, real)
		vivas[clave] = true
		t.set_meta("indice", i)
		var elegido := i == sel
		var esc := escala if not columna else 0.52
		var lado := _lado if elegido else _lado * esc
		t.scale = Vector2.ONE * (1.0 if elegido else esc)
		t.modulate = Color(1, 1, 1, 1.0 if elegido else 0.82)
		if columna:
			en_columna.append([t, lado, i])
			continue
		t.position = Vector2(x, 14 + (_lado - lado))
		x += lado + 14
	if columna:
		# La elegida centrada en vertical; las de antes encima y las de después debajo.
		var y_sel := (size.y - _lado) * 0.5
		var arriba := y_sel
		var abajo := y_sel + _lado + 16
		for k in range(en_columna.size() - 1, -1, -1):
			var e: Array = en_columna[k]
			if e[2] < sel:
				arriba -= e[1] + 16
				e[0].position = Vector2(40 + (_lado - e[1]) * 0.5, arriba)
		for e in en_columna:
			if e[2] == sel:
				e[0].position = Vector2(40, y_sel)
			elif e[2] > sel:
				e[0].position = Vector2(40 + (_lado - e[1]) * 0.5, abajo)
				abajo += e[1] + 16
	for clave in _fichas.keys():
		if not vivas.has(clave):
			var t: Tarjeta = _fichas[clave]
			_fichas.erase(clave)
			_fila.remove_child(t)
			t.queue_free()


## Llega una imagen: a su ficha de la fila o, si es del juego elegido, al fondo. Sin repintar todo.
func al_caratula(clave: String, tex: Texture2D) -> void:
	var t: Tarjeta = _fichas.get(clave)
	if t != null and is_instance_valid(t) and tex != null:
		t.poner_textura(tex)
	if _claves_fondo.has(clave) and visible:
		var j := _juego()
		if not j.is_empty():
			_poner_fondo(seccion._sistema_actual(), j.miembros[0] if j.has("saga") else j, false)


func _tarjeta_panel(clave: String, titulo: String, color: Color, ancho: float) -> VBoxContainer:
	var p := PanelContainer.new()
	p.set_meta("peso", ancho)
	p.clip_contents = true
	p.set_meta("clave", clave)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(v)
	var cab := Tema.etiqueta(12, color, true)
	cab.text = titulo
	cab.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(cab)
	var k := _tarjetas.get_child_count()
	Tema.clicable(p, func():
		zona = "tarjetas"
		tarjeta = k
		_marcar()
		activar())
	_tarjetas.add_child(p)
	return v


func _pintar_tarjetas(id: String, j: Dictionary, es_saga: bool) -> void:
	for c in _tarjetas.get_children():
		_tarjetas.remove_child(c)
		c.queue_free()
	if es_saga:
		return
	# Trofeos.
	var v := _tarjeta_panel("trofeos", "TROFEOS", Color("#f5d27a"), 1.25)
	var e: Dictionary = app.logros._registro.get(id + "|" + str(j.get("ruta", "")), {})
	var hechos: Array = Array(e.get("logros", [])).filter(func(l): return l.get("desbloqueado", false))
	if e.is_empty():
		v.add_child(_blanca(16, 0.85))
		v.get_child(1).text = "Aún sin datos de logros.\nJuega una vez con tu cuenta de RetroAchievements."
		v.get_child(1).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		var n := _blanca(30, 1.0)
		n.text = "%d / %d" % [int(e.get("desbloqueados", hechos.size())), int(e.get("total", 0))]
		v.add_child(n)
		var barra := ProgressBar.new()
		barra.custom_minimum_size = Vector2(0, 10)
		barra.show_percentage = false
		barra.max_value = maxi(int(e.get("total", 1)), 1)
		barra.value = int(e.get("desbloqueados", hechos.size()))
		v.add_child(barra)
		hechos.sort_custom(func(a, b): return int(a.get("fecha", 0)) > int(b.get("fecha", 0)))
		var ins := HBoxContainer.new()
		ins.add_theme_constant_override("separation", 6)
		ins.mouse_filter = MOUSE_FILTER_IGNORE
		v.add_child(ins)
		for l in hechos.slice(0, 4):
			var tr := TextureRect.new()
			tr.custom_minimum_size = Vector2(40, 40)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.mouse_filter = MOUSE_FILTER_IGNORE
			ins.add_child(tr)
			app.logros.insignia(str(l.get("insignia", "")), func(t): if is_instance_valid(tr): tr.texture = t)
		if not hechos.is_empty():
			var u := _blanca(12, 0.8)
			u.text = "Último: «%s»" % hechos[0].titulo
			u.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			u.clip_text = true
			v.add_child(u)
	# Capturas.
	var vc := _tarjeta_panel("capturas", "CAPTURAS Y VÍDEOS", Color("#9cc7f5"), 1.4)
	var caps := SeccionGaleria.capturas_de(id, j)
	vc.get_child(0).text = "CAPTURAS Y VÍDEOS · %d" % caps.size()
	if caps.is_empty():
		var l2 := _blanca(15, 0.8)
		l2.text = "Aún no hay. Botón de captura o Select + R1 mientras juegas.\nAl saltar un trofeo se hace sola."
		l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vc.add_child(l2)
	else:
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 6)
		fila.size_flags_vertical = SIZE_EXPAND_FILL
		fila.mouse_filter = MOUSE_FILTER_IGNORE
		vc.add_child(fila)
		var turno := _turno
		for c in caps.slice(0, 3):
			var tr := TextureRect.new()
			tr.custom_minimum_size = Vector2(40, 0)
			tr.size_flags_horizontal = SIZE_EXPAND_FILL
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tr.mouse_filter = MOUSE_FILTER_IGNORE
			fila.add_child(tr)
			_miniatura(str(c.ruta), tr, turno)
	# Partidas.
	# Partidas: las miniaturas de los estados (en segundo plano), con su fecha.
	var vp := _tarjeta_panel("partidas", "PARTIDAS", Color("#c5c3ff"), 1.15)
	var ranuras: Array = []
	if Integrado.puede(id):
		for r in ["auto"] + JuegoIntegrado.RANURAS:
			var inf := Integrado.info_ranura(id, j, r, false)
			if inf.existe:
				ranuras.append([r, inf.fecha])
	if ranuras.is_empty():
		var lp := _blanca(15, 0.9)
		lp.text = "Sin estados guardados. Al salir se guarda uno automático." if Integrado.puede(id) else "Este juego se abre con su emulador o su tienda."
		lp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vp.add_child(lp)
	else:
		vp.get_child(0).text = "PARTIDAS · %d" % ranuras.size()
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 8)
		fila.size_flags_vertical = SIZE_EXPAND_FILL
		fila.mouse_filter = MOUSE_FILTER_IGNORE
		vp.add_child(fila)
		var turno := _turno
		for par in ranuras.slice(0, 3):
			var c := VBoxContainer.new()
			c.size_flags_horizontal = SIZE_EXPAND_FILL
			c.add_theme_constant_override("separation", 2)
			c.mouse_filter = MOUSE_FILTER_IGNORE
			fila.add_child(c)
			var tr := TextureRect.new()
			tr.custom_minimum_size = Vector2(40, 0)
			tr.size_flags_vertical = SIZE_EXPAND_FILL
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tr.mouse_filter = MOUSE_FILTER_IGNORE
			c.add_child(tr)
			var png := Integrado.dir_estados(id, j).path_join("ranura_%s.png" % par[0])
			if FileAccess.file_exists(png):
				_miniatura(png, tr, turno)
			var l := _blanca(11, 0.85)
			l.text = ("Auto · " if par[0] == "auto" else "%s · " % par[0]) + str(par[1])
			l.clip_text = true
			c.add_child(l)
	# Datos: lo que se sabe del juego y de cómo lo juegas.
	var vd := _tarjeta_panel("datos", "DATOS", Color("#9bd770"), 1.15)
	var datos: Dictionary = app.medios.info(id, j)
	var dl: Array = []
	for par in [["genre", "Género"], ["developer", "Desarrolla"], ["publisher", "Distribuye"], ["franchise", "Saga"], ["players", "Jugadores"], ["region", "Región"]]:
		var dv = datos.get(par[0])
		if dv == null or str(dv) == "" or str(dv) == "0":
			continue
		dl.append("%s: %s" % [par[1], str(int(dv)) if typeof(dv) == TYPE_FLOAT else str(dv)])
	var act := Actividad.de_juego(id, str(j.get("ruta", "")))
	if act.partidas > 0:
		dl.append("Jugado %d %s · última: %s" % [act.partidas, "vez" if act.partidas == 1 else "veces", str(act.ultima).get_slice("T", 0)])
	var ld := _blanca(13, 0.92)
	ld.text = "\n".join(dl.slice(0, 6)) if not dl.is_empty() else "A: todos los datos del juego."
	ld.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vd.add_child(ld)
	_colocar()


func _miniatura(ruta: String, destino: TextureRect, turno: int) -> void:
	var t: Texture2D = seccion._miniaturas.get(ruta)
	if t:
		destino.texture = t
		return
	_cargar_imagen(ruta, 360, turno, func(tx): if is_instance_valid(destino): destino.texture = tx)


## Carga y reduce una imagen en un hilo de trabajo (nada de tirones al moverse); al terminar, si
## sigue siendo el mismo juego, llama a `listo` con la textura. Queda guardada en la sección.
func _cargar_imagen(ruta: String, ancho: int, turno: int, listo: Callable, sufijo := "") -> void:
	var res := {}
	var tarea := WorkerThreadPool.add_task(func():
		var im := Image.load_from_file(ruta)
		if im and im.get_width() > ancho:
			im.resize(ancho, maxi(1, int(float(ancho) * im.get_height() / im.get_width())), Image.INTERPOLATE_BILINEAR)
		res["img"] = im)
	while not WorkerThreadPool.is_task_completed(tarea):
		await get_tree().process_frame
		if not is_instance_valid(self):
			WorkerThreadPool.wait_for_task_completion(tarea)
			return
	WorkerThreadPool.wait_for_task_completion(tarea)
	var im: Image = res.get("img")
	if im == null:
		return
	var t := ImageTexture.create_from_image(im)
	if seccion._miniaturas.size() > 150:
		seccion._miniaturas.clear()   # tope de memoria: se vuelven a cargar si hace falta
	seccion._miniaturas[ruta + sufijo] = t
	if turno == _turno:
		listo.call(t)


func _marcar() -> void:
	for i in _botones.get_child_count():
		var p: PanelContainer = _botones.get_child(i)
		var activo := zona == "botones" and i == boton
		var principal: bool = p.get_meta("principal", false)
		var s := Tema.caja(Color.WHITE if activo else (Color(1, 1, 1, 0.22) if principal else Color(1, 1, 1, 0.14)), 28, 8 if activo else 0)
		s.content_margin_left = 28 if principal else 20
		s.content_margin_right = s.content_margin_left
		s.content_margin_top = 12
		s.content_margin_bottom = 12
		p.add_theme_stylebox_override("panel", s)
		(p.get_child(0) as Label).add_theme_color_override("font_color", Tema.TEXTO if activo else Color.WHITE)
	for i in _tarjetas.get_child_count():
		var p: PanelContainer = _tarjetas.get_child(i)
		var activo := zona == "tarjetas" and i == tarjeta
		var s := Tema.caja(Color(0.15, 0.16, 0.24, 0.82), 22, 10 if activo else 0)
		s.content_margin_left = 16
		s.content_margin_right = 16
		s.content_margin_top = 14
		s.content_margin_bottom = 14
		s.border_color = Color.WHITE if activo else Color(1, 1, 1, 0.14)
		s.set_border_width_all(4 if activo else 1)
		p.add_theme_stylebox_override("panel", s)
	_marcar_fila()


func _marcar_fila() -> void:
	for t in _fila.get_children():
		(t as Tarjeta).seleccionar(int(t.get_meta("indice", -1)) == seccion.seleccion and zona == "fila")
	app.actualizar_ayuda()


func mover(d: Vector2i) -> void:
	if columna:
		_mover_columna(d)
		return
	match zona:
		"fila":
			if d.x != 0:
				seccion.elegir_juego(clampi(seccion.seleccion + d.x, 0, seccion.juegos.size() - 1))
			elif d.y > 0:
				_al_dia()
				if _acciones_botones.is_empty():
					return
				zona = "botones"
				_marcar()
		"botones":
			if d.x != 0:
				boton = clampi(boton + d.x, 0, _acciones_botones.size() - 1)
				_marcar()
			elif d.y < 0:
				zona = "fila"
				_marcar()
			elif d.y > 0 and _tarjetas.get_child_count() > 0:
				zona = "tarjetas"
				_marcar()
		"tarjetas":
			if d.x != 0:
				tarjeta = clampi(tarjeta + d.x, 0, _tarjetas.get_child_count() - 1)
				_marcar()
			elif d.y < 0:
				zona = "botones"
				_marcar()


## En columna: ▲▼ pasan de juego y ▶ va a los botones (◀ vuelve a la columna).
func _mover_columna(d: Vector2i) -> void:
	match zona:
		"fila":
			if d.y != 0:
				seccion.elegir_juego(clampi(seccion.seleccion + d.y, 0, seccion.juegos.size() - 1))
			elif d.x > 0:
				_al_dia()
				if _acciones_botones.is_empty():
					return
				zona = "botones"
				boton = 0
				_marcar()
		"botones":
			if d.x < 0 and boton == 0:
				zona = "fila"
				_marcar()
			elif d.x != 0:
				boton = clampi(boton + d.x, 0, _acciones_botones.size() - 1)
				_marcar()
			elif d.y != 0:
				zona = "fila"
				_marcar()
				seccion.elegir_juego(clampi(seccion.seleccion + d.y, 0, seccion.juegos.size() - 1))


## A: según la zona. Devuelve true si lo ha hecho la vista.
func activar() -> bool:
	_al_dia()
	var j := _juego()
	if j.is_empty():
		return false
	var id: String = seccion._sistema_actual()
	match zona:
		"fila":
			if j.has("saga"):
				seccion._abrir_saga(j.saga)
			else:
				app.jugar(id, j)
		"botones":
			match _acciones_botones[boton]:
				"jugar":
					app.jugar(id, j)
				"seguir":
					app.jugar(id, j, true)
				"abrir":
					seccion._abrir_saga(j.saga)
				"opciones":
					app.abrir_modal(MenuJuego.new(app, seccion, id, j))
		"tarjetas":
			var clave: String = _tarjetas.get_child(tarjeta).get_meta("clave", "")
			app.abrir_modal(TarjetaJuego.new(app, id, j, clave))
	return true


func ayuda() -> Array:
	var j := _juego()
	var a := "Jugar"
	match zona:
		"botones":
			a = {"jugar": "Jugar", "seguir": "Seguir", "opciones": "Opciones", "abrir": "Abrir"}.get(_acciones_botones[boton] if boton < _acciones_botones.size() else "jugar", "Jugar")
		"tarjetas":
			a = "Abrir"
	if j.has("saga"):
		a = "Abrir saga"
	if zona == "fuera":
		return [["◀▶", "Consola"], ["▼", "Juegos"]]
	if columna:
		return [["B", "Consolas" if zona == "fila" else "Atrás"], ["LT/RT", "Consola"], ["▶", "Botones"] if zona == "fila" else ["◀", "Juegos"], ["X", "Favorito"], ["View", "Vista"], ["Start", "Menú"], ["A", a]]
	return [["B", "Consolas" if zona == "fila" else "Atrás"], ["LT/RT", "Consola"], ["▼", "Más"], ["X", "Favorito"], ["View", "Vista"], ["Start", "Menú"], ["A", a]]
