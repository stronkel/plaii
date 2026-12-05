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
	# Reflejos: un estudio de fotografía (paredes cálidas y focos suaves) que el metal y el vinilo
	# reflejan. Solo para los reflejos; el fondo sigue siendo el color liso.
	var sky := Sky.new()
	var pano := PanoramaSkyMaterial.new()
	pano.panorama = panorama()
	pano.energy_multiplier = 1.0
	sky.sky_material = pano
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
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


static var _panorama: ImageTexture

## Panorama del estudio (equirectangular, HDR): degradado cálido de suelo a techo y cuatro focos suaves:
## principal delante a la izquierda, relleno a la derecha, contraluz detrás y una tira cenital.
static func panorama() -> ImageTexture:
	if _panorama != null:
		return _panorama
	var w := 256
	var h := 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBH)
	var focos := [
		# azimut, elevación (grados), radio (grados), intensidad, color
		[-40.0, 30.0, 30.0, 5.0, Color("#fff4e6")],
		[55.0, 15.0, 32.0, 2.5, Color("#eef2ff")],
		[170.0, 35.0, 24.0, 3.5, Color("#ffffff")],
		[0.0, 80.0, 20.0, 3.0, Color("#fffaf0")],
	]
	for y in h:
		var el := (0.5 - (y + 0.5) / h) * 180.0
		for x in w:
			var az := ((x + 0.5) / w) * 360.0 - 180.0
			var dir := Vector3(sin(deg_to_rad(az)) * cos(deg_to_rad(el)), sin(deg_to_rad(el)), -cos(deg_to_rad(az)) * cos(deg_to_rad(el)))
			var t := clampf((el + 20.0) / 90.0, 0.0, 1.0)
			var c := Color("#9a8e84").lerp(Color("#f3eee8"), t) * 1.1
			for f in focos:
				var fd := Vector3(sin(deg_to_rad(f[0])) * cos(deg_to_rad(f[1])), sin(deg_to_rad(f[1])), -cos(deg_to_rad(f[0])) * cos(deg_to_rad(f[1])))
				var ang := rad_to_deg(acos(clampf(dir.dot(fd), -1.0, 1.0)))
				var k := 1.0 - smoothstep(f[2] * 0.6, f[2], ang)
				c += (f[4] as Color) * f[3] * k
			img.set_pixel(x, y, c)
	_panorama = ImageTexture.create_from_image(img)
	return _panorama
