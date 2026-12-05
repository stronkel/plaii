# Prueba: un atuendo tal cual, con la malla suavizada (Taubin) y además con la textura «aplanada».
# Uso: ... res://piips/prueba/estilizar.tscn -- <atuendo> <textura_plana.png> <salida.png>
extends Node3D
const T := Vector2i(420, 560)

func _ready() -> void:
	OS.low_processor_usage_mode = false
	get_window().size = T
	var a := OS.get_cmdline_user_args()
	var e := PiipEstudio.new(Color("#efe4d4"), Color("#e2d3be"), true)
	add_child(e)
	var plana := ImageTexture.create_from_image(Image.load_from_file(a[1]))
	var lam := Image.create(T.x * 6, T.y, false, Image.FORMAT_RGBA8)
	for variante in 3:
		var p := Piip.new()
		add_child(p)
		await p.construir({"base": "plaii", "piezas": [a[0], a[0] + "_calzado"]})
		if variante > 0:
			for hueco in p._prendas:
				var mi: MeshInstance3D = p._prendas[hueco]
				var m := _suavizar(mi.get_meta("original"), 12)
				if variante == 2:
					var mat := (m.surface_get_material(0) as ShaderMaterial).duplicate()
					mat.set_shader_parameter("atlas", plana)
					m.surface_set_material(0, mat)
				mi.set_meta("original", m)
				mi.mesh = m
			p._esconder_tapado()
		for i in 3: await get_tree().process_frame
		for lado in 2:
			p.rotation.y = 0.35 if lado == 0 else PI + 0.35
			var centro := Vector3(0, 0.95, 0)
			e.camara.position = centro + Vector3(0, 0.12, 1).normalized() * 6.2
			e.camara.look_at(centro)
			for i in 3: await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			lam.blit_rect(img, Rect2i(Vector2i.ZERO, T), Vector2i((variante * 2 + lado) * T.x, 0))
		p.queue_free()
		await get_tree().process_frame
	lam.save_png(a[2])
	get_tree().quit()


## Taubin (λ/μ): quita los bultos sin encoger la pieza. Los vértices se unen por posición (costuras de UV)
## y los del borde de la pieza no se mueven, para que siga encajando con el cuerpo.
func _suavizar(m: ArrayMesh, pasadas: int) -> ArrayMesh:
	var arr := m.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var grupo := PackedInt32Array()
	grupo.resize(v.size())
	var por := {}
	for k in v.size():
		var q := Vector3i((v[k] * 2000.0).round())
		if not por.has(q):
			por[q] = por.size()
		grupo[k] = por[q]
	var n := por.size()
	var pos := PackedVector3Array()
	pos.resize(n)
	for k in v.size():
		pos[grupo[k]] = v[k]
	var vecinos: Array = []
	vecinos.resize(n)
	for g in n:
		vecinos[g] = {}
	var aristas := {}
	for t in idx.size() / 3:
		for j in 3:
			var a := grupo[idx[t * 3 + j]]
			var b := grupo[idx[t * 3 + (j + 1) % 3]]
			vecinos[a][b] = true
			vecinos[b][a] = true
			var clave := Vector2i(mini(a, b), maxi(a, b))
			aristas[clave] = aristas.get(clave, 0) + 1
	var borde := PackedByteArray()
	borde.resize(n)
	for c: Vector2i in aristas:
		if aristas[c] == 1:
			borde[c.x] = 1
			borde[c.y] = 1
	for p in pasadas * 2:
		var f := 0.5 if p % 2 == 0 else -0.53
		var nuevo := pos.duplicate()
		for g in n:
			if borde[g] or (vecinos[g] as Dictionary).is_empty():
				continue
			var media := Vector3.ZERO
			for o: int in vecinos[g]:
				media += pos[o]
			media /= (vecinos[g] as Dictionary).size()
			nuevo[g] = pos[g] + (media - pos[g]) * f
		pos = nuevo
	var dif := PackedVector3Array()
	dif.resize(v.size())
	for k in v.size():
		dif[k] = pos[grupo[k]] - v[k]
		v[k] = pos[grupo[k]]
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = PiipNariz.normales(v, idx)
	var formas := m.surface_get_blend_shape_arrays(0)
	var r := ArrayMesh.new()
	for i in m.get_blend_shape_count():
		r.add_blend_shape(m.get_blend_shape_name(i))
	r.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, formas)
	r.surface_set_material(0, m.surface_get_material(0))
	for k in m.get_meta_list():
		r.set_meta(k, m.get_meta(k))
	return r
