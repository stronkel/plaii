class_name MenuEncendido
extends Control
## Botón Home (Guía del mando, o la tecla Inicio) fuera del juego: como en una consola.
## Ir a Inicio, reposo de Plaii (pantalla en negro y casi sin consumo; cualquier botón despierta),
## suspender, reiniciar o apagar el equipo, y cerrar Plaii. Apagar y reiniciar piden confirmar.

const OPCIONES := [
	["inicio", "Ir a Inicio", "inicio"],
	["perfil", "Mi perfil (foto, nombre y cuentas)", "usuario"],
	["reposo", "Reposo (pantalla en negro; cualquier botón vuelve)", "luna"],
	["suspender", "Suspender el equipo", "luna"],
	["reiniciar", "Reiniciar el equipo", "volver"],
	["apagar", "Apagar el equipo", "apagar"],
	["cerrar", "Cerrar Plaii", "apagar"],
]

var app: Node
var sel := 0
var _filas: Array = []
var _confirmar := ""          # acción que espera un segundo A
var _nota: Label


static func puede(accion: String) -> bool:
	if accion in ["suspender", "reiniciar", "apagar"]:
		return OS.get_name() in ["Windows", "Linux", "macOS"]
	return true


func _init(p_app: Node) -> void:
	app = p_app
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 30
	var velo := ColorRect.new()
	velo.color = Tema.velo()
	velo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(velo)
	Tema.clicable(velo, cerrar)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 28, 18, 0, Tema.ACENTO, 24))
	panel.set_anchors_preset(PRESET_CENTER)
	panel.custom_minimum_size = Vector2(520, 0)
	panel.position = Vector2(-260, -230)
	add_child(panel)
	AjusteVentana.aplicar(self, panel)   # nunca se corta por abajo
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)
	var t := Tema.etiqueta(22, Tema.TEXTO, true)
	t.text = "Plaii"
	col.add_child(t)
	for o in OPCIONES:
		if not puede(o[0]):
			continue
		var p := PanelContainer.new()
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		h.mouse_filter = MOUSE_FILTER_IGNORE
		p.add_child(h)
		h.add_child(Tema.icono(o[2], 22, Tema.ACENTO))
		var l := Tema.etiqueta(17, Tema.TEXTO, true)
		l.text = o[1]
		l.mouse_filter = MOUSE_FILTER_IGNORE
		h.add_child(l)
		var i := _filas.size()
		var id: String = o[0]
		Tema.clicable(p, func():
			if sel == i:
				_hacer(id)
			else:
				sel = i
				_pintar())
		col.add_child(p)
		_filas.append({"id": id, "panel": p})
	_nota = Tema.etiqueta(15, Tema.ACENTO, true)
	col.add_child(_nota)
	_pintar()


func _pintar() -> void:
	for i in _filas.size():
		_filas[i].panel.add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE if i == sel else Color(0, 0, 0, 0), 14, 0, 3 if i == sel else 0, Tema.ACENTO, 10))
	_nota.text = ("Pulsa A otra vez para %s." % {"apagar": "apagar el equipo", "reiniciar": "reiniciar el equipo"}[_confirmar]) if _confirmar != "" else ""


func _hacer(id: String) -> void:
	if id in ["apagar", "reiniciar"] and _confirmar != id:
		_confirmar = id
		_pintar()
		return
	match id:
		"perfil":
			cerrar()
			app.abrir_perfiles()
		"inicio":
			cerrar()
			app.ir_a(app.INICIO)
		"reposo":
			cerrar()
			var r := Reposo.new(app)
			app.add_child(r)
		"suspender":
			cerrar()
			sistema(app, "suspender")
		"reiniciar", "apagar":
			app.mostrar_estado("Apagando…" if id == "apagar" else "Reiniciando…")
			antes_de_apagar(app)
			sistema(app, id)
		"cerrar":
			antes_de_apagar(app)
			app.get_tree().quit()


## Guarda lo pendiente (configuración y nube) antes de apagar o cerrar.
static func antes_de_apagar(app: Node) -> void:
	Config.guardar()
	if app.has_method("subir_cuenta"):
		app.subir_cuenta()
	if app.has_method("sincronizar_nube"):
		app.sincronizar_nube(false)


static func sistema(app: Node, accion: String) -> void:
	var r := 0
	if OS.get_name() == "Windows":
		match accion:
			"apagar": r = OS.create_process("shutdown", ["/s", "/t", "0"])
			"reiniciar": r = OS.create_process("shutdown", ["/r", "/t", "0"])
			"suspender": r = OS.create_process("rundll32.exe", ["powrprof.dll,SetSuspendState", "0,1,0"])
	elif OS.get_name() == "macOS":
		match accion:
			"suspender": r = OS.create_process("/usr/bin/pmset", ["sleepnow"])
			_:
				var orden := "shut down" if accion == "apagar" else "restart"
				r = OS.create_process("/usr/bin/osascript", ["-e", "tell application \"System Events\" to " + orden])
	else:
		r = OS.create_process("systemctl", [{"apagar": "poweroff", "reiniciar": "reboot", "suspender": "suspend"}[accion]])
	if r <= 0:
		app.mostrar_estado("El sistema no dejó %s el equipo desde Plaii." % {"apagar": "apagar", "reiniciar": "reiniciar", "suspender": "suspender"}[accion], true)


func cerrar() -> void:
	app.cerrar_modal(self)
	queue_free()


# ---------- Interfaz de ventana para App ----------

func titulo() -> String:
	return "Home"


func ayuda() -> Array:
	return [["B", "Cerrar"], ["A", "Aceptar"]]


func ocupado() -> bool:
	return false


func mover(d: Vector2i) -> void:
	if d.y != 0:
		sel = wrapi(sel + d.y, 0, _filas.size())
		_confirmar = ""
		_pintar()


func rueda(paso: int) -> void:
	mover(Vector2i(0, paso))


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		cerrar()
	elif event.is_action_pressed("ui_accept"):
		_hacer(_filas[sel].id)
