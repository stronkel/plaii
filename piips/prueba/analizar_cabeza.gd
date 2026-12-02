# Prueba: agrupa los triángulos de la cabeza por celda del atlas (8×4) y da su caja.
extends SceneTree
func _init():
	for ruta in ["res://piips/fuentes/kaykit/Rogue.glb","res://piips/fuentes/kaykit/Mage.glb","res://piips/fuentes/kaykit/Barbarian.glb","res://piips/fuentes/kaykit/Knight.glb"]:
		var m: Node = load(ruta).instantiate()
		for mi: MeshInstance3D in m.find_children("*_Head", "MeshInstance3D", true, false):
			var mesh := mi.mesh
			print("== ", mi.name, " superficies ", mesh.get_surface_count(), " aabb ", mesh.get_aabb())
			var a := mesh.surface_get_arrays(0)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var celdas := {}
			for t in range(0, idx.size(), 3):
				var c := Vector2i(int(uv[idx[t]].x * 8), int(uv[idx[t]].y * 4))
				var cen := (v[idx[t]] + v[idx[t+1]] + v[idx[t+2]]) / 3.0
				if not celdas.has(c): celdas[c] = [0, AABB(cen, Vector3.ZERO)]
				celdas[c][0] += 1
				celdas[c][1] = celdas[c][1].expand(cen)
			for c in celdas: print("  celda ", c, " tris ", celdas[c][0], " ", celdas[c][1])
		m.free()
	quit()
