# Prueba: primer plano de «gordito» sin ropa, con ropa y con pelo.
extends Node3D
const T := Vector2i(360, 360)
func _ready() -> void:
	OS.low_processor_usage_mode = false
	get_window().size = T
	var e := PiipEstudio.new()
	add_child(e)
	var cam := e.camara
	var combos := [{}, {"prendas": ["camiseta_amarilla", "peto_vaquero"]}, {"piezas": ["pelo_revuelto"]}]
	var lam := Image.create(T.x * 3, T.y, false, Image.FORMAT_RGBA8)
	for c in 3:
		var p := Piip.new()
		add_child(p)
		await p.construir(combos[c].merged({"base": "plaii", "cuerpo": {"peso": 1.0}}))
		for i in 3: await get_tree().process_frame
		var centro := Vector3(0, 1.3, 0)
		cam.position = centro + Vector3(0.3, 0.2, 1.0).normalized() * 4.5
		cam.look_at(centro)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		lam.blit_rect(img, Rect2i(Vector2i.ZERO, T), Vector2i(c * T.x, 0))
		p.queue_free()
		await get_tree().process_frame
	lam.save_png("user://piips_gordito.png")
	get_tree().quit()
