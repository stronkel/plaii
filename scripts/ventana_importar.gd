class_name VentanaImportar
extends Control
## Ajustes → Biblioteca → «Importar juegos»: eliges una carpeta o un USB, Plaii reconoce los juegos
## (también los discos por su contenido) y los copia o mueve a su sitio. Sin tocar nada a mano.

var app: Node
var origen := ""
var rutas: Array = []        # si hay: solo estos archivos y carpetas (explorador del USB)
var mover_archivos := false
var seleccion := 0
var _hilo: Thread
var _progreso := ""
var _resultado: Dictionary = {}
var _info: Label
var _filas: VBoxContainer


func _init(p_app: Node, p_origen: String, p_rutas: Array = []) -> void:
	app = p_app
	origen = p_origen
	rutas = p_rutas
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 15
	var velo := ColorRect.new()
	velo.color = Tema.velo()
	velo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(velo)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(PRESET_FULL_RECT)
	add_child(centro)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 28, 18, 0, Tema.ACENTO, 26))
	centro.add_child(panel)
	AjusteVentana.aplicar(self, panel)   # nunca se corta por abajo
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 660
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	var t := Tema.etiqueta(24, Tema.TEXTO, true)
	t.text = "Importar juegos"
	col.add_child(t)
	_info = Tema.etiqueta(16, Tema.TEXTO_SUAVE, true)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_info)
	_filas = VBoxContainer.new()
	_filas.add_theme_constant_override("separation", 6)
	col.add_child(_filas)
	_pintar()


func _pintar() -> void:
	for c in _filas.get_children():
		c.queue_free()
	if _hilo or not _resultado.is_empty():
		return
	if not rutas.is_empty():
		_info.text = "%d %s de %s.\nPlaii reconoce cada consola (también las .iso y .cue por su contenido) y los coloca en tu biblioteca. Los que ya tengas no se repiten." % [
			rutas.size(), "elemento elegido" if rutas.size() == 1 else "elementos elegidos", origen]
	else:
		_info.text = "Desde: %s\nPlaii busca juegos en todas sus subcarpetas, reconoce cada consola (también las .iso y .cue por su contenido) y los coloca en tu biblioteca. Los que ya tengas no se repiten." % origen
	for i in 3:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", Tema.caja(Tema.SUPERFICIE, 12, 4 if i == seleccion else 1, 3 if i == seleccion else 0, Tema.ACENTO, 10))
		var l := Tema.etiqueta(18, Tema.TEXTO, true)
		l.text = ["Copiar (el original se queda donde está)", "Mover (deja libre la carpeta de origen)", "Cancelar"][i]
		p.add_child(l)
		Tema.clicable(p, func():
			seleccion = i
			_elegir())
		_filas.add_child(p)
	app.actualizar_ayuda()


func _process(_d: float) -> void:
	if _hilo:
		_info.text = _progreso
		if not _hilo.is_alive():
			_resultado = _hilo.wait_to_finish()
			_hilo = null
			_mostrar_resultado()


func _mostrar_resultado() -> void:
	var r := _resultado
	var lineas: Array = []
	var total := 0
	for id in r.por_sistema:
		lineas.append("%s: %d" % [Config.sistemas[id].nombre, r.por_sistema[id]])
		total += int(r.por_sistema[id])
	var texto := "Listo: %d %s.\n%s" % [total, "juego" if total == 1 else "juegos", " · ".join(lineas)]
	if r.repetidos > 0:
		texto += "\nYa los tenías: %d." % r.repetidos
	if not r.sin_reconocer.is_empty():
		texto += "\nSin reconocer (%d), se quedan donde estaban: %s" % [r.sin_reconocer.size(), ", ".join(r.sin_reconocer.slice(0, 6)) + ("…" if r.sin_reconocer.size() > 6 else "")]
	if not r.errores.is_empty():
		texto += "\nErrores: " + ", ".join(r.errores.slice(0, 3))
	_info.text = texto + "\n\nB para cerrar."
	app.secciones[app.JUEGOS].recargar()
	app.actualizar_ayuda()


func titulo() -> String:
	return "Importar juegos"


func ayuda() -> Array:
	if _hilo:
		return []
	return [["B", "Cerrar"]] if not _resultado.is_empty() else [["B", "Cancelar"], ["A", "Elegir"]]


func ocupado() -> bool:
	return false


func rueda(paso: int) -> void:
	mover(Vector2i(0, paso))


func mover(d: Vector2i) -> void:
	if _hilo or not _resultado.is_empty():
		return
	seleccion = clampi(seleccion + d.y, 0, 2)
	_pintar()


func entrada(event: InputEvent) -> void:
	if _hilo:
		return
	if event.is_action_pressed("ui_cancel"):
		cerrar()
	elif event.is_action_pressed("ui_accept") and _resultado.is_empty():
		_elegir()


func _elegir() -> void:
	if seleccion == 2:
		cerrar()
		return
	mover_archivos = seleccion == 1
	_progreso = "Buscando juegos…"
	_hilo = Thread.new()
	var raiz := Config.raiz_roms()
	var sis := Config.sistemas
	var lista: Array = rutas.duplicate() if not rutas.is_empty() else [origen]
	_hilo.start(func():
		return Organizador.importar_lista(lista, raiz, sis, mover_archivos, func(h, t, n):
			_progreso = "%s %d de %d…\n%s" % ["Moviendo" if mover_archivos else "Copiando", h + 1, t, n]))
	_pintar()


func cerrar() -> void:
	app.cerrar_modal(self)
	queue_free()
