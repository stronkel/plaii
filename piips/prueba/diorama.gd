# Prueba: toma de diorama (rincón de habitación, cámara ortogonal a ~35°) para comparar con la referencia.
# Guarda user://piips_diorama.png
extends Node3D


func _ready() -> void:
	OS.low_processor_usage_mode = false
	get_window().size = Vector2i(1280, 720)
	var e := PiipEstudio.new(Color("#f3e9da"), Color("#e7c9a0"))
	add_child(e)
	e.sol.rotation_degrees = Vector3(-55, 25, 0)
	# Paredes del rincón (formas sencillas de Godot).
	for d in [[Vector3(0, 2, -2.5), Vector3(5, 4, 0.2), "#7fbdb6"], [Vector3(-2.5, 2, 0), Vector3(0.2, 4, 5), "#8cc6bf"],
			[Vector3(0, 0.05, 0), Vector3(5, 0.1, 5), "#d9b07e"], [Vector3(0.6, 0.06, 0.6), Vector3(2.2, 0.02, 1.6), "#f2b8a2"]]:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = d[1]
		m.mesh = b
		m.position = d[0]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(d[2])
		mat.roughness = 0.95
		m.material_override = mat
		add_child(m)
	var p := Piip.new()
	add_child(p)
	await p.construir({"base": "kaykit", "cuerpo": "Rogue", "cabeza": "Rogue", "colores": {"pelo": "#7a3b1f"}, "postura": "trofeo"})
	p.position = Vector3(0.4, 0.1, 0.4)
	p.rotation_degrees.y = 20
	var cam := e.camara
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 4.6
	cam.position = Vector3(6.0, 5.2, 6.0)
	cam.look_at(Vector3(0, 1.0, 0))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("user://piips_diorama.png")
	get_tree().quit()
