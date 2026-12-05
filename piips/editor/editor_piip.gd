## Editor de Piips (pantalla 20 del lienzo): el Piip en directo a la izquierda y, a la derecha, los
## apartados (LB/RB) con su cuadrícula de opciones.
##
## | Mando            | Teclado / ratón        | Qué hace                                   |
## | LB / RB          | Q / E, clic en pestaña | cambia de apartado                         |
## | Cruceta / stick  | flechas                | mueve por las opciones (◀ ▶ cambia valores) |
## | A                | Intro, clic            | elige                                      |
## | B                | Esc                    | sale (guarda)                              |
## | X                | V                      | Piip al azar                               |
## | Y                | I                      | prueba la siguiente postura                |
## | View / Select    | F5                     | deshace                                    |
## | LT / RT          | Z / C, arrastrar       | gira el Piip                               |
## | R3               | R, rueda               | acerca a la cara / aleja                   |
## | Start            | F                      | guarda                                     |
##
## Pegatinas (pantalla 21): A sobre una pegatina la pone en la cara (hasta 12) y entra a colocarla.
## | Mando                  | Teclado / ratón     | Qué hace con la pegatina |
## | Stick izq. / cruceta   | flechas, arrastrar  | la mueve                 |
## | Stick der. ◀ ▶ / LB RB | Q / E               | la gira                  |
## | Stick der. ▲ ▼ / LT RT | Z / C, rueda        | la agranda o la encoge   |
## | Y                      | I                   | la voltea                |
## | X                      | V, Supr             | la quita                 |
## | A / B                  | Intro / Esc         | la deja ahí              |
##
## Uso suelto: godot --path . res://piips/editor/editor_piip.tscn
## Dentro de Plaii: añadir PiipEditor.new() con «ruta» puesta y escuchar «cerrado».
class_name PiipEditor
extends Control

signal cerrado(estado: Dictionary)

const APARTADOS := [
	["cuerpo", "Cuerpo"], ["cabeza", "Cabeza"], ["cara", "Cara"], ["pegatinas", "Pegatinas"], ["pelo", "Pelo"], ["sombrero", "Sombrero"],
	["accesorio", "Accesorio"], ["atuendo", "Ropa"], ["calzado", "Calzado"], ["postura", "Postura"],
]
const HUECOS := {"pelo": ["pelo"], "sombrero": ["cabeza"], "accesorio": ["accesorio"],
	"atuendo": ["atuendo", "interior", "exterior"], "calzado": ["calzado"], "nariz": ["nariz"]}
const DESLIZADORES := [["altura", "Altura"], ["peso", "Complexión"], ["cabeza", "Tamaño de cabeza"], ["cabeza_ancho", "Ancho de cabeza"]]
const COLUMNAS := 4
const PASO := 0.25
const POR_DEFECTO := {
	"version": 1, "cabeza": "", "color_piel": "#c98d68",
	"cuerpo": {"altura": 0.0, "peso": 0.0, "cabeza": 0.0, "cabeza_ancho": 0.0},
	"pelo": "pelo_revuelto", "sombrero": "nada_sombrero", "nariz": "nada_nariz", "accesorio": "nada_accesorio",
	"atuendo": "peto_vaquero", "calzado": "zapatillas_naranja",
	"ojos": "brillo", "boca": "sonrisa", "postura": "pie",
	"cejas": "arco", "color_ojos": "#6b4428", "mejillas": "rubor", "pegatinas": [],
}
## Pegatinas: velocidades al colocarlas (por segundo, a fondo).
const PEG_MOVER := 0.45
const PEG_GIRAR := 150.0
const PEG_ESCALA := 1.6
const PISTAS := [["A", "Elegir"], ["B", "Salir"], ["X", "Al azar"], ["Y", "Probar postura"], ["View", "Deshacer"],
	["LT RT", "Girar"], ["R3", "Cara"], ["Start", "Guardar"]]
const PISTAS_PEGATINA := [["L", "Mover"], ["R ◀ ▶ · LB RB", "Girar"], ["R ▲ ▼ · LT RT", "Tamaño"], ["Y", "Voltear"],
	["X", "Quitar"], ["A", "Dejar"]]

## Dónde se guarda el Piip (piip.json).
var ruta := "user://piips/piip.json"
var estado: Dictionary = POR_DEFECTO.duplicate(true)

var _piip: Piip
var _mundo: Node3D
var _estudio: PiipEstudio
var _vista: SubViewport
var _giro := -0.35
var _cerca := false
var _zoom := 0.0           # 0 = cuerpo entero, 1 = cara
var _arrastrando := false
var _historial: Array[Dictionary] = []
var _apartado := 0
var _cursor := 0
var _montando := false
var _pendiente := false
var _postura_prueba := 0

var _pestanas: HBoxContainer
var _titulo: Label
var _scroll: ScrollContainer
var _contenido: Control
var _celdas: Array[Control] = []
var _pos: Array[Vector2i] = []      # fila y columna de cada celda    # lo que se puede seleccionar en el apartado actual
var _opciones: Array = []           # opción de cada celda (Dictionary) o fila del cuerpo
var _aviso: Label
var _pistas: HBoxContainer
var _colocando := -1                # pegatina que se está colocando (-1 = ninguna)
var _giro_antes := 0.0


func _ready() -> void:
	if get_parent() == get_tree().root:
		# Suelto (sin Plaii alrededor): mandos y tema por defecto.
		Mando.configurar()
		Tema.aplicar("claro")
		set_anchors_preset(Control.PRESET_FULL_RECT)
	_cargar()
	_construir_interfaz()
	await _reconstruir_piip()
	_mostrar_apartado()


# ---------------------------------------------------------------- guardar y cargar

func _cargar() -> void:
	if FileAccess.file_exists(ruta):
		var d = JSON.parse_string(FileAccess.get_file_as_string(ruta))
		if d is Dictionary:
			estado = POR_DEFECTO.duplicate(true)
			estado.merge(d, true)
			estado.cuerpo = (POR_DEFECTO.cuerpo as Dictionary).merged(d.get("cuerpo", {}), true)


func guardar() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ruta.get_base_dir()))
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	f.store_string(JSON.stringify(estado, "\t"))
	f.close()
	_avisar("Guardado")


## Configuración de Piip.construir() a partir de un piip.json (sirve para cualquier pantalla).
static func conf_de(e: Dictionary) -> Dictionary:
	var piezas: Array = []
	for tipo in ["atuendo", "calzado", "pelo", "sombrero", "accesorio", "nariz"]:
		var item := PiipCatalogo.por_id(String(e.get(tipo, "")))
		piezas.append_array(item.get("piezas", []))
	return {
		"base": "plaii", "cabeza": e.get("cabeza", ""), "color_piel": e.get("color_piel", "#c98d68"),
		"cuerpo": e.get("cuerpo", {}), "piezas": piezas, "postura": e.get("postura", "pie"),
		"cara": {"ojos": e.get("ojos", "brillo"), "boca": e.get("boca", "sonrisa"), "cejas": e.get("cejas", "arco"),
			"mejillas": e.get("mejillas", "rubor"), "color_ojos": e.get("color_ojos", "#6b4428"),
			"pegatinas": (e.get("pegatinas", []) as Array).duplicate(true)},
	}


# ---------------------------------------------------------------- interfaz

func _construir_interfaz() -> void:
	var fondo := ColorRect.new()
	fondo.color = Tema.FONDO
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fondo)
	var filas := VBoxContainer.new()
	filas.set_anchors_preset(Control.PRESET_FULL_RECT)
	filas.add_theme_constant_override("separation", 0)
	add_child(filas)
	var cuerpo := HBoxContainer.new()
	cuerpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cuerpo.add_theme_constant_override("separation", 0)
	filas.add_child(cuerpo)
	# Izquierda: el Piip en directo.
	var marco := SubViewportContainer.new()
	marco.stretch = true
	marco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	marco.size_flags_stretch_ratio = 1.05
	marco.mouse_filter = Control.MOUSE_FILTER_STOP
	marco.gui_input.connect(_raton_en_piip)
	cuerpo.add_child(marco)
	_vista = SubViewport.new()
	_vista.own_world_3d = true
	_vista.msaa_3d = Viewport.MSAA_4X
	marco.add_child(_vista)
	_mundo = Node3D.new()
	_vista.add_child(_mundo)
	_estudio = PiipEstudio.new()
	_mundo.add_child(_estudio)
	# Derecha: apartados y opciones.
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE, 0, 0, 0, Tema.ACENTO, 0))
	cuerpo.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	var margen := MarginContainer.new()
	for lado in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 26)
	margen.add_child(col)
	panel.add_child(margen)
	var cab := HBoxContainer.new()
	var t := Tema.etiqueta(28, Tema.TEXTO, true)
	t.text = "Tu Piip"
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cab.add_child(t)
	_aviso = Tema.etiqueta(16, Tema.OK, true)
	cab.add_child(_aviso)
	col.add_child(cab)
	var sp := ScrollContainer.new()
	sp.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sp.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sp.custom_minimum_size.y = 46
	col.add_child(sp)
	_pestanas = HBoxContainer.new()
	_pestanas.add_theme_constant_override("separation", 6)
	sp.add_child(_pestanas)
	for i in APARTADOS.size():
		var p := PanelContainer.new()
		var l := Tema.etiqueta(14, Tema.TEXTO_SUAVE, true)
		l.text = APARTADOS[i][1]
		p.add_child(l)
		Tema.clicable(p, func(): _ir_apartado(i))
		_pestanas.add_child(p)
	_titulo = Tema.etiqueta(15, Tema.TEXTO_SUAVE)
	col.add_child(_titulo)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	# Abajo: pistas de botones.
	var pie := PanelContainer.new()
	pie.add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE_2, 0, 0, 0, Tema.ACENTO, 10))
	filas.add_child(pie)
	_pistas = HBoxContainer.new()
	_pistas.alignment = BoxContainer.ALIGNMENT_CENTER
	_pistas.add_theme_constant_override("separation", 22)
	pie.add_child(_pistas)
	_poner_pistas()


func _poner_pistas() -> void:
	for c in _pistas.get_children():
		c.queue_free()
	for p in (PISTAS_PEGATINA if _colocando >= 0 else PISTAS):
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		var b := PanelContainer.new()
		b.add_theme_stylebox_override("panel", Tema.pildora(Tema.oscuro_neutro(), 8, 2))
		var bl := Tema.etiqueta(13, Color.WHITE, true)
		bl.text = p[0]
		b.add_child(bl)
		h.add_child(b)
		var tl := Tema.etiqueta(14, Tema.TEXTO_SUAVE)
		tl.text = p[1]
		h.add_child(tl)
		_pistas.add_child(h)


func _pintar_pestanas() -> void:
	for i in _pestanas.get_child_count():
		var p: PanelContainer = _pestanas.get_child(i)
		var activa := i == _apartado
		p.add_theme_stylebox_override("panel", Tema.pildora(Tema.ACENTO if activa else Tema.SUPERFICIE_2, 11, 5))
		(p.get_child(0) as Label).add_theme_color_override("font_color", Color.WHITE if activa else Tema.TEXTO_SUAVE)
		if activa:
			(_pestanas.get_parent() as ScrollContainer).ensure_control_visible.call_deferred(p)


func _ir_apartado(i: int) -> void:
	_apartado = wrapi(i, 0, APARTADOS.size())
	_cursor = 0
	_mostrar_apartado()


func _mostrar_apartado() -> void:
	_pintar_pestanas()
	if _contenido != null:
		_contenido.queue_free()
	_celdas.clear()
	_opciones.clear()
	_pos.clear()
	var tipo: String = APARTADOS[_apartado][0]
	match tipo:
		"cuerpo":
			_titulo.text = "Piel y proporciones. ◀ ▶ cambia el valor."
			_contenido = _vista_cuerpo()
		"pegatinas":
			_titulo.text = ""
			_contenido = _vista_pegatinas()
		"cara":
			_titulo.text = ""
			_contenido = _secciones([["Ojos", PiipCatalogo.de("ojos")], ["Color de ojos", PiipCatalogo.de("color_ojos")],
				["Cejas", PiipCatalogo.de("cejas")], ["Nariz", PiipCatalogo.de("nariz")], ["Boca", PiipCatalogo.de("boca")], ["Mejillas", PiipCatalogo.de("mejillas")]])
		_:
			var opciones := PiipCatalogo.de(tipo)
			_titulo.text = ""
			_contenido = _cuadricula(opciones)
	_scroll.add_child(_contenido)
	# El cursor empieza en lo que lleva puesto.
	if not tipo in ["cuerpo", "pegatinas"]:
		for i in _opciones.size():
			if _puesto(_opciones[i]):
				_cursor = i
				break
	_pintar_cursor()


## Varias cuadrículas con su título, una debajo de otra (la cara: ojos, color, cejas, boca, mejillas).
func _secciones(lista: Array) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for sec in lista:
		var t := Tema.etiqueta(16, Tema.TEXTO, true)
		t.text = sec[0]
		v.add_child(t)
		v.add_child(_cuadricula(sec[1], sec[1].size() > 0 and sec[1][0].has("color")))
	return v


func _cuadricula(opciones: Array, muestras := false) -> Control:
	# Posición (fila, columna) de cada celda para moverse con la cruceta aunque haya varias cuadrículas.
	var fila0 := 0
	if not _pos.is_empty():
		fila0 = _pos[_pos.size() - 1].x + 1
	var g := GridContainer.new()
	g.columns = COLUMNAS
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var i_local := 0
	for o: Dictionary in opciones:
		var c := PanelContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		c.add_child(v)
		if muestras:
			var m := Panel.new()
			m.custom_minimum_size = Vector2(0, 40)
			m.add_theme_stylebox_override("panel", Tema.caja(Color(o.color), 20, 0))
			m.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.add_child(m)
		else:
			var img := TextureRect.new()
			img.custom_minimum_size = Vector2(0, 104 if not o.tipo in ["ojos", "cejas", "boca", "mejillas", "pegatina"] else 64)
			img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			img.texture = PiipCatalogo.miniatura(o.id)
			img.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.add_child(img)
		var l := Tema.etiqueta(13, Tema.TEXTO)
		l.text = o.nombre
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.custom_minimum_size.x = 60
		v.add_child(l)
		var i := _celdas.size()
		Tema.clicable(c, func():
			_cursor = i
			_pintar_cursor()
			_elegir())
		g.add_child(c)
		_pos.append(Vector2i(fila0 + i_local / COLUMNAS, i_local % COLUMNAS))
		i_local += 1
		_celdas.append(c)
		_opciones.append(o)
	return g


## Pegatinas: las que llevas (A para recolocarlas) y las que puedes añadir.
func _vista_pegatinas() -> Control:
	var puestas: Array = []
	var lista: Array = estado.pegatinas
	for i in lista.size():
		var tipo := String(lista[i].get("id", ""))
		puestas.append({"id": "pegatina_" + tipo, "tipo": "pegatina", "valor": tipo, "puesta": i,
			"nombre": "%d · %s" % [i + 1, PiipCatalogo.PEGATINAS.get(tipo, tipo)]})
	var secs := []
	if not puestas.is_empty():
		secs.append(["En tu cara (%d de %d) · A para moverla" % [lista.size(), PiipCatalogo.MAX_PEGATINAS], puestas])
	var lleno := lista.size() >= PiipCatalogo.MAX_PEGATINAS
	secs.append(["Añadir · ya llevas %d, quita alguna" % lista.size() if lleno else "Añadir", PiipCatalogo.de("pegatina")])
	return _secciones(secs)


func _vista_cuerpo() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Fila de piel.
	var fila := _fila("Piel")
	var muestras := HBoxContainer.new()
	muestras.add_theme_constant_override("separation", 8)
	for k in PiipCatalogo.PIELES.size():
		var m := Panel.new()
		m.custom_minimum_size = Vector2(34, 34)
		m.add_theme_stylebox_override("panel", Tema.caja(Color(PiipCatalogo.PIELES[k]), 17, 2))
		Tema.clicable(m, func():
			_cursor = 0
			_poner_piel(PiipCatalogo.PIELES[k]))
		muestras.add_child(m)
	fila.add_child(muestras)
	v.add_child(fila.get_parent())
	_pos.append(Vector2i(0, 0))
	_celdas.append(fila.get_parent())
	_opciones.append({"fila": "piel", "muestras": muestras})
	for d in DESLIZADORES:
		var f := _fila(d[1])
		var menos := Tema.etiqueta(22, Tema.ACENTO, true)
		menos.text = "◀"
		var barra := ProgressBar.new()
		barra.min_value = -1.0
		barra.max_value = 1.0
		barra.step = 0.01
		barra.show_percentage = false
		barra.custom_minimum_size = Vector2(200, 14)
		barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		barra.add_theme_stylebox_override("background", Tema.caja(Tema.SUPERFICIE_2, 7, 0))
		barra.add_theme_stylebox_override("fill", Tema.caja(Tema.ACENTO, 7, 0))
		var mas := Tema.etiqueta(22, Tema.ACENTO, true)
		mas.text = "▶"
		var idx := _celdas.size()
		Tema.clicable(menos, func():
			_cursor = idx
			_pintar_cursor()
			_mover_valor(-1))
		Tema.clicable(mas, func():
			_cursor = idx
			_pintar_cursor()
			_mover_valor(1))
		f.add_child(menos)
		f.add_child(barra)
		f.add_child(mas)
		v.add_child(f.get_parent())
		_pos.append(Vector2i(_pos.size(), 0))
		_celdas.append(f.get_parent())
		_opciones.append({"fila": d[0], "barra": barra})
	_actualizar_barras()
	return v


func _fila(nombre: String) -> HBoxContainer:
	var p := PanelContainer.new()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var l := Tema.etiqueta(17, Tema.TEXTO, true)
	l.text = nombre
	l.custom_minimum_size.x = 170
	h.add_child(l)
	p.add_child(h)
	return h


func _actualizar_barras() -> void:
	for o in _opciones:
		if o.has("barra"):
			(o.barra as ProgressBar).value = float(estado.cuerpo.get(o.fila, 0.0))
		elif o.get("fila", "") == "piel":
			for k in (o.muestras as HBoxContainer).get_child_count():
				var elegida: bool = PiipCatalogo.PIELES[k] == estado.color_piel
				(o.muestras.get_child(k) as Panel).add_theme_stylebox_override("panel",
					Tema.caja(Color(PiipCatalogo.PIELES[k]), 17, 2, 4 if elegida else 0, Tema.ACENTO))


func _puesto(o: Dictionary) -> bool:
	match String(o.get("tipo", "")):
		"pegatina":
			return o.has("puesta") and o.puesta == _colocando
		"cabeza":
			return estado.cabeza == o.valor
		"ojos", "boca", "cejas", "mejillas", "color_ojos":
			return estado.get(o.tipo, "") == o.valor
		"postura":
			return estado.postura == o.valor
		"pelo", "sombrero", "accesorio", "atuendo", "calzado", "nariz":
			return estado.get(o.tipo, "nada_" + String(o.tipo)) == o.id
	return false


func _pintar_cursor() -> void:
	for i in _celdas.size():
		var c: Control = _celdas[i]
		var o: Dictionary = _opciones[i]
		var fondo := Tema.SUPERFICIE_2
		var borde := 0
		if not o.has("fila") and _puesto(o):
			fondo = Color(Tema.ACENTO, 0.12)
			borde = 2
		var s := Tema.caja(fondo, 14, 0, borde, Tema.ACENTO, 8)
		if i == _cursor:
			s = Tema.caja(fondo, 14, 6, 4, Tema.ACENTO, 8)
		c.add_theme_stylebox_override("panel", s)
	if _cursor < _celdas.size():
		_scroll.ensure_control_visible.call_deferred(_celdas[_cursor])
		# Nombre y guiño de la opción bajo el cursor.
		var o: Dictionary = _opciones[_cursor]
		if o.has("nombre"):
			var d := String(o.get("descripcion", ""))
			_titulo.text = o.nombre + ("  ·  " + d if d != "" else "")


# ---------------------------------------------------------------- entrada

func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var tipo: String = APARTADOS[_apartado][0]
	if _colocando >= 0:
		if ev is InputEventMouse:
			return
		_input_pegatina(ev)
		get_viewport().set_input_as_handled()
		return
	if ev.is_action_pressed("seccion_anterior"):
		_ir_apartado(_apartado - 1)
	elif ev.is_action_pressed("seccion_siguiente"):
		_ir_apartado(_apartado + 1)
	elif ev.is_action_pressed("ui_left", true):
		if tipo == "cuerpo":
			_mover_valor(-1)
		else:
			_mover_cursor(-1)
	elif ev.is_action_pressed("ui_right", true):
		if tipo == "cuerpo":
			_mover_valor(1)
		else:
			_mover_cursor(1)
	elif ev.is_action_pressed("ui_up", true):
		_mover_fila(-1)
	elif ev.is_action_pressed("ui_down", true):
		_mover_fila(1)
	elif ev.is_action_pressed("ui_accept"):
		if tipo != "cuerpo":
			_elegir()
	elif ev.is_action_pressed("ui_cancel"):
		_salir()
	elif ev.is_action_pressed("accion_x"):
		# En Pegatinas, X sobre una que llevas la quita; en el resto, Piip al azar.
		if tipo == "pegatinas":
			if _cursor < _opciones.size() and _opciones[_cursor].has("puesta"):
				_apuntar()
				estado.pegatinas.remove_at(_opciones[_cursor].puesta)
				_piip.poner_rasgos({"pegatinas": estado.pegatinas})
				_mostrar_apartado()
				_avisar("Pegatina quitada")
		else:
			_al_azar()
	elif ev.is_action_pressed("accion_y"):
		_probar_postura()
	elif ev.is_action_pressed("reescanear"):
		_deshacer()
	elif ev.is_action_pressed("filtro"):
		guardar()
	elif (ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_RIGHT_STICK) \
			or (ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_R):
		_cerca = not _cerca
	else:
		return
	get_viewport().set_input_as_handled()


func _raton_en_piip(ev: InputEvent) -> void:
	if _colocando >= 0:
		# Colocando: arrastrar mueve la pegatina y la rueda cambia su tamaño.
		if ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_cambiar_pegatina(Vector2.ZERO, 0.0, 1.08 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.08)
		elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			_arrastrando = ev.pressed
		elif ev is InputEventMouseMotion and _arrastrando:
			# Con la cara de cerca, el ancho de la vista es algo más de una cara.
			_cambiar_pegatina(ev.relative / maxf(_vista.size.x, 1.0) * 1.7, 0.0, 1.0)
		return
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			_arrastrando = ev.pressed
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cerca = true
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cerca = false
	elif ev is InputEventMouseMotion and _arrastrando:
		_giro += ev.relative.x * 0.01


func _process(delta: float) -> void:
	if _colocando >= 0:
		_mover_pegatina(delta)
		# De frente y de cerca mientras se coloca.
		_giro = lerp_angle(_giro, 0.0, minf(1.0, delta * 8.0))
		_cerca = true
	else:
		var g := Input.get_action_strength("sistema_siguiente") - Input.get_action_strength("sistema_anterior")
		_giro += g * delta * 2.4
	_zoom = move_toward(_zoom, 1.0 if _cerca else 0.0, delta * 3.0)
	if _piip != null:
		_piip.rotation.y = _giro
	var z := smoothstep(0.0, 1.0, _zoom)
	var centro := Vector3(0, 0.98, 0).lerp(Vector3(0, 1.45, 0), z)
	var dist := lerpf(8.4, 3.0, z)
	_estudio.camara.position = centro + Vector3(0, 0.22, 1).normalized() * dist
	_estudio.camara.look_at(centro)


## Arriba o abajo: a la celda de la fila de al lado más cercana en columna (cruza de una sección a otra).
func _mover_fila(d: int) -> void:
	if _celdas.is_empty():
		return
	var aqui := _pos[_cursor]
	var mejor := -1
	for i in _pos.size():
		if _pos[i].x == aqui.x + d:
			if mejor < 0 or absi(_pos[i].y - aqui.y) < absi(_pos[mejor].y - aqui.y):
				mejor = i
	if mejor >= 0:
		_cursor = mejor
		_pintar_cursor()


func _mover_cursor(d: int) -> void:
	if _celdas.is_empty():
		return
	_cursor = clampi(_cursor + d, 0, _celdas.size() - 1)
	_pintar_cursor()


# ---------------------------------------------------------------- cambios

func _apuntar() -> void:
	_historial.append(estado.duplicate(true))
	if _historial.size() > 60:
		_historial.pop_front()


func _elegir() -> void:
	if _cursor >= _opciones.size() or _montando:
		return
	var o: Dictionary = _opciones[_cursor]
	if _puesto(o):
		return
	if o.tipo == "pegatina":
		if o.has("puesta"):
			_empezar_pegatina(o.puesta)
		elif (estado.pegatinas as Array).size() >= PiipCatalogo.MAX_PEGATINAS:
			_avisar("Ya llevas %d pegatinas" % PiipCatalogo.MAX_PEGATINAS)
		else:
			# Nueva: en la frente, un poco a un lado según cuántas haya.
			_apuntar()
			var n := (estado.pegatinas as Array).size()
			estado.pegatinas.append({"id": o.valor, "x": 0.5 + 0.12 * ((n % 3) - 1), "y": 0.24,
				"giro": 0.0, "escala": 1.0, "espejo": false})
			_empezar_pegatina(n, false)
		return
	_apuntar()
	match String(o.tipo):
		"cabeza":
			estado.cabeza = o.valor
			_piip.poner_cabeza(o.valor)
			_piip.poner_cara(estado.ojos, estado.boca)
		"ojos", "boca", "cejas", "mejillas", "color_ojos":
			estado[o.tipo] = o.valor
			_piip.poner_rasgos({o.tipo: o.valor})
		"postura":
			estado.postura = o.valor
			_montando = true
			await _piip.poner_postura(o.valor)
			_montando = false
		_:
			_poner_pieza(o)
			# Con un atuendo nuevo, su calzado (si lo trae y vas descalzo o con el del anterior).
			if o.tipo == "atuendo":
				var calzado := PiipCatalogo.por_id(String(o.id) + "_calzado")
				if not calzado.is_empty():
					_poner_pieza(calzado)
	_pintar_cursor()


# ---------------------------------------------------------------- pegatinas

func _empezar_pegatina(i: int, apuntar := true) -> void:
	if apuntar:
		_apuntar()
	_colocando = i
	_giro_antes = _giro
	_arrastrando = false
	_piip.dibujo_cara.seleccionada = i
	_piip.poner_rasgos({"pegatinas": estado.pegatinas})
	_poner_pistas()
	_mostrar_apartado()
	_titulo.text = "Colocando: %s" % PiipCatalogo.PEGATINAS.get(String(estado.pegatinas[i].id), "")


func _terminar_pegatina() -> void:
	var i := _colocando
	_colocando = -1
	_piip.dibujo_cara.seleccionada = -1
	_piip.poner_rasgos({"pegatinas": estado.pegatinas})
	_giro = _giro_antes
	_cerca = false
	_poner_pistas()
	_mostrar_apartado()
	# El cursor, en la que acabas de dejar.
	for k in _opciones.size():
		if _opciones[k].get("puesta", -1) == i:
			_cursor = k
			_pintar_cursor()
			break


func _input_pegatina(ev: InputEvent) -> void:
	if ev.is_action_pressed("ui_accept") or ev.is_action_pressed("ui_cancel"):
		_terminar_pegatina()
	elif ev.is_action_pressed("accion_y"):
		var p: Dictionary = estado.pegatinas[_colocando]
		p.espejo = not p.get("espejo", false)
		_piip.poner_rasgos({"pegatinas": estado.pegatinas})
	elif ev.is_action_pressed("accion_x") or (ev is InputEventKey and ev.pressed and ev.keycode == KEY_DELETE):
		estado.pegatinas.remove_at(_colocando)
		_terminar_pegatina()
		_avisar("Pegatina quitada")
	elif ev.is_action_pressed("reescanear"):
		_colocando = -1
		_poner_pistas()
		_deshacer()


## Mandos y teclas que se mantienen pulsados: mover, girar y tamaño.
func _mover_pegatina(delta: float) -> void:
	var mover := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var giro := Input.get_action_strength("seccion_siguiente") - Input.get_action_strength("seccion_anterior")
	var tam := Input.get_action_strength("sistema_siguiente") - Input.get_action_strength("sistema_anterior")
	for j in Input.get_connected_joypads():
		var rx := Input.get_joy_axis(j, JOY_AXIS_RIGHT_X)
		var ry := Input.get_joy_axis(j, JOY_AXIS_RIGHT_Y)
		if absf(rx) > 0.2:
			giro += rx
		if absf(ry) > 0.2:
			tam -= ry
	if mover.length() < 0.01 and absf(giro) < 0.01 and absf(tam) < 0.01:
		return
	_cambiar_pegatina(mover * PEG_MOVER * delta, giro * PEG_GIRAR * delta, pow(PEG_ESCALA, clampf(tam, -1, 1) * delta))


func _cambiar_pegatina(mover: Vector2, girar: float, escalar: float) -> void:
	if _colocando < 0 or _colocando >= (estado.pegatinas as Array).size():
		return
	var p: Dictionary = estado.pegatinas[_colocando]
	p.x = clampf(float(p.get("x", 0.5)) + mover.x, 0.0, 1.0)
	p.y = clampf(float(p.get("y", 0.5)) + mover.y, 0.0, 1.0)
	p.giro = wrapf(float(p.get("giro", 0.0)) + girar, -180.0, 180.0)
	p.escala = clampf(float(p.get("escala", 1.0)) * escalar, 0.4, 3.0)
	_piip.poner_rasgos({"pegatinas": estado.pegatinas})


func _poner_pieza(o: Dictionary) -> void:
	estado[o.tipo] = o.id
	for h: String in HUECOS[o.tipo]:
		_piip.quitar_prenda(h)
	for id: String in o.get("piezas", []):
		_piip.poner_prenda(id)
	_piip._esconder_tapado()


func _poner_piel(color: String) -> void:
	if estado.color_piel == color:
		return
	_apuntar()
	estado.color_piel = color
	_piip.poner_color_piel(Color(color))
	_actualizar_barras()
	_pintar_cursor()


func _mover_valor(d: int) -> void:
	if _cursor >= _opciones.size():
		return
	var o: Dictionary = _opciones[_cursor]
	if o.get("fila", "") == "piel":
		var i := PiipCatalogo.PIELES.find(estado.color_piel)
		_poner_piel(PiipCatalogo.PIELES[clampi(i + d, 0, PiipCatalogo.PIELES.size() - 1)])
		return
	var actual := float(estado.cuerpo.get(o.fila, 0.0))
	var nuevo := clampf(snappedf(actual + d * PASO, PASO), -1.0, 1.0)
	if nuevo == actual:
		return
	_apuntar()
	estado.cuerpo[o.fila] = nuevo
	_piip.poner_cuerpo({o.fila: nuevo})
	_actualizar_barras()


func _probar_postura() -> void:
	if _montando:
		return
	_postura_prueba = (_postura_prueba + 1) % Piip.POSTURAS.size()
	_montando = true
	await _piip.poner_postura(Piip.POSTURAS[_postura_prueba])
	_montando = false
	_avisar("Postura de prueba · A en «Postura» para quedártela")


func _al_azar() -> void:
	_apuntar()
	var azar := func(tipo: String, nada: float) -> String:
		var ops := PiipCatalogo.de(tipo).filter(func(o): return not String(o.id).begins_with("nada_"))
		return "nada_" + tipo if randf() < nada or ops.is_empty() else String(ops.pick_random().id)
	estado.pelo = azar.call("pelo", 0.1)
	estado.sombrero = azar.call("sombrero", 0.55)
	estado.accesorio = azar.call("accesorio", 0.7)
	estado.nariz = azar.call("nariz", 0.4)
	estado.atuendo = azar.call("atuendo", 0.0)
	var calzado := String(estado.atuendo) + "_calzado"
	estado.calzado = calzado if not PiipCatalogo.por_id(calzado).is_empty() else azar.call("calzado", 0.2)
	var cabezas := PiipCatalogo.de("cabeza")
	estado.cabeza = String(cabezas.pick_random().valor)
	estado.color_piel = PiipCatalogo.PIELES.pick_random()
	estado.ojos = PiipCatalogo.OJOS.keys().pick_random()
	estado.boca = PiipCatalogo.BOCAS.keys().pick_random()
	estado.cejas = PiipCatalogo.CEJAS.keys().pick_random()
	estado.mejillas = PiipCatalogo.MEJILLAS.keys().pick_random()
	estado.color_ojos = PiipCatalogo.COLORES_OJOS.keys().pick_random()
	await _reconstruir_piip()
	_mostrar_apartado()


func _deshacer() -> void:
	if _historial.is_empty():
		_avisar("Nada que deshacer")
		return
	estado = _historial.pop_back()
	await _reconstruir_piip()
	_mostrar_apartado()


func _salir() -> void:
	guardar()
	cerrado.emit(estado)
	if get_parent() == get_tree().root:
		get_tree().quit()


func _reconstruir_piip() -> void:
	if _montando:
		_pendiente = true
		return
	_montando = true
	if _piip != null:
		_piip.queue_free()
	_piip = Piip.new()
	_mundo.add_child(_piip)
	await _piip.construir(conf_de(estado))
	_montando = false
	if _pendiente:
		_pendiente = false
		await _reconstruir_piip()


func _avisar(texto: String) -> void:
	_aviso.text = texto
	var t := create_tween()
	_aviso.modulate.a = 1.0
	t.tween_interval(1.6)
	t.tween_property(_aviso, "modulate:a", 0.0, 0.5)
