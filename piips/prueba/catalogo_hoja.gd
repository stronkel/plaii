# Prueba: hoja con todas las piezas del catálogo (de frente; los atuendos con su calzado).
# Guarda user://piips_hoja_<tipo>.png
extends Node3D
const T := Vector2i(170, 220)
const COLS := 9

func _ready() -> void:
	OS.low_processor_usage_mode = false
	get_window().size = T
	var cat: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://piips/piezas/catalogo.json"))
	var e := PiipEstudio.new(Color("#efe4d4"), Color("#efe4d4"), false)
	add_child(e)
	var cam := e.camara
	for tipo in OS.get_cmdline_user_args():
		var ids := cat.keys().filter(func(k): return cat[k].tipo == tipo)
		ids.sort()
		var filas := (ids.size() + COLS - 1) / COLS
		var lam := Image.create(T.x * COLS, T.y * filas, false, Image.FORMAT_RGBA8)
		lam.fill(Color.WHITE)
		for i in ids.size():
			var p := Piip.new()
			add_child(p)
			var piezas: Array = [ids[i]]
			if cat.has(ids[i] + "_calzado"):
				piezas.append(ids[i] + "_calzado")
			await p.construir({"base": "plaii", "piezas": piezas})
			for f in 2: await get_tree().process_frame
			var centro := Vector3(0, 1.6, 0) if tipo != "atuendo" else Vector3(0, 0.95, 0)
			cam.position = centro + Vector3(0.3, 0.12, 1).normalized() * (3.6 if tipo != "atuendo" else 4.8)
			cam.look_at(centro)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			lam.blit_rect(img, Rect2i(Vector2i.ZERO, T), Vector2i((i % COLS) * T.x, (i / COLS) * T.y))
			p.queue_free()
			await get_tree().process_frame
		lam.save_png("user://piips_hoja_" + tipo + ".png")
		print(tipo, ": ", ", ".join(ids))
	get_tree().quit()
