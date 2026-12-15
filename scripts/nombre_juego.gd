class_name NombreJuego
extends RefCounted
## Reconocer un juego por su nombre aunque el archivo no se llame igual que en las bases de datos:
##  · Número de serie del disco en el nombre (PS1/PS2/PSP, como los prepara OPL: «SLUS_209.46.Kingdom
##    Hearts.iso», «[SLES-50330] Juego», «SCES_123.45 - Juego»): se quita del nombre y se usa para
##    identificar. Si el nombre no lo trae, se lee de la imagen (SYSTEM.CNF en PS1/PS2, UMD_DATA.BIN
##    en PSP), solo unos sectores.
##  · Nombres parecidos: sin tildes, sin región ni corchetes, «:» y « - » da igual, artículos (en, es,
##    fr) fuera, números romanos = arábigos, «&» = «and»; la saga puede faltar en uno de los dos
##    («Zelda: The Minish Cap» = «The Minish Cap»). Las secuelas no se confunden: los números tienen
##    que coincidir.
##  · Otro idioma («La Leyenda de Zelda…»): ver `traducciones()` (Wikidata, sin clave) en Medios.

const UMBRAL := 0.74
const PARADAS := {"the": 1, "a": 1, "an": 1, "of": 1, "and": 1, "el": 1, "la": 1, "los": 1, "las": 1,
	"lo": 1, "de": 1, "del": 1, "y": 1, "le": 1, "les": 1, "du": 1, "des": 1, "et": 1, "l": 1, "d": 1,
	"il": 1, "di": 1, "der": 1, "die": 1, "das": 1, "und": 1}
const ROMANOS := {"ii": "2", "iii": "3", "iv": "4", "v": "5", "vi": "6", "vii": "7", "viii": "8",
	"ix": "9", "x": "10", "xi": "11", "xii": "12", "xiii": "13", "xiv": "14", "xv": "15"}
const TILDES := {"á": "a", "à": "a", "â": "a", "ä": "a", "ã": "a", "å": "a", "é": "e", "è": "e",
	"ê": "e", "ë": "e", "í": "i", "ì": "i", "î": "i", "ï": "i", "ó": "o", "ò": "o", "ô": "o", "ö": "o",
	"õ": "o", "ø": "o", "ú": "u", "ù": "u", "û": "u", "ü": "u", "ñ": "n", "ç": "c", "ý": "y", "ÿ": "y",
	"œ": "oe", "æ": "ae", "ß": "ss"}
# Prefijos de serie de Sony: PS1/PS2 (SLUS, SCES, SLPM…) y PSP (ULUS, UCES, NPJH…).
const RE_SERIE := "(?i)(?<![A-Z0-9])((?:S[CL][EUPAKC][SMDX])|(?:P[ABC][PU][SX])|(?:U[LC][EUJAKS][SMDX])|(?:NP[EUJHAK][GHZ]))[ _.-]?(\\d{3})[ _.]?(\\d{2})(?![0-9])"

static var _re_serie: RegEx
static var _listas := {}   # id → {claves, fichas, inv, exactas}


static func _re() -> RegEx:
	if _re_serie == null:
		_re_serie = RegEx.create_from_string(RE_SERIE)
	return _re_serie


## «SLUS_209.46.Kingdom Hearts» → «SLUS-20946»; "" si no lleva.
static func serie(texto: String) -> String:
	var m := _re().search(texto)
	if m == null:
		return ""
	return "%s-%s%s" % [m.get_string(1).to_upper(), m.get_string(2), m.get_string(3)]


## El nombre sin la serie ni lo que la separa: «SLUS_209.46.Kingdom Hearts» → «Kingdom Hearts».
static func sin_serie(texto: String) -> String:
	var m := _re().search(texto)
	if m == null:
		return texto
	var antes := texto.substr(0, m.get_start())
	var despues := texto.substr(m.get_end())
	var limpio := (antes + " " + despues)
	# Lo que envolvía o separaba la serie: corchetes vacíos, puntos, guiones, barras bajas.
	limpio = limpio.replace("[]", "").replace("()", "").replace("[ ]", "").replace("( )", "")
	limpio = limpio.strip_edges()
	while limpio.length() > 0 and limpio[0] in "._-–: ":
		limpio = limpio.substr(1)
	while limpio.length() > 0 and limpio[-1] in "._-–: ":
		limpio = limpio.left(-1)
	return limpio if limpio != "" else texto


static func sin_tildes(s: String) -> String:
	var r := ""
	for c in s:
		r += TILDES.get(c, c)
	return r


## Palabras comparables: minúsculas sin tildes, sin región/corchetes ni serie, romanos a números,
## sin artículos ni conjunciones.
static func fichas(nombre: String) -> PackedStringArray:
	var s := sin_tildes(sin_serie(nombre).to_lower())
	var limpio := ""
	var nivel := 0
	for ch in s:
		if ch in "([":
			nivel += 1
		elif ch in ")]":
			nivel = maxi(nivel - 1, 0)
		elif nivel == 0:
			limpio += ch
	limpio = limpio.replace("&", " and ").replace("'s ", "s ")
	var res := PackedStringArray()
	var palabra := ""
	for ch in limpio + " ":
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			palabra += ch
		else:
			if palabra != "":
				var p: String = ROMANOS.get(palabra, palabra)
				if not PARADAS.has(p):
					res.append(p)
			palabra = ""
	return res


## Forma compacta para comparar exacto: las fichas pegadas.
static func clave(nombre: String) -> String:
	return "".join(fichas(nombre))


## La parte de después de «:» o « - » (el título propio, sin la saga), o "".
static func subtitulo(nombre: String) -> String:
	var s := sin_serie(nombre)
	var corte := s.find(" (")
	if corte > 0:
		s = s.left(corte)
	for sep in [": ", " - ", " – ", ":"]:
		var i := s.find(sep)
		if i > 0:
			return s.substr(i + sep.length())
	return ""


static func _numeros(f: PackedStringArray) -> Array:
	var r: Array = []
	for p in f:
		if p.is_valid_int():
			r.append(int(p))
	r.sort()
	return r


## Cuánto se parecen dos nombres de juego (0 a 1). Desde UMBRAL se dan por el mismo juego.
static func parecido(a: String, b: String) -> float:
	return _parecido(_ficha(a), _ficha(b))


## Lo que hace falta de un nombre para compararlo: {f: fichas, c: clave, sub: clave del subtítulo, n: números}.
static func _ficha(nombre: String) -> Dictionary:
	var f := fichas(nombre)
	var conj := {}
	for p in f:
		conj[p] = true
	var sub := subtitulo(nombre)
	var principal := ""
	if sub != "":
		# Lo de antes del subtítulo, solo si lleva número («Gran Turismo 4»): sin número sería la
		# saga entera («Final Fantasy») y confundiría juegos distintos.
		var fp := fichas(sin_serie(nombre).left(sin_serie(nombre).find(sub)))
		if fp.size() >= 2 and not _numeros(fp).is_empty():
			principal = "".join(fp)
	return {"f": f, "c": "".join(f), "sub": clave(sub), "n": _numeros(f), "s": conj, "p": principal}


static func _parecido(a: Dictionary, b: Dictionary) -> float:
	if a.f.is_empty() or b.f.is_empty():
		return 0.0
	if a.c == b.c:
		return 1.0
	# «Gran Turismo 4 - The Real Driving Simulator» = «Gran Turismo 4» (el otro sin subtítulo).
	if (a.p != "" and a.p == b.c and b.sub == "") or (b.p != "" and b.p == a.c and a.sub == ""):
		return 0.85
	# Secuelas: «FF 7» ≠ «FF 8», «Tekken Tag» ≠ «Tekken Tag 2».
	if a.n != b.n:
		return 0.0
	# Saga solo en uno de los dos.
	if (a.sub.length() >= 6 and (a.sub == b.c or a.sub == b.sub)) or (b.sub.length() >= 6 and b.sub == a.c):
		return 0.95
	var sa: Dictionary = a.s
	var sb: Dictionary = b.s
	var comunes := 0
	for p in sa:
		if sb.has(p):
			comunes += 1
	var union := sa.size() + sb.size() - comunes
	var jac := float(comunes) / float(union)
	var res := jac
	# Todas las palabras del corto están en el largo (falta un trozo): vale si quedan bastantes.
	if comunes == mini(sa.size(), sb.size()) and comunes >= 3 and jac >= 0.6:
		res = maxf(res, 0.8)
	# Erratas y palabras pegadas («Spiderman» / «Spider Man», «Pokemon» / «Pokémon»).
	var ca: String = a.c
	var cb: String = b.c
	if res < UMBRAL and ca.length() >= 8 and cb.length() >= 8 and absi(ca.length() - cb.length()) <= 3:
		var dice := ca.similarity(cb)
		if dice >= 0.9:
			res = maxf(res, dice * 0.95)
	return res


## El de `lista` que es el mismo juego que `buscado` (o "" si ninguno llega a UMBRAL). Si hay varios
## igual de buenos, la región preferida, luego USA/World y luego el más corto (sin «Beta», «Rev 1»).
## `id` identifica la lista para guardar su índice (se rehace si cambia de tamaño).
static func mejor(lista: PackedStringArray, buscado: String, region := "", id := "") -> String:
	var b := _ficha(buscado)
	if b.f.is_empty() or lista.is_empty():
		return ""
	var ix := _indice(lista, id)
	var candidatos := {}
	for i in ix.exactas.get(b.c, []):
		candidatos[i] = 1.0
	if candidatos.is_empty():
		var vistos := {}
		for k in [b.sub, b.p]:
			if k.length() >= 6:
				for i in ix.exactas.get(k, []):
					vistos[i] = 99
		# Los que comparten más palabras (las raras primero); solo esos se comparan a fondo.
		for p in b.s:
			var lst: Array = ix.inv.get(p, [])
			if lst.size() > 3000:
				continue
			for i in lst:
				vistos[i] = int(vistos.get(i, 0)) + 1
		var orden := vistos.keys()
		if orden.size() > 300:
			orden.sort_custom(func(x, y): return vistos[x] > vistos[y])
			orden = orden.slice(0, 300)
		for i in orden:
			var sc := _parecido(b, ix.fichas[i])
			if sc >= UMBRAL:
				candidatos[i] = sc
	if candidatos.is_empty():
		return ""
	var maximo := 0.0
	for i in candidatos:
		maximo = maxf(maximo, candidatos[i])
	var iguales: Array = []
	for i in candidatos:
		if candidatos[i] >= maximo - 0.001:
			iguales.append(lista[i])
	var pref := region if region != "" else "Europe"
	iguales.sort_custom(func(x, y):
		var px := int(x.contains(pref)) * 2 + int(x.contains("USA") or x.contains("World"))
		var py := int(y.contains(pref)) * 2 + int(y.contains("USA") or y.contains("World"))
		if px != py:
			return px > py
		return x.length() < y.length())
	return iguales[0]


## Prepara el índice de una lista grande en otro hilo (sin trabar la interfaz) antes de `mejor`.
static func preparar(lista: PackedStringArray, id: String) -> void:
	if _listas.has(id) and _listas[id].n == lista.size():
		return
	var res := {}
	var tarea := WorkerThreadPool.add_task(func(): res["ix"] = _construir(lista))
	var arbol := Engine.get_main_loop() as SceneTree
	while not WorkerThreadPool.is_task_completed(tarea):
		await arbol.process_frame
	WorkerThreadPool.wait_for_task_completion(tarea)
	_listas[id] = res.ix   # se guarda en el hilo principal (el diccionario no es seguro entre hilos)


static func _indice(lista: PackedStringArray, id: String) -> Dictionary:
	var k := id if id != "" else str(lista.size()) + "|" + (lista[0] if lista.size() > 0 else "")
	if _listas.has(k) and _listas[k].n == lista.size():
		return _listas[k]
	_listas[k] = _construir(lista)
	return _listas[k]


static func _construir(lista: PackedStringArray) -> Dictionary:
	var ix := {"n": lista.size(), "fichas": [], "inv": {}, "exactas": {}}
	for i in lista.size():
		var f := _ficha(lista[i])
		ix.fichas.append(f)
		for c in [f.c, f.sub, f.p]:
			if c == "" or (c == f.sub and c.length() < 6):
				continue
			if not ix.exactas.has(c):
				ix.exactas[c] = []
			ix.exactas[c].append(i)
		for p in f.s:
			if not ix.inv.has(p):
				ix.inv[p] = []
			ix.inv[p].append(i)
	return ix


static func olvidar_indices() -> void:
	_listas.clear()


# ---------- Serie leída de la imagen del disco ----------

## Serie del juego dentro de la imagen (.iso de PS2/PSP, .bin/.img de PS1 en bruto): "" si no se sabe.
## Lee solo el directorio raíz y un archivo pequeño: vale también por red.
static func serie_de_imagen(ruta: String) -> String:
	var ext := ruta.get_extension().to_lower()
	if ext not in ["iso", "bin", "img"]:
		return ""
	var f := FileAccess.open(ruta, FileAccess.READ)
	if f == null:
		return ""
	# Sectores de 2048 (ISO) o en bruto de 2352 (modo 2: datos a +24; modo 1: a +16).
	for formato in [[2048, 0], [2352, 24], [2352, 16]]:
		var tam: int = formato[0]
		var desp: int = formato[1]
		var pvd := _sector(f, 16, tam, desp)
		if pvd.size() < 2048 or pvd.slice(1, 6).get_string_from_ascii() != "CD001":
			continue
		var raiz := pvd.slice(156, 156 + 34)
		var lba := raiz.decode_u32(2)
		var largo := raiz.decode_u32(10)
		for nombre in ["SYSTEM.CNF", "UMD_DATA.BIN"]:
			var ent := _en_directorio(f, lba, largo, tam, desp, nombre)
			if ent.is_empty():
				continue
			var datos := _sector(f, int(ent.lba), tam, desp).slice(0, mini(int(ent.largo), 2048))
			var texto := datos.get_string_from_ascii()
			var s := serie(texto)
			if s != "":
				return s
		return ""
	return ""


static func _sector(f: FileAccess, n: int, tam: int, desp: int) -> PackedByteArray:
	var pos := int(n) * tam + desp
	if pos + 2048 > f.get_length():
		return PackedByteArray()
	f.seek(pos)
	return f.get_buffer(2048)


static func _en_directorio(f: FileAccess, lba: int, largo: int, tam: int, desp: int, buscado: String) -> Dictionary:
	var sectores := mini(int(ceil(largo / 2048.0)), 16)
	for s in sectores:
		var d := _sector(f, lba + s, tam, desp)
		var i := 0
		while i < d.size():
			var l := d[i]
			if l == 0:
				break
			var nl := d[i + 32]
			var nombre := d.slice(i + 33, i + 33 + nl).get_string_from_ascii().to_upper().get_slice(";", 0)
			if nombre == buscado:
				return {"lba": d.decode_u32(i + 2), "largo": d.decode_u32(i + 10)}
			i += l
	return {}
