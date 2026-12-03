## Luz y fondo de los Piips (editor, miniaturas y maqueta): crema cálido, luz principal
## cálida arriba a la izquierda, relleno frío suave, AgX. Sombra solo en el suelo.
class_name PiipEstudio
extends Node3D

var camara: Camera3D
var sol: DirectionalLight3D


func _init(fondo := Color("#efe4d4"), suelo_color := Color("#d9c9b3"), con_suelo := true) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = fondo
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#f6eadb")
	env.ambient_light_energy = 0.22
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 0.85
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sol = DirectionalLight3D.new()
	sol.light_color = Color("#fff0dc")
	sol.light_energy = 0.9
	sol.rotation_degrees = Vector3(-45, -30, 0)
	sol.shadow_enabled = true
	sol.shadow_blur = 7.0
	sol.shadow_opacity = 0.55
	sol.shadow_bias = 0.08
	sol.shadow_normal_bias = 3.0
	sol.directional_shadow_max_distance = 14.0
	add_child(sol)
	var relleno := DirectionalLight3D.new()
	relleno.light_color = Color("#dfe6ff")
	relleno.light_energy = 0.22
	relleno.rotation_degrees = Vector3(-15, 60, 0)
	add_child(relleno)
	if con_suelo:
		var suelo := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(40, 40)
		suelo.mesh = pm
		var sm := StandardMaterial3D.new()
		sm.albedo_color = suelo_color
		sm.roughness = 1.0
		suelo.material_override = sm
		add_child(suelo)
	camara = Camera3D.new()
	camara.fov = 22
	add_child(camara)
