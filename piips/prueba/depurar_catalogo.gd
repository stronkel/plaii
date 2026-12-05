# Prueba: modelos encajados con la pieza en rojo y la base en azul translúcido. Guarda user://piips_depurar.png
extends Node3D
const T := Vector2i(260, 300)

func _ready() -> void:
	OS.low_processor_usage_mode = false
	get_window().size = T
	var ids := OS.get_cmdline_user_args()
	var e := PiipEstudio.new(Color("#202020"), Color("#202020"), false)
	var atras := OS.has_environment("ATRAS")
	add_child(e)
	var cam := e.camara
	var base: Node3D = load("res://piips/fuentes/plaii/piip_base_rig.scn").instantiate()
	add_child(base)
	var mb := StandardMaterial3D.new()
	mb.albedo_color = Color(0.2, 0.5, 1.0, 0.25)
	mb.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for mi: MeshInstance3D in base.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = mb
	var lam := Image.create(T.x * 2, T.y * ids.size(), false, Image.FORMAT_RGBA8)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for f in ids.size():
		var mi := MeshInstance3D.new()
		mi.mesh = load("user://depurar/" + ids[f] + ".res")
		mi.material_override = mat
		add_child(mi)
		for c in 2:
			var dir := [Vector3(0.25, 0.1, 1), Vector3(1, 0.1, -0.35)][c] as Vector3
			var centro := Vector3(0, 1.0, 0)
			if atras:
				dir = [Vector3(0.3, 0.2, -1), Vector3(-0.5, 0.6, -1)][c]
				centro = Vector3(0, 1.5, 0)
			if OS.has_environment("CARA"):
				dir = [Vector3(0.15, 0.05, 1), Vector3(1, 0.05, 0.25)][c]
				centro = Vector3(0, 1.42, 0.3)
			cam.position = centro + dir.normalized() * (0.75 if OS.has_environment("CARA") else 2.4 if atras else 4.6)
			cam.look_at(centro)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			lam.blit_rect(img, Rect2i(Vector2i.ZERO, T), Vector2i(c * T.x, f * T.y))
		mi.queue_free()
	lam.save_png("user://piips_depurar.png")
	get_tree().quit()
