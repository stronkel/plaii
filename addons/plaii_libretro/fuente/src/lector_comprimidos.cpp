// Plaii · lector de archivos para rcheevos que abre como si estuvieran descomprimidas las imágenes
// .cso (PSP, bloques deflate) y .gcz (GameCube/Wii de Dolphin, bloques zlib). Así el hash de
// RetroAchievements sale igual que el de la .iso original. El resto de archivos, tal cual.
#include "lector_comprimidos.h"

#include <cstdio>
#include <cstring>
#include <string>
#include <vector>
#include <algorithm>

#ifdef _WIN32
#include <windows.h>
#endif

extern "C" {
#include "miniz.h"
}

namespace {

enum Tipo { NORMAL, CSO, GCZ };

struct Archivo {
	FILE *f = nullptr;
	Tipo tipo = NORMAL;
	uint64_t total = 0;        // tamaño descomprimido
	uint32_t bloque = 0;       // tamaño de bloque descomprimido
	uint32_t alineacion = 0;   // CSO: desplazamiento de los índices
	uint64_t inicio_datos = 0; // GCZ: dónde empiezan los bloques
	uint64_t comprimido = 0;   // GCZ: tamaño de los datos comprimidos
	std::vector<uint64_t> punteros;
	int64_t pos = 0;
	int64_t bloque_cargado = -1;
	std::vector<uint8_t> cache, entrada;
};

FILE *abrir_utf8(const char *ruta) {
#ifdef _WIN32
	int n = MultiByteToWideChar(CP_UTF8, 0, ruta, -1, nullptr, 0);
	std::wstring w(n, L'\0');
	MultiByteToWideChar(CP_UTF8, 0, ruta, -1, &w[0], n);
	return _wfopen(w.c_str(), L"rb");
#else
	return fopen(ruta, "rb");
#endif
}

bool extension(const char *ruta, const char *ext) {
	const char *p = strrchr(ruta, '.');
	if (!p) return false;
	p++;
	while (*p && *ext) {
		if ((*p | 0x20) != (*ext | 0x20)) return false;
		p++;
		ext++;
	}
	return *p == 0 && *ext == 0;
}

int64_t ftell64(FILE *f) {
#ifdef _WIN32
	return _ftelli64(f);
#else
	return ftello(f);
#endif
}

int fseek64(FILE *f, int64_t o, int origen) {
#ifdef _WIN32
	return _fseeki64(f, o, origen);
#else
	return fseeko(f, o, origen);
#endif
}

template <typename T> T lee(const uint8_t *p) {
	T v;
	memcpy(&v, p, sizeof(T));   // los dos formatos van en little-endian, como x86 y ARM
	return v;
}

void *RC_CCONV abrir(const char *ruta) {
	FILE *f = abrir_utf8(ruta);
	if (!f) return nullptr;
	auto *a = new Archivo();
	a->f = f;
	uint8_t cab[32] = {0};
	if (extension(ruta, "cso") && fread(cab, 1, 24, f) == 24 && memcmp(cab, "CISO", 4) == 0) {
		a->tipo = CSO;
		a->total = lee<uint64_t>(cab + 8);
		a->bloque = lee<uint32_t>(cab + 16);
		a->alineacion = cab[21];
		uint32_t cab_tam = lee<uint32_t>(cab + 4);
		if (a->bloque == 0) a->bloque = 2048;
		uint64_t n = (a->total + a->bloque - 1) / a->bloque + 1;
		std::vector<uint32_t> idx(n);
		fseek64(f, cab_tam >= 24 ? cab_tam : 24, SEEK_SET);
		if (fread(idx.data(), 4, n, f) != n) {
			fclose(f);
			delete a;
			return nullptr;
		}
		a->punteros.assign(idx.begin(), idx.end());
	} else if (extension(ruta, "gcz") && (fseek64(f, 0, SEEK_SET), fread(cab, 1, 32, f) == 32) && lee<uint32_t>(cab) == 0xB10BC001u) {
		a->tipo = GCZ;
		a->comprimido = lee<uint64_t>(cab + 8);
		a->total = lee<uint64_t>(cab + 16);
		a->bloque = lee<uint32_t>(cab + 24);
		uint32_t n = lee<uint32_t>(cab + 28);
		a->punteros.resize(n);
		if (fread(a->punteros.data(), 8, n, f) != n) {
			fclose(f);
			delete a;
			return nullptr;
		}
		a->inicio_datos = 32 + (uint64_t)n * 8 + (uint64_t)n * 4;   // punteros + sumas de control
	} else {
		fseek64(f, 0, SEEK_SET);
	}
	if (a->tipo != NORMAL) a->cache.resize(a->bloque);
	return a;
}

bool cargar_bloque(Archivo *a, int64_t i) {
	if (i == a->bloque_cargado) return true;
	if (i < 0 || (size_t)i >= a->punteros.size()) return false;
	uint64_t desde, hasta;
	bool sin_comprimir;
	if (a->tipo == CSO) {
		if ((size_t)i + 1 >= a->punteros.size()) return false;
		desde = (a->punteros[i] & 0x7FFFFFFFu) << a->alineacion;
		hasta = (a->punteros[i + 1] & 0x7FFFFFFFu) << a->alineacion;
		sin_comprimir = (a->punteros[i] & 0x80000000u) != 0;
	} else {
		const uint64_t alto = 0x8000000000000000ull;
		desde = (a->punteros[i] & ~alto);
		hasta = (size_t)i + 1 < a->punteros.size() ? (a->punteros[i + 1] & ~alto) : a->comprimido;
		sin_comprimir = (a->punteros[i] & alto) != 0;
		desde += a->inicio_datos;
		hasta += a->inicio_datos;
	}
	if (hasta < desde || hasta - desde > (uint64_t)a->bloque * 2 + 1024) return false;
	a->entrada.resize((size_t)(hasta - desde));
	fseek64(a->f, (int64_t)desde, SEEK_SET);
	size_t leidos = fread(a->entrada.data(), 1, a->entrada.size(), a->f);
	if (sin_comprimir) {
		memset(a->cache.data(), 0, a->bloque);
		memcpy(a->cache.data(), a->entrada.data(), std::min<size_t>(leidos, a->bloque));
	} else {
		int banderas = a->tipo == GCZ ? TINFL_FLAG_PARSE_ZLIB_HEADER : 0;
		size_t r = tinfl_decompress_mem_to_mem(a->cache.data(), a->bloque, a->entrada.data(), leidos, banderas);
		if (r == TINFL_DECOMPRESS_MEM_TO_MEM_FAILED) return false;
		if (r < a->bloque) memset(a->cache.data() + r, 0, a->bloque - r);
	}
	a->bloque_cargado = i;
	return true;
}

void RC_CCONV buscar(void *h, int64_t o, int origen) {
	auto *a = (Archivo *)h;
	if (a->tipo == NORMAL) {
		fseek64(a->f, o, origen);
		return;
	}
	if (origen == SEEK_SET) a->pos = o;
	else if (origen == SEEK_CUR) a->pos += o;
	else a->pos = (int64_t)a->total + o;
}

int64_t RC_CCONV posicion(void *h) {
	auto *a = (Archivo *)h;
	return a->tipo == NORMAL ? ftell64(a->f) : a->pos;
}

size_t RC_CCONV leer(void *h, void *buffer, size_t pedidos) {
	auto *a = (Archivo *)h;
	if (a->tipo == NORMAL) return fread(buffer, 1, pedidos, a->f);
	size_t hecho = 0;
	uint8_t *dst = (uint8_t *)buffer;
	while (hecho < pedidos && (uint64_t)a->pos < a->total) {
		int64_t b = a->pos / a->bloque;
		if (!cargar_bloque(a, b)) break;
		size_t dentro = (size_t)(a->pos % a->bloque);
		size_t n = std::min<size_t>({pedidos - hecho, (size_t)a->bloque - dentro, (size_t)(a->total - a->pos)});
		memcpy(dst + hecho, a->cache.data() + dentro, n);
		hecho += n;
		a->pos += n;
	}
	return hecho;
}

void RC_CCONV cerrar(void *h) {
	auto *a = (Archivo *)h;
	if (a->f) fclose(a->f);
	delete a;
}

} // namespace

void plaii_lector_archivos(rc_hash_filereader_t *lector) {
	lector->open = abrir;
	lector->seek = buscar;
	lector->tell = posicion;
	lector->read = leer;
	lector->close = cerrar;
}
