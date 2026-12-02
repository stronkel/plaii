## Construye la malla de la cara: una rejilla que se proyecta de frente sobre la cabeza
## (rayos hacia atrás contra sus triángulos) y se despega un poco. Vale para cualquier cabeza.
class_name PiipCaraMalla
extends RefCounted

const N := 28  # celdas por lado


## tris: PackedVector3Array con los triángulos de la cabeza (de 3 en 3), en espacio del esqueleto.
## zona: Rect2 normalizado dentro de la caja de la cabeza (x de izquierda a derecha, y de arriba abajo).
## Devuelve {"malla": ArrayMesh, "caja": AABB de la zona, "barbilla": Vector3} en espacio del esqueleto.
static func construir(tris: PackedVector3Array, zona: Rect2) -> Dictionary:
	var caja := AABB(tris[0], Vector3.ZERO)
	for v in tris:
		caja = caja.expand(v)
	var x0 := caja.position.x + caja.size.x * zona.position.x
	var x1 := caja.position.x + caja.size.x * zona.end.x
	var yt := caja.end.y - caja.size.y * zona.position.y
	var yb := caja.end.y - caja.size.y * zona.end.y
	var z_ini := caja.end.z + 1.0
	var despegue := caja.size.x * 0.012
	var puntos: Array = []
	for j in N + 1:
		var fila: Array = []
		for i in N + 1:
			var u := float(i) / N
			var v := float(j) / N
			var desde := Vector3(lerpf(x0, x1, u), lerpf(yt, yb, v), z_ini)
			fila.append(_impacto(tris, desde, despegue))
		puntos.append(fila)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in N:
		for i in N:
			var q = [puntos[j][i], puntos[j][i + 1], puntos[j + 1][i + 1], puntos[j + 1][i]]
			if q.has(null):
				continue
			var uv := [Vector2(float(i) / N, float(j) / N), Vector2(float(i + 1) / N, float(j) / N),
				Vector2(float(i + 1) / N, float(j + 1) / N), Vector2(float(i) / N, float(j + 1) / N)]
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_uv(uv[k])
				st.add_vertex(q[k])
	st.generate_normals()
	var malla := st.commit()
	# Barbilla: el punto válido más bajo de la columna central.
	var barbilla := Vector3((x0 + x1) * 0.5, yb, caja.end.z)
	for j in range(N, -1, -1):
		if puntos[j][N / 2] != null:
			barbilla = puntos[j][N / 2]
			break
	return {"malla": malla, "caja": AABB(Vector3(x0, yb, caja.position.z), Vector3(x1 - x0, yt - yb, caja.size.z)), "barbilla": barbilla}


static func _impacto(tris: PackedVector3Array, desde: Vector3, despegue: float):
	var mejor = null
	for t in range(0, tris.size(), 3):
		var h = Geometry3D.ray_intersects_triangle(desde, Vector3.FORWARD, tris[t], tris[t + 1], tris[t + 2])
		if h != null and (mejor == null or h.z > mejor.z):
			mejor = h
	if mejor == null:
		return null
	return mejor + Vector3(0, 0, despegue)
