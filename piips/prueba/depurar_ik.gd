# Prueba: compara dónde se pide la mano y dónde acaba en cada postura.
extends Node3D
func _ready() -> void:
	OS.low_processor_usage_mode = false
	for b in [{"base":"kaykit","cuerpo":"Rogue"},{"base":"quaternius"}]:
		var p := Piip.new()
		add_child(p)
		await p.construir(b)
		print("== ", b.base, " anims: ", Array(p.animador.get_animation_list()).filter(func(n): return n.contains("Idle") or n.contains("Pose") or n.contains("Cele") or n.contains("Cheer")))
		for pose in Piip.POSTURAS:
			await p.poner_postura(pose)
			for i in 3: await get_tree().process_frame
			for lado in ["l","r"]:
				if p._ik[lado].active:
					print(pose, " ", lado, " objetivo ", p._objetivos[lado][0].global_position.snappedf(0.01), " mano ", p._pos("mano_"+lado).snappedf(0.01), " hombro ", p._pos("hombro_"+lado).snappedf(0.01))
		p.queue_free()
	get_tree().quit()
