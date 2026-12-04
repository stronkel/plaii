## Telas de las piezas de los Piips: qué tejido lleva cada una y cómo brilla (ver «tela» en vinilo.gdshaderinc).
## La usan herramientas/catalogo.gd al montar y herramientas/telas.gd para cambiarlas sin volver a montar.
class_name PiipTelas
extends RefCounted

const TELAS := {"nada": 0, "algodon": 1, "punto": 2, "vaquero": 3, "peluche": 4, "cuero": 5, "metal": 6, "saten": 7}
## Cómo brilla cada tela: [especular, satinado, borde].
const BRILLO := {
	0: [0.25, 0.1, 0.18], 1: [0.15, 0.06, 0.2], 2: [0.1, 0.03, 0.35], 3: [0.12, 0.05, 0.2],
	4: [0.08, 0.0, 0.55], 5: [0.45, 0.25, 0.2], 6: [0.55, 0.3, 0.25], 7: [0.4, 0.25, 0.25],
}
const REGLAS := {
	"metal": ["caballero", "mecha", "guino_halo", "guino_samus", "guino_megaman", "espartano", "guino_falcon"],
	"cuero": ["motero", "guino_bayonetta", "guino_dante", "guino_resident_leon", "guino_witcher", "piloto"],
	"vaquero": ["vaquero", "granjero", "peto_vaquero"],
	"punto": ["jersey", "atuendo_falda", "vestido_punto", "hoodie", "chandal_rojo", "drift", "uniforme_academia", "lana", "andino"],
	"peluche": ["pijama_dinosaurio", "pijama_gato", "pijama_panda", "pijama_rana", "pijama_tiburon"],
	"saten": ["vestido_gala", "princesa", "kimono", "guino_chun_li"],
}


## Tela de una pieza: la forzada en catalogo.json («tela»), o por las reglas.
static func de(id: String, tipo: String, forzada := "") -> String:
	if forzada != "":
		return forzada
	if tipo in ["pelo", "cabeza", "accesorio", "calzado"]:
		return "nada"
	for tela: String in REGLAS:
		for clave: String in REGLAS[tela]:
			if clave in id:
				return tela
	return "algodon" if tipo == "atuendo" or id == "camiseta_amarilla" else "nada"


static func aplicar(m: ArrayMesh, tela: String) -> void:
	var mat := m.surface_get_material(0) as ShaderMaterial
	if mat == null:
		return
	var n: int = TELAS[tela]
	mat.set_shader_parameter("tela", n)
	mat.set_shader_parameter("especular", BRILLO[n][0])
	mat.set_shader_parameter("satinado", BRILLO[n][1])
	mat.set_shader_parameter("borde", BRILLO[n][2])
	m.set_meta("tela", tela)
