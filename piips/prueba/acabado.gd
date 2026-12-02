# Prueba: antes y después del acabado de juguete (normales suaves, sin nariz, colores lisos, luz envolvente).
# Guarda user://piips_acabado.png
extends Node3D

const CELDA := Vector2i(340, 460)
const FILAS := [
	{"base": "kaykit", "cuerpo": "Rogue", "cabeza": "Rogue", "colores": {"pelo": "#7a3b1f"}},
	{"base": "kaykit", "cuerpo": "Barbarian", "cabeza": "Mage", "colores": {"piel": "#c98a62", "pelo": "#2a2230"}},
]
const COLUMNAS := [[false, "pie"], [true, "pie"], [true, "saludo"], [true, "trofeo"]]

var cam: Camera3D


func _ready() -> void:
	OS.low_processor_usage_mode = false
	get_window().size = CELDA
	_escenario()
	var lamina := Image.create(CELDA.x * COLUMNAS.size(), CELDA.y * FILAS.size(), false, Image.FORMAT_RGBA8)
	for f in FILAS.size():
		for c in COLUMNAS.size():
			var p := Piip.new()
			add_child(p)
			await p.construir(FILAS[f].merged({"juguete": COLUMNAS[c][0], "postura": COLUMNAS[c][1]}))
			var alto := 2.3
			var centro := Vector3(0, alto * 0.5, 0)
			cam.position = centro + Vector3(0.3, 0.38, 1.0).normalized() * alto * 3.3
			cam.look_at(centro)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			lamina.blit_rect(img, Rect2i(Vector2i.ZERO, CELDA), Vector2i(c * CELDA.x, f * CELDA.y))
			p.queue_free()
			await get_tree().process_frame
	lamina.save_png("user://piips_acabado.png")
	get_tree().quit()


func _escenario() -> void:
	var e := PiipEstudio.new()
	add_child(e)
	cam = e.camara
