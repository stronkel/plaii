## Un Piip: monta el cuerpo de un paquete CC0, le pone el material de vinilo, la cara
## (textura compuesta sobre una malla que copia la cabeza) y una postura fija.
##
## Uso:
##   var p := Piip.new()
##   add_child(p)
##   await p.construir({"base": "kaykit", "cuerpo": "Rogue", "cabeza": "Mage", "postura": "saludo"})
class_name Piip
extends Node3D

const POSTURAS := ["pie", "saludo", "victoria", "pensando", "senalar", "jarras", "trofeo"]
const NOMBRES_POSTURA := {"pie": "De pie", "saludo": "Saludo", "victoria": "¡Victoria!",
	"pensando": "Pensando", "senalar": "Señalar", "jarras": "En jarras", "trofeo": "Con trofeo"}

const VINILO := preload("res://piips/vinilo.gdshader")
const CARA := preload("res://piips/cara.gdshader")

var conf: Dictionary = {}
var base: Dictionary = {}
var modelo: Node3D
var esqueleto: Skeleton3D
var animador: AnimationPlayer
var dibujo_cara: PiipCaraDibujo
var _vista_cara: SubViewport
var _ik: Dictionary = {}          # "l"/"r" → TwoBoneIK3D
var _objetivos: Dictionary = {}   # "l"/"r" → [objetivo, polo]
var _barbilla: Node3D
var _objeto: Node3D
var _cuerpo: MeshInstance3D       # malla de la base (plaii)
var _cuerpo_arrays: Array = []    # sus arrays originales, para esconder lo que tapa la ropa
var _cuerpo_original: ArrayMesh
var _prendas := {}                # hueco → MeshInstance3D
var _piezas := {}                 # hueco → Node3D
var _cabeza_ba: BoneAttachment3D
var _cara_ba: BoneAttachment3D
var _mat_cuerpo: ShaderMaterial
var _prop: PiipProporciones
var cuerpo := {"altura": 0.0, "peso": 0.0, "cabeza": 0.0, "cabeza_ancho": 0.0}
var _marcas := {}                 # papel → BoneAttachment3D (posición final, tras proporciones)


func construir(c: Dictionary) -> void:
	conf = c
	base = PiipBases.de(c.get("base", "kaykit"))
	match base.id:
		"kaykit": _montar_kaykit()
		"plaii": _montar_plaii()
		_: _montar_quaternius()
	esqueleto = modelo.find_children("*", "Skeleton3D", true, false)[0]
	animador = modelo.find_children("*", "AnimationPlayer", true, false)[0]
	_prop = PiipProporciones.new()
	_prop.escalas = base.escala.duplicate()
	esqueleto.add_child(_prop)
	esqueleto.move_child(_prop, 0)
	poner_cuerpo(c.get("cuerpo", {}))
	_montar_ik()
	_sombra()
	await poner_postura(c.get("postura", "pie"))


# ---------------------------------------------------------------- montaje

func _montar_kaykit() -> void:
	var cuerpo: String = conf.get("cuerpo", "Rogue")
	modelo = load(base.modelos[cuerpo]).instantiate()
	add_child(modelo)
	var sk: Skeleton3D = modelo.find_children("*", "Skeleton3D", true, false)[0]
	# Fuera armas, capas y sombreros del paquete (llegarán como accesorios propios).
	for ba in sk.find_children("*", "BoneAttachment3D", false, false):
		ba.visible = false
	# Cabeza de otro modelo del mismo paquete (mismo esqueleto).
	var cab_mi: MeshInstance3D = sk.get_node(cuerpo + "_Head")
	var cabeza: String = conf.get("cabeza", cuerpo)
	if cabeza != cuerpo:
		var otro: Node3D = load(base.modelos[cabeza]).instantiate()
		var src: MeshInstance3D = otro.find_children(cabeza + "_Head", "MeshInstance3D", true, false)[0]
		cab_mi.mesh = src.mesh
		cab_mi.skin = src.skin
		otro.free()
	# Material de vinilo en cada pieza, con su propio atlas.
	var colores: Dictionary = conf.get("colores", {})
	for mi: MeshInstance3D in sk.find_children("*", "MeshInstance3D", false, false):
		var orig := mi.mesh.surface_get_material(0)
		var atlas: Texture2D = orig.albedo_texture if orig is BaseMaterial3D else null
		var mat := ShaderMaterial.new()
		mat.shader = VINILO
		mat.set_shader_parameter("atlas", atlas)
		if not juguete():
			mat.set_shader_parameter("aplanar", 0.0)
			mat.set_shader_parameter("envolver", 0.0)
		var slot := 0
		if colores.has("piel"):
			_tintar(mat, slot, base.celda_piel, colores.piel, atlas)
			slot += 1
		if mi == cab_mi and colores.has("pelo"):
			_tintar(mat, slot, Vector2i(1, 0), colores.pelo, atlas)
			slot += 1
		mi.material_override = mat
	# Quitar los ojos y cejas modelados (la cara nueva va en textura) y, con el acabado de juguete,
	# aplanar la nariz y suavizar las facetas.
	var tris_piel := _quitar_ojos(cab_mi, juguete())
	if juguete():
		for mi: MeshInstance3D in sk.find_children("*", "MeshInstance3D", false, false):
			_suavizar(mi)
	_montar_cara(sk, tris_piel, base.huesos.cabeza)


func _montar_quaternius() -> void:
	modelo = load(base.modelos["Maniqui"]).instantiate()
	add_child(modelo)
	var sk: Skeleton3D = modelo.find_children("*", "Skeleton3D", true, false)[0]
	var mi: MeshInstance3D = sk.find_children("*", "MeshInstance3D", false, false)[0]
	var colores: Dictionary = conf.get("colores", {})
	var col := {
		"piel": Color(colores.get("piel", "#f3c9a6")),
		"camiseta": Color(colores.get("camiseta", "#2fa39a")),
		"pantalon": Color(colores.get("pantalon", "#3b4f7a")),
		"zapatos": Color(colores.get("zapatos", "#f08a3c")),
	}
	# Pintar cada vértice según el hueso que más lo mueve (el maniquí no trae ropa).
	var nueva := ArrayMesh.new()
	var tris_cabeza := PackedVector3Array()
	var hueso_cab := sk.find_bone(base.huesos.cabeza)
	for s in mi.mesh.get_surface_count():
		var a := mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var huesos: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var pesos: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var por_vert := huesos.size() / v.size()
		var colors := PackedColorArray()
		colors.resize(v.size())
		var dominante := PackedInt32Array()
		dominante.resize(v.size())
		for k in v.size():
			var mejor := 0
			for w in por_vert:
				if pesos[k * por_vert + w] > pesos[k * por_vert + mejor]:
					mejor = w
			var hb := _hueso_de_bind(mi, sk, huesos[k * por_vert + mejor])
			dominante[k] = hb
			colors[k] = col[_zona(sk.get_bone_name(hb))]
		a[Mesh.ARRAY_COLOR] = colors
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for t in range(0, idx.size(), 3):
			if dominante[idx[t]] == hueso_cab and dominante[idx[t + 1]] == hueso_cab and dominante[idx[t + 2]] == hueso_cab:
				tris_cabeza.append(v[idx[t]]); tris_cabeza.append(v[idx[t + 1]]); tris_cabeza.append(v[idx[t + 2]])
		var fmt: int = mi.mesh.surface_get_format(s) & (Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		nueva.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, fmt)
	mi.mesh = nueva
	var mat := ShaderMaterial.new()
	mat.shader = VINILO
	mat.set_shader_parameter("usar_atlas", false)
	mi.material_override = mat
	# Bajar el cuerpo lo que se acortan las piernas.
	var pierna := sk.get_bone_global_rest(sk.find_bone("thigh_l")).origin.distance_to(
		sk.get_bone_global_rest(sk.find_bone("foot_l")).origin)
	modelo.position.y -= pierna * float(base.bajar) * sk.global_transform.basis.get_scale().y
	_montar_cara(sk, tris_cabeza, base.huesos.cabeza)


func _montar_plaii() -> void:
	modelo = load(base.modelos["Base"]).instantiate()
	add_child(modelo)
	var sk: Skeleton3D = modelo.find_children("*", "Skeleton3D", true, false)[0]
	var mi: MeshInstance3D = sk.find_children("*", "MeshInstance3D", false, false)[0]
	_cuerpo = mi
	# Malla y material propios (los del recurso los comparten todos los Piips y cada uno tiene su piel).
	mi.mesh = mi.mesh.duplicate()
	_mat_cuerpo = (mi.mesh.surface_get_material(0) as ShaderMaterial).duplicate()
	mi.mesh.surface_set_material(0, _mat_cuerpo)
	_mat_cuerpo.set_shader_parameter("ref_piel", ref_piel(_mat_cuerpo))
	_cuerpo_original = mi.mesh
	_cuerpo_arrays = mi.mesh.surface_get_arrays(0)
	if conf.has("color_piel"):
		_mat_cuerpo.set_shader_parameter("color_piel", Color(conf.color_piel))
	if conf.get("cabeza", "") != "":
		poner_prenda(conf.cabeza)
	_montar_cara(sk, _tris_cara(), base.huesos.cabeza)
	for id: String in conf.get("prendas", []):
		poner_prenda(id)
	for id: String in conf.get("piezas", []):
		if ResourceLoader.exists("res://piips/piezas/%s.res" % id):
			poner_prenda(id)  # pelo y gorros generados sobre el cuerpo son prendas
		else:
			poner_pieza(id)


# ---------------------------------------------------------------- cuerpo (deslizadores)

## Altura, peso, tamaño de cabeza y ancho de cabeza, cada uno de -1 a 1 (0 = base).
func poner_cuerpo(c: Dictionary) -> void:
	for k: String in c:
		cuerpo[k] = clampf(float(c[k]), -1.0, 1.0)
	if _prop == null or esqueleto == null:
		return
	var h: Dictionary = base.huesos
	# Altura: piernas y tronco más largos (no más gruesos); la cadera sube lo que crecen las piernas.
	var f_pierna := 1.0 + 0.18 * float(cuerpo.altura)
	var f_tronco := 1.0 + 0.1 * float(cuerpo.altura)
	_prop.alargar = {}
	var largo_pierna := 0.0
	for lado in ["l", "r"]:
		for hueso: String in _hijos_pierna(lado):
			_prop.alargar[hueso] = f_pierna
			if lado == "l":
				largo_pierna += esqueleto.get_bone_rest(esqueleto.find_bone(hueso)).origin.length()
	for hueso: String in _tronco():
		_prop.alargar[hueso] = f_tronco
	_prop.desplazar = {h.cadera: Vector3(0, (f_pierna - 1.0) * largo_pierna, 0)}
	# Cabeza: tamaño y forma (ancha y algo más baja, o estrecha y algo más alta).
	var s := 1.0 + 0.15 * float(cuerpo.cabeza)
	var a := float(cuerpo.cabeza_ancho)
	_prop.escalas = base.escala.duplicate()
	_prop.escalas[h.cabeza] = Vector3(s * (1.0 + 0.12 * a), s * (1.0 - 0.08 * a), s * (1.0 + 0.12 * a))
	_aplicar_peso()


## Huesos de la pierna cuyo desplazamiento respecto al padre se alarga (muslo y espinilla).
func _hijos_pierna(lado: String) -> Array:
	var r := []
	var i := esqueleto.find_bone(base.huesos["pierna_" + lado])
	for hijo in esqueleto.get_bone_children(i):  # rodilla
		r.append(esqueleto.get_bone_name(hijo))
		for nieto in esqueleto.get_bone_children(hijo):  # tobillo
			r.append(esqueleto.get_bone_name(nieto))
	return r


func _tronco() -> Array:
	var r := []
	var i := esqueleto.find_bone(base.huesos.pecho)
	while i >= 0 and esqueleto.get_bone_name(i) != base.huesos.cadera:
		r.append(esqueleto.get_bone_name(i))
		i = esqueleto.get_bone_parent(i)
	return r


## Peso: forma de mezcla «peso» del cuerpo y de cada prenda (1 = gordito; negativo = delgado).
func _aplicar_peso() -> void:
	var p := float(cuerpo.peso)
	var valor := p if p >= 0.0 else p * 0.85
	var mallas := []
	if _cuerpo:
		mallas.append(_cuerpo)
	for hueco: String in _prendas:
		if is_instance_valid(_prendas[hueco]):
			mallas.append(_prendas[hueco])
	for mi: MeshInstance3D in mallas:
		var i := mi.find_blend_shape_by_name("peso")
		if i >= 0:
			mi.set_blend_shape_value(i, valor)


# ---------------------------------------------------------------- ropa y piezas (base plaii)

## Pone una prenda (res://piips/piezas/<id>.res); sustituye a la que hubiera en su hueco.
func poner_prenda(id: String) -> void:
	var malla: ArrayMesh = load("res://piips/piezas/%s.res" % id)
	var hueco: String = malla.get_meta("hueco", id)
	quitar_prenda(hueco)
	var mi := MeshInstance3D.new()
	mi.name = "Prenda_" + id
	mi.mesh = malla
	mi.set_meta("id", id)
	mi.set_meta("original", malla)
	mi.skin = _cuerpo.skin
	if hueco == "nariz":
		mi.material_override = _mat_cuerpo  # del color de la piel, como la cara
	if hueco == "forma_cabeza":
		var mc: ShaderMaterial = malla.surface_get_material(0).duplicate()
		mc.set_shader_parameter("color_piel", _mat_cuerpo.get_shader_parameter("color_piel"))
		mc.set_shader_parameter("saturacion", _mat_cuerpo.get_shader_parameter("saturacion"))
		mc.set_shader_parameter("ref_piel", ref_piel(mc))
		mi.material_override = mc
	_cuerpo.get_parent().add_child(mi)
	mi.skeleton = NodePath("..")
	_prendas[hueco] = mi
	_esconder_tapado()


## Color medio de la piel en la textura de un material con máscara de piel (para conservar sus
## degradados al cambiar el tono). Se guarda por textura: se calcula una vez.
static var _refs := {}
static func ref_piel(m: ShaderMaterial) -> Color:
	var at: Texture2D = m.get_shader_parameter("atlas")
	if at == null:
		return Color(0, 0, 0, 0)
	var clave := at.get_rid()
	if _refs.has(clave):
		return _refs[clave]
	var img := at.get_image()
	var masc_t: Texture2D = m.get_shader_parameter("mascara_piel")
	var masc: Image = masc_t.get_image() if masc_t != null else null
	if img == null:
		return Color(0, 0, 0, 0)
	if img.is_compressed():
		img.decompress()
	if masc != null and masc.is_compressed():
		masc.decompress()
	var suma := Color(0, 0, 0, 0)
	var n := 0
	for j in 64:
		for i in 64:
			var u := (i + 0.5) / 64.0
			var v := (j + 0.5) / 64.0
			if masc != null and masc.get_pixel(int(u * masc.get_width()), int(v * masc.get_height())).r < 0.5:
				continue
			var c := img.get_pixel(int(u * img.get_width()), int(v * img.get_height()))
			# Fuera el fondo del atlas (casi negro o casi blanco).
			if c.get_luminance() < 0.15 or c.get_luminance() > 0.97:
				continue
			suma += c
			n += 1
	var r := Color(suma.r / n, suma.g / n, suma.b / n, 1.0) if n > 20 else Color(0, 0, 0, 0)
	_refs[clave] = r
	return r


## Cambia la forma de la cabeza (res://piips/piezas/cabeza_*.res; "" = la de la base) y rehace la cara.
func poner_cabeza(id: String) -> void:
	conf.cabeza = id
	if id == "":
		quitar_prenda("forma_cabeza")
	else:
		poner_prenda(id)
	if _cara_ba != null:
		var c := conf.get("cara", {}) as Dictionary
		c.ojos = dibujo_cara.ojos
		c.boca = dibujo_cara.boca
		c.cejas = dibujo_cara.cejas
		c.mejillas = dibujo_cara.mejillas
		c.color_ojos = dibujo_cara.color_ojos.to_html(false)
		c.pegatinas = dibujo_cara.pegatinas
		conf.cara = c
		_cara_ba.queue_free()
		_vista_cara.queue_free()
		_montar_cara((_cuerpo.get_parent() as Skeleton3D), _tris_cara(), base.huesos.cabeza)


## Triángulos (en reposo) sobre los que se proyecta la cara: los de la cabeza puesta.
func _tris_cara() -> PackedVector3Array:
	var sk := (_cuerpo.get_parent() as Skeleton3D)
	if _prendas.has("forma_cabeza"):
		return _tris_de_hueso(_prendas.forma_cabeza, sk, base.huesos.cabeza)
	return _tris_de_hueso(_cuerpo, sk, base.huesos.cabeza)


## Color de la piel (cuerpo y cabeza intercambiable).
func poner_color_piel(c: Color) -> void:
	conf.color_piel = c.to_html(false)
	_mat_cuerpo.set_shader_parameter("color_piel", c)
	_contorno_cara()
	dibujo_cara.queue_redraw()
	_vista_cara.render_target_update_mode = SubViewport.UPDATE_ONCE
	if _prendas.has("forma_cabeza"):
		(_prendas.forma_cabeza.material_override as ShaderMaterial).set_shader_parameter("color_piel", c)


## En pieles oscuras, contorno claro alrededor de ojos y boca para que se sigan viendo.
func _contorno_cara() -> void:
	if _mat_cuerpo == null or dibujo_cara == null:
		return
	var l := (_mat_cuerpo.get_shader_parameter("color_piel") as Color).get_luminance()
	dibujo_cara.contorno = Color(1, 0.96, 0.9, clampf((0.42 - l) * 3.0, 0.0, 0.75))


func color_piel() -> Color:
	return _mat_cuerpo.get_shader_parameter("color_piel")


func quitar_prenda(hueco: String) -> void:
	if _prendas.has(hueco):
		_prendas[hueco].queue_free()
		_prendas.erase(hueco)
		_esconder_tapado()


## La base sin los triángulos que tapa la ropa puesta (así la piel no asoma), y cada prenda sin lo
## que le tapan las demás (el pelo bajo el gorro: «cubre_<id>» en la prenda de encima).
func _esconder_tapado() -> void:
	if dibujo_cara != null and is_instance_valid(dibujo_cara):
		var cc := _color_cejas()
		if cc != dibujo_cara.color_cejas:
			dibujo_cara.color_cejas = cc
			dibujo_cara.queue_redraw()
			_vista_cara.render_target_update_mode = SubViewport.UPDATE_ONCE
	var vivas := []
	for hueco: String in _prendas:
		var mi: MeshInstance3D = _prendas[hueco]
		if is_instance_valid(mi) and not mi.is_queued_for_deletion():
			vivas.append(mi)
	var fuera := {}
	for mi: MeshInstance3D in vivas:
		for t: int in mi.get_meta("original").get_meta("cubre", PackedInt32Array()):
			fuera[t] = true
	_cuerpo.mesh = _sin_triangulos(_cuerpo_arrays, fuera, _cuerpo.mesh.surface_get_material(0), _cuerpo_original)
	for mi: MeshInstance3D in vivas:
		var orig: ArrayMesh = mi.get_meta("original")
		if orig.get_meta("hueco", "") == "nariz":
			_poner_nariz(mi, orig)
			continue
		var tapados := {}
		for otra: MeshInstance3D in vivas:
			if otra != mi:
				var o: ArrayMesh = otra.get_meta("original")
				for t: int in o.get_meta("cubre_" + String(mi.get_meta("id")), PackedInt32Array()):
					tapados[t] = true
				# Sombreros del catálogo: el pelo se corta por la línea del ala.
				if o.has_meta("cobertura") and o.get_meta("modo", "cerrado") == "cerrado" and orig.get_meta("hueco", "") == "pelo":
					_bajo_el_ala(orig, o.get_meta("borde"), o.get_meta("centro"), o.get_meta("cobertura"),
						o.get_meta("tapa_pelo", false), o.get_meta("tapa_cara", false), tapados)
		var subir := Vector3.ZERO
		if orig.get_meta("modo", "") == "encima" and _prendas.has("pelo") and is_instance_valid(_prendas.pelo):
			var capa: PackedFloat32Array = (_prendas.pelo.get_meta("original") as ArrayMesh).get_meta("capa", PackedFloat32Array())
			if not capa.is_empty():
				subir = _subida_sobre_pelo(orig, capa)
		var abrir := 1.0
		if orig.get_meta("modo", "") == "encima" and _prendas.has("pelo") and is_instance_valid(_prendas.pelo):
			var capa: PackedFloat32Array = (_prendas.pelo.get_meta("original") as ArrayMesh).get_meta("capa", PackedFloat32Array())
			if not capa.is_empty():
				abrir = _apertura_sobre_pelo(orig, capa)
		var ajustar: bool = orig.get_meta("modo", "") == "ajustar" and _prendas.has("pelo") and is_instance_valid(_prendas.pelo)
		if tapados.is_empty() and subir == Vector3.ZERO and abrir == 1.0 and not ajustar:
			mi.mesh = orig
		else:
			var arr := orig.surface_get_arrays(0)
			if orig.get_meta("modo", "") == "ajustar" and _prendas.has("pelo") and is_instance_valid(_prendas.pelo):
				var capa: PackedFloat32Array = (_prendas.pelo.get_meta("original") as ArrayMesh).get_meta("capa", PackedFloat32Array())
				if not capa.is_empty():
					arr[Mesh.ARRAY_VERTEX] = _ajustar_sobre_pelo(arr[Mesh.ARRAY_VERTEX], arr[Mesh.ARRAY_INDEX], capa)
			if subir != Vector3.ZERO or abrir != 1.0:
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				for k in v.size():
					# Abrir solo en horizontal: la cinta sigue a la misma altura, más ancha.
					var d := v[k] - COB_CENTRO
					v[k] = COB_CENTRO + Vector3(d.x * abrir, d.y, d.z * abrir) + subir
				arr[Mesh.ARRAY_VERTEX] = v
			mi.mesh = _sin_triangulos(arr, tapados, orig.surface_get_material(0), orig)
	_aplicar_peso()


## La nariz va sobre la cara de la cabeza puesta; bajo un casco cerrado no se ve.
func _poner_nariz(mi: MeshInstance3D, orig: ArrayMesh) -> void:
	var casco := false
	if _prendas.has("cabeza") and is_instance_valid(_prendas.cabeza):
		casco = (_prendas.cabeza.get_meta("original") as ArrayMesh).get_meta("tapa_cara", false)
	mi.visible = not casco
	var cabeza := "base"
	if _prendas.has("forma_cabeza") and is_instance_valid(_prendas.forma_cabeza):
		cabeza = _prendas.forma_cabeza.get_meta("id")
	var clave := String(mi.get_meta("id")) + "@" + cabeza
	if not _narices.has(clave):
		# Centrada en la cara dibujada (la malla de la cabeza no está del todo centrada en x = 0).
		var tris := _tris_cara()
		var caja := AABB(tris[0], Vector3.ZERO)
		for v in tris:
			caja = caja.expand(v)
		var idx := PackedInt32Array(range(tris.size()))
		_narices[clave] = PiipNariz.sobre(orig, tris, idx, caja.get_center().x)
	mi.mesh = _narices[clave]


var _narices := {}


## Cuánto hay que mover una pieza «encima» (corona, flor, cinta, auriculares) para que se apoye sobre el
## pelo en vez de atravesarlo: en bloque, hacia fuera desde el centro del cráneo por donde está la pieza.
func _subida_sobre_pelo(pieza: ArrayMesh, capa: PackedFloat32Array) -> Vector3:
	var v: PackedVector3Array = pieza.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var cen := Vector3.ZERO
	for p in v:
		cen += p
	cen /= v.size()
	# Las que rodean la cabeza (cintas, auriculares) no se suben: se abren (ver _apertura_sobre_pelo).
	if _rodea_cabeza(v):
		return Vector3.ZERO
	var u := (cen - COB_CENTRO).normalized()
	var falta := PackedFloat32Array()
	for p in v:
		var d := p - COB_CENTRO
		var r := capa[_celda_cob(d)]
		var hueco := r + 0.006 - d.length()
		if r > 0.0 and hueco > 0.0:
			falta.append(hueco / maxf(0.35, d.normalized().dot(u)))
	if falta.size() < 10:
		return Vector3.ZERO
	falta.sort()
	return u * minf(falta[int(falta.size() * 0.9)], 0.15)


## Piezas que rodean la cabeza (su centro cae cerca del centro del cráneo): se agrandan desde el centro
## del cráneo hasta quedar por fuera del pelo.
func _apertura_sobre_pelo(pieza: ArrayMesh, capa: PackedFloat32Array) -> float:
	var v: PackedVector3Array = pieza.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var cen := Vector3.ZERO
	for p in v:
		cen += p
	cen /= v.size()
	if not _rodea_cabeza(v):
		return 1.0
	var falta := PackedFloat32Array()
	for p in v:
		var d := p - COB_CENTRO
		var r := capa[_celda_cob(d)]
		var h := Vector2(d.x, d.z).length()
		if r > 0.0 and h > 0.05 and d.length() < r + 0.008:
			# Cuánto hay que abrir en horizontal para que el punto quede a la distancia del pelo.
			var hn := sqrt(maxf(0.0, pow(r + 0.008, 2) - d.y * d.y))
			falta.append(hn / h)
	if falta.size() < 10:
		return 1.0
	falta.sort()
	return clampf(falta[int(falta.size() * 0.97)], 1.0, 2.0)


## Piezas «ajustar» (auriculares, diademas): cada punto que quede dentro del pelo se empuja hacia fuera
## desde el centro del cráneo hasta su superficie; el empuje se suaviza por la malla para que la pieza se
## doble sobre el pelo sin romperse (la diadema se arquea, los cascos se apartan enteros).
func _ajustar_sobre_pelo(v: PackedVector3Array, idx: PackedInt32Array, capa: PackedFloat32Array) -> PackedVector3Array:
	var n := v.size()
	var emp := PackedVector3Array()
	emp.resize(n)
	for k in n:
		var d := v[k] - COB_CENTRO
		var r := capa[_celda_cob(d)]
		var falta := r + 0.008 - d.length()
		if r > 0.0 and falta > 0.0 and d.length() > 0.05:
			emp[k] = d.normalized() * falta
	# Vecinos (soldando los vértices repetidos en la misma posición).
	var clave := {}
	var grupo := PackedInt32Array()
	grupo.resize(n)
	for k in n:
		var c := v[k].snappedf(0.0005)
		if not clave.has(c):
			clave[c] = clave.size()
		grupo[k] = clave[c]
	var vecinos: Array = []
	vecinos.resize(clave.size())
	for g in vecinos.size():
		vecinos[g] = {}
	for t in idx.size() / 3:
		for a in 3:
			for b in 3:
				if a != b:
					vecinos[grupo[idx[t * 3 + a]]][grupo[idx[t * 3 + b]]] = true
	var eg := PackedVector3Array()
	eg.resize(clave.size())
	for k in n:
		if emp[k].length_squared() > eg[grupo[k]].length_squared():
			eg[grupo[k]] = emp[k]
	# Suavizado: cada punto toma al menos la media de sus vecinos (así el empuje se reparte por la pieza).
	for vuelta in 12:
		var nueva := eg.duplicate()
		for g in eg.size():
			var suma := Vector3.ZERO
			for o: int in vecinos[g]:
				suma += eg[o]
			if vecinos[g].size() > 0:
				var media: Vector3 = suma / vecinos[g].size()
				if media.length_squared() > nueva[g].length_squared():
					nueva[g] = media
		eg = nueva
	var r := v.duplicate()
	for k in n:
		r[k] = v[k] + eg[grupo[k]]
	return r


## ¿Da la vuelta a la cabeza? (tiene puntos en casi todos los sectores alrededor del cráneo)
func _rodea_cabeza(v: PackedVector3Array) -> bool:
	var sectores := {}
	for p in v:
		var d := p - COB_CENTRO
		if Vector2(d.x, d.z).length() < 0.6:
			sectores[int(fposmod(atan2(d.z, d.x), TAU) / TAU * 16.0)] = true
	return sectores.size() >= 12


func _celda_cob(d: Vector3) -> int:
	var az := int(fposmod(atan2(d.z, d.x), TAU) / TAU * COB_AZ) % COB_AZ
	var el := rad_to_deg(asin(clampf(d.normalized().y, -1.0, 1.0)))
	var e := clampi(int((el - COB_EL_MIN) / (90.0 - COB_EL_MIN) * COB_EL), 0, COB_EL - 1)
	return e * COB_AZ + az


## Triángulos del pelo que quedan por encima del borde del sombrero (más un margen): van dentro.
## (Y solo donde el sombrero de verdad lo tapa: mapa de cobertura, ver catalogo.gd. Así una corona o una
## flor no dejan calvo a nadie, y las cintas o correas que cuelgan no esconden el pelo que no tapan.)
const COB_CENTRO := Vector3(0, 1.55, 0)
const COB_AZ := 48
const COB_EL := 24
const COB_EL_MIN := -40.0


## Un sombrero cerrado (tapa_pelo) aplasta el pelo: se esconde todo el que está en una dirección que tapa,
## aunque abulte más que el sombrero. Uno abierto (corona, flor, orejas) solo esconde lo que queda dentro.
## Un casco (tapa_cara) esconde además el pelo por debajo del borde en las direcciones que tapa.
func _bajo_el_ala(pelo: ArrayMesh, borde: PackedFloat32Array, centro: Vector2, cob: PackedFloat32Array, cerrado: bool, casco: bool, tapados: Dictionary) -> void:
	var a := pelo.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var n := borde.size()
	for t in idx.size() / 3:
		var dentro := true
		for k in 3:
			var p := v[idx[t * 3 + k]]
			var s := int(fposmod(Vector2(p.x - centro.x, p.z - centro.y).angle(), TAU) / TAU * n) % n
			if p.y < borde[s] + 0.02 and not casco:
				dentro = false
				break
		if not dentro:
			continue
		var d := (v[idx[t * 3]] + v[idx[t * 3 + 1]] + v[idx[t * 3 + 2]]) / 3.0 - COB_CENTRO
		var az := int(fposmod(atan2(d.z, d.x), TAU) / TAU * COB_AZ) % COB_AZ
		var el := rad_to_deg(asin(clampf(d.normalized().y, -1.0, 1.0)))
		var e := clampi(int((el - COB_EL_MIN) / (90.0 - COB_EL_MIN) * COB_EL), 0, COB_EL - 1)
		var r := cob[e * COB_AZ + az]
		if r > 0.0 and (cerrado or d.length() < r + 0.01):
			tapados[t] = true


func _sin_triangulos(arrays: Array, fuera: Dictionary, mat: Material, formas_de: ArrayMesh = null) -> ArrayMesh:
	var a := arrays.duplicate()
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var quedan := PackedInt32Array()
	for t in idx.size() / 3:
		if not fuera.has(t):
			quedan.append(idx[t * 3]); quedan.append(idx[t * 3 + 1]); quedan.append(idx[t * 3 + 2])
	a[Mesh.ARRAY_INDEX] = quedan
	var m := ArrayMesh.new()
	var formas := []
	if formas_de:
		for i in formas_de.get_blend_shape_count():
			m.add_blend_shape(formas_de.get_blend_shape_name(i))
		formas = formas_de.surface_get_blend_shape_arrays(0)
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, formas)
	m.surface_set_material(0, mat)
	return m


## Pone una pieza rígida de la cabeza (res://piips/piezas/<id>.tscn).
func poner_pieza(id: String) -> void:
	var n: Node3D = load("res://piips/piezas/%s.tscn" % id).instantiate()
	var hueco: String = n.get_meta("hueco", id)
	if _piezas.has(hueco):
		_piezas[hueco].free()
	if _cabeza_ba == null:
		_cabeza_ba = BoneAttachment3D.new()
		_cabeza_ba.bone_name = base.huesos.cabeza
		esqueleto_de(modelo).add_child(_cabeza_ba)
	_cabeza_ba.add_child(n)
	_piezas[hueco] = n
	_cortar_pelo()


## Con gorro, el pelo se corta por encima de su borde (en el espacio del hueso de la cabeza).
func _cortar_pelo() -> void:
	if not _piezas.has("pelo"):
		return
	var pelo: MeshInstance3D = _piezas.pelo.get_node("Malla")
	var corte := 1000000.0
	for hueco: String in _piezas:
		if _piezas[hueco].has_meta("corte_pelo"):
			var en_hueso := Vector3(0, float(_piezas[hueco].get_meta("corte_pelo")), 0)
			corte = (pelo.transform.affine_inverse() * en_hueso).y
	var mat: ShaderMaterial = pelo.mesh.surface_get_material(0).duplicate()
	mat.set_shader_parameter("corte_y", corte)
	pelo.material_override = mat


func esqueleto_de(n: Node) -> Skeleton3D:
	return n.find_children("*", "Skeleton3D", true, false)[0]


## Triángulos (en espacio del esqueleto) cuyos tres vértices mueve sobre todo un hueso.
func _tris_de_hueso(mi: MeshInstance3D, sk: Skeleton3D, hueso: String) -> PackedVector3Array:
	var h := sk.find_bone(hueso)
	var a := mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var hs: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var ws: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var por := hs.size() / v.size()
	var es := PackedByteArray()
	es.resize(v.size())
	for k in v.size():
		var mejor := 0
		for w in por:
			if ws[k * por + w] > ws[k * por + mejor]:
				mejor = w
		es[k] = 1 if _hueso_de_bind(mi, sk, hs[k * por + mejor]) == h else 0
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var tris := PackedVector3Array()
	for t in range(0, idx.size(), 3):
		if es[idx[t]] and es[idx[t + 1]] and es[idx[t + 2]]:
			tris.append(v[idx[t]]); tris.append(v[idx[t + 1]]); tris.append(v[idx[t + 2]])
	return tris


func _zona(hueso: String) -> String:
	for z: String in base.zonas:
		for pref: String in base.zonas[z]:
			if hueso == pref or hueso.begins_with(pref + "_"):
				return z
	return "piel"


func _hueso_de_bind(mi: MeshInstance3D, sk: Skeleton3D, bind: int) -> int:
	if mi.skin == null:
		return bind
	var nombre := mi.skin.get_bind_name(bind)
	if nombre != "":
		return sk.find_bone(nombre)
	return mi.skin.get_bind_bone(bind)


func _tintar(mat: ShaderMaterial, slot: int, celda: Vector2i, color, atlas: Texture2D) -> void:
	var ref := Color.WHITE
	if atlas:
		var img := atlas.get_image()
		if img.is_compressed():
			img.decompress()
		ref = img.get_pixel(int((celda.x + 0.5) * img.get_width() / 8.0), int((celda.y + 0.5) * img.get_height() / 4.0))
	mat.set_shader_parameter("celda_%d" % slot, Vector2(celda))
	mat.set_shader_parameter("color_%d" % slot, Color(color))
	mat.set_shader_parameter("ref_%d" % slot, ref)


## Quita de la cabeza los ojos y cejas modelados (celda oscura del atlas, en la cara)
## y devuelve los triángulos de piel para proyectar la cara nueva.
func _quitar_ojos(mi: MeshInstance3D, sin_nariz: bool) -> PackedVector3Array:
	var a := mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	if sin_nariz:
		_aplanar_nariz(v, a[Mesh.ARRAY_TEX_UV], a[Mesh.ARRAY_INDEX])
		a[Mesh.ARRAY_VERTEX] = v
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var quedan := PackedInt32Array()
	var piel := PackedVector3Array()
	var ojos: Vector2i = base.celda_ojos
	var cel_piel: Vector2i = base.celda_piel
	for t in range(0, idx.size(), 3):
		var c := Vector2i(int(uv[idx[t]].x * 8.0), int(uv[idx[t]].y * 4.0))
		var cen := (v[idx[t]] + v[idx[t + 1]] + v[idx[t + 2]]) / 3.0
		if c == ojos and cen.z > 0.2:
			continue
		quedan.append(idx[t]); quedan.append(idx[t + 1]); quedan.append(idx[t + 2])
		if c == cel_piel:
			piel.append(v[idx[t]]); piel.append(v[idx[t + 1]]); piel.append(v[idx[t + 2]])
	a[Mesh.ARRAY_INDEX] = quedan
	var nueva := ArrayMesh.new()
	nueva.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, mi.mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	var mat := mi.material_override
	mi.mesh = nueva
	mi.material_override = mat
	return piel


## Acabado de juguete de vinilo (por defecto sí): sin facetas, sin nariz, colores lisos.
func juguete() -> bool:
	return conf.get("juguete", true)


## Baja la nariz casi al nivel de las mejillas (la cara de juguete apenas tiene nariz).
func _aplanar_nariz(v: PackedVector3Array, uv: PackedVector2Array, idx: PackedInt32Array) -> void:
	var cel: Vector2i = base.celda_piel
	var es_piel := {}
	for i in idx:
		if Vector2i(int(uv[i].x * 8.0), int(uv[i].y * 4.0)) == cel:
			es_piel[i] = true
	var caja := AABB()
	var primero := true
	for i: int in es_piel:
		caja = AABB(v[i], Vector3.ZERO) if primero else caja.expand(v[i])
		primero = false
	var cx := caja.get_center().x
	var w := caja.size.x
	var h := caja.size.y
	var cambios := {}
	for i: int in es_piel:
		var p := v[i]
		if absf(p.x - cx) > w * 0.16 or p.y < caja.position.y + h * 0.12 or p.y > caja.position.y + h * 0.62:
			continue
		var zref := -INF
		for j: int in es_piel:
			var q := v[j]
			var dx := absf(q.x - cx)
			if dx > w * 0.16 and dx < w * 0.27 and absf(q.y - p.y) < h * 0.07:
				zref = maxf(zref, q.z)
		if zref > -INF and p.z > zref:
			cambios[i] = zref + (p.z - zref) * 0.2
	for i: int in cambios:
		v[i].z = cambios[i]


## Normales suaves: une las de los vértices que comparten posición (quita el aspecto facetado).
func _suavizar(mi: MeshInstance3D) -> void:
	var nueva := ArrayMesh.new()
	for s in mi.mesh.get_surface_count():
		var a := mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var suma := {}
		for t in range(0, idx.size(), 3):
			var n := (v[idx[t + 1]] - v[idx[t]]).cross(v[idx[t + 2]] - v[idx[t]])  # largo = 2 × área
			for k in 3:
				var clave := v[idx[t + k]].snappedf(0.0001)
				suma[clave] = suma.get(clave, Vector3.ZERO) + n
		var normales := PackedVector3Array()
		normales.resize(v.size())
		for i in v.size():
			normales[i] = suma.get(v[i].snappedf(0.0001), Vector3.UP).normalized()
		a[Mesh.ARRAY_NORMAL] = normales
		a[Mesh.ARRAY_TANGENT] = null
		nueva.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, mi.mesh.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	mi.mesh = nueva


func _montar_cara(sk: Skeleton3D, tris: PackedVector3Array, hueso: String) -> void:
	var medidas: Dictionary = base.cara
	# Textura de la cara.
	_vista_cara = SubViewport.new()
	_vista_cara.size = Vector2i(512, 512)
	_vista_cara.transparent_bg = true
	_vista_cara.render_target_update_mode = SubViewport.UPDATE_ONCE
	dibujo_cara = PiipCaraDibujo.new()
	var c: Dictionary = conf.get("cara", {})
	dibujo_cara.ojos = c.get("ojos", "brillo")
	dibujo_cara.boca = c.get("boca", "sonrisa")
	dibujo_cara.cejas = c.get("cejas", "arco")
	dibujo_cara.mejillas = c.get("mejillas", "rubor")
	dibujo_cara.color_ojos = Color(c.get("color_ojos", "#3b6fd8"))
	dibujo_cara.pegatinas = c.get("pegatinas", [])
	dibujo_cara.altura_ojos = medidas.ojos
	dibujo_cara.altura_boca = medidas.boca
	dibujo_cara.escala_ojos = medidas.escala_ojos
	dibujo_cara.separacion = medidas.separacion
	dibujo_cara.color_cejas = _color_cejas()
	_contorno_cara()
	_vista_cara.add_child(dibujo_cara)
	add_child(_vista_cara)
	# Malla que copia la cabeza, enganchada al hueso.
	var r := PiipCaraMalla.construir(tris, medidas.zona)
	var i := sk.find_bone(hueso)
	var inv := sk.get_bone_global_rest(i).affine_inverse()
	var ba := BoneAttachment3D.new()
	ba.bone_name = hueso
	sk.add_child(ba)
	var mi := MeshInstance3D.new()
	mi.mesh = r.malla
	mi.transform = inv
	var mat := ShaderMaterial.new()
	mat.shader = CARA
	mat.set_shader_parameter("cara", _vista_cara.get_texture())
	mat.render_priority = 1
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ba.add_child(mi)
	_cara_ba = ba
	_barbilla = Node3D.new()
	_barbilla.transform = inv.translated_local(r.barbilla)
	ba.add_child(_barbilla)


## Cambia la cara y vuelve a dibujar la textura una vez.
## Rasgos de la cara: {"ojos", "boca", "cejas", "mejillas", "color_ojos", "pegatinas"} (los que vengan).
func poner_rasgos(r: Dictionary) -> void:
	var c: Dictionary = conf.get("cara", {})
	c.merge(r, true)
	conf.cara = c
	for k in ["ojos", "boca", "cejas", "mejillas", "pegatinas"]:
		if r.has(k):
			dibujo_cara.set(k, r[k])
	if r.has("color_ojos"):
		dibujo_cara.color_ojos = Color(r.color_ojos)
	_contorno_cara()
	dibujo_cara.queue_redraw()
	_vista_cara.render_target_update_mode = SubViewport.UPDATE_ONCE


## Cejas del color del pelo (algo más oscuras); sin pelo, castaño oscuro.
func _color_cejas() -> Color:
	if _prendas.has("pelo") and is_instance_valid(_prendas.pelo):
		var o: ArrayMesh = _prendas.pelo.get_meta("original")
		if o.has_meta("color"):
			return Color(o.get_meta("color")).darkened(0.35)
	return Color(conf.get("colores", {}).get("pelo", "#3b2f2a"))


func poner_cara(ojos: String, boca: String) -> void:
	dibujo_cara.ojos = ojos
	dibujo_cara.boca = boca
	_contorno_cara()
	dibujo_cara.queue_redraw()
	_vista_cara.render_target_update_mode = SubViewport.UPDATE_ONCE


func _sombra() -> void:
	var q := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	var ancho := 0.55 if base.id == "quaternius" else 1.0
	pm.size = Vector2(ancho * 1.6, ancho * 1.2)
	q.mesh = pm
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.set_color(0, Color(0.16, 0.16, 0.32, 0.32))
	gr.set_color(1, Color(0.16, 0.16, 0.32, 0.0))
	g.gradient = gr
	var m := StandardMaterial3D.new()
	m.albedo_texture = g
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	q.material_override = m
	q.position.y = 0.002
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(q)


# ---------------------------------------------------------------- posturas

func _montar_ik() -> void:
	for lado in ["l", "r"]:
		var ik := TwoBoneIK3D.new()
		ik.set_setting_count(1)
		ik.set_root_bone_name(0, base.huesos["hombro_" + lado])
		ik.set_middle_bone_name(0, base.huesos["codo_" + lado])
		ik.set_end_bone_name(0, base.huesos["mano_" + lado])
		var obj := Node3D.new()
		obj.name = "Objetivo_" + lado
		var polo := Node3D.new()
		polo.name = "Polo_" + lado
		add_child(obj)
		add_child(polo)
		esqueleto.add_child(ik)
		ik.set_target_node(0, ik.get_path_to(obj))
		ik.set_pole_node(0, ik.get_path_to(polo))
		ik.active = false
		_ik[lado] = ik
		_objetivos[lado] = [obj, polo]


## Posición final de un hueso (después de animación y proporciones), por su papel.
func _pos(papel: String) -> Vector3:
	if not _marcas.has(papel):
		var ba := BoneAttachment3D.new()
		ba.bone_name = base.huesos[papel]
		esqueleto.add_child(ba)
		_marcas[papel] = ba
	return _marcas[papel].global_position


func poner_postura(nombre: String) -> void:
	for lado in _ik:
		_ik[lado].active = false
	if _objeto:
		_objeto.queue_free()
		_objeto = null
	var rep: Array = base.reposo
	animador.play(rep[0])
	animador.seek(rep[1], true)
	animador.pause()
	# Medir con la postura neutra ya aplicada (y las proporciones).
	await get_tree().process_frame
	await get_tree().process_frame
	var arriba := Vector3.UP
	var delante := Vector3.BACK  # el Piip mira hacia +Z
	var pecho := _pos("pecho")
	var hombro := {"l": _pos("hombro_l"), "r": _pos("hombro_r")}
	var largo := {}
	var fuera := {}
	for lado in ["l", "r"]:
		largo[lado] = hombro[lado].distance_to(_pos("codo_" + lado)) + _pos("codo_" + lado).distance_to(_pos("mano_" + lado))
		var f: Vector3 = hombro[lado] - pecho
		f.y = 0
		f.z = 0
		fuera[lado] = f.normalized()
	var cadera := _pos("cadera")
	var ancho_cadera := _pos("pierna_l").distance_to(_pos("pierna_r"))
	var ancho_hombros: float = hombro.l.distance_to(hombro.r)
	var objetivos := {}  # lado → [objetivo, polo]
	var cara := ["brillo", "sonrisa"]
	match nombre:
		"saludo":
			objetivos.r = _brazo(hombro.r, largo.r, fuera.r, Vector3(0.45, 0.85, 0.25), 0.8, Vector3(1.0, -0.3, -0.3))
			cara = ["brillo", "abierta"]
		"victoria":
			for lado in ["l", "r"]:
				objetivos[lado] = _brazo(hombro[lado], largo[lado], fuera[lado], Vector3(0.62, 0.78, 0.12), 0.97, Vector3(1.0, -0.2, -0.4))
			cara = ["felices", "abierta"]
		"pensando":
			var b: Vector3 = _barbilla.global_position + delante * largo.r * 0.12 - arriba * largo.r * 0.05
			objetivos.r = [b, hombro.r + fuera.r * largo.r * 0.3 - arriba * largo.r + delante * largo.r * 0.6]
			cara = ["punto", "recta"]
		"senalar":
			objetivos.r = _brazo(hombro.r, largo.r, fuera.r, Vector3(0.55, 0.2, 0.85), 0.97, Vector3(0.2, -1.0, 0.0))
			cara = ["grandes", "o"]
		"jarras":
			for lado in ["l", "r"]:
				var t: Vector3 = cadera + fuera[lado] * ancho_cadera * 1.25 + arriba * largo[lado] * 0.3 + delante * largo[lado] * 0.12
				objetivos[lado] = [t, hombro[lado] + fuera[lado] * largo[lado] * 1.2 - arriba * largo[lado] * 0.3 - delante * largo[lado] * 0.4]
			cara = ["brillo", "sonrisa"]
		"trofeo":
			var centro: Vector3 = pecho + delante * largo.r * 0.62 - arriba * largo.r * 0.22
			for lado in ["l", "r"]:
				var t: Vector3 = centro + fuera[lado] * ancho_hombros * 0.22
				objetivos[lado] = [t, hombro[lado] + fuera[lado] * largo[lado] - arriba * largo[lado] * 0.8]
			_objeto = _trofeo(ancho_hombros * 1.6)
			add_child(_objeto)
			_objeto.global_position = centro + arriba * ancho_hombros * 0.45 + delante * ancho_hombros * 0.12
			cara = ["felices", "abierta"]
	for lado: String in objetivos:
		_objetivos[lado][0].global_position = objetivos[lado][0]
		_objetivos[lado][1].global_position = objetivos[lado][1]
		_ik[lado].active = true
	if conf.get("cara", {}).has("ojos") and nombre == "pie":
		cara = [conf.cara.ojos, conf.cara.get("boca", "sonrisa")]
	poner_cara(cara[0], cara[1])
	await get_tree().process_frame


## Objetivo de la mano en una dirección (x = hacia fuera, y = arriba, z = delante) a una fracción del largo del brazo.
func _brazo(h: Vector3, largo: float, fuera: Vector3, dir: Vector3, frac: float, polo: Vector3) -> Array:
	var d := (fuera * dir.x + Vector3.UP * dir.y + Vector3.BACK * dir.z).normalized()
	var p := (fuera * polo.x + Vector3.UP * polo.y + Vector3.BACK * polo.z)
	return [h + d * largo * frac, h + p * largo]


func _trofeo(t: float) -> Node3D:
	var n := Node3D.new()
	var copa := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = t * 0.16
	cm.bottom_radius = t * 0.07
	cm.height = t * 0.22
	copa.mesh = cm
	var pie := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = t * 0.04
	pm.bottom_radius = t * 0.1
	pm.height = t * 0.1
	pie.mesh = pm
	pie.position.y = -t * 0.15
	for m: MeshInstance3D in [copa, pie]:
		_colorear(m, Color("#ffc53d"))
		n.add_child(m)
	for lado in [-1.0, 1.0]:
		var asa := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = t * 0.04
		tm.outer_radius = t * 0.07
		asa.mesh = tm
		asa.rotation_degrees.x = 90
		asa.position = Vector3(lado * t * 0.15, t * 0.04, 0)
		_colorear(asa, Color("#e0a21f"))
		n.add_child(asa)
	return n


func _colorear(m: MeshInstance3D, c: Color) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.roughness = 0.75
	mat.rim_enabled = true
	mat.rim = 0.3
	m.material_override = mat
