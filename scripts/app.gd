class_name App
extends Control
## Plaii: barra superior (avatar, título, reloj), sección activa y barra inferior
## (pistas de botones a los lados y dock de secciones en el centro).
## LB / RB (o Q / E): cambiar de sección · B: volver (en Inicio, dos veces: salir).
## La App reparte la entrada a la sección activa (o a la ficha, si está abierta),
## lanza juegos y streaming, y mide las partidas.

signal favoritos_cambiados

const NOMBRES := ["Inicio", "Biblioteca", "Vídeo y apps", "Galería", "Trofeos", "Amigos", "Mandos", "Ajustes", "Descargas"]
const ICONOS := ["inicio", "juegos", "play", "galeria", "trofeo", "usuario", "mando", "ajustes", "descargas"]
const INICIO := 0
const JUEGOS := 1
const MEDIA := 2
const GALERIA := 3
const TROFEOS := 4
const SOCIAL := 5
const MANDOS := 6
const AJUSTES := 7
const DESCARGAS := 8
## Las seis del dock (como en las consolas). Las otras se abren desde dentro de una de ellas y el
## dock marca a su «madre»: Vídeo y apps desde Inicio, Amigos desde Trofeos, Mandos desde Ajustes.
const DOCK := [INICIO, JUEGOS, GALERIA, TROFEOS, DESCARGAS, AJUSTES]
const MADRE := {MEDIA: INICIO, SOCIAL: TROFEOS, MANDOS: AJUSTES}
const SIN_INFANTIL := [MEDIA, AJUSTES, DESCARGAS]
## Música de cada sección (paquetes de 5 temas: inicio, juegos, galería, trofeos, ajustes).
const MUSICA_SECCION := [0, 1, 2, 2, 3, 3, 4, 4, 4]
const RETARDO_REPETICION := 0.35
const INTERVALO_REPETICION := 0.08
const DURACION_AVISO := 3.5
const INTERVALO_BANDEJA := 6.0

var medios: Medios
var arte_plataforma: ArtePlataforma
var mando_pc: MandoPC
var secciones: Array = []
var actual := -1

var ficha: Ficha
var barra: BarraSecciones
var titulo: Label
var reloj: Label
var mini_musica: PanelContainer
var _mini_portada: TextureRect
var _mini_texto: Label
var _mini_portada_ruta := ""
var cartel_cancion: PanelContainer
var _cartel_texto: Label
var _tween_cartel: Tween
var pistas_izq: HBoxContainer
var pistas_der: HBoxContainer
var aviso: PanelContainer
var aviso_texto: Label
var _tween_aviso: Tween

var pid_activo := -1
var integrado: JuegoIntegrado = null
var modales: Array = []
var sonidos: Sonidos
var avatar: PanelContainer
var avatar_letra: Label
var logros: Logros
var nube: Nube
var cuenta: CuentaPlaii
var steam: Steam
var amigos: Amigos           # Social (RetroAchievements y Steam)
var discord: Discord         # «Jugando a … en Plaii» en Discord
var lector: LectorDiscos     # disco metido en el lector (juego, película, música)
var lector_usb: LectorUsb    # memorias USB y discos externos conectados
var vigia: VigiaBiblioteca   # nota juegos añadidos o quitados sin reescanear todo
var arte_remoto: ArteRemoto
var actualizador: Actualizador
var medio_activo := false    # lo abierto es un reproductor o una app de Media (Home lo cierra)
var mando_teclado: MandoTeclado   # el mando como teclado y ratón dentro de las apps de Media
var _copia_disco: CopiaDisco
var nucleos_3d: Nucleos3D
var fondo_juego: FondoJuego
var clip_juego: ClipJuego
var segunda: SegundaPantalla    # portátiles de doble pantalla
var usando_mando := false        # último uso: mando (teclado en pantalla) o teclado/ratón          # ventanas encima de todo (selector de carpetas…): la última manda
var juego_activo: Dictionary = {}
var sistema_activo := ""
var inicio_partida := 0
var aviso_salir_hasta := 0
var _tarea_bandeja := -1
var _resultado_bandeja: Dictionary = {}
## Tras cambiar de tema se vuelve a montar la interfaz: sin intro y en la sección donde estaba.
static var _volver_a := -1
var dir_repeticion := Vector2i.ZERO
var tiempo_repeticion := 0.0


func _ready() -> void:
	# Android: permiso para leer la biblioteca (microSD, almacenamiento compartido).
	if OS.get_name() == "Android":
		OS.request_permissions()
	Mando.configurar()
	add_child(Tirones.new())
	DisplayServer.window_set_min_size(Vector2i(960, 600))
	aplicar_pantalla()
	medios = Medios.new()
	add_child(medios)
	arte_plataforma = ArtePlataforma.new()
	arte_plataforma.medios = medios
	add_child(arte_plataforma)
	arte_plataforma.listo.connect(medallas_cambiadas)
	mando_pc = MandoPC.new()
	add_child(mando_pc)
	medios.aviso.connect(func(t): mostrar_estado(t, true))
	Perfiles.cargar()
	ClavesViajeras.sincronizar()
	_tema_del_perfil()
	sonidos = Sonidos.new()
	add_child(sonidos)
	nube = Nube.new()
	add_child(nube)
	cuenta = CuentaPlaii.new()
	add_child(cuenta)
	# Lo ligero del perfil se sube a su cuenta de Plaii cada pocos minutos si cambió.
	var t_cuenta := Timer.new()
	t_cuenta.wait_time = 180.0
	t_cuenta.autostart = true
	t_cuenta.timeout.connect(subir_cuenta)
	add_child(t_cuenta)
	steam = Steam.new()
	add_child(steam)
	steam.biblioteca_cambiada.connect(func(): _escanear_tiendas())
	amigos = Amigos.new(self)
	add_child(amigos)
	discord = Discord.new()
	add_child(discord)
	mando_teclado = MandoTeclado.new()
	add_child(mando_teclado)
	mando_teclado.cerrar_pedido.connect(func():
		if medio_activo and pid_activo > 0:
			OS.kill(pid_activo))
	lector = LectorDiscos.new()
	add_child(lector)
	lector.cambiado.connect(_disco_cambiado)
	actualizador = Actualizador.new()
	add_child(actualizador)
	actualizador.estado.connect(func(t): mostrar_estado(t))
	arte_remoto = ArteRemoto.new()
	add_child(arte_remoto)
	arte_remoto.cambiado.connect(func():
		medios.olvidar_sin_caratula()   # lo que no tenía nadie puede estar ahora en el repositorio
		medios.olvidar_arte()
		iconos_cambiados())
	vigia = VigiaBiblioteca.new()
	add_child(vigia)
	vigia.cambiado.connect(func(id):
		var sj = secciones[JUEGOS]
		if sj.cargado and not sj.en_consolas and sj._sistema_actual() == id:
			sj.refrescar_juegos()
		if actual == INICIO and not _jugando():
			secciones[INICIO].refrescar())
	lector_usb = LectorUsb.new()
	add_child(lector_usb)
	lector_usb.conectado.connect(func(u):
		mostrar_estado("USB conectado: %s%s" % [u.etiqueta, (" · %d juegos" % int(u.juegos)) if int(u.get("juegos", 0)) > 0 else ""])
		sonidos.tocar("aceptar"))
	lector_usb.cambiado.connect(func(_l):
		if actual == INICIO and not _jugando():
			secciones[INICIO].refrescar()
			if not lector_usb.usbs.is_empty():
				secciones[INICIO].elegir_disco("usb"))
	nucleos_3d = Nucleos3D.new()
	add_child(nucleos_3d)
	nucleos_3d.progreso.connect(func(t): mostrar_estado(t))
	nucleos_3d.terminado.connect(func(ok, t): mostrar_estado(t, not ok))
	nube.estado.connect(func(t): if not modales.any(func(m): return m is VentanaNube): mostrar_estado(t))
	logros = Logros.new()
	add_child(logros)
	logros.logro_conseguido.connect(func(d):
		sonidos.tocar("logro")
		if integrado:
			integrado.mostrar_logro(d))
	logros.juego_listo.connect(func(info):
		if integrado:
			integrado.al_juego_con_logros(info))
	_construir_ui()
	var rearmado := _volver_a >= 0
	ir_a(_volver_a if rearmado else INICIO)
	_volver_a = -1
	# La intro solo al arrancar Plaii de verdad (no en escenas de prueba que instancian la App).
	if Sonidos.activado("intro") and get_tree().current_scene == self and not rearmado:
		var intro := Intro.new()
		add_child(intro)
		intro.terminada.connect(func():
			sonidos.actualizar_musica(_jugando())
			_arranque_en_segundo_plano()
			_primeros_pasos())
		intro.iniciar.call_deferred(sonidos)
	else:
		sonidos.actualizar_musica()
		_arranque_en_segundo_plano.call_deferred()
		if get_tree().current_scene == self:
			_primeros_pasos.call_deferred()
	var reloj_bandeja := Timer.new()
	reloj_bandeja.wait_time = INTERVALO_BANDEJA
	reloj_bandeja.autostart = true
	reloj_bandeja.timeout.connect(revisar_bandeja)
	add_child(reloj_bandeja)
	get_window().files_dropped.connect(_al_soltar_archivos)


## Lo que Plaii hace al arrancar y no hace falta para ver Inicio (tiendas, nube, cuenta, arte,
## actualizaciones…). Empieza cuando acaba la intro: antes se cruzaba con ella y la trababa.
func _arranque_en_segundo_plano() -> void:
	if _arrancado:
		return
	_arrancado = true
	_revisar_fallo_anterior.call_deferred()
	_mirar_actualizacion.call_deferred()
	revisar_bandeja.call_deferred()
	# Iconos y marcos de consola leídos de antemano, poco a poco (la Biblioteca se abre al momento).
	get_tree().create_timer(0.3).timeout.connect(func(): Emblemas.precargar(get_tree()))
	get_tree().create_timer(0.6).timeout.connect(_arte_a_biblioteca)
	get_tree().create_timer(1.0).timeout.connect(func(): _escanear_tiendas(true))
	get_tree().create_timer(1.5).timeout.connect(sincronizar_nube)
	get_tree().create_timer(2.0).timeout.connect(traer_cuenta)
	get_tree().create_timer(2.5).timeout.connect(func(): arte_plataforma.actualizar(Config.ids_con_juegos()))
	get_tree().create_timer(4.0).timeout.connect(func(): arte_remoto.actualizar())

var _arrancado := false


## Compatibilidad: las secciones crean sus textos con App.etiqueta(); ahora usa el tema.
static func etiqueta(tamano: int, color: Color) -> Label:
	return Tema.etiqueta(tamano, color)


func _construir_ui() -> void:
	add_child(Fondo.new())
	fondo_juego = FondoJuego.new(self)
	add_child(fondo_juego)
	clip_juego = ClipJuego.new(self)
	add_child(clip_juego)
	segunda = SegundaPantalla.new(self)
	add_child(segunda)
	Input.joy_connection_changed.connect(_mando_conectado)

	var margen := MarginContainer.new()
	margen.set_anchors_preset(PRESET_FULL_RECT)
	for lado in ["left", "right"]:
		margen.add_theme_constant_override("margin_" + lado, 28)
	margen.add_theme_constant_override("margin_top", 16)
	margen.add_theme_constant_override("margin_bottom", 10)
	add_child(margen)

	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 10)
	margen.add_child(columna)

	# --- Barra superior: avatar · título · reloj ---
	var arriba := HBoxContainer.new()
	arriba.add_theme_constant_override("separation", 16)
	columna.add_child(arriba)

	avatar = PanelContainer.new()
	avatar.custom_minimum_size = Vector2(52, 52)
	avatar_letra = Tema.etiqueta(24, Color.WHITE, true)
	avatar_letra.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	avatar_letra.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	avatar.add_child(avatar_letra)
	Tema.clicable(avatar, abrir_perfiles)
	arriba.add_child(avatar)
	_pintar_avatar()

	var caja_titulo := PanelContainer.new()
	caja_titulo.add_theme_stylebox_override("panel", Tema.pildora(Tema.SUPERFICIE, 28, 10))
	caja_titulo.size_flags_horizontal = SIZE_EXPAND_FILL
	titulo = Tema.etiqueta(26, Tema.TEXTO, true)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caja_titulo.add_child(titulo)
	arriba.add_child(caja_titulo)

	# Mini reproductor de «Música» (solo cuando suena algo): portada, disco y pista, y ⏸/▶.
	mini_musica = PanelContainer.new()
	mini_musica.add_theme_stylebox_override("panel", Tema.pildora(Tema.SUPERFICIE, 8, 6))
	mini_musica.visible = false
	var fila_mini := HBoxContainer.new()
	fila_mini.add_theme_constant_override("separation", 10)
	mini_musica.add_child(fila_mini)
	var mini_portada_caja := PanelContainer.new()
	mini_portada_caja.custom_minimum_size = Vector2(38, 38)
	mini_portada_caja.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	mini_portada_caja.add_theme_stylebox_override("panel", Tema.caja(Tema.ACENTO, 19, 0))
	_mini_portada = TextureRect.new()
	_mini_portada.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_mini_portada.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	mini_portada_caja.add_child(_mini_portada)
	fila_mini.add_child(mini_portada_caja)
	_mini_texto = Tema.etiqueta(15, Tema.TEXTO, true)
	_mini_texto.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_mini_texto.custom_minimum_size.x = 150
	fila_mini.add_child(_mini_texto)
	Tema.clicable(mini_musica, abrir_musica)
	arriba.add_child(mini_musica)

	var caja_reloj := PanelContainer.new()
	caja_reloj.add_theme_stylebox_override("panel", Tema.pildora(Tema.SUPERFICIE, 20, 10))
	var fila_reloj := HBoxContainer.new()
	fila_reloj.add_theme_constant_override("separation", 10)
	fila_reloj.add_child(Tema.icono("reloj", 24, Tema.TEXTO))
	reloj = Tema.etiqueta(22, Tema.TEXTO, true)
	fila_reloj.add_child(reloj)
	caja_reloj.add_child(fila_reloj)
	arriba.add_child(caja_reloj)
	_actualizar_reloj()
	var t := Timer.new()
	t.wait_time = 5.0
	t.autostart = true
	t.timeout.connect(_actualizar_reloj)
	add_child(t)

	# --- Secciones ---
	var contenedor := Control.new()
	contenedor.size_flags_vertical = SIZE_EXPAND_FILL
	columna.add_child(contenedor)
	for s in [SeccionInicio.new(self), SeccionJuegos.new(self), SeccionMedia.new(self), SeccionGaleria.new(self), SeccionTrofeos.new(self), SeccionSocial.new(self), SeccionMandos.new(self), SeccionAjustes.new(self), SeccionDescargas.new(self)]:
		s.visible = false
		contenedor.add_child(s)
		secciones.append(s)

	# --- Barra inferior: pistas · dock · pistas ---
	var abajo := HBoxContainer.new()
	columna.add_child(abajo)
	var izq := HBoxContainer.new()
	izq.size_flags_horizontal = SIZE_EXPAND_FILL
	izq.alignment = BoxContainer.ALIGNMENT_BEGIN
	abajo.add_child(izq)
	pistas_izq = _caja_pistas(izq)
	barra = BarraSecciones.new(DOCK.map(func(i): return NOMBRES[i]), DOCK.map(func(i): return ICONOS[i]))
	barra.pulsada.connect(func(i):
		if not _jugando() and not ficha.visible and not secciones[actual].ocupado():
			ir_a(DOCK[i]))
	abajo.add_child(barra)
	var der := HBoxContainer.new()
	der.size_flags_horizontal = SIZE_EXPAND_FILL
	der.alignment = BoxContainer.ALIGNMENT_END
	abajo.add_child(der)
	pistas_der = _caja_pistas(der)

	# --- Aviso flotante ---
	aviso = PanelContainer.new()
	aviso.add_theme_stylebox_override("panel", Tema.pildora(Tema.oscuro_neutro(), 22, 10))
	aviso_texto = Tema.etiqueta(18, Color.WHITE, true)
	aviso.add_child(aviso_texto)
	aviso.modulate.a = 0.0
	aviso.mouse_filter = MOUSE_FILTER_IGNORE
	aviso.z_index = 20
	add_child(aviso)
	# Cartel discreto de «Mi música» (arriba a la derecha, bajo el reloj): qué canción suena.
	cartel_cancion = PanelContainer.new()
	cartel_cancion.add_theme_stylebox_override("panel", Tema.pildora(Color(Tema.SUPERFICIE, 0.92), 16, 7))
	var fila_c := HBoxContainer.new()
	fila_c.add_theme_constant_override("separation", 8)
	fila_c.add_child(Tema.icono("play", 18, Tema.ACENTO))
	_cartel_texto = Tema.etiqueta(15, Tema.TEXTO, true)
	_cartel_texto.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_cartel_texto.custom_minimum_size.x = 0
	fila_c.add_child(_cartel_texto)
	cartel_cancion.add_child(fila_c)
	cartel_cancion.modulate.a = 0.0
	cartel_cancion.mouse_filter = MOUSE_FILTER_IGNORE
	cartel_cancion.z_index = 19
	add_child(cartel_cancion)
	sonidos.cancion.connect(_mostrar_cancion)
	sonidos.reproductor_cambio.connect(_pintar_mini_musica)

	ficha = Ficha.new(self)
	add_child(ficha)


func _caja_pistas(padre: HBoxContainer) -> HBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Tema.pildora(Tema.SUPERFICIE, 18, 10))
	p.size_flags_vertical = SIZE_SHRINK_CENTER
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 14)
	p.add_child(fila)
	padre.add_child(p)
	return fila


func _actualizar_reloj() -> void:
	var f := Time.get_datetime_dict_from_system()
	reloj.text = "%02d:%02d  |  %02d/%02d" % [f.hour, f.minute, f.day, f.month]


# ---------- Secciones ----------

## LB/RB: la sección anterior o siguiente del dock (desde una sección de dentro, contando su madre).
## Una vez al día, al arrancar: ¿hay versión nueva? (sin molestar si no se puede comprobar)
func _mirar_actualizacion() -> void:
	if get_tree().current_scene != self or OS.has_feature("editor"):
		return
	var hoy := Time.get_date_string_from_system()
	if str(Config.obtener(["interfaz", "ultima_comprobacion"], "")) == hoy:
		return
	await get_tree().create_timer(8.0).timeout
	await actualizador.comprobar()
	Config.poner(["interfaz", "ultima_comprobacion"], hoy)
	Config.guardar()
	if not actualizador.nueva.is_empty() and not _jugando():
		abrir_modal(VentanaAviso.new(self, "Hay una versión nueva de Plaii",
			"Versión %s (tienes la %d). Se baja, Plaii se cierra un momento y se vuelve a abrir ya actualizado. Tus partidas, perfiles y ajustes no se tocan.\nTambién puedes hacerlo luego desde Descargas → Actualizaciones." % [actualizador.nueva.version, Actualizador.version_actual()],
			[["Actualizar ahora", func():
				# Se ve el progreso (tamaño, velocidad, lo que queda) en Descargas → Actualizaciones.
				secciones[DESCARGAS].pestana = "actualizaciones"
				ir_a(DESCARGAS)
				actualizador.instalar(self)],
			["Al cerrar Plaii", func(): actualizador.instalar(self, true)], ["Más tarde", func(): pass]]))


## El arte de consola de este equipo, a la biblioteca compartida (si allí falta): así lo ven los
## demás equipos que usan esa biblioteca aunque su Plaii no lo traiga.
func _arte_a_biblioteca() -> void:
	if get_tree().current_scene != self:
		return
	await get_tree().create_timer(12.0).timeout
	var n := Emblemas.llevar_a_biblioteca()
	if n > 0:
		print("Arte de consolas copiado a la biblioteca: %d archivos" % n)


## Al arrancar: lo primero, entrar con la cuenta de Plaii si ningún perfil de este equipo la tiene
## (una vez; luego se queda conectada). Después, el asistente de la biblioteca o «¿Quién juega?».
func _primeros_pasos() -> void:
	var siguiente := func():
		if Asistente.hace_falta():
			abrir_modal(Asistente.new(self))
		elif Perfiles.lista.size() > 1:
			abrir_modal(SelectorPerfil.new(self, true))
	if not Perfiles.alguno_con_cuenta() and str(Config.obtener(["interfaz", "pedir_cuenta"], "si")) != "no":
		var v := VentanaCuenta.new(self, "inicio")
		v.cerrada.connect(siguiente, CONNECT_DEFERRED)
		abrir_modal(v)
		return
	siguiente.call()


func ir_paso(paso: int) -> void:
	var pos := DOCK.find(MADRE.get(actual, actual))
	for _i in DOCK.size():
		pos = wrapi(pos + paso, 0, DOCK.size())
		if not (Infantil.es_actual() and DOCK[pos] in SIN_INFANTIL):
			break
	ir_a(DOCK[pos])


func ir_a(indice: int) -> void:
	var _t := Tirones.t()
	_ir_a_medido(indice)
	Tirones.fin("ir a sección %d" % indice, _t)


func _ir_a_medido(indice: int) -> void:
	indice = clampi(indice, 0, secciones.size() - 1)
	# Perfil infantil: sin Ajustes, Descargas ni Vídeo y apps.
	if Infantil.es_actual() and indice in SIN_INFANTIL:
		mostrar_estado("Esa parte no está en este perfil.")
		return
	if indice == actual:
		return
	if actual >= 0:
		if actual == INICIO and secciones[INICIO].en_avatar:
			secciones[INICIO]._salir_avatar()
		secciones[actual].visible = false
		if sonidos:
			sonidos.tocar("seccion")
	actual = indice
	Tirones.seccion(str(secciones[actual].get_script().resource_path.get_file().get_basename()))
	secciones[actual].visible = true
	barra.marcar(DOCK.find(MADRE.get(actual, actual)))
	if sonidos:
		sonidos.seccion(MUSICA_SECCION[actual])
	mostrar_estado("")
	# Las secciones pesadas (listas, imágenes, red) no se rehacen si solo se pasa por encima con
	# LB/RB: se espera un momento y, si sigues ahí, se preparan. Así cambiar rápido va fluido.
	_turno_seccion += 1
	if actual in SECCIONES_PESADAS:
		var turno := _turno_seccion
		var destino := actual
		get_tree().create_timer(0.18).timeout.connect(func():
			if turno == _turno_seccion and actual == destino:
				secciones[destino].al_mostrar()
				actualizar_ayuda())
	else:
		secciones[actual].al_mostrar()
	actualizar_ayuda()


var _turno_seccion := 0
const SECCIONES_PESADAS := [GALERIA, TROFEOS, SOCIAL, DESCARGAS, MEDIA]


## Refresca título y pistas de botones según la sección (o la ficha) activa.
var _firma_pistas := ""


func actualizar_ayuda() -> void:
	if actual < 0 or pistas_izq == null:
		return
	var fuente = _destino()
	titulo.text = fuente.titulo()
	if fondo_juego:
		var sel: Dictionary = secciones[actual].juego_actual() if actual in [INICIO, JUEGOS] and secciones[actual].has_method("juego_actual") else {}
		fondo_juego.mostrar(sel.get("sistema", ""), sel.get("juego", {}))
		if clip_juego:
			# Solo en la Biblioteca (en Inicio, y por tanto durante la intro, suena solo el tema de fondo).
			clip_juego.elegido(sel.get("sistema", "") if actual == JUEGOS and _destino() == secciones[actual] else "", sel.get("juego", {}))
		if segunda and segunda.panel:
			segunda.panel.mostrar(NOMBRES[actual], sel.get("sistema", ""), sel.get("juego", {}))
	var pares: Array = fuente.ayuda()
	# Por defecto solo lo imprescindible: aceptar y volver (A/B, o Intro/Esc en ventanas de teclado).
	if not pistas_todas():
		pares = pares.filter(func(par): return par[0] in ["A", "B", "Esc", "Intro"])
	# Las mismas pistas que ya se ven (pasando juegos, casi siempre): no se rehacen.
	var firma := str(pares)
	if firma == _firma_pistas and pistas_izq.get_child_count() + pistas_der.get_child_count() > 0:
		return
	_firma_pistas = firma
	for c in pistas_izq.get_children():
		c.queue_free()
	for c in pistas_der.get_children():
		c.queue_free()
	var n_izq := 0
	var n_der := 0
	for par in pares:
		var es_a: bool = par[0] == "A"
		(pistas_der if es_a else pistas_izq).add_child(PistaBoton.new(par[0], par[1]))
		n_der += int(es_a)
		n_izq += int(not es_a)
	pistas_izq.get_parent().visible = n_izq > 0
	pistas_der.get_parent().visible = n_der > 0


## Ajustes → Pantalla → «Leyenda de botones».
static func pistas_todas() -> bool:
	return str(Config.obtener(["interfaz", "pistas"], "minimas")) == "todas"


func abrir_ficha(sistema_id: String, juego: Dictionary) -> void:
	ficha.abrir(sistema_id, juego)
	actualizar_ayuda()


func abrir_biblioteca() -> void:
	ir_a(JUEGOS)


func abrir_sistema(id: String) -> void:
	ir_a(JUEGOS)
	secciones[JUEGOS].abrir_sistema(id)


func reescanear() -> void:
	secciones[JUEGOS].recargar()
	mostrar_estado("Actualizando la biblioteca…")


## PC · Steam, Epic y GOG no tienen carpeta: un sistema solo sale en Inicio y en Juegos si su
## índice tiene juegos, y su índice solo se llenaba al abrirlo (no salían nunca). Se leen al arrancar
## (y al cambiar ajustes), en segundo plano, tras traer de Steam la lista de comprados.
var _hilo_tiendas: Thread


var _tiendas_pendiente := false


func _escanear_tiendas(con_comprados := false) -> void:
	if con_comprados:
		if Steam.con_api():
			await steam.actualizar_biblioteca()
		else:
			steam.actualizar_biblioteca()   # sin clave tarda (nombres de la tienda): avisa al ir teniendo
	if _hilo_tiendas != null:
		_tiendas_pendiente = true
		return
	var ids: Array = []
	for id in Config.sistemas:
		if str(Config.sistemas[id].get("especial", "")) in ["steam", "epic", "gog"]:
			ids.append(id)
	var sistemas := Config.sistemas.duplicate(true)
	var raiz := Config.raiz_roms()
	_hilo_tiendas = Thread.new()
	_hilo_tiendas.start(func():
		var cambiados: Array = []
		for id in ids:
			var r := Biblioteca.escanear_sistema(raiz, id, sistemas)
			if r.ok and not Indice.iguales(Indice.ver(id), r.juegos):
				Indice.guardar(id, r.juegos)
				cambiados.append(id)
		_tiendas_leidas.call_deferred(cambiados))


func _tiendas_leidas(cambiados: Array) -> void:
	_hilo_tiendas.wait_to_finish()
	_hilo_tiendas = null
	if _tiendas_pendiente:
		_tiendas_pendiente = false
		_escanear_tiendas.call_deferred()
	if cambiados.is_empty():
		return
	secciones[JUEGOS].recargar()
	if actual == INICIO:
		secciones[INICIO].refrescar()


## Ajustes avisa de cualquier cambio: rutas y claves nuevas se aplican sin reiniciar.
func configuracion_cambiada() -> void:
	if sonidos:
		sonidos.actualizar_musica(_jugando())
	if logros:
		logros.aplicar_hardcore()
	aplicar_pantalla()
	secciones[JUEGOS].recargar()
	_escanear_tiendas(true)


# ---------- Biblioteca y bandeja ----------

func crear_biblioteca() -> void:
	var r := Organizador.crear_biblioteca(str(Config.obtener(["rutas", "biblioteca"], "")), Config.sistemas)
	if not r.ok:
		mostrar_estado(r.error, true)
		return
	for clave in r.rutas:
		Config.poner(["rutas", clave], r.rutas[clave])
	Config.guardar()
	var id := str(Perfiles.actual.get("id", ""))
	Perfiles.cargar()
	if id != "":
		Perfiles.cambiar(id)
	perfil_cambiado()
	configuracion_cambiada()
	Emblemas.llevar_a_biblioteca()
	mostrar_estado("Biblioteca lista. Suelta tus ROMs en «Soltar aquí» o arrástralas a esta ventana.")


func abrir_bandeja() -> void:
	var bandeja := str(Config.obtener(["rutas", "bandeja"], ""))
	if bandeja == "" or not DirAccess.dir_exists_absolute(bandeja):
		mostrar_estado("Primero crea la biblioteca en Ajustes.", true)
		return
	OS.shell_open(ProjectSettings.globalize_path(bandeja))


## Ordena la bandeja en segundo plano (una tarea a la vez; nunca durante una partida).
func revisar_bandeja(espera: int = Organizador.ESPERA_SEGUNDOS) -> void:
	var bandeja := str(Config.obtener(["rutas", "bandeja"], ""))
	if _tarea_bandeja >= 0 or _jugando() or bandeja == "" or Config.raiz_roms() == "":
		return
	_resultado_bandeja = {}
	var raiz := Config.raiz_roms()
	var sistemas := Config.sistemas.duplicate(true)
	_tarea_bandeja = WorkerThreadPool.add_task(func():
		var r := Organizador.ordenar_bandeja(bandeja, raiz, sistemas, espera)
		# Actualiza el índice de los sistemas que han recibido juegos.
		for id in r.movidos:
			var esc := Biblioteca.escanear_sistema(raiz, id, sistemas)
			if esc.ok:
				Indice.guardar(id, esc.juegos)
		_resultado_bandeja = r
		_bandeja_terminada.call_deferred())


func _bandeja_terminada() -> void:
	WorkerThreadPool.wait_for_task_completion(_tarea_bandeja)
	_tarea_bandeja = -1
	var r := _resultado_bandeja
	if r.is_empty():
		return
	var frases: Array[String] = []
	if not r.movidos.is_empty():
		var partes: Array[String] = []
		var total := 0
		for id in r.movidos:
			partes.append("%d de %s" % [r.movidos[id], Config.sistemas[id].nombre])
			total += r.movidos[id]
		frases.append("%s: %s." % ["Juego nuevo" if total == 1 else "Juegos nuevos", ", ".join(partes)])
		secciones[JUEGOS].recargar()
		if actual == INICIO:
			secciones[INICIO].refrescar()
	if r.get("bios", 0) > 0:
		frases.append("BIOS puesta en su sitio (%d)." % r.bios)
	if r.repetidos > 0:
		frases.append("%d ya %s en la biblioteca." % [r.repetidos, "estaba" if r.repetidos == 1 else "estaban"])
	if not r.sin_clasificar.is_empty():
		frases.append("Sin clasificar (en «Soltar aquí/Sin clasificar»): %s." % ", ".join(r.sin_clasificar))
	if not r.errores.is_empty():
		frases.append("No se pudo mover: %s." % ", ".join(r.errores))
	if not frases.is_empty():
		mostrar_estado("  ".join(frases), not r.sin_clasificar.is_empty() or not r.errores.is_empty())


## Archivos arrastrados a la ventana: se copian a la bandeja y se ordenan al momento.
func _al_soltar_archivos(rutas: PackedStringArray) -> void:
	var bandeja := str(Config.obtener(["rutas", "bandeja"], ""))
	if bandeja == "" or not DirAccess.dir_exists_absolute(bandeja):
		mostrar_estado("Para soltar juegos aquí, crea primero la biblioteca en Ajustes.", true)
		return
	mostrar_estado("Copiando %d %s…" % [rutas.size(), "archivo" if rutas.size() == 1 else "archivos"])
	var tarea := WorkerThreadPool.add_task(func(): Organizador.copiar_a_bandeja(rutas, bandeja))
	while not WorkerThreadPool.is_task_completed(tarea):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(tarea)
	while _tarea_bandeja >= 0:
		await get_tree().process_frame
	revisar_bandeja(0)


## Aviso flotante sobre el dock; se desvanece solo. Texto vacío = ocultar.
func mostrar_estado(texto: String, es_error := false) -> void:
	if es_error and sonidos:
		sonidos.tocar("error")
	if _tween_aviso:
		_tween_aviso.kill()
	if texto == "":
		aviso.modulate.a = 0.0
		return
	aviso_texto.text = texto
	aviso.add_theme_stylebox_override("panel", Tema.pildora(Tema.ERROR if es_error else Tema.oscuro_neutro(), 22, 10))
	aviso.reset_size()
	aviso.position = Vector2((size.x - aviso.size.x) / 2, 92)
	aviso.modulate.a = 1.0
	_tween_aviso = create_tween()
	_tween_aviso.tween_interval(DURACION_AVISO * (2.0 if es_error else 1.0))
	_tween_aviso.tween_property(aviso, "modulate:a", 0.0, 0.4)


## «Mi música»: título de la canción que empieza, unos segundos y se va (no tapa nada importante).
func _mostrar_cancion(titulo_cancion: String) -> void:
	if _jugando() or titulo_cancion == "":
		return
	_cartel_texto.text = titulo_cancion
	_cartel_texto.custom_minimum_size.x = 0
	cartel_cancion.reset_size()
	if cartel_cancion.size.x > 420:
		_cartel_texto.custom_minimum_size.x = 380
		_cartel_texto.clip_text = true
		cartel_cancion.size.x = 0
		cartel_cancion.reset_size()
	cartel_cancion.position = Vector2(size.x - cartel_cancion.size.x - 28, 84)
	if _tween_cartel:
		_tween_cartel.kill()
	_tween_cartel = create_tween()
	_tween_cartel.tween_property(cartel_cancion, "modulate:a", 1.0, 0.4)
	_tween_cartel.tween_interval(5.0)
	_tween_cartel.tween_property(cartel_cancion, "modulate:a", 0.0, 0.8)


## Último aviso mostrado (para pruebas).
var estado_texto: String:
	get:
		return aviso_texto.text


# ---------- Entrada ----------

## Pantalla completa (por defecto) o ventana, según Ajustes. Se usa la pantalla completa exclusiva:
## la normal deja en Windows una línea de 1 px que parpadea en el borde.
func aplicar_pantalla() -> void:
	if str(Config.obtener(["interfaz", "pantalla"], "completa")) == "ventana" and not ModoTele.activo():
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(Vector2i(1280, 800))
			var pantalla := DisplayServer.screen_get_usable_rect()
			DisplayServer.window_set_position(pantalla.position + (pantalla.size - Vector2i(1280, 800)) / 2)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)


## F11 / Alt+Intro: alterna pantalla completa y ventana, y lo recuerda.
## Ratón (antes que la interfaz, para que funcione sobre cualquier tarjeta o lista):
## rueda = arriba/abajo (izquierda/derecha en carruseles) y clic derecho = B.
## Gatillos (LT/RT) y sticks como acción: Godot da «pulsado» en cada lectura por encima del umbral,
## así que un apretón contaba dos o tres veces. Solo vale el momento en que se cruza el umbral.
var _ejes_pulsados := {}


func _eje_repetido(event: InputEvent) -> bool:
	if not event is InputEventJoypadMotion:
		return false
	var m := event as InputEventJoypadMotion
	if m.axis != JOY_AXIS_TRIGGER_LEFT and m.axis != JOY_AXIS_TRIGGER_RIGHT:
		return false
	var clave := "%d:%d" % [m.device, m.axis]
	var dentro := absf(m.axis_value) >= 0.5
	var antes := bool(_ejes_pulsados.get(clave, false))
	if dentro and not antes:
		_ejes_pulsados[clave] = true
		return false
	if not dentro and antes and absf(m.axis_value) < 0.3:   # un poco de margen para soltar
		_ejes_pulsados[clave] = false
	return true


func _input(event: InputEvent) -> void:
	if _eje_repetido(event) and not _jugando():
		get_viewport().set_input_as_handled()
		return
	# Home con una película o una app de Media abierta: se cierra y se vuelve a Plaii.
	if medio_activo and pid_activo > 0 and event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_GUIDE:
		OS.kill(pid_activo)
		return
	# Home (Guía del mando o tecla Inicio) fuera del juego: menú de encendido, como en una consola.
	if not _jugando() and ((event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_GUIDE)
			or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_HOME)):
		get_viewport().set_input_as_handled()
		if not modales.is_empty() and modales[-1] is MenuEncendido:
			modales[-1].cerrar()
		elif not modales.any(func(m): return m.has_method("ocupado") and m.ocupado()):
			abrir_modal(MenuEncendido.new(self))
		return
	if (event is InputEventJoypadButton and event.pressed) or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.6):
		usando_mando = true
		if ModoTele.activo() and Input.mouse_mode != Input.MOUSE_MODE_HIDDEN and not _jugando():
			Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	elif ((event is InputEventKey or event is InputEventMouseButton) and event.is_pressed()) \
			or (event is InputEventMouseMotion and event.relative.length() > 4):
		usando_mando = false
		if Input.mouse_mode == Input.MOUSE_MODE_HIDDEN:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# El tipo de mando en uso decide cómo se rotulan los botones (A, ✕, B…).
	if event is InputEventJoypadButton and event.pressed and Mandos.notar_uso(event.device):
		actualizar_ayuda()
		barra.marcar(DOCK.find(MADRE.get(actual, actual)))
	if event is InputEventMouseButton and event.pressed and not _jugando() and actual >= 0:
		var destino = _destino()
		var ocupada: bool = destino.has_method("ocupado") and destino.ocupado()
		if not ocupada and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			destino.rueda(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
			get_viewport().set_input_as_handled()
			return
		if not ocupada and event.button_index == MOUSE_BUTTON_RIGHT:
			get_viewport().set_input_as_handled()
			PistaBoton._pulsar("ui_cancel")
			return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F11 or (event.keycode == KEY_ENTER and event.alt_pressed):
			var ahora := str(Config.obtener(["interfaz", "pantalla"], "completa"))
			Config.poner(["interfaz", "pantalla"], "ventana" if ahora == "completa" else "completa")
			Config.guardar()
			aplicar_pantalla()
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _jugando() or actual < 0:
		return
	if sonidos and not _destino().ocupado():
		if event.is_action_pressed("ui_accept"):
			sonidos.tocar("aceptar")
		elif event.is_action_pressed("ui_cancel"):
			sonidos.tocar("atras")
	if not modales.is_empty():
		modales[-1].entrada(event)
		get_viewport().set_input_as_handled()
		return
	if ficha.visible:
		ficha.entrada(event)
		return
	var s: Seccion = secciones[actual]
	if s.ocupado():
		return
	if (event.is_action_pressed("seccion_anterior") or event.is_action_pressed("seccion_siguiente")) \
			and s.has_method("usa_lb_rb") and s.usa_lb_rb():
		s.entrada(event)   # p. ej. en Ajustes, LB/RB pasan de apartado
	elif event.is_action_pressed("seccion_anterior"):
		ir_paso(-1)
	elif event.is_action_pressed("seccion_siguiente"):
		ir_paso(1)
	elif s.entrada(event):
		pass
	elif event.is_action_pressed("ui_cancel"):
		if MADRE.has(actual):
			ir_a(MADRE[actual])
		elif actual != INICIO:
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
	var destino = _destino()
	if d != dir_repeticion:
		dir_repeticion = d
		if d != Vector2i.ZERO:
			destino.mover(d)
			sonidos.tocar("mover")
			tiempo_repeticion = RETARDO_REPETICION
	elif d != Vector2i.ZERO:
		tiempo_repeticion -= delta
		if tiempo_repeticion <= 0.0:
			destino.mover(d)
			sonidos.tocar("mover")
			tiempo_repeticion = INTERVALO_REPETICION


var _estaba_jugando := false


func _process(delta: float) -> void:
	var jugando := _jugando()
	if jugando != _estaba_jugando:
		# Al jugar se para todo lo de fondo: descargas, lector de discos, USB y vigilancia de carpetas.
		_estaba_jugando = jugando
		medios.en_pausa = jugando
		# Ahorro: en los menús solo se redibuja cuando algo cambia (modo de bajo consumo); con un
		# núcleo integrado, a pleno ritmo; con un emulador externo delante, Plaii casi parado.
		OS.low_processor_usage_mode = integrado == null
		Engine.max_fps = 15 if jugando and integrado == null else 0
		if lector:
			lector.activo = not jugando
		if vigia:
			vigia.activo = not jugando
	if jugando:
		if pid_activo > 0 and not OS.is_process_running(pid_activo):
			_partida_terminada()
		return
	if actual >= 0 and not _destino().ocupado():
		_navegar(delta)
	else:
		dir_repeticion = Vector2i.ZERO


# ---------- Perfiles ----------

func _pintar_avatar() -> void:
	# Foto del perfil (o su inicial) en un círculo con sombra.
	avatar.add_theme_stylebox_override("panel", Tema.caja(Color(0, 0, 0, 0), 26, 6))
	for c in avatar.get_children():
		if c != avatar_letra:
			c.queue_free()
	avatar_letra.visible = false
	var c := Perfiles.circulo(Perfiles.actual, 52, 3)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	avatar.add_child(c)


## Buscar en toda la biblioteca (Y en Inicio y al elegir consola).
func abrir_busqueda() -> void:
	if modales.any(func(m): return m is VentanaBusqueda) or _jugando():
		return
	abrir_modal(VentanaBusqueda.new(self))


## El avatar elegido con el mando (▲ desde Inicio): aro de color y algo más grande.
func marcar_avatar(si: bool) -> void:
	avatar.pivot_offset = avatar.size / 2
	var t := avatar.create_tween()
	t.tween_property(avatar, "scale", Vector2.ONE * (1.2 if si else 1.0), 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var s := Tema.caja(Color(0, 0, 0, 0), 30, 6)
	if si:
		s.border_color = Tema.ACENTO
		s.set_border_width_all(4)
		s.expand_margin_left = 5
		s.expand_margin_right = 5
		s.expand_margin_top = 5
		s.expand_margin_bottom = 5
	avatar.add_theme_stylebox_override("panel", s)


func abrir_perfiles() -> void:
	if modales.any(func(m): return m is SelectorPerfil or m is VentanaPerfil) or _jugando():
		return
	abrir_modal(VentanaPerfil.new(self))


## Tras cambiar de perfil (o editar el actual): todo lo que depende de él se vuelve a leer.
func _tema_del_perfil() -> bool:
	var antes := [Tema.paleta, Tema.ACENTO]
	Tema.aplicar(str(Perfiles.obtener(["tema", "paleta"], "claro")), str(Perfiles.obtener(["tema", "acento"], "violeta")))
	return antes != [Tema.paleta, Tema.ACENTO]


## Ajustes → tema musical: se funde al elegido al momento.
func musica_cambiada() -> void:
	sonidos.actualizar_musica(_jugando())


## Ajustes → clave de RetroAchievements (web) o Social del perfil: se vuelve a pedir al entrar.
func social_cambiado() -> void:
	amigos.fecha = 0.0
	amigos.cambiado.emit()


## Ajustes → cuenta o clave de Steam: se olvida lo descargado y se vuelve a pedir al abrir Trofeos.
func steam_cambiado() -> void:
	amigos.fecha = 0.0
	Perfiles.poner(["steam", "id64"], "")
	steam.datos = {}
	steam.cambiado.emit()


## Ajustes → Tema: aplica los colores del perfil y vuelve a montar la interfaz.
func aplicar_tema() -> void:
	if not _tema_del_perfil():
		return
	if get_tree().current_scene == self:
		_volver_a = actual
		get_tree().reload_current_scene.call_deferred()
	else:
		queue_redraw()
		for c in find_children("*", "Fondo", true, false):
			c.queue_redraw()


func perfil_cambiado() -> void:
	_cuenta_huella = ""
	await sincronizar_nube(false)
	if ClavesViajeras.sincronizar():
		configuracion_cambiada()
	await traer_cuenta()
	if _tema_del_perfil():
		if get_tree().current_scene == self:
			_volver_a = actual
			get_tree().reload_current_scene.call_deferred()
			return
	_pintar_avatar()
	logros.cambiar_perfil()
	steam.cambiar_perfil()
	amigos.cambiar_perfil()
	sonidos.actualizar_musica(_jugando())
	secciones[JUEGOS].recargar()
	secciones[GALERIA].recargar()
	if actual == INICIO:
		secciones[INICIO].refrescar()
	favoritos_cambiados.emit()


## Sube a la cuenta de Plaii lo ligero del perfil (nombre, foto, favoritos, dónde está la nube) si
## cambió desde la última vez.
var _cuenta_huella := ""


## Trae de la cuenta de Plaii lo que se cambió en otro equipo (Inicio, favoritos, tema…).
func traer_cuenta() -> void:
	if not CuentaPlaii.conectada():
		return
	var tenia_nube := Nube.proveedor() != ""
	if await cuenta.traer():
		Perfiles.recargar_actual()
		if ClavesViajeras.sincronizar():
			medios.olvidar_sin_caratula()
		if not tenia_nube and Nube.proveedor() != "":
			sincronizar_nube()   # el permiso de la nube llegó con la cuenta: bajan las partidas
		favoritos_cambiados.emit()
		if secciones.size() > INICIO and actual == INICIO:
			secciones[INICIO].al_mostrar()


func subir_cuenta() -> void:
	if not CuentaPlaii.conectada():
		return
	var d := CuentaPlaii.datos_locales()
	d.erase("fecha")
	for b in CuentaPlaii.BLOQUES:
		d["_" + b] = JSON.stringify(CuentaPlaii.bloque_local(b)).sha256_text()
	var foto := Perfiles.ruta_foto(Perfiles.actual)
	var h := (JSON.stringify(d) + str(FileAccess.get_modified_time(foto) if FileAccess.file_exists(foto) else 0)).sha256_text()
	if h == _cuenta_huella:
		return
	if await cuenta.subir() == "":
		_cuenta_huella = h


## Sincroniza el perfil con su nube y, si ha bajado algo, vuelve a leer sus datos.
func sincronizar_nube(recargar := true) -> void:
	if Nube.proveedor() == "" or nube.ocupada:
		return
	var r: Dictionary = await nube.sincronizar()
	if r.get("bajados", 0) > 0:
		Perfiles.recargar_actual()
		if ClavesViajeras.sincronizar():
			medios.olvidar_sin_caratula()
			configuracion_cambiada()
		if recargar:
			_pintar_avatar()
			logros.cambiar_perfil()
			secciones[JUEGOS].recargar()
			if actual == INICIO:
				secciones[INICIO].refrescar()
			favoritos_cambiados.emit()


## Lo que recibe la entrada ahora: la ventana de encima, la ficha o la sección.
func _destino() -> Node:
	if not modales.is_empty():
		return modales[-1]
	if ficha != null and ficha.visible:
		return ficha
	return secciones[actual]


func abrir_modal(m: Control) -> void:
	# Siempre por encima de las ventanas que ya hay abiertas (p. ej. el selector de archivos sobre BIOS).
	var tope := 0
	for x in modales:
		if is_instance_valid(x):
			tope = maxi(tope, x.z_index)
	if m.z_index <= tope:
		m.z_index = tope + 1
	add_child(m)
	modales.append(m)
	actualizar_ayuda()


## Teclado en pantalla (para escribir con el mando). Devuelve el teclado para conectar aceptado / cancelado.
func escribir(titulo_t: String, inicial := "", secreto := false) -> TecladoPantalla:
	var t := TecladoPantalla.new(self, titulo_t, inicial, secreto)
	abrir_modal(t)
	return t


## ¿Hay una ventana encima de `m`? (sus _input no deben robar botones al teclado en pantalla)
func tapado(m: Control) -> bool:
	return not modales.is_empty() and modales[-1] != m


func cerrar_modal(m: Control) -> void:
	modales.erase(m)
	actualizar_ayuda()


## «Música» (Media → Música, tarjeta de Inicio, mini reproductor de arriba).
func abrir_musica() -> void:
	for m in modales:
		if m is VentanaMusica:
			return
	abrir_modal(VentanaMusica.new(self))


func _pintar_mini_musica() -> void:
	if mini_musica == null:
		return
	mini_musica.visible = sonidos.reproduciendo()
	if not mini_musica.visible:
		return
	var info: Dictionary = sonidos.cola_info
	_mini_texto.text = "%s · %d/%d %s" % [str(info.get("nombre", "Música")), sonidos.cola_i + 1, sonidos.cola.size(), "▶" if sonidos.pausado else "⏸"]
	var por := str(info.get("portada", ""))
	if por != _mini_portada_ruta:
		_mini_portada_ruta = por
		_mini_portada.texture = null
		if por != "":
			var im := Image.load_from_file(por)
			if im and not im.is_empty():
				im.resize(76, 76, Image.INTERPOLATE_BILINEAR)
				_mini_portada.texture = ImageTexture.create_from_image(im)


## Abre el selector de carpetas (o de archivos) y llama a `al_elegir(ruta)` si se elige algo.
func elegir_carpeta(titulo_sel: String, inicial: String, al_elegir: Callable, modo := "carpeta",
		extensiones: PackedStringArray = []) -> SelectorCarpetas:
	var s := SelectorCarpetas.new(self, titulo_sel, inicial, modo, extensiones)
	s.elegido.connect(al_elegir)
	abrir_modal(s)
	return s


# ---------- Lanzar y medir partida ----------

func _jugando() -> bool:
	return pid_activo > 0 or integrado != null


## `seguir`: en el integrado, true carga el estado automático (donde se dejó la última vez) y un
## texto carga esa ranura ("1"…"4", "auto").
func jugar(sistema_id: String, juego: Dictionary, seguir: Variant = false) -> void:
	if _jugando():
		return
	if not Infantil.puede_jugar(sistema_id, juego):
		mostrar_estado(Infantil.motivo_bloqueo(), true)
		return
	Pendientes.quitar(sistema_id, str(juego.get("ruta", "")))
	if clip_juego:
		clip_juego.callar()
	if Integrado.puede(sistema_id):
		_jugar_integrado(sistema_id, juego, seguir)
		return
	_jugar_externo(sistema_id, juego)


func _jugar_externo(sistema_id: String, juego: Dictionary, motivo := "") -> void:
	if sistema_id == "steam":
		var rs := SteamLocal.lanzar(juego)
		var instalar: bool = juego.get("instalado", true) == false
		mostrar_estado(("Steam va a instalar %s; cuando acabe, juega desde aquí." if instalar else "Abriendo %s en Steam…") % juego.nombre if rs.ok else rs.error, not rs.ok)
		if rs.ok:
			Actividad.registrar(sistema_id, juego, 0)   # aparece en «Seguir jugando»; el tiempo lo cuenta Steam
		return
	if sistema_id == "epic":
		var re := TiendasPC.lanzar(sistema_id, juego)
		mostrar_estado("Abriendo %s en Epic…" % juego.nombre if re.ok else re.error, not re.ok)
		if re.ok:
			Actividad.registrar(sistema_id, juego, 0)
		return
	var r: Dictionary
	if str(Config.sistemas.get(sistema_id, {}).get("especial", "")) == "coleccion":
		# Consola sin emulador: solo colección, salvo que su .plaii apunte a la versión de PC.
		if str(WindowsClasico.leer(juego.ruta).get("exe", "")) == "":
			mostrar_estado("%s no se puede emular: está en tu colección. Para abrir su versión de PC, pon {\"exe\": \"ruta del .exe\"} en %s." % [Config.sistemas[sistema_id].nombre, juego.ruta.get_file()], true)
			return
	match sistema_id if str(Config.sistemas.get(sistema_id, {}).get("especial", "")) != "coleccion" else "windows":
		"windows":
			r = WindowsClasico.lanzar(juego)
		"gog":
			r = TiendasPC.lanzar(sistema_id, juego)
		_:
			r = Lanzador.lanzar(sistema_id, juego.merged({"ruta_local": SinConexion.ruta_para_jugar(sistema_id, juego)}))
	if not r.ok:
		if Nucleos3D.lista().has(sistema_id) and not Nucleos3D.instalado(sistema_id) and not Nucleos3D.modo_externo(sistema_id):
			mostrar_estado("%s: descarga su núcleo en Ajustes → «Núcleos 3D» o instala su emulador." % Config.sistemas[sistema_id].nombre, true)
		else:
			mostrar_estado(r.error, true)
		return
	pid_activo = r.pid
	sonidos.actualizar_musica(true)
	# Juegos de PC antiguos sin mando: el mando hace de teclado y ratón (esquema «PC» de Mandos).
	if (sistema_id in ["windows", "gog"] or str(Config.sistemas.get(sistema_id, {}).get("especial", "")) == "coleccion") and MandoPC.usar_en(sistema_id, juego):
		mando_pc.empezar()
	juego_activo = juego
	sistema_activo = sistema_id
	inicio_partida = Time.get_ticks_msec()
	discord.jugando(sistema_id, juego)
	if r.error != "":
		mostrar_estado(r.error, true)   # aviso (p. ej. falta dgVoodoo2): el juego se abre igual
	else:
		mostrar_estado(("%s Se abre %s." % [motivo, r.etiqueta]) if motivo != "" else "Jugando a %s con %s…" % [juego.nombre, r.etiqueta])


func _jugar_integrado(sistema_id: String, juego: Dictionary, seguir: Variant = false) -> void:
	var j := JuegoIntegrado.new()
	add_child(j)
	VigiaFallos.empezar(sistema_id, juego, Integrado.nombre_nucleo(sistema_id))
	var error := j.iniciar(sistema_id, juego)
	if error != "":
		VigiaFallos.terminar()
		j.queue_free()
		# Si el núcleo no arranca (p. ej. los experimentales) y hay emulador instalado, se usa ese.
		if not Lanzador.elegir_comando(sistema_id).is_empty() and Nucleos3D.lista().has(sistema_id):
			_jugar_externo(sistema_id, juego, "El núcleo integrado no arrancó (%s)." % error)
			return
		mostrar_estado(error, true)
		return
	if seguir is String and seguir != "":
		if j.cargar_estado(seguir):
			j._avisar("Estado cargado (%s)" % ("automático" if seguir == "auto" else "ranura " + seguir))
	elif seguir is bool and seguir and j.cargar_estado("auto"):
		j._avisar("Sigues donde lo dejaste")
	integrado = j
	_congelar_interfaz(j)
	sonidos.actualizar_musica(true)
	if logros.conectado:
		j.logros = logros
		logros.empezar_juego(j.nucleo, sistema_id, j.ruta_rom, juego)
	juego_activo = juego
	sistema_activo = sistema_id
	inicio_partida = Time.get_ticks_msec()
	discord.jugando(sistema_id, juego)
	get_tree().create_timer(VigiaFallos.ESTABLE_S).timeout.connect(func():
		if integrado == j:
			VigiaFallos.estable())
	j.terminado.connect(func(_e):
		VigiaFallos.terminar()
		integrado = null
		_descongelar_interfaz()
		_partida_terminada())


## La vez anterior Plaii se cerró al poco de abrir un juego con su núcleo integrado: se avisa y esa
## consola queda con su emulador instalado (se deshace en Ajustes).
func _revisar_fallo_anterior() -> void:
	var d := VigiaFallos.revisar()
	if d.is_empty():
		return
	var consola := str(Config.sistemas.get(str(d.sistema), {}).get("nombre", d.sistema))
	var texto := "La última vez Plaii se cerró al abrir «%s» (%s) dentro de Plaii. Desde ahora %s se abre con su emulador instalado; se puede volver a lo integrado en Ajustes." % [d.juego, consola, consola]
	if str(d.get("registro", "")) != "":
		texto += "\n\nRegistro de ese cierre (para mandarlo): " + str(d.registro)
	print("[plaii] " + texto)
	abrir_modal(VentanaAviso.new(self, "Plaii se cerró al abrir un juego", texto, [["Entendido", func(): pass]]))


## Con un núcleo integrado en marcha, la interfaz de debajo (fondo animado, secciones, dock, reloj…)
## se oculta y se para: aunque el juego la tape, Godot seguía procesándola y dibujándola en cada
## vuelta (en el PC de Antonio, ~30 ms por frame: el juego a 60 y la ventana a 30).
var _congelados: Array = []


func _congelar_interfaz(excepto: Node) -> void:
	_descongelar_interfaz()
	for c in get_children():
		if c == excepto or not (c is CanvasItem) or c == aviso:
			continue
		_congelados.append([c, c.visible, c.process_mode])
		c.visible = false
		c.process_mode = Node.PROCESS_MODE_DISABLED


func _descongelar_interfaz() -> void:
	for e in _congelados:
		if not is_instance_valid(e[0]):
			continue
		var c: CanvasItem = e[0]
		c.visible = e[1]
		c.process_mode = e[2]
	_congelados.clear()


# ---------- Media: discos, reproductor y apps ----------

func _disco_cambiado(disco: Dictionary) -> void:
	if not disco.is_empty():
		mostrar_estado("Disco: %s (%s)" % [disco.etiqueta, LectorDiscos.nombre_tipo(disco.tipo)])
		sonidos.tocar("aceptar")
	if actual == INICIO:
		secciones[INICIO].refrescar()
		if not disco.is_empty():
			secciones[INICIO].elegir_disco()
	if actual == MEDIA:
		secciones[MEDIA].refrescar()
	if LectorDiscos.es_juego(disco) and str(disco.get("serie", "")) != "":
		_identificar_disco(disco)


## Qué juego es el disco metido: nombre por su número de serie (base de libretro) y su caja.
func _identificar_disco(disco: Dictionary) -> void:
	var sistema := str(disco.tipo)
	var nombre: String = await medios.nombre_por_serie(sistema, str(disco.serie))
	if nombre == "" or lector.disco.get("serie", "") != disco.get("serie", ""):
		return
	lector.disco["nombre_juego"] = nombre.get_slice(" (", 0)
	var j := {"nombre": lector.disco.nombre_juego, "archivo": nombre + ".iso", "ruta": "disco:" + str(disco.serie)}
	var clave := Medios.clave_de(sistema, j, "cover")
	var listo := func(tex: Texture2D):
		lector.disco["caratula"] = tex
		if actual == INICIO and not _jugando():
			secciones[INICIO].refrescar()
	var tex: Texture2D = medios.textura(clave)
	if tex:
		listo.call(tex)
	else:
		medios.caratula_lista.connect(func(c, t): if c == clave and lector.disco.get("serie", "") == disco.get("serie", ""): listo.call(t))
		medios.pedir(sistema, j, "cover")
	if actual == INICIO and not _jugando():
		secciones[INICIO].refrescar()
	mostrar_estado("Disco: %s" % lector.disco.nombre_juego)


## A sobre el disco (en Inicio o en Media): jugar, ver o escuchar.
func abrir_disco(disco: Dictionary) -> void:
	if _jugando() or disco.is_empty():
		return
	match str(disco.tipo):
		"dvd", "bluray", "cd_audio":
			_lanzar_medio(Reproductor.abrir(disco.tipo, disco.unidad), str(disco.etiqueta),
				"Escuchando un CD" if disco.tipo == "cd_audio" else "Viendo una película")
		"ps2":
			var iso := CopiaDisco.destino(disco)
			if FileAccess.file_exists(iso):
				jugar("ps2", {"nombre": disco.etiqueta, "ruta": iso, "archivo": iso.get_file()})
			else:
				copiar_disco(disco)
		"ps1":
			var emu := Lanzador.emulador("duckstation")
			if emu.is_empty():
				mostrar_estado("Para jugar a PlayStation desde el disco hace falta DuckStation instalado. También puedes copiar el disco a bin/cue y ponerlo en la biblioteca.", true)
				return
			var dispositivo := str(disco.unidad) if str(disco.unidad).begins_with("/") else "\\\\.\\" + str(disco.unidad).trim_suffix("\\")
			var pid := OS.create_process(str(emu.ejecutable), Array(emu.get("args_previos", [])) + ["-fullscreen", "--", dispositivo])
			if pid <= 0:
				mostrar_estado("No se pudo abrir DuckStation.", true)
				return
			pid_activo = pid
			sonidos.actualizar_musica(true)
			juego_activo = {"nombre": disco.etiqueta}
			sistema_activo = ""
			inicio_partida = Time.get_ticks_msec()
			discord.jugando("ps1", juego_activo)
			mostrar_estado("Jugando a %s desde el disco con DuckStation…" % disco.etiqueta)
		_:
			_lanzar_medio(Reproductor.abrir(str(disco.montaje)), str(disco.etiqueta), "Viendo un disco")


## Juego de PS2: se copia una vez a la biblioteca (.iso) y se juega desde ahí.
func copiar_disco(disco: Dictionary) -> void:
	if _copia_disco:
		_copia_disco.cancelar()
		return
	_copia_disco = CopiaDisco.new()
	var ultimo := [-1]
	_copia_disco.progreso.connect(func(p):
		var pct := int(p * 100)
		if pct / 10 != ultimo[0]:
			ultimo[0] = pct / 10
			mostrar_estado("Copiando %s a la biblioteca: %d %%" % [disco.etiqueta, pct]))
	_copia_disco.terminado.connect(func(ok, ruta, error):
		_copia_disco = null
		if not ok:
			mostrar_estado("No se copió el disco: %s" % error, true)
			return
		mostrar_estado("%s ya está en la biblioteca." % disco.etiqueta)
		jugar("ps2", {"nombre": disco.etiqueta, "ruta": ruta, "archivo": ruta.get_file()}))
	mostrar_estado("Copiando %s a la biblioteca (una vez; luego se juega sin el disco)…" % disco.etiqueta)
	_copia_disco.copiar(disco)


func abrir_app_media(a: Dictionary) -> void:
	if _jugando():
		return
	var r := AppsMedia.abrir_app(a)
	_lanzar_medio(r, str(a.nombre), "En " + str(a.nombre))
	if r.ok:
		_mando_en_medio("escape" if r.get("tele", false) else "atras", str(a.nombre), not r.get("tele", false))


func _lanzar_medio(r: Dictionary, titulo: String, que: String) -> void:
	if not r.ok:
		mostrar_estado(r.error, true)
		return
	pid_activo = r.pid
	medio_activo = true
	sonidos.actualizar_musica(true)
	juego_activo = {"nombre": titulo}
	sistema_activo = ""
	inicio_partida = Time.get_ticks_msec()
	discord.jugando("", {"nombre": titulo}, que)
	mostrar_estado("%s · Home (Guía) cierra y vuelve a Plaii." % titulo)
	# VLC no entiende el mando: se le pasa como teclado (mpv ya lo maneja él solo).
	if r.get("etiqueta", "") == "VLC":
		_mando_en_medio("escape", titulo, false)


## El mando pasa a mover el teclado y el ratón del sistema mientras dure la app o la película.
func _mando_en_medio(atras: String, titulo: String, a_es_clic := true) -> void:
	if mando_teclado.empezar(atras, a_es_clic):
		if a_es_clic:
			mostrar_estado("%s · stick izquierdo mueve el puntero y A hace clic · B atrás · X pausa · Y pantalla completa · Home o View+Start vuelve a Plaii." % titulo)
		else:
			mostrar_estado("%s · cruceta y A para moverte, B atrás · Home o View+Start vuelve a Plaii." % titulo)


## Aviso al conectar o desconectar un mando (con su número de jugador si hay multijugador).
func _mando_conectado(d: int, conectado: bool) -> void:
	if conectado:
		var j := Jugadores.jugador_de(d)
		mostrar_estado("Mando conectado: %s%s" % [Jugadores.nombre_mando(d), (" · jugador %d" % (j + 1)) if Jugadores.multijugador() else ""])
		Input.start_joy_vibration(d, 0.4, 0.4, 0.2)
	else:
		mostrar_estado("Mando desconectado.")


## Ajustes → Pantalla → leyenda de botones.
func modo_tele_cambiado() -> void:
	var e := ModoTele.aplicar()
	aplicar_pantalla()
	mostrar_estado(e if e != "" else ("Modo tele: Plaii arrancará con el equipo, a pantalla completa." if ModoTele.activo() else "Modo tele desactivado."), e != "")


func pistas_cambiadas() -> void:
	actualizar_ayuda()
	barra.marcar(DOCK.find(MADRE.get(actual, actual)))


## Ajustes → Pantalla → medallas: se rehacen las tarjetas de Inicio y Juegos.
## Ajustes → «Estilo de los iconos de juego».
func iconos_cambiados() -> void:
	medios.olvidar_iconos()
	medallas_cambiadas()


## Ajustes → Pantalla: arte del repositorio sí/no.
func arte_remoto_cambiado() -> void:
	iconos_cambiados()
	if ArteRemoto.activo():
		arte_remoto.actualizar()


func medallas_cambiadas() -> void:
	Emblemas.olvidar()
	secciones[INICIO].refrescar()
	if secciones[JUEGOS].cargado:
		secciones[JUEGOS]._refiltrar()


## Ajustes → Pantalla: doble pantalla o su posición.
func pantallas_cambiadas() -> void:
	if segunda:
		segunda.actualizar()


## Al suspender (cerrar la tapa, apagar la pantalla, salir al menú del móvil): estado automático
## y pausa. Al volver, el menú de pausa ofrece seguir.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and integrado and integrado.nucleo and not integrado.saliendo:
		integrado.guardar_estado("auto")
		integrado.nucleo.guardar_sram()
		integrado.pausar()


## Streaming (Moonlight / Chiaki-ng): se lanza como un juego, pero no cuenta en la actividad.
func jugar_streaming(id: String) -> void:
	if _jugando():
		return
	var r := Streaming.lanzar(id)
	if not r.ok:
		mostrar_estado(r.error, true)
		return
	pid_activo = r.pid
	sonidos.actualizar_musica(true)
	juego_activo = {"nombre": Streaming.nombre(id)}
	sistema_activo = ""
	inicio_partida = Time.get_ticks_msec()
	mostrar_estado("Conectando con %s…" % Streaming.nombre(id))


func _partida_terminada() -> void:
	var segundos := int((Time.get_ticks_msec() - inicio_partida) / 1000.0)
	if sistema_activo != "":
		Actividad.registrar(sistema_activo, juego_activo, segundos)
	Infantil.sumar(segundos)
	mostrar_estado("%s: %s." % [juego_activo.nombre, Actividad.duracion(segundos)])
	pid_activo = -1
	juego_activo = {}
	medio_activo = false
	mando_teclado.parar()
	mando_pc.parar()
	discord.limpiar()
	dir_repeticion = Vector2i.ZERO
	DisplayServer.window_move_to_foreground()
	sonidos.actualizar_musica(_jugando())
	sincronizar_nube.call_deferred(false)
	if actual == INICIO:
		secciones[INICIO].refrescar()


# ---------- Salir ----------

func _pedir_salida() -> void:
	if Time.get_ticks_msec() < aviso_salir_hasta:
		get_tree().quit()
	else:
		aviso_salir_hasta = Time.get_ticks_msec() + 2000
		mostrar_estado("Pulsa B otra vez para salir.")
