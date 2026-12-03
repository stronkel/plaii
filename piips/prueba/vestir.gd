# Prueba: combinaciones de ropa y piezas sobre la base de Plaii. Guarda user://piips_vestir.png
extends Node3D

const CELDA := Vector2i(320, 460)
const COMBOS := [
	{"prendas": ["camiseta_amarilla", "peto_vaquero", "zapatillas_naranja"], "piezas": ["pelo_revuelto"]},
	{"prendas": ["peto_vaquero", "zapatillas_naranja"], "piezas": ["gorro_lana"]},
	{"prendas": ["zapatillas_naranja"], "piezas": ["pelo_revuelto", "gorro_lana"]},
	{"prendas": ["camiseta_amarilla", "zapatillas_naranja"], "piezas": ["pelo_revuelto"]},
]
const POSES := ["pie", "victoria"]


func _ready() -> void:
	OS.low_processor_usage_mode = false
	get_window().size = CELDA
	var e := PiipEstudio.new()
	add_child(e)
	var cam := e.camara
	var lam := Image.create(CELDA.x * COMBOS.size(), CELDA.y * POSES.size(), false, Image.FORMAT_RGBA8)
	for c in COMBOS.size():
		var p := Piip.new()
		add_child(p)
		await p.construir(COMBOS[c].merged({"base": "plaii"}))
		for f in POSES.size():
			await p.poner_postura(POSES[f])
			var centro := Vector3(0, 1.0, 0)
			cam.position = centro + Vector3(0.35, 0.3, 1.0).normalized() * 6.6
			cam.look_at(centro)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			lam.blit_rect(img, Rect2i(Vector2i.ZERO, CELDA), Vector2i(c * CELDA.x, f * CELDA.y))
		p.queue_free()
		await get_tree().process_frame
	lam.save_png("user://piips_vestir.png")
	get_tree().quit()
