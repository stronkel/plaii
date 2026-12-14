// Plaii · núcleo libretro integrado (prueba de concepto).
// Carga un núcleo libretro (p. ej. mgba_libretro) y lo expone a GDScript:
// imagen como ImageTexture, sonido como frames estéreo y botones del mando.
#pragma once

#include <godot_cpp/classes/image.hpp>
#include <godot_cpp/classes/image_texture.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/string.hpp>
#include <godot_cpp/variant/vector3i.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>

#include <map>

#include <cstdint>
#include <string>
#include <utility>
#include <thread>
#include <mutex>
#include <condition_variable>
#include <functional>
#include <vector>

#include "libretro.h"
#include "contexto_gl.h"

namespace godot {

class NucleoLibretro : public RefCounted {
	GDCLASS(NucleoLibretro, RefCounted)

public:
	NucleoLibretro();
	~NucleoLibretro();

	bool cargar_nucleo(const String &ruta);
	void poner_directorios(const String &sistema, const String &guardado);
	bool cargar_juego(const String &rom, const String &dir_sistema, const String &dir_guardado);
	void ejecutar_frame();
	void descargar();

	Ref<ImageTexture> textura() const { return tex; }
	double fps() const { return av.timing.fps; }
	double frecuencia_audio() const { return av.timing.sample_rate; }
	double proporcion() const;
	PackedVector2Array leer_audio();
	void poner_botones(int mascara) { botones[0] = mascara; }
	// Sticks (-1..1) y gatillos analógicos (0..1) para PS2, GameCube, Wii y PSP.
	void poner_ejes(double lx, double ly, double rx, double ry, double l2, double r2) { poner_ejes_jugador(0, lx, ly, rx, ry, l2, r2); }
	// Multijugador local: un puerto por jugador (0 = jugador 1).
	void poner_botones_jugador(int jugador, int mascara) { if (jugador >= 0 && jugador < MAX_JUGADORES) botones[jugador] = mascara; }
	void poner_ejes_jugador(int jugador, double lx, double ly, double rx, double ry, double l2, double r2);
	static constexpr int MAX_JUGADORES = 8;
	bool render_hw() const { return hw_activo; }
	// Pantalla táctil (DS, 3DS): x, y de -1 a 1 sobre la imagen del juego.
	void poner_puntero(double x, double y, bool pulsado);
	String info_render() const;
	void poner_tamano_salida(int ancho, int alto) { salida_max_w = ancho > 0 ? ancho : 0; salida_max_h = alto > 0 ? alto : 0; }
	// Diagnóstico: últimos mensajes del núcleo (también los informativos) y contadores de vídeo.
	PackedStringArray registro() const;
	bool guardar_sram();
	String nombre_nucleo() const { return String::utf8(info.library_name ? info.library_name : ""); }
	String error() const { return err; }
	// Para los logros (ClienteLogros): mapa de memoria del núcleo y bloques de memoria.
	const retro_memory_map *mapa_memoria() const { return mapa.num_descriptors ? &mapa : nullptr; }
	void *memoria(unsigned id, size_t *tam) const;
	String mapa_info() const;
	int version_mapa() const { return mapa_version; }

	// Discos (juegos de varios CD: .m3u)
	int discos() const;
	int disco_actual() const;
	bool cambiar_disco(int indice);
	String ruta_disco(int indice) const;
	String nombre_disco(int indice) const;

	// Opciones del núcleo (resolución interna, etc.)
	Array opciones() const;
	void poner_opcion(const String &clave, const String &valor);
	void poner_opciones_iniciales(const Dictionary &valores);
	void reiniciar();
	PackedByteArray guardar_estado();
	bool cargar_estado(const PackedByteArray &datos);
	Ref<Image> imagen();
	Ref<Image> imagen_reducida(int ancho, int alto);
	Dictionary tiempos() const;
	// Hilo propio (núcleos 3D): pedir_frames no espera; esperar recoge la tanda (imagen y valla).
	void arrancar_hilo();
	void pedir_frames(int n);
	void esperar();
	bool con_hilo() const { return hilo_activo; }   // ms por frame: núcleo, cambio de contexto y total (media)
	// Textura de OpenGL compartida con Godot del último frame: (id, ancho, alto) o (0, 0, 0).
	Vector3i textura_gl() const { return gl.compartido() && tex_gl ? Vector3i(tex_gl, tex_gl_w, tex_gl_h) : Vector3i(); }

	// Llamadas de libretro (estáticas: libretro no pasa contexto).
	static bool cb_entorno(unsigned cmd, void *data);
	static void cb_video(const void *data, unsigned w, unsigned h, size_t pitch);
	static void cb_audio(int16_t l, int16_t r);
	static size_t cb_audio_lote(const int16_t *data, size_t frames);
	static void cb_sondeo() {}
	static int16_t cb_estado(unsigned port, unsigned device, unsigned index, unsigned id);
	static void cb_log(enum retro_log_level level, const char *fmt, ...);
	static uintptr_t cb_fbo_actual();
	static retro_proc_address_t cb_funcion_gl(const char *sym);

protected:
	static void _bind_methods();

private:
	static NucleoLibretro *activo;

public:
	static NucleoLibretro *en_marcha() { return activo; }

private:

	void *lib = nullptr;
	bool juego_cargado = false;
	String err;
	std::string dir_sistema, dir_guardado, ruta_sram;
	std::vector<uint8_t> datos_rom;
	std::string ruta_rom;
	retro_pixel_format formato = RETRO_PIXEL_FORMAT_0RGB1555;
	retro_system_info info{};
	retro_system_av_info av{};
	PackedByteArray pixeles;
	std::vector<retro_memory_descriptor> descriptores;
	retro_memory_map mapa{};
	retro_disk_control_ext_callback disco{};
	bool hay_disco = false;
	struct Opcion {
		std::string descripcion, info, por_defecto, actual, categoria;
		std::vector<std::pair<std::string, std::string>> valores;   // valor, etiqueta
	};
	std::map<std::string, std::string> categorias_nucleo;   // clave → nombre (opciones v2)
	void registrar_categorias(const retro_core_option_v2_category *cats);
	std::map<std::string, Opcion> opciones_nucleo;
	std::vector<std::string> orden_opciones;
	std::map<std::string, std::string> iniciales;   // valores guardados por Plaii
	bool opciones_cambiadas = false;
	void registrar_opcion(const char *clave, const char *desc, const char *info, const char *def,
			const retro_core_option_value *valores, const char *categoria = nullptr);
	int mapa_version = 0;
	Ref<Image> img;
	Ref<ImageTexture> tex;
	std::vector<float> audio;
	int botones[MAX_JUGADORES] = {};
	int16_t ejes[MAX_JUGADORES][6] = {};
	int16_t puntero[2] = {0, 0};
	bool puntero_pulsado = false;
	// Render por hardware (OpenGL): contexto y framebuffer propios.
	ContextoGL gl;
	retro_hw_render_callback hw{};
	bool hw_activo = false;
	uint64_t frames_hw = 0, frames_sw = 0, frames_repetidos = 0, llamadas_fbo = 0, frames_agrandados = 0;
	unsigned ultimo_w = 0, ultimo_h = 0;
	int porcentaje_imagen = 0;
	uint64_t frames_leidos = 0;
	unsigned salida_max_w = 0, salida_max_h = 0;   // la imagen no pasa de aquí (tamaño de la pantalla)
	std::vector<uint8_t> lectura;
	unsigned tex_gl = 0, tex_gl_w = 0, tex_gl_h = 0;
	bool hay_valla = false;
	double ms_nucleo = 0, ms_cambio = 0, ms_total = 0;
	std::thread hilo;
	std::thread::id id_hilo;
	std::mutex m_hilo, m_audio;
	std::condition_variable cv_hilo, cv_hecho;
	int pedidos = 0;
	bool parar_hilo = false, hilo_activo = false, presentar_pendiente = false;
	const std::function<void()> *tarea = nullptr;
	void bucle_hilo();
	void detener_hilo();
	void en_hilo(const std::function<void()> &f);
	// La textura de Godot se actualiza después, con el contexto de Godot activo (no dentro de retro_run).
	bool imagen_pendiente = false;
	unsigned pend_w = 0, pend_h = 0;
	void subir_imagen();
	std::string err_hw;
	struct GuardaGL {   // activa el contexto del núcleo mientras dura el bloque
		ContextoGL *g;
		GuardaGL(NucleoLibretro *n) : g(n->hw_activo ? &n->gl : nullptr) { if (g) g->activar(); }
		~GuardaGL() { if (g) g->restaurar(); }
	};

	// Funciones del núcleo.
	void (*r_init)() = nullptr;
	void (*r_deinit)() = nullptr;
	void (*r_get_system_info)(retro_system_info *) = nullptr;
	void (*r_get_system_av_info)(retro_system_av_info *) = nullptr;
	void (*r_set_environment)(retro_environment_t) = nullptr;
	void (*r_set_video_refresh)(retro_video_refresh_t) = nullptr;
	void (*r_set_audio_sample)(retro_audio_sample_t) = nullptr;
	void (*r_set_audio_sample_batch)(retro_audio_sample_batch_t) = nullptr;
	void (*r_set_input_poll)(retro_input_poll_t) = nullptr;
	void (*r_set_input_state)(retro_input_state_t) = nullptr;
	bool (*r_load_game)(const retro_game_info *) = nullptr;
	void (*r_set_controller_port_device)(unsigned, unsigned) = nullptr;
	std::vector<std::vector<std::pair<unsigned, std::string>>> tipos_mando;   // SET_CONTROLLER_INFO
	void (*r_unload_game)() = nullptr;
	void (*r_run)() = nullptr;
	void (*r_reset)() = nullptr;
	void *(*r_get_memory_data)(unsigned) = nullptr;
	size_t (*r_get_memory_size)(unsigned) = nullptr;
	size_t (*r_serialize_size)() = nullptr;
	bool (*r_serialize)(void *, size_t) = nullptr;
	bool (*r_unserialize)(const void *, size_t) = nullptr;

	void *simbolo(const char *nombre);
	void cerrar_lib();
};

} // namespace godot
