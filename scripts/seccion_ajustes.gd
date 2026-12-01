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
var _sel_apartados := 0

## Apartados de Ajustes: [id, nombre, icono, descripción].
const APARTADOS := [
	["biblioteca", "Biblioteca", "juegos", "Carpetas, «Soltar aquí», Windows clásico, carátulas y sagas"],
	["perfil", "Perfil y nube", "usuario", "Perfiles, nube, asistente de primer arranque"],
	["cuentas", "Cuentas y claves", "trofeo", "iiDB, SteamGridDB, Steam, RetroAchievements"],
	["pantalla", "Pantalla y tema", "galeria", "Tema, colores, fondo, vistas, intro"],
	["sonido", "Música y sonidos", "play", "Paquete de música, Mi música, volumen"],
	["juego", "Juego y núcleos", "mando", "Mandos, núcleos descargables, imagen, rebobinar"],
	["emuladores", "Emuladores y streaming", "disco", "Emuladores instalados, Moonlight, Chiaki"],
	["diagnostico", "Diagnóstico", "ajustes", "Versión, gráficos, núcleos, BIOS y claves; guardar informe"],
]


## Apartado de cada fila (por su ruta o su acción).
static func _grupo(def: Dictionary) -> String:
	var accion: String = def.get("accion", "")
	var ruta: Array = def.get("ruta", [])
	var r0: String = ruta[0] if ruta.size() > 0 else ""
	var r1: String = ruta[1] if ruta.size() > 1 else ""
	if accion in ["crear_biblioteca", "buscar_biblioteca", "abrir_bandeja", "anadir_windows", "importar"] or r0 == "region_preferida" or r1 in ["biblioteca", "roms", "media", "sagas", "no_instalados", "caratulas_libretro"]:
		return "biblioteca"
	if accion in ["perfiles", "asistente", "nube"] or r0 in ["social", "discord"]:
		return "perfil"
	if r0 == "claves" or r0 == "steam" or accion in ["ra", "media_restaurar"] or r1 in ["ra_hardcore", "jellyfin"]:
		return "cuentas"
	if r0 == "tema" or r1 in ["pantalla", "fondo", "fondo_movimiento", "vista_juegos", "intro", "doble_pantalla", "segunda_pantalla", "pantallas_ds", "tactil_pantalla", "pistas", "medallas", "marcos", "arte_iidb", "modo_tele"]:
		return "pantalla"
	if r0 == "sonido" or accion == "mi_musica" or r1 in ["sonidos", "musica", "tema_musica", "volumen"]:
		return "sonido"
	if r0 in ["emuladores", "streaming"]:
		return "emuladores"
	return "juego"


func _init(p_app: Node) -> void:
	super(p_app)
	var columna := VBoxContainer.new()
	columna.set_anchors_preset(PRESET_FULL_RECT)
	columna.add_theme_constant_override("separation", 8)
	add_child(columna)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.focus_mode = FOCUS_NONE
	columna.add_child(_scroll)

	var relleno := MarginContainer.new()
	relleno.size_flags_horizontal = SIZE_EXPAND_FILL
	for lado in ["left", "right", "top", "bottom"]:
		relleno.add_theme_constant_override("margin_" + lado, 12)
	_scroll.add_child(relleno)
	_lista = VBoxContainer.new()
	_lista.size_flags_horizontal = SIZE_EXPAND_FILL
	_lista.add_theme_constant_override("separation", 10)
	relleno.add_child(_lista)

	_ruta_guardado = Tema.etiqueta(14, Tema.TEXTO_SUAVE)
	columna.add_child(_ruta_guardado)


func al_mostrar() -> void:
	_construir()


func titulo() -> String:
	for a in APARTADOS:
		if a[0] == apartado:
			return "Ajustes · " + a[1]
	return "Ajustes"


func ayuda() -> Array:
	if editando:
		return [["B", "Cancelar"], ["Steam+X", "Teclado (Deck)"], ["Intro", "Guardar"]]
	var b := ["B", "Inicio" if apartado == "" else "Volver"]
	var def: Dictionary = filas[seleccion].def if seleccion < filas.size() else {}
	match def.get("tipo", ""):
		"texto":
			if def.has("es_ruta"):
				return [b, ["Y", "Borrar"], ["X", "Pegar"], ["A", "Elegir…"]]
			return [b, ["Y", "Borrar"], ["X", "Pegar"], ["A", "Escribir"]]
		"opciones":
			return [b, ["◀ ▶", "Cambiar"]]
		_:
			return [b, ["A", "Abrir" if str(def.get("accion", "")).begins_with("apartado") else "Ejecutar"]]


func ocupado() -> bool:
	return editando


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
		{"tipo": "texto", "etiqueta": "Clave de iiDB", "ruta": ["claves", "iidb"], "secreto": true,
			"pista": "accounts.iisu.network → perfil → copiar clave, y pegar aquí con X"},
		{"tipo": "texto", "etiqueta": "Clave de SteamGridDB (opcional)", "ruta": ["claves", "steamgriddb"], "secreto": true,
			"pista": "steamgriddb.com → Preferences → API"},
		{"tipo": "texto", "etiqueta": "Token de GitHub para las actualizaciones", "ruta": ["claves", "github"], "secreto": true,
			"pista": "github.com → Settings → Developer settings → Fine-grained tokens: solo el repo plaii, Contents de solo lectura"},
		{"tipo": "texto", "etiqueta": "Clave de la Steam Web API (logros de Steam)", "ruta": ["claves", "steam"], "secreto": true, "al_cambiar": "steam_cambiado",
			"pista": "steamcommunity.com/dev/apikey → copiar la clave y pegar aquí con X"},
		{"tipo": "texto", "etiqueta": "Cuenta de Steam de %s" % Perfiles.actual.get("nombre", ""), "ruta": ["steam", "cuenta"], "perfil": true,
			"al_cambiar": "steam_cambiado", "pista": "Tu ID de Steam, tu nombre de la URL o la URL de tu perfil (pegar con X)"},
		{"tipo": "texto", "etiqueta": "Clave de la API web de RetroAchievements (Social)", "ruta": ["claves", "ra_web"], "secreto": true,
			"al_cambiar": "social_cambiado", "pista": "retroachievements.org → Ajustes → «Web API Key»: salen en Social los que sigues"},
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
		{"tipo": "opciones", "etiqueta": "Vista de Juegos", "ruta": ["interfaz", "vista_juegos"],
			"opciones": SeccionJuegos.VISTAS, "nombres": SeccionJuegos.NOMBRES_VISTA, "por_defecto": "juego"},
		{"tipo": "opciones", "etiqueta": "Captura automática al ganar un trofeo", "ruta": ["interfaz", "captura_logros"],
			"opciones": ["si", "no"], "nombres": {"si": "Sí, con el trofeo en la imagen", "no": "No"}, "por_defecto": "si"},
		{"tipo": "opciones", "etiqueta": "Intro al arrancar", "ruta": ["interfaz", "intro"],
			"opciones": ["si", "no"], "nombres": {"si": "Sí", "no": "No"}, "por_defecto": "si"},
		{"tipo": "opciones", "etiqueta": "Sonidos de los menús", "ruta": ["interfaz", "sonidos"],
			"opciones": ["si", "no"], "nombres": {"si": "Sí", "no": "No"}, "por_defecto": "si"},
		{"tipo": "opciones", "etiqueta": "Música de los menús", "ruta": ["interfaz", "musica"],
			"opciones": ["si", "no"], "nombres": {"si": "Sí", "no": "No"}, "por_defecto": "si"},
		{"tipo": "opciones", "etiqueta": "Música y sonidos de %s" % Perfiles.actual.get("nombre", ""), "ruta": ["sonido", "paquete"], "perfil": true,
			"opciones": Sonidos.PAQUETES.keys(), "nombres": _nombres_paquetes(), "por_defecto": "plaza", "al_cambiar": "musica_cambiada"},
		{"tipo": "accion", "etiqueta": "Abrir la carpeta de «Mi música» (una subcarpeta por sección)", "accion": "mi_musica"},
		{"tipo": "texto", "etiqueta": "Carpeta de «Mi música»", "ruta": ["rutas", "musica"], "es_ruta": "dir", "al_cambiar": "musica_cambiada",
			"pista": "Vacío: <biblioteca>/musica · ogg, mp3 o wav; inicio, juegos, galeria, trofeos, ajustes o sueltos"},
		{"tipo": "opciones", "etiqueta": "Tema musical", "ruta": ["interfaz", "tema_musica"],
			"opciones": ["seccion"] + Sonidos.TEMAS, "nombres": Sonidos.NOMBRES_TEMA, "por_defecto": "seccion", "al_cambiar": "musica_cambiada"},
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

func _construir() -> void:
	for f in filas:
		f.panel.queue_free()
	filas.clear()
	var defs: Array = []
	if OS.has_environment("PLAII_AJUSTES_PLANOS"):   # pruebas automáticas: todas las filas seguidas
		defs = _definiciones()
	elif apartado == "":
		defs.append({"tipo": "accion", "etiqueta": "Mandos y jugadores   ·   conectar, orden de los mandos, botones de cada consola", "accion": "ir_mandos"})
		for a in APARTADOS:
			defs.append({"tipo": "accion", "etiqueta": "%s   ·   %s" % [a[1], a[3]], "accion": "apartado:" + a[0]})
	else:
		defs.append({"tipo": "accion", "etiqueta": "‹  Volver a Ajustes", "accion": "volver"})
		for d in _definiciones():
			if _grupo(d) == apartado:
				defs.append(d)
	for def in defs:
		var panel := PanelContainer.new()
		var caja := HBoxContainer.new()
		caja.add_theme_constant_override("separation", 16)
		panel.add_child(caja)

		var etiqueta := Tema.etiqueta(19, Tema.TEXTO, true)
		etiqueta.text = def.etiqueta
		etiqueta.custom_minimum_size.x = ANCHO_ETIQUETA if def.tipo != "accion" else 0
		caja.add_child(etiqueta)

		var valor := LineEdit.new()
		valor.size_flags_horizontal = SIZE_EXPAND_FILL
		valor.editable = false
		valor.focus_mode = FOCUS_NONE
		valor.mouse_filter = MOUSE_FILTER_IGNORE
		valor.add_theme_font_size_override("font_size", 19)
		for estilo in ["normal", "read_only", "focus"]:
			var se := Tema.caja(Tema.SUPERFICIE_2, 12, 0, 2 if estilo == "focus" else 0, Tema.ACENTO, 0)
			se.content_margin_left = 14
			se.content_margin_right = 14
			se.content_margin_top = 6
			se.content_margin_bottom = 6
			valor.add_theme_stylebox_override(estilo, se)
		valor.add_theme_color_override("font_color", Tema.TEXTO)
		valor.add_theme_color_override("font_uneditable_color", Tema.TEXTO)
		valor.add_theme_color_override("font_placeholder_color", Tema.TEXTO_TENUE)
		valor.add_theme_color_override("caret_color", Tema.ACENTO)
		valor.visible = def.tipo != "accion"
		valor.text_submitted.connect(func(_t): _terminar_edicion(true))
		caja.add_child(valor)

		var estado := Tema.etiqueta(17, Tema.TEXTO_SUAVE, true)
		caja.add_child(estado)

		Tema.clicable(panel, _on_fila_pulsada.bind(filas.size()))
		_lista.add_child(panel)
		filas.append({"def": def, "panel": panel, "valor": valor, "estado": estado})
		_pintar(filas.size() - 1)
	seleccion = clampi(seleccion, 0, filas.size() - 1)
	_marcar()
	_ruta_guardado.text = "Se guarda en: %s" % (Config.ruta_dispositivo if Config.ruta_dispositivo != "" else Datos.u("dispositivo.json (al primer cambio)"))


func _pintar(i: int) -> void:
	var f: Dictionary = filas[i]
	var def: Dictionary = f.def
	match def.tipo:
		"texto":
			var v: String = _leer(def)
			if def.get("secreto", false) and v != "":
				f.valor.text = "•••• •••• " + v.right(4)
			else:
				f.valor.text = v
			f.valor.placeholder_text = def.get("detectado", "") if def.get("detectado", "") != "" else def.get("pista", "")
			_estado_ruta(f, def, v)
			if v == "" and def.get("detectado", "") != "":
				f.estado.text = "✓"
				f.estado.add_theme_color_override("font_color", COLOR_OK)
		"opciones":
			var v: String = _leer(def)
			var nombre: String = def.get("nombres", {}).get(v, v)
			f.valor.text = "‹  %s  ›" % (nombre if nombre != "" else "Sin preferencia")
		"accion":
			pass


func _estado_ruta(f: Dictionary, def: Dictionary, v: String) -> void:
	f.estado.text = ""
	if v == "":
		if def.ruta == ["rutas", "roms"] or def.ruta == ["claves", "iidb"]:
			f.estado.text = "falta"
			f.estado.add_theme_color_override("font_color", COLOR_MAL)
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
		var sel := i == seleccion
		var s := Tema.caja(Tema.SUPERFICIE, 16, 10 if sel else 4, 3 if sel else 0, Tema.ACENTO)
		if sel:
			s.shadow_color = Color(Tema.ACENTO, 0.25)
		s.content_margin_left = 20
		s.content_margin_right = 20
		s.content_margin_top = 12
		s.content_margin_bottom = 12
		filas[i].panel.add_theme_stylebox_override("panel", s)
	_asegurar_visible.call_deferred()
	app.actualizar_ayuda()


func _asegurar_visible() -> void:
	if filas.is_empty():
		return
	var panel: Control = filas[seleccion].panel
	var arriba := panel.position.y
	var abajo := arriba + panel.size.y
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
	_tween.tween_property(_scroll, "scroll_vertical", objetivo, 0.15)


# ---------- Entrada ----------

func mover(d: Vector2i) -> void:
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


func _volver() -> void:
	apartado = ""
	seleccion = _sel_apartados
	_construir()
	app.actualizar_ayuda()


func entrada(event: InputEvent) -> bool:
	if apartado != "" and event.is_action_pressed("ui_cancel") and not editando:
		_volver()
		return true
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


## Ratón: un clic selecciona la fila; otro clic la edita / la cambia / la ejecuta.
func _on_fila_pulsada(i: int) -> void:
	if editando:
		return
	if i != seleccion:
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
	if accion.begins_with("apartado:"):
		var id := accion.get_slice(":", 1)
		if id == "diagnostico":
			app.abrir_modal(VentanaDiagnostico.new(app))
			return
		_sel_apartados = seleccion
		apartado = id
		seleccion = 1
		_construir()
		app.actualizar_ayuda()
		return
	if accion == "volver":
		_volver()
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
		"mi_musica":
			var c := Sonidos.preparar_carpeta_personal()
			OS.shell_open(c)
			app.mostrar_estado("Pon tu música en %s (ogg, mp3 o wav)." % c)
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
