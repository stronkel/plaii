class_name VentanaDiagnostico
extends Control
## Ajustes → Diagnóstico: lo que hace falta para saber por qué algo no va (versión, gráficos,
## núcleos, emuladores, BIOS, claves). A guarda un informe (con el final del registro) para enviarlo.

var app: Node
var _texto: RichTextLabel
var _estado: Label


func _init(p_app: Node) -> void:
	app = p_app
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 15
	var velo := ColorRect.new()
	velo.color = Tema.velo()
	velo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(velo)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Tema.caja(Tema.FONDO, 26, 18, 0, Tema.ACENTO, 22))
	panel.set_anchors_preset(PRESET_FULL_RECT)
	panel.offset_left = 70
	panel.offset_right = -70
	panel.offset_top = 70
	panel.offset_bottom = -90
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	_texto = RichTextLabel.new()
	_texto.size_flags_vertical = SIZE_EXPAND_FILL
	_texto.bbcode_enabled = true
	_texto.add_theme_color_override("default_color", Tema.TEXTO)
	_texto.add_theme_font_size_override("normal_font_size", 16)
	_texto.add_theme_font_size_override("bold_font_size", 18)
	_texto.add_theme_font_override("bold_font", Tema.negrita())
	col.add_child(_texto)
	_estado = Tema.etiqueta(15, Tema.TEXTO_SUAVE, true)
	col.add_child(_estado)
	_texto.text = "\n".join(lineas(true))


## Líneas del informe (con [b] si es para pantalla).
func lineas(bb: bool) -> Array:
	var b := func(t: String) -> String: return ("[b]%s[/b]" % t) if bb else "== %s ==" % t
	var res: Array = []
	res.append(b.call("Plaii"))
	res.append("Versión %s · %s %s · %s" % [ProjectSettings.get_setting("application/config/version", "?"), OS.get_name(), OS.get_version(), Engine.get_version_info().string])
	res.append("Procesador: %s (%d hilos) · Memoria: %d MB" % [OS.get_processor_name(), OS.get_processor_count(), int(OS.get_memory_info().get("physical", 0) / 1048576)])
	res.append("Gráfica: %s · %s · %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor(), RenderingServer.get_video_adapter_api_version()])
	res.append("Pantalla: %s · ventana %s" % [DisplayServer.screen_get_size(), DisplayServer.window_get_size()])
	res.append("Emulación integrada: %s · extensión %s" % ["activada" if Integrado.activado() else "desactivada", "cargada" if Integrado.extension_lista() else "NO CARGADA"])
	res.append("")
	res.append(b.call("Carpetas"))
	for clave in ["biblioteca", "roms", "bios", "saves", "media", "musica"]:
		var v := str(Config.obtener(["rutas", clave], ""))
		res.append("%s: %s%s" % [clave, v if v != "" else "(sin poner)", "" if v == "" or DirAccess.dir_exists_absolute(v) else "  ← NO EXISTE"])
	res.append("Núcleos en: " + ", ".join(Integrado.carpetas_nucleos()))
	res.append("")
	res.append(b.call("Sistemas"))
	for id in Config.ids_sistemas():
		var sis: Dictionary = Config.sistemas[id]
		var partes: Array = []
		if str(sis.get("nucleo", "")) != "":
			var ruta := Integrado.ruta_nucleo(id)
			partes.append(("núcleo ✓ " + ruta.get_file()) if ruta != "" else ("núcleo ✗ " + str(sis.nucleo) + (" (descargable)" if Nucleos3D.lista().has(id) else "")))
		var cmd := Lanzador.elegir_comando(id)
		if not cmd.is_empty():
			partes.append("externo: " + str(cmd.etiqueta))
		var falta := Integrado.bios_que_falta(id)
		if falta != "":
			partes.append("falta BIOS " + falta)
		var n := Indice.cargar(id).size()
		res.append("%s (%d juegos): %s" % [sis.nombre, n, " · ".join(partes) if not partes.is_empty() else "sin emulador"])
	res.append("")
	res.append(b.call("Cuentas"))
	for c in ["iidb", "steamgriddb", "steam"]:
		res.append("Clave de %s: %s" % [c, "puesta" if Config.clave(c) != "" else "no"])
	res.append("RetroAchievements: %s" % ("conectado como " + str(app.logros.usuario.get("nombre", "")) if app.logros.conectado else "sin conectar"))
	res.append("Nube del perfil: %s" % app.nube.descripcion())
	var cs := SteamLocal.cuenta_local()
	var eb: Dictionary = app.steam.estado_biblioteca
	res.append("Steam: %s · %s · juegos de su caché de biblioteca: %s · con nombre ya: %d" % [
		("cuenta %s" % cs.get("nombre", "")) if not cs.is_empty() else "no se encuentra Steam en este equipo",
		"con Web API" if Steam.con_api() else "sin clave", str(eb.get("total", "?")) + ((" (leyendo %d)" % eb.leidos) if eb.get("leidos", 0) < eb.get("total", 0) else ""),
		SteamLocal.juegos().filter(func(j): return j.get("instalado", true) == false).size()])
	res.append("Perfil: %s · paquete de música %s · tema %s" % [Perfiles.actual.get("nombre", ""), Sonidos.paquete(), Tema.paleta])
	var d: Dictionary = JuegoIntegrado.ultimo_diagnostico
	if not d.is_empty():
		res.append("")
		res.append("Última partida integrada: %s (%s) con %s" % [d.juego, d.sistema, d.nucleo])
		res.append("  Vídeo: %s" % d.render)
		if str(d.get("logros", "")) != "":
			res.append("  " + str(d.logros))
		if str(d.error) != "":
			res.append("  Error: %s" % d.error)
		res.append("  Lo que dijo el núcleo:")
		for l in (d.registro as Array).slice(maxi(0, d.registro.size() - (12 if bb else 60))):
			res.append("    " + str(l))
	return res


func _guardar() -> void:
	var texto := "\n".join(lineas(false))
	var log := ProjectSettings.globalize_path("user://logs/godot.log")
	if FileAccess.file_exists(log):
		var l := FileAccess.get_file_as_string(log).split("\n")
		texto += "\n\n== Final del registro ==\n" + "\n".join(l.slice(maxi(0, l.size() - 120)))
	var destino := str(Config.obtener(["rutas", "biblioteca"], ""))
	destino = destino if destino != "" and DirAccess.dir_exists_absolute(destino) else ProjectSettings.globalize_path("user://")
	var ruta := destino.path_join("plaii-diagnostico-%s.txt" % Time.get_datetime_string_from_system().replace(":", "-"))
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	if f:
		f.store_string(texto)
		f.close()
		DisplayServer.clipboard_set(texto)
		_estado.text = "Guardado en %s (y copiado al portapapeles)." % ruta
	else:
		_estado.text = "No se pudo guardar el informe."


func titulo() -> String:
	return "Diagnóstico"


func ayuda() -> Array:
	return [["B", "Cerrar"], ["A", "Guardar informe"]]


func ocupado() -> bool:
	return false


func rueda(paso: int) -> void:
	_texto.get_v_scroll_bar().value += paso * 60


func mover(d: Vector2i) -> void:
	_texto.get_v_scroll_bar().value += d.y * 80


func entrada(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		app.cerrar_modal(self)
		queue_free()
	elif event.is_action_pressed("ui_accept"):
		_guardar()
