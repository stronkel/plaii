# Prueba: las cabezas intercambiables, solas, con pelo y con sombrero. Guarda user://piips_cabezas.png
extends Node3D
const T := Vector2i(200, 230)
const CABEZAS := ["", "cabeza_alargado", "cabeza_corazon", "cabeza_cuadrada", "cabeza_diamante", "cabeza_mofletuda", "cabeza_pera", "cabeza_redondita"]
const EXTRAS := [[], ["pelo_bob"], ["pelo_spiky", "sombrero_boina"], [], []]
const VISTAS := [Vector3(0.25, 0.05, 1), Vector3(0.25, 0.05, 1), Vector3(0.25, 0.05, 1), Vector3(1, 0, 0), Vector3(0.3, -0.5, 1)]

func _ready() -> void:
	OS.low_processor_usage_mode = false
	get_window().size = T
	var e := PiipEstudio.new(Color("#efe4d4"), Color("#efe4d4"), false)
	add_child(e)
	var cam := e.camara
	var lam := Image.create(T.x * CABEZAS.size(), T.y * EXTRAS.size(), false, Image.FORMAT_RGBA8)
	for c in CABEZAS.size():
		for f in EXTRAS.size():
			var p := Piip.new()
			add_child(p)
			await p.construir({"base": "plaii", "cabeza": CABEZAS[c], "piezas": EXTRAS[f]})
			for i in 2: await get_tree().process_frame
			var centro := Vector3(0, 1.45, 0)
			cam.position = centro + (VISTAS[f] as Vector3).normalized() * 2.6
			cam.look_at(centro)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			lam.blit_rect(img, Rect2i(Vector2i.ZERO, T), Vector2i(c * T.x, f * T.y))
			p.queue_free()
			await get_tree().process_frame
	lam.save_png("user://piips_cabezas.png")
	get_tree().quit()
