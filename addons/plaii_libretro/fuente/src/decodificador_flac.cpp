// La implementación de dr_flac ya va compilada dentro de libchdr (libchdr_flac.c): solo la cabecera.
#include <dr_libs/dr_flac.h>

#include "decodificador_flac.h"

#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>

#include <cstring>

void DecodificadorFlac::_bind_methods() {
	ClassDB::bind_static_method("DecodificadorFlac", D_METHOD("decodificar", "ruta"), &DecodificadorFlac::decodificar);
}

Dictionary DecodificadorFlac::decodificar(const String &ruta) {
	Dictionary res;
	// FileAccess y no fopen: así valen las rutas con tildes en Windows y las de Android.
	PackedByteArray archivo = FileAccess::get_file_as_bytes(ruta);
	if (archivo.size() < 4) {
		return res;
	}
	unsigned int canales = 0, frecuencia = 0;
	drflac_uint64 tramas = 0;
	drflac_int16 *pcm = drflac_open_memory_and_read_pcm_frames_s16(archivo.ptr(), archivo.size(), &canales, &frecuencia, &tramas, nullptr);
	archivo = PackedByteArray(); // ya no hace falta
	if (pcm == nullptr || tramas == 0 || canales == 0 || frecuencia == 0) {
		if (pcm) {
			drflac_free(pcm, nullptr);
		}
		return res;
	}
	const int salida_canales = canales == 1 ? 1 : 2;
	int paso = 1;
	while (frecuencia / paso > 48000 && paso < 4) {
		paso *= 2;
	}
	const uint64_t n = tramas / paso;
	PackedByteArray datos;
	datos.resize(int64_t(n * salida_canales * 2));
	int16_t *out = reinterpret_cast<int16_t *>(datos.ptrw());
	for (uint64_t t = 0; t < n; t++) {
		for (int c = 0; c < salida_canales; c++) {
			int32_t suma = 0;
			for (int k = 0; k < paso; k++) {
				const drflac_int16 *trama = pcm + (t * paso + k) * canales;
				if (canales <= 2) {
					suma += trama[c];
				} else {
					// 5.1 y demás: izquierda = canales pares, derecha = impares (mezcla sencilla)
					int32_t m = 0;
					int cuantos = 0;
					for (unsigned int ch = c; ch < canales; ch += 2) {
						m += trama[ch];
						cuantos++;
					}
					suma += m / (cuantos > 0 ? cuantos : 1);
				}
			}
			out[t * salida_canales + c] = int16_t(suma / paso);
		}
	}
	drflac_free(pcm, nullptr);
	res["datos"] = datos;
	res["frecuencia"] = int(frecuencia / paso);
	res["canales"] = salida_canales;
	res["segundos"] = double(n) / double(frecuencia / paso);
	return res;
}
