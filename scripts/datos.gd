class_name Datos
## Dónde guarda Plaii sus datos (perfiles, partidas, ajustes, cachés…).
## Normal: la carpeta de usuario del sistema (%APPDATA%\Plaii, ~/.local/share/Plaii).
## Portable: si junto al programa hay un archivo «portable.txt», todo va a la carpeta «datos» de al
## lado, y la carpeta entera se puede llevar en un pendrive o a otro PC.
## (Los registros de Godot, user://logs, siguen en la carpeta de usuario: eso lo decide el motor.)

const MARCADOR := "portable.txt"

static var _base := ""


## Carpeta del programa (donde están «nucleos», «incluido», portable.txt…): la del ejecutable; en
## Mac, la que contiene Plaii.app (dentro de la app no se puede añadir nada sin romper su firma).
static func dir_programa() -> String:
	var d := OS.get_executable_path().get_base_dir()
	if OS.get_name() == "macOS" and d.ends_with(".app/Contents/MacOS"):
		return d.get_base_dir().get_base_dir().get_base_dir()
	return d


static func portable() -> bool:
	if OS.has_feature("editor") or OS.get_name() == "Android":
		return false
	return FileAccess.file_exists(dir_programa().path_join(MARCADOR))


static func base() -> String:
	if _base == "":
		var b := dir_programa().path_join("datos") if portable() \
			else ProjectSettings.globalize_path("user://")
		b = b.simplify_path()
		DirAccess.make_dir_recursive_absolute(b)
		_base = b
	return _base


## Ruta absoluta dentro de la carpeta de datos («» = la carpeta misma).
static func u(rel := "") -> String:
	return base() if rel == "" else base().path_join(rel)
