class_name App
extends Control
## Plaii · prototipo 3: barra de secciones inferior (Inicio / Juegos / Ajustes).
## LT / RT (o Z / C): cambiar de sección · B: volver a Inicio (en Inicio, dos veces: salir).
## La App reparte la entrada a la sección activa (o a la ficha, si está abierta),
## lanza juegos y streaming, y mide las partidas.

signal favoritos_cambiados

const NOMBRES := ["Inicio", "Juegos", "Ajustes"]
const INICIO := 0
const JUEGOS := 1
const AJUSTES := 2
const RETARDO_REPETICION := 0.35
const INTERVALO_REPETICION := 0.08

var medios: Medios
var secciones: Array = []
var actual := -1

var ficha: Ficha
var barra: BarraSecciones
var estado: Label
var ayuda: Label

var pid_activo := -1
var juego_activo: Dictionary = {}
var sistema_activo := ""
var inicio_partida := 0
var aviso_salir_hasta := 0
var dir_repeticion := Vector2i.ZERO
var tiempo_repeticion := 0.0


func _ready() -> void:
	Mando.configurar()
	medios = Medios.new()
	add_child(medios)
	medios.aviso.connect(func(t): mostrar_estado(t, true))
	_construir_ui()
	ir_a(INICIO)


static func etiqueta(tamano: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", tamano)
	l.add_theme_color_override("font_color", color)
	return l


func _construir_ui() -> void:
	var fondo := ColorRect.new()
	fondo.color = Color("#14161c")
	fondo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(fondo)

	var margen := MarginContainer.new()
	margen.set_anchors_preset(PRESET_FULL_RECT)
	for lado in ["left", "right"]:
		margen.add_theme_constant_override("margin_" + lado, 32)
	margen.add_theme_constant_override("margin_top", 24)
	margen.add_theme_constant_override("margin_bottom", 16)
	add_child(margen)

	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 8)
	margen.add_child(columna)

	var contenedor := Control.new()
	contenedor.size_flags_vertical = SIZE_EXPAND_FILL
	columna.add_child(contenedor)
	for s in [SeccionInicio.new(self), SeccionJuegos.new(self), SeccionAjustes.new(self)]:
		s.visible = false
		contenedor.add_child(s)
		secciones.append(s)

	estado = etiqueta(18, Color("#8a90a0"))
	estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	columna.add_child(estado)

	ayuda = etiqueta(16, Color("#5c6270"))
	ayuda.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	columna.add_child(ayuda)

	barra = BarraSecciones.new(NOMBRES)
	columna.add_child(barra)

	ficha = Ficha.new(self)
	add_child(ficha)


# ---------- Secciones ----------

func ir_a(indice: int) -> void:
	indice = wrapi(indice, 0, secciones.size())
	if indice == actual:
		return
	if actual >= 0:
		secciones[actual].visible = false
	actual = indice
	secciones[actual].visible = true
	barra.marcar(actual)
	estado.text = ""
	secciones[actual].al_mostrar()
	actualizar_ayuda()


func actualizar_ayuda() -> void:
	if ficha != null and ficha.visible:
		ayuda.text = ficha.ayuda()
	elif actual >= 0:
		ayuda.text = secciones[actual].ayuda()


func abrir_ficha(sistema_id: String, juego: Dictionary) -> void:
	ficha.abrir(sistema_id, juego)
	actualizar_ayuda()


func abrir_sistema(id: String) -> void:
	ir_a(JUEGOS)
	secciones[JUEGOS].abrir_sistema(id)


func reescanear() -> void:
	secciones[JUEGOS].recargar()
	mostrar_estado("La biblioteca se está actualizando; los cambios se verán en Juegos.")


## Ajustes avisa de cualquier cambio: rutas y claves nuevas se aplican sin reiniciar.
func configuracion_cambiada() -> void:
	secciones[JUEGOS].recargar()


func mostrar_estado(texto: String, es_error := false) -> void:
	estado.text = texto
	estado.add_theme_color_override("font_color", Color("#ff7a6b") if es_error else Color("#8a90a0"))


# ---------- Entrada ----------

func _unhandled_input(event: InputEvent) -> void:
	if _jugando() or actual < 0:
		return
	if ficha.visible:
		ficha.entrada(event)
		return
	var s: Seccion = secciones[actual]
	if s.ocupado():
		return
	if event.is_action_pressed("seccion_anterior"):
		ir_a(actual - 1)
	elif event.is_action_pressed("seccion_siguiente"):
		ir_a(actual + 1)
	elif s.entrada(event):
		pass
	elif event.is_action_pressed("ui_cancel"):
		if actual != INICIO:
			ir_a(INICIO)
		else:
			_pedir_salida()


## Movimiento con repetición al mantener pulsado (cruceta, stick o flechas).
func _navegar(delta: float) -> void:
	var d := Vector2i.ZERO
	if Input.is_action_pressed("ui_left"):
		d.x = -1
	elif Input.is_action_pressed("ui_right"):
		d.x = 1
	elif Input.is_action_pressed("ui_up"):
		d.y = -1
	elif Input.is_action_pressed("ui_down"):
		d.y = 1
	var destino = ficha if ficha.visible else secciones[actual]
	if d != dir_repeticion:
		dir_repeticion = d
		if d != Vector2i.ZERO:
			destino.mover(d)
			tiempo_repeticion = RETARDO_REPETICION
	elif d != Vector2i.ZERO:
		tiempo_repeticion -= delta
		if tiempo_repeticion <= 0.0:
			destino.mover(d)
			tiempo_repeticion = INTERVALO_REPETICION


func _process(delta: float) -> void:
	if _jugando():
		if not OS.is_process_running(pid_activo):
			_partida_terminada()
		return
	if actual >= 0 and not secciones[actual].ocupado():
		_navegar(delta)
	else:
		dir_repeticion = Vector2i.ZERO


# ---------- Lanzar y medir partida ----------

func _jugando() -> bool:
	return pid_activo > 0


func jugar(sistema_id: String, juego: Dictionary) -> void:
	if _jugando():
		return
	var r := Lanzador.lanzar(sistema_id, juego)
	if not r.ok:
		mostrar_estado(r.error, true)
		return
	pid_activo = r.pid
	juego_activo = juego
	sistema_activo = sistema_id
	inicio_partida = Time.get_ticks_msec()
	mostrar_estado("Jugando a %s con %s…" % [juego.nombre, r.etiqueta])


## Streaming (Moonlight / Chiaki-ng): se lanza como un juego, pero no cuenta en la actividad.
func jugar_streaming(id: String) -> void:
	if _jugando():
		return
	var r := Streaming.lanzar(id)
	if not r.ok:
		mostrar_estado(r.error, true)
		return
	pid_activo = r.pid
	juego_activo = {"nombre": Streaming.nombre(id)}
	sistema_activo = ""
	inicio_partida = Time.get_ticks_msec()
	mostrar_estado("Conectando con %s…" % Streaming.nombre(id))


func _partida_terminada() -> void:
	var segundos := int((Time.get_ticks_msec() - inicio_partida) / 1000.0)
	if sistema_activo != "":
		Actividad.registrar(sistema_activo, juego_activo, segundos)
	mostrar_estado("%s: %s." % [juego_activo.nombre, Actividad.duracion(segundos)])
	pid_activo = -1
	juego_activo = {}
	dir_repeticion = Vector2i.ZERO
	DisplayServer.window_move_to_foreground()
	if actual == INICIO:
		secciones[INICIO].refrescar()


# ---------- Salir ----------

func _pedir_salida() -> void:
	if Time.get_ticks_msec() < aviso_salir_hasta:
		get_tree().quit()
	else:
		aviso_salir_hasta = Time.get_ticks_msec() + 2000
		mostrar_estado("Pulsa B otra vez para salir.")
