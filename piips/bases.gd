## Bases de los Piips: de qué paquete sale cada cuerpo y cómo se llaman sus huesos.
## Todo lo demás (posturas, cara, materiales) trabaja con los «papeles» de los huesos,
## así sirve para cualquier esqueleto humanoide.
class_name PiipBases
extends RefCounted

const KAYKIT := {
	"id": "kaykit",
	"modelos": {
		"Rogue": "res://piips/fuentes/kaykit/Rogue.glb",
		"Barbarian": "res://piips/fuentes/kaykit/Barbarian.glb",
		"Mage": "res://piips/fuentes/kaykit/Mage.glb",
		"Knight": "res://piips/fuentes/kaykit/Knight.glb",
	},
	"huesos": {
		"hombro_l": "upperarm.l", "codo_l": "lowerarm.l", "mano_l": "wrist.l",
		"hombro_r": "upperarm.r", "codo_r": "lowerarm.r", "mano_r": "wrist.r",
		"cabeza": "head", "pecho": "chest", "cadera": "hips",
		"pierna_l": "upperleg.l", "pierna_r": "upperleg.r",
	},
	# Animación y segundo que hacen de postura neutra.
	"reposo": ["Idle", 0.0],
	# Escala por hueso (proporciones de juguete). KayKit ya es cabezón: solo manos algo grandes.
	"escala": {"hand.l": 1.15, "hand.r": 1.15},
	"bajar": 0.0,
	# Celdas del atlas (8×4): piel y ojos/cejas pintados.
	# Cara: zona de la cabeza que cubre (x, y, ancho, alto normalizados) y medidas del dibujo.
	"cara": {"zona": Rect2(0.14, 0.0, 0.72, 1.0), "ojos": 0.43, "boca": 0.66, "escala_ojos": 1.65, "separacion": 0.2},
	"celda_piel": Vector2i(0, 0),
	"celda_ojos": Vector2i(2, 0),
	# Piezas de cada modelo: tronco, brazos, piernas, cabeza (sufijo tras «<Modelo>_»).
	"piezas": ["Body", "ArmLeft", "ArmRight", "LegLeft", "LegRight", "Head"],
}

const QUATERNIUS := {
	"id": "quaternius",
	"modelos": {"Maniqui": "res://piips/fuentes/quaternius/UAL1.glb"},
	"huesos": {
		"hombro_l": "upperarm_l", "codo_l": "lowerarm_l", "mano_l": "hand_l",
		"hombro_r": "upperarm_r", "codo_r": "lowerarm_r", "mano_r": "hand_r",
		"cabeza": "Head", "pecho": "spine_03", "cadera": "pelvis",
		"pierna_l": "thigh_l", "pierna_r": "thigh_r",
	},
	"reposo": ["Idle", 0.0],
	# Reproporcionado en Godot, sin tocar el modelo: cabeza ×1,9, manos ×1,35, piernas y brazos cortos.
	"escala": {"Head": 2.5, "hand_l": 1.35, "hand_r": 1.35, "thigh_l": 0.8, "thigh_r": 0.8,
		"upperarm_l": 0.88, "upperarm_r": 0.88, "spine_01": 0.92},
	# Cuánto baja el cuerpo (en fracción del largo de la pierna) por acortar las piernas.
	"bajar": 0.2,
	"cara": {"zona": Rect2(0.16, 0.12, 0.68, 0.72), "ojos": 0.42, "boca": 0.72, "escala_ojos": 1.15, "separacion": 0.2},
	# Colores por zona (el maniquí no trae ropa): se pintan por el hueso que mueve cada vértice.
	"zonas": {
		"piel": ["Head", "neck_01", "hand_l", "hand_r", "index", "middle", "pinky", "ring", "thumb", "lowerarm_l", "lowerarm_r"],
		"camiseta": ["spine_01", "spine_02", "spine_03", "clavicle_l", "clavicle_r", "upperarm_l", "upperarm_r"],
		"pantalon": ["pelvis", "thigh_l", "thigh_r", "calf_l", "calf_r"],
		"zapatos": ["foot_l", "foot_r", "ball_l", "ball_r"],
	},
}


## Piip base de Plaii (modelo de Antonio, con el esqueleto de KayKit puesto por
## herramientas/rigar_base.gd). Ropa y piel pintadas en una textura; sin pelo ni cara.
const PLAII := {
	"id": "plaii",
	"modelos": {"Base": "res://piips/fuentes/plaii/piip_base_rig.scn"},
	"huesos": KAYKIT.huesos,
	"reposo": ["Idle", 0.0],
	"escala": {},
	"bajar": 0.0,
	"cara": {"zona": Rect2(0.2, 0.3, 0.6, 0.62), "ojos": 0.5, "boca": 0.77, "escala_ojos": 1.9, "separacion": 0.19},
}


static func de(id: String) -> Dictionary:
	match id:
		"quaternius": return QUATERNIUS
		"plaii": return PLAII
	return KAYKIT
