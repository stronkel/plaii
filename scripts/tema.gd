class_name Tema
extends RefCounted
## Identidad visual de Plaii: tema claro, tarjetas blancas redondeadas con sombra suave,
## acento violeta-azul. Todo el estilo sale de aquí para poder ofrecer temas en la fase 2.

const FONDO := Color("#eef1f7")
const PUNTOS := Color("#d8dde8")
const SUPERFICIE := Color("#ffffff")
const SUPERFICIE_2 := Color("#f6f7fb")
const TEXTO := Color("#2b3140")
const TEXTO_SUAVE := Color("#7b8396")
const TEXTO_TENUE := Color("#a3aaba")
const ACENTO := Color("#6d6af5")
const ACENTO_2 := Color("#2fb8e6")
const FAVORITO := Color("#ffb938")
const ERROR := Color("#e5484d")
const OK := Color("#2fa36b")
const SOMBRA := Color(0.16, 0.2, 0.32, 0.14)

const RADIO := 18

## Colores de los sistemas (insignias propias, sin logos de marcas).
const COLORES_SISTEMA := {
	"gba": Color("#7b61ff"), "gb": Color("#6c8a3a"), "gbc": Color("#c2448f"), "nds": Color("#8a94a6"),
	"snes": Color("#a256e0"), "nes": Color("#d64545"), "n64": Color("#2fa36b"), "gc": Color("#5b4fd6"),
	"wii": Color("#38a9e0"), "psx": Color("#6b7384"), "ps2": Color("#2f56c9"), "psp": Color("#3a3f4b"),
	"md": Color("#2e2e2e"), "dc": Color("#f28c28"), "ms": Color("#3d5fa8"), "gg": Color("#1f9e8f"),
	"pce": Color("#e0662f"), "pcecd": Color("#c2522a"), "ps1": Color("#6b7384"),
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
	return {"md": "MD", "gbc": "GBC", "ms": "SMS", "pce": "PCE", "pcecd": "PCE CD", "ps1": "PS1", "wii": "Wii"}.get(id, id.to_upper())
