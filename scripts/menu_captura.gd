class_name MenuCaptura
extends Control
## Opciones de una captura o vídeo de la Galería (Start o Y, o clic derecho): ver, copiar para
## pegarla en otra app (WhatsApp, Discord…), abrir su carpeta, usarla de fondo o icono del juego
## y borrarla (a la papelera del sistema).

var app: Node
var galeria: Node
var indice := 0
var c: Dictionary
var filas: Array = []
var sel := 0
var _caja: VBoxContainer
var _confirmar := false


func _init(p_app: Node, p_galeria: Node, p_indice: int) -> void:
	app = p_app
	galeria = p_galeria
	indice = p_indice
	c = galeria.capturas[indice]
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 20
	var velo := ColorRect.new()
	velo.color = Tema.velo()
	velo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(velo)
	Tema.clicable(velo, cerrar)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 28, 18, 0, Tema.ACENTO, 22))
	panel.set_anchors_preset(PRESET_CENTER_RIGHT)
	panel.custom_minimum_size = Vector2(470, 0)
	panel.position = Vector2(-500, -240)
	add_child(panel)
	AjusteVentana.aplicar(self, panel)   # nunca se corta por abajo
	_caja = VBoxContainer.new()
	_caja.add_theme_constant_override("separation", 6)
	panel.add_child(_caja)
	var t := Tema.etiqueta(20, Tema.TEXTO, true)
	t.text = str(c.juego)
	_caja.add_child(t)
	var sub := Tema.etiqueta(14, Tema.TEXTO_SUAVE)
	sub.text = "Vídeo" if es_video() else "Captura"
	_caja.add_child(sub)
	_construir()


func es_video() -> bool:
	return str(c.get("video", "")) != ""


func archivo() -> String:
	return str(c.video) if es_video() else str(c.ruta)


func _construir() -> void:
	for f in filas:
		f.panel.queue_free()
	filas.clear()
	_fila("ver", "Ver el vídeo" if es_video() else "Ver a pantalla completa", "play")
	_fila("copiar", "Copiar (para pegar en otra app)", "lista")
	_fila("carpeta", "Mostrar en su carpeta", "disco")
	if not es_video():
		_fila("fondo", "Usar de fondo del juego", "galeria")
		_fila("icono", "Usar de icono del juego", "juegos")
	_fila("borrar", "¿Seguro? A otra vez para borrar" if _confirmar else "Borrar (a la papelera)", "volver")
	sel = clampi(sel, 0, filas.size() - 1)
	_pintar()


func _fila(id: String, texto: String, icono: String) -> void:
	var p := PanelContainer.new()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(h)
	h.add_child(Tema.icono(icono, 22, Tema.ACENTO))
	var l := Tema.etiqueta(17, Tema.TEXTO, true)
	l.text = texto
	l.mouse_filter = MOUSE_FILTER_IGNORE
	h.add_child(l)
	var i := filas.size()
	Tema.clicable(p, func():
		if sel == i:
			_hacer(id)
		else:
			sel = i
			_pintar())
	_caja.add_child(p)
	filas.append({"id": id, "panel": p})


func _pintar() -> void:
	for i in filas.size():
		filas[i].panel.add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE if i == sel else Color(0, 0, 0, 0), 14, 0, 3 if i == sel else 0, Tema.ACENTO, 10))


func _hacer(id: String) -> void:
	if id != "borrar":
		_confirmar = false
	match id:
		"ver":
			cerrar()
			galeria.seleccion = indice
			galeria._abrir()
		"copiar":
			var ok := copiar(archivo(), es_video())
			app.mostrar_estado("Copiada: pégala con Ctrl+V en otra app." if ok else "No se pudo copiar en este sistema.", not ok)
			cerrar()
		"carpeta":
			mostrar_en_carpeta(archivo())
			cerrar()
		"fondo", "icono":
			var j := {"archivo": str(c.carpeta) + ".x", "nombre": str(c.juego), "ruta": str(c.carpeta)}
			if str(c.get("juego_ruta", "")) != "":
				j = {"archivo": str(c.juego_archivo), "nombre": str(c.juego), "ruta": str(c.juego_ruta)}
			var ok: bool = app.medios.usar_archivo(str(c.sistema), j, "hero" if id == "fondo" else "icon", str(c.ruta))
			app.mostrar_estado(("Ahora es el %s de %s." % ["fondo" if id == "fondo" else "icono", c.juego]) if ok else "No se pudo guardar.", not ok)
			cerrar()
		"borrar":
			if not _confirmar:
				_confirmar = true
				_construir()
				return
			galeria.borrar(indice)
			app.mostrar_estado("Enviada a la papelera.")
			cerrar()


## Al portapapeles del sistema: la imagen (o el archivo, si es vídeo), lista para pegar.
static func copiar(ruta: String, como_archivo := false) -> bool:
	var global := ProjectSettings.globalize_path(ruta)
	match OS.get_name():
		"Windows":
			var ps := "Set-Clipboard -LiteralPath '%s'" % global.replace("'", "''") if como_archivo else \
				"Add-Type -AssemblyName System.Windows.Forms,System.Drawing; [System.Windows.Forms.Clipboard]::SetImage([System.Drawing.Image]::FromFile('%s'))" % global.replace("/", "\\").replace("'", "''")
			return OS.create_process("powershell", ["-NoProfile", "-STA", "-WindowStyle", "Hidden", "-Command", ps]) > 0
		"Linux":
			var tipo := "text/uri-list" if como_archivo else "image/png"
			var contenido := ("file://" + global) if como_archivo else ""
			if OS.get_environment("WAYLAND_DISPLAY") != "":
				return OS.create_process("sh", ["-c", ("printf '%s' | wl-copy -t %s" % [contenido, tipo]) if como_archivo else ("wl-copy -t image/png < '%s'" % global)]) > 0
			return OS.create_process("sh", ["-c", ("printf '%s' | xclip -selection clipboard -t %s" % [contenido, tipo]) if como_archivo else ("xclip -selection clipboard -t image/png -i '%s'" % global)]) > 0
	return false


## Abre la carpeta con el archivo marcado (en Windows, el Explorador lo deja seleccionado).
static func mostrar_en_carpeta(ruta: String) -> void:
	var global := ProjectSettings.globalize_path(ruta)
	if OS.get_name() == "Windows":
		OS.create_process("explorer.exe", ["/select,", global.replace("/", "\\")])
	else:
		OS.shell_open(global.get_base_dir())


func cerrar() -> void:
	app.cerrar_modal(self)
	queue_free()


# ---------- Interfaz de ventana para App ----------

func titulo() -> String:
	return "Captura"


func ayuda() -> Array:
	return [["B", "Cerrar"], ["A", "Aceptar"]]


func ocupado() -> bool:
	return false


func mover(d: Vector2i) -> void:
	if d.y != 0:
		sel = wrapi(sel + d.y, 0, filas.size())
		if _confirmar:
			_confirmar = false
			_construir()
		_pintar()


func rueda(paso: int) -> void:
	mover(Vector2i(0, paso))


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("filtro"):
		cerrar()
	elif event.is_action_pressed("ui_accept"):
		_hacer(filas[sel].id)
