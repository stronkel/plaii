#pragma once
// Conexión local con la app de Discord (Rich Presence): «Jugando a … en Plaii» en tu perfil.
// No pasa por internet ni por servidores nuestros: Discord abre una tubería (Windows) o un socket
// Unix (Linux/macOS) llamado discord-ipc-N y la app de escritorio lo publica en tu perfil.
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/string.hpp>
#include <string>

using namespace godot;

class DiscordIPC : public RefCounted {
	GDCLASS(DiscordIPC, RefCounted)

public:
	DiscordIPC() = default;
	~DiscordIPC() override;

	// Conecta y saluda con el ID de la aplicación de Discord. true si Discord respondió.
	bool conectar(const String &id_aplicacion);
	// Pone la actividad (JSON del objeto «activity» de Discord) o la quita con "".
	bool actividad(const String &json_actividad);
	void cerrar();
	bool conectado() const;
	String error() const { return String::utf8(err.c_str()); }

protected:
	static void _bind_methods();

private:
	bool enviar(int op, const std::string &json);
	bool recibir(std::string &json);
	bool escribir(const void *d, size_t n);
	bool leer(void *d, size_t n);
	std::string err;
#ifdef _WIN32
	void *tuberia = nullptr;
#else
	int sock = -1;
#endif
	int nonce = 0;
};
