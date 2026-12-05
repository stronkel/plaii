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
const CEÑIDO := 0.015     # separación máxima del borde bajo del pelo sobre la piel (con «ceñir»)
const TAPA := 0.05        # una prenda a menos de esto tapa el vértice de la base
const HUNDIDA := 0.03     # una prenda hasta esto por dentro de la piel también la tapa

# Trajes completos: archivo → prendas que salen de él.
# Cada prenda: tono (grados HSV), altura máxima (para el calzado) y hueco que ocupa.
const TRAJES := {
	"peto_vaquero.glb": [
		{"id": "zapatillas_naranja", "hueco": "calzado", "pies": true},
		{"id": "peto_vaquero", "hueco": "exterior", "tono": [185.0, 235.0]},
		{"id": "camiseta_amarilla", "hueco": "interior", "tono": [33.0, 62.0], "nota": "incompleta: debajo del peto no hay camiseta"},
	],
	# Pelo y gorro generados sobre el Piip: se ajusta su cabeza a la de la base.
	"piip_pelo_revuelto.glb": [
		{"id": "pelo_revuelto", "hueco": "pelo", "tono": [5.0, 32.0], "val_max": 0.55, "sat_min": 0.5, "y_min": 1.17, "ceñir": [1.36, 1.2]},
	],
	"piip_gorro_lana.glb": [
		{"id": "gorro_lana", "hueco": "cabeza", "tono": [30.0, 48.0], "val_min": 0.5, "sat_min": 0.6, "y_min": 1.0, "tapa_pelo": true, "subir": 0.07},
	],
}
const ALTURA_PIES := 0.17

# Piezas rígidas en la cabeza: ancho respecto al cráneo, dónde va su borde y dónde se corta el pelo.
# (Las pelucas sueltas no encajaban con la cabeza del Piip: el pelo y los gorros se generan sobre el cuerpo.)
const RIGIDAS := {}

var base_v: PackedVector3Array
var base_n: PackedVector3Array
var base_h: PackedInt32Array
var base_w: PackedFloat32Array
var base_i: PackedInt32Array
var base_uv: PackedVector2Array
## Mapa de metal y rugosidad (glTF: G = rugosidad, B = metal) de la pieza que se está montando, o null.
var mapa_mr: Texture2D
var base_peso: PackedVector3Array  # desplazamiento de cada vértice de la base con «peso» = 1
var rejilla := {}
const CELDA := 0.06
var hechas := {}  # id → {"v", "n", "i", "def"}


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
	base_uv = a[Mesh.ARRAY_TEX_UV]
	var formas := mi.mesh.surface_get_blend_shape_arrays(0)
	base_peso.resize(base_v.size())
	if formas.size() > 0:
		var fv: PackedVector3Array = formas[0][Mesh.ARRAY_VERTEX]
		for k in base_v.size():
			base_peso[k] = fv[k]  # ya es la diferencia (modo relativo)
	for k in base_v.size():
		var c := _celda(base_v[k])
		if not rejilla.has(c):
			rejilla[c] = PackedInt32Array()
		rejilla[c].append(k)
	if _solo_base():
		b.free()
		return
	for archivo: String in TRAJES:
		_trajes(archivo, TRAJES[archivo])
	_gorros_sobre_pelo()
	var cab := _craneo(sk, mi)
	print("cráneo: ", cab)
	for archivo: String in RIGIDAS:
		_rigida(archivo, RIGIDAS[archivo], cab, sk)
	b.free()
	quit()


# ---------------------------------------------------------------- prendas

## Índice (en los pesos de la base) del hueso de la cabeza: el del vértice más alto.
func _hueso_cabeza() -> int:
	if _cabeza_idx < 0:
		var mejor := 0
		for k in base_v.size():
			if base_v[k].y > base_v[mejor].y:
				mejor = k
		_cabeza_idx = base_h[mejor * 4]
	return _cabeza_idx


var _cabeza_idx := -1


## Los scripts que heredan de este (catalogo.gd) solo quieren la base cargada.
func _solo_base() -> bool:
	return false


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
	if prendas.any(func(p): return p.get("alinear_cabeza", false)):
		# La cabeza de este modelo a la de la base (cada generación sale con medidas algo distintas).
		var mc := _caja_cabeza(v)
		var bc := _caja_cabeza(base_v)
		var esc := bc.size / mc.size
		print("  cabeza de ", archivo, " → base: escala ", esc)
		for k in v.size():
			v[k] = (v[k] - mc.get_center()) * esc + bc.get_center()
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


## Caja de la cabeza sin orejas (por encima del cuello).
func _caja_cabeza(v: PackedVector3Array) -> AABB:
	var caja := AABB()
	var primero := true
	for p in v:
		if p.y > 1.14 and absf(p.x) < 0.40:
			caja = AABB(p, Vector3.ZERO) if primero else caja.expand(p)
			primero = false
	return caja


func _clasificar(c: Color, y: float, prendas: Array) -> int:
	var tono := c.h * 360.0
	for p in prendas.size():
		var pr: Dictionary = prendas[p]
		if pr.get("pies", false):
			# Calzado: todo lo de los pies que no sea vaquero (incluye la suela blanca).
			if y < ALTURA_PIES and not (tono > 185.0 and tono < 235.0 and c.s > 0.25):
				return p
		elif pr.has("tono") and tono >= pr.tono[0] and tono <= pr.tono[1] and c.s > float(pr.get("sat_min", 0.25)) \
				and c.v <= float(pr.get("val_max", 1.0)) and c.v >= float(pr.get("val_min", 0.0)) \
				and y >= float(pr.get("y_min", -INF)) and y < float(pr.get("y_max", 1.12 if not pr.has("y_min") else INF)):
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
	# Pelo que da la vuelta por debajo de la mandíbula (mitad delantera, bajo la altura dada).
	if pr.has("sin_barbilla"):
		var quitados := 0
		for t in etiqueta.size():
			if etiqueta[t] != p:
				continue
			var cen := (v[idx[t * 3]] + v[idx[t * 3 + 1]] + v[idx[t * 3 + 2]]) / 3.0
			if cen.y < float(pr.sin_barbilla[0]) and cen.z > float(pr.sin_barbilla[1]):
				etiqueta[t] = -3
				quitados += 1
		print("  ", pr.id, ": ", quitados, " triángulos bajo la barbilla fuera")
	# Fuera los trocitos sueltos (costuras o sombras del color de la prenda en otra parte).
	var mias := PackedInt32Array()
	for t in etiqueta.size():
		if etiqueta[t] == p:
			mias.append(t)
	var sueltos := _islas_pequenas(idx, mias, 25, v)
	for t: int in sueltos:
		etiqueta[t] = -3
	if sueltos.size() > 0:
		print("  ", pr.id, ": ", sueltos.size(), " triángulos sueltos fuera")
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
	# Retoque de altura (p. ej. un gorro que la IA dejó demasiado bajo).
	if pr.has("subir"):
		for k in nv.size():
			nv[k].y += float(pr.subir)
	# Ajuste sobre la base y pesos copiados del vértice de la base más cercano.
	var hs := PackedInt32Array()
	var ws := PackedFloat32Array()
	hs.resize(nv.size() * 4)
	ws.resize(nv.size() * 4)
	var empujados := 0
	var pv := PackedVector3Array()  # forma «peso» copiada de la base
	pv.resize(nv.size())
	for k in nv.size():
		var q := _cercano(nv[k])
		var d := (nv[k] - base_v[q]).dot(base_n[q])
		if d < DESPEGUE and not pr.get("sin_despegue", false):
			nv[k] += base_n[q] * (DESPEGUE - d)
			empujados += 1
		elif pr.has("ceñir") and d > CEÑIDO and nv[k].y < float(pr.ceñir[0]):
			# La parte baja del pelo se arrima a la cabeza: si cuelga separada, desde abajo
			# se ve el fondo entre el pelo y la nuca.
			var f := clampf((float(pr.ceñir[0]) - nv[k].y) / (float(pr.ceñir[0]) - float(pr.ceñir[1])), 0.0, 1.0)
			nv[k] -= base_n[q] * (d - CEÑIDO) * f * f * (3.0 - 2.0 * f)
		# Lo que cuelga delante o detrás del tronco (mochilas, faldas, capas) no va con el brazo aunque
		# el brazo (en T) sea lo más cercano: al bajar los brazos se estiraría en láminas.
		var qp := q
		if absf(nv[k].x) < 0.3 and _es_brazo()[q]:
			qp = _cercano(nv[k], true)
		for w in 4:
			hs[k * 4 + w] = base_h[qp * 4 + w]
			ws[k * 4 + w] = base_w[qp * 4 + w]
		# Pelo, sombreros y accesorios van rígidos con la cabeza: un ala o una melena lejos del cuerpo
		# tendría como vecino más cercano el hombro o el brazo, y al bajar los brazos se estiraría.
		if pr.hueco in ["pelo", "cabeza", "accesorio"]:
			for w in 4:
				hs[k * 4 + w] = _hueso_cabeza() if w == 0 else 0
				ws[k * 4 + w] = 1.0 if w == 0 else 0.0
		# Pelo y gorros no engordan (van sobre la cabeza, que no cambia con el peso).
		pv[k] = Vector3.ZERO if pr.hueco in ["pelo", "cabeza", "accesorio", "forma_cabeza"] else base_peso[q]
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
		# El rayo sale de 3 cm por dentro de la piel: así cuenta también la prenda que ha quedado algo
		# hundida en el cuerpo (si no, la base asoma por encima de ella).
		var desde := base_v[q] - base_n[q] * HUNDIDA
		var c := _celda(base_v[q])
		var hecho := false
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				for dz in range(-1, 2):
					for t: int in rej_t.get(c + Vector3i(dx, dy, dz), PackedInt32Array()):
						var h = Geometry3D.ray_intersects_triangle(desde, base_n[q], nv[ni[t * 3]], nv[ni[t * 3 + 1]], nv[ni[t * 3 + 2]])
						if h != null and desde.distance_to(h) < TAPA + HUNDIDA:
							hecho = true
							break
					if hecho: break
				if hecho: break
			if hecho: break
		tapado[q] = 1 if hecho else 0
	# Huecos sueltos: un triángulo de la base con dos vértices tapados tapa también el tercero (dos
	# pasadas). Con la base fina (60.000 triángulos) quedaban motas de piel o de gris entre la ropa.
	for _p in 2:
		var mas := tapado.duplicate()
		for t in base_i.size() / 3:
			var n_t := tapado[base_i[t * 3]] + tapado[base_i[t * 3 + 1]] + tapado[base_i[t * 3 + 2]]
			if n_t == 2:
				for j in 3:
					mas[base_i[t * 3 + j]] = 1
		tapado = mas
	var cubre := PackedInt32Array()
	# Pelo y gorros van rígidos sobre la cabeza y siempre por fuera: no hace falta esconder el cráneo
	# (y si se esconde, al taparse el pelo con un gorro quedan huecos en la nuca).
	if not pr.hueco in ["pelo", "cabeza", "accesorio", "forma_cabeza"]:
		for t in base_i.size() / 3:
			if tapado[base_i[t * 3]] and tapado[base_i[t * 3 + 1]] and tapado[base_i[t * 3 + 2]]:
				cubre.append(t)
	hechas[pr.id] = {"v": nv, "n": nn, "i": ni, "def": pr}
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = nv
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_TEX_UV] = nu
	arr[Mesh.ARRAY_INDEX] = ni
	arr[Mesh.ARRAY_BONES] = hs
	arr[Mesh.ARRAY_WEIGHTS] = ws
	var forma := []
	forma.resize(Mesh.ARRAY_MAX)
	var fv := PackedVector3Array()
	fv.resize(nv.size())
	var ceros := PackedVector3Array()
	ceros.resize(nv.size())
	for k in nv.size():
		fv[k] = pv[k]
	forma[Mesh.ARRAY_VERTEX] = fv
	forma[Mesh.ARRAY_NORMAL] = nn  # mismas normales (con ceros, Compatibility oscurece al aplicarla)
	var malla := ArrayMesh.new()
	malla.add_blend_shape("peso")
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [forma])
	var mat := ShaderMaterial.new()
	# Doble cara: las prendas son cáscaras abiertas (pelo, bajos, mangas) y por dentro se verían huecas.
	mat.shader = load("res://piips/vinilo_doble.gdshader")
	mat.set_shader_parameter("atlas", tex)
	mat.set_shader_parameter("aplanar", 0.0)
	mat.set_shader_parameter("saturacion", 0.9)
	if mapa_mr != null:
		mat.set_shader_parameter("usar_mr", true)
		mat.set_shader_parameter("mapa_mr", mapa_mr)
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


## Vértices de la base que van con los brazos (para no pegarles nada que esté delante o detrás del tronco).
func _es_brazo() -> PackedByteArray:
	if _brazo.is_empty():
		var huesos := {}
		# (Solo a la altura de los brazos en T: más arriba, las orejas también pasan de x = 0.4 y la
		# cabeza contaría como brazo.)
		for k in base_v.size():
			if absf(base_v[k].x) > 0.45 and base_v[k].y > 0.85 and base_v[k].y < 1.25:
				huesos[base_h[k * 4]] = true
		huesos.erase(_hueso_cabeza())
		_brazo.resize(base_v.size())
		for k in base_v.size():
			_brazo[k] = 1 if huesos.has(base_h[k * 4]) else 0
	return _brazo


var _brazo := PackedByteArray()


func _cercano(p: Vector3, sin_brazo := false) -> int:
	var c := _celda(p)
	var mejor := -1
	var md := INF
	var brazo := _es_brazo() if sin_brazo else PackedByteArray()
	for r in 3:  # amplía la búsqueda si no hay nada cerca
		for dx in range(-1 - r, 2 + r):
			for dy in range(-1 - r, 2 + r):
				for dz in range(-1 - r, 2 + r):
					for q: int in rejilla.get(c + Vector3i(dx, dy, dz), PackedInt32Array()):
						if sin_brazo and brazo[q]:
							continue
						var d := p.distance_squared_to(base_v[q])
						if d < md:
							md = d
							mejor = q
		if mejor >= 0:
			return mejor
	return _cercano(p) if sin_brazo else 0


## Para cada gorro y cada peinado: qué triángulos del pelo quedan debajo del gorro (se esconden al
## llevar los dos; asoma solo lo que sobresale). Se guarda en el gorro como «cubre_<peinado>».
const SECTORES_ALA := 48
const MARGEN_ALA := 0.02  # el pelo se esconde desde 2 cm por encima del borde inferior del gorro


func _centro_xz(v: PackedVector3Array) -> Vector2:
	var caja := AABB(v[0], Vector3.ZERO)
	for p in v:
		caja = caja.expand(p)
	var c := caja.get_center()
	return Vector2(c.x, c.z)


## Altura del borde inferior del gorro en cada sector alrededor de la cabeza (suavizada).
func _borde_gorro(v: PackedVector3Array) -> PackedFloat32Array:
	var c := _centro_xz(v)
	var b := PackedFloat32Array()
	b.resize(SECTORES_ALA)
	b.fill(INF)
	for p in v:
		var s := _sector(Vector2(p.x - c.x, p.z - c.y))
		b[s] = minf(b[s], p.y)
	var r := PackedFloat32Array()
	r.resize(SECTORES_ALA)
	for s in SECTORES_ALA:
		var suma := 0.0
		var n := 0
		for o in [-1, 0, 1]:
			var y := b[(s + o + SECTORES_ALA) % SECTORES_ALA]
			if y < INF:
				suma += y
				n += 1
		r[s] = suma / n if n > 0 else 0.0
	return r


func _sector(d: Vector2) -> int:
	return int(fposmod(d.angle(), TAU) / TAU * SECTORES_ALA) % SECTORES_ALA


func _borde_en(borde: PackedFloat32Array, d: Vector2) -> float:
	return borde[_sector(d)]


func _gorros_sobre_pelo() -> void:
	for g: String in hechas:
		if not hechas[g].def.get("tapa_pelo", false):
			continue
		var gv: PackedVector3Array = hechas[g].v
		var gi: PackedInt32Array = hechas[g].i
		var rej := {}
		for t in gi.size() / 3:
			var c := _celda((gv[gi[t * 3]] + gv[gi[t * 3 + 1]] + gv[gi[t * 3 + 2]]) / 3.0)
			if not rej.has(c):
				rej[c] = PackedInt32Array()
			rej[c].append(t)
		var malla: ArrayMesh = load(SALIDA + g + ".res")
		for h: String in hechas:
			if hechas[h].def.hueco != "pelo":
				continue
			var hv: PackedVector3Array = hechas[h].v
			var hn: PackedVector3Array = hechas[h].n
			var hi: PackedInt32Array = hechas[h].i
			var tapado := PackedByteArray()
			tapado.resize(hv.size())
			for k in hv.size():
				var desde := hv[k] + hn[k] * 0.002
				var c := _celda(hv[k])
				var hecho := false
				for dx in range(-3, 4):
					for dy in range(-3, 4):
						for dz in range(-3, 4):
							for t: int in rej.get(c + Vector3i(dx, dy, dz), PackedInt32Array()):
								# Hacia fuera (pelo bajo el gorro) y hacia dentro (pelo que lo atravesaría).
								for sentido in [1.0, -1.0]:
									var hit = Geometry3D.ray_intersects_triangle(desde, hn[k] * sentido, gv[gi[t * 3]], gv[gi[t * 3 + 1]], gv[gi[t * 3 + 2]])
									if hit != null and desde.distance_to(hit) < (0.2 if sentido > 0.0 else 0.22):
										hecho = true
								if hecho:
									break
							if hecho: break
						if hecho: break
					if hecho: break
				tapado[k] = 1 if hecho else 0
			# Por detrás y por los lados manda la línea del borde del gorro: por encima se esconde todo,
			# por debajo nada (si no, el pelo bajo el ala sale a trozos). Por delante se mantiene
			# lo de los rayos, para que el flequillo no tape los ojos.
			var borde := _borde_gorro(gv)
			var centro := _centro_xz(gv)
			for k in hv.size():
				var d := Vector2(hv[k].x - centro.x, hv[k].z - centro.y)
				var delante := d.y > 0.0 and absf(d.angle_to(Vector2(0, 1))) < deg_to_rad(55.0)
				var bajo_ala := hv[k].y < _borde_en(borde, d) + MARGEN_ALA
				if not bajo_ala:
					tapado[k] = 1
				elif not delante:
					tapado[k] = 0
			var cubre := PackedInt32Array()
			for t in hi.size() / 3:
				if tapado[hi[t * 3]] and tapado[hi[t * 3 + 1]] and tapado[hi[t * 3 + 2]]:
					cubre.append(t)
			cubre = _sin_islas(hi, cubre, 20, hv)
			malla.set_meta("cubre_" + h, cubre)
			print("gorro ", g, " tapa ", cubre.size(), " de ", hi.size() / 3, " triángulos de ", h)
		ResourceSaver.save(malla, SALIDA + g + ".res")


## Triángulos (de la lista «tris») que forman grupos unidos de menos de «minimo».
## Los vértices en la misma posición cuentan como el mismo (la malla viene partida en las costuras de la textura).
func _islas_pequenas(idx: PackedInt32Array, tris: PackedInt32Array, minimo: int, pos: PackedVector3Array) -> PackedInt32Array:
	var por_vert := {}
	for t in tris:
		for k in 3:
			var v := pos[idx[t * 3 + k]].snappedf(0.0005)
			if not por_vert.has(v):
				por_vert[v] = []
			por_vert[v].append(t)
	var visto := {}
	var r := PackedInt32Array()
	for t0 in tris:
		if visto.has(t0):
			continue
		var grupo := [t0]
		visto[t0] = true
		var i := 0
		while i < grupo.size():
			var t: int = grupo[i]
			i += 1
			for k in 3:
				for o: int in por_vert[pos[idx[t * 3 + k]].snappedf(0.0005)]:
					if not visto.has(o):
						visto[o] = true
						grupo.append(o)
		if grupo.size() < minimo:
			for t: int in grupo:
				r.append(t)
	return r


## Añade a «cubre» los trozos sueltos (menos de «minimo» triángulos unidos) que quedarían a la vista.
func _sin_islas(idx: PackedInt32Array, cubre: PackedInt32Array, minimo: int, pos: PackedVector3Array) -> PackedInt32Array:
	var fuera := {}
	for t in cubre:
		fuera[t] = true
	var nt := idx.size() / 3
	var por_vert := {}
	for t in nt:
		if fuera.has(t):
			continue
		for k in 3:
			var v := pos[idx[t * 3 + k]].snappedf(0.0005)
			if not por_vert.has(v):
				por_vert[v] = []
			por_vert[v].append(t)
	var visto := {}
	var extra := PackedInt32Array()
	for t0 in nt:
		if fuera.has(t0) or visto.has(t0):
			continue
		var grupo := [t0]
		visto[t0] = true
		var i := 0
		while i < grupo.size():
			var t: int = grupo[i]
			i += 1
			for k in 3:
				for o: int in por_vert[pos[idx[t * 3 + k]].snappedf(0.0005)]:
					if not visto.has(o):
						visto[o] = true
						grupo.append(o)
		if grupo.size() < minimo:
			for t: int in grupo:
				extra.append(t)
	var r := cubre.duplicate()
	r.append_array(extra)
	return r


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
	var centro_x := cab.get_center().x
	var centro_z := cab.get_center().z - cab.size.z * float(conf.get("atras", 0.0))
	if conf.get("ajuste", "") == "hueco":
		# Pelucas: se ajusta el hueco interior (donde entra la cabeza) al cráneo, no el contorno de las puntas.
		var hueco := _hueco_interior(src)
		var sx: float = cab.size.x * float(conf.holgura) / hueco.size.x
		var sz: float = cab.size.z * float(conf.holgura) / hueco.size.z
		var sy2: float = (sx + sz) * 0.5
		var pos2 := Vector3(centro_x - hueco.get_center().x * sx, 0, centro_z - hueco.get_center().z * sz)
		pos2.y = cab.end.y + cab.size.y * float(conf.get("arriba", 0.0)) - hueco.end.y * sy2
		print("  hueco de ", conf.id, ": ", hueco, " escala ", Vector3(sx, sy2, sz))
		if conf.get("abrir_cara", false):
			_abrir_cara(src, hueco)
		_guardar_rigida(conf, Transform3D(Basis.from_scale(Vector3(sx, sy2, sz)), pos2) * src.transform, src, cab, sk, pos2.y + hueco.position.y * sy2)
		glb.free()
		return
	var s: float = cab.size.x * float(conf.ancho) / caja.size.x
	var sy: float = s * float(conf.get("aplastar", 1.0))  # aplastar en Y (gorro menos alto)
	var pos := Vector3(centro_x - caja.get_center().x * s, 0, centro_z - caja.get_center().z * s)
	if conf.has("borde"):
		# El borde de abajo queda a esa fracción de la altura del cráneo (desde arriba).
		pos.y = cab.end.y - cab.size.y * float(conf.borde) - caja.position.y * sy
	else:
		pos.y = cab.end.y + cab.size.y * float(conf.get("arriba", 0.0)) - caja.end.y * sy
	var en_esqueleto := Transform3D(Basis.from_scale(Vector3(s, sy, s)), pos) * src.transform
	_guardar_rigida(conf, en_esqueleto, src, cab, sk, pos.y + caja.position.y * sy)
	glb.free()


func _guardar_rigida(conf: Dictionary, en_esqueleto: Transform3D, src: MeshInstance3D, cab: AABB, sk: Skeleton3D, borde_y: float) -> void:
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
		var borde_esq := borde_y + cab.size.y * 0.06
		raiz.set_meta("corte_pelo", (sk.get_bone_global_rest(hueso).affine_inverse() * Vector3(0, borde_esq, 0)).y)
	var ps := PackedScene.new()
	ps.pack(raiz)
	var ruta: String = SALIDA + conf.id + ".tscn"
	print("pieza ", conf.id, " → ", ruta, " err=", ResourceSaver.save(ps, ruta))


## Quita el pelo de delante por debajo de la mandíbula (la IA cierra el hueco de la cara por abajo
## y queda un anillo bajo la barbilla). Las patillas, a los lados, se quedan.
func _abrir_cara(src: MeshInstance3D, hueco: AABB) -> void:
	var a := src.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var c := hueco.get_center()
	var quedan := PackedInt32Array()
	var quitados := 0
	for t in idx.size() / 3:
		var cen := src.transform * ((v[idx[t * 3]] + v[idx[t * 3 + 1]] + v[idx[t * 3 + 2]]) / 3.0)
		var delante := cen.z > c.z + hueco.size.z * 0.05
		var abajo := cen.y < c.y - hueco.size.y * 0.12
		var centro := absf(cen.x - c.x) < hueco.size.x * 0.4
		if delante and abajo and centro:
			quitados += 1
			continue
		quedan.append(idx[t * 3]); quedan.append(idx[t * 3 + 1]); quedan.append(idx[t * 3 + 2])
	a[Mesh.ARRAY_INDEX] = quedan
	var mat := src.mesh.surface_get_material(0)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, mat)
	src.mesh = m
	print("  ", quitados, " triángulos quitados bajo la barbilla")


## Caja del hueco interior de una peluca: desde el centro, en muchas direcciones (menos hacia abajo),
## el vértice más cercano dentro de un cono de 5°; se toman los percentiles 5–95 (sin puntas sueltas).
func _hueco_interior(src: MeshInstance3D) -> AABB:
	var v: PackedVector3Array = src.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var c := src.mesh.get_aabb().get_center()
	var dirs := PackedVector3Array()
	var radios := PackedFloat32Array()
	for k in v.size():
		var d := v[k] - c
		radios.append(d.length())
		dirs.append(d.normalized())
	var cono := cos(deg_to_rad(5.0))
	var xs := []
	var ys := []
	var zs := []
	for el in range(-30, 85, 8):
		for az in range(-180, 180, 8):
			var e := deg_to_rad(el)
			var a := deg_to_rad(az)
			var dir := Vector3(cos(e) * sin(a), sin(e), cos(e) * cos(a))
			var mejor := -1
			for k in v.size():
				if dirs[k].dot(dir) > cono and (mejor < 0 or radios[k] < radios[mejor]):
					mejor = k
			if mejor >= 0:
				var p := src.transform * v[mejor]
				xs.append(p.x); ys.append(p.y); zs.append(p.z)
	xs.sort(); ys.sort(); zs.sort()
	var lo := Vector3(xs[xs.size() * 5 / 100], ys[ys.size() * 5 / 100], zs[zs.size() * 5 / 100])
	var hi := Vector3(xs[xs.size() * 95 / 100], ys[ys.size() * 95 / 100], zs[zs.size() * 95 / 100])
	return AABB(lo, hi - lo)
