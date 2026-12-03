# Prueba: primer plano de la cabeza con pelo (frente, lado, espalda) y con pelo y gorro.
# Guarda user://piips_cabeza.png
extends Node3D
const T := Vector2i(340, 340)

func _ready() -> void:
	OS.low_processor_usage_mode = false
	get_window().size = T
	var e := PiipEstudio.new()
	add_child(e)
	var cam := e.camara
	var lam := Image.create(T.x * 4, T.y * 2, false, Image.FORMAT_RGBA8)
	for fila in 2:
		var p := Piip.new()
		add_child(p)
		await p.construir({"base": "plaii", "piezas": ["pelo_revuelto"] if fila == 0 else ["pelo_revuelto", "gorro_lana"]})
		for c in 4:
			var dir: Vector3 = [Vector3(0, 0.15, 1), Vector3(0.7, 0.2, 0.7), Vector3(1, 0.1, 0), Vector3(-0.3, 0.2, -1)][c]
			var centro := Vector3(0, 1.5, 0)
			cam.position = centro + dir.normalized() * 4.2
			cam.look_at(centro)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			lam.blit_rect(img, Rect2i(Vector2i.ZERO, T), Vector2i(c * T.x, fila * T.y))
		p.queue_free()
		await get_tree().process_frame
	lam.save_png("user://piips_cabeza.png")
	get_tree().quit()
