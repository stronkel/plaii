class_name ClipJuego
extends Node
## Clip de sonido del juego elegido (repositorio de arte de Plaii), como el banner con sonido de las
## consolas: cuando la selección se queda quieta un momento en Inicio o Juegos, suena una vez.
## Se corta al cambiar de juego, de sección o al jugar.

const ESPERA := 0.9

var app: Node
var _deseado := {}
var _reloj: Timer
var _vuelta := 0


func _init(p_app: Node) -> void:
	app = p_app
	_reloj = Timer.new()
	_reloj.one_shot = true
	_reloj.wait_time = ESPERA
	_reloj.timeout.connect(_sonar)
	add_child(_reloj)


## La App lo llama al cambiar lo seleccionado; sistema «» = nada (calla).
func elegido(sistema_id: String, juego: Dictionary) -> void:
	var nuevo := {} if sistema_id == "" or juego.is_empty() else {"sistema": sistema_id, "juego": juego}
	if str(nuevo.get("juego", {}).get("ruta", "")) == str(_deseado.get("juego", {}).get("ruta", "")) and nuevo.get("sistema") == _deseado.get("sistema"):
		return
	_deseado = nuevo
	_vuelta += 1
	app.sonidos.parar_clip()
	if nuevo.is_empty() or not Sonidos.activado("sonido_juego") or not Sonidos.activado("sonidos"):
		_reloj.stop()
		return
	_reloj.start()


func callar() -> void:
	_deseado = {}
	_vuelta += 1
	_reloj.stop()
	app.sonidos.parar_clip(0.2)


func _sonar() -> void:
	if _deseado.is_empty():
		return
	var mia := _vuelta
	var ruta: String = await app.medios.sonido(_deseado.sistema, _deseado.juego)
	if mia != _vuelta or ruta == "":
		return
	app.sonidos.tocar_clip(ruta)
