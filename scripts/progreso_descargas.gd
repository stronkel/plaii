class_name ProgresoDescargas
extends RefCounted
## Lo que se está descargando ahora, con su progreso real, para el Centro de descargas:
## nombre, fase, bytes (o archivos) hechos y totales, velocidad y tiempo que queda.
## Quien descarga llama a empezar() con su HTTPRequest (se leen sus bytes) o a contar() si va por
## archivos (p. ej. el arte del repositorio), y a terminar() al acabar.

static var _activas := {}   # id → {nombre, http, hechos, total, unidad, fase, vel, _t, _h, inicio}


static func empezar(id: String, nombre: String, http: HTTPRequest = null, total := 0) -> void:
	_activas[id] = {"nombre": nombre, "http": weakref(http) if http else null, "hechos": 0, "total": total,
		"unidad": "bytes", "fase": "", "vel": 0.0, "_t": Time.get_ticks_msec(), "_h": 0, "inicio": Time.get_ticks_msec()}


## Cambia el HTTPRequest de una descarga ya empezada (p. ej. tras una redirección).
static func usar(id: String, http: HTTPRequest, total := -1) -> void:
	if _activas.has(id):
		_activas[id].http = weakref(http)
		if total >= 0:
			_activas[id].total = total


## Progreso por unidades que no son bytes (archivos, juegos…).
static func contar(id: String, nombre: String, hechos: int, total: int, unidad := "archivos") -> void:
	if not _activas.has(id):
		empezar(id, nombre)
	var a: Dictionary = _activas[id]
	a.nombre = nombre
	a.unidad = unidad
	_actualizar_vel(a, hechos)
	a.total = total


static func fase(id: String, texto: String) -> void:
	if _activas.has(id):
		_activas[id].fase = texto


static func terminar(id: String) -> void:
	_activas.erase(id)


static func hay() -> bool:
	return not _activas.is_empty()


## Estado al día de todas: [{id, nombre, fase, hechos, total, unidad, vel, quedan_s, fraccion}].
static func leer() -> Array:
	var res: Array = []
	for id in _activas:
		var a: Dictionary = _activas[id]
		if a.http != null:
			var h = a.http.get_ref()
			if h and is_instance_valid(h):
				var cuerpo: int = (h as HTTPRequest).get_body_size()
				if cuerpo > 0:
					a.total = cuerpo
				_actualizar_vel(a, (h as HTTPRequest).get_downloaded_bytes())
		var total: int = int(a.total)
		var hechos: int = int(a.hechos)
		var frac := clampf(float(hechos) / total, 0.0, 1.0) if total > 0 else -1.0
		var quedan := -1.0
		if total > 0 and float(a.vel) > 0.01:
			quedan = (total - hechos) / float(a.vel)
		res.append({"id": id, "nombre": a.nombre, "fase": a.fase, "hechos": hechos, "total": total,
			"unidad": a.unidad, "vel": a.vel, "quedan_s": quedan, "fraccion": frac})
	return res


static func _actualizar_vel(a: Dictionary, hechos: int) -> void:
	var ahora := Time.get_ticks_msec()
	var dt := (ahora - int(a._t)) / 1000.0
	if dt >= 0.4:
		var v := (hechos - int(a._h)) / dt
		a.vel = v if float(a.vel) <= 0.0 else lerpf(float(a.vel), v, 0.35)
		a._t = ahora
		a._h = hechos
	a.hechos = hechos


## Tamaño en español: «850 KB», «12,3 MB», «1,2 GB».
static func tam(b: int) -> String:
	var v := float(b)
	for u in ["B", "KB", "MB", "GB"]:
		if v < 1000.0 or u == "GB":
			var t := ("%d" % v) if u in ["B", "KB"] else ("%.1f" % v)
			return "%s %s" % [t.replace(".", ","), u]
		v /= 1024.0
	return ""


## «12,3 de 45,0 MB · 2,1 MB/s · quedan 15 s» (o «96 de 340 archivos»).
static func texto(d: Dictionary) -> String:
	var partes: Array = []
	if d.unidad == "bytes":
		if d.total > 0:
			partes.append("%s de %s" % [tam(d.hechos), tam(d.total)])
		elif d.hechos > 0:
			partes.append(tam(d.hechos))
		if float(d.vel) > 1024:
			partes.append("%s/s" % tam(int(d.vel)))
	else:
		partes.append("%d de %d %s" % [d.hechos, d.total, d.unidad])
	if float(d.quedan_s) >= 0:
		var s := int(d.quedan_s)
		partes.append("quedan %s" % ("%d s" % s if s < 60 else "%d min %02d s" % [s / 60, s % 60]))
	if str(d.fase) != "":
		partes.insert(0, str(d.fase))
	return " · ".join(partes)
