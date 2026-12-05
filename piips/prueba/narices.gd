# Prueba: cada nariz (filas) sobre varias cabezas (columnas), en tres cuartos y de perfil.
# Guarda user://piips_narices.png
# Uso: ... res://piips/prueba/narices.tscn [-- nariz1,nariz2 cabeza1,cabeza2]  («-» = cabeza de la base)
extends Node3D
const T := Vector2i(170, 170)

func _ready() -> void:
	OS.low_processor_usage_mode = false
	get_window().size = T
	var a := OS.get_cmdline_user_args()
	var filas: PackedStringArray = a[0].split(",") if a.size() > 0 else PackedStringArray(PiipCatalogo.de("nariz").map(func(i): return i.id))
	var cols: PackedStringArray = a[1].split(",") if a.size() > 1 else PackedStringArray(["-", "cabeza_redondita", "cabeza_alargado", "cabeza_mofletuda"])
	var e := PiipEstudio.new(Color("#efe4d4"), Color("#efe4d4"), false)
	add_child(e)
	var cam := e.camara
	var lam := Image.create(T.x * cols.size() * 2, T.y * filas.size(), false, Image.FORMAT_RGBA8)
	for f in filas.size():
		for c in cols.size():
			var p := Piip.new()
			add_child(p)
			var conf := {"base": "plaii", "piezas": [] if filas[f].begins_with("nada") else [filas[f]], "color_piel": "#e5ab82"}
			if cols[c] != "-":
				conf.cabeza = cols[c]
			await p.construir(conf)
			for i in 2: await get_tree().process_frame
			for lado in 2:
				# Encuadre según el hueso de la cabeza (la postura de reposo la gira un poco).
				var sk := p.esqueleto_de(p)
				var hc := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(p.base.huesos.cabeza))
				var rc := sk.global_transform * sk.get_bone_global_rest(sk.find_bone(p.base.huesos.cabeza))
				var t := hc * rc.affine_inverse()
				var centro := t * Vector3(0, 1.4, 0.3)
				var dir := t.basis * ((Vector3(0, 0.02, 1) if OS.has_environment("FRENTE") else Vector3(0.5, 0.05, 1)) if lado == 0 else Vector3(1, 0.02, 0.05))
				cam.position = centro + dir.normalized() * float(OS.get_environment("DIST") if OS.has_environment("DIST") else "1.1")
				cam.look_at(centro)
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				var img := get_viewport().get_texture().get_image()
				img.convert(Image.FORMAT_RGBA8)
				lam.blit_rect(img, Rect2i(Vector2i.ZERO, T), Vector2i((c * 2 + lado) * T.x, f * T.y))
			p.queue_free()
			await get_tree().process_frame
	lam.save_png("user://piips_narices.png")
	get_tree().quit()
