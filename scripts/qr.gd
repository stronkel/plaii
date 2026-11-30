class_name Qr
extends RefCounted
## Generador de códigos QR (modo bytes, corrección M, versiones 1–10: hasta ~210 caracteres).
## Basado en el algoritmo de referencia de Project Nayuki (MIT). `matriz(texto)` da un Array de filas
## de bool (true = oscuro); `textura(texto, px)` una imagen lista para enseñar.

const ECC_POR_BLOQUE := [-1, 10, 16, 26, 18, 24, 16, 18, 22, 22, 26]
const BLOQUES := [-1, 1, 1, 1, 2, 2, 4, 4, 4, 5, 5]

var tam := 0
var _m: Array = []      # módulos [y][x]
var _func: Array = []   # ¿es módulo de función? [y][x]


static func textura(texto: String, px := 8, borde := 4) -> ImageTexture:
	var m := matriz(texto)
	if m.is_empty():
		return null
	var n := m.size()
	var img := Image.create((n + borde * 2) * px, (n + borde * 2) * px, false, Image.FORMAT_RGB8)
	img.fill(Color.WHITE)
	for y in n:
		for x in n:
			if m[y][x]:
				img.fill_rect(Rect2i((x + borde) * px, (y + borde) * px, px, px), Color.BLACK)
	return ImageTexture.create_from_image(img)


static func matriz(texto: String) -> Array:
	var datos := texto.to_utf8_buffer()
	for v in range(1, 11):
		var cap := _codewords_datos(v) * 8
		var bits := 4 + (8 if v < 10 else 16) + datos.size() * 8
		if bits <= cap:
			var q := Qr.new()
			q._construir(v, datos)
			return q._m
	return []


static func _modulos_crudos(v: int) -> int:
	var r := (16 * v + 128) * v + 64
	if v >= 2:
		var na := v / 7 + 2
		r -= (25 * na - 10) * na - 55
		if v >= 7:
			r -= 36
	return r


static func _codewords_datos(v: int) -> int:
	return _modulos_crudos(v) / 8 - ECC_POR_BLOQUE[v] * BLOQUES[v]


func _construir(v: int, datos: PackedByteArray) -> void:
	tam = v * 4 + 17
	for y in tam:
		var f: Array = []
		f.resize(tam)
		f.fill(false)
		_m.append(f.duplicate())
		_func.append(f.duplicate())
	_patrones(v)
	# Bits: modo bytes, longitud, datos, terminador y relleno.
	var bits: Array = []
	_poner_bits(bits, 4, 4)
	_poner_bits(bits, datos.size(), 8 if v < 10 else 16)
	for b in datos:
		_poner_bits(bits, b, 8)
	var cap := _codewords_datos(v) * 8
	_poner_bits(bits, 0, mini(4, cap - bits.size()))
	_poner_bits(bits, 0, (8 - bits.size() % 8) % 8)
	var relleno := 0xEC
	while bits.size() < cap:
		_poner_bits(bits, relleno, 8)
		relleno ^= 0xEC ^ 0x11
	var cw := PackedByteArray()
	cw.resize(bits.size() / 8)
	for i in bits.size():
		cw[i >> 3] |= int(bits[i]) << (7 - (i & 7))
	_dibujar_codewords(_con_ecc(v, cw))
	# Máscara con menos penalización.
	var mejor := 0
	var mejor_p := 1 << 30
	for mascara in 8:
		_aplicar_mascara(mascara)
		_formato(mascara)
		var p := _penalizacion()
		if p < mejor_p:
			mejor_p = p
			mejor = mascara
		_aplicar_mascara(mascara)   # deshace (XOR)
	_aplicar_mascara(mejor)
	_formato(mejor)


static func _poner_bits(bits: Array, valor: int, n: int) -> void:
	for i in range(n - 1, -1, -1):
		bits.append((valor >> i) & 1)


func _poner(x: int, y: int, oscuro: bool) -> void:
	_m[y][x] = oscuro
	_func[y][x] = true


func _patrones(v: int) -> void:
	for i in tam:
		_poner(6, i, i % 2 == 0)
		_poner(i, 6, i % 2 == 0)
	for c in [Vector2i(3, 3), Vector2i(tam - 4, 3), Vector2i(3, tam - 4)]:
		for dy in range(-4, 5):
			for dx in range(-4, 5):
				var x: int = c.x + dx
				var y: int = c.y + dy
				if x >= 0 and x < tam and y >= 0 and y < tam:
					var d := maxi(absi(dx), absi(dy))
					_poner(x, y, d != 2 and d != 4)
	var pos := _alineacion(v)
	var n := pos.size()
	for i in n:
		for j in n:
			if (i == 0 and j == 0) or (i == 0 and j == n - 1) or (i == n - 1 and j == 0):
				continue
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					_poner(pos[i] + dx, pos[j] + dy, maxi(absi(dx), absi(dy)) != 1)
	_formato(0)
	if v >= 7:
		var r := v
		for _i in 12:
			r = (r << 1) ^ ((r >> 11) * 0x1F25)
		var b := (v << 12) | r
		for i in 18:
			var bit := ((b >> i) & 1) != 0
			var a := tam - 11 + i % 3
			var c := i / 3
			_poner(a, c, bit)
			_poner(c, a, bit)


func _alineacion(v: int) -> Array:
	if v == 1:
		return []
	var na := v / 7 + 2
	var paso := (v * 8 + na * 3 + 5) / (na * 4 - 4) * 2
	var res: Array = []
	var p := tam - 7
	while res.size() < na - 1:
		res.insert(0, p)
		p -= paso
	res.insert(0, 6)
	return res


## Bits de formato (corrección M = 0b00).
func _formato(mascara: int) -> void:
	var datos := (0 << 3) | mascara
	var r := datos
	for _i in 10:
		r = (r << 1) ^ ((r >> 9) * 0x537)
	var b := ((datos << 10) | r) ^ 0x5412
	for i in 6:
		_poner(8, i, ((b >> i) & 1) != 0)
	_poner(8, 7, ((b >> 6) & 1) != 0)
	_poner(8, 8, ((b >> 7) & 1) != 0)
	_poner(7, 8, ((b >> 8) & 1) != 0)
	for i in range(9, 15):
		_poner(14 - i, 8, ((b >> i) & 1) != 0)
	for i in 8:
		_poner(tam - 1 - i, 8, ((b >> i) & 1) != 0)
	for i in range(8, 15):
		_poner(8, tam - 15 + i, ((b >> i) & 1) != 0)
	_poner(8, tam - 8, true)


static func _mult(x: int, y: int) -> int:
	var z := 0
	for i in range(7, -1, -1):
		z = (z << 1) ^ ((z >> 7) * 0x11D)
		z ^= ((y >> i) & 1) * x
	return z & 0xFF


static func _divisor(grado: int) -> Array:
	var res: Array = []
	res.resize(grado)
	res.fill(0)
	res[grado - 1] = 1
	var raiz := 1
	for _i in grado:
		for j in grado:
			res[j] = _mult(res[j], raiz)
			if j + 1 < grado:
				res[j] ^= res[j + 1]
		raiz = _mult(raiz, 0x02)
	return res


static func _resto(datos: Array, div: Array) -> Array:
	var res: Array = []
	res.resize(div.size())
	res.fill(0)
	for b in datos:
		var f: int = b ^ int(res.pop_front())
		res.append(0)
		for i in div.size():
			res[i] ^= _mult(div[i], f)
	return res


func _con_ecc(v: int, cw: PackedByteArray) -> Array:
	var nb: int = BLOQUES[v]
	var ecc: int = ECC_POR_BLOQUE[v]
	var crudos := _modulos_crudos(v) / 8
	var cortos := nb - crudos % nb
	var largo_corto := crudos / nb
	var div := _divisor(ecc)
	var bloques: Array = []
	var k := 0
	for i in nb:
		var n := largo_corto - ecc + (0 if i < cortos else 1)
		var dat: Array = Array(cw.slice(k, k + n))
		k += n
		var e := _resto(dat, div)
		if i < cortos:
			dat.append(0)
		bloques.append(dat + e)
	var res: Array = []
	for i in bloques[0].size():
		for j in bloques.size():
			if i != largo_corto - ecc or j >= cortos:
				res.append(bloques[j][i])
	return res


func _dibujar_codewords(datos: Array) -> void:
	var i := 0
	var der := tam - 1
	while der >= 1:
		if der == 6:
			der = 5
		for vert in tam:
			for j in 2:
				var x := der - j
				var arriba := ((der + 1) & 2) == 0
				var y := tam - 1 - vert if arriba else vert
				if not _func[y][x] and i < datos.size() * 8:
					_m[y][x] = ((int(datos[i >> 3]) >> (7 - (i & 7))) & 1) != 0
					i += 1
		der -= 2


func _aplicar_mascara(m: int) -> void:
	for y in tam:
		for x in tam:
			var inv := false
			match m:
				0: inv = (x + y) % 2 == 0
				1: inv = y % 2 == 0
				2: inv = x % 3 == 0
				3: inv = (x + y) % 3 == 0
				4: inv = (x / 3 + y / 2) % 2 == 0
				5: inv = x * y % 2 + x * y % 3 == 0
				6: inv = (x * y % 2 + x * y % 3) % 2 == 0
				7: inv = ((x + y) % 2 + x * y % 3) % 2 == 0
			if inv and not _func[y][x]:
				_m[y][x] = not _m[y][x]


## Penalización simplificada (rachas, bloques 2×2 y equilibrio de oscuros).
func _penalizacion() -> int:
	var p := 0
	var oscuros := 0
	for y in tam:
		var racha_x := 1
		var racha_y := 1
		for x in tam:
			if _m[y][x]:
				oscuros += 1
			if x > 0:
				if _m[y][x] == _m[y][x - 1]:
					racha_x += 1
					if racha_x == 5: p += 3
					elif racha_x > 5: p += 1
				else:
					racha_x = 1
				if _m[x][y] == _m[x - 1][y]:
					racha_y += 1
					if racha_y == 5: p += 3
					elif racha_y > 5: p += 1
				else:
					racha_y = 1
			if x > 0 and y > 0 and _m[y][x] == _m[y][x - 1] and _m[y][x] == _m[y - 1][x] and _m[y][x] == _m[y - 1][x - 1]:
				p += 3
	var total := tam * tam
	var k := int(ceil(absf(oscuros * 20.0 - total * 10.0) / total)) - 1
	return p + maxi(k, 0) * 10
