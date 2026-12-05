# Prueba: nuca y cuello desde varios ángulos, con fondo magenta (para ver huecos).
# Guarda user://piips_cuello.png
extends Node3D
const T := Vector2i(300, 300)
const COMBOS := [
	{}, {"piezas": ["pelo_revuelto"]},
	{"prendas": ["camiseta_amarilla", "peto_vaquero"], "piezas": ["pelo_revuelto"]},
	{"prendas": ["camiseta_amarilla", "peto_vaquero"], "piezas": ["pelo_revuelto", "gorro_lana"]},
]
# [dirección, centro, distancia]; las dos últimas, de cerca y desde abajo hacia la nuca.
const VISTAS := [
	[Vector3(0, 0.1, -1), Vector3(0, 1.05, 0), 3.2], [Vector3(0.4, -0.35, -1), Vector3(0, 1.05, 0), 3.2],
	[Vector3(1, -0.2, -0.2), Vector3(0, 1.05, 0), 3.2], [Vector3(0.3, -0.4, 1), Vector3(0, 1.05, 0), 3.2],
	[Vector3(-0.2, -0.9, 0.4), Vector3(0, 1.05, 0), 3.2],
	[Vector3(0, -1, -0.5), Vector3(0, 1.2, -0.1), 1.3], [Vector3(0.5, -1, -0.35), Vector3(0, 1.2, -0.1), 1.3],
]

func _ready() -> void:
	OS.low_processor_usage_mode = false
	get_window().size = T
	var e := PiipEstudio.new(Color("#ff00ff"), Color("#ff00ff"), false)
	add_child(e)
	var cam := e.camara
	# Combinaciones a mano: -- cabeza_redondita+pelo_bob nada ...  («nada» = el Piip sin piezas)
	var combos: Array = COMBOS
	if OS.get_cmdline_user_args().size() > 0:
		combos = []
		for arg in OS.get_cmdline_user_args():
			var c := {"piezas": []}
			for id in arg.split("+"):
				if id.begins_with("cabeza_"):
					c.cabeza = id
				elif id != "nada":
					c.piezas.append(id)
			combos.append(c)
	var lam := Image.create(T.x * VISTAS.size(), T.y * combos.size(), false, Image.FORMAT_RGBA8)
	for f in combos.size():
		var p := Piip.new()
		add_child(p)
		await p.construir((combos[f] as Dictionary).merged({"base": "plaii"}))
		for i in 3: await get_tree().process_frame
		for c in VISTAS.size():
			var centro: Vector3 = VISTAS[c][1]
			cam.position = centro + (VISTAS[c][0] as Vector3).normalized() * float(VISTAS[c][2])
			cam.look_at(centro)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			lam.blit_rect(img, Rect2i(Vector2i.ZERO, T), Vector2i(c * T.x, f * T.y))
		p.queue_free()
		await get_tree().process_frame
	lam.save_png("user://piips_cuello.png")
	get_tree().quit()
