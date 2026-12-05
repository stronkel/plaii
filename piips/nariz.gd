# Narices de los Piips: un relieve (altura sobre la cara) en una rejilla delante de la cara.
# Se guardan como malla ya puesta sobre la cara de la base, con la altura de cada vértice en la meta
# «alto»; con otra cabeza, cada vértice se recoloca a esa misma altura sobre la cara nueva.
class_name PiipNariz

const X0 := -0.13
const Y0 := 1.22
const PASO := 0.004
const NX := 66   # hasta x = 0.13
const NY := 106  # hasta y = 1.64
const HUNDIR := 0.002  # el borde queda un pelo por dentro de la cara, para que no se vea la junta


## Altura de la cara (z más adelantada) en cada punto de la rejilla; -INF donde no hay nada.
static func frente(v: PackedVector3Array, idx: PackedInt32Array) -> PackedFloat32Array:
	var z := PackedFloat32Array()
	z.resize(NX * NY)
	z.fill(-INF)
	for t in idx.size() / 3:
		var a := v[idx[t * 3]]
		var b := v[idx[t * 3 + 1]]
		var c := v[idx[t * 3 + 2]]
		if a.z < 0.1 and b.z < 0.1 and c.z < 0.1:
			continue
		var i0 := maxi(0, ceili((minf(a.x, minf(b.x, c.x)) - X0) / PASO))
		var i1 := mini(NX - 1, floori((maxf(a.x, maxf(b.x, c.x)) - X0) / PASO))
		var j0 := maxi(0, ceili((minf(a.y, minf(b.y, c.y)) - Y0) / PASO))
		var j1 := mini(NY - 1, floori((maxf(a.y, maxf(b.y, c.y)) - Y0) / PASO))
		if i0 > i1 or j0 > j1:
			continue
		var d := (b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y)
		if absf(d) < 1e-12:
			continue
		for j in range(j0, j1 + 1):
			var py := Y0 + j * PASO
			for i in range(i0, i1 + 1):
				var px := X0 + i * PASO
				var l1 := ((px - a.x) * (c.y - a.y) - (c.x - a.x) * (py - a.y)) / d
				var l2 := ((b.x - a.x) * (py - a.y) - (px - a.x) * (b.y - a.y)) / d
				if l1 < -1e-6 or l2 < -1e-6 or l1 + l2 > 1.0 + 1e-6:
					continue
				var pz := a.z + l1 * (b.z - a.z) + l2 * (c.z - a.z)
				if pz > z[j * NX + i]:
					z[j * NX + i] = pz
	return z


## Valor en un punto cualquiera (bilineal) de una rejilla.
static func en(r: PackedFloat32Array, x: float, y: float) -> float:
	var fx := clampf((x - X0) / PASO, 0.0, NX - 1.001)
	var fy := clampf((y - Y0) / PASO, 0.0, NY - 1.001)
	var i := int(fx)
	var j := int(fy)
	var u := fx - i
	var w := fy - j
	var a := r[j * NX + i]
	var b := r[j * NX + i + 1]
	var c := r[(j + 1) * NX + i]
	var d := r[(j + 1) * NX + i + 1]
	return lerpf(lerpf(a, b, u), lerpf(c, d, u), w)


## La nariz recolocada sobre otra cara (vértices de la cabeza en reposo), con su centro en x = centro_x.
static func sobre(nariz: ArrayMesh, cara_v: PackedVector3Array, cara_i: PackedInt32Array, centro_x := 0.0) -> ArrayMesh:
	var cara := frente(cara_v, cara_i)
	var alto: PackedFloat32Array = nariz.get_meta("alto")
	var a := nariz.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for k in v.size():
		v[k].x += centro_x
		var z := en(cara, v[k].x, v[k].y)
		if is_finite(z):
			v[k].z = z + alto[k] - HUNDIR
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = normales(v, a[Mesh.ARRAY_INDEX])
	var formas := nariz.surface_get_blend_shape_arrays(0)
	var m := ArrayMesh.new()
	m.add_blend_shape("peso")
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, formas)
	m.surface_set_material(0, nariz.surface_get_material(0))
	for k in nariz.get_meta_list():
		m.set_meta(k, nariz.get_meta(k))
	return m


static func normales(v: PackedVector3Array, idx: PackedInt32Array) -> PackedVector3Array:
	var n := PackedVector3Array()
	n.resize(v.size())
	for t in idx.size() / 3:
		var a := v[idx[t * 3]]
		var f := (v[idx[t * 3 + 2]] - a).cross(v[idx[t * 3 + 1]] - a)
		for k in 3:
			n[idx[t * 3 + k]] += f
	for k in n.size():
		n[k] = n[k].normalized() if n[k].length_squared() > 0.0 else Vector3.BACK
	return n
