class_name VentanaConectarMando
extends Control
## Conectar un mando nuevo: pasos según el sistema y acceso a sus ajustes de Bluetooth.
## Plaii no empareja por sí mismo (eso lo hace el sistema), pero avisa en cuanto el mando aparece.

var app: Node
var _estado: Label


func _init(p_app: Node) -> void:
	app = p_app
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 20
	var velo := ColorRect.new()
	velo.color = Tema.velo()
	velo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(velo)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 28, 18, 0, Tema.ACENTO, 28))
	panel.set_anchors_preset(PRESET_CENTER)
	panel.custom_minimum_size = Vector2(860, 0)
	panel.position = Vector2(-430, -230)
	add_child(panel)
	AjusteVentana.aplicar(self, panel)   # nunca se corta por abajo
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)
	var t := Tema.etiqueta(24, Tema.TEXTO, true)
	t.text = "Conectar un mando"
	col.add_child(t)
	var pasos := Tema.etiqueta(16, Tema.TEXTO)
	pasos.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pasos.text = "\n".join(_pasos())
	col.add_child(pasos)
	_estado = Tema.etiqueta(16, Tema.ACENTO, true)
	col.add_child(_estado)
	var pie := Tema.etiqueta(15, Tema.TEXTO_SUAVE)
	pie.text = "A: abrir los ajustes de Bluetooth del sistema   ·   B: cerrar"
	col.add_child(pie)
	_pintar_estado()
	Input.joy_connection_changed.connect(_al_conectar)


static func _pasos() -> Array:
	var comun := ["• Por cable (USB): enchúfalo y listo.",
		"• Bluetooth: pon el mando en modo de emparejar —Xbox: botón de emparejar arriba; PlayStation: Share/Create + PS hasta que parpadee; Switch Pro: botón junto al USB; 8BitDo: Start + el modo que indique— y elígelo en los ajustes de Bluetooth."]
	match OS.get_name():
		"Windows":
			comun.append("• Windows: Configuración → Bluetooth y dispositivos → Agregar dispositivo (A lo abre).")
		"Linux":
			comun.append("• Steam Deck en modo Juego: botón Steam → Ajustes → Bluetooth. En el escritorio, A abre los ajustes de Bluetooth.")
		"Android":
			comun.append("• Android: Ajustes → Dispositivos conectados → Vincular dispositivo nuevo.")
	comun.append("• Cuando aparezca, Plaii lo avisa. Para jugar con varios: Mandos → «Cambiar orden / jugadores».")
	return comun


func _pintar_estado() -> void:
	var n := Jugadores.conectados().size()
	_estado.text = "Conectados ahora: %d" % n + ("" if n == 0 else "  (" + ", ".join(Jugadores.conectados().map(func(d): return Jugadores.nombre_mando(d))) + ")")


func _al_conectar(d: int, conectado: bool) -> void:
	_pintar_estado()
	if conectado and is_inside_tree():
		Input.start_joy_vibration(d, 0.5, 0.5, 0.3)


func abrir_bluetooth() -> void:
	match OS.get_name():
		"Windows":
			OS.shell_open("ms-settings:bluetooth")
		"Linux":
			for orden in [["systemsettings", "kcm_bluetooth"], ["gnome-control-center", "bluetooth"], ["blueman-manager"]]:
				if OS.create_process(orden[0], orden.slice(1)) > 0:
					return
			if app:
				app.mostrar_estado("No encontré los ajustes de Bluetooth del escritorio; en modo Juego: botón Steam → Ajustes → Bluetooth.", true)
		_:
			if app:
				app.mostrar_estado("Abre los ajustes de Bluetooth del sistema y vuelve: Plaii avisará al conectar.")


func cerrar() -> void:
	if Input.joy_connection_changed.is_connected(_al_conectar):
		Input.joy_connection_changed.disconnect(_al_conectar)
	if app:
		app.cerrar_modal(self)
	queue_free()


# ---------- Interfaz de ventana para App ----------

func titulo() -> String:
	return "Conectar mando"


func ayuda() -> Array:
	return [["B", "Cerrar"], ["A", "Bluetooth"]]


func ocupado() -> bool:
	return false


func mover(_d: Vector2i) -> void:
	pass


func rueda(_paso: int) -> void:
	pass


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		cerrar()
	elif event.is_action_pressed("ui_accept"):
		abrir_bluetooth()
