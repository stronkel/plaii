# Mide cajas de los .glb generados frente a la base (diagnóstico).
# Uso: godot --headless --path . -s res://piips/herramientas/medir_glb.gd -- a.glb b.glb ...
extends SceneTree

func _caja(v: PackedVector3Array, filtro: Callable = func(_p): return true) -> AABB:
	var c := AABB(); var primero := true
	for p in v:
		if filtro.call(p):
			c = AABB(p, Vector3.ZERO) if primero else c.expand(p); primero = false
	return c

func _verts(raiz: Node) -> PackedVector3Array:
	var r := PackedVector3Array()
	for mi: MeshInstance3D in raiz.find_children("*", "MeshInstance3D", true, false):
		var t := mi.global_transform if mi.is_inside_tree() else _tr(mi)
		for s in mi.mesh.get_surface_count():
			for p: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				r.append(t * p)
	return r

func _tr(n: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	while n != null and n is Node3D:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	return t

func _init() -> void:
	var base: Node = load("res://piips/fuentes/plaii/piip_base.glb").instantiate()
	_informe("BASE", _verts(base))
	for f in OS.get_cmdline_user_args():
		var doc := GLTFDocument.new(); var st := GLTFState.new()
		var t0 := Time.get_ticks_msec()
		if doc.append_from_file(f, st) != OK:
			print("fallo ", f); continue
		var esc := doc.generate_scene(st)
		var n := 0
		for mi: MeshInstance3D in esc.find_children("*", "MeshInstance3D", true, false): n += mi.mesh.get_surface_count()
		_informe(f.get_file() + " (%d ms, %d sup)" % [Time.get_ticks_msec() - t0, n], _verts(esc))
	quit()

func _informe(nombre: String, v: PackedVector3Array) -> void:
	var c := _caja(v)
	var pies := _caja(v, func(p): return p.y < c.position.y + 0.05)
	var brazos := _caja(v, func(p): return absf(p.x) > c.size.x * 0.3)
	print(nombre, " n=", v.size(), " caja ", c, " | brazos y ", snappedf(brazos.get_center().y, 0.001), " ancho ", snappedf(brazos.size.x, 0.001), " | pies x ", snappedf(pies.size.x, 0.001))
