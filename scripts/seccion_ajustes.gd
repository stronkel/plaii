class_name SeccionAjustes
extends Seccion
## Ajustes: carpetas, claves de API, región y emuladores de este dispositivo.
## Todo se guarda al momento en dispositivo.json (nunca en el repo).
## A: editar / ejecutar · X: pegar del portapapeles · Y: borrar · izq/der: cambiar opción

const ANCHO_ETIQUETA := 380
const REGIONES := ["", "Europe", "USA", "Japan"]
const COLOR_OK := Tema.OK
const COLOR_MAL := Tema.ERROR

var filas: Array = []   # [{def, panel, valor: LineEdit, estado: Label}]
var seleccion := 0
var editando := false
var _texto_previo := ""

var _scroll: ScrollContainer
var _lista: VBoxContainer
var _tween: Tween
var _ruta_guardado: Label
var apartado := ""       # "" = lista de apartados; si no, el apartado abierto

## Apartados de Ajustes: [id, nombre, icono, descripción].
const APARTADOS := [
	["biblioteca", "Biblioteca", "juegos", "Carpetas, «Soltar aquí», Windows clásico, carátulas y sagas"],
	["perfil", "Perfil y nube", "usuario", "Perfiles, nube, asistente de primer arranque"],
	["cuentas", "Cuentas", "trofeo", "RetroAchievements, Steam, Discord y Jellyfin"],
	["pantalla", "Pantalla y tema", "galeria", "Tema, colores, fondo, vistas, intro"],
	["sonido", "Música y sonidos", "play", "Paquete de música, Mi música, volumen"],
	["juego", "Juego y núcleos", "mando", "Mandos, núcleos descargables, imagen, rebobinar"],
	["opciones_emu", "Opciones de los emuladores", "sis_mando_moderno", "Vídeo, sonido, controles y rendimiento de cada emulador, con su explicación"],
	["emuladores", "Emuladores y streaming", "disco", "Emuladores instalados, Moonlight, Chiaki"],
	["diagnostico", "Diagnóstico", "ajustes", "Versión, gráficos, núcleos y BIOS; guardar informe"],
]


## Apartado de cada fila (por su ruta o su acción).
static func _grupo(def: Dictionary) -> String:
	var accion: String = def.get("accion", "")
	var ruta: Array = def.get("ruta", [])
	var r0: String = ruta[0] if ruta.size() > 0 else ""
	var r1: String = ruta[1] if ruta.size() > 1 else ""
	if accion in ["crear_biblioteca", "buscar_biblioteca", "abrir_bandeja", "anadir_windows", "importar"] or r0 == "region_preferida" or r1 in ["biblioteca", "roms", "media", "sagas", "no_instalados", "caratulas_libretro", "traducir_nombres"]:
		return "biblioteca"
	if accion in ["perfiles", "asistente", "nube"] or r0 in ["social", "discord"]:
		return "perfil"
	if r0 == "claves" or r0 == "steam" or accion in ["ra", "media_restaurar"] or r1 in ["ra_hardcore", "jellyfin"]:
		return "cuentas"
	if r0 == "tema" or r1 in ["pantalla", "fondo", "fondo_movimiento", "vista_juegos", "intro", "doble_pantalla", "segunda_pantalla", "pantallas_ds", "tactil_pantalla", "pistas", "medallas", "marcos", "arte_iidb", "arte_remoto", "modo_tele", "estilo_iconos"]:
		return "pantalla"
	if r0 == "sonido" or accion.begins_with("mi_musica") or r1 in ["sonidos", "sonido_juego", "musica", "musica_aleatoria", "volumen"]:
		return "sonido"
	if r0 in ["emuladores", "streaming"]:
		return "emuladores"
	return "juego"


## Columna lateral: Mandos (va a su sección) y los apartados.
const LATERAL_MANDOS := ["mandos", "Mandos y jugadores", "mando", "Conectar, orden de los mandos y botones de cada consola"]

var zona := "lateral"          # "lateral" (apartados) o "filas"
var _mandos: SeccionMandos     # Mandos y jugadores, dentro de Ajustes (no en otra sección)
var _sel_lat := 1              # 0 = Mandos; 1.. = APARTADOS
var _items_lat: Array = []     # [{panel, icono, etiqueta}]
var _descripcion: Label
var _derecha: VBoxContainer
var _muestra_tarjeta: PanelContainer
var _muestra: Muestra
var _desc_titulo: Label
var _chips: HFlowContainer


func _init(p_app: Node) -> void:
	super(p_app)
	var fila := HBoxContainer.new()
	fila.set_anchors_preset(PRESET_FULL_RECT)
	fila.add_theme_constant_override("separation", 28)
	add_child(fila)

	# Lateral: apartados con iconos en una tarjeta (LB/RB salta de uno a otro).
	var tarjeta_lat := PanelContainer.new()
	var st_lat := Tema.caja(Tema.SUPERFICIE, 24, 10)
	st_lat.set_content_margin_all(10)
	tarjeta_lat.add_theme_stylebox_override("panel", st_lat)
	tarjeta_lat.custom_minimum_size.x = 300
	fila.add_child(tarjeta_lat)
	var lat := VBoxContainer.new()
	lat.add_theme_constant_override("separation", 2)
	tarjeta_lat.add_child(lat)
	var opciones_lat: Array = [LATERAL_MANDOS] + APARTADOS
	for k in opciones_lat.size():
		var a: Array = opciones_lat[k]
		var item := PanelContainer.new()
		var caja := HBoxContainer.new()
		caja.add_theme_constant_override("separation", 14)
		item.add_child(caja)
		var ic := Tema.icono(a[2], 26, Tema.TEXTO_SUAVE)
		caja.add_child(ic)
		var et := Tema.etiqueta(19, Tema.TEXTO_SUAVE, true)
		et.text = a[1]
		caja.add_child(et)
		Tema.clicable(item, _on_lateral_pulsado.bind(k))
		lat.add_child(item)
		_items_lat.append({"panel": item, "icono": ic, "etiqueta": et})
	var hueco := Control.new()
	hueco.size_flags_vertical = SIZE_EXPAND_FILL
	lat.add_child(hueco)
	_ruta_guardado = Tema.etiqueta(12, Tema.TEXTO_TENUE)   # dónde se guarda (lo enseña Diagnóstico)
	_ruta_guardado.visible = false
	lat.add_child(_ruta_guardado)

	# Contenido
	var columna := VBoxContainer.new()
	columna.size_flags_horizontal = SIZE_EXPAND_FILL
	columna.add_theme_constant_override("separation", 8)
	fila.add_child(columna)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.focus_mode = FOCUS_NONE
	columna.add_child(_scroll)
	var relleno := MarginContainer.new()
	relleno.size_flags_horizontal = SIZE_EXPAND_FILL
	for lado in ["left", "right", "top", "bottom"]:
		relleno.add_theme_constant_override("margin_" + lado, 10)
	_scroll.add_child(relleno)
	_lista = VBoxContainer.new()
	_lista.size_flags_horizontal = SIZE_EXPAND_FILL
	_lista.add_theme_constant_override("separation", 6)
	relleno.add_child(_lista)
	# Derecha: cómo queda y qué hace la opción elegida, con todos sus valores.
	_derecha = VBoxContainer.new()
	_derecha.custom_minimum_size.x = 330
	_derecha.add_theme_constant_override("separation", 10)
	fila.add_child(_derecha)
	_muestra_tarjeta = PanelContainer.new()
	var st_m := Tema.caja(Tema.SUPERFICIE, 22, 10)
	st_m.set_content_margin_all(16)
	_muestra_tarjeta.add_theme_stylebox_override("panel", st_m)
	_derecha.add_child(_muestra_tarjeta)
	_muestra = Muestra.new()
	_muestra.custom_minimum_size = Vector2(290, 130)
	_muestra_tarjeta.add_child(_muestra)
	var tarjeta_d := PanelContainer.new()
	var st_d := Tema.caja(Tema.SUPERFICIE, 22, 10)
	st_d.set_content_margin_all(18)
	tarjeta_d.add_theme_stylebox_override("panel", st_d)
	_derecha.add_child(tarjeta_d)
	var cd := VBoxContainer.new()
	cd.add_theme_constant_override("separation", 8)
	tarjeta_d.add_child(cd)
	_desc_titulo = Tema.etiqueta(17, Tema.TEXTO, true)
	_desc_titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cd.add_child(_desc_titulo)
	_descripcion = Tema.etiqueta(15, Tema.TEXTO_SUAVE)
	_descripcion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_descripcion.custom_minimum_size = Vector2(290, 0)
	cd.add_child(_descripcion)
	_chips = HFlowContainer.new()
	_chips.add_theme_constant_override("h_separation", 6)
	_chips.add_theme_constant_override("v_separation", 6)
	cd.add_child(_chips)
	if OS.has_environment("PLAII_AJUSTES_PLANOS"):
		zona = "filas"


func al_mostrar() -> void:
	_construir()


func titulo() -> String:
	if OS.has_environment("PLAII_AJUSTES_PLANOS"):
		return "Ajustes"
	return "Ajustes · " + _opcion_lat(_sel_lat)[1]


func ayuda() -> Array:
	if editando:
		return [["B", "Cancelar"], ["Steam+X", "Teclado (Deck)"], ["Intro", "Guardar"]]
	if zona == "lateral":
		return [["B", "Inicio"], ["A", "Abrir"]]
	var b := ["B", "Apartados"]
	if apartado == "mandos":
		return [b, ["A", "Abrir"]]
	var def: Dictionary = filas[seleccion].def if seleccion < filas.size() else {}
	match def.get("tipo", ""):
		"texto":
			if def.has("es_ruta"):
				return [b, ["Y", "Borrar"], ["X", "Pegar"], ["A", "Elegir…"]]
			return [b, ["Y", "Borrar"], ["X", "Pegar"], ["A", "Escribir"]]
		"opciones":
			var p: Array = [b, ["LB/RB", "Apartado"]]
			if def.has("por_defecto"):
				p.append(["X", "Restablecer"])
			p.append(["A", "Cambiar"] if _binaria(def) else ["◀ ▶", "Cambiar"])
			return p
		_:
			return [b, ["A", "Abrir"]]


func ocupado() -> bool:
	return editando


static func _opcion_lat(k: int) -> Array:
	return LATERAL_MANDOS if k == 0 else APARTADOS[k - 1]


## Opción de sí / no: se pinta como interruptor.
static func _binaria(def: Dictionary) -> bool:
	var o: Array = def.get("opciones", [])
	return o.size() == 2 and "si" in o and "no" in o


# ---------- Definición de las filas ----------

static func _nombres_paquetes() -> Dictionary:
	var d := {}
	for k in Sonidos.PAQUETES:
		d[k] = Sonidos.PAQUETES[k].nombre
	return d


func _definiciones() -> Array:
	var defs: Array = [
		{"tipo": "texto", "etiqueta": "Biblioteca (carpeta principal)", "ruta": ["rutas", "biblioteca"], "es_ruta": "dir_o_nueva",
			"pista": "Donde Plaii crea roms, bios, media y «Soltar aquí» (en el NAS o en este equipo)"},
		{"tipo": "accion", "etiqueta": "Crear o completar la biblioteca", "accion": "crear_biblioteca"},
		{"tipo": "accion", "etiqueta": "Buscar una biblioteca de Plaii (discos, USB, NAS)", "accion": "buscar_biblioteca"},
		{"tipo": "accion", "etiqueta": "Importar juegos de una carpeta o un USB (se ordenan solos)", "accion": "importar"},
		{"tipo": "opciones", "etiqueta": "Juegos de Steam / Epic sin instalar", "ruta": ["interfaz", "no_instalados"],
			"opciones": ["si", "no"], "nombres": {"si": "Mostrarlos (A los instala)", "no": "Solo los instalados"}, "por_defecto": "si"},
		{"tipo": "accion", "etiqueta": "Perfiles: cambiar, crear o editar", "accion": "perfiles"},
		{"tipo": "accion", "etiqueta": "Asistente de primer arranque", "accion": "asistente"},
		{"tipo": "accion", "etiqueta": "Nube de %s: %s" % [Perfiles.actual.get("nombre", ""), app.nube.descripcion()], "accion": "nube"},
		{"tipo": "accion", "etiqueta": "Abrir la carpeta «Soltar aquí»", "accion": "abrir_bandeja"},
		{"tipo": "accion", "etiqueta": "Añadir un juego de Windows clásico (su .exe)", "accion": "anadir_windows"},
		{"tipo": "texto", "etiqueta": "Carpeta de ROMs", "ruta": ["rutas", "roms"], "es_ruta": "dir",
			"pista": "Con subcarpetas por sistema (gba, snes…) o con las ROMs sueltas"},
		{"tipo": "texto", "etiqueta": "Carpeta de medios (carátulas)", "ruta": ["rutas", "media"], "es_ruta": "dir",
			"pista": "Opcional: /retro/media del NAS, para compartir carátulas entre dispositivos"},
		{"tipo": "texto", "etiqueta": "Cuenta de Steam de %s" % Perfiles.actual.get("nombre", ""), "ruta": ["steam", "cuenta"], "perfil": true,
			"al_cambiar": "steam_cambiado", "pista": "Tu ID de Steam, tu nombre de la URL o la URL de tu perfil (pegar con X)"},
		{"tipo": "texto", "etiqueta": "Discord: ID de tu aplicación (para «Jugando a… en Plaii»)", "ruta": ["claves", "discord_app"],
			"pista": "discord.com/developers → New Application → Application ID (no es secreto). Con la app de Discord abierta en este equipo"},
		{"tipo": "opciones", "etiqueta": "Discord para %s" % Perfiles.actual.get("nombre", ""), "ruta": ["discord"], "perfil": true,
			"opciones": ["si", "no"], "nombres": {"si": "Enseñar a qué juego en mi perfil de Discord", "no": "No enseñar nada"}, "por_defecto": "si"},
		{"tipo": "texto", "etiqueta": "Jellyfin (Media): dirección", "ruta": ["rutas", "jellyfin"],
			"pista": "p. ej. http://192.168.1.20:8096 (la de tu NAS); se abre como una app a pantalla completa"},
		{"tipo": "accion", "etiqueta": "Media: recuperar las apps quitadas", "accion": "media_restaurar"},
		{"tipo": "opciones", "etiqueta": "Social para %s" % Perfiles.actual.get("nombre", ""), "ruta": ["social"], "perfil": true,
			"opciones": ["si", "no"], "nombres": {"si": "Ver amigos y su actividad", "no": "Apagado (p. ej. perfiles de niños)"}, "por_defecto": "si",
			"al_cambiar": "social_cambiado"},
		{"tipo": "opciones", "etiqueta": "Región preferida de carátulas", "ruta": ["region_preferida"], "opciones": REGIONES},
		{"tipo": "opciones", "etiqueta": "Carátulas sin clave (libretro-thumbnails)", "ruta": ["interfaz", "caratulas_libretro"],
			"opciones": ["si", "no"], "nombres": {"si": "Sí: cajas y capturas sin cuenta ni clave", "no": "No: solo iiDB / SteamGridDB"}, "por_defecto": "si"},
		{"tipo": "opciones", "etiqueta": "Juegos con el título en otro idioma", "ruta": ["interfaz", "traducir_nombres"],
			"opciones": ["si", "no"], "nombres": {"si": "Buscar su nombre en inglés (Wikidata, sin clave)", "no": "No: solo el nombre del archivo"}, "por_defecto": "si"},
		{"tipo": "opciones", "etiqueta": "Pantalla", "ruta": ["interfaz", "pantalla"], "opciones": ["completa", "ventana"],
			"nombres": {"completa": "Pantalla completa", "ventana": "Ventana"}, "por_defecto": "completa"},
		{"tipo": "opciones", "etiqueta": "Leyenda de botones", "ruta": ["interfaz", "pistas"], "opciones": ["minimas", "todas"],
			"nombres": {"minimas": "Solo lo imprescindible (A y B)", "todas": "Todas (Y ficha, X favorito, View vista…)"},
			"por_defecto": "minimas", "al_cambiar": "pistas_cambiadas"},
		{"tipo": "opciones", "etiqueta": "Medalla de la consola en cada juego", "ruta": ["interfaz", "medallas"], "opciones": ["si", "no"],
			"nombres": {"si": "Sí (dibujo y sigla en la esquina)", "no": "No"}, "por_defecto": "si", "al_cambiar": "medallas_cambiadas"},
		{"tipo": "opciones", "etiqueta": "Modo tele: arrancar con el equipo, a pantalla completa y sin puntero", "ruta": ["interfaz", "modo_tele"], "opciones": ["no", "si"],
			"nombres": {"no": "No", "si": "Sí (como una consola)"}, "por_defecto": "no", "al_cambiar": "modo_tele_cambiado"},
		{"tipo": "opciones", "etiqueta": "Marco de la consola sobre los iconos de juego", "ruta": ["interfaz", "marcos"], "opciones": ["si", "no"],
			"nombres": {"si": "Sí (de iiDB o tuyo en temas/marcos/<consola>.png)", "no": "No"}, "por_defecto": "si", "al_cambiar": "medallas_cambiadas"},
		{"tipo": "opciones", "etiqueta": "Iconos y marcos de consola de iiDB (con tu clave)", "ruta": ["interfaz", "arte_iidb"], "opciones": ["si", "no"],
			"nombres": {"si": "Sí", "no": "No, solo los dibujos de Plaii y los tuyos"}, "por_defecto": "si", "al_cambiar": "medallas_cambiadas"},
		{"tipo": "opciones", "etiqueta": "Iconos y fondos de consola del repositorio de arte de Plaii", "ruta": ["interfaz", "arte_remoto"], "opciones": ["si", "no"],
			"nombres": {"si": "Sí (se descargan, como las carátulas)", "no": "No"}, "por_defecto": "si", "al_cambiar": "arte_remoto_cambiado"},
		{"tipo": "opciones", "etiqueta": "Doble pantalla", "ruta": ["interfaz", "doble_pantalla"], "opciones": ["auto", "si", "no"],
			"nombres": {"auto": "Automática (portátiles de dos pantallas)", "si": "Usar la segunda pantalla", "no": "Solo una"},
			"por_defecto": "auto", "al_cambiar": "pantallas_cambiadas"},
		{"tipo": "opciones", "etiqueta": "La segunda pantalla está", "ruta": ["interfaz", "segunda_pantalla"], "opciones": ["arriba", "abajo"],
			"nombres": {"arriba": "Arriba (como la de arriba de una DS)", "abajo": "Abajo (la táctil)"},
			"por_defecto": SegundaPantalla.posicion(), "al_cambiar": "pantallas_cambiadas"},
		{"tipo": "opciones", "etiqueta": "Pantallas de DS y 3DS en una pantalla", "ruta": ["interfaz", "pantallas_ds"],
			"opciones": PantallasDS.DISTRIBUCIONES, "nombres": PantallasDS.NOMBRES, "por_defecto": "auto"},
		{"tipo": "opciones", "etiqueta": "Controles táctiles en pantalla", "ruta": ["interfaz", "tactil_pantalla"], "opciones": ["auto", "si", "no"],
			"nombres": {"auto": "Si no hay mando (móvil)", "si": "Siempre", "no": "Nunca"}, "por_defecto": "auto"},
		{"tipo": "opciones", "etiqueta": "Tema de %s" % Perfiles.actual.get("nombre", ""), "ruta": ["tema", "paleta"], "perfil": true,
			"opciones": Tema.PALETAS.keys(), "nombres": Tema.NOMBRES_PALETA, "por_defecto": "claro", "al_cambiar": "aplicar_tema"},
		{"tipo": "opciones", "etiqueta": "Color de acento", "ruta": ["tema", "acento"], "perfil": true,
			"opciones": Tema.ACENTOS.keys(), "nombres": Tema.NOMBRES_ACENTO, "por_defecto": "violeta", "al_cambiar": "aplicar_tema"},
		{"tipo": "opciones", "etiqueta": "Fondo de Inicio y Juegos", "ruta": ["interfaz", "fondo"],
			"opciones": ["suave", "marcado", "liso"], "nombres": {"suave": "Imagen del juego, suave", "marcado": "Imagen del juego, marcada", "liso": "Liso"}, "por_defecto": "suave"},
		{"tipo": "opciones", "etiqueta": "Movimiento del fondo", "ruta": ["interfaz", "fondo_movimiento"],
			"opciones": ["si", "no"], "nombres": {"si": "Sí, muy lento", "no": "No, quieto"}, "por_defecto": "si"},
		{"tipo": "opciones", "etiqueta": "Carpetas de sagas en Juegos", "ruta": ["interfaz", "sagas"],
			"opciones": ["si", "no"], "nombres": {"si": "Sí, agrupar", "no": "No, todos sueltos"}, "por_defecto": "si"},
		{"tipo": "opciones", "etiqueta": "Estilo de los iconos de juego", "ruta": ["interfaz", "estilo_iconos"],
			"opciones": Medios.ESTILOS_ICONO, "nombres": Medios.NOMBRES_ESTILO, "por_defecto": "auto", "al_cambiar": "iconos_cambiados",
			"pista": "Sin claves: la caja recortada (si es apaisada, su logo o su pantalla de título, de libretro). Los iconos de iiDB siguen sirviendo de foto de perfil."},
		{"tipo": "opciones", "etiqueta": "Vista de Juegos", "ruta": ["interfaz", "vista_juegos"],
			"opciones": SeccionJuegos.VISTAS, "nombres": SeccionJuegos.NOMBRES_VISTA, "por_defecto": "juego"},
		{"tipo": "opciones", "etiqueta": "Captura automática al ganar un trofeo", "ruta": ["interfaz", "captura_logros"],
			"opciones": ["si", "no"], "nombres": {"si": "Sí, con el trofeo en la imagen", "no": "No"}, "por_defecto": "si"},
		{"tipo": "opciones", "etiqueta": "Intro al arrancar", "ruta": ["interfaz", "intro"],
			"opciones": ["si", "no"], "nombres": {"si": "Sí", "no": "No"}, "por_defecto": "si"},
		{"tipo": "opciones", "etiqueta": "Sonidos de los menús", "ruta": ["interfaz", "sonidos"],
			"opciones": ["si", "no"], "nombres": {"si": "Sí", "no": "No"}, "por_defecto": "si"},
		{"tipo": "opciones", "etiqueta": "Sonido del juego al elegirlo (repositorio de arte)", "ruta": ["interfaz", "sonido_juego"],
			"opciones": ["si", "no"], "nombres": {"si": "Sí", "no": "No"}, "por_defecto": "si"},
		{"tipo": "opciones", "etiqueta": "Música de los menús", "ruta": ["interfaz", "musica"],
			"opciones": ["si", "no"], "nombres": {"si": "Sí", "no": "No"}, "por_defecto": "si"},
		{"tipo": "opciones", "etiqueta": "Música y sonidos de %s" % Perfiles.actual.get("nombre", ""), "ruta": ["sonido", "paquete"], "perfil": true,
			"opciones": Sonidos.PAQUETES.keys(), "nombres": _nombres_paquetes(), "por_defecto": Sonidos.POR_DEFECTO, "al_cambiar": "musica_cambiada",
			"pista": "Una pista para toda la app; «Pianola» es un piano que nunca se repite; «Mi música», tus canciones"},
		{"tipo": "accion", "etiqueta": "Mi música: añadir canciones (%d en la lista)" % Sonidos.lista_personal().size(), "accion": "mi_musica_anadir",
			"pista": "Elige una canción (ogg, mp3 o wav); repite para añadir más. Suenan en orden con el tema «Mi música»"},
		{"tipo": "accion", "etiqueta": "Mi música: añadir una carpeta entera", "accion": "mi_musica_carpeta"},
		{"tipo": "accion", "etiqueta": "Mi música: vaciar la lista", "accion": "mi_musica_vaciar"},
		{"tipo": "opciones", "etiqueta": "Mi música: orden", "ruta": ["interfaz", "musica_aleatoria"], "opciones": ["no", "si"],
			"nombres": {"no": "En orden", "si": "Aleatorio"}, "por_defecto": "no", "al_cambiar": "musica_cambiada"},
		{"tipo": "opciones", "etiqueta": "Volumen de Plaii", "ruta": ["interfaz", "volumen"],
			"opciones": ["25", "50", "75", "100"], "nombres": {"25": "25 %", "50": "50 %", "75": "75 %", "100": "100 %"}, "por_defecto": "75"},
	]
	if Integrado.extension_lista():
		defs.append({"tipo": "opciones", "etiqueta": "Emulación integrada (experimental)", "ruta": ["interfaz", "integrado"],
			"opciones": ["si", "no"], "nombres": {"si": "Sí, dentro de Plaii", "no": "No, usar emuladores externos"}, "por_defecto": "si"})
		defs.append({"tipo": "accion", "etiqueta": "Mandos: botones de cada consola", "accion": "mandos"})
		var faltan := Nucleos3D.pendientes().size()
		defs.append({"tipo": "accion", "etiqueta": "Núcleos descargables (N64, DS, 3DS, GC/Wii, Saturn, Dreamcast, arcade, PS2, PSP…): %s" % ("listos" if faltan == 0 else "faltan %d" % faltan), "accion": "nucleos_3d"})
		defs.append({"tipo": "opciones", "etiqueta": "Consolas con núcleo descargable", "ruta": ["interfaz", "modo_3d"],
			"opciones": ["integrado", "externo"], "nombres": {"integrado": "Dentro de Plaii (si está el núcleo)", "externo": "Con su emulador instalado"}, "por_defecto": "integrado"})
		var propios = Config.obtener(["interfaz", "modo_3d_sistema"], {})
		if typeof(propios) == TYPE_DICTIONARY and not propios.is_empty():
			var nombres: Array = propios.keys().map(func(k): return str(Config.sistemas.get(k, {}).get("nombre", k)))
			defs.append({"tipo": "accion", "etiqueta": "Con su emulador siempre: %s (A: volver al núcleo integrado)" % ", ".join(nombres), "accion": "modo_3d_reset"})
		defs.append({"tipo": "opciones", "etiqueta": "Imagen en el juego", "ruta": ["interfaz", "filtro_imagen"],
			"opciones": JuegoIntegrado.FILTROS, "nombres": JuegoIntegrado.NOMBRES_FILTRO, "por_defecto": "nitido"})
		defs.append({"tipo": "opciones", "etiqueta": "Formato de imagen", "ruta": ["interfaz", "formato"],
			"opciones": JuegoIntegrado.FORMATOS, "nombres": JuegoIntegrado.NOMBRES_FORMATO, "por_defecto": "original"})
		defs.append({"tipo": "accion", "etiqueta": "BIOS: ver cuáles faltan, buscarlas en este equipo o elegirlas", "accion": "bios"})
		if OS.get_name() == "Windows":
			defs.append({"tipo": "opciones", "etiqueta": "Capturas de Windows durante el juego (botón Compartir)", "ruta": ["interfaz", "capturas_windows"],
				"opciones": ["mover", "copiar", "no"], "nombres": {"mover": "A la Galería de Plaii (se quitan de Vídeos\\Capturas)",
				"copiar": "A la Galería y también en Windows", "no": "No tocarlas"}, "por_defecto": "mover"})
		defs.append({"tipo": "opciones", "etiqueta": "Núcleos 3D (PS2, PSP, GameCube…) en su propio hilo", "ruta": ["interfaz", "hilo_nucleo"],
			"opciones": ["si", "no"], "nombres": {"si": "Sí (más rápido)", "no": "No (como antes, por si algo falla)"}, "por_defecto": "si"})
		defs.append({"tipo": "opciones", "etiqueta": "Escala entera (píxeles iguales)", "ruta": ["interfaz", "escala_entera"],
			"opciones": ["no", "si"], "nombres": {"no": "No, llenar la pantalla", "si": "Sí (puede dejar bordes)"}, "por_defecto": "no"})
		defs.append({"tipo": "opciones", "etiqueta": "Rebobinar (stick derecho ◀)", "ruta": ["interfaz", "rebobinar"],
			"opciones": ["si", "no"], "nombres": {"si": "Sí", "no": "No (ahorra memoria)"}, "por_defecto": "si"})
		defs.append({"tipo": "accion", "etiqueta": ("RetroAchievements: conectado como %s · A cierra la sesión" % app.logros.usuario.get("nombre", "")) if app.logros.conectado else "RetroAchievements: conectar cuenta", "accion": "ra"})
		defs.append({"tipo": "opciones", "etiqueta": "Logros en modo hardcore", "ruta": ["interfaz", "ra_hardcore"],
			"opciones": ["no", "si"], "nombres": {"no": "No (se pueden cargar estados)", "si": "Sí (sin cargar estados; cuenta doble)"}, "por_defecto": "no"})
		defs.append({"tipo": "opciones", "etiqueta": "Botones por defecto en el juego", "ruta": ["interfaz", "botones"],
			"opciones": ["letra", "posicion"], "nombres": {"letra": "Por letra (A = A)", "posicion": "Por posición (como RetroArch)"},
			"por_defecto": "letra"})
	for emu in _emuladores_usados():
		var det := Lanzador.detectar(emu.id)
		defs.append({"tipo": "texto", "etiqueta": "%s · ejecutable" % emu.nombre, "ruta": ["emuladores", emu.id, "ejecutable"],
			"detectado": ("Encontrado: " + (det.get("flatpak", "") if det.has("flatpak") else det.ejecutable)) if not det.is_empty() else "",
			"es_ruta": "archivo", "pista": "Ruta completa al ejecutable de %s" % emu.nombre})
		if emu.usa_cores:
			defs.append({"tipo": "texto", "etiqueta": "%s · carpeta de núcleos" % emu.nombre, "ruta": ["emuladores", emu.id, "dir_cores"],
				"es_ruta": "dir", "pista": "Carpeta «cores» de RetroArch"})
	for id in Config.streaming.keys():
		var def_s: Dictionary = Config.streaming[id]
		var prog: String = def_s.get("programa", id)
		defs.append({"tipo": "texto", "etiqueta": "%s · ejecutable" % prog, "ruta": ["streaming", id, "ejecutable"],
			"es_ruta": "archivo", "pista": "Opcional: ruta a %s para el acceso «%s» de Inicio" % [prog, def_s.get("nombre", id)]})
		for campo in def_s.get("campos", {}).keys():
			var por_defecto: String = str(def_s.get("por_defecto", {}).get(campo, ""))
			defs.append({"tipo": "texto", "etiqueta": "%s · %s" % [prog, def_s.campos[campo].etiqueta], "ruta": ["streaming", id, campo],
				"pista": def_s.campos[campo].pista + (" (vacío: %s)" % por_defecto if por_defecto != "" else "")})
	defs.append({"tipo": "accion", "etiqueta": "Reescanear la biblioteca", "accion": "reescanear"})
	defs.append({"tipo": "accion", "etiqueta": "Volver a buscar las carátulas que faltan", "accion": "carátulas"})
	return defs


## Emuladores que aparecen en los comandos de sistemas.json, en orden de aparición.
func _emuladores_usados() -> Array:
	var vistos: Dictionary = {}
	var lista: Array = []
	for id in Config.ids_sistemas():
		for cmd in Config.sistemas[id].get("comandos", []):
			var emu: String = cmd.emulador
			if not vistos.has(emu):
				vistos[emu] = {"id": emu, "nombre": cmd.etiqueta.split(" · ")[0], "usa_cores": false}
				lista.append(vistos[emu])
			if cmd.has("core"):
				vistos[emu].usa_cores = true
	return lista


# ---------- Construcción y presentación ----------

## Grupo de cada fila dentro de su apartado (cabecera de cada tarjeta), en el orden de GRUPOS.
const GRUPOS := {
	"biblioteca": ["Carpetas", "Añadir juegos", "Carátulas", "Organización"],
	"perfil": ["Perfiles", "Nube", "Social"],
	"cuentas": ["Carátulas y datos", "Steam", "RetroAchievements", "Apps y servicios"],
	"pantalla": ["Pantalla", "Aspecto", "Juegos y menús"],
	"sonido": ["Música y sonidos", "Mi música"],
	"juego": ["Emulación", "Imagen", "En el juego"],
}


static func _subgrupo(def: Dictionary, ap: String) -> String:
	var accion: String = def.get("accion", "")
	var ruta: Array = def.get("ruta", [])
	var r0: String = ruta[0] if ruta.size() > 0 else ""
	var r1: String = ruta[1] if ruta.size() > 1 else ""
	match ap:
		"biblioteca":
			if r1 in ["biblioteca", "roms", "media"] or accion in ["crear_biblioteca", "buscar_biblioteca"]:
				return "Carpetas"
			if accion in ["importar", "abrir_bandeja", "anadir_windows"] or r1 == "no_instalados":
				return "Añadir juegos"
			if r0 == "region_preferida" or r1 == "caratulas_libretro" or accion == "carátulas":
				return "Carátulas"
			return "Organización"
		"perfil":
			if accion in ["perfiles", "asistente"]:
				return "Perfiles"
			if accion == "nube":
				return "Nube"
			return "Social"
		"cuentas":
			if r1 in ["iidb", "steamgriddb"]:
				return "Carátulas y datos"
			if r0 == "steam" or r1 == "steam":
				return "Steam"
			if r1 in ["ra_web", "ra_hardcore"] or accion == "ra":
				return "RetroAchievements"
			return "Apps y servicios"
		"pantalla":
			if r1 in ["pantalla", "modo_tele", "doble_pantalla", "segunda_pantalla", "pantallas_ds", "tactil_pantalla"]:
				return "Pantalla"
			if r0 == "tema" or r1 in ["fondo", "fondo_movimiento", "intro"]:
				return "Aspecto"
			return "Juegos y menús"
		"sonido":
			if accion.begins_with("mi_musica") or r1 == "musica_aleatoria":
				return "Mi música"
			return "Música y sonidos"
		"juego":
			if r1 in ["filtro_imagen", "formato", "escala_entera"]:
				return "Imagen"
			if r1 in ["integrado", "modo_3d", "hilo_nucleo"] or accion in ["nucleos", "modo_3d_reset", "bios"] or accion.begins_with("nucleos"):
				return "Emulación"
			return "En el juego"
		"emuladores":
			return str(def.etiqueta).get_slice(" · ", 0)
	return ""


func _construir() -> void:
	for c in _lista.get_children():
		c.queue_free()
	filas.clear()
	var planos := OS.has_environment("PLAII_AJUSTES_PLANOS")   # pruebas automáticas: todas las filas seguidas
	var ap: String = "" if planos else str(_opcion_lat(_sel_lat)[0])
	apartado = ap
	# Grupos: [[cabecera, [defs]]]
	var grupos: Array = []
	if planos:
		grupos.append(["", _definiciones()])
	elif ap == "mandos":
		# La página de mandos, aquí mismo: jugadores, orden, botones, conectar.
		_mandos = SeccionMandos.new(app)
		_mandos.embebido = true
		_mandos.custom_minimum_size = Vector2(0, 600)
		_lista.add_child(_mandos)
		_marcar()
		_descripcion.text = _opcion_lat(_sel_lat)[3]
		return
	elif ap == "diagnostico":
		grupos.append(["", [{"tipo": "accion", "etiqueta": "Abrir diagnóstico",
			"accion": "diagnostico", "pista": _opcion_lat(_sel_lat)[3]}]])
	elif ap == "opciones_emu":
		grupos.append(["", [{"tipo": "accion", "etiqueta": "Abrir las opciones de los emuladores",
			"accion": "opciones_emu", "pista": _opcion_lat(_sel_lat)[3]}]])
	else:
		var orden: Array = GRUPOS.get(ap, [])
		var por_grupo := {}
		for d in _definiciones():
			if _grupo(d) != ap:
				continue
			var g := _subgrupo(d, ap)
			if not por_grupo.has(g):
				por_grupo[g] = []
				if not g in orden:
					orden = orden + [g]
			por_grupo[g].append(d)
		for g in orden:
			if por_grupo.has(g):
				grupos.append([g, por_grupo[g]])
	for g in grupos:
		if g[0] != "":
			var cab := Tema.etiqueta(16, Tema.TEXTO_SUAVE, true)
			cab.text = g[0]
			var m := MarginContainer.new()
			m.add_theme_constant_override("margin_left", 10)
			m.add_theme_constant_override("margin_top", 10 if _lista.get_child_count() > 0 else 0)
			m.add_child(cab)
			_lista.add_child(m)
		var tarjeta := PanelContainer.new()
		var st := Tema.caja(Tema.SUPERFICIE, 18, 8)
		st.set_content_margin_all(6)
		tarjeta.add_theme_stylebox_override("panel", st)
		_lista.add_child(tarjeta)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		tarjeta.add_child(col)
		for def in g[1]:
			col.add_child(_fila(def, g[0]))
	seleccion = clampi(seleccion, 0, maxi(filas.size() - 1, 0))
	_marcar()
	_ruta_guardado.text = "Se guarda en: %s" % (Config.ruta_dispositivo if Config.ruta_dispositivo != "" else Datos.u("dispositivo.json (al primer cambio)"))


## Una fila: nombre a la izquierda; a la derecha el valor, ◀ opción ▶, un interruptor o «›».
func _fila(def: Dictionary, grupo: String) -> PanelContainer:
	var panel := PanelContainer.new()
	var caja := HBoxContainer.new()
	caja.add_theme_constant_override("separation", 14)
	panel.add_child(caja)
	var nombre := str(def.etiqueta)
	if grupo != "" and nombre.begins_with(grupo + " · "):
		nombre = nombre.trim_prefix(grupo + " · ")
		nombre = nombre.left(1).to_upper() + nombre.substr(1)
	var etiqueta := Tema.etiqueta(18, Tema.TEXTO_SUAVE, true)
	etiqueta.text = nombre
	etiqueta.size_flags_horizontal = SIZE_EXPAND_FILL
	etiqueta.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	etiqueta.custom_minimum_size.x = 160
	caja.add_child(etiqueta)

	var estado := Tema.etiqueta(15, Tema.TEXTO_SUAVE, true)

	var valor := LineEdit.new()
	valor.editable = false
	valor.focus_mode = FOCUS_NONE
	valor.mouse_filter = MOUSE_FILTER_IGNORE
	valor.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	valor.custom_minimum_size.x = 340
	valor.add_theme_font_size_override("font_size", 17)
	for e in ["normal", "read_only"]:
		var sv := StyleBoxEmpty.new()
		sv.content_margin_left = 6
		sv.content_margin_right = 6
		valor.add_theme_stylebox_override(e, sv)
	var sf := Tema.caja(Tema.SUPERFICIE_2, 10, 0, 2, Tema.ACENTO, 0)
	sf.content_margin_left = 12
	sf.content_margin_right = 12
	sf.content_margin_top = 4
	sf.content_margin_bottom = 4
	valor.add_theme_stylebox_override("focus", sf)
	valor.add_theme_color_override("font_color", Tema.TEXTO_SUAVE)
	valor.add_theme_color_override("font_uneditable_color", Tema.TEXTO_SUAVE)
	valor.add_theme_color_override("font_placeholder_color", Tema.TEXTO_TENUE)
	valor.add_theme_color_override("caret_color", Tema.ACENTO)
	valor.text_submitted.connect(func(_t): _terminar_edicion(true))
	valor.visible = def.tipo == "texto"
	caja.add_child(valor)
	caja.add_child(estado)

	var opcion := Tema.etiqueta(17, Tema.TEXTO_SUAVE, true)
	opcion.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	caja.add_child(opcion)

	var interruptor := Interruptor.new()
	interruptor.visible = def.tipo == "opciones" and _binaria(def)
	caja.add_child(interruptor)

	Tema.clicable(panel, _on_fila_pulsada.bind(filas.size()))
	filas.append({"def": def, "panel": panel, "valor": valor, "estado": estado, "etiqueta": etiqueta,
		"opcion": opcion, "interruptor": interruptor})
	_pintar(filas.size() - 1)
	return panel


func _pintar(i: int) -> void:
	var f: Dictionary = filas[i]
	var def: Dictionary = f.def
	var sel: bool = i == seleccion and zona == "filas"
	f.opcion.visible = false
	match def.tipo:
		"texto":
			var v: String = _leer(def)
			if def.get("secreto", false) and v != "":
				f.valor.text = v.left(4) + "••••••••••••"
			else:
				f.valor.text = v
			f.valor.placeholder_text = def.get("detectado", "") if def.get("detectado", "") != "" else "Sin configurar"
			_estado_ruta(f, def, v)
			if v == "" and def.get("detectado", "") != "":
				f.estado.text = "✓"
				f.estado.add_theme_color_override("font_color", COLOR_OK)
		"opciones":
			var v: String = _leer(def)
			if _binaria(def):
				f.interruptor.poner(v == "si")
			else:
				var nombre: String = def.get("nombres", {}).get(v, v)
				nombre = nombre if nombre != "" else "Sin preferencia"
				# Lo que va entre paréntesis o tras «:» se lee abajo, en la descripción.
				var corto := nombre.get_slice(" (", 0).get_slice(":", 0)
				f.opcion.text = ("◀  %s  ▶" % corto) if sel else corto
				f.opcion.visible = true
		"accion":
			f.opcion.text = "›"
			f.opcion.visible = true


func _pintar_derecha() -> void:
	_derecha.visible = apartado != "mandos"
	_muestra_tarjeta.visible = apartado == "pantalla"
	_muestra.queue_redraw()
	for c in _chips.get_children():
		c.queue_free()
	if zona == "lateral" or filas.is_empty():
		_desc_titulo.text = str(_opcion_lat(_sel_lat)[1])
		return
	var def: Dictionary = filas[seleccion].def
	_desc_titulo.text = str(filas[seleccion].etiqueta.text)
	if def.tipo == "opciones":
		var actual := _leer(def)
		for v in def.get("opciones", []):
			var chip := PanelContainer.new()
			var a := str(v) == actual
			chip.add_theme_stylebox_override("panel", Tema.pildora(Tema.ACENTO if a else Tema.SUPERFICIE_2, 10, 4))
			var l := Tema.etiqueta(13, Color.WHITE if a else Tema.TEXTO, true)
			var nombre: String = str(def.get("nombres", {}).get(v, v))
			l.text = (nombre if nombre != "" else "Sin preferencia").get_slice(" (", 0).get_slice(":", 0)
			chip.add_child(l)
			_chips.add_child(chip)


## Texto de ayuda de la fila elegida (a la derecha).
func _texto_descripcion() -> String:
	if zona == "lateral":
		return str(_opcion_lat(_sel_lat)[3])
	if filas.is_empty():
		return ""
	var def: Dictionary = filas[seleccion].def
	if def.tipo == "opciones":
		var v := _leer(def)
		var n: String = str(def.get("nombres", {}).get(v, v))
		return n if n not in ["Sí", "No", ""] else str(def.get("pista", ""))
	return str(def.get("pista", ""))


func _estado_ruta(f: Dictionary, def: Dictionary, v: String) -> void:
	f.estado.text = ""
	f.valor.add_theme_color_override("font_placeholder_color", Tema.TEXTO_TENUE)
	if v == "":
		if def.ruta == ["rutas", "roms"] or def.ruta == ["claves", "iidb"]:
			f.valor.placeholder_text = "Falta"
			f.valor.add_theme_color_override("font_placeholder_color", COLOR_MAL)
		return
	var tipo: String = def.get("es_ruta", "")
	if tipo == "":
		return
	if tipo == "dir_o_nueva":
		# La carpeta de la biblioteca puede no existir aún: se crea con «Crear o completar».
		var lista := DirAccess.dir_exists_absolute(v.path_join("roms"))
		f.estado.text = "✓" if lista else "por crear"
		f.estado.add_theme_color_override("font_color", COLOR_OK if lista else Tema.TEXTO_SUAVE)
		return
	var existe := DirAccess.dir_exists_absolute(v) if tipo == "dir" else FileAccess.file_exists(v)
	f.estado.text = "✓" if existe else "no encontrado"
	f.estado.add_theme_color_override("font_color", COLOR_OK if existe else COLOR_MAL)



func _marcar() -> void:
	for i in filas.size():
		var sel: bool = i == seleccion and zona == "filas"
		var st: StyleBoxFlat
		if sel:
			st = Tema.caja(Tema.SUPERFICIE, 14, 12, 3, Tema.ACENTO)
			st.shadow_color = Color(Tema.ACENTO, 0.22)
			st.shadow_offset = Vector2.ZERO
			st.expand_margin_left = 4
			st.expand_margin_right = 4
		else:
			st = StyleBoxFlat.new()
			st.draw_center = false
		st.content_margin_left = 22
		st.content_margin_right = 22
		st.content_margin_top = 13
		st.content_margin_bottom = 13
		filas[i].panel.add_theme_stylebox_override("panel", st)
		filas[i].etiqueta.add_theme_color_override("font_color", Tema.TEXTO if sel else Tema.TEXTO_SUAVE)
		for c in [filas[i].opcion]:
			c.add_theme_color_override("font_color", Tema.TEXTO if sel else Tema.TEXTO_SUAVE)
		_pintar(i)
	for k in _items_lat.size():
		var it: Dictionary = _items_lat[k]
		var activo := k == _sel_lat
		var st2: StyleBoxFlat
		if activo and zona == "lateral":
			st2 = Tema.caja(Tema.SUPERFICIE, 14, 10, 3, Tema.ACENTO)
			st2.shadow_color = Color(Tema.ACENTO, 0.22)
			st2.shadow_offset = Vector2.ZERO
		else:
			st2 = StyleBoxFlat.new()
			st2.draw_center = false
		st2.content_margin_left = 16
		st2.content_margin_right = 16
		st2.content_margin_top = 11
		st2.content_margin_bottom = 11
		it.panel.add_theme_stylebox_override("panel", st2)
		var col := Tema.TEXTO if activo else Tema.TEXTO_SUAVE
		it.etiqueta.add_theme_color_override("font_color", col)
		it.icono.modulate = Tema.ACENTO if activo else Tema.TEXTO_SUAVE
	_descripcion.text = _texto_descripcion()
	_pintar_derecha()
	_asegurar_visible.call_deferred()
	app.actualizar_ayuda()


func _asegurar_visible() -> void:
	await get_tree().process_frame
	if filas.is_empty() or zona != "filas":
		if zona == "lateral":
			_scroll.scroll_vertical = 0
		return
	var panel: Control = filas[seleccion].panel
	var arriba := panel.global_position.y - _lista.global_position.y - 44   # con la cabecera del grupo
	var abajo := panel.global_position.y - _lista.global_position.y + panel.size.y + 24
	var actual := _scroll.scroll_vertical
	var objetivo := actual
	if arriba < actual:
		objetivo = int(arriba)
	elif abajo > actual + _scroll.size.y:
		objetivo = int(abajo - _scroll.size.y)
	if objetivo == actual:
		return
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_scroll, "scroll_vertical", maxi(objetivo, 0), 0.15)


# ---------- Entrada ----------

func mover(d: Vector2i) -> void:
	if zona == "lateral":
		if d.y != 0:
			var n := clampi(_sel_lat + d.y, 0, _items_lat.size() - 1)
			if n != _sel_lat:
				_sel_lat = n
				seleccion = 0
				_construir()
		elif d.x > 0:
			_entrar()
		return
	if apartado == "mandos" and is_instance_valid(_mandos):
		if d.x < 0 and _mandos.seleccion % 2 == 0:
			_volver()
		else:
			_mandos.mover(d)
		return
	if filas.is_empty():
		return
	if d.y != 0:
		seleccion = clampi(seleccion + d.y, 0, filas.size() - 1)
		_marcar()
	elif d.x != 0 and filas[seleccion].def.tipo == "opciones":
		var def: Dictionary = filas[seleccion].def
		var actual: String = _leer(def)
		var i := wrapi(def.opciones.find(actual) + d.x, 0, def.opciones.size())
		_guardar_valor(def, def.opciones[i])
		_marcar()
	elif d.x < 0 and not OS.has_environment("PLAII_AJUSTES_PLANOS"):
		_volver()


## Del lateral a las filas (Mandos y Diagnóstico se abren directamente).
func _entrar() -> void:
	var id: String = _opcion_lat(_sel_lat)[0]
	if id == "mandos":
		zona = "filas"
		_marcar()
		app.actualizar_ayuda()
		return
	if id == "diagnostico":
		app.abrir_modal(VentanaDiagnostico.new(app))
		return
	if id == "opciones_emu":
		app.abrir_modal(VentanaOpcionesEmulador.new(app))
		return
	if filas.is_empty():
		return
	zona = "filas"
	seleccion = 0
	_marcar()


func _volver() -> void:
	zona = "lateral"
	_marcar()


## Dentro de un apartado, LB/RB pasan al apartado de al lado (en la columna, LB/RB siguen
## cambiando de sección de Plaii).
func usa_lb_rb() -> bool:
	return zona == "filas" and not editando and not OS.has_environment("PLAII_AJUSTES_PLANOS") and apartado != "mandos"


func entrada(event: InputEvent) -> bool:
	if usa_lb_rb() and (event.is_action_pressed("seccion_anterior") or event.is_action_pressed("seccion_siguiente")):
		var paso := -1 if event.is_action_pressed("seccion_anterior") else 1
		var n := clampi(_sel_lat + paso, 1, _items_lat.size() - 1)   # 0 = Mandos (su propia página)
		if n != _sel_lat:
			_sel_lat = n
			seleccion = 0
			_construir()
			if _opcion_lat(n)[0] in ["diagnostico", "opciones_emu"] or filas.is_empty():
				zona = "lateral"
			else:
				zona = "filas"
			_marcar()
			app.sonidos.tocar("mover")
		return true
	if zona == "lateral":
		if event.is_action_pressed("ui_accept"):
			_entrar()
			return true
		return false
	if event.is_action_pressed("ui_cancel") and not editando and not OS.has_environment("PLAII_AJUSTES_PLANOS"):
		_volver()
		return true
	if apartado == "mandos" and is_instance_valid(_mandos):
		return _mandos.entrada(event)
	if filas.is_empty():
		return false
	var def: Dictionary = filas[seleccion].def
	if event.is_action_pressed("ui_accept"):
		match def.tipo:
			"texto":
				if def.has("es_ruta"):
					_elegir_ruta(def)
				else:
					_empezar_edicion()
			"opciones":
				mover(Vector2i(1, 0))
			"accion":
				_ejecutar(def.accion)
		return true
	if def.tipo == "opciones" and event.is_action_pressed("accion_x") and def.has("por_defecto"):
		_guardar_valor(def, str(def.por_defecto))
		_marcar()
		return true
	if def.tipo == "texto" and event.is_action_pressed("accion_x"):
		var pegado := DisplayServer.clipboard_get().strip_edges()
		if pegado == "":
			app.mostrar_estado("El portapapeles está vacío.", true)
		else:
			_guardar_valor(def, pegado)
		return true
	if def.tipo == "texto" and event.is_action_pressed("accion_y"):
		_guardar_valor(def, "")
		return true
	return false


## Mientras se escribe, la sección se queda con la entrada: B / Esc cancela.
func _input(event: InputEvent) -> void:
	if not editando:
		return
	var cancelar: bool = event.is_action_pressed("ui_cancel") \
		or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B)
	if cancelar:
		get_viewport().set_input_as_handled()
		_terminar_edicion(false)


## Ratón en el lateral: elige el apartado; otro clic (o Mandos / Diagnóstico) lo abre.
func _on_lateral_pulsado(k: int) -> void:
	if editando:
		return
	if k != _sel_lat:
		_sel_lat = k
		seleccion = 0
		zona = "lateral"
		_construir()
		var id: String = _opcion_lat(k)[0]
		if id in ["diagnostico", "opciones_emu"]:
			_entrar()
	else:
		_entrar()


## Ratón: un clic selecciona la fila; otro clic la edita / la cambia / la ejecuta.
func _on_fila_pulsada(i: int) -> void:
	if editando:
		return
	if i != seleccion or zona != "filas":
		zona = "filas"
		seleccion = i
		_marcar()
	else:
		PistaBoton._pulsar("ui_accept")


## Las rutas se eligen con el selector de carpetas (en él, Start permite escribirla).
func _elegir_ruta(def: Dictionary) -> void:
	var tipo: String = def.es_ruta
	var actual := str(Config.obtener(def.ruta, ""))
	var exts: PackedStringArray = ["exe", "bat", "cmd", "lnk"] if OS.get_name() == "Windows" else []
	app.elegir_carpeta(def.etiqueta, actual, func(r: String):
		_guardar_valor(def, r)
		if def.ruta == ["rutas", "biblioteca"]:
			# Elegir la biblioteca ya la monta: roms, bios, media, saves y «Soltar aquí».
			app.crear_biblioteca()
			_construir(),
		"archivo" if tipo == "archivo" else "carpeta", exts)


func _empezar_edicion() -> void:
	var f: Dictionary = filas[seleccion]
	if app.usando_mando:
		var def: Dictionary = f.def
		var previo := _leer(def)
		app.escribir(def.etiqueta, previo, def.get("secreto", false)).aceptado.connect(func(t: String):
			if t != previo:
				_guardar_valor(def, t))
		return
	editando = true
	_texto_previo = _leer(f.def)
	f.valor.text = _texto_previo
	f.valor.editable = true
	f.valor.mouse_filter = MOUSE_FILTER_STOP
	f.valor.focus_mode = FOCUS_ALL
	f.valor.grab_focus()
	f.valor.caret_column = f.valor.text.length()
	app.actualizar_ayuda()


func _terminar_edicion(guardar: bool) -> void:
	if not editando:
		return
	var f: Dictionary = filas[seleccion]
	editando = false
	var texto: String = f.valor.text
	f.valor.editable = false
	f.valor.mouse_filter = MOUSE_FILTER_IGNORE
	f.valor.release_focus()
	f.valor.focus_mode = FOCUS_NONE
	if guardar and texto != _texto_previo:
		_guardar_valor(f.def, texto)
	else:
		_pintar(seleccion)
	app.actualizar_ayuda()


## Valor de una fila de opciones: del perfil («perfil») o de la configuración del dispositivo.
func _leer(def: Dictionary) -> String:
	if def.has("perfil"):
		return str(Perfiles.obtener(def.ruta, def.get("por_defecto", "")))
	return str(Config.obtener(def.ruta, def.get("por_defecto", "")))


func _guardar_valor(def: Dictionary, valor: String) -> void:
	if def.has("perfil"):
		Perfiles.poner(def.ruta, valor.strip_edges())
		_pintar(seleccion)
		if def.has("al_cambiar"):
			app.call(def.al_cambiar)
		if def.ruta == ["sonido", "paquete"]:
			app.sonidos.tocar("logro")   # para oír los efectos del paquete al elegirlo
		app.mostrar_estado("%s: guardado." % def.etiqueta)
		return
	if def.has("es_ruta"):
		# Las rutas copiadas en Windows («Copiar como ruta de acceso») llegan con comillas y barras invertidas.
		valor = valor.strip_edges().trim_prefix("\"").trim_suffix("\"").replace("\\", "/")
	else:
		valor = valor.strip_edges()
	Config.poner(def.ruta, valor)
	if def.ruta[0] == "claves":
		ClavesViajeras.sincronizar()   # al perfil: llega a los demás aparatos por el NAS o la nube
	var ruta := Config.guardar()
	_pintar(seleccion)
	_ruta_guardado.text = "Se guarda en: %s" % ruta
	if ruta == "":
		app.mostrar_estado("No se pudo guardar la configuración.", true)
	else:
		app.mostrar_estado("%s: guardado." % def.etiqueta)
	app.configuracion_cambiada()
	if def.has("al_cambiar"):
		app.call(def.al_cambiar)


func _ejecutar(accion: String) -> void:
	if accion == "diagnostico":
		app.abrir_modal(VentanaDiagnostico.new(app))
		return
	if accion == "opciones_emu":
		app.abrir_modal(VentanaOpcionesEmulador.new(app))
		return
	match accion:
		"crear_biblioteca":
			if str(Config.obtener(["rutas", "biblioteca"], "")) == "":
				for f in filas:
					if f.def.get("ruta") == ["rutas", "biblioteca"]:
						_elegir_ruta(f.def)
						return
			app.crear_biblioteca()
			_construir()
		"abrir_bandeja":
			app.abrir_bandeja()
		"mandos":
			app.abrir_modal(ConfigMandos.new(app))
		"perfiles":
			app.abrir_perfiles()
		"mi_musica_anadir":
			app.elegir_carpeta("Canción para «Mi música»", OS.get_system_dir(OS.SYSTEM_DIR_MUSIC), func(r: String):
				var l := Sonidos.lista_personal()
				if r not in l:
					l.append(r)
				Sonidos.poner_lista_personal(l)
				_usar_mi_musica("Añadida «%s» (%d en la lista)." % [EtiquetasAudio.titulo(r), l.size()]), "archivo", PackedStringArray(Sonidos.EXT_MUSICA))
		"mi_musica_carpeta":
			app.elegir_carpeta("Carpeta con tu música", OS.get_system_dir(OS.SYSTEM_DIR_MUSIC), func(r: String):
				var l := Sonidos.lista_personal()
				var n := 0
				for f in Sonidos._archivos(r):
					if f not in l:
						l.append(f)
						n += 1
				Sonidos.poner_lista_personal(l)
				_usar_mi_musica("%d canciones añadidas (%d en la lista)." % [n, l.size()]), "carpeta")
		"mi_musica_vaciar":
			Sonidos.poner_lista_personal([])
			app.musica_cambiada()
			app.mostrar_estado("Lista de «Mi música» vacía.")
			_construir()
		"importar":
			if Config.raiz_roms() == "":
				app.mostrar_estado("Primero elige o crea la biblioteca.", true)
				return
			app.elegir_carpeta("Carpeta o USB con juegos", "", func(r: String):
				app.abrir_modal(VentanaImportar.new(app, r)), "carpeta")
		"buscar_biblioteca":
			app.mostrar_estado("Buscando bibliotecas de Plaii…")
			await get_tree().process_frame
			var halladas := Biblioteca.buscar_bibliotecas()
			if halladas.is_empty():
				app.mostrar_estado("No encontré ninguna. Elige su carpeta en «Biblioteca» (o crea una nueva).", true)
				return
			var r: String = halladas[0].ruta
			Config.poner(["rutas", "biblioteca"], r)
			Config.guardar()
			app.crear_biblioteca()
			app.secciones[app.JUEGOS].recargar()
			_construir()
			app.mostrar_estado("Biblioteca encontrada y en uso: %s%s" % [r, (" (hay %d más; elige otra en «Biblioteca»)" % (halladas.size() - 1)) if halladas.size() > 1 else ""])
		"anadir_windows":
			if not Config.configurado():
				app.mostrar_estado("Primero elige la biblioteca o la carpeta de ROMs.", true)
				return
			app.elegir_carpeta("Ejecutable del juego (.exe)", "", func(exe: String):
				var sugerido := exe.get_base_dir().get_file()
				app.escribir("Nombre del juego", sugerido).aceptado.connect(func(nombre: String):
					if nombre.strip_edges() == "":
						return
					WindowsClasico.anadir(exe, nombre.strip_edges())
					app.secciones[app.JUEGOS].recargar()
					app.mostrar_estado("%s añadido a Windows clásico. En su ficha (Y) → «Compatibilidad»." % nombre.strip_edges())),
				"archivo", PackedStringArray(["exe"]))
		"bios":
			app.abrir_modal(VentanaBios.new(app))
		"asistente":
			var a := Asistente.new(app)
			app.abrir_modal(a)
			a.tree_exited.connect(_construir)
		"media_restaurar":
			Perfiles.poner(["media", "quitadas"], [])
			app.mostrar_estado("Las apps de Media vuelven a estar todas.")
		"modo_3d_reset":
			Config.poner(["interfaz", "modo_3d_sistema"], {})
			Config.guardar()
			app.mostrar_estado("Todas las consolas vuelven a usar su núcleo integrado (si está descargado).")
			_construir()
		"nucleos_3d":
			var v := VentanaNucleos.new(app)
			app.abrir_modal(v)
			v.tree_exited.connect(_construir)
		"nube":
			var v := VentanaNube.new(app)
			app.abrir_modal(v)
			v.tree_exited.connect(_construir)
		"ra":
			if app.logros.conectado:
				app.logros.cerrar_sesion()
				app.mostrar_estado("RetroAchievements: sesión cerrada.")
				_construir()
			else:
				var m := SesionRA.new(app)
				app.abrir_modal(m)
				m.tree_exited.connect(_construir)
		"reescanear":
			app.reescanear()
		"ir_mandos":
			app.ir_a(app.MANDOS)
		"carátulas":
			app.medios.olvidar_sin_caratula()
			app.configuracion_cambiada()
			app.mostrar_estado("Se volverán a buscar las carátulas que faltaban.")


## Tras añadir a «Mi música»: ese tema pasa a sonar.
func _usar_mi_musica(aviso: String) -> void:
	Perfiles.poner(["sonido", "paquete"], "personal")
	app.musica_cambiada()
	app.mostrar_estado(aviso)
	_construir()


## Interruptor de sí / no.
class Interruptor extends Control:
	var encendido := false
	var _t := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(52, 30)
		size_flags_vertical = SIZE_SHRINK_CENTER
		mouse_filter = MOUSE_FILTER_IGNORE

	func poner(si: bool) -> void:
		if si == encendido and is_inside_tree():
			return
		encendido = si
		if is_inside_tree():
			create_tween().tween_method(func(x: float):
				_t = x
				queue_redraw(), _t, 1.0 if si else 0.0, 0.12)
		else:
			_t = 1.0 if si else 0.0

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, custom_minimum_size)
		var fondo := Tema.TEXTO_TENUE.lerp(Tema.OK, _t)
		var sb := StyleBoxFlat.new()
		sb.bg_color = fondo
		sb.set_corner_radius_all(15)
		sb.anti_aliasing = true
		draw_style_box(sb, r)
		var x := lerpf(15.0, r.size.x - 15.0, _t)
		draw_circle(Vector2(x, 15), 12.0, Color.WHITE, true, -1.0, true)


## «Así queda»: una muestra con los colores y el tema de ahora (se repinta al cambiar).
class Muestra extends Control:
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Tema.FONDO)
		for x in range(8, int(size.x), 16):
			for y in range(8, int(size.y), 16):
				draw_circle(Vector2(x, y), 1.2, Tema.PUNTOS)
		var lado := size.y - 30
		var cajas := [Rect2(Vector2(size.x / 2 - lado - 8, 15), Vector2(lado, lado)), Rect2(Vector2(size.x / 2 + 8, 15), Vector2(lado, lado))]
		var colores := [Tema.ACENTO, Tema.ACENTO_2]
		for i in 2:
			var sb := StyleBoxFlat.new()
			sb.bg_color = colores[i]
			sb.set_corner_radius_all(int(lado * 0.12))
			if i == 0:
				sb.border_color = Tema.SUPERFICIE
				sb.set_border_width_all(4)
				var halo := StyleBoxFlat.new()
				halo.bg_color = Color(0, 0, 0, 0)
				halo.border_color = Tema.ACENTO
				halo.set_border_width_all(3)
				halo.set_corner_radius_all(int(lado * 0.12) + 6)
				draw_style_box(halo, cajas[i].grow(6))
			draw_style_box(sb, cajas[i])
