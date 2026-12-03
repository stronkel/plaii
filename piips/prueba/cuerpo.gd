# Prueba: deslizadores de cuerpo (altura, peso, cabeza) con ropa. Guarda user://piips_cuerpo.png
extends Node3D
const T := Vector2i(260, 440)
const VARIANTES := [
	["Base", {}], ["Alto", {"altura": 1.0}], ["Bajito", {"altura": -1.0}],
	["Gordito", {"peso": 1.0}], ["Delgado", {"peso": -1.0}],
	["Cabeza grande", {"cabeza": 1.0}], ["Cabeza pequeña", {"cabeza": -1.0}], ["Cabeza ancha", {"cabeza_ancho": 1.0}],
]

func _ready() -> void:
	OS.low_processor_usage_mode = false
	get_window().size = T
	var e := PiipEstudio.new()
	add_child(e)
	var cam := e.camara
	var lam := Image.create(T.x * VARIANTES.size(), T.y * 2, false, Image.FORMAT_RGBA8)
	for c in VARIANTES.size():
		var p := Piip.new()
		add_child(p)
		await p.construir({"base": "plaii", "cuerpo": VARIANTES[c][1],
			"prendas": ["camiseta_amarilla", "peto_vaquero", "zapatillas_naranja"], "piezas": ["pelo_revuelto"]})
		for f in 2:
			await p.poner_postura(["pie", "saludo"][f])
			for i in 2: await get_tree().process_frame
			var centro := Vector3(0, 1.05, 0)
			cam.position = centro + Vector3(0.3, 0.25, 1.0).normalized() * 7.4
			cam.look_at(centro)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			lam.blit_rect(img, Rect2i(Vector2i.ZERO, T), Vector2i(c * T.x, f * T.y))
		p.queue_free()
		await get_tree().process_frame
	lam.save_png("user://piips_cuerpo.png")
	get_tree().quit()
