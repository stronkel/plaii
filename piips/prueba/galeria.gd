# Prueba: una imagen de frente y otra de espaldas de cada pieza del catálogo (Piip de pie, con pelo
# corto para los sombreros y con su calzado para los atuendos). Guarda user://galeria/<id>_<f|e>.webp
# Uso: ... res://piips/prueba/galeria.tscn -- tipo1 tipo2 ...
extends Node3D
const T := Vector2i(360, 440)

func _ready() -> void:
	OS.low_processor_usage_mode = false
	get_window().size = T
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://galeria"))
	var e := PiipEstudio.new(Color("#efe4d4"), Color("#e2d3be"), true)
	add_child(e)
	var cam := e.camara
	for tipo in OS.get_cmdline_user_args():
		for item: Dictionary in PiipCatalogo.de(tipo):
			var piezas: Array = (item.get("piezas", []) as Array).duplicate()
			if tipo == "atuendo" and not PiipCatalogo.por_id(item.id + "_calzado").is_empty():
				piezas.append(item.id + "_calzado")
			if tipo == "sombrero":
				piezas.append("pelo_pixie")
			var c := {"base": "plaii", "piezas": piezas}
			if tipo == "cabeza":
				c.cabeza = item.valor
			var p := Piip.new()
			add_child(p)
			await p.construir(c)
			for i in 2: await get_tree().process_frame
			var cerca := tipo in ["sombrero", "pelo", "accesorio", "cabeza"]
			var centro := Vector3(0, 1.45, 0) if cerca else Vector3(0, 0.95, 0)
			for lado in ["f", "e"]:
				p.rotation.y = 0.45 if lado == "f" else PI + 0.45
				cam.position = centro + Vector3(0, 0.12, 1).normalized() * (3.4 if cerca else 7.0)
				cam.look_at(centro)
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				var img := get_viewport().get_texture().get_image()
				img.save_webp(ProjectSettings.globalize_path("user://galeria/%s_%s.webp" % [item.id, lado]), true, 0.82)
			p.queue_free()
			await get_tree().process_frame
	get_tree().quit()
