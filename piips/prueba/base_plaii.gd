# Prueba: el Piip base de Plaii (modelo de Antonio con esqueleto de KayKit) en las 7 posturas,
# con cara y sin ella, y de lado. Guarda user://piips_base_plaii.png
extends Node3D

const CELDA := Vector2i(300, 440)
var cam: Camera3D


func _ready() -> void:
	OS.low_processor_usage_mode = false
	get_window().size = CELDA
	var e := PiipEstudio.new()
	add_child(e)
	cam = e.camara
	var n := Piip.POSTURAS.size()
	var lamina := Image.create(CELDA.x * n, CELDA.y * 2, false, Image.FORMAT_RGBA8)
	var p := Piip.new()
	add_child(p)
	await p.construir({"base": "plaii"})
	for fila in 2:
		for k in n:
			await p.poner_postura(Piip.POSTURAS[k])
			var dir := Vector3(0.3, 0.32, 1.0) if fila == 0 else Vector3(1.0, 0.25, 0.25)
			var centro := Vector3(0, 1.0, 0)
			cam.position = centro + dir.normalized() * 7.0
			cam.look_at(centro)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			lamina.blit_rect(img, Rect2i(Vector2i.ZERO, CELDA), Vector2i(k * CELDA.x, fila * CELDA.y))
	lamina.save_png("user://piips_base_plaii.png")
	get_tree().quit()
