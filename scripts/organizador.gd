class_name Organizador
extends RefCounted
## Biblioteca base y bandeja «Soltar aquí».
##
## crear_biblioteca(): monta en una carpeta la estructura de Plaii
##   <raíz>/roms/<sistema>, bios/<sistema>, media, saves y «Soltar aquí».
## ordenar_bandeja(): clasifica lo que haya en la bandeja (por extensión; en los ZIP, por el juego
##   de dentro) y lo MUEVE a roms/<sistema>. Nunca sobrescribe: si el nombre existe, añade « (2)».
##   Lo que no sabe clasificar va a «Soltar aquí/Sin clasificar». No toca archivos que aún se están
##   descargando (.crdownload, .part…) ni los modificados hace menos de unos segundos.
## Las funciones de ordenar están pensadas para un hilo: reciben copias de la configuración.

const BANDEJA := "Soltar aquí"
const SIN_CLASIFICAR := "Sin clasificar"
const TEMPORALES := ["crdownload", "part", "tmp", "download", "partial", "!ut"]
const ESPERA_SEGUNDOS := 5   # un archivo modificado hace menos se considera «aún copiándose»


## Crea (o completa) la estructura. Devuelve { ok, error, rutas: {roms, media, bios, saves, bandeja} }.
static func crear_biblioteca(raiz: String, sistemas: Dictionary) -> Dictionary:
	raiz = raiz.strip_edges().trim_suffix("/")
	if raiz == "":
		return {"ok": false, "error": "Indica primero la carpeta de la biblioteca.", "rutas": {}}
	var rutas := {
		"roms": raiz.path_join("roms"),
		"media": raiz.path_join("media"),
		"bios": raiz.path_join("bios"),
		"saves": raiz.path_join("saves"),
		"capturas": raiz.path_join("capturas"),
		"bandeja": raiz.path_join(BANDEJA),
	}
	var carpetas: Array[String] = [rutas.bandeja.path_join(SIN_CLASIFICAR), rutas.media, rutas.saves, rutas.capturas]
	for id in sistemas:
		carpetas.append(rutas.roms.path_join(sistemas[id].get("carpeta", id)))
		carpetas.append(rutas.bios.path_join(id))
	for c in carpetas:
		var err := DirAccess.make_dir_recursive_absolute(c)
		if err != OK and not DirAccess.dir_exists_absolute(c):
			return {"ok": false, "error": "No se pudo crear %s (%s)." % [c, error_string(err)], "rutas": {}}
	# Marca de biblioteca de Plaii: así otros dispositivos la encuentran solos.
	var marca := raiz.path_join("plaii.json")
	if not FileAccess.file_exists(marca):
		var fm := FileAccess.open(marca, FileAccess.WRITE)
		if fm:
			fm.store_string(JSON.stringify({"plaii": 1, "nombre": "Biblioteca de Plaii", "creada": Time.get_date_string_from_system()}, "\t"))
	var leeme: String = rutas.bandeja.path_join("LEEME.txt")
	if not FileAccess.file_exists(leeme):
		var f := FileAccess.open(leeme, FileAccess.WRITE)
		if f:
			f.store_string("Suelta aquí tus ROMs (o arrástralas a la ventana de Plaii).\n"
				+ "Plaii las mueve solo a roms/<sistema>. Lo que no sepa clasificar\n"
				+ "(por ejemplo los .7z) lo deja en «Sin clasificar» para que lo coloques tú.\n")
	return {"ok": true, "error": "", "rutas": rutas}


## Ordena la bandeja. Devuelve { movidos: {sistema_id: n}, repetidos: n, sin_clasificar: [nombres], errores: [textos] }.
static func ordenar_bandeja(bandeja: String, raiz_roms: String, sistemas: Dictionary,
		espera: int = ESPERA_SEGUNDOS) -> Dictionary:
	var res := {"movidos": {}, "repetidos": 0, "sin_clasificar": [], "errores": []}
	if bandeja == "" or raiz_roms == "" or not DirAccess.dir_exists_absolute(bandeja):
		return res
	var ahora := Time.get_unix_time_from_system()
	for ruta in _archivos(bandeja):
		var nombre: String = ruta.get_file()
		if nombre == "LEEME.txt" or nombre.begins_with("."):
			continue
		if nombre.get_extension().to_lower() in TEMPORALES:
			continue
		if ahora - FileAccess.get_modified_time(ruta) < espera:
			continue   # aún se está copiando o descargando
		# Una BIOS dejada en «Soltar aquí» va a bios/<sistema>.
		var de_bios := Bios.es_bios_de(ruta)
		if de_bios != "":
			if Bios.instalar(ruta, de_bios) == "":
				DirAccess.remove_absolute(ruta)
				res["bios"] = res.get("bios", 0) + 1
			continue
		var id := identificar(ruta, sistemas)
		var destino_dir: String
		if id != "":
			destino_dir = raiz_roms.path_join(sistemas[id].get("carpeta", id))
		else:
			destino_dir = bandeja.path_join(SIN_CLASIFICAR)
		DirAccess.make_dir_recursive_absolute(destino_dir)
		if id != "" and _identico(ruta, destino_dir.path_join(nombre)):
			# Ya estaba en la biblioteca: se quita de la bandeja en vez de guardar una copia «(2)».
			if DirAccess.remove_absolute(ruta) == OK:
				res.repetidos += 1
			continue
		var destino := _nombre_libre(destino_dir, nombre)
		var err := _mover(ruta, destino)
		if err != OK:
			res.errores.append("%s: %s" % [nombre, error_string(err)])
		elif id != "":
			res.movidos[id] = res.movidos.get(id, 0) + 1
		else:
			res.sin_clasificar.append(nombre)
	return res


## Sistema de un archivo: por su extensión o, en los discos, por su contenido.
static func identificar(ruta: String, sistemas: Dictionary) -> String:
	var id := Biblioteca.sistema_de_archivo(ruta, sistemas)
	if id == "" and ruta.get_extension().to_lower() in DetectorDisco.EXTENSIONES:
		id = DetectorDisco.sistema(ruta)
	return id


## Importa juegos de cualquier carpeta (o USB), por desordenada que esté: los reconoce y los copia
## (o mueve) a roms/<sistema>, con sus pistas (.cue + .bin). `progreso` recibe (hechos, total, nombre).
## Devuelve { por_sistema: {id: n}, repetidos, sin_reconocer: [nombres], errores: [textos] }.
static func importar(origen: String, raiz_roms: String, sistemas: Dictionary, mover: bool, progreso: Callable = Callable()) -> Dictionary:
	return importar_lista([origen], raiz_roms, sistemas, mover, progreso)


## Igual, pero con una lista de archivos y carpetas (lo marcado en el explorador del USB).
static func importar_lista(origenes: Array, raiz_roms: String, sistemas: Dictionary, mover: bool, progreso: Callable = Callable()) -> Dictionary:
	var res := {"por_sistema": {}, "repetidos": 0, "sin_reconocer": [], "errores": []}
	var exts := extensiones_juego(sistemas)
	var archivos: Array = []
	for o in origenes:
		if DirAccess.dir_exists_absolute(o):
			_recoger(o, exts, archivos, 0)
		elif FileAccess.file_exists(o):
			archivos.append(o)
	return _importar_archivos(archivos, raiz_roms, sistemas, mover, progreso, res)


## Extensiones que pueden ser un juego (las de todos los sistemas más las de disco).
static func extensiones_juego(sistemas: Dictionary) -> Dictionary:
	var exts := {}
	for id in sistemas:
		if sistemas[id].get("especial", "") != "":
			continue
		for e in sistemas[id].get("extensiones", []):
			exts[e] = true
	for e in DetectorDisco.EXTENSIONES:
		exts[e] = true
	return exts


static func _importar_archivos(archivos: Array, raiz_roms: String, sistemas: Dictionary, mover: bool, progreso: Callable, res: Dictionary) -> Dictionary:
	# Las pistas que nombra un .cue/.gdi/.ccd viajan con él (y no se cuentan aparte).
	var acompanan := {}
	for a in archivos:
		for c in DetectorDisco.companeros(a):
			acompanan[c] = true
	var lista := archivos.filter(func(a): return not acompanan.has(a))
	for i in lista.size():
		var ruta: String = lista[i]
		if progreso.is_valid():
			progreso.call(i, lista.size(), ruta.get_file())
		var id := identificar(ruta, sistemas)
		if id == "":
			res.sin_reconocer.append(ruta.get_file())
			continue
		var destino_dir := raiz_roms.path_join(sistemas[id].get("carpeta", id))
		DirAccess.make_dir_recursive_absolute(destino_dir)
		if _identico(ruta, destino_dir.path_join(ruta.get_file())):
			res.repetidos += 1
			continue
		var partes: Array = [ruta] + DetectorDisco.companeros(ruta)
		var ok := true
		for p in partes:
			var destino := destino_dir.path_join(p.get_file())
			if FileAccess.file_exists(destino):
				continue
			var err := _mover(p, destino) if mover else DirAccess.copy_absolute(p, destino)
			if err != OK:
				res.errores.append("%s: %s" % [p.get_file(), error_string(err)])
				ok = false
		if ok:
			res.por_sistema[id] = res.por_sistema.get(id, 0) + 1
	if progreso.is_valid():
		progreso.call(lista.size(), lista.size(), "")
	return res


static func _recoger(dir: String, exts: Dictionary, res: Array, nivel: int) -> void:
	if nivel > 8:
		return
	for f in DirAccess.get_files_at(dir):
		if exts.has(f.get_extension().to_lower()) and not f.begins_with("."):
			res.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with(".") and not d in ["$RECYCLE.BIN", "System Volume Information"]:
			_recoger(dir.path_join(d), exts, res, nivel + 1)


## Copia a la bandeja los archivos arrastrados a la ventana (no se tocan los originales).
## Devuelve el número de archivos copiados.
static func copiar_a_bandeja(rutas: PackedStringArray, bandeja: String) -> int:
	var n := 0
	for origen in rutas:
		if not FileAccess.file_exists(origen):
			continue   # carpetas: no se copian (se avisa desde la App)
		var destino := _nombre_libre(bandeja, origen.get_file())
		if DirAccess.copy_absolute(origen, destino) == OK:
			n += 1
	return n


## Archivos de la bandeja y de sus subcarpetas (salvo «Sin clasificar»), un nivel.
static func _archivos(bandeja: String) -> Array:
	var lista: Array = []
	for f in DirAccess.get_files_at(bandeja):
		lista.append(bandeja.path_join(f))
	for d in DirAccess.get_directories_at(bandeja):
		if d == SIN_CLASIFICAR:
			continue
		for f in DirAccess.get_files_at(bandeja.path_join(d)):
			lista.append(bandeja.path_join(d).path_join(f))
	return lista


## ¿Mismo contenido? (tamaño y MD5)
static func _identico(a: String, b: String) -> bool:
	if not FileAccess.file_exists(b):
		return false
	var fa := FileAccess.open(a, FileAccess.READ)
	var fb := FileAccess.open(b, FileAccess.READ)
	if fa == null or fb == null or fa.get_length() != fb.get_length():
		return false
	fa.close()
	fb.close()
	return FileAccess.get_md5(a) == FileAccess.get_md5(b)


## «juego.gba» → «juego (2).gba» si ya existe.
static func _nombre_libre(carpeta: String, nombre: String) -> String:
	var ruta := carpeta.path_join(nombre)
	var n := 2
	while FileAccess.file_exists(ruta):
		ruta = carpeta.path_join("%s (%d).%s" % [nombre.get_basename(), n, nombre.get_extension()])
		n += 1
	return ruta


## Mueve; si es entre unidades distintas (renombrar no vale), copia y borra el original.
static func _mover(origen: String, destino: String) -> Error:
	var err := DirAccess.rename_absolute(origen, destino)
	if err == OK:
		return OK
	err = DirAccess.copy_absolute(origen, destino)
	if err != OK:
		return err
	return DirAccess.remove_absolute(origen)
