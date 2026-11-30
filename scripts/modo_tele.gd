class_name ModoTele
extends RefCounted
## Modo tele: Plaii arranca con el equipo, a pantalla completa, y el puntero del ratón se esconde
## mientras se usa el mando. En Windows con la clave «Run» del usuario; en Linux, ~/.config/autostart.

static func activo() -> bool:
	return str(Config.obtener(["interfaz", "modo_tele"], "no")) == "si"


static func ejecutable() -> String:
	return OS.get_executable_path()


## Aplica el ajuste: arranque con el sistema (o lo quita). Devuelve "" o el error.
static func aplicar() -> String:
	if OS.has_feature("editor"):
		return "Desde el editor no se cambia el arranque."
	var si := activo()
	match OS.get_name():
		"Windows":
			var salida := []
			var cod: int
			if si:
				cod = OS.execute("reg", ["add", "HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Run", "/v", "Plaii", "/t", "REG_SZ",
					"/d", "\"%s\"" % ejecutable().replace("/", "\\"), "/f"], salida)
			else:
				cod = OS.execute("reg", ["delete", "HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Run", "/v", "Plaii", "/f"], salida)
			return "" if cod == 0 or not si else "No se pudo cambiar el arranque de Windows."
		"Linux":
			var dir := OS.get_environment("HOME").path_join(".config/autostart")
			var f := dir.path_join("plaii.desktop")
			if si:
				DirAccess.make_dir_recursive_absolute(dir)
				var fa := FileAccess.open(f, FileAccess.WRITE)
				if fa == null:
					return "No se pudo escribir %s." % f
				fa.store_string("[Desktop Entry]\nType=Application\nName=Plaii\nExec=\"%s\"\nX-GNOME-Autostart-enabled=true\n" % ejecutable())
			elif FileAccess.file_exists(f):
				DirAccess.remove_absolute(f)
	return ""
