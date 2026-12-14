#pragma once
// FLAC para «Música»: Godot no lo lee, así que se decodifica aquí con dr_flac (dominio público / MIT-0).

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/string.hpp>

using namespace godot;

class DecodificadorFlac : public RefCounted {
	GDCLASS(DecodificadorFlac, RefCounted)

protected:
	static void _bind_methods();

public:
	// Lee el archivo entero y lo devuelve como PCM de 16 bits intercalado:
	// {datos: PackedByteArray, frecuencia: int, canales: 1|2, segundos: float} o {} si falla.
	// Más de 2 canales se mezclan a estéreo; por encima de 48 kHz se baja a la mitad (o a un cuarto)
	// para no gastar memoria de más con los discos de alta resolución.
	static Dictionary decodificar(const String &ruta);
};
