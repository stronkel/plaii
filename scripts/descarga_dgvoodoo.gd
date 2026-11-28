class_name DescargaDgVoodoo
extends Node
## Baja dgVoodoo2 de los «releases» de su autor en GitHub (dege-diosg/dgVoodoo2): el paquete principal
## (no el de desarrolladores ni el de WinMM) y lo deja en <biblioteca>/herramientas/dgVoodoo2
## (o en la carpeta de datos de Plaii). No se reparte con Plaii: se baja en tu equipo cuando lo pides.

signal terminado(ok: bool, texto: String)

const API := "https://api.github.com/repos/dege-diosg/dgVoodoo2/releases/latest"


static func destino() -> String:
	var bib := str(Config.obtener(["rutas", "biblioteca"], ""))
	if bib != "" and DirAccess.dir_exists_absolute(bib):
		return bib.path_join("herramientas/dgVoodoo2")
	return ProjectSettings.globalize_path("user://dgVoodoo2")


func descargar() -> void:
	var r := await _bajar(Config.url_servicio("dgvoodoo", API), true)
	if r.is_empty():
		terminado.emit(false, "No se pudo consultar GitHub.")
		return
	var datos = JSON.parse_string(r.get_string_from_utf8())
	var url := ""
	var version := ""
	if typeof(datos) == TYPE_DICTIONARY:
		version = str(datos.get("tag_name", ""))
		# El paquete principal se llama dgVoodoo2_X_Y(_Z).zip; los otros llevan _dev, _API o WinMM.
		var re := RegEx.create_from_string("^dgVoodoo2_[0-9_]+\\.zip$")
		for a in datos.get("assets", []):
			if re.search(str(a.get("name", ""))):
				url = str(a.browser_download_url)
				break
	if url == "":
		terminado.emit(false, "No encontré el paquete de dgVoodoo2 en GitHub.")
		return
	var zip := await _bajar(url, false)
	if zip.is_empty():
		terminado.emit(false, "No se pudo descargar dgVoodoo2.")
		return
	var tmp := ProjectSettings.globalize_path("user://dgVoodoo2.zip")
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	f.store_buffer(zip)
	f.close()
	var z := ZIPReader.new()
	if z.open(tmp) != OK:
		terminado.emit(false, "El zip de dgVoodoo2 está dañado.")
		return
	var dir := destino()
	for nombre in z.get_files():
		if nombre.ends_with("/"):
			continue
		var ruta := dir.path_join(nombre)
		DirAccess.make_dir_recursive_absolute(ruta.get_base_dir())
		var fa := FileAccess.open(ruta, FileAccess.WRITE)
		if fa:
			fa.store_buffer(z.read_file(nombre))
	z.close()
	DirAccess.remove_absolute(tmp)
	var ok := WindowsClasico.dir_dgvoodoo() != ""
	terminado.emit(ok, ("dgVoodoo2 %s listo." % version) if ok else "dgVoodoo2 descargado, pero no encuentro sus DLL.")


func _bajar(url: String, json: bool) -> PackedByteArray:
	var http := HTTPRequest.new()
	http.timeout = 120
	add_child(http)
	var cab := PackedStringArray(["User-Agent: Plaii"])
	if json:
		cab.append("Accept: application/vnd.github+json")
	if http.request(url, cab) != OK:
		http.queue_free()
		return PackedByteArray()
	var r: Array = await http.request_completed
	http.queue_free()
	return r[3] if r[0] == HTTPRequest.RESULT_SUCCESS and r[1] == 200 else PackedByteArray()
