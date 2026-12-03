# Prueba: dónde queda el pelo respecto a la cabeza (números).
extends Node3D
func _ready() -> void:
	OS.low_processor_usage_mode = false
	var p := Piip.new()
	add_child(p)
	await p.construir({"base": "plaii", "piezas": ["pelo_revuelto"]})
	for i in 3: await get_tree().process_frame
	var sk := p.esqueleto_de(p.modelo)
	var h := sk.find_bone("head")
	print("cabeza reposo global: ", sk.get_bone_global_rest(h))
	print("cabeza pose global:   ", sk.get_bone_global_pose(h))
	var mi: MeshInstance3D = p._piezas.pelo.get_node("Malla")
	print("pelo local: ", mi.transform)
	print("pelo global: ", mi.global_transform)
	print("caja pelo global: ", mi.global_transform * mi.get_aabb())
	print("attachment global: ", p._cabeza_ba.global_transform)
	get_tree().quit()
