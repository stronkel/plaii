# Pone a cada pieza del catálogo su tela (relieve del tejido y cómo brilla) sin volver a montarla
# (reglas en piips/telas.gd; «tela» en catalogo.json para forzarla).
# Uso: godot --headless --path . -s res://piips/herramientas/telas.gd
extends SceneTree


func _init() -> void:
	var lista: Array = JSON.parse_string(FileAccess.get_file_as_string("res://piips/herramientas/catalogo.json"))
	var forzada := {}
	for e: Dictionary in lista:
		if e.has("tela"):
			forzada[e.id] = e.tela
	var cat: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://piips/piezas/catalogo.json"))
	var ids := cat.keys()
	ids.append_array(["peto_vaquero", "camiseta_amarilla", "gorro_lana"])
	var cuenta := {}
	for id: String in ids:
		var ruta := "res://piips/piezas/%s.res" % id
		if not ResourceLoader.exists(ruta):
			continue
		var tipo: String = cat.get(id, {}).get("tipo", "atuendo")
		var tela := PiipTelas.de(id, tipo, forzada.get(id, ""))
		var m: ArrayMesh = load(ruta)
		PiipTelas.aplicar(m, tela)
		ResourceSaver.save(m, ruta)
		cuenta[tela] = cuenta.get(tela, 0) + 1
	print("telas: ", cuenta)
	quit()
