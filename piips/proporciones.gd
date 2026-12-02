## Modificador del esqueleto: aplica la escala de cada hueso después de la animación
## (proporciones de juguete sin tocar el modelo).
class_name PiipProporciones
extends SkeletonModifier3D

var escalas: Dictionary = {}   # nombre de hueso → float o Vector3
var _ids: Dictionary = {}


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if _ids.is_empty():
		for nombre: String in escalas:
			var i := sk.find_bone(nombre)
			if i >= 0:
				_ids[i] = escalas[nombre]
	for i: int in _ids:
		var e = _ids[i]
		sk.set_bone_pose_scale(i, e if e is Vector3 else Vector3.ONE * float(e))
