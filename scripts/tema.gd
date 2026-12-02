class_name Tema
extends RefCounted
## Identidad visual de Plaii: tema claro, tarjetas blancas redondeadas con sombra suave,
## acento violeta-azul. Todo el estilo sale de aquí para poder ofrecer temas en la fase 2.

static var FONDO := Color("#eef1f7")
static var PUNTOS := Color("#d8dde8")
static var SUPERFICIE := Color("#ffffff")
static var SUPERFICIE_2 := Color("#f6f7fb")
static var TEXTO := Color("#2b3140")
static var TEXTO_SUAVE := Color("#7b8396")
static var TEXTO_TENUE := Color("#a3aaba")
static var ACENTO := Color("#6d6af5")
static var ACENTO_2 := Color("#2fb8e6")
const FAVORITO := Color("#ffb938")
const ERROR := Color("#e5484d")
const OK := Color("#2fa36b")
static var SOMBRA := Color(0.16, 0.2, 0.32, 0.14)

const RADIO := 18

## Temas de color (por perfil): fondo y superficies, y color de acento.
const PALETAS := {
	"claro": {"FONDO": "#eef1f7", "PUNTOS": "#d8dde8", "SUPERFICIE": "#ffffff", "SUPERFICIE_2": "#f6f7fb",
		"TEXTO": "#2b3140", "TEXTO_SUAVE": "#7b8396", "TEXTO_TENUE": "#a3aaba", "SOMBRA": Color(0.16, 0.2, 0.32, 0.14)},
	"oscuro": {"FONDO": "#14161c", "PUNTOS": "#22252e", "SUPERFICIE": "#23262f", "SUPERFICIE_2": "#2b2f3a",
		"TEXTO": "#eef0f5", "TEXTO_SUAVE": "#9aa2b5", "TEXTO_TENUE": "#6b7385", "SOMBRA": Color(0, 0, 0, 0.45)},
	"arena": {"FONDO": "#f4efe6", "PUNTOS": "#e2d9c8", "SUPERFICIE": "#fffdf8", "SUPERFICIE_2": "#f8f3ea",
		"TEXTO": "#3a3228", "TEXTO_SUAVE": "#8a7f70", "TEXTO_TENUE": "#b3a895", "SOMBRA": Color(0.3, 0.22, 0.1, 0.14)},
	"noche": {"FONDO": "#0f1830", "PUNTOS": "#1b2645", "SUPERFICIE": "#1a2442", "SUPERFICIE_2": "#22305a",
		"TEXTO": "#e8eeff", "TEXTO_SUAVE": "#97a4c8", "TEXTO_TENUE": "#64719a", "SOMBRA": Color(0, 0, 0.05, 0.5)},
}
const NOMBRES_PALETA := {"claro": "Claro", "oscuro": "Oscuro", "arena": "Arena", "noche": "Noche"}
const ACENTOS := {"violeta": ["#6d6af5", "#2fb8e6"], "azul": ["#2f7fe0", "#38c2d6"], "verde": ["#2fa36b", "#a3c93a"],
	"coral": ["#e5673f", "#f2b33d"], "rosa": ["#d4489a", "#8b6cf0"]}
const NOMBRES_ACENTO := {"violeta": "Violeta", "azul": "Azul", "verde": "Verde", "coral": "Coral", "rosa": "Rosa"}

static var paleta := "claro"


## Aplica el tema del perfil actual. Se llama antes de construir la interfaz.
static func aplicar(nombre: String, acento: String = "violeta") -> void:
	paleta = nombre if PALETAS.has(nombre) else "claro"
	var p: Dictionary = PALETAS[paleta]
	FONDO = Color(p.FONDO); PUNTOS = Color(p.PUNTOS); SUPERFICIE = Color(p.SUPERFICIE)
	SUPERFICIE_2 = Color(p.SUPERFICIE_2); TEXTO = Color(p.TEXTO); TEXTO_SUAVE = Color(p.TEXTO_SUAVE)
	TEXTO_TENUE = Color(p.TEXTO_TENUE); SOMBRA = p.SOMBRA
	var a: Array = ACENTOS.get(acento, ACENTOS.violeta)
	ACENTO = Color(a[0]); ACENTO_2 = Color(a[1])


## Fondo neutro oscuro para chips con texto blanco (botones sin color, avisos): visible en los dos temas.
static func oscuro_neutro() -> Color:
	return Color("#4a5164") if oscuro() else TEXTO


## Velo bajo las ventanas: oscurece en los dos temas.
static func velo() -> Color:
	return Color(0, 0, 0, 0.55) if oscuro() else Color(TEXTO, 0.35)


static func oscuro() -> bool:
	return paleta in ["oscuro", "noche"]

## Colores de los sistemas (insignias propias, sin logos de marcas).
const COLORES_SISTEMA := {
	"gba": Color("#7b61ff"), "gb": Color("#6c8a3a"), "gbc": Color("#c2448f"), "nds": Color("#8a94a6"),
	"snes": Color("#a256e0"), "nes": Color("#d64545"), "n64": Color("#2fa36b"), "gc": Color("#5b4fd6"),
	"wii": Color("#38a9e0"), "psx": Color("#6b7384"), "ps2": Color("#2f56c9"), "psp": Color("#3a3f4b"),
	"md": Color("#2e2e2e"), "dc": Color("#f28c28"), "ms": Color("#3d5fa8"), "gg": Color("#1f9e8f"),
	"pce": Color("#e0662f"), "pcecd": Color("#c2522a"), "ps1": Color("#6b7384"),
	"3ds": Color("#d0405a"), "wiiu": Color("#2b9fc9"), "switch": Color("#e2483d"), "saturn": Color("#4b5a9b"),
	"neogeo": Color("#c8a02c"), "arcade": Color("#9b3fc2"), "ps3": Color("#1f2533"), "ps4": Color("#1f4fd6"), "ps5": Color("#3b5bdb"),
	"xbox": Color("#2f9a2f"), "xbox360": Color("#5fbf2a"), "xboxone": Color("#1f8a3a"), "xboxseries": Color("#107c10"), "switch2": Color("#d61f3a"), "windows": Color("#2f7fe0"), "steam": Color("#1b2838"), "epic": Color("#2a2a2a"), "gog": Color("#86328a"),
}

static var _negrita: FontVariation


## Caja redondeada con sombra. borde > 0 dibuja un contorno del color indicado.
static func caja(color: Color = SUPERFICIE, radio: int = RADIO, sombra: int = 10, borde: int = 0,
		color_borde: Color = ACENTO, margen: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radio)
	s.shadow_color = SOMBRA
	s.shadow_size = sombra
	s.shadow_offset = Vector2(0, sombra / 3.0)
	s.set_border_width_all(borde)
	s.border_color = color_borde
	s.set_content_margin_all(margen)
	s.anti_aliasing = true
	return s


## Contorno de selección: borde de acento y halo del mismo color.
static func seleccion(radio: int = RADIO) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.set_corner_radius_all(radio + 4)
	s.set_border_width_all(5)
	s.border_color = ACENTO
	s.shadow_color = Color(ACENTO, 0.35)
	s.shadow_size = 14
	s.expand_margin_left = 6
	s.expand_margin_right = 6
	s.expand_margin_top = 6
	s.expand_margin_bottom = 6
	s.anti_aliasing = true
	return s


static func pildora(color: Color = SUPERFICIE, margen_h: int = 18, margen_v: int = 8) -> StyleBoxFlat:
	var s := caja(color, 40, 8)
	s.content_margin_left = margen_h
	s.content_margin_right = margen_h
	s.content_margin_top = margen_v
	s.content_margin_bottom = margen_v
	return s


static func negrita() -> FontVariation:
	if _negrita == null:
		_negrita = FontVariation.new()
		_negrita.base_font = ThemeDB.fallback_font
		_negrita.variation_embolden = 0.7
	return _negrita


static func etiqueta(tamano: int, color: Color = TEXTO, gruesa := false) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", tamano)
	l.add_theme_color_override("font_color", color)
	if gruesa:
		l.add_theme_font_override("font", negrita())
	return l


static func icono(nombre: String, tamano: int, color: Color = TEXTO) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://iconos/%s.svg" % nombre)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(tamano, tamano)
	t.modulate = color
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## Hace que un control responda al clic izquierdo (cursor de mano).
static func clicable(c: Control, al_pulsar: Callable) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	c.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			c.accept_event()
			al_pulsar.call())


static func color_sistema(id: String) -> Color:
	return COLORES_SISTEMA.get(id, ACENTO)


## Abreviatura para la insignia de un sistema («Game Boy Advance» → «GBA»).
static func sigla_sistema(id: String) -> String:
	return {"md": "MD", "gbc": "GBC", "ms": "SMS", "pce": "PCE", "pcecd": "PCE CD", "nds": "DS", "3ds": "3DS", "n64": "N64", "wiiu": "Wii U", "switch": "Switch", "switch2": "Switch 2",
		"ps4": "PS4", "ps5": "PS5", "xbox": "Xbox", "xbox360": "360", "xboxone": "One", "xboxseries": "Series",
		"saturn": "Saturn", "dc": "DC", "neogeo": "Neo Geo", "arcade": "Arcade", "windows": "Win", "steam": "Steam", "epic": "Epic", "gog": "GOG", "ps1": "PS1", "wii": "Wii"}.get(id, id.to_upper())
