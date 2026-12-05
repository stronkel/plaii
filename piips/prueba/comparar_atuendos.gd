# Prueba: varios atuendos puestos en el Piip, de frente y de espaldas, uno al lado del otro.
# Uso: ... res://piips/prueba/comparar_atuendos.tscn -- id1,id2,... salida.png [distancia]
extends Node3D
const T := Vector2i(460, 620)

func _ready() -> void:
	OS.low_processor_usage_mode = false
	get_window().size = T
	var a := OS.get_cmdline_user_args()
	var ids := a[0].split(",")
	var dist := float(a[2]) if a.size() > 2 else 6.0
	var e := PiipEstudio.new(Color("#efe4d4"), Color("#e2d3be"), true)
	add_child(e)
	var lam := Image.create(T.x * 2 * ids.size(), T.y, false, Image.FORMAT_RGBA8)
	for k in ids.size():
		var piezas := [] if ids[k] == "nada" else [ids[k]]
		if ids[k] != "nada" and ResourceLoader.exists("res://piips/piezas/%s_calzado.res" % ids[k]):
			piezas.append(ids[k] + "_calzado")
		var p := Piip.new()
		add_child(p)
		await p.construir({"base": "plaii", "piezas": piezas})
		for i in 3: await get_tree().process_frame
		for lado in 2:
			p.rotation.y = (0.3 if lado == 0 else PI + 0.3) if not OS.has_environment("LADO") else (0.3 if lado == 0 else 1.3)
			var centro := Vector3(0, float(OS.get_environment("ALTO")) if OS.has_environment("ALTO") else 1.0, 0)
			e.camara.position = centro + Vector3(0, 0.12, 1).normalized() * dist
			e.camara.look_at(centro)
			for i in 3: await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			lam.blit_rect(img, Rect2i(Vector2i.ZERO, T), Vector2i((k * 2 + lado) * T.x, 0))
		p.queue_free()
		await get_tree().process_frame
	lam.save_png(a[1])
	get_tree().quit()
