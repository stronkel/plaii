## Modificador del esqueleto: proporciones de juguete y cuerpo del Piip, después de la animación.
## - escalas: hueso → float o Vector3 (escala del hueso y lo que cuelga de él).
## - alargar: hueso → factor sobre su distancia al padre (alarga sin engordar ni deformar pies o manos).
## - desplazar: hueso → Vector3 sumado a su posición (subir la cadera cuando las piernas crecen).
class_name PiipProporciones
extends SkeletonModifier3D

var escalas: Dictionary = {}
var alargar: Dictionary = {}
var desplazar: Dictionary = {}


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for nombre: String in escalas:
		var i := sk.find_bone(nombre)
		if i >= 0:
			var e = escalas[nombre]
			sk.set_bone_pose_scale(i, e if e is Vector3 else Vector3.ONE * float(e))
	for nombre: String in alargar:
		var i := sk.find_bone(nombre)
		if i >= 0:
			sk.set_bone_pose_position(i, sk.get_bone_rest(i).origin * float(alargar[nombre]))
	for nombre: String in desplazar:
		var i := sk.find_bone(nombre)
		if i >= 0:
			sk.set_bone_pose_position(i, sk.get_bone_pose_position(i) + desplazar[nombre])
