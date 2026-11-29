class_name Discord
extends Node
## «Jugando a … en Plaii» en tu perfil de Discord (Rich Presence). Habla con la app de Discord
## abierta en este mismo equipo por su conexión local (DiscordIPC, en la extensión): sin servidores
## y sin tocar tu cuenta. Necesita el ID de una aplicación de Discord (gratis, en
## discord.com/developers → New Application; el nombre de la aplicación es lo que sale tras
## «Jugando a»). Se apaga por perfil (Ajustes → Perfil y nube → Discord).

var _ipc: Object
var _hilo: Thread
var _pendiente = null            # última actividad pedida (Dictionary o {} para quitarla)
var _ocupado := false
var ultimo_error := ""


static func disponible() -> bool:
	return ClassDB.class_exists("DiscordIPC")


static func configurado() -> bool:
	return disponible() and Config.clave("discord_app") != "" and str(Perfiles.obtener(["discord"], "si")) == "si"


## Al empezar una partida (o a ver algo en Media).
func jugando(sistema_id: String, juego: Dictionary, que := "") -> void:
	if not configurado():
		return
	var sistema: String = Config.sistemas.get(sistema_id, {}).get("nombre", "")
	var act := {"details": str(juego.get("nombre", "")).left(120),
		"timestamps": {"start": int(Time.get_unix_time_from_system())}}
	if que != "":
		act["state"] = que
	elif sistema != "":
		act["state"] = sistema
	_poner(act)


func limpiar() -> void:
	if configurado() or (_ipc and _ipc.conectado()):
		_poner({})


func _poner(act: Dictionary) -> void:
	_pendiente = act
	if not _ocupado:
		_lanzar()


func _lanzar() -> void:
	if _pendiente == null:
		return
	var act: Dictionary = _pendiente
	_pendiente = null
	_ocupado = true
	_hilo = Thread.new()
	_hilo.start(_enviar.bind(act, Config.clave("discord_app")))


## En segundo plano: conectar puede tardar si Discord está ocupado.
func _enviar(act: Dictionary, id: String) -> void:
	if _ipc == null:
		_ipc = ClassDB.instantiate("DiscordIPC")
	var ok := true
	if not _ipc.conectado():
		ok = _ipc.conectar(id)
	if ok:
		ok = _ipc.actividad("" if act.is_empty() else JSON.stringify(act))
		if not ok and not _ipc.conectado():
			# Discord se reinició: un reintento.
			ok = _ipc.conectar(id) and _ipc.actividad("" if act.is_empty() else JSON.stringify(act))
	_terminado.call_deferred("" if ok else str(_ipc.error()))


func _terminado(error: String) -> void:
	if _hilo:
		_hilo.wait_to_finish()
		_hilo = null
	ultimo_error = error
	_ocupado = false
	if _pendiente != null:
		_lanzar()


func _exit_tree() -> void:
	if _hilo:
		_hilo.wait_to_finish()
	if _ipc:
		_ipc.cerrar()
