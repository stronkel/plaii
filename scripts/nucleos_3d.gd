class_name Nucleos3D
extends Node
## Núcleos de PS2 (LRPS2), GameCube/Wii (Dolphin) y PSP (PPSSPP), con render OpenGL por hardware.
## No se reparten con Plaii: se descargan del buildbot oficial de libretro a user://nucleos la primera
## vez, junto con los archivos de sistema que necesitan (fuentes de PSP, Sys de Dolphin).
## Si no están o en Ajustes se elige «emulador externo», se usa PCSX2 / Dolphin / PPSSPP instalados.

signal progreso(texto: String)
signal terminado(ok: bool, texto: String)

const BUILDBOT := "https://buildbot.libretro.com"
## sistema → núcleo y archivos de sistema (en assets/system del buildbot).
const NUCLEOS := {
	"n64": {"nucleo": "mupen64plus_next", "nombre": "Nintendo 64 (Mupen64Plus-Next)", "sistema": ""},
	"nds": {"nucleo": "melondsds", "nombre": "Nintendo DS (melonDS DS)", "sistema": ""},
	"3ds": {"nucleo": "citra", "nombre": "Nintendo 3DS (Citra)", "sistema": ""},
	"gc": {"nucleo": "dolphin", "nombre": "GameCube y Wii (Dolphin)", "sistema": "Dolphin.zip"},
	"wii": {"nucleo": "dolphin", "nombre": "GameCube y Wii (Dolphin)", "sistema": "Dolphin.zip"},
	"wiiu": {"nucleo": "cemu", "nombre": "Wii U (Cemu, experimental)", "sistema": ""},
	"saturn": {"nucleo": "mednafen_saturn", "nombre": "Saturn (Beetle Saturn)", "sistema": ""},
	"dc": {"nucleo": "flycast", "nombre": "Dreamcast (Flycast)", "sistema": ""},
	"neogeo": {"nucleo": "fbneo", "nombre": "Neo Geo y arcade (FinalBurn Neo)", "sistema": ""},
	"arcade": {"nucleo": "fbneo", "nombre": "Neo Geo y arcade (FinalBurn Neo)", "sistema": ""},
	"ps2": {"nucleo": "pcsx2", "nombre": "PlayStation 2 (LRPS2)", "sistema": ""},
	"ps3": {"nucleo": "rpcs3", "nombre": "PlayStation 3 (RPCS3, experimental)", "sistema": ""},
	"psp": {"nucleo": "ppsspp", "nombre": "PSP (PPSSPP)", "sistema": "PPSSPP.zip"},
}
## En Android no hay núcleos junto al ejecutable: también se bajan los de los sistemas clásicos.
const CLASICOS := {
	"gb": {"nucleo": "mgba", "nombre": "Game Boy, Color y Advance (mGBA)", "sistema": ""},
	"gbc": {"nucleo": "mgba", "nombre": "Game Boy, Color y Advance (mGBA)", "sistema": ""},
	"gba": {"nucleo": "mgba", "nombre": "Game Boy, Color y Advance (mGBA)", "sistema": ""},
	"nes": {"nucleo": "fceumm", "nombre": "NES (FCEUmm)", "sistema": ""},
	"snes": {"nucleo": "snes9x", "nombre": "Super Nintendo (Snes9x)", "sistema": ""},
	"md": {"nucleo": "genesis_plus_gx", "nombre": "Mega Drive, Master System y Game Gear (Genesis Plus GX)", "sistema": ""},
	"ms": {"nucleo": "genesis_plus_gx", "nombre": "Mega Drive, Master System y Game Gear (Genesis Plus GX)", "sistema": ""},
	"gg": {"nucleo": "genesis_plus_gx", "nombre": "Mega Drive, Master System y Game Gear (Genesis Plus GX)", "sistema": ""},
	"pce": {"nucleo": "mednafen_pce_fast", "nombre": "PC Engine y CD (Beetle PCE Fast)", "sistema": ""},
	"pcecd": {"nucleo": "mednafen_pce_fast", "nombre": "PC Engine y CD (Beetle PCE Fast)", "sistema": ""},
	"ps1": {"nucleo": "pcsx_rearmed", "nombre": "PlayStation (PCSX ReARMed)", "sistema": ""},
}
## Los que se bajan con «Descargar todos» (los experimentales, solo uno a uno: pesan mucho).
const EXPERIMENTALES := ["wiiu", "ps3"]

var ocupado := false


## Usar el emulador instalado en vez del núcleo: para todos (Ajustes) o para un sistema concreto
## (se elige desde el menú de pausa: «Usar siempre el emulador instalado»).
static func modo_externo(sistema_id := "") -> bool:
	if sistema_id != "":
		var propio := str(Config.obtener(["interfaz", "modo_3d_sistema", sistema_id], ""))
		if propio in ["integrado", "externo"]:
			return propio == "externo"
	return str(Config.obtener(["interfaz", "modo_3d"], "integrado")) == "externo"


static func poner_modo(sistema_id: String, modo: String) -> void:
	var m = Config.obtener(["interfaz", "modo_3d_sistema"], {})
	if typeof(m) != TYPE_DICTIONARY:
		m = {}
	if modo == "":
		m.erase(sistema_id)
	else:
		m[sistema_id] = modo
	Config.poner(["interfaz", "modo_3d_sistema"], m)
	Config.guardar()


## Carpetas donde suelen estar las BIOS de PS2 del propio PCSX2 (o de EmuDeck / RetroDECK).
static func carpetas_bios_pcsx2() -> Array:
	var casa := OS.get_environment("USERPROFILE") if OS.get_name() == "Windows" else OS.get_environment("HOME")
	var r := []
	if OS.get_name() == "Windows":
		r = [casa.path_join("Documents/PCSX2/bios"), casa.path_join("OneDrive/Documents/PCSX2/bios"),
			casa.path_join("OneDrive/Documentos/PCSX2/bios"), casa.path_join("Documentos/PCSX2/bios"),
			OS.get_environment("APPDATA").path_join("PCSX2/bios")]
	else:
		r = [casa.path_join(".config/PCSX2/bios"), casa.path_join(".var/app/net.pcsx2.PCSX2/config/PCSX2/bios"),
			casa.path_join("Emulation/bios"), casa.path_join("retrodeck/bios")]
	var emu := Lanzador.emulador("pcsx2")
	if str(emu.get("ejecutable", "")) != "":
		r.append(str(emu.ejecutable).get_base_dir().path_join("bios"))
	return r.filter(func(d): return d != "" and DirAccess.dir_exists_absolute(d))


static func plataforma() -> String:
	return {"Windows": "windows", "Linux": "linux", "Android": "android", "macOS": "macos"}.get(OS.get_name(), "")


## Núcleos descargables en esta plataforma.
static func lista() -> Dictionary:
	if plataforma() == "android":
		var l := CLASICOS.duplicate()
		l.merge(NUCLEOS)
		return l
	if plataforma() == "macos":
		# En Mac no van dentro de la descarga: se bajan los clásicos aquí. Los 3D, de momento, con el
		# emulador de Mac (la extensión aún no crea contextos OpenGL en macOS).
		return CLASICOS.duplicate()
	return NUCLEOS


static func url_nucleo(nucleo: String) -> String:
	if plataforma() == "android":
		return "%s/nightly/android/latest/arm64-v8a/%s_libretro_android.so.zip" % [Config.url_servicio("buildbot", BUILDBOT), nucleo]
	if plataforma() == "macos":
		var arq := "arm64" if Engine.get_architecture_name() == "arm64" else "x86_64"
		return "%s/nightly/apple/osx/%s/latest/%s_libretro.dylib.zip" % [Config.url_servicio("buildbot", BUILDBOT), arq, nucleo]
	var ext := "dll" if OS.get_name() == "Windows" else "so"
	return "%s/nightly/%s/x86_64/latest/%s_libretro.%s.zip" % [Config.url_servicio("buildbot", BUILDBOT), plataforma(), nucleo, ext]


static func url_sistema(zip: String) -> String:
	return "%s/assets/system/%s" % [Config.url_servicio("buildbot", BUILDBOT), zip]


static func instalado(sistema_id: String) -> bool:
	return Integrado.ruta_nucleo(sistema_id) != ""


## Núcleos que faltan (sin repetir Dolphin).
static func pendientes(con_experimentales := false) -> Array:
	var res: Array = []
	for s in lista():
		if s in EXPERIMENTALES and not con_experimentales:
			continue
		var n: String = lista()[s].nucleo
		if not instalado(s) and not res.any(func(x): return lista()[x].nucleo == n):
			res.append(s)
	return res


func descargar_todos() -> bool:
	if ocupado:
		return false
	if plataforma() == "":
		terminado.emit(false, "Los núcleos solo se descargan en Windows, Linux y Android.")
		return false
	ocupado = true
	var fallos: Array = []
	var hechos := 0
	for s in pendientes():
		if await _descargar(s):
			hechos += 1
		else:
			fallos.append(lista()[s].nombre)
	ocupado = false
	var ok := fallos.is_empty()
	terminado.emit(ok, "Núcleos 3D listos." if ok and hechos > 0 else ("Ya estaban todos." if ok else "No se pudo descargar: %s." % ", ".join(fallos)))
	return ok


## Descarga el núcleo de un sistema (botón de la ventana de núcleos).
func descargar(sistema_id: String) -> bool:
	if ocupado:
		return false
	ocupado = true
	var ok := await _descargar(sistema_id)
	ocupado = false
	terminado.emit(ok, ("%s listo." if ok else "No se pudo descargar %s.") % lista()[sistema_id].nombre)
	return ok


func _descargar(sistema_id: String) -> bool:
	var info: Dictionary = lista()[sistema_id]
	var destino := Datos.u("nucleos")
	DirAccess.make_dir_recursive_absolute(destino)
	progreso.emit("Descargando %s…" % info.nombre)
	var zip := await _bajar(url_nucleo(info.nucleo), "Emulador · %s" % info.nombre)
	if zip == "" or not _extraer(zip, destino, true):
		return false
	if info.sistema != "":
		progreso.emit("Descargando los archivos de sistema de %s…" % info.nombre)
		var zs := await _bajar(url_sistema(info.sistema), "Archivos de sistema · %s" % info.nombre)
		if zs != "":
			for s in lista():
				if lista()[s].sistema == info.sistema:
					_extraer(zs, Integrado.dir_bios(s), false)
	return instalado(sistema_id)


func _bajar(url: String, nombre := "") -> String:
	var tmp := Datos.u("descargas")
	DirAccess.make_dir_recursive_absolute(tmp)
	var archivo := tmp.path_join(url.get_file())
	var http := HTTPRequest.new()
	http.download_file = archivo
	http.timeout = 600
	add_child(http)
	if http.request(url, PackedStringArray(["User-Agent: Plaii"])) != OK:
		http.queue_free()
		return ""
	ProgresoDescargas.empezar("nucleo", nombre if nombre != "" else url.get_file(), http)
	var r: Array = await http.request_completed
	ProgresoDescargas.terminar("nucleo")
	http.queue_free()
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
		DirAccess.remove_absolute(archivo)
		return ""
	return archivo


## Extrae un zip. solo_nucleo: solo el .dll/.so (sin carpetas).
func _extraer(zip: String, destino: String, solo_nucleo: bool) -> bool:
	var z := ZIPReader.new()
	if z.open(zip) != OK:
		return false
	var algo := false
	for f in z.get_files():
		if f.ends_with("/"):
			continue
		if solo_nucleo and not (f.ends_with(".dll") or f.ends_with(".so")):
			continue
		var ruta := destino.path_join(f.get_file().replace("_libretro_android.so", "_libretro.so") if solo_nucleo else f)
		DirAccess.make_dir_recursive_absolute(ruta.get_base_dir())
		var fa := FileAccess.open(ruta, FileAccess.WRITE)
		if fa:
			fa.store_buffer(z.read_file(f))
			fa.close()
			algo = true
	z.close()
	DirAccess.remove_absolute(zip)
	return algo


## Antes de arrancar: lo que cada núcleo espera encontrar en su carpeta de sistema.
## Devuelve "" o el texto del problema.
static func preparar(sistema_id: String) -> String:
	if sistema_id == "ps2":
		# LRPS2 busca la BIOS en <sistema>/pcsx2/bios: se copian ahí las que haya en bios/ps2.
		var dir := Integrado.dir_bios("ps2")
		var dentro := dir.path_join("pcsx2/bios")
		DirAccess.make_dir_recursive_absolute(dentro)
		var hay := false
		for f in DirAccess.get_files_at(dir):
			if f.get_extension().to_lower() in ["bin", "rom0", "mec", "nvm"]:
				if not FileAccess.file_exists(dentro.path_join(f)):
					DirAccess.copy_absolute(dir.path_join(f), dentro.path_join(f))
				hay = true
		for f in DirAccess.get_files_at(dentro):
			if f.get_extension().to_lower() == "bin":
				hay = true
		# Si no hay en Plaii, se aprovechan las que ya tenga PCSX2 (sin moverlas: se copian).
		if not hay:
			for otra in carpetas_bios_pcsx2():
				for f in DirAccess.get_files_at(otra):
					if f.get_extension().to_lower() in ["bin", "rom0", "rom1", "rom2", "erom", "mec", "nvm"]:
						DirAccess.copy_absolute(otra.path_join(f), dentro.path_join(f))
						hay = hay or f.get_extension().to_lower() == "bin"
				if hay:
					break
		if not hay:
			# Antes de rendirse, se busca en este equipo (Descargas, PCSX2, RetroArch…).
			for e in Bios.buscar():
				if e.sistema == "ps2" and Bios.instalar(e.ruta, "ps2") == "":
					return preparar(sistema_id)
			return "Falta la BIOS de PS2: Start en el juego → «BIOS» (o Ajustes → Juego) la busca o la eliges con el mando"
	return ""
