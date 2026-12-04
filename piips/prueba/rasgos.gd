# Prueba: hoja con todos los rasgos de la cara (ojos, cejas, bocas, mejillas) y las pegatinas.
# Guarda user://piips_rasgos.png
extends Node2D
const C := 150
const COLS := 8

func _ready() -> void:
	OS.low_processor_usage_mode = false
	var filas := [
		PiipCaraDibujo.OJOS.map(func(o): return {"ojos": o}),
		PiipCaraDibujo.CEJAS.map(func(o): return {"cejas": o}),
		PiipCaraDibujo.BOCAS.map(func(o): return {"boca": o}),
		PiipCaraDibujo.MEJILLAS.map(func(o): return {"mejillas": o}),
		PiipCaraDibujo.PEGATINAS.map(func(o): return {"pegatinas": [{"id": o, "x": 0.5, "y": 0.5, "escala": 3.0}], "ojos": "-", "boca": "-", "cejas": "ninguna", "mejillas": "ninguna"}),
		[{"ojos": "grandes", "color_ojos": "#7a4a2a"}, {"ojos": "almendra", "color_ojos": "#3aa36b"}, {"ojos": "gato", "color_ojos": "#e0a020"},
		 {"ojos": "brillantes", "color_ojos": "#8a5cf0"}, {"ojos": "estrellas", "color_ojos": "#e85d75"}, {"ojos": "brillo", "piel": "#4a2c1d"}],
	]
	var celdas: Array = []
	for f in filas:
		celdas.append_array(f)
		while celdas.size() % COLS != 0:
			celdas.append(null)
	var nf := celdas.size() / COLS
	get_window().size = Vector2i(C * COLS, C * nf)
	for i in celdas.size():
		var x := i % COLS
		var y := i / COLS
		if celdas[i] == null:
			continue
		if true:
			var r: Dictionary = celdas[i]
			var fondo := ColorRect.new()
			fondo.color = Color(r.get("piel", "#efc09c"))
			fondo.position = Vector2(x * C + 2, y * C + 2)
			fondo.size = Vector2(C - 4, C - 4)
			add_child(fondo)
			var d := PiipCaraDibujo.new()
			for k in r:
				if k == "color_ojos":
					d.color_ojos = Color(r[k])
				elif k != "piel":
					d.set(k, r[k])
			if r.has("piel"):
				d.contorno = Color(1, 0.96, 0.9, 0.75)
			d.position = Vector2(x * C, y * C)
			d.scale = Vector2.ONE * C / 512.0
			add_child(d)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://piips_rasgos.png")
	get_tree().quit()
