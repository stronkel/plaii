# Genera las miniaturas del editor de Piips (piips/piezas/miniaturas/<id>.webp, 160×160, fondo transparente):
# cada pieza del catálogo puesta sobre la base, encuadrada según su tipo, y los ojos y bocas de la cara.
# Uso (necesita pantalla): xvfb-run godot --path . res://piips/herramientas/miniaturas.tscn [-- id ...]
extends Node3D

const T := Vector2i(160, 160)
const SALIDA := "res://piips/piezas/miniaturas/"
const ENCUADRE := {  # tipo → [centro, dirección, distancia]
	"pelo": [Vector3(0, 1.52, 0), Vector3(0.45, 0.1, 1), 2.6],
	"sombrero": [Vector3(0, 1.58, 0), Vector3(0.45, 0.1, 1), 2.9],
	"accesorio": [Vector3(0, 1.48, 0), Vector3(0.45, 0.05, 1), 2.4],
	"cabeza": [Vector3(0, 1.45, 0), Vector3(0.45, 0.0, 1), 2.5],
	"atuendo": [Vector3(0, 0.62, 0), Vector3(0.3, 0.1, 1), 4.0],
	"calzado": [Vector3(0, 0.12, 0.03), Vector3(0.5, 0.55, 1), 1.9],
	"postura": [Vector3(0, 0.95, 0), Vector3(0.3, 0.12, 1), 5.2],
	"nariz": [Vector3(-0.08, 1.38, 0.3), Vector3(1, 0.1, 1.1), 1.7],
}


func _ready() -> void:
	OS.low_processor_usage_mode = false
	get_window().size = T
	get_viewport().transparent_bg = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SALIDA))
	var e := PiipEstudio.new(Color(0, 0, 0, 0), Color.WHITE, false)
	add_child(e)
	var env: Environment = (e.get_child(0) as WorldEnvironment).environment
	env.background_mode = Environment.BG_CLEAR_COLOR
	var cam := e.camara
	var solo := OS.get_cmdline_user_args()
	for item: Dictionary in PiipCatalogo.todas():
		if solo.size() > 0 and not item.id in solo:
			continue
		if item.tipo in ["ojos", "boca", "cejas", "mejillas", "color_ojos", "pegatina"]:
			continue
		var p := Piip.new()
		add_child(p)
		var c := {"base": "plaii", "piezas": item.get("piezas", [])}
		if item.tipo == "cabeza":
			c.cabeza = item.valor
		if item.tipo == "postura":
			c.postura = item.valor
			c.piezas = ["pelo_revuelto", "camiseta_amarilla", "peto_vaquero", "zapatillas_naranja"]
		await p.construir(c)
		for i in 2: await get_tree().process_frame
		var enc: Array = ENCUADRE[item.tipo]
		cam.position = (enc[0] as Vector3) + (enc[1] as Vector3).normalized() * float(enc[2])
		cam.look_at(enc[0])
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_webp(ProjectSettings.globalize_path(SALIDA + item.id + ".webp"), true, 0.85)
		p.queue_free()
		await get_tree().process_frame
	# Ojos y bocas: el dibujo de la cara, recortado.
	var vista := SubViewport.new()
	vista.size = Vector2i(512, 512)
	vista.transparent_bg = true
	vista.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vista)
	for item: Dictionary in PiipCatalogo.todas():
		if not item.tipo in ["ojos", "boca", "cejas", "mejillas", "pegatina"] or (solo.size() > 0 and not item.id in solo):
			continue
		var d := PiipCaraDibujo.new()
		d.ojos = item.valor if item.tipo == "ojos" else ("punto" if item.tipo == "cejas" else "ninguno")
		d.boca = item.valor if item.tipo == "boca" else "ninguna"
		d.mejillas = item.valor if item.tipo == "mejillas" else "ninguna"
		d.cejas = item.valor if item.tipo == "cejas" else ("arco" if item.tipo == "ojos" else "ninguna")
		d.color_ojos = Color("#3b6fd8")
		if item.tipo == "pegatina":
			d.ojos = "ninguno"
			d.cejas = "ninguna"
			d.pegatinas = [{"id": item.valor, "x": 0.5, "y": 0.5, "escala": 3.0}]
		vista.add_child(d)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := vista.get_texture().get_image()
		var zona := Rect2i(156, int(512 * d.altura_boca) - 60, 200, 120)
		if item.tipo in ["ojos", "cejas"]:
			zona = Rect2i(76, int(512 * d.altura_ojos) - 100, 360, 180)
		elif item.tipo == "pegatina":
			zona = Rect2i(146, 146, 220, 220)
		elif item.tipo == "mejillas":
			zona = Rect2i(30, int(512 * (d.altura_ojos + 0.15)) - 60, 452, 120)
		img = img.get_region(zona)
		img.resize(T.x, int(T.x * float(zona.size.y) / zona.size.x), Image.INTERPOLATE_LANCZOS)
		img.save_webp(ProjectSettings.globalize_path(SALIDA + item.id + ".webp"), true, 0.9)
		d.queue_free()
		await get_tree().process_frame
	get_tree().quit()
