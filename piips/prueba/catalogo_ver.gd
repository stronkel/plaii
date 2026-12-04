# Prueba: piezas del catálogo puestas sobre la base, de frente y de lado. Guarda user://piips_catalogo.png
# Uso: ... res://piips/prueba/catalogo_ver.tscn -- id1 id2 ...
extends Node3D
const T := Vector2i(240, 300)

func _ready() -> void:
	OS.low_processor_usage_mode = false
	get_window().size = T
	var ids := OS.get_cmdline_user_args()
	var e := PiipEstudio.new(Color("#ff00ff"), Color("#ff00ff"), false)
	add_child(e)
	var cam := e.camara
	var lam := Image.create(T.x * 2, T.y * ids.size(), false, Image.FORMAT_RGBA8)
	for f in ids.size():
		var p := Piip.new()
		add_child(p)
		await p.construir({"base": "plaii", "piezas": [ids[f]]})
		for i in 3: await get_tree().process_frame
		for c in 2:
			var dir := [Vector3(0.25, 0.1, 1), Vector3(1, 0.1, -0.35)][c] as Vector3
			var centro := Vector3(0, 1.0, 0)
			cam.position = centro + dir.normalized() * 4.6
			cam.look_at(centro)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			lam.blit_rect(img, Rect2i(Vector2i.ZERO, T), Vector2i(c * T.x, f * T.y))
		p.queue_free()
		await get_tree().process_frame
	lam.save_png("user://piips_catalogo.png")
	get_tree().quit()
