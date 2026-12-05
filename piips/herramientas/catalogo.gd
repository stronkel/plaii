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
var TEX_MAX := int(OS.get_environment("TEX_MAX")) if OS.has_environment("TEX_MAX") else 1024
const BASE_ANTIGUA := "res://piips/fuentes/plaii/piip_base_10k.glb"  # con la que se hicieron las narices
const TEX_MR := 512  # el mapa de metal y rugosidad no necesita tanta resolución
const NARIZ_ALTO := 0.005  # lo que sale de la cara más que esto es nariz
const NARIZ_BAJAR := 9       # filas (de PiipNariz.PASO) que se baja la nariz respecto al modelo
const NARIZ_ESCALA := 0.72   # tamaño (ancho y alto) respecto al modelo
const NARIZ_ALTURA := 0.85   # cuánto sale, respecto al modelo
const NARIZ_PIE := 4        # celdas (de PiipNariz.PASO) en las que la nariz baja hasta la cara
const NARIZ_SUAVE := 3      # pasadas de suavizado del relieve (la malla de la IA es muy basta ahí)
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
	# Metal y rugosidad (si el modelo los trae, p. ej. los texturizadores PBR de Wan2GP).
	var img_mr: Image = null
	if mat.roughness_texture != null and mat.roughness_texture != mat.albedo_texture:
		img_mr = mat.roughness_texture.get_image()
		if img_mr.is_compressed():
			img_mr.decompress()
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
	if e.tipo in ["cabeza", "nariz"]:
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
	if e.tipo == "nariz":
		_cara_sobre_base(v, idx, cen_t, dist)
		_montar_nariz(e, v, idx)
		esc.free()
		return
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
			# Barbilla, cuello y manos de color piel nunca son atuendo, aunque la cabeza o las manos de ese
			# modelo queden algo apartadas de las de la base (salían como flecos bajo la barbilla).
			if como_piel and piel[tr] and (cen_t[tr].y > 1.0 or absf(cen_t[tr].x) > 0.55):
				continue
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
	if e.tipo == "cabeza":
		img = _limpiar_cabeza(img, e.id)
	img.generate_mipmaps()
	var tex := PortableCompressedTexture2D.new()
	tex.create_from_image(img, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, false, 0.85)
	var ruta_tex: String = SALIDA + "tex/" + e.id + ".res"
	ResourceSaver.save(tex, ruta_tex)
	tex = load(ruta_tex)
	mapa_mr = null
	if img_mr != null:
		img_mr.convert(Image.FORMAT_RGB8)
		img_mr.resize(TEX_MR, TEX_MR, Image.INTERPOLATE_BILINEAR)
		img_mr.generate_mipmaps()
		var mr := PortableCompressedTexture2D.new()
		mr.create_from_image(img_mr, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, false, 0.9)
		var ruta_mr: String = SALIDA + "tex/" + e.id + "_mr.res"
		ResourceSaver.save(mr, ruta_mr)
		mapa_mr = load(ruta_mr)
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
			# Bien por encima de la mandíbula se esconde siempre; en la zona de la mandíbula y la nuca,
			# solo lo que la cabeza nueva tapa (por fuera o por dentro). Con un corte recto por altura
			# quedaba un hueco abierto entre la cabeza nueva y el cuello de la base.
			var tapa_cab := _tapado_por(malla)
			var cubre := PackedInt32Array()
			for bt in base_i.size() / 3:
				var todos := true
				for k in 3:
					var q := base_i[bt * 3 + k]
					if base_v[q].y < CORTE_CABEZA - 0.03 or (base_v[q].y < CORTE_CABEZA + 0.08 and not tapa_cab[q]):
						todos = false
						break
				if todos:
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
	return {"pelo": "pelo", "sombrero": "cabeza", "accesorio": "accesorio", "atuendo": "atuendo", "cabeza": "forma_cabeza", "nariz": "nariz"}[tipo]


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
		"nariz":
			return absf(p.x) < 0.12 and p.y > 1.3 and p.y < 1.62 and p.z > 0.1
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


## Narices: la cara de cada generación queda algo hundida o adelantada respecto a la base; se lleva
## hacia delante o atrás para que el contorno de la nariz (mejillas, frente, labio) coincida con la base.
func _cara_sobre_base(v: PackedVector3Array, idx: PackedInt32Array, cen_t: PackedVector3Array, dist: PackedFloat32Array) -> void:
	var ds: Array[float] = []
	for tr in cen_t.size():
		var c := cen_t[tr]
		if c.z < 0.2 or absf(c.x) > 0.2 or c.y < 1.25 or c.y > 1.65:
			continue
		if absf(c.x) < 0.08 and c.y > 1.31 and c.y < 1.52:
			continue  # la nariz
		ds.append(dist[tr])
	ds.sort()
	var med: float = ds[ds.size() / 2] if ds.size() > 0 else 0.0
	print("  cara: se mueve ", snappedf(-med, 0.001), " hacia delante")
	for k in v.size():
		if v[k].z > 0.0 and v[k].y > 1.15:
			v[k].z -= med
	for tr in cen_t.size():
		var c := (v[idx[tr * 3]] + v[idx[tr * 3 + 1]] + v[idx[tr * 3 + 2]]) / 3.0
		if c.z > 0.0 and c.y > 1.15:
			cen_t[tr] = c
			var q := _cercano(c)
			dist[tr] = (c - base_v[q]).dot(base_n[q])


## Narices: la IA hace la malla muy basta por la cara, así que no se recortan triángulos: se mide cuánto
## sale la cara del modelo sobre la de la base en una rejilla (PiipNariz), se queda el bulto de la nariz
## y se hace una malla limpia con ese relieve, que en el Piip se recoloca sobre la cabeza que lleve.
func _montar_nariz(e: Dictionary, v: PackedVector3Array, idx: PackedInt32Array) -> void:
	var nx := PiipNariz.NX
	var ny := PiipNariz.NY
	var zm := PiipNariz.frente(v, idx)
	# Las narices se generaron sobre la base antigua (10.000 triángulos): el relieve se mide contra esa
	# cara, no contra la base actual, que es más lisa y algo distinta. Luego se pone sobre cualquier cabeza.
	var zb := _frente_base_antigua()
	var h := PackedFloat32Array()
	h.resize(nx * ny)
	for c in h.size():
		h[c] = zm[c] - zb[c] if is_finite(zm[c]) and is_finite(zb[c]) else 0.0
	h = _suavizar_rejilla(h, NARIZ_SUAVE)
	h = _sin_fondo(h)
	# Simétrica (la IA las saca algo torcidas).
	var sim := h.duplicate()
	for j in ny:
		for i in nx:
			sim[j * nx + i] = (h[j * nx + i] + h[j * nx + nx - 1 - i]) * 0.5
	h = sim
	if OS.has_environment("MEDIR"):
		var im := Image.create(nx, ny, false, Image.FORMAT_RGB8)
		for c in h.size():
			var val := clampf(h[c] / 0.08 + 0.5, 0, 1)
			im.set_pixel(c % nx, ny - 1 - c / nx, Color(val, val, val))
		im.save_png("user://nariz_" + e.id + ".png")
	# Pico de la nariz en el centro de la cara y bulto conectado a él.
	var pico := -1
	for j in ny:
		for i in nx:
			var x := PiipNariz.X0 + i * PiipNariz.PASO
			var y := PiipNariz.Y0 + j * PiipNariz.PASO
			if absf(x) < 0.05 and y > 1.3 and y < 1.52 and (pico < 0 or h[j * nx + i] > h[pico]):
				pico = j * nx + i
	# Núcleo: lo conectado al pico que sale más de un 40 % de él (en el relieve se ve un borde claro).
	var umbral := maxf(NARIZ_ALTO, h[pico] * 0.4)
	var dentro := PackedByteArray()
	dentro.resize(nx * ny)
	var pila := [pico]
	dentro[pico] = 1
	while not pila.is_empty():
		var c: int = pila.pop_back()
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var i: int = c % nx + o.x
			var j: int = c / nx + o.y
			if i < 0 or j < 0 or i >= nx or j >= ny:
				continue
			var d := j * nx + i
			if not dentro[d] and h[d] > umbral:
				dentro[d] = 1
				pila.append(d)
	# Alrededor del núcleo, el pie de la nariz se funde con la cara en NARIZ_PIE celdas.
	var lejos := PackedFloat32Array()
	lejos.resize(nx * ny)
	for c in lejos.size():
		lejos[c] = 0.0 if dentro[c] else 99.0
	for _p in NARIZ_PIE + 1:
		for j in ny:
			for i in nx:
				var c := j * nx + i
				for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
					if i + o.x < 0 or j + o.y < 0 or i + o.x >= nx or j + o.y >= ny:
						continue
					lejos[c] = minf(lejos[c], lejos[(j + o.y) * nx + i + o.x] + (1.414 if o.x != 0 and o.y != 0 else 1.0))
	var alto := PackedFloat32Array()
	alto.resize(nx * ny)
	for c in alto.size():
		alto[c] = maxf(h[c], 0.0) * (1.0 - smoothstep(0.0, NARIZ_PIE, lejos[c]))
	alto = _suavizar_rejilla(alto, 2)
	# Más pequeña y más baja que en el modelo: los ojos del Piip son grandes y van más abajo que los de
	# la IA, y la nariz tiene que caber entre ojos y boca sin taparlos.
	var cy := 0.0
	var peso := 0.0
	for c in alto.size():
		cy += (c / nx) * alto[c]
		peso += alto[c]
	cy /= maxf(peso, 1e-6)
	var cx := (nx - 1) * 0.5
	var nueva := PackedFloat32Array()
	nueva.resize(alto.size())
	for j in ny:
		for i in nx:
			var fi := cx + (i - cx) / NARIZ_ESCALA
			var fj := cy + (j + NARIZ_BAJAR - cy) / NARIZ_ESCALA
			if fi < 0 or fj < 0 or fi > nx - 1.001 or fj > ny - 1.001:
				continue
			var i0 := int(fi)
			var j0 := int(fj)
			var u := fi - i0
			var w := fj - j0
			var a0 := lerpf(alto[j0 * nx + i0], alto[j0 * nx + i0 + 1], u)
			var a1 := lerpf(alto[(j0 + 1) * nx + i0], alto[(j0 + 1) * nx + i0 + 1], u)
			nueva[j * nx + i] = lerpf(a0, a1, w) * NARIZ_ALTURA
	alto = nueva
	# Malla: celdas con relieve y una vuelta más alrededor (borde a ras de la cara).
	var usa := PackedByteArray()
	usa.resize(nx * ny)
	var caja := Rect2()
	var primera := true
	for j in ny:
		for i in nx:
			if alto[j * nx + i] < 0.0004:
				continue
			for dj in range(-2, 3):
				for di in range(-2, 3):
					if i + di >= 0 and j + dj >= 0 and i + di < nx and j + dj < ny:
						usa[(j + dj) * nx + i + di] = 1
	var num := PackedInt32Array()
	num.resize(nx * ny)
	num.fill(-1)
	var nv := PackedVector3Array()
	var nu := PackedVector2Array()
	var na := PackedFloat32Array()
	for j in ny:
		for i in nx:
			var c := j * nx + i
			if not usa[c] or not is_finite(zb[c]):
				continue
			var p := Vector3(PiipNariz.X0 + i * PiipNariz.PASO, PiipNariz.Y0 + j * PiipNariz.PASO, zb[c] + alto[c] - PiipNariz.HUNDIR)
			num[c] = nv.size()
			nv.append(p)
			nu.append(base_uv[_cercano(Vector3(p.x, p.y, zb[c]))])
			na.append(alto[c])
			if primera:
				caja = Rect2(p.x, p.y, 0, 0)
				primera = false
			caja = caja.expand(Vector2(p.x, p.y))
	var ni := PackedInt32Array()
	for j in ny - 1:
		for i in nx - 1:
			var a := num[j * nx + i]
			var b := num[j * nx + i + 1]
			var c := num[(j + 1) * nx + i]
			var d := num[(j + 1) * nx + i + 1]
			if a < 0 or b < 0 or c < 0 or d < 0:
				continue
			ni.append_array([a, d, b, a, c, d])
	var maxa := 0.0
	for x in na:
		maxa = maxf(maxa, x)
	print("  nariz: ", ni.size() / 3, " triángulos, de x ", snappedf(caja.position.x, 0.001), " a ", snappedf(caja.end.x, 0.001),
		", de y ", snappedf(caja.position.y, 0.001), " a ", snappedf(caja.end.y, 0.001), ", sale ", snappedf(maxa, 0.001))
	var hs := PackedInt32Array()
	var ws := PackedFloat32Array()
	hs.resize(nv.size() * 4)
	ws.resize(nv.size() * 4)
	for k in nv.size():
		hs[k * 4] = _hueso_cabeza()
		ws[k * 4] = 1.0
	var nn := PiipNariz.normales(nv, ni)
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
	var ceros := PackedVector3Array()
	ceros.resize(nv.size())
	forma[Mesh.ARRAY_VERTEX] = ceros
	forma[Mesh.ARRAY_NORMAL] = nn
	var malla := ArrayMesh.new()
	malla.add_blend_shape("peso")
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [forma])
	# Material propio (para miniaturas); en el Piip la nariz usa el del cuerpo, así va del color de la piel.
	var blanco := Image.create(4, 4, false, Image.FORMAT_RGB8)
	blanco.fill(Color.WHITE)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://piips/vinilo.gdshader")
	mat.set_shader_parameter("atlas", ImageTexture.create_from_image(blanco))
	mat.set_shader_parameter("usar_mascara", true)
	mat.set_shader_parameter("mascara_piel", ImageTexture.create_from_image(blanco))
	mat.set_shader_parameter("aplanar", 0.0)
	malla.surface_set_material(0, mat)
	malla.set_meta("hueco", "nariz")
	malla.set_meta("tipo", "nariz")
	malla.set_meta("nombre", e.nombre)
	malla.set_meta("alto", na)
	malla.set_meta("cubre", PackedInt32Array())
	var res: String = SALIDA + e.id + ".res"
	ResourceSaver.save(malla, res)
	catalogo[e.id] = {"tipo": "nariz", "hueco": "nariz", "nombre": e.nombre, "origen": e.archivo,
		"triangulos": ni.size() / 3, "descripcion": e.get("descripcion", "")}


## Quita a la rejilla la diferencia general de forma entre la cara del modelo y la de la base (mejillas,
## mentón): una superficie de segundo grado ajustada a todo menos al bulto de la nariz.
func _sin_fondo(h: PackedFloat32Array) -> PackedFloat32Array:
	var nx := PiipNariz.NX
	var usa := PackedByteArray()
	usa.resize(h.size())
	usa.fill(1)
	var coef := PackedFloat64Array()
	coef.resize(6)
	for vuelta in 4:
		var m := []
		for r in 6:
			var fila := PackedFloat64Array()
			fila.resize(7)
			m.append(fila)
		for c in h.size():
			if not usa[c]:
				continue
			var x := (c % nx) / float(nx) - 0.5
			var y := (c / nx) / float(PiipNariz.NY) - 0.5
			var f := [1.0, x, y, x * x, x * y, y * y]
			for r in 6:
				for k in 6:
					m[r][k] += f[r] * f[k]
				m[r][6] += f[r] * h[c]
		coef = _resolver(m)
		for c in h.size():
			var x := (c % nx) / float(nx) - 0.5
			var y := (c / nx) / float(PiipNariz.NY) - 0.5
			var b := coef[0] + coef[1] * x + coef[2] * y + coef[3] * x * x + coef[4] * x * y + coef[5] * y * y
			usa[c] = 1 if h[c] - b < 0.004 else 0
	var r := h.duplicate()
	for c in h.size():
		var x := (c % nx) / float(nx) - 0.5
		var y := (c / nx) / float(PiipNariz.NY) - 0.5
		r[c] = h[c] - (coef[0] + coef[1] * x + coef[2] * y + coef[3] * x * x + coef[4] * x * y + coef[5] * y * y)
	return r


func _resolver(m: Array) -> PackedFloat64Array:
	var n := m.size()
	for i in n:
		var p := i
		for r in range(i + 1, n):
			if absf(m[r][i]) > absf(m[p][i]):
				p = r
		var t = m[i]
		m[i] = m[p]
		m[p] = t
		if absf(m[i][i]) < 1e-12:
			continue
		for r in range(i + 1, n):
			var f: float = m[r][i] / m[i][i]
			for k in range(i, n + 1):
				m[r][k] -= f * m[i][k]
	var x := PackedFloat64Array()
	x.resize(n)
	for i in range(n - 1, -1, -1):
		var s: float = m[i][n]
		for k in range(i + 1, n):
			s -= m[i][k] * x[k]
		x[i] = s / m[i][i] if absf(m[i][i]) > 1e-12 else 0.0
	return x


## Vértices de la base que una malla tapa: un rayo por la normal (hacia fuera, desde algo dentro, o
## hacia dentro) la encuentra cerca.
func _tapado_por(malla: ArrayMesh) -> PackedByteArray:
	var arr := malla.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var rej := {}
	for t in idx.size() / 3:
		var c := _celda((v[idx[t * 3]] + v[idx[t * 3 + 1]] + v[idx[t * 3 + 2]]) / 3.0)
		if not rej.has(c):
			rej[c] = PackedInt32Array()
		rej[c].append(t)
	var r := PackedByteArray()
	r.resize(base_v.size())
	for q in base_v.size():
		if base_v[q].y < CORTE_CABEZA - 0.04 or base_v[q].y > CORTE_CABEZA + 0.1:
			continue
		var c := _celda(base_v[q])
		var hecho := false
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				for dz in range(-1, 2):
					for t: int in rej.get(c + Vector3i(dx, dy, dz), PackedInt32Array()):
						var a := v[idx[t * 3]]
						var b := v[idx[t * 3 + 1]]
						var d := v[idx[t * 3 + 2]]
						var h = Geometry3D.ray_intersects_triangle(base_v[q] - base_n[q] * 0.02, base_n[q], a, b, d)
						if h != null and base_v[q].distance_to(h) < 0.05:
							hecho = true
						else:
							h = Geometry3D.ray_intersects_triangle(base_v[q] + base_n[q] * 0.002, -base_n[q], a, b, d)
							hecho = h != null and base_v[q].distance_to(h) < 0.04
						if hecho: break
					if hecho: break
				if hecho: break
			if hecho: break
		r[q] = 1 if hecho else 0
	return r


func _frente_base_antigua() -> PackedFloat32Array:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_file(ProjectSettings.globalize_path(BASE_ANTIGUA), st)
	var esc := doc.generate_scene(st)
	var mi: MeshInstance3D = esc.find_children("*", "MeshInstance3D", true, false)[0]
	var a := mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for k in v.size():
		v[k] = mi.transform * v[k] + Vector3(0, SUBIR, 0)
	esc.free()
	return PiipNariz.frente(v, a[Mesh.ARRAY_INDEX])


func _suavizar_rejilla(r: PackedFloat32Array, pasadas: int) -> PackedFloat32Array:
	var nx := PiipNariz.NX
	var ny := PiipNariz.NY
	for _p in pasadas:
		var s := r.duplicate()
		for j in range(1, ny - 1):
			for i in range(1, nx - 1):
				var t := 0.0
				for dj in range(-1, 2):
					for di in range(-1, 2):
						t += r[(j + dj) * nx + i + di]
				s[j * nx + i] = t / 9.0
		r = s
	return r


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


func _limpiar_cabeza(img: Image, id: String) -> Image:
	var ent := "/tmp/piip_cab_%s.png" % id
	var sal := "/tmp/piip_cab_%s_limpia.png" % id
	img.save_png(ent)
	var salida := []
	var r := OS.execute("python3", [ProjectSettings.globalize_path("res://piips/herramientas/limpiar_cabeza.py"), ent, sal], salida, true)
	print("  ", "".join(salida).strip_edges())
	if r != 0 or not FileAccess.file_exists(sal):
		return img
	var limpia := Image.load_from_file(sal)
	limpia.convert(img.get_format())
	return limpia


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
