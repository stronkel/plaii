# Monta el catálogo de piezas de los Piips a partir de los .glb que genera Antonio con IA.
# Cada .glb es la base entera (ropa interior gris, en T) con UNA cosa añadida: un peinado, un sombrero,
# un accesorio de cara o un atuendo. La IA normaliza cada modelo a su manera, así que:
#   1. se encaja el modelo sobre la base (escala y traslación por ICP con los puntos del cuerpo),
#   2. es pieza lo que se aparta de la piel de la base o tiene otro color que ella,
#   3. se limita a su zona (pelo y sombreros arriba, atuendos bajo el cuello) y se limpia,
#   4. se guarda con el mismo proceso que las prendas (pesos, «peso», lo que tapa).
# Los atuendos se parten en atuendo (cuerpo) y calzado (pies) para poder cambiar los zapatos.
#
# Uso: godot --headless --path . -s res://piips/herramientas/catalogo.gd -- <carpeta fuentes> [id ...]
#   La lista está en piips/herramientas/catalogo.json; sin ids, se monta todo.
extends "res://piips/herramientas/montar_piezas.gd"

const LISTA := "res://piips/herramientas/catalogo.json"
const SALIDA_CATALOGO := "res://piips/piezas/catalogo.json"
const LEJOS := 0.014       # más separado de la piel que esto = pieza
const MUY_LEJOS := 0.06   # en pelo, sombreros y accesorios: pieza aunque tenga color de piel
const LAMINA := 0.1       # un triángulo de pieza con un lado más largo que esto es una lámina suelta
const DIF_COLOR := 0.16    # distancia de color (RGB 0–1) a partir de la que es pieza
const CUELLO := 1.13
const CORTE_CABEZA := 1.09  # las cabezas sustituyen a la de la base desde aquí (bajo la mandíbula)
const TEX_MAX := 1024
## Colores planos de vinilo en las texturas (quita ruido y manchurrones de la IA): APLANAR=1 en el entorno.
var APLANAR := OS.get_environment("APLANAR") == "1"

var piel_img: Image
var mascara_img: Image
var catalogo := {}


func _solo_base() -> bool:
	return true


func _init() -> void:
	super()
	# Sin esto, en modo headless la textura comprimida no conserva sus datos al guardarla.
	PortableCompressedTexture2D.set_keep_all_compressed_buffers(true)
	piel_img = Image.load_from_file(ProjectSettings.globalize_path("res://piips/fuentes/plaii/piip_base_piel.png"))
	mascara_img = Image.load_from_file(ProjectSettings.globalize_path("res://piips/fuentes/plaii/piip_base_mascara.png"))
	var args := OS.get_cmdline_user_args()
	var fuentes: String = args[0] if args.size() > 0 else "/mnt/user-data/uploads"
	var solo := args.slice(1)
	var lista: Array = JSON.parse_string(FileAccess.get_file_as_string(LISTA))
	if FileAccess.file_exists(SALIDA_CATALOGO):
		catalogo = JSON.parse_string(FileAccess.get_file_as_string(SALIDA_CATALOGO))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SALIDA + "tex"))
	for e: Dictionary in lista:
		if solo.size() > 0 and not e.id in solo:
			continue
		var t0 := Time.get_ticks_msec()
		_montar(e.archivo if e.archivo.begins_with("res://") else fuentes.path_join(e.archivo), e)
		print("  (", Time.get_ticks_msec() - t0, " ms)")
		var f := FileAccess.open(SALIDA_CATALOGO, FileAccess.WRITE)
		f.store_string(JSON.stringify(catalogo, "\t"))
		f.close()
	quit()


func _montar(ruta: String, e: Dictionary) -> void:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(ruta) if ruta.begins_with("res://") else ruta, st) != OK:
		print("NO SE PUDO LEER ", ruta)
		return
	var esc := doc.generate_scene(st)
	var src: MeshInstance3D = esc.find_children("*", "MeshInstance3D", true, false)[0]
	var a := src.mesh.surface_get_arrays(0)
	var mat := src.mesh.surface_get_material(0) as BaseMaterial3D
	var img := mat.albedo_texture.get_image()
	if img.is_compressed():
		img.decompress()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var t := Transform3D.IDENTITY
	var n: Node = src
	while n != null and n is Node3D:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	for k in v.size():
		v[k] = t * v[k] + Vector3(0, SUBIR, 0)
	# Algunas generaciones traen un suelo debajo: fuera los trozos planos y anchos.
	var suelo := _suelo(v, a[Mesh.ARRAY_INDEX])
	_encajar(v, e.tipo, suelo)
	if e.tipo == "cabeza":
		_encajar_craneo(v)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = _normales(v, a[Mesh.ARRAY_INDEX])
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var nt := idx.size() / 3
	var es_pieza := PackedByteArray()
	es_pieza.resize(nt)
	# Por triángulo: distancia a la piel de la base, color propio y si la base es piel ahí.
	var dist := PackedFloat32Array()
	var col: Array[Color] = []
	var piel := PackedByteArray()
	dist.resize(nt)
	piel.resize(nt)
	var cen_t := PackedVector3Array()
	cen_t.resize(nt)
	for tr in nt:
		var cen := (v[idx[tr * 3]] + v[idx[tr * 3 + 1]] + v[idx[tr * 3 + 2]]) / 3.0
		cen_t[tr] = cen
		var q := _cercano(cen)
		dist[tr] = (cen - base_v[q]).dot(base_n[q])
		col.append(_muestra(img, (uv[idx[tr * 3]] + uv[idx[tr * 3 + 1]] + uv[idx[tr * 3 + 2]]) / 3.0))
		piel[tr] = 1 if _muestra(mascara_img, base_uv[q]).r > 0.5 else 0
	# Colores de referencia de ESTE modelo (la IA cambia un poco el tono de cada generación):
	# piel en antebrazos y manos, gris de la ropa interior en el pecho.
	var ref_piel := _mediana(col, func(tr: int) -> bool: return absf(dist[tr]) < 0.008 and piel[tr] and absf(cen_t[tr].x) > 0.5)
	var ref_gris := _mediana(col, func(tr: int) -> bool: return absf(dist[tr]) < 0.008 and not piel[tr] and absf(cen_t[tr].x) < 0.15 and cen_t[tr].y > 0.6 and cen_t[tr].y < 0.85)
	var ref_cuello := _mediana(col, func(tr: int) -> bool: return absf(dist[tr]) < 0.01 and absf(cen_t[tr].x) < 0.08 and cen_t[tr].y > 1.06 and cen_t[tr].y < 1.15 and cen_t[tr].z > 0.0)
	# Si el cuello sale de otro color que los brazos, es que lo tapa la pieza (capuchas): no vale.
	if _dcol(ref_cuello, ref_piel) > 0.35:
		ref_cuello = ref_piel
	var ref_craneo := _mediana(col, func(tr: int) -> bool: return absf(cen_t[tr].x) < 0.1 and absf(cen_t[tr].z) < 0.1 and cen_t[tr].y > 1.8 and cen_t[tr].y < 2.0)
	# (Solo si esa coronilla es piel: si por arriba pasa la propia pieza, como la diadema de unos
	# auriculares, su color es el de la pieza.)
	var craneo_es_piel := _dcol(ref_craneo, ref_piel) < 0.35
	var ref_cara := _mediana(col, func(tr: int) -> bool: return absf(dist[tr]) < 0.02 and absf(cen_t[tr].x) < 0.15 and cen_t[tr].y > 1.3 and cen_t[tr].y < 1.5 and cen_t[tr].z > 0.1)
	print("  piel ", ref_piel.to_html(false), " cuello ", ref_cuello.to_html(false), " cara ", ref_cara.to_html(false), " gris ", ref_gris.to_html(false))
	# En el pelo, color de la coronilla (siempre es pelo) para separar pelos claros de la piel.
	var top := -INF
	for tr in nt:
		if absf(cen_t[tr].x) < 0.12:
			top = maxf(top, cen_t[tr].y)
	var ref_pelo := _mediana(col, func(tr: int) -> bool: return absf(cen_t[tr].x) < 0.12 and cen_t[tr].y > top - 0.06)
	var vetado := PackedByteArray()
	vetado.resize(nt)
	for tr in nt:
		if _vetado(e, cen_t[tr], dist[tr]):
			vetado[tr] = 1
	for tr in nt:
		if not _en_zona(cen_t[tr], e.tipo) or suelo.has(idx[tr * 3]) or vetado[tr]:
			continue
		if e.tipo == "cabeza":
			es_pieza[tr] = 1
			continue
		# Piezas «encima» (coronas, flores, cintas): a veces la IA cambia la coronilla de ese modelo;
		# lo que tiene su color no es pieza.
		if e.get("modo", "") in ["encima", "ajustar"] and craneo_es_piel and _parecido(col[tr], ref_craneo):
			continue
		# Copa de un sombrero del color de la piel (paja): lo que queda bien por encima del cráneo.
		if e.get("copa_color_piel", false) and cen_t[tr].y > 1.75 and dist[tr] > 0.025:
			es_pieza[tr] = 1
			continue
		if e.tipo == "pelo":
			var dpiel := minf(_dcol(col[tr], ref_piel), _dcol(col[tr], ref_cuello))
			var dpelo := _dcol(col[tr], ref_pelo)
			if not _parecido(col[tr], ref_gris) and (dpelo < dpiel * 0.8 or (dist[tr] > 0.02 and dpelo < dpiel * 1.4)):
				es_pieza[tr] = 1
				continue
		var c: Color = col[tr]
		# En los atuendos los brazos pueden ir tapados (mangas, guantes): la piel de referencia es la cara.
		var como_piel: bool = _parecido(c, ref_cara) if e.tipo == "atuendo" else (_parecido(c, ref_piel) or _parecido(c, ref_cuello))
		if e.tipo == "atuendo":
			# Donde la base lleva ropa interior, el atuendo la sustituye: ahí todo es atuendo aunque su color
			# se parezca a la piel (gabardinas, chalecos beis); si no, se abren agujeros y asoma el gris.
			if dist[tr] > LEJOS or not como_piel or not piel[tr]:
				es_pieza[tr] = 1
		# Pelo, sombreros y accesorios nunca son color piel (la cabeza de cada generación cambia un poco
		# de forma, así que estar lejos de la base no basta).
		# (El gris de la ropa interior solo existe bajo el cuello: arriba, un sombrero gris es sombrero.)
		elif not como_piel and (dist[tr] > LEJOS or cen_t[tr].y > 1.1 or not _parecido(c, ref_gris)):
			es_pieza[tr] = 1
		# Cascos cerrados: todo lo que está por fuera de la cabeza es casco, sea del color que sea.
		elif e.get("tapa_cara", false) and dist[tr] > 0.01:
			es_pieza[tr] = 1
		# Lo que sobresale mucho de la cabeza es pieza aunque su color se parezca a la piel
		# (alas claras, coronas doradas...).
		elif dist[tr] > MUY_LEJOS and not e.get("modo", "") in ["encima", "ajustar"]:
			es_pieza[tr] = 1
	# Sombreros y accesorios que la IA hizo como pieza suelta (otra isla de la malla, no la del cuerpo):
	# la isla entera es pieza, se parezca o no a la piel.
	if e.tipo in ["sombrero", "accesorio"]:
		var todos := PackedInt32Array()
		for tr in nt:
			todos.append(tr)
		var grupos := _grupos(idx, todos, v)
		var mayor := 0
		for g in grupos.size():
			if (grupos[g] as PackedInt32Array).size() > (grupos[mayor] as PackedInt32Array).size():
				mayor = g
		var sueltas := 0
		for g in grupos.size():
			var grupo: PackedInt32Array = grupos[g]
			if g == mayor or grupo.size() < 30:
				continue
			var cen := Vector3.ZERO
			for tr in grupo:
				cen += cen_t[tr]
			cen /= grupo.size()
			if _en_zona(cen, e.tipo):
				for tr in grupo:
					es_pieza[tr] = 1
				sueltas += grupo.size()
		if sueltas > 0:
			print("  islas sueltas de la pieza: ", sueltas, " triángulos")
	_cerrar(es_pieza, idx, v, {"pelo": 3, "atuendo": 4}.get(e.tipo, 2))
	for tr in nt:
		if vetado[tr] or not _en_zona(cen_t[tr], e.tipo):
			es_pieza[tr] = 0
	if OS.has_environment("DEPURAR"):
		_depurar(e.id, a, es_pieza)
	# Textura propia de la pieza (reducida y con pérdida para que el repo no engorde).
	if img.get_width() > TEX_MAX:
		img.resize(TEX_MAX, TEX_MAX, Image.INTERPOLATE_LANCZOS)
	if APLANAR:
		img = _aplanar(img, e.id)
	img.generate_mipmaps()
	var tex := PortableCompressedTexture2D.new()
	tex.create_from_image(img, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, false, 0.85)
	var ruta_tex: String = SALIDA + "tex/" + e.id + ".res"
	ResourceSaver.save(tex, ruta_tex)
	tex = load(ruta_tex)
	# Etiquetas para _guardar_prenda: 0 = la pieza (1 = calzado en los atuendos), -1 resto.
	var etiqueta := PackedInt32Array()
	etiqueta.resize(nt)
	for tr in nt:
		etiqueta[tr] = -1
		if es_pieza[tr]:
			var y := maxf(v[idx[tr * 3]].y, maxf(v[idx[tr * 3 + 1]].y, v[idx[tr * 3 + 2]].y))
			etiqueta[tr] = 1 if e.tipo == "atuendo" and y < ALTURA_PIES else 0
	var piezas := [{"id": e.id, "hueco": _hueco(e.tipo), "sin_despegue": e.tipo == "cabeza"}]
	if e.tipo == "atuendo":
		piezas.append({"id": e.id + "_calzado", "hueco": "calzado"})
	for p in piezas.size():
		_guardar_prenda(piezas[p], p, etiqueta, a, v, tex)
		var res: String = SALIDA + piezas[p].id + ".res"
		if not FileAccess.file_exists(res) or not hechas.has(piezas[p].id):
			continue
		var malla: ArrayMesh = load(res)
		var tipo: String = e.tipo if p == 0 else "calzado"
		PiipTelas.aplicar(malla, PiipTelas.de(piezas[p].id, tipo, e.get("tela", "") if p == 0 else ""))
		malla.set_meta("tipo", tipo)
		malla.set_meta("nombre", e.nombre if p == 0 else "Calzado · " + e.nombre)
		if tipo == "pelo":
			malla.set_meta("color", ref_pelo.to_html(false))  # para las cejas
			# Capa del pelo: a qué distancia del centro del cráneo llega en cada dirección (para
			# subir encima lo que va sobre el pelo: coronas, cintas, auriculares).
			malla.set_meta("capa", _cobertura(hechas[piezas[p].id].v, hechas[piezas[p].id].i))
		if tipo == "accesorio" and e.get("modo", "") in ["encima", "ajustar"]:
			malla.set_meta("modo", e.modo)
		if e.get("tapa_orejas", false):
			# Lo de la base que queda dentro de la pieza por los lados (las orejas bajo los cascos) se esconde.
			var cob_o := _cobertura(hechas[piezas[p].id].v, hechas[piezas[p].id].i)
			var cubre_o := PackedInt32Array()
			for bt in base_i.size() / 3:
				var dentro := true
				for k in 3:
					var q := base_v[base_i[bt * 3 + k]]
					if absf(q.x) < 0.22 or q.y > 1.7 or not _bajo_cobertura(cob_o, q):
						dentro = false
						break
				if dentro:
					cubre_o.append(bt)
			malla.set_meta("cubre", cubre_o)
			print("  esconde ", cubre_o.size(), " triángulos de las orejas")
		if tipo == "cabeza":
			# Esconde la cabeza de la base y se pinta toda del color de piel del Piip.
			var cubre := PackedInt32Array()
			for bt in base_i.size() / 3:
				if base_v[base_i[bt * 3]].y > CORTE_CABEZA and base_v[base_i[bt * 3 + 1]].y > CORTE_CABEZA and base_v[base_i[bt * 3 + 2]].y > CORTE_CABEZA:
					cubre.append(bt)
			malla.set_meta("cubre", cubre)
			var blanco := Image.create(4, 4, false, Image.FORMAT_RGB8)
			blanco.fill(Color.WHITE)
			var mat_c: ShaderMaterial = malla.surface_get_material(0)
			mat_c.shader = load("res://piips/vinilo_doble.gdshader")
			mat_c.set_shader_parameter("usar_mascara", true)
			mat_c.set_shader_parameter("mascara_piel", ImageTexture.create_from_image(blanco))
		if tipo == "sombrero":
			var hv: PackedVector3Array = hechas[piezas[p].id].v
			var cubre_craneo := _tapa_craneo(hechas[piezas[p].id].v, hechas[piezas[p].id].i)
			var borde := _borde_gorro(hv)
			var centro := _centro_xz(hv)
			var cob := _cobertura(hv, hechas[piezas[p].id].i)
			malla.set_meta("cobertura", cob)
			# «encima» (coronas, flores, viseras): no esconden nada; el Piip las sube sobre el pelo.
			var encima: bool = e.get("modo", "") in ["encima", "ajustar"] or cubre_craneo <= 0.75
			malla.set_meta("modo", e.get("modo", "encima") if encima else "cerrado")
			malla.set_meta("tapa_pelo", not encima)
			malla.set_meta("tapa_cara", e.get("tapa_cara", false))
			malla.set_meta("borde", borde)
			malla.set_meta("centro", centro)
			if not encima:
				# El cráneo bajo un sombrero cerrado se esconde (si no, asoma a manchas por la copa);
				# solo por encima del borde, para que no se abran huecos en la frente ni en la nuca.
				var cubre := PackedInt32Array()
				for bt in base_i.size() / 3:
					var dentro := true
					for k in 3:
						var q := base_v[base_i[bt * 3 + k]]
						if q.y < _borde_en(borde, Vector2(q.x - centro.x, q.z - centro.y)) + 0.04 or not _bajo_cobertura(cob, q):
							dentro = false
							break
					if dentro:
						cubre.append(bt)
				malla.set_meta("cubre", cubre)
				print("  esconde ", cubre.size(), " triángulos del cráneo")
			print("  tapa el cráneo: ", snappedf(cubre_craneo, 0.01))
		ResourceSaver.save(malla, res)
		catalogo[piezas[p].id] = {"tipo": tipo, "hueco": piezas[p].hueco, "nombre": malla.get_meta("nombre"),
			"origen": e.archivo, "triangulos": hechas[piezas[p].id].i.size() / 3,
			"descripcion": e.get("descripcion", "") if p == 0 else ""}
	esc.free()


func _hueco(tipo: String) -> String:
	return {"pelo": "pelo", "sombrero": "cabeza", "accesorio": "accesorio", "atuendo": "atuendo", "cabeza": "forma_cabeza"}[tipo]


func _en_zona(p: Vector3, tipo: String) -> bool:
	match tipo:
		"pelo":
			return p.y > 1.05 or (p.y > 0.7 and absf(p.x) < 0.31)
		"sombrero":
			return p.y > 1.12 and absf(p.x) < 0.5
		"accesorio":
			return p.y > 1.13 and absf(p.x) < 0.5
		"atuendo":
			return p.y < CUELLO
		"cabeza":
			return p.y > CORTE_CABEZA - 0.015
	return false


func _muestra(img: Image, uv: Vector2) -> Color:
	var px := Vector2i(uv * Vector2(img.get_size()))
	return img.get_pixelv(px.clamp(Vector2i.ZERO, img.get_size() - Vector2i.ONE))


## Escala + traslación que lleva el modelo sobre la base (ICP con los puntos del cuerpo bajo el cuello,
## que son los que no cambian; en los atuendos, solo manos, brazos y piernas desnudas no se sabe, así que
## se usan todos y se descartan los pares lejanos).
func _encajar(v: PackedVector3Array, tipo: String, fuera: Dictionary) -> void:
	# Punto de partida: mismo ancho de brazos y mismos pies.
	# (Sin lo que esté a ras del punto más bajo: suelos con grosor que la IA pega a los pies.)
	var miny := _caja(v, fuera).position.y
	var bajo := fuera.duplicate()
	for k in v.size():
		if v[k].y < miny + 0.03:
			bajo[k] = true
	var cm := _caja(v, bajo)
	var cb := _caja(base_v)
	var s := cb.size.x / cm.size.x
	var tr := Vector3(cb.get_center().x - cm.get_center().x * s, cb.position.y - (cm.position.y - 0.03) * s, cb.get_center().z - cm.get_center().z * s)
	var umbrales := [0.08, 0.08, 0.05, 0.05, 0.03, 0.03, 0.03, 0.02, 0.02, 0.015, 0.015]
	for u: float in umbrales:
		var sm := Vector3.ZERO
		var sb := Vector3.ZERO
		var pares: Array[Vector3] = []
		var paso := maxi(1, v.size() / 3000)
		for k in range(0, v.size(), paso):
			if fuera.has(k):
				continue
			var p := v[k] * s + tr
			if tipo != "atuendo" and p.y > CUELLO - 0.05:
				continue
			var q := _cercano(p)
			if p.distance_to(base_v[q]) < u:
				pares.append(v[k])
				pares.append(base_v[q])
				sm += v[k]
				sb += base_v[q]
		var np := pares.size() / 2
		if np < 100:
			break
		sm /= np
		sb /= np
		var num := 0.0
		var den := 0.0
		for i in np:
			var m := pares[i * 2] - sm
			num += m.dot(pares[i * 2 + 1] - sb)
			den += m.length_squared()
		s = num / den
		tr = sb - sm * s
	for k in v.size():
		v[k] = v[k] * s + tr
	print("encaje: escala ", snappedf(s, 0.001), " desplazamiento ", tr.snappedf(0.001))


func _normales(v: PackedVector3Array, idx: PackedInt32Array) -> PackedVector3Array:
	var n := PackedVector3Array()
	n.resize(v.size())
	for t in idx.size() / 3:
		# Godot guarda los triángulos en sentido horario visto desde fuera: este orden da la normal hacia fuera.
		var f := (v[idx[t * 3 + 2]] - v[idx[t * 3]]).cross(v[idx[t * 3 + 1]] - v[idx[t * 3]])
		for k in 3:
			n[idx[t * 3 + k]] += f
	# Los vértices repetidos en la misma posición (costuras de la textura) comparten normal: si no, cada
	# costura se ve como una arista dura y la pieza parece de cristales.
	var suma := {}
	for k in n.size():
		var c := v[k].snappedf(0.0005)
		suma[c] = suma.get(c, Vector3.ZERO) + n[k]
	for k in n.size():
		var m: Vector3 = suma[v[k].snappedf(0.0005)]
		n[k] = m.normalized() if m.length_squared() > 0.0 else Vector3.UP
	return n


## Cierre morfológico sobre la malla (crece y encoge «vueltas» anillos): tapa agujeros de la pieza
## donde su color se parecía al de la base. Al final, fuera las islas pequeñas.
func _cerrar(marca: PackedByteArray, idx: PackedInt32Array, pos: PackedVector3Array, vueltas: int) -> void:
	var por_vert := {}
	var clave := PackedVector3Array()
	clave.resize(pos.size())
	for k in pos.size():
		clave[k] = pos[k].snappedf(0.0005)
	for t in marca.size():
		for k in 3:
			var c := clave[idx[t * 3 + k]]
			if not por_vert.has(c):
				por_vert[c] = PackedInt32Array()
			por_vert[c].append(t)
	var vecinos := func(t: int) -> PackedInt32Array:
		var r := PackedInt32Array()
		for k in 3:
			r.append_array(por_vert[clave[idx[t * 3 + k]]])
		return r
	for fase in [1, 0]:
		for vuelta in vueltas:
			var copia := marca.duplicate()
			for t in marca.size():
				if copia[t] == fase:
					continue
				for o: int in vecinos.call(t):
					if copia[o] == fase:
						marca[t] = fase
						break
	var mias := PackedInt32Array()
	for t in marca.size():
		if marca[t]:
			mias.append(t)
	for t in _islas_pequenas(idx, mias, 40, pos):
		marca[t] = 0


## Fracción de direcciones hacia arriba (desde el centro del cráneo) que chocan con el sombrero.
func _tapa_craneo(v: PackedVector3Array, idx: PackedInt32Array) -> float:
	var centro := Vector3(0, 1.55, 0)
	var total := 0
	var dan := 0
	for i in 12:
		for j in 3:
			var az := TAU * i / 12.0
			var el := deg_to_rad(35.0 + 25.0 * j)
			var dir := Vector3(cos(el) * cos(az), sin(el), cos(el) * sin(az))
			total += 1
			for t in idx.size() / 3:
				if Geometry3D.ray_intersects_triangle(centro, dir, v[idx[t * 3]], v[idx[t * 3 + 1]], v[idx[t * 3 + 2]]) != null:
					dan += 1
					break
	return float(dan) / total


func _caja(v: PackedVector3Array, fuera: Dictionary = {}) -> AABB:
	var c := AABB()
	var primero := true
	for k in v.size():
		if fuera.has(k):
			continue
		c = AABB(v[k], Vector3.ZERO) if primero else c.expand(v[k])
		primero = false
	return c


## Vértices de islas planas y anchas (un suelo que la IA a veces genera bajo los pies) y de los
## triángulos horizontales a ras del punto más bajo (el suelo pegado a los pies; las suelas no se ven).
func _suelo(v: PackedVector3Array, idx: PackedInt32Array) -> Dictionary:
	var miny := INF
	for p in v:
		miny = minf(miny, p.y)
	var bajos := {}
	for t in idx.size() / 3:
		var a := v[idx[t * 3]]
		var b := v[idx[t * 3 + 1]]
		var c := v[idx[t * 3 + 2]]
		if maxf(a.y, maxf(b.y, c.y)) < miny + 0.015:
			var n := (b - a).cross(c - a)
			if n.length_squared() > 0.0 and absf(n.normalized().y) > 0.9:
				for k in 3:
					bajos[idx[t * 3 + k]] = true
	var todos := PackedInt32Array()
	for t in idx.size() / 3:
		todos.append(t)
	var r := {}
	for grupo: PackedInt32Array in _grupos(idx, todos, v):
		var vs := {}
		for t in grupo:
			for k in 3:
				vs[idx[t * 3 + k]] = true
		var c := AABB()
		var primero := true
		for k: int in vs:
			c = AABB(v[k], Vector3.ZERO) if primero else c.expand(v[k])
			primero = false
		if c.size.y < 0.06 and maxf(c.size.x, c.size.z) > 0.6:
			r.merge(vs)
			print("  suelo fuera: ", vs.size(), " vértices")
	if bajos.size() > 200:
		print("  suelo a ras de los pies fuera: ", bajos.size(), " vértices")
		r.merge(bajos)
	return r


## Grupos de triángulos unidos (soldando vértices en la misma posición).
func _grupos(idx: PackedInt32Array, tris: PackedInt32Array, pos: PackedVector3Array) -> Array:
	var por_vert := {}
	for t in tris:
		for k in 3:
			var c := pos[idx[t * 3 + k]].snappedf(0.0005)
			if not por_vert.has(c):
				por_vert[c] = PackedInt32Array()
			por_vert[c].append(t)
	var visto := {}
	var r := []
	for t0 in tris:
		if visto.has(t0):
			continue
		var grupo := PackedInt32Array([t0])
		visto[t0] = true
		var i := 0
		while i < grupo.size():
			var t := grupo[i]
			i += 1
			for k in 3:
				for o: int in por_vert[pos[idx[t * 3 + k]].snappedf(0.0005)]:
					if not visto.has(o):
						visto[o] = true
						grupo.append(o)
		r.append(grupo)
	return r


## Mediana (canal a canal) de los colores de los triángulos que cumplen «cond».
func _mediana(col: Array[Color], cond: Callable) -> Color:
	var r := PackedFloat32Array()
	var g := PackedFloat32Array()
	var b := PackedFloat32Array()
	for tr in col.size():
		if cond.call(tr):
			r.append(col[tr].r)
			g.append(col[tr].g)
			b.append(col[tr].b)
	if r.is_empty():
		return Color(0.5, 0.5, 0.5)
	r.sort()
	g.sort()
	b.sort()
	return Color(r[r.size() / 2], g[g.size() / 2], b[b.size() / 2])


## Mismo material con otra luz: tono y saturación parecidos; el brillo puede variar bastante.
func _parecido(c: Color, ref: Color) -> bool:
	if ref.s < 0.15:
		return c.s < 0.15 + ref.s and absf(c.v - ref.v) < 0.22
	var dh := absf(c.h - ref.h)
	dh = minf(dh, 1.0 - dh)
	return dh < 0.05 and absf(c.s - ref.s) < 0.18 and absf(c.v - ref.v) < 0.28


## Modelo entero encajado, con la pieza en rojo (para revisar la separación).
func _depurar(id: String, a: Array, es_pieza: PackedByteArray) -> void:
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nv := PackedVector3Array()
	var cols := PackedColorArray()
	for t in idx.size() / 3:
		for k in 3:
			nv.append(v[idx[t * 3 + k]])
			cols.append(Color(0.9, 0.15, 0.1) if es_pieza[t] else Color(0.75, 0.75, 0.75))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = nv
	arr[Mesh.ARRAY_COLOR] = cols
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://depurar"))
	ResourceSaver.save(m, "user://depurar/" + id + ".res")


## Distancia de color que pesa más el tono que el brillo (la luz horneada cambia sobre todo el brillo).
func _dcol(a: Color, b: Color) -> float:
	var dh := absf(a.h - b.h)
	dh = minf(dh, 1.0 - dh)
	var peso_tono := minf(a.s, b.s) * 2.0  # en grises el tono no significa nada
	return sqrt(pow(dh * 6.0 * peso_tono, 2) + pow((a.s - b.s) * 1.6, 2) + pow((a.v - b.v) * 0.8, 2))


## Las cabezas se encajan además por el cráneo (de las orejas para arriba), que es lo que tiene que
## coincidir para que el pelo y los sombreros entren igual; la mandíbula pasa poco a poco al encaje
## del cuerpo para que el cuello siga unido.
func _encajar_craneo(v: PackedVector3Array) -> void:
	var s := 1.0
	var tr := Vector3.ZERO
	for u: float in [0.06, 0.04, 0.03, 0.02, 0.02, 0.015]:
		var sm := Vector3.ZERO
		var sb := Vector3.ZERO
		var pares: Array[Vector3] = []
		for k in range(0, v.size(), 2):
			if v[k].y < 1.55:
				continue
			var p := v[k] * s + tr
			var q := _cercano(p)
			if base_v[q].y > 1.5 and p.distance_to(base_v[q]) < u:
				pares.append(v[k])
				pares.append(base_v[q])
				sm += v[k]
				sb += base_v[q]
		var np := pares.size() / 2
		if np < 50:
			break
		sm /= np
		sb /= np
		var num := 0.0
		var den := 0.0
		for i in np:
			var m := pares[i * 2] - sm
			num += m.dot(pares[i * 2 + 1] - sb)
			den += m.length_squared()
		s = num / den
		tr = sb - sm * s
	print("  cráneo: escala ", snappedf(s, 0.001), " desplazamiento ", tr.snappedf(0.001))
	for k in v.size():
		var w := smoothstep(1.12, 1.35, v[k].y)
		v[k] = v[k].lerp(v[k] * s + tr, w)


## La IA a veces pinta manchas de piel dentro de la textura de un sombrero o un pelo: los texels con color de
## piel dentro de los triángulos de la pieza se pintan con el color de su alrededor (o el de la pieza).
func _repintar_piel(img: Image, es_pieza: PackedByteArray, idx: PackedInt32Array, uv: PackedVector2Array, pieles: Array) -> void:
	var tam := Vector2(img.get_size())
	var es_piel := func(c: Color) -> bool:
		for p: Color in pieles:
			if _parecido(c, p):
				return true
		return false
	# Color general de la pieza (por si un triángulo es todo piel).
	var cols: Array[Color] = []
	for t in es_pieza.size():
		if es_pieza[t]:
			var c := _muestra(img, (uv[idx[t * 3]] + uv[idx[t * 3 + 1]] + uv[idx[t * 3 + 2]]) / 3.0)
			if not es_piel.call(c):
				cols.append(c)
	if cols.is_empty():
		return
	var general := _mediana(cols, func(_t): return true)
	var cambiados := 0
	for t in es_pieza.size():
		if not es_pieza[t]:
			continue
		var a := uv[idx[t * 3]] * tam
		var b := uv[idx[t * 3 + 1]] * tam
		var c := uv[idx[t * 3 + 2]] * tam
		var caja := Rect2(a, Vector2.ZERO).expand(b).expand(c).grow(1.0)
		var x0 := clampi(int(caja.position.x), 0, img.get_width() - 1)
		var y0 := clampi(int(caja.position.y), 0, img.get_height() - 1)
		var x1 := clampi(int(caja.end.x), 0, img.get_width() - 1)
		var y1 := clampi(int(caja.end.y), 0, img.get_height() - 1)
		if (x1 - x0) * (y1 - y0) > 4000:
			continue
		var piel_px: Array[Vector2i] = []
		var suma := Color(0, 0, 0, 0)
		var n := 0
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var px := img.get_pixel(x, y)
				if es_piel.call(px):
					piel_px.append(Vector2i(x, y))
				else:
					suma += px
					n += 1
		if piel_px.is_empty():
			continue
		var relleno := suma / n if n > 3 else general
		relleno.a = 1.0
		for q in piel_px:
			img.set_pixelv(q, relleno)
		cambiados += piel_px.size()
	if cambiados > 0:
		print("  texels de piel repintados: ", cambiados)


## Zonas que nunca son de la pieza aunque el cierre morfológico llegue a ellas.
func _vetado(e: Dictionary, p: Vector3, d: float) -> bool:
	if e.tipo != "sombrero":
		return false
	# Los sombreros no tapan la cara (la IA a veces pinta ojos, pelo o una máscara), salvo los cascos
	# cerrados, marcados con «tapa_cara».
	if not e.get("tapa_cara", false) and p.z > 0.02 and absf(p.x) < 0.3 and (p.y < 1.55 or (p.y < 1.58 and d < MUY_LEJOS)):
		return true
	return false


## Mapa de cobertura del sombrero: para cada dirección desde el centro del cráneo (COB_AZ × COB_EL),
## a qué distancia está la cara más lejana del sombrero (0 = por ahí no hay sombrero). Lo que quede
## más cerca que eso en una dirección cubierta va dentro del sombrero.
const COB_CENTRO := Vector3(0, 1.55, 0)
const COB_AZ := 48
const COB_EL := 24
const COB_EL_MIN := -40.0


func _celda_cob(d: Vector3) -> int:
	var az := int(fposmod(atan2(d.z, d.x), TAU) / TAU * COB_AZ) % COB_AZ
	var el := rad_to_deg(asin(clampf(d.normalized().y, -1.0, 1.0)))
	var e := clampi(int((el - COB_EL_MIN) / (90.0 - COB_EL_MIN) * COB_EL), 0, COB_EL - 1)
	return e * COB_AZ + az


func _dir_cob(celda: int) -> Vector3:
	var az := (float(celda % COB_AZ) + 0.5) / COB_AZ * TAU
	var el := deg_to_rad(COB_EL_MIN + (float(celda / COB_AZ) + 0.5) / COB_EL * (90.0 - COB_EL_MIN))
	return Vector3(cos(el) * cos(az), sin(el), cos(el) * sin(az))


func _cobertura(v: PackedVector3Array, idx: PackedInt32Array) -> PackedFloat32Array:
	var r := PackedFloat32Array()
	r.resize(COB_AZ * COB_EL)
	for t in idx.size() / 3:
		var a := v[idx[t * 3]]
		var b := v[idx[t * 3 + 1]]
		var c := v[idx[t * 3 + 2]]
		# Celdas que puede tocar el triángulo: las de sus vértices y su centro, más las vecinas.
		var celdas := {}
		for p in [a, b, c, (a + b + c) / 3.0]:
			var k := _celda_cob(p - COB_CENTRO)
			var e := k / COB_AZ
			var z := k % COB_AZ
			for de in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					if e + de >= 0 and e + de < COB_EL:
						celdas[(e + de) * COB_AZ + posmod(z + dz, COB_AZ)] = true
		for k: int in celdas:
			var hit = Geometry3D.ray_intersects_triangle(COB_CENTRO, _dir_cob(k), a, b, c)
			if hit != null:
				r[k] = maxf(r[k], (hit as Vector3).distance_to(COB_CENTRO))
	return r


func _bajo_cobertura(cob: PackedFloat32Array, p: Vector3) -> bool:
	var d := p - COB_CENTRO
	var r := cob[_celda_cob(d)]
	return r > 0.0 and d.length() < r


func _aplanar(img: Image, id: String) -> Image:
	var ent := "/tmp/piip_tex_%s.png" % id
	var sal := "/tmp/piip_tex_%s_plana.png" % id
	img.save_png(ent)
	var salida := []
	var r := OS.execute("python3", [ProjectSettings.globalize_path("res://piips/herramientas/aplanar_textura.py"), ent, sal], salida, true)
	if r != 0 or not FileAccess.file_exists(sal):
		print("  no se pudo aplanar la textura: ", salida)
		return img
	return Image.load_from_file(sal)
