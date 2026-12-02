# Hito 1 de los Piips: los mismos Piips montados con KayKit y con Quaternius, en las 7 posturas.
# Guarda una lámina por base y una vista de maqueta en user://piips_hito1_*.png.
# Uso: godot --path . res://piips/prueba/hito1.tscn
extends Node3D

const CELDA := Vector2i(300, 420)

const PRUEBAS := [
	{"archivo": "kaykit_a", "base": "kaykit", "cuerpo": "Rogue", "cabeza": "Rogue",
		"colores": {"pelo": "#7a3b1f"}},
	{"archivo": "kaykit_b", "base": "kaykit", "cuerpo": "Barbarian", "cabeza": "Mage",
		"colores": {"piel": "#c98a62", "pelo": "#2a2230"}, "cara": {"ojos": "grandes", "pegatinas": [{"id": "estrella", "x": 0.8, "y": 0.6, "escala": 0.9}]}},
	{"archivo": "quaternius", "base": "quaternius",
		"colores": {"piel": "#f3c9a6", "camiseta": "#2fa39a", "pantalon": "#3b4f7a", "zapatos": "#f08a3c"},
		"cara": {"pegatinas": [{"id": "pecas", "x": 0.25, "y": 0.6}]}},
]

var cam: Camera3D


func _ready() -> void:
	OS.low_processor_usage_mode = false
	get_window().size = CELDA
	_escenario()
	for prueba: Dictionary in PRUEBAS:
		var lamina := Image.create(CELDA.x * Piip.POSTURAS.size(), CELDA.y, false, Image.FORMAT_RGBA8)
		var p := Piip.new()
		add_child(p)
		var t0 := Time.get_ticks_msec()
		await p.construir(prueba)
		print(prueba.archivo, ": montado en ", Time.get_ticks_msec() - t0, " ms")
		for k in Piip.POSTURAS.size():
			await p.poner_postura(Piip.POSTURAS[k])
			_encuadrar(p)
			var img := await _captura()
			lamina.blit_rect(img, Rect2i(Vector2i.ZERO, CELDA), Vector2i(k * CELDA.x, 0))
		lamina.save_png("user://piips_hito1_%s.png" % prueba.archivo)
		# Primer plano de la cara.
		await p.poner_postura("pie")
		_encuadrar(p, true)
		(await _captura()).save_png("user://piips_hito1_%s_cara.png" % prueba.archivo)
		p.queue_free()
		await get_tree().process_frame
	await _maqueta()
	get_tree().quit()


func _escenario() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#eceaf8")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d9d6f2")
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 0.95
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sol := DirectionalLight3D.new()
	sol.light_color = Color("#fff1dc")
	sol.light_energy = 1.1
	sol.rotation_degrees = Vector3(-50, 35, 0)
	sol.shadow_enabled = true
	sol.shadow_blur = 2.0
	add_child(sol)
	var suelo := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	suelo.mesh = pm
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color("#eceaf8")
	sm.roughness = 1.0
	suelo.material_override = sm
	add_child(suelo)
	cam = Camera3D.new()
	cam.fov = 22
	add_child(cam)


func _caja(n: Node) -> AABB:
	var caja := AABB()
	var primero := true
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree() or mi.mesh is PlaneMesh:
			continue
		var a: AABB = mi.global_transform * mi.get_aabb()
		caja = a if primero else caja.merge(a)
		primero = false
	return caja


func _encuadrar(p: Piip, cara := false) -> void:
	# Altura real con la postura: de los pies a la coronilla (no se ve la caja de la malla con piel).
	var alto := _caja(p.modelo).size.y * (1.0 if p.base.id == "kaykit" else 1.0)
	var centro := Vector3(0, alto * 0.5, 0)
	var dist := alto * 3.6
	if cara:
		centro = p._barbilla.global_position + Vector3(0, alto * 0.12, 0)
		dist = alto * 1.0
	var dir := Vector3(0.38, 0.42, 1.0).normalized()
	cam.position = centro + dir * dist
	cam.look_at(centro)


func _captura() -> Image:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


func _maqueta() -> void:
	# Vista de maqueta: cámara ortogonal a ~35°, tres Piips.
	get_window().size = Vector2i(900, 560)
	var ps := []
	var x := -1.6
	for prueba: Dictionary in [PRUEBAS[0], PRUEBAS[1]]:
		var p := Piip.new()
		add_child(p)
		p.position.x = x
		await p.construir(prueba.merged({"postura": "saludo" if x < 0 else "jarras"}))
		ps.append(p)
		x += 1.6
	var q := Piip.new()
	add_child(q)
	await q.construir(PRUEBAS[2].merged({"postura": "victoria"}))
	q.scale = Vector3.ONE * 1.35
	q.position.x = 1.6
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 4.2
	cam.position = Vector3(5.5, 5.0, 7.5)
	cam.look_at(Vector3(0, 0.9, 0))
	(await _captura()).save_png("user://piips_hito1_maqueta.png")
