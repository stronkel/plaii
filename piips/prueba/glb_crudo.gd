# Prueba: un .glb tal cual sale de la IA (su material y textura), de frente y de espaldas.
# Uso: ... res://piips/prueba/glb_crudo.tscn -- /ruta/al.glb salida.png
extends Node3D
const T := Vector2i(600, 700)

func _ready() -> void:
	OS.low_processor_usage_mode = false
	get_window().size = T
	var a := OS.get_cmdline_user_args()
	var e := PiipEstudio.new(Color("#efe4d4"), Color("#efe4d4"), false)
	add_child(e)
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_file(a[0], st)
	var n := doc.generate_scene(st)
	add_child(n)
	var caja := AABB()
	var primera := true
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var c := mi.global_transform * mi.get_aabb()
		caja = c if primera else caja.merge(c)
		primera = false
		print("tris ", mi.mesh.get_faces().size() / 3)
		if OS.has_environment("SIN_TEXTURA"):
			var gris := StandardMaterial3D.new()
			gris.albedo_color = Color(0.8, 0.8, 0.8)
			gris.roughness = 0.5
			mi.material_override = gris
		var m := mi.mesh.surface_get_material(0)
		if m is BaseMaterial3D:
			var t: Texture2D = m.albedo_texture
			if t: print("textura ", t.get_width(), "x", t.get_height())
	# A la altura del Piip (unos 2 m), con los pies en el suelo.
	var k := 2.0 / caja.size.y
	n.scale = Vector3.ONE * k
	n.position = -Vector3(caja.get_center().x, caja.position.y, caja.get_center().z) * k
	caja = AABB(Vector3(-caja.size.x, 0, -caja.size.z) * k * 0.5, caja.size * k)
	var centro := caja.get_center()
	var lam := Image.create(T.x * 2, T.y, false, Image.FORMAT_RGBA8)
	for lado in 2:
		rotation.y = 0.0
		var d := Vector3(0, 0.05, 1 if lado == 0 else -1).normalized()
		var cerca := float(OS.get_environment("CERCA")) if OS.has_environment("CERCA") else 0.0
		var mira := centro + Vector3(0, caja.size.y * 0.3, 0) * signf(cerca)
		e.camara.position = mira + d * caja.size.y * (3.4 - cerca)
		e.camara.look_at(mira)
		continue_mira(e, mira)
		for i in 3: await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		lam.blit_rect(img, Rect2i(Vector2i.ZERO, T), Vector2i(lado * T.x, 0))
	lam.save_png(a[1])
	get_tree().quit()


func continue_mira(e: PiipEstudio, mira: Vector3) -> void:
	e.camara.look_at(mira)
