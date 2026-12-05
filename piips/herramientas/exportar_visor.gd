# Exporta las piezas para el visor web de revisión (fuera del programa): el Piip de pie en reposo,
# horneado en esa postura, y cada pieza con su textura. Formato propio y pequeño (posiciones y normales
# en int16, UV en uint16), que lee la página del visor.
# Uso (necesita pantalla, por la textura de la cara):
#   xvfb-run godot --path . --rendering-driver opengl3 --audio-driver Dummy res://piips/herramientas/exportar_visor.tscn -- <salida> [tipo ...]
extends Node3D

var salida := ""
var indice := {"cuerpo": {}, "piezas": []}
var texturas := {}  # ruta del recurso → nombre del jpg ya guardado


func _ready() -> void:
	OS.low_processor_usage_mode = false
	var a := OS.get_cmdline_user_args()
	salida = a[0] if a.size() > 0 else "/tmp/visor"
	var tipos: Array = Array(a.slice(1)) if a.size() > 1 else ["atuendo"]
	DirAccess.make_dir_recursive_absolute(salida)
	var e := PiipEstudio.new(Color("#efe4d4"), Color("#efe4d4"), false)
	add_child(e)
	# Cuerpo entero, una vez (cada pieza dice qué triángulos suyos esconde).
	var p := Piip.new()
	add_child(p)
	await p.construir({"base": "plaii", "piezas": []})
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var cuerpo := p._cuerpo
	var con := cuerpo.mesh
	cuerpo.mesh = p._cuerpo_original
	indice.cuerpo = _guardar(cuerpo, "cuerpo", _textura_cuerpo(p))
	cuerpo.mesh = con
	var cara: MeshInstance3D = p._cara_ba.get_child(0)
	var img_cara := p._vista_cara.get_texture().get_image()
	img_cara.save_png(salida + "/cara.png")
	indice.cara = _guardar(cara, "cara", "cara.png", false)
	p.queue_free()
	await get_tree().process_frame
	for tipo in tipos:
		for item: Dictionary in PiipCatalogo.de(tipo):
			if (item.get("piezas", []) as Array).is_empty():
				continue
			var ids: Array = (item.piezas as Array).duplicate()
			if tipo == "atuendo" and not PiipCatalogo.por_id(item.id + "_calzado").is_empty():
				ids.append(item.id + "_calzado")
			var q := Piip.new()
			add_child(q)
			await q.construir({"base": "plaii", "piezas": ids})
			for i in 3: await get_tree().process_frame
			var partes := []
			var fuera := {}
			for hueco: String in q._prendas:
				var mi: MeshInstance3D = q._prendas[hueco]
				if not is_instance_valid(mi) or not mi.visible:
					continue
				var orig: ArrayMesh = mi.get_meta("original")
				for t: int in orig.get_meta("cubre", PackedInt32Array()):
					fuera[t] = true
				var id: String = mi.get_meta("id")
				partes.append(_guardar(mi, id, _textura_pieza(mi)))
			var tapa := fuera.keys()
			tapa.sort()
			indice.piezas.append({"id": item.id, "tipo": tipo, "nombre": item.nombre,
				"descripcion": item.get("descripcion", ""), "partes": partes, "tapa": _tramos(tapa)})
			print(item.id, " ", partes.size(), " partes")
			q.queue_free()
			await get_tree().process_frame
	var f := FileAccess.open(salida + "/indice.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(indice))
	f.close()
	get_tree().quit()


## Malla en la postura actual, en coordenadas del mundo, a <nombre>.bin.
func _guardar(mi: MeshInstance3D, nombre: String, tex: String, piel := true) -> Dictionary:
	var m: ArrayMesh = mi.bake_mesh_from_current_skeleton_pose() if mi.skin != null or mi.get_parent() is Skeleton3D else mi.mesh
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var idx := PackedInt32Array()
	if a[Mesh.ARRAY_INDEX] != null:
		idx = a[Mesh.ARRAY_INDEX]
	else:
		idx = PackedInt32Array(range(v.size()))
	var t := mi.global_transform
	var caja := AABB(t * v[0], Vector3.ZERO)
	for k in v.size():
		v[k] = t * v[k]
		n[k] = (t.basis * n[k]).normalized()
		caja = caja.expand(v[k])
	var b := StreamPeerBuffer.new()
	for k in v.size():
		var q := (v[k] - caja.position) / caja.size.max(Vector3.ONE * 1e-5)
		for c in 3:
			b.put_u16(int(round(clampf(q[c], 0, 1) * 65535)))
	for k in v.size():
		for c in 3:
			b.put_16(int(round(clampf(n[k][c], -1, 1) * 32767)))
	for k in v.size():
		b.put_u16(int(round(clampf(uv[k].x, 0, 1) * 65535)))
		b.put_u16(int(round(clampf(uv[k].y, 0, 1) * 65535)))
	var ancho := 2 if v.size() < 65536 else 4
	for i in idx:
		if ancho == 2:
			b.put_u16(i)
		else:
			b.put_u32(i)
	var f := FileAccess.open(salida + "/" + nombre + ".bin", FileAccess.WRITE)
	f.store_buffer(b.data_array)
	f.close()
	return {"bin": nombre + ".bin", "nv": v.size(), "ni": idx.size(), "ancho": ancho,
		"min": [caja.position.x, caja.position.y, caja.position.z], "tam": [caja.size.x, caja.size.y, caja.size.z], "tex": tex}


## Textura del cuerpo con la piel ya pintada (la máscara dice dónde es piel).
func _textura_cuerpo(p: Piip) -> String:
	var mat := p._mat_cuerpo
	var img := (mat.get_shader_parameter("atlas") as Texture2D).get_image()
	img.decompress()
	img.convert(Image.FORMAT_RGB8)
	var piel := mat.get_shader_parameter("color_piel") as Color
	var masc_t := mat.get_shader_parameter("mascara_piel") as Texture2D
	if mat.get_shader_parameter("usar_mascara") and masc_t:
		var masc := masc_t.get_image()
		masc.decompress()
		masc.resize(img.get_width(), img.get_height())
		for y in img.get_height():
			for x in img.get_width():
				var w := masc.get_pixel(x, y).r
				if w > 0.0:
					img.set_pixel(x, y, img.get_pixel(x, y).lerp(piel, w))
	img.save_jpg(salida + "/cuerpo.jpg", 0.85)
	return "cuerpo.jpg"


func _textura_pieza(mi: MeshInstance3D) -> String:
	var mat := mi.material_override as ShaderMaterial
	if mat == null:
		mat = mi.mesh.surface_get_material(0) as ShaderMaterial
	if mat == null:
		return ""
	var tex := mat.get_shader_parameter("atlas") as Texture2D
	if tex == null:
		return ""
	var clave := tex.resource_path if tex.resource_path != "" else str(tex.get_instance_id())
	if texturas.has(clave):
		return texturas[clave]
	var img := tex.get_image()
	img.decompress()
	img.convert(Image.FORMAT_RGB8)
	if img.get_width() > 1024:
		img.resize(1024, 1024 * img.get_height() / img.get_width())
	var nombre := "tex_%d.jpg" % texturas.size()
	img.save_jpg(salida + "/" + nombre, 0.82)
	texturas[clave] = nombre
	return nombre


## Lista ordenada de triángulos → [inicio, largo, inicio, largo...]
func _tramos(l: Array) -> Array:
	var r := []
	for t: int in l:
		if r.size() >= 2 and r[r.size() - 2] + r[r.size() - 1] == t:
			r[r.size() - 1] += 1
		else:
			r.append_array([t, 1])
	return r
