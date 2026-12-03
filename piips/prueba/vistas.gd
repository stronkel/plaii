# Prueba: vistas de frente, lado y arriba de unos .glb tal cual vienen. Guarda user://piips_vistas.png
extends Node3D
const ARCHIVOS := ["res://piips/fuentes/plaii/piezas/peto_vaquero.glb", "res://piips/fuentes/plaii/piezas/pelo_revuelto.glb", "res://piips/fuentes/plaii/piezas/gorro_lana.glb"]
const T := Vector2i(360, 360)

func _ready() -> void:
	OS.low_processor_usage_mode = false
	get_window().size = T
	var e := PiipEstudio.new(Color("#eceaf8"), Color.WHITE, false)
	add_child(e)
	var cam := e.camara
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.3
	var lam := Image.create(T.x * 3, T.y * ARCHIVOS.size(), false, Image.FORMAT_RGBA8)
	for f in ARCHIVOS.size():
		var m: Node3D = load(ARCHIVOS[f]).instantiate()
		add_child(m)
		for c in 3:
			var dir: Vector3 = [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0.001)][c]
			cam.position = dir * 5.0
			cam.look_at(Vector3.ZERO)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			lam.blit_rect(img, Rect2i(Vector2i.ZERO, T), Vector2i(c * T.x, f * T.y))
		m.queue_free()
		await get_tree().process_frame
	lam.save_png("user://piips_vistas.png")
	get_tree().quit()
