# Pone el esqueleto de KayKit (Rig_Medium) al Piip base de Antonio (malla sin rigging)
# y guarda una escena lista: res://piips/fuentes/plaii/piip_base_rig.scn
#
# - Huesos de KayKit con sus orientaciones (así valen sus animaciones), movidos a las
#   articulaciones medidas en la malla. Reposo en T (como KayKit); la malla está en A:
#   la pose de enlace gira los brazos hasta la malla.
# - Pesos por distancia a cada hueso, con zonas (cabeza, brazos, piernas, tronco) para que no se mezclen.
# - Animaciones de KayKit sin pistas de posición (salvo la cadera, escalada), para conservar las medidas nuevas.
#
# Uso: godot --headless --path . -s res://piips/herramientas/rigar_base.gd
extends SceneTree

const MALLA := "res://piips/fuentes/plaii/piip_base.glb"
const KAYKIT := "res://piips/fuentes/kaykit/Rogue.glb"
const SALIDA := "res://piips/fuentes/plaii/piip_base_rig.scn"
const SUBIR := 1.0  # la malla va de y=-1 a y=0,97: se sube para que los pies queden en 0

# Articulaciones medidas en la malla (espacio de la malla, ya subida). Lado .l = +X.
# Modelo del 3-12 (ropa interior gris), en pose T: brazos horizontales a la altura del pecho.
# Base de Hunyuan (5-12): mismas medidas, pero los brazos van 4 cm hacia delante.
const J := {
	"hips": Vector3(0, 0.55, 0.0),
	"spine": Vector3(0, 0.70, 0.0),
	"chest": Vector3(0, 0.88, 0.0),
	"head": Vector3(0, 1.12, 0.0),
	"upperleg": Vector3(0.13, 0.49, 0.0),
	"lowerleg": Vector3(0.13, 0.30, 0.0),
	"foot": Vector3(0.13, 0.14, 0.0),
	"toes": Vector3(0.13, 0.04, 0.15),
	"upperarm": Vector3(0.29, 0.965, 0.04),
	"lowerarm": Vector3(0.47, 0.965, 0.04),
	"wrist": Vector3(0.64, 0.965, 0.04),
	"hand": Vector3(0.70, 0.965, 0.04),
	"handslot": Vector3(0.80, 0.965, 0.04),
}
# Textura limpia y máscara de piel (herramientas/limpiar_piel.py).
const TEXTURA := "res://piips/fuentes/plaii/piip_base_piel.png"
const MASCARA := "res://piips/fuentes/plaii/piip_base_mascara.png"
const CADENA_BRAZO := ["upperarm", "lowerarm", "wrist", "hand", "handslot"]


func _init() -> void:
	# --- esqueleto de KayKit ---
	var kk: Node3D = load(KAYKIT).instantiate()
	var sk_kk: Skeleton3D = kk.find_children("*", "Skeleton3D", true, false)[0]
	var ap_kk: AnimationPlayer = kk.find_children("*", "AnimationPlayer", true, false)[0]
	var sk: Skeleton3D = sk_kk.duplicate(0)
	for h in sk.get_children():
		sk.remove_child(h)
		h.free()
	var n := sk.get_bone_count()
	var kk_global: Array[Transform3D] = []
	for i in n:
		kk_global.append(sk_kk.get_bone_global_rest(i))

	# --- objetivos en T: núcleo y piernas en su sitio; brazos con la dirección de KayKit y el largo medido ---
	var objetivo := {}
	for nombre: String in ["hips", "spine", "chest", "head"]:
		objetivo[nombre] = J[nombre]
	for lado in ["l", "r"]:
		var sx := 1.0 if lado == "l" else -1.0
		for parte: String in ["upperleg", "lowerleg", "foot", "toes"]:
			var p: Vector3 = J[parte]
			objetivo[parte + "." + lado] = Vector3(p.x * sx, p.y, p.z)
		var pos: Vector3 = _lado(J.upperarm, sx)
		objetivo["upperarm." + lado] = pos
		for k in range(1, CADENA_BRAZO.size()):
			var largo: float = _lado(J[CADENA_BRAZO[k]], sx).distance_to(_lado(J[CADENA_BRAZO[k - 1]], sx))
			var a := kk_global[sk.find_bone(CADENA_BRAZO[k - 1] + "." + lado)].origin
			var b := kk_global[sk.find_bone(CADENA_BRAZO[k] + "." + lado)].origin
			pos += (b - a).normalized() * largo
			objetivo[CADENA_BRAZO[k] + "." + lado] = pos
	# Ayudas de IK de KayKit: escala de altura.
	var escala_alto: float = J.hips.y / kk_global[sk.find_bone("hips")].origin.y

	# --- reposo nuevo (padres antes que hijos) ---
	var global_nuevo: Array[Transform3D] = []
	global_nuevo.resize(n)
	for i in n:
		var nombre := sk.get_bone_name(i)
		var padre := sk.get_bone_parent(i)
		var g := kk_global[i]
		if objetivo.has(nombre):
			g.origin = objetivo[nombre]
		elif nombre != "root":
			g.origin = g.origin * Vector3(1, escala_alto, 1)
		global_nuevo[i] = g
		var local := g if padre < 0 else global_nuevo[padre].affine_inverse() * g
		sk.set_bone_rest(i, local)
		sk.set_bone_pose(i, local)

	# --- pose de enlace: brazos girados de T a la pose A de la malla ---
	var enlace := global_nuevo.duplicate()
	for lado in ["l", "r"]:
		var sx := 1.0 if lado == "l" else -1.0
		var ids := CADENA_BRAZO.map(func(p): return sk.find_bone(p + "." + lado))
		for k in CADENA_BRAZO.size() - 1:
			var pivote: Vector3 = enlace[ids[k]].origin
			var actual: Vector3 = (enlace[ids[k + 1]].origin - pivote).normalized()
			var deseada: Vector3 = (_lado(J[CADENA_BRAZO[k + 1]], sx) - _lado(J[CADENA_BRAZO[k]], sx)).normalized()
			var giro := _giro(actual, deseada)
			for m in range(k, ids.size()):
				var t: Transform3D = enlace[ids[m]]
				enlace[ids[m]] = Transform3D(giro * t.basis, pivote + giro * (t.origin - pivote))

	# --- malla y pesos ---
	var glb: Node3D = load(MALLA).instantiate()
	var mi_src: MeshInstance3D = glb.find_children("*", "MeshInstance3D", true, false)[0]
	var a := mi_src.mesh.surface_get_arrays(0)
	var textura: Texture2D = load(TEXTURA)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for k in v.size():
		v[k] = mi_src.transform * v[k] + Vector3(0, SUBIR, 0)
	a[Mesh.ARRAY_VERTEX] = v
	# Segmentos (pose de enlace) por hueso.
	var seg := {}
	var unir := func(h: String, hasta: Vector3) -> void:
		var i := sk.find_bone(h)
		seg[i] = [enlace[i].origin, hasta]
	unir.call("hips", J.spine)
	unir.call("spine", J.chest)
	unir.call("chest", J.head)
	unir.call("head", J.head + Vector3(0, 0.8, 0))
	for lado in ["l", "r"]:
		var sx := 1.0 if lado == "l" else -1.0
		unir.call("upperleg." + lado, _lado(J.lowerleg, sx))
		unir.call("lowerleg." + lado, _lado(J.foot, sx))
		unir.call("foot." + lado, _lado(J.toes, sx))
		unir.call("toes." + lado, _lado(J.toes, sx) + Vector3(0, 0, 0.1))
		for k in 4:
			unir.call(CADENA_BRAZO[k] + "." + lado, enlace[sk.find_bone(CADENA_BRAZO[k + 1] + "." + lado)].origin)
	var huesos := PackedInt32Array()
	var pesos := PackedFloat32Array()
	huesos.resize(v.size() * 4)
	pesos.resize(v.size() * 4)
	var cuenta := {}
	for k in v.size():
		var cands := _candidatos(sk, v[k])
		var lista := []
		for i: int in cands:
			var d := _dist_seg(v[k], seg[i][0], seg[i][1])
			lista.append([1.0 / pow(d + 0.03, 4.0), i])
		lista.sort_custom(func(x, y): return x[0] > y[0])
		lista = lista.slice(0, 3)
		var total := 0.0
		for e in lista:
			total += e[0]
		for w in 4:
			if w < lista.size():
				huesos[k * 4 + w] = lista[w][1]
				pesos[k * 4 + w] = lista[w][0] / total
			else:
				huesos[k * 4 + w] = 0
				pesos[k * 4 + w] = 0.0
		var dom := sk.get_bone_name(lista[0][1])
		cuenta[dom] = cuenta.get(dom, 0) + 1
	print("vértices por hueso dominante: ", cuenta)
	a[Mesh.ARRAY_BONES] = huesos
	a[Mesh.ARRAY_WEIGHTS] = pesos
	a[Mesh.ARRAY_TANGENT] = null
	# Forma de mezcla «peso»: inflar por la normal, según la zona (pesos de cada hueso).
	# Valor 1 = gordito; -0,6 = delgado (MeshInstance3D admite valores negativos).
	var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var peso_v := PackedVector3Array()
	peso_v.resize(v.size())
	var nombres := []
	for i in n:
		nombres.append(sk.get_bone_name(i))
	for k in v.size():
		var cuanto := 0.0
		for w in 4:
			cuanto += pesos[k * 4 + w] * _inflado(String(nombres[huesos[k * 4 + w]]), v[k])
		peso_v[k] = nrm[k] * cuanto  # diferencia respecto a la malla (modo relativo)
	var forma := []
	forma.resize(Mesh.ARRAY_MAX)
	var ceros := PackedVector3Array()
	ceros.resize(v.size())
	forma[Mesh.ARRAY_VERTEX] = peso_v
	forma[Mesh.ARRAY_NORMAL] = nrm  # mismas normales (con ceros, Compatibility oscurece al aplicarla)
	var malla := ArrayMesh.new()
	malla.add_blend_shape("peso")
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [forma])
	# Enlace: un bind por hueso (índice = índice del hueso).
	var skin := Skin.new()
	for i in n:
		skin.add_named_bind(sk.get_bone_name(i), enlace[i].affine_inverse())
	var mat := ShaderMaterial.new()
	mat.shader = load("res://piips/vinilo.gdshader")
	mat.set_shader_parameter("atlas", textura)
	mat.set_shader_parameter("aplanar", 0.0)
	mat.set_shader_parameter("saturacion", 0.9)
	mat.set_shader_parameter("mascara_piel", load(MASCARA))
	mat.set_shader_parameter("usar_mascara", true)
	mat.set_shader_parameter("color_piel", Color("#c98d68"))
	malla.surface_set_material(0, mat)

	# --- escena ---
	var raiz := Node3D.new()
	raiz.name = "PiipBase"
	var rig := Node3D.new()
	rig.name = "Rig"
	raiz.add_child(rig)
	rig.add_child(sk)
	sk.name = "Skeleton3D"
	var mi := MeshInstance3D.new()
	mi.name = "Piip_Body"
	mi.mesh = malla
	mi.skin = skin
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	raiz.add_child(ap)
	var lib: AnimationLibrary = ap_kk.get_animation_library("").duplicate(true)
	for nombre in lib.get_animation_list():
		var an: Animation = lib.get_animation(nombre)
		for t in range(an.get_track_count() - 1, -1, -1):
			if an.track_get_type(t) != Animation.TYPE_POSITION_3D:
				continue
			var hueso := String(an.track_get_path(t).get_concatenated_subnames())
			if hueso == "hips":
				for c in an.track_get_key_count(t):
					an.track_set_key_value(t, c, an.track_get_key_value(t, c) * escala_alto)
			elif hueso != "root":
				an.remove_track(t)
	ap.add_animation_library("", lib)
	for nodo in [rig, sk, mi, ap]:
		nodo.owner = raiz
	var ps := PackedScene.new()
	ps.pack(raiz)
	var err := ResourceSaver.save(ps, SALIDA)
	print("guardado ", SALIDA, " err=", err, " huesos=", n, " vértices=", v.size())
	kk.free()
	glb.free()
	quit()


## Cuánto se infla (en unidades de la malla, que mide 2 de alto) cada zona con «peso» = 1.
func _inflado(hueso: String, p: Vector3) -> float:
	var base := hueso.get_slice(".", 0)
	match base:
		"hips":
			return 0.075
		"spine":
			# Tripa: más por delante.
			return 0.06 + 0.03 * smoothstep(-0.05, 0.2, p.z)
		"chest":
			# Se apaga hacia el cuello (si no, sube hasta la barbilla).
			return 0.045 * (1.0 - smoothstep(J.chest.y + 0.08, J.head.y, p.y))
		"upperarm":
			return 0.035
		"lowerarm":
			return 0.022
		"upperleg":
			return 0.06
		"lowerleg":
			return 0.03
		"head":
			# Nada: la cara proyectada va pegada al hueso y quedaría tapada.
			return 0.0
	return 0.0


func _lado(p: Vector3, sx: float) -> Vector3:
	return Vector3(p.x * sx, p.y, p.z)


func _giro(desde: Vector3, hacia: Vector3) -> Basis:
	var eje := desde.cross(hacia)
	if eje.length() < 1e-6:
		return Basis()
	return Basis(eje.normalized(), desde.angle_to(hacia))


func _dist_seg(p: Vector3, a: Vector3, b: Vector3) -> float:
	return p.distance_to(Geometry3D.get_closest_point_to_segment(p, a, b))


## Huesos que pueden mover un vértice según la zona del cuerpo.
func _candidatos(sk: Skeleton3D, p: Vector3) -> Array:
	var b := func(nombres: Array) -> Array: return nombres.map(func(x): return sk.find_bone(x))
	var lado := "l" if p.x >= 0.0 else "r"
	var sx := 1.0 if lado == "l" else -1.0
	# Cabeza (por encima del cuello). En la base de Hunyuan la barbilla y la parte de abajo de la cabeza
	# bajan hasta y = 1,10: lo que está ahí fuera del cilindro del cuello también es cabeza (si no, al
	# ponerse en postura se estiraba como una aleta bajo la barbilla).
	if p.y > J.head.y + 0.05 or (p.y > J.head.y - 0.025 and Vector2(p.x, p.z).length() > 0.135):
		return b.call(["head"])
	# Brazo: cerca del eje del brazo (en 3D, pose A), por debajo del hombro.
	# Radio algo mayor en la mano. Así la cara interior del brazo, pegada al tronco, va con el brazo.
	if p.y < J.upperarm.y + 0.1:
		var d_brazo := INF
		for k in CADENA_BRAZO.size() - 1:
			var a := _lado(J[CADENA_BRAZO[k]], sx)
			var c := _lado(J[CADENA_BRAZO[k + 1]], sx)
			var radio := 0.085 if k < 2 else 0.12
			if k == CADENA_BRAZO.size() - 2:
				c += (c - a).normalized() * 0.08  # puntas de los dedos
			d_brazo = minf(d_brazo, _dist_seg(p, a, c) - radio)
		var hombro := _lado(J.upperarm, sx)
		# Por debajo del codo hay hueco entre brazo y tronco: todo lo que queda fuera es brazo.
		# Y más allá del hombro todo es brazo o mano (los pulgares de la base de Hunyuan suben y salen
		# hacia delante, fuera del radio de la mano, y se quedaban con el tronco: aletas al bajar los brazos).
		var fuera := (absf(p.x) > 0.42 and p.y < J.lowerarm.y) or absf(p.x) > 0.5
		# La parte alta del hombro (por encima del eje y hacia dentro) va con el pecho:
		# sin clavícula, si sigue al brazo se hunde al levantarlo.
		var techo_hombro := p.y > hombro.y + 0.02 and absf(p.x) < absf(hombro.x) + 0.06
		if fuera or (not techo_hombro and d_brazo < 0.0 and (p.y < hombro.y - 0.04 or absf(p.x) > absf(hombro.x))):
			var l := ["upperarm." + lado, "lowerarm." + lado, "wrist." + lado, "hand." + lado]
			if p.y > J.upperarm.y - 0.12:
				l.append("chest")
			return b.call(l)
	# Piernas (por debajo de la entrepierna).
	if p.y < J.upperleg.y - 0.02:
		var l := ["upperleg." + lado, "lowerleg." + lado, "foot." + lado, "toes." + lado]
		if p.y > J.upperleg.y - 0.12:
			l.append("hips")
		return b.call(l)
	# Tronco.
	var l := ["hips", "spine", "chest", "head"]
	if p.y < J.hips.y:
		l.append_array(["upperleg." + lado])
	if p.y > J.upperarm.y - 0.12:
		l.append("upperarm." + lado)
	return b.call(l)


## x del eje del brazo (pose A) a una altura; 0 si la altura no es de brazo.
func _x_brazo(y: float) -> float:
	for k in CADENA_BRAZO.size() - 1:
		var a: Vector3 = J[CADENA_BRAZO[k]]
		var c: Vector3 = J[CADENA_BRAZO[k + 1]]
		if y <= a.y and y >= c.y:
			return lerpf(a.x, c.x, (a.y - y) / (a.y - c.y))
	if y > J.upperarm.y:
		return J.upperarm.x
	return 0.0 if y < J.handslot.y - 0.08 else J.handslot.x
