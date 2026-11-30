// Plaii · logros de RetroAchievements con rcheevos (rc_client).
// Las peticiones HTTP las hace GDScript: la señal `peticion` las pide y `responder` devuelve la respuesta.
#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>

#include <map>
#include <string>

#include "nucleo_libretro.h"

extern "C" {
#include "rc_client.h"
#include "rc_libretro.h"
}

namespace godot {

class ClienteLogros : public RefCounted {
	GDCLASS(ClienteLogros, RefCounted)

public:
	ClienteLogros();
	~ClienteLogros();

	void poner_servidor(const String &host);
	String agente();
	void iniciar_sesion_clave(const String &usuario, const String &clave);
	void iniciar_sesion_token(const String &usuario, const String &token);
	void cerrar_sesion();
	Dictionary usuario();
	void cargar_juego(Object *nucleo, int consola, const String &ruta);
	void descargar_juego();
	void frame();
	void inactivo();
	void reiniciar();
	void poner_hardcore(bool si);
	bool hardcore();
	Dictionary juego();
	Array logros();
	PackedByteArray progreso();
	bool cargar_progreso(const PackedByteArray &datos);
	void responder(int id, const PackedByteArray &cuerpo, int estado);
	PackedByteArray leer(int direccion, int n);
	void cambiar_disco(const String &ruta);
	String hash_de(int consola, const String &ruta);
	String regiones_info();

	// Llamadas de rcheevos
	static uint32_t cb_leer(uint32_t direccion, uint8_t *buffer, uint32_t n, rc_client_t *c);
	static void cb_servidor(const rc_api_request_t *req, rc_client_server_callback_t cb, void *datos, rc_client_t *c);
	static void cb_evento(const rc_client_event_t *ev, rc_client_t *c);
	static void cb_memoria_nucleo(uint32_t id, rc_libretro_core_memory_info_t *info);
	static void cb_sesion(int resultado, const char *mensaje, rc_client_t *c, void *datos);
	static void cb_juego(int resultado, const char *mensaje, rc_client_t *c, void *datos);
	static void cb_log(const char *mensaje, const rc_client_t *c);

protected:
	static void _bind_methods();

private:
	static ClienteLogros *activo;
	rc_client_t *cliente = nullptr;
	rc_libretro_memory_regions_t regiones{};
	NucleoLibretro *nucleo = nullptr;
	uint32_t consola_id = 0;
	int version_mapa = 0;
	int frames_sin_memoria = 0;
	void preparar_memoria();
	struct Pendiente {
		rc_client_server_callback_t cb;
		void *datos;
	};
	std::map<int, Pendiente> pendientes;
	int siguiente = 1;

	static Dictionary a_diccionario(const rc_client_achievement_t *a);
};

} // namespace godot
