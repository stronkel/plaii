class_name InicioPaginas
extends RefCounted
## Las páginas de Inicio que hace cada perfil (la primera, automática, no se guarda): una rejilla de
## 6 × 3 huecos con tarjetas de varios tamaños. Se guarda en el perfil (viaja con su nube).
## Tarjeta: {tipo, x, y, w, h, ...} con tipo juego {sistema, ruta, nombre}, consola {sistema},
## app {app}, streaming {id}, media, plaza, musica, carpeta {id, nombre, juegos: [{sistema, ruta, nombre}],
## arte: "mosaico" | "juego" (con arte_juego = índice) | "imagen" (con arte_ruta)}.

const COLUMNAS := 6
const FILAS := 3
const MAX_PAGINAS := 8
const TAMANOS := [Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 1), Vector2i(3, 2), Vector2i(1, 3), Vector2i(2, 3)]


static func _archivo() -> String:
	return Perfiles.archivo("inicio.json")


static func cargar() -> Array:
	var d = JSON.parse_string(FileAccess.get_file_as_string(_archivo())) if FileAccess.file_exists(_archivo()) else null
	if typeof(d) != TYPE_ARRAY:
		return []
	return d.filter(func(p): return typeof(p) == TYPE_DICTIONARY)


static func guardar(paginas: Array) -> void:
	var f := FileAccess.open(_archivo(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(paginas, "  "))


## Identidad de una tarjeta (para no anclar dos veces lo mismo).
static func clave(t: Dictionary) -> String:
	match str(t.get("tipo", "")):
		"juego": return "juego|%s|%s" % [t.get("sistema", ""), t.get("ruta", "")]
		"consola": return "consola|%s" % t.get("sistema", "")
		"app": return "app|%s" % str(t.get("app", {}).get("url", t.get("app", {}).get("nombre", "")))
		"streaming": return "streaming|%s" % t.get("id", "")
		"carpeta": return "carpeta|%s" % t.get("id", "")
	return str(t.get("tipo", ""))


static func esta(t: Dictionary) -> bool:
	var k := clave(t)
	for p in cargar():
		for x in p.get("tarjetas", []):
			if clave(x) == k:
				return true
	return false


## ¿Cabe una tarjeta w×h en (x, y) de la página, sin pisar otras (salvo `ignorar`)?
static func cabe(pagina: Dictionary, x: int, y: int, w: int, h: int, ignorar := -1) -> bool:
	if x < 0 or y < 0 or x + w > COLUMNAS or y + h > FILAS:
		return false
	var ts: Array = pagina.get("tarjetas", [])
	for i in ts.size():
		if i == ignorar:
			continue
		var t: Dictionary = ts[i]
		if x < int(t.x) + int(t.w) and int(t.x) < x + w and y < int(t.y) + int(t.h) and int(t.y) < y + h:
			return false
	return true


## Primer hueco libre (de izquierda a derecha, de arriba abajo) o (-1, -1).
static func hueco(pagina: Dictionary, w: int, h: int) -> Vector2i:
	for x in COLUMNAS:
		for y in FILAS:
			if cabe(pagina, x, y, w, h):
				return Vector2i(x, y)
	return Vector2i(-1, -1)


## Ancla algo a Inicio: en la primera página con sitio (o en una nueva). Devuelve el número de
## página (1 = la primera tuya) o 0 si ya estaba o no cabe.
static func anclar(t: Dictionary) -> int:
	if esta(t):
		return 0
	var paginas := cargar()
	var tam := Vector2i(2, 2) if str(t.get("tipo", "")) in ["juego", "carpeta"] else Vector2i(1, 1)
	for i in paginas.size():
		for tm in [tam, Vector2i(1, 1)]:
			var h := hueco(paginas[i], tm.x, tm.y)
			if h.x >= 0:
				_poner(paginas[i], t, h, tm)
				guardar(paginas)
				return i + 1
	if paginas.size() >= MAX_PAGINAS:
		return 0
	var nueva := {"nombre": "Página %d" % (paginas.size() + 2), "tarjetas": []}
	_poner(nueva, t, Vector2i.ZERO, tam)
	paginas.append(nueva)
	guardar(paginas)
	return paginas.size()


static func _poner(pagina: Dictionary, t: Dictionary, pos: Vector2i, tam: Vector2i) -> void:
	var c := t.duplicate(true)
	c.x = pos.x
	c.y = pos.y
	c.w = tam.x
	c.h = tam.y
	if not pagina.has("tarjetas"):
		pagina.tarjetas = []
	pagina.tarjetas.append(c)


# ---------- Carpetas ----------

## Todas las carpetas de todas las páginas: [{pagina, i, tarjeta}].
static func carpetas() -> Array:
	var res: Array = []
	var paginas := cargar()
	for pi in paginas.size():
		var ts: Array = paginas[pi].get("tarjetas", [])
		for i in ts.size():
			if str(ts[i].get("tipo", "")) == "carpeta":
				res.append({"pagina": pi, "i": i, "tarjeta": ts[i]})
	return res


static func juego_de(sistema: String, juego: Dictionary) -> Dictionary:
	return {"sistema": sistema, "ruta": str(juego.get("ruta", "")), "nombre": str(juego.get("nombre", ""))}


static func en_carpeta(t: Dictionary, sistema: String, ruta: String) -> bool:
	for j in t.get("juegos", []):
		if str(j.sistema) == sistema and str(j.ruta) == ruta:
			return true
	return false


## Nueva carpeta con esos juegos, en el primer hueco 2×2 (o 1×1). Devuelve su id o "".
static func nueva_carpeta(nombre: String, juegos: Array) -> String:
	var id := "c%d" % Time.get_unix_time_from_system()
	if anclar({"tipo": "carpeta", "id": id, "nombre": nombre, "juegos": juegos.duplicate(true), "arte": "mosaico"}) == 0:
		return ""
	return id


## Mete un juego en una carpeta (si no estaba). Devuelve false si no existe la carpeta.
static func anadir_a_carpeta(id: String, j: Dictionary) -> bool:
	var paginas := cargar()
	for p in paginas:
		for t in p.get("tarjetas", []):
			if str(t.get("tipo", "")) == "carpeta" and str(t.get("id", "")) == id:
				if not en_carpeta(t, str(j.sistema), str(j.ruta)):
					if not t.has("juegos"):
						t.juegos = []
					t.juegos.append(j)
					guardar(paginas)
				return true
	return false
