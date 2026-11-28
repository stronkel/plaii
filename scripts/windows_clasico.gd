class_name WindowsClasico
extends RefCounted
## «Windows clásico»: juegos antiguos de PC (Imperivm, Age of Empires…). Cada juego es un archivo
## roms/windows/<Nombre>.plaii (JSON) con su ejecutable y opciones de compatibilidad:
##   xp        → modo de compatibilidad Windows XP SP3 (y conocer el DPI)
##   colores16 → color reducido a 16 bits
##   r640      → resolución 640×480
##   dgvoodoo  → dgVoodoo2 (si lo tienes en <biblioteca>/herramientas/dgVoodoo2): DirectDraw/Direct3D
##               antiguos a pantalla completa SIN estirar (4:3 con bandas negras en pantallas anchas)
## En Windows se aplican con la capa de compatibilidad del registro (HKCU, solo para ese .exe);
## en Linux / Steam Deck se abre con Wine si está instalado.

const OPCIONES := ["xp", "colores16", "r640", "dgvoodoo"]
const NOMBRES := {"xp": "Modo Windows XP", "colores16": "Colores de 16 bits", "r640": "Resolución 640×480",
	"dgvoodoo": "dgVoodoo2: pantalla completa sin estirar (4:3)"}
const CLAVE_REG := "HKCU\\Software\\Microsoft\\Windows NT\\CurrentVersion\\AppCompatFlags\\Layers"
const DLL_DGVOODOO := ["DDraw.dll", "D3DImm.dll", "D3D8.dll"]


static func carpeta() -> String:
	return Config.ruta_roms("windows")


static func leer(ruta: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(ruta))
	return d if typeof(d) == TYPE_DICTIONARY else {}


static func guardar(ruta: String, datos: Dictionary) -> void:
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(datos, "\t"))


## Crea la ficha del juego a partir de su .exe. Devuelve la ruta del .plaii.
static func anadir(exe: String, nombre: String) -> String:
	var dir := carpeta()
	DirAccess.make_dir_recursive_absolute(dir)
	var ruta := dir.path_join(nombre.validate_filename() + ".plaii")
	guardar(ruta, {"exe": exe, "args": [], "opciones": {"xp": true, "colores16": false, "r640": false, "dgvoodoo": false}})
	return ruta


static func dir_dgvoodoo() -> String:
	var bib := str(Config.obtener(["rutas", "biblioteca"], ""))
	for base in [bib.path_join("herramientas/dgVoodoo2"), ProjectSettings.globalize_path("user://dgVoodoo2")]:
		for sub in ["MS/x86", "x86", ""]:
			if FileAccess.file_exists(base.path_join(sub).path_join("DDraw.dll")):
				return base.path_join(sub)
	return ""


## Devuelve { ok, pid, error, etiqueta } como Lanzador.lanzar.
static func lanzar(juego: Dictionary) -> Dictionary:
	var datos := leer(juego.ruta)
	var exe := str(datos.get("exe", ""))
	if exe == "" or not FileAccess.file_exists(exe):
		return {"ok": false, "pid": -1, "etiqueta": "", "error": "No se encuentra el ejecutable de %s: %s" % [juego.nombre, exe]}
	var op: Dictionary = datos.get("opciones", {})
	var args: Array = datos.get("args", [])
	var dir := exe.get_base_dir()
	if OS.get_name() == "Windows":
		_capa_compatibilidad(exe, op)
		var aviso := _dgvoodoo(dir, op.get("dgvoodoo", false))
		var r := abrir_exe(exe, dir, args, "Windows")
		if r.ok:
			r.error = aviso
		return r
	# Linux / Steam Deck: Wine.
	var wine := ""
	for c in ["/usr/bin/wine", "/usr/local/bin/wine", "/usr/bin/umu-run"]:
		if FileAccess.file_exists(c):
			wine = c
			break
	if wine == "":
		return {"ok": false, "pid": -1, "etiqueta": "", "error": "Para juegos de Windows en Linux hace falta Wine (o añádelo a Steam como juego externo y usa Proton)."}
	var linea := "cd \"%s\" && exec \"%s\" \"%s\" %s" % [dir, wine, exe, " ".join(args)]
	var pid2 := OS.create_process("/bin/sh", ["-c", linea])
	return {"ok": pid2 > 0, "pid": pid2, "error": "" if pid2 > 0 else "No se pudo abrir Wine.", "etiqueta": "Wine"}


## Abre un .exe en su carpeta. En Windows, PowerShell espera a que termine (así se mide el tiempo de juego).
static func abrir_exe(exe: String, dir: String, args: Array, etiqueta: String) -> Dictionary:
	if exe == "" or not FileAccess.file_exists(exe):
		return {"ok": false, "pid": -1, "etiqueta": etiqueta, "error": "No se encuentra el ejecutable: %s" % exe}
	if dir == "":
		dir = exe.get_base_dir()
	var cmd := "Start-Process -FilePath '%s' -WorkingDirectory '%s'%s -Wait" % [exe.replace("'", "''"), dir.replace("'", "''"),
		(" -ArgumentList '%s'" % " ".join(args).replace("'", "''")) if not args.is_empty() else ""]
	var pid := OS.create_process("powershell", ["-NoProfile", "-WindowStyle", "Hidden", "-Command", cmd])
	if pid <= 0:
		return {"ok": false, "pid": -1, "etiqueta": etiqueta, "error": "No se pudo abrir %s." % exe.get_file()}
	return {"ok": true, "pid": pid, "error": "", "etiqueta": etiqueta}


## Capa de compatibilidad de Windows para ese .exe (solo el usuario actual). Sin opciones, se quita.
static func _capa_compatibilidad(exe: String, op: Dictionary) -> void:
	var capas: Array = []
	if op.get("xp", false):
		capas.append("WINXPSP3")
	if op.get("colores16", false):
		capas.append("16BITCOLOR")
	if op.get("r640", false):
		capas.append("640X480")
	var ruta_win := exe.replace("/", "\\")
	if capas.is_empty():
		OS.execute("reg", ["delete", CLAVE_REG, "/v", ruta_win, "/f"])
	else:
		capas.append("HIGHDPIAWARE")
		OS.execute("reg", ["add", CLAVE_REG, "/v", ruta_win, "/t", "REG_SZ", "/d", "~ " + " ".join(capas), "/f"])


## Pone (o quita) dgVoodoo2 en la carpeta del juego. Las DLL que ya hubiera se guardan como .plaii-bak.
static func _dgvoodoo(dir: String, activar: bool) -> String:
	var origen := dir_dgvoodoo()
	if activar and origen == "":
		return "Falta dgVoodoo2: en la ficha del juego → «Compatibilidad» → «Descargar dgVoodoo2»."
	for dll in DLL_DGVOODOO:
		var destino := dir.path_join(dll)
		var marca := destino + ".plaii"
		if activar:
			if FileAccess.file_exists(destino) and not FileAccess.file_exists(marca):
				DirAccess.rename_absolute(destino, destino + ".plaii-bak")
			if FileAccess.file_exists(origen.path_join(dll)):
				DirAccess.copy_absolute(origen.path_join(dll), destino)
				FileAccess.open(marca, FileAccess.WRITE)
		elif FileAccess.file_exists(marca):
			DirAccess.remove_absolute(destino)
			DirAccess.remove_absolute(marca)
			if FileAccess.file_exists(destino + ".plaii-bak"):
				DirAccess.rename_absolute(destino + ".plaii-bak", destino)
	var conf := dir.path_join("dgVoodoo.conf")
	if activar:
		if not FileAccess.file_exists(conf) or FileAccess.file_exists(conf + ".plaii"):
			var f := FileAccess.open(conf, FileAccess.WRITE)
			f.store_string("; Hecho por Plaii: pantalla completa conservando la proporción (4:3 con bandas).\n" +
				"[General]\nOutputAPI = bestavailable\nFullScreenMode = true\nScalingMode = stretched_ar\n\n" +
				"[DirectX]\ndgVoodooWatermark = false\nResolution = unforced\n")
			f.close()
			FileAccess.open(conf + ".plaii", FileAccess.WRITE)
	elif FileAccess.file_exists(conf + ".plaii"):
		DirAccess.remove_absolute(conf)
		DirAccess.remove_absolute(conf + ".plaii")
	return ""
