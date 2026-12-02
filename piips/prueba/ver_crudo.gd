# Prueba: renderiza los modelos tal cual vienen, de frente, a PNG (user://piips_crudo_*.png).
# Uso: godot --path . res://piips/prueba/ver_crudo.tscn
extends Node3D

const MODELOS := [
	"res://piips/fuentes/kaykit/Rogue.glb",
	"res://piips/fuentes/kaykit/Barbarian.glb",
	"res://piips/fuentes/kaykit/Mage.glb",
	"res://piips/fuentes/kaykit/Knight.glb",
	"res://piips/fuentes/quaternius/UAL1.glb",
]

func _ready() -> void:
	OS.low_processor_usage_mode = false
	var cam := Camera3D.new()
	add_child(cam)
	var luz := DirectionalLight3D.new()
	luz.rotation_degrees = Vector3(-40, 30, 0)
	add_child(luz)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#eeeefa")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.9)
	add_child(env)
	for ruta: String in MODELOS:
		print("cargando ", ruta)
		var m: Node3D = load(ruta).instantiate()
		print("cargado")
		add_child(m)
		var caja := _caja(m)
		var centro := caja.get_center()
		var alto := caja.size.y
		cam.position = centro + Vector3(0, 0, alto * 1.6)
		cam.look_at(centro)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var nombre := ruta.get_file().get_basename()
		img.save_png("user://piips_crudo_%s.png" % nombre)
		print("caja ", nombre, " ", caja)
		_listar(m, 0)
		m.queue_free()
		await get_tree().process_frame
	get_tree().quit()

func _caja(n: Node) -> AABB:
	var caja := AABB()
	var primero := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = mi.global_transform * mi.get_aabb()
		if primero:
			caja = a
			primero = false
		else:
			caja = caja.merge(a)
	return caja

func _listar(n: Node, nivel: int) -> void:
	if nivel > 4:
		return
	print("  ".repeat(nivel), n.name, " [", n.get_class(), "]")
	for h in n.get_children():
		_listar(h, nivel + 1)
