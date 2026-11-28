class_name PerfilDispositivo
## Qué dispositivo es y cómo le sienta mejor Plaii: si tiene dos pantallas y cuál es cuál, si es
## táctil sin mando (móvil), la distribución de DS/3DS por defecto y el tamaño de la interfaz.
## Lo detectado se puede cambiar siempre en Ajustes; esto solo da los valores por defecto.

## Modelos conocidos (se busca el texto en el modelo que da el sistema, en minúsculas).
## segunda: dónde está físicamente la pantalla que el sistema trata como «segunda».
const CONOCIDOS := [
	{"busca": ["thor"], "nombre": "AYN Thor", "doble": true, "segunda": "abajo", "portatil": true},
	{"busca": ["pocket ds", "pocketds"], "nombre": "AYANEO Pocket DS", "doble": true, "segunda": "arriba", "portatil": true},
	{"busca": ["flip ds", "flipds"], "nombre": "AYANEO Flip DS", "doble": true, "segunda": "abajo", "portatil": true},
	{"busca": ["retroid", "rp6", "rp5"], "nombre": "Retroid Pocket", "doble": false, "segunda": "arriba", "portatil": true},
	{"busca": ["odin"], "nombre": "AYN Odin", "doble": false, "portatil": true},
	{"busca": ["rog ally", "legion go", "claw"], "nombre": "Portátil de PC", "doble": false, "portatil": true},
]

static var _cache := {}


static func actual() -> Dictionary:
	if _cache.is_empty():
		_cache = detectar(_modelo())
	return _cache


static func _modelo() -> String:
	var m := OS.get_model_name()
	if OS.get_name() == "Linux":
		for f in ["/sys/devices/virtual/dmi/id/board_vendor", "/sys/devices/virtual/dmi/id/product_name"]:
			if FileAccess.file_exists(f):
				m += " " + FileAccess.get_file_as_string(f).strip_edges()
	return m.to_lower()


static func detectar(modelo: String) -> Dictionary:
	var res := {"nombre": "", "doble": false, "segunda": "arriba", "portatil": false,
		"movil": OS.has_feature("mobile"), "modelo": modelo}
	if modelo.contains("valve") and (modelo.contains("jupiter") or modelo.contains("galileo")):
		res.merge({"nombre": "Steam Deck", "portatil": true}, true)
		return res
	for c in CONOCIDOS:
		if c.busca.any(func(b): return modelo.contains(b)):
			res.merge(c, true)
			res.erase("busca")
			return res
	if res.movil:
		res.nombre = "Móvil o tableta"
		res.portatil = true
	return res


## Sin mando conectado y con pantalla táctil (móvil): controles en pantalla.
static func tactil_sin_mando() -> bool:
	return DisplayServer.is_touchscreen_available() and Input.get_connected_joypads().is_empty()


## Distribución de DS/3DS por defecto en una pantalla: en pantallas anchas (tele, PC, Deck), la
## grande con la pequeña al lado; en verticales o casi cuadradas, una encima de otra.
static func distribucion_ds(tam: Vector2) -> String:
	return "grande" if tam.x >= tam.y * 1.4 else "apiladas"
