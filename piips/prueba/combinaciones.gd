# Prueba: cada sombrero o accesorio (filas) con varios peinados (columnas), de frente y en tres cuartos
# trasero. Guarda user://piips_combinaciones.png
# Uso: ... res://piips/prueba/combinaciones.tscn -- sombrero1,sombrero2 pelo1,pelo2
extends Node3D
const T := Vector2i(170, 190)

func _ready() -> void:
	OS.low_processor_usage_mode = false
	get_window().size = T
	var a := OS.get_cmdline_user_args()
	var filas := a[0].split(",")
	var cols := a[1].split(",")
	var e := PiipEstudio.new(Color("#efe4d4"), Color("#efe4d4"), false)
	add_child(e)
	var cam := e.camara
	var lam := Image.create(T.x * cols.size() * 2, T.y * filas.size(), false, Image.FORMAT_RGBA8)
	for f in filas.size():
		for c in cols.size():
			var p := Piip.new()
			add_child(p)
			var piezas: Array = [filas[f]]
			if cols[c] != "-":
				piezas.append(cols[c])
			await p.construir({"base": "plaii", "piezas": piezas})
			for i in 2: await get_tree().process_frame
			for lado in 2:
				p.rotation.y = 0.5 if lado == 0 else PI - 0.6
				var centro := Vector3(0, 1.55, 0)
				cam.position = centro + Vector3(0, 0.15, 1).normalized() * 3.1
				cam.look_at(centro)
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				var img := get_viewport().get_texture().get_image()
				img.convert(Image.FORMAT_RGBA8)
				lam.blit_rect(img, Rect2i(Vector2i.ZERO, T), Vector2i((c * 2 + lado) * T.x, f * T.y))
			p.queue_free()
			await get_tree().process_frame
	lam.save_png("user://piips_combinaciones.png")
	get_tree().quit()
