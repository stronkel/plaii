## Catálogo de opciones del editor de Piips: lo montado con piips/herramientas/catalogo.gd
## (piips/piezas/catalogo.json) más las piezas sueltas de antes, la cara y las posturas.
## Cada opción: {id, tipo, nombre, piezas (ids de piips/piezas/ que pone), valor (para cabeza, ojos,
## boca y postura)}. La opción «nada» de cada apartado tiene piezas = [] y valor = "".
class_name PiipCatalogo
extends RefCounted

const RUTA := "res://piips/piezas/catalogo.json"
const MINIATURAS := "res://piips/piezas/miniaturas/"

const OJOS := {"brillo": "Brillo", "grandes": "Grandes", "punto": "Punto", "felices": "Felices", "dormidos": "Dormidos", "sorpresa": "Sorpresa"}
const BOCAS := {"sonrisa": "Sonrisa", "abierta": "Abierta", "recta": "Recta", "o": "Sorpresa", "gato": "Gatuna"}
const POSTURAS := {"pie": "De pie", "saludo": "Saludo", "victoria": "Victoria", "pensando": "Pensando",
	"senalar": "Señalar", "jarras": "En jarras", "trofeo": "Con trofeo"}
const PIELES := ["#f6d3b8", "#efc09c", "#e5ab82", "#c98d68", "#b0764f", "#8d5a3b", "#6b4029", "#4a2c1d"]
const NADA := {"cabeza": "Base", "pelo": "Sin pelo", "sombrero": "Nada", "accesorio": "Nada",
	"atuendo": "Ropa interior", "calzado": "Descalzo"}

static var _todas: Array = []


static func todas() -> Array:
	if not _todas.is_empty():
		return _todas
	var r: Array = []
	for tipo: String in NADA:
		r.append({"id": "nada_" + tipo, "tipo": tipo, "nombre": NADA[tipo], "piezas": [], "valor": ""})
	r.append({"id": "pelo_revuelto", "tipo": "pelo", "nombre": "Revuelto", "piezas": ["pelo_revuelto"]})
	r.append({"id": "gorro_lana", "tipo": "sombrero", "nombre": "Gorro de lana", "piezas": ["gorro_lana"]})
	r.append({"id": "peto_vaquero", "tipo": "atuendo", "nombre": "Peto vaquero", "piezas": ["camiseta_amarilla", "peto_vaquero"]})
	r.append({"id": "zapatillas_naranja", "tipo": "calzado", "nombre": "Zapatillas naranjas", "piezas": ["zapatillas_naranja"]})
	if FileAccess.file_exists(RUTA):
		var cat: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RUTA))
		var ids := cat.keys()
		ids.sort()
		for id: String in ids:
			var e: Dictionary = cat[id]
			var item := {"id": id, "tipo": e.tipo, "nombre": e.nombre, "piezas": [id]}
			if e.tipo == "cabeza":
				item.piezas = []
				item.valor = id
			r.append(item)
	for k: String in OJOS:
		r.append({"id": "ojos_" + k, "tipo": "ojos", "nombre": OJOS[k], "valor": k})
	for k: String in BOCAS:
		r.append({"id": "boca_" + k, "tipo": "boca", "nombre": BOCAS[k], "valor": k})
	for k: String in POSTURAS:
		r.append({"id": "postura_" + k, "tipo": "postura", "nombre": POSTURAS[k], "valor": k})
	_todas = r
	return r


static func de(tipo: String) -> Array:
	return todas().filter(func(i): return i.tipo == tipo)


static func por_id(id: String) -> Dictionary:
	for i: Dictionary in todas():
		if i.id == id:
			return i
	return {}


static func miniatura(id: String) -> Texture2D:
	var ruta := MINIATURAS + id + ".webp"
	if ResourceLoader.exists(ruta):
		return load(ruta)
	# Sin importar (recién generada): se carga a mano.
	var abs := ProjectSettings.globalize_path(ruta)
	if FileAccess.file_exists(abs):
		var img := Image.load_from_file(abs)
		if img != null:
			return ImageTexture.create_from_image(img)
	return null
