class_name ClavesViajeras
## Las claves de servicios (iiDB, SteamGridDB, Steam, RetroAchievements, Discord) viajan con el perfil
## para no escribirlas en cada aparato: se copian a «claves.json» en la carpeta del perfil, que está
## en la biblioteca del NAS (si la hay) y se sincroniza con la nube del perfil (Google Drive, Dropbox
## o carpeta sincronizada), y también en la cuenta de Plaii (bloque «secretos» de CuentaPlaii, por
## decisión de Antonio del 2-12, para que un equipo nuevo solo necesite entrar en la cuenta).
##
## Cada equipo guarda sus claves en su dispositivo.json como siempre. Al sincronizar:
##   - si la del perfil cambió desde la última vez que este equipo la vio, gana la del perfil
##     (se cambió en otro aparato);
##   - si no, y la del equipo es distinta, se escribe la del equipo en el perfil (se cambió aquí).

const VIAJAN := ["iidb", "steamgriddb", "steam", "ra_web", "discord_app"]
const ARCHIVO := "claves.json"


static func _leer_perfil() -> Dictionary:
	var r := Perfiles.archivo(ARCHIVO)
	if not FileAccess.file_exists(r):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(r))
	return d if typeof(d) == TYPE_DICTIONARY else {}


## Devuelve true si ha cambiado alguna clave de este equipo (hay que avisar a la app).
static func sincronizar() -> bool:
	if Perfiles.actual.is_empty():
		return false
	var perfil := _leer_perfil()
	var vistas = Config.obtener(["claves_vistas"], {})
	if typeof(vistas) != TYPE_DICTIONARY:
		vistas = {}
	var id := str(Perfiles.actual.get("id", ""))
	var mias: Dictionary = vistas.get(id, {}) if typeof(vistas.get(id, {})) == TYPE_DICTIONARY else {}
	var cambia_equipo := false
	var cambia_perfil := false
	var cambia_vistas := false
	for k in VIAJAN:
		var en_perfil := str(perfil.get(k, ""))
		var en_equipo := Config.clave(k)
		var huella := en_perfil.sha256_text() if en_perfil != "" else ""
		if en_perfil != "" and huella != str(mias.get(k, "")):
			# Cambiada en otro aparato (o es la primera vez que este equipo la ve).
			if en_equipo != en_perfil:
				Config.poner(["claves", k], en_perfil)
				cambia_equipo = true
			if str(mias.get(k, "")) != huella:
				cambia_vistas = true
			mias[k] = huella
		elif en_equipo != "" and en_equipo != en_perfil:
			perfil[k] = en_equipo
			mias[k] = en_equipo.sha256_text()
			cambia_perfil = true
	if cambia_perfil:
		var f := FileAccess.open(Perfiles.archivo(ARCHIVO), FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(perfil, "  "))
	vistas[id] = mias
	Config.poner(["claves_vistas"], vistas)
	if cambia_equipo or cambia_perfil or cambia_vistas:
		Config.guardar()
	return cambia_equipo
