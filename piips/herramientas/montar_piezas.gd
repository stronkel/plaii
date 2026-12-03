# Monta las piezas de los Piips a partir de los .glb generados con IA (piips/fuentes/plaii/piezas/).
#
# Prendas (se deforman con el cuerpo): de un Piip vestido entero, en la misma pose y medidas que la base,
# se separa cada prenda por el color de su textura. Cada prenda:
#   - se despega lo justo de la base (ningún punto por dentro del cuerpo),
#   - copia los pesos del vértice de la base más cercano (se mueve igual que el cuerpo),
#   - guarda qué triángulos de la base tapa (se esconden al ponérsela),
#   - se guarda como res://piips/piezas/<id>.res (ArrayMesh con metadatos «hueco» y «cubre»).
# Piezas rígidas (pelo, gorros): se escalan y colocan sobre el cráneo de la base y se guardan como
#   res://piips/piezas/<id>.tscn, en coordenadas del hueso de la cabeza.
#
# Uso: godot --headless --path . -s res://piips/herramientas/montar_piezas.gd
extends SceneTree

const BASE := "res://piips/fuentes/plaii/piip_base_rig.scn"
const FUENTES := "res://piips/fuentes/plaii/piezas/"
const SALIDA := "res://piips/piezas/"
const SUBIR := 1.0
const DESPEGUE := 0.008   # separación mínima de una prenda sobre la piel
const TAPA := 0.05        # una prenda a menos de esto tapa el vértice de la base

# Trajes completos: archivo → prendas que salen de él.
# Cada prenda: tono (grados HSV), altura máxima (para el calzado) y hueco que ocupa.
const TRAJES := {
	"peto_vaquero.glb": [
		{"id": "zapatillas_naranja", "hueco": "calzado", "pies": true},
		{"id": "peto_vaquero", "hueco": "exterior", "tono": [185.0, 235.0]},
		{"id": "camiseta_amarilla", "hueco": "interior", "tono": [33.0, 62.0], "nota": "incompleta: debajo del peto no hay camiseta"},
	],
}
const ALTURA_PIES := 0.17

# Piezas rígidas en la cabeza: ancho respecto al cráneo, dónde va su borde y dónde se corta el pelo.
const RIGIDAS := {
	"pelo_revuelto.glb": {"id": "pelo_revuelto", "hueco": "pelo", "ancho": 1.24, "arriba": 0.06, "atras": -0.01},
	"gorro_lana.glb": {"id": "gorro_lana", "hueco": "cabeza", "ancho": 1.03, "borde": 0.47, "aplastar": 0.78, "corta_pelo": true},
}

var base_v: PackedVector3Array
var base_n: PackedVector3Array
var base_h: PackedInt32Array
var base_w: PackedFloat32Array
var base_i: PackedInt32Array
var rejilla := {}
const CELDA := 0.06


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SALIDA))
	var b: Node3D = load(BASE).instantiate()
	var sk: Skeleton3D = b.find_children("*", "Skeleton3D", true, false)[0]
	var mi: MeshInstance3D = sk.find_children("*", "MeshInstance3D", false, false)[0]
	var a := mi.mesh.surface_get_arrays(0)
	base_v = a[Mesh.ARRAY_VERTEX]
	base_n = a[Mesh.ARRAY_NORMAL]
	base_h = a[Mesh.ARRAY_BONES]
	base_w = a[Mesh.ARRAY_WEIGHTS]
	base_i = a[Mesh.ARRAY_INDEX]
	for k in base_v.size():
		var c := _celda(base_v[k])
		if not rejilla.has(c):
			rejilla[c] = PackedInt32Array()
		rejilla[c].append(k)
	for archivo: String in TRAJES:
		_trajes(archivo, TRAJES[archivo])
	var cab := _craneo(sk, mi)
	print("cráneo: ", cab)
	for archivo: String in RIGIDAS:
		_rigida(archivo, RIGIDAS[archivo], cab, sk)
	b.free()
	quit()


# ---------------------------------------------------------------- prendas

func _trajes(archivo: String, prendas: Array) -> void:
	var glb: Node3D = load(FUENTES + archivo).instantiate()
	var src: MeshInstance3D = glb.find_children("*", "MeshInstance3D", true, false)[0]
	var a := src.mesh.surface_get_arrays(0)
	var tex: Texture2D = (src.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for k in v.size():
		v[k] = src.transform * v[k] + Vector3(0, SUBIR, 0)
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var nt := idx.size() / 3
	# Etiqueta por triángulo: índice de prenda, -1 piel/cabeza, -2 sin decidir.
	var etiqueta := PackedInt32Array()
	etiqueta.resize(nt)
	for t in nt:
		var pxl := Vector2i(((uv[idx[t * 3]] + uv[idx[t * 3 + 1]] + uv[idx[t * 3 + 2]]) / 3.0) * Vector2(img.get_size()))
		var c := img.get_pixelv(pxl.clamp(Vector2i.ZERO, img.get_size() - Vector2i.ONE))
		var y := (v[idx[t * 3]].y + v[idx[t * 3 + 1]].y + v[idx[t * 3 + 2]].y) / 3.0
		etiqueta[t] = _clasificar(c, y, prendas)
	_rellenar(etiqueta, idx, v.size())
	for p in prendas.size():
		_guardar_prenda(prendas[p], p, etiqueta, a, v, tex)
	glb.free()


func _clasificar(c: Color, y: float, prendas: Array) -> int:
	var tono := c.h * 360.0
	for p in prendas.size():
		var pr: Dictionary = prendas[p]
		if pr.get("pies", false):
			# Calzado: todo lo de los pies que no sea vaquero (incluye la suela blanca).
			if y < ALTURA_PIES and not (tono > 185.0 and tono < 235.0 and c.s > 0.25):
				return p
		elif pr.has("tono") and c.s > 0.25 and tono >= pr.tono[0] and tono <= pr.tono[1] and y < 1.12:
			return p
	if c.s > 0.25 and (tono < 33.0 or tono > 340.0):
		return -1  # piel
	return -2


## Los triángulos sin decidir (costuras, botones, sombras) toman la etiqueta de sus vecinos.
func _rellenar(etiqueta: PackedInt32Array, idx: PackedInt32Array, nv: int) -> void:
	var por_vertice: Array = []
	por_vertice.resize(nv)
	for t in etiqueta.size():
		for k in 3:
			if por_vertice[idx[t * 3 + k]] == null:
				por_vertice[idx[t * 3 + k]] = []
			por_vertice[idx[t * 3 + k]].append(t)
	for vuelta in 6:
		var cambios := 0
		for t in etiqueta.size():
			if etiqueta[t] != -2:
				continue
			var votos := {}
			for k in 3:
				for o: int in por_vertice[idx[t * 3 + k]]:
					if etiqueta[o] != -2:
						votos[etiqueta[o]] = votos.get(etiqueta[o], 0) + 1
			if not votos.is_empty():
				var mejor: int = votos.keys()[0]
				for e: int in votos:
					if votos[e] > votos[mejor]:
						mejor = e
				etiqueta[t] = mejor
				cambios += 1
		if cambios == 0:
			break


func _guardar_prenda(pr: Dictionary, p: int, etiqueta: PackedInt32Array, a: Array, v: PackedVector3Array, tex: Texture2D) -> void:
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var mapa := {}
	var nv := PackedVector3Array()
	var nn := PackedVector3Array()
	var nu := PackedVector2Array()
	var ni := PackedInt32Array()
	for t in etiqueta.size():
		if etiqueta[t] != p:
			continue
		for k in 3:
			var o := idx[t * 3 + k]
			if not mapa.has(o):
				mapa[o] = nv.size()
				nv.append(v[o])
				nn.append(nrm[o])
				nu.append(uv[o])
			ni.append(mapa[o])
	# Ajuste sobre la base y pesos copiados del vértice de la base más cercano.
	var hs := PackedInt32Array()
	var ws := PackedFloat32Array()
	hs.resize(nv.size() * 4)
	ws.resize(nv.size() * 4)
	var empujados := 0
	for k in nv.size():
		var q := _cercano(nv[k])
		var d := (nv[k] - base_v[q]).dot(base_n[q])
		if d < DESPEGUE:
			nv[k] += base_n[q] * (DESPEGUE - d)
			empujados += 1
		for w in 4:
			hs[k * 4 + w] = base_h[q * 4 + w]
			ws[k * 4 + w] = base_w[q * 4 + w]
	# Vértices de la base que tapa: un rayo hacia fuera (por su normal) choca con la prenda a menos de TAPA.
	var tapado := PackedByteArray()
	tapado.resize(base_v.size())
	var rej_t := {}
	for t in ni.size() / 3:
		var cen := (nv[ni[t * 3]] + nv[ni[t * 3 + 1]] + nv[ni[t * 3 + 2]]) / 3.0
		var c := _celda(cen)
		if not rej_t.has(c):
			rej_t[c] = PackedInt32Array()
		rej_t[c].append(t)
	for q in base_v.size():
		var desde := base_v[q] - base_n[q] * 0.004
		var c := _celda(base_v[q])
		var hecho := false
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				for dz in range(-1, 2):
					for t: int in rej_t.get(c + Vector3i(dx, dy, dz), PackedInt32Array()):
						var h = Geometry3D.ray_intersects_triangle(desde, base_n[q], nv[ni[t * 3]], nv[ni[t * 3 + 1]], nv[ni[t * 3 + 2]])
						if h != null and desde.distance_to(h) < TAPA:
							hecho = true
							break
					if hecho: break
				if hecho: break
			if hecho: break
		tapado[q] = 1 if hecho else 0
	var cubre := PackedInt32Array()
	for t in base_i.size() / 3:
		if tapado[base_i[t * 3]] and tapado[base_i[t * 3 + 1]] and tapado[base_i[t * 3 + 2]]:
			cubre.append(t)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = nv
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_TEX_UV] = nu
	arr[Mesh.ARRAY_INDEX] = ni
	arr[Mesh.ARRAY_BONES] = hs
	arr[Mesh.ARRAY_WEIGHTS] = ws
	var malla := ArrayMesh.new()
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://piips/vinilo.gdshader")
	mat.set_shader_parameter("atlas", tex)
	mat.set_shader_parameter("aplanar", 0.0)
	mat.set_shader_parameter("saturacion", 0.9)
	malla.surface_set_material(0, mat)
	malla.set_meta("hueco", pr.hueco)
	malla.set_meta("cubre", cubre)
	if pr.has("nota"):
		malla.set_meta("nota", pr.nota)
	var ruta: String = SALIDA + pr.id + ".res"
	var err := ResourceSaver.save(malla, ruta)
	print("prenda ", pr.id, ": ", ni.size() / 3, " triángulos, ", empujados, " vértices despegados, tapa ", cubre.size(), " triángulos de la base → ", ruta, " err=", err)


func _celda(p: Vector3) -> Vector3i:
	return Vector3i((p / CELDA).floor())


func _cercano(p: Vector3) -> int:
	var c := _celda(p)
	var mejor := -1
	var md := INF
	for r in 3:  # amplía la búsqueda si no hay nada cerca
		for dx in range(-1 - r, 2 + r):
			for dy in range(-1 - r, 2 + r):
				for dz in range(-1 - r, 2 + r):
					for q: int in rejilla.get(c + Vector3i(dx, dy, dz), PackedInt32Array()):
						var d := p.distance_squared_to(base_v[q])
						if d < md:
							md = d
							mejor = q
		if mejor >= 0:
			return mejor
	return 0


# ---------------------------------------------------------------- piezas rígidas

## Caja del cráneo (sin orejas) en espacio del esqueleto.
func _craneo(sk: Skeleton3D, mi: MeshInstance3D) -> AABB:
	var h := sk.find_bone("head")
	var caja := AABB()
	var primero := true
	for k in base_v.size():
		var mejor := 0
		for w in 4:
			if base_w[k * 4 + w] > base_w[k * 4 + mejor]:
				mejor = w
		if base_h[k * 4 + mejor] != h or absf(base_v[k].x) > 0.40:
			continue
		caja = AABB(base_v[k], Vector3.ZERO) if primero else caja.expand(base_v[k])
		primero = false
	return caja


func _rigida(archivo: String, conf: Dictionary, cab: AABB, sk: Skeleton3D) -> void:
	var glb: Node3D = load(FUENTES + archivo).instantiate()
	var src: MeshInstance3D = glb.find_children("*", "MeshInstance3D", true, false)[0]
	var caja: AABB = src.transform * src.mesh.get_aabb()
	var s: float = cab.size.x * float(conf.ancho) / caja.size.x
	var sy: float = s * float(conf.get("aplastar", 1.0))  # aplastar en Y (gorro menos alto)
	var centro_x := cab.get_center().x
	var centro_z := cab.get_center().z - cab.size.z * float(conf.get("atras", 0.0))
	var pos := Vector3(centro_x - caja.get_center().x * s, 0, centro_z - caja.get_center().z * s)
	if conf.has("borde"):
		# El borde de abajo queda a esa fracción de la altura del cráneo (desde arriba).
		pos.y = cab.end.y - cab.size.y * float(conf.borde) - caja.position.y * sy
	else:
		pos.y = cab.end.y + cab.size.y * float(conf.get("arriba", 0.0)) - caja.end.y * sy
	var en_esqueleto := Transform3D(Basis.from_scale(Vector3(s, sy, s)), pos) * src.transform
	var hueso := sk.find_bone("head")
	var raiz := Node3D.new()
	raiz.name = conf.id
	raiz.set_meta("hueco", conf.hueco)
	var mi := MeshInstance3D.new()
	mi.name = "Malla"
	mi.mesh = src.mesh.duplicate()
	mi.transform = sk.get_bone_global_rest(hueso).affine_inverse() * en_esqueleto
	var orig := src.mesh.surface_get_material(0) as BaseMaterial3D
	var mat := ShaderMaterial.new()
	mat.shader = load("res://piips/vinilo_doble.gdshader")
	mat.set_shader_parameter("atlas", orig.albedo_texture)
	mat.set_shader_parameter("aplanar", 0.0)
	mat.set_shader_parameter("saturacion", 0.9)
	mi.mesh.surface_set_material(0, mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	raiz.add_child(mi)
	mi.owner = raiz
	if conf.get("corta_pelo", false):
		# Altura (en espacio del hueso de la cabeza) por encima de la cual se corta el pelo.
		var borde_esq := pos.y + caja.position.y * sy + cab.size.y * 0.06
		raiz.set_meta("corte_pelo", (sk.get_bone_global_rest(hueso).affine_inverse() * Vector3(0, borde_esq, 0)).y)
	var ps := PackedScene.new()
	ps.pack(raiz)
	var ruta: String = SALIDA + conf.id + ".tscn"
	print("pieza ", conf.id, ": escala ", snappedf(s, 0.001), " → ", ruta, " err=", ResourceSaver.save(ps, ruta))
	glb.free()
