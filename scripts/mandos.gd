class_name Mandos
## Tipos de mando (Xbox, PlayStation, Nintendo, Steam Deck, genérico), sus etiquetas en pantalla y los
## perfiles de botones del juego integrado: uno por consola (esquema) y por tipo de mando.
## Se guardan en el perfil de usuario (perfil.json) → mandos.<esquema>.<tipo> = {"<botón Godot>": <botón libretro>}.

# Botones libretro (RETRO_DEVICE_ID_JOYPAD_*)
const B := 0
const Y := 1
const SELECT := 2
const START := 3
const ARRIBA := 4
const ABAJO := 5
const IZQUIERDA := 6
const DERECHA := 7
const A := 8
const X := 9
const L := 10
const R := 11
const L2 := 12
const R2 := 13
const L3 := 14
const R3 := 15
# Gatillos del mando (son ejes en Godot): se guardan en los perfiles con estos números.
## Acción de Plaii (no es un botón de la consola): hacer captura. Se asigna como los demás.
const CAPTURA := 30
## Acciones de teclado y ratón del esquema «pc» (juegos de PC sin mando: MandoPC las envía al sistema).
const PC_ESPACIO := 40
const PC_CTRL := 41
const PC_E := 42
const PC_R := 43
const PC_TAB := 44
const PC_ESC := 45
const PC_CLIC := 46
const PC_CLIC_DER := 47
const PC_RUEDA_ARRIBA := 48
const PC_RUEDA_ABAJO := 49
const PC_SHIFT := 50
const PC_LATERAL := 51
const PC_INTRO := 52
const PC_Q := 53
const PC_F := 54
## Qué envía cada acción: ["tecla", nombre] · ["raton", botón] · ["rueda", pasos]
const PC_ENVIA := {PC_ESPACIO: ["tecla", "espacio"], PC_CTRL: ["tecla", "ctrl"], PC_E: ["tecla", "e"], PC_R: ["tecla", "r"],
	PC_TAB: ["tecla", "tab"], PC_ESC: ["tecla", "escape"], PC_CLIC: ["raton", 1], PC_CLIC_DER: ["raton", 2],
	PC_RUEDA_ARRIBA: ["rueda", 1], PC_RUEDA_ABAJO: ["rueda", -1], PC_SHIFT: ["tecla", "shift"], PC_LATERAL: ["raton", 4],
	PC_INTRO: ["tecla", "intro"], PC_Q: ["tecla", "q"], PC_F: ["tecla", "f"]}
const GATILLO_IZQ := 100
const GATILLO_DER := 101

const TIPOS := ["xbox", "playstation", "nintendo", "deck", "generico"]
const NOMBRES_TIPO := {"xbox": "Xbox", "playstation": "PlayStation", "nintendo": "Nintendo",
	"deck": "Steam Deck", "generico": "genérico"}

## Botón de Godot (posicional, como Xbox) → nombre lógico usado en las pistas.
const LOGICO := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_BACK: "View", JOY_BUTTON_START: "Start",
	JOY_BUTTON_LEFT_STICK: "LS", JOY_BUTTON_RIGHT_STICK: "RS",
	JOY_BUTTON_MISC1: "Share", JOY_BUTTON_TOUCHPAD: "Panel", JOY_BUTTON_PADDLE1: "P1", JOY_BUTTON_PADDLE2: "P2",
	JOY_BUTTON_PADDLE3: "P3", JOY_BUTTON_PADDLE4: "P4",
	GATILLO_IZQ: "LT", GATILLO_DER: "RT",
}
## Lo que pone en cada mando el botón lógico (A = el de abajo).
const ETIQUETAS := {
	"playstation": {"A": "✕", "B": "○", "X": "□", "Y": "△", "LB": "L1", "RB": "R1", "LT": "L2", "RT": "R2",
		"View": "Create", "Start": "Options", "LS": "L3", "RS": "R3", "Share": "Mic", "Panel": "Panel táctil"},
	"nintendo": {"A": "B", "B": "A", "X": "Y", "Y": "X", "LB": "L", "RB": "R", "LT": "ZL", "RT": "ZR",
		"View": "−", "Start": "+", "Share": "Captura"},
	"deck": {"View": "View", "Start": "Menu", "Share": "…", "P1": "L4", "P2": "R4", "P3": "L5", "P4": "R5"},
}
const COLORES_XBOX := {"A": Color("#2fa36b"), "B": Color("#e5484d"), "X": Color("#2f7fe0"), "Y": Color("#e0a42f")}

## Consola → esquema de mando.
const ESQUEMA_DE := {"gb": "gb", "gbc": "gb", "gba": "gba", "nes": "nes", "snes": "snes", "md": "md",
	"ms": "ms", "gg": "gg", "pce": "pce", "pcecd": "pce", "ps1": "ps1",
	"ps2": "ps2", "psp": "psp", "gc": "gc", "wii": "moderno",
	"n64": "n64", "nds": "nds", "3ds": "3ds", "dc": "dc", "saturn": "saturn", "neogeo": "neogeo", "arcade": "arcade",
	"wiiu": "moderno", "ps3": "ps2", "ps4": "ps2", "xbox": "moderno", "xbox360": "moderno", "windows": "pc"}
const ESQUEMAS := ["gb", "gba", "nes", "snes", "ms", "gg", "md", "pce", "ps1", "ps2", "psp", "gc", "moderno",
	"n64", "nds", "3ds", "dc", "saturn", "neogeo", "arcade", "pc"]
const NOMBRES_ESQUEMA := {"gb": "GB / GBC", "gba": "GBA", "nes": "NES", "snes": "SNES",
	"ms": "Master System", "gg": "Game Gear", "md": "Mega Drive", "pce": "PC Engine", "ps1": "PlayStation",
	"ps2": "PlayStation 2", "psp": "PSP", "gc": "GameCube", "moderno": "Wii / Wii U",
	"n64": "Nintendo 64", "nds": "Nintendo DS", "3ds": "Nintendo 3DS", "dc": "Dreamcast", "saturn": "Saturn",
	"neogeo": "Neo Geo", "arcade": "Arcade", "pc": "PC (teclado y ratón)"}
## Botones que se pueden reasignar en cada esquema: [botón libretro, nombre en la consola].
const BOTONES := {
	"gb": [[A, "A"], [B, "B"], [SELECT, "Select"], [START, "Start"]],
	"gba": [[A, "A"], [B, "B"], [L, "L"], [R, "R"], [SELECT, "Select"], [START, "Start"]],
	"nes": [[A, "A"], [B, "B"], [SELECT, "Select"], [START, "Start"]],
	"snes": [[A, "A"], [B, "B"], [X, "X"], [Y, "Y"], [L, "L"], [R, "R"], [SELECT, "Select"], [START, "Start"]],
	"md": [[Y, "A"], [B, "B"], [A, "C"], [X, "Mode"], [START, "Start"]],
	"ms": [[B, "1"], [A, "2"], [START, "Pause"]],
	"gg": [[B, "1"], [A, "2"], [START, "Start"]],
	"pce": [[B, "II"], [A, "I"], [SELECT, "Select"], [START, "Run"]],
	"ps1": [[B, "✕"], [A, "○"], [Y, "□"], [X, "△"], [L, "L1"], [R, "R1"], [L2, "L2"], [R2, "R2"],
		[SELECT, "Select"], [START, "Start"]],
	"ps2": [[B, "✕"], [A, "○"], [Y, "□"], [X, "△"], [L, "L1"], [R, "R1"], [L2, "L2"], [R2, "R2"],
		[L3, "L3"], [R3, "R3"], [SELECT, "Select"], [START, "Start"]],
	"psp": [[B, "✕"], [A, "○"], [Y, "□"], [X, "△"], [L, "L"], [R, "R"], [SELECT, "Select"], [START, "Start"]],
	# GameCube con los nombres de su mando (así los coloca Dolphin: A abajo, B a la izquierda, Z en R1).
	"gc": [[B, "A"], [Y, "B"], [A, "X"], [X, "Y"], [R, "Z"], [L2, "L"], [R2, "R"], [START, "Start"]],
	# Wii y Wii U (mando clásico) por posición: cada núcleo coloca ahí los botones de su consola.
	"moderno": [[B, "Botón inferior"], [A, "Botón derecho"], [Y, "Botón izquierdo"], [X, "Botón superior"], [L, "L1"], [R, "R1"],
		[L2, "L2"], [R2, "R2"], [L3, "L3"], [R3, "R3"], [SELECT, "Select"], [START, "Start"]],
	"n64": [[B, "A"], [Y, "B"], [L2, "Z"], [L, "L"], [R, "R"], [START, "Start"]],
	"nds": [[A, "A"], [B, "B"], [X, "X"], [Y, "Y"], [L, "L"], [R, "R"], [SELECT, "Select"], [START, "Start"]],
	"3ds": [[A, "A"], [B, "B"], [X, "X"], [Y, "Y"], [L, "L"], [R, "R"], [L2, "ZL"], [R2, "ZR"], [SELECT, "Select"], [START, "Start"]],
	"dc": [[B, "A"], [A, "B"], [Y, "X"], [X, "Y"], [L2, "L"], [R2, "R"], [START, "Start"]],
	"saturn": [[Y, "A"], [B, "B"], [A, "C"], [X, "X"], [L, "Y"], [R, "Z"], [L2, "L"], [R2, "R"], [START, "Start"]],
	"neogeo": [[B, "A"], [A, "B"], [Y, "C"], [X, "D"], [SELECT, "Moneda"], [START, "Start"]],
	"arcade": [[B, "1"], [A, "2"], [Y, "3"], [X, "4"], [L, "5"], [R, "6"], [SELECT, "Moneda"], [START, "Start"]],
	# Stick izquierdo = W A S D, stick derecho = ratón y cruceta = flechas (fijos); el resto, editable.
	"pc": [[PC_ESPACIO, "Espacio"], [PC_CTRL, "Ctrl"], [PC_E, "E"], [PC_R, "R"], [PC_Q, "Q"], [PC_F, "F"],
		[PC_SHIFT, "Shift"], [PC_TAB, "Tab"], [PC_ESC, "Esc"], [PC_INTRO, "Intro"], [PC_CLIC, "Clic izquierdo"],
		[PC_CLIC_DER, "Clic derecho"], [PC_RUEDA_ARRIBA, "Rueda arriba"], [PC_RUEDA_ABAJO, "Rueda abajo"], [PC_LATERAL, "Botón lateral"]],
}
## Botones editables de un esquema: los de la consola y, al final, «Captura».
static func botones_esquema(esquema: String) -> Array:
	if esquema == "pc":
		return BOTONES.pc
	return BOTONES.get(esquema, BOTONES.snes) + [[CAPTURA, "Captura"]]


## Botón de captura por defecto según el mando: Share (Xbox), Capture (Switch) y el panel táctil
## en PlayStation (su Create hace de Select en los juegos de PS1/PS2).
static func boton_captura(tipo: String) -> int:
	return JOY_BUTTON_TOUCHPAD if tipo == "playstation" else JOY_BUTTON_MISC1


## Sistemas con sticks analógicos: el stick derecho va al juego (no a avance rápido / rebobinar).
const ANALOGICOS := ["ps2", "gc", "wii", "psp", "n64", "3ds", "dc", "wiiu", "ps3", "ps4", "xbox", "xbox360"]
## Pantalla táctil (DS, 3DS): ratón, o stick derecho para el cursor y clic del stick derecho para tocar.
const TACTILES := ["nds", "3ds"]
const CRUCETA := {
	JOY_BUTTON_DPAD_UP: ARRIBA, JOY_BUTTON_DPAD_DOWN: ABAJO,
	JOY_BUTTON_DPAD_LEFT: IZQUIERDA, JOY_BUTTON_DPAD_RIGHT: DERECHA,
}

static var dispositivo_activo := -1
static var tipo_activo := "xbox"


## Tipo de mando por nombre e identificador (fabricante en el GUID de SDL).
static func tipo_de(dispositivo: int) -> String:
	# Elegido a mano en Mandos (para los que se detectan mal: 8BitDo, mandos genéricos…).
	var forzado = Config.obtener(["interfaz", "tipos_mando", Input.get_joy_guid(dispositivo)], "")
	if str(forzado) in TIPOS:
		return str(forzado)
	return tipo_detectado(dispositivo)


static func tipo_detectado(dispositivo: int) -> String:
	var nombre := Input.get_joy_name(dispositivo).to_lower()
	var guid := Input.get_joy_guid(dispositivo).to_lower()
	if nombre.contains("steam deck") or guid.contains("de28") and nombre.contains("deck"):
		return "deck"
	if nombre.contains("xbox") or nombre.contains("xinput") or guid.contains("5e04"):
		return "xbox"
	if nombre.contains("playstation") or nombre.contains("dualsense") or nombre.contains("dualshock") \
			or nombre.contains("ps4") or nombre.contains("ps5") or guid.contains("4c05"):
		return "playstation"
	if nombre.contains("nintendo") or nombre.contains("pro controller") or nombre.contains("joy-con") \
			or guid.contains("7e05"):
		return "nintendo"
	return "generico"


## Cambia el tipo de un mando a mano (rota entre los tipos; vuelve a «automático» al dar la vuelta).
static func cambiar_tipo(dispositivo: int) -> String:
	var guid := Input.get_joy_guid(dispositivo)
	var tipos = Config.obtener(["interfaz", "tipos_mando"], {})
	if typeof(tipos) != TYPE_DICTIONARY:
		tipos = {}
	var actual := str(tipos.get(guid, ""))
	var orden := [""] + TIPOS
	# "" = automático; se salta el tipo que ya se detecta solo (sería lo mismo que automático).
	var i := orden.find(actual)
	var siguiente := ""
	for k in orden.size():
		i = wrapi(i + 1, 0, orden.size())
		siguiente = orden[i]
		if siguiente == "" or siguiente != tipo_detectado(dispositivo):
			break
	if siguiente == "":
		tipos.erase(guid)
	else:
		tipos[guid] = siguiente
	Config.poner(["interfaz", "tipos_mando"], tipos)
	Config.guardar()
	if dispositivo == dispositivo_activo:
		tipo_activo = tipo_de(dispositivo)
	return siguiente


## Lo llama la App con cada pulsación de mando; devuelve true si ha cambiado el tipo.
static func notar_uso(dispositivo: int) -> bool:
	if dispositivo == dispositivo_activo:
		return false
	dispositivo_activo = dispositivo
	var t := tipo_de(dispositivo)
	var cambio := t != tipo_activo
	tipo_activo = t
	return cambio


static func etiqueta(logico: String, tipo := "") -> String:
	if tipo == "":
		tipo = tipo_activo
	return ETIQUETAS.get(tipo, {}).get(logico, logico)


## Color del círculo de la pista: los colores de letra solo en Xbox, Deck y genéricos.
static func color(logico: String, tipo := "") -> Color:
	if tipo == "":
		tipo = tipo_activo
	if tipo in ["playstation", "nintendo"]:
		return Tema.oscuro_neutro()
	return COLORES_XBOX.get(logico, Tema.oscuro_neutro())


static func etiqueta_boton(boton: int, tipo := "") -> String:
	return etiqueta(LOGICO.get(boton, "?%d" % boton), tipo)


# ---------- Perfiles del juego integrado ----------

## Perfil por defecto: Ajustes → «Botones» (por letra o por posición). En Nintendo «por letra»
## equivale a «por posición» de los demás (su A está a la derecha).
static func perfil_por_defecto(esquema: String, tipo: String) -> Dictionary:
	if esquema == "pc":
		return {JOY_BUTTON_A: PC_ESPACIO, JOY_BUTTON_B: PC_CTRL, JOY_BUTTON_X: PC_E, JOY_BUTTON_Y: PC_R,
			JOY_BUTTON_BACK: PC_TAB, JOY_BUTTON_START: PC_ESC, GATILLO_DER: PC_CLIC, GATILLO_IZQ: PC_CLIC_DER,
			JOY_BUTTON_LEFT_SHOULDER: PC_RUEDA_ARRIBA, JOY_BUTTON_RIGHT_SHOULDER: PC_RUEDA_ABAJO,
			JOY_BUTTON_LEFT_STICK: PC_SHIFT, JOY_BUTTON_RIGHT_STICK: PC_LATERAL}
	var estilo := str(Config.obtener(["interfaz", "botones"], "letra"))
	if tipo == "nintendo":
		estilo = "posicion" if estilo == "letra" else "letra"
	var m := {}
	if esquema in ["ms", "gg", "pce"]:
		# Dos botones numerados (1/2, II/I): por posición, el de abajo es el primero.
		m = {JOY_BUTTON_A: B, JOY_BUTTON_B: A, JOY_BUTTON_X: B, JOY_BUTTON_Y: A}
	elif esquema == "n64":
		m = {JOY_BUTTON_A: B, JOY_BUTTON_X: Y, JOY_BUTTON_B: B, JOY_BUTTON_Y: Y, GATILLO_IZQ: L2, GATILLO_DER: L2}
	elif esquema in ["nds", "3ds"]:
		m = {JOY_BUTTON_A: A, JOY_BUTTON_B: B, JOY_BUTTON_X: X, JOY_BUTTON_Y: Y} if estilo == "letra" \
			else {JOY_BUTTON_A: B, JOY_BUTTON_B: A, JOY_BUTTON_X: Y, JOY_BUTTON_Y: X}
		if esquema == "3ds":
			m[GATILLO_IZQ] = L2
			m[GATILLO_DER] = R2
	elif esquema in ["dc", "neogeo", "arcade"]:
		m = {JOY_BUTTON_A: B, JOY_BUTTON_B: A, JOY_BUTTON_X: Y, JOY_BUTTON_Y: X}
		if esquema == "dc":
			m[GATILLO_IZQ] = L2
			m[GATILLO_DER] = R2
	elif esquema == "saturn":
		m = {JOY_BUTTON_X: Y, JOY_BUTTON_A: B, JOY_BUTTON_B: A, JOY_BUTTON_Y: X, GATILLO_IZQ: L2, GATILLO_DER: R2}
	elif esquema in ["ps1", "ps2", "psp", "moderno", "gc"]:
		m = {JOY_BUTTON_A: B, JOY_BUTTON_B: A, JOY_BUTTON_X: Y, JOY_BUTTON_Y: X}
		if esquema != "psp":
			m[GATILLO_IZQ] = L2
			m[GATILLO_DER] = R2
		if esquema in ["ps2", "moderno"]:
			m[JOY_BUTTON_LEFT_STICK] = L3
			m[JOY_BUTTON_RIGHT_STICK] = R3
	elif esquema == "md":
		m = {JOY_BUTTON_X: Y, JOY_BUTTON_A: B, JOY_BUTTON_B: A, JOY_BUTTON_Y: X}
	elif esquema == "snes":
		m = {JOY_BUTTON_A: A, JOY_BUTTON_B: B, JOY_BUTTON_X: X, JOY_BUTTON_Y: Y} if estilo == "letra" \
			else {JOY_BUTTON_A: B, JOY_BUTTON_B: A, JOY_BUTTON_X: Y, JOY_BUTTON_Y: X}
	else:
		m = {JOY_BUTTON_A: A, JOY_BUTTON_B: B, JOY_BUTTON_X: B, JOY_BUTTON_Y: A} if estilo == "letra" \
			else {JOY_BUTTON_A: B, JOY_BUTTON_B: A, JOY_BUTTON_X: B, JOY_BUTTON_Y: A}
	if esquema in ["gba", "snes", "ps1", "ps2", "psp", "moderno", "gc", "n64", "nds", "3ds", "saturn", "arcade"]:
		m[JOY_BUTTON_LEFT_SHOULDER] = L
		m[JOY_BUTTON_RIGHT_SHOULDER] = R
	if esquema not in ["md", "ms", "gg", "n64", "dc", "saturn", "gc"]:
		m[JOY_BUTTON_BACK] = SELECT
	m[JOY_BUTTON_START] = START
	m[boton_captura(tipo)] = CAPTURA
	return m


## Perfil en uso (guardado o por defecto): botón de Godot → botón libretro (sin la cruceta).
static func perfil(esquema: String, tipo: String) -> Dictionary:
	var guardado = Perfiles.obtener(["mandos", esquema, tipo], null)
	if typeof(guardado) != TYPE_DICTIONARY or guardado.is_empty():
		return perfil_por_defecto(esquema, tipo)
	var m := {}
	for k in guardado:
		m[int(k)] = int(guardado[k])
	# Perfiles guardados antes de existir «Captura»: se le pone la de por defecto si está libre.
	if not CAPTURA in m.values() and not m.has(boton_captura(tipo)):
		m[boton_captura(tipo)] = CAPTURA
	return m


## Mapa completo para el juego (perfil + cruceta).
static func mapa(sistema_id: String, tipo: String) -> Dictionary:
	var m := perfil(ESQUEMA_DE.get(sistema_id, "snes"), tipo)
	m.merge(CRUCETA)
	return m


## Asigna el botón físico `boton` al botón de consola `retro`. Los botones que tenían `retro` pasan a
## hacer lo que hacía `boton` (intercambio), para que no quede ninguno sin uso.
static func asignar(esquema: String, tipo: String, retro: int, boton: int) -> void:
	var m := perfil(esquema, tipo)
	var anterior = m.get(boton)
	for k in m.keys():
		if m[k] == retro and k != boton:
			if anterior != null:
				m[k] = anterior
			else:
				m.erase(k)
	m[boton] = retro
	var guardar := {}
	for k in m:
		guardar[str(k)] = m[k]
	Perfiles.poner(["mandos", esquema, tipo], guardar)


static func restaurar(esquema: String, tipo: String) -> void:
	if Perfiles.obtener(["mandos", esquema, tipo], null) != null:
		Perfiles.poner(["mandos", esquema, tipo], null)


## Botones físicos asignados a un botón de la consola (para dibujarlos en el esquema).
static func botones_de(esquema: String, tipo: String, retro: int) -> Array:
	var res := []
	var m := perfil(esquema, tipo)
	for k in m:
		if m[k] == retro:
			res.append(k)
	res.sort()
	return res
