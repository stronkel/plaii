#include "nucleo_libretro.h"

#include <chrono>

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <cstdarg>
#include <cstdio>
#include <cstring>
#include <fstream>
#include <deque>
#include <string>

// Registro de los últimos mensajes de los núcleos (para el informe de diagnóstico).
static std::deque<std::string> g_registro;
static void anotar(const std::string &linea) {
	g_registro.push_back(linea);
	while (g_registro.size() > 300) g_registro.pop_front();
}

#ifdef _WIN32
#include <windows.h>
#else
#include <dlfcn.h>
#endif

using namespace godot;

NucleoLibretro *NucleoLibretro::activo = nullptr;

NucleoLibretro::NucleoLibretro() {}

NucleoLibretro::~NucleoLibretro() { descargar(); }

void NucleoLibretro::_bind_methods() {
	ClassDB::bind_method(D_METHOD("cargar_nucleo", "ruta"), &NucleoLibretro::cargar_nucleo);
	ClassDB::bind_method(D_METHOD("poner_directorios", "sistema", "guardado"), &NucleoLibretro::poner_directorios);
	ClassDB::bind_method(D_METHOD("cargar_juego", "rom", "dir_sistema", "dir_guardado"), &NucleoLibretro::cargar_juego);
	ClassDB::bind_method(D_METHOD("ejecutar_frame"), &NucleoLibretro::ejecutar_frame);
	ClassDB::bind_method(D_METHOD("descargar"), &NucleoLibretro::descargar);
	ClassDB::bind_method(D_METHOD("reiniciar"), &NucleoLibretro::reiniciar);
	ClassDB::bind_method(D_METHOD("textura"), &NucleoLibretro::textura);
	ClassDB::bind_method(D_METHOD("fps"), &NucleoLibretro::fps);
	ClassDB::bind_method(D_METHOD("frecuencia_audio"), &NucleoLibretro::frecuencia_audio);
	ClassDB::bind_method(D_METHOD("proporcion"), &NucleoLibretro::proporcion);
	ClassDB::bind_method(D_METHOD("leer_audio"), &NucleoLibretro::leer_audio);
	ClassDB::bind_method(D_METHOD("poner_botones", "mascara"), &NucleoLibretro::poner_botones);
	ClassDB::bind_method(D_METHOD("poner_ejes", "lx", "ly", "rx", "ry", "l2", "r2"), &NucleoLibretro::poner_ejes);
	ClassDB::bind_method(D_METHOD("poner_botones_jugador", "jugador", "mascara"), &NucleoLibretro::poner_botones_jugador);
	ClassDB::bind_method(D_METHOD("poner_ejes_jugador", "jugador", "lx", "ly", "rx", "ry", "l2", "r2"), &NucleoLibretro::poner_ejes_jugador);
	ClassDB::bind_method(D_METHOD("render_hw"), &NucleoLibretro::render_hw);
	ClassDB::bind_method(D_METHOD("poner_puntero", "x", "y", "pulsado"), &NucleoLibretro::poner_puntero);
	ClassDB::bind_method(D_METHOD("info_render"), &NucleoLibretro::info_render);
	ClassDB::bind_method(D_METHOD("poner_tamano_salida", "ancho", "alto"), &NucleoLibretro::poner_tamano_salida);
	ClassDB::bind_method(D_METHOD("textura_gl"), &NucleoLibretro::textura_gl);
	ClassDB::bind_method(D_METHOD("tiempos"), &NucleoLibretro::tiempos);
	ClassDB::bind_method(D_METHOD("arrancar_hilo"), &NucleoLibretro::arrancar_hilo);
	ClassDB::bind_method(D_METHOD("pedir_frames", "n"), &NucleoLibretro::pedir_frames);
	ClassDB::bind_method(D_METHOD("esperar"), &NucleoLibretro::esperar);
	ClassDB::bind_method(D_METHOD("con_hilo"), &NucleoLibretro::con_hilo);
	ClassDB::bind_method(D_METHOD("imagen_reducida", "ancho", "alto"), &NucleoLibretro::imagen_reducida);
	ClassDB::bind_method(D_METHOD("registro"), &NucleoLibretro::registro);
	ClassDB::bind_method(D_METHOD("guardar_sram"), &NucleoLibretro::guardar_sram);
	ClassDB::bind_method(D_METHOD("nombre_nucleo"), &NucleoLibretro::nombre_nucleo);
	ClassDB::bind_method(D_METHOD("error"), &NucleoLibretro::error);
	ClassDB::bind_method(D_METHOD("guardar_estado"), &NucleoLibretro::guardar_estado);
	ClassDB::bind_method(D_METHOD("cargar_estado", "datos"), &NucleoLibretro::cargar_estado);
	ClassDB::bind_method(D_METHOD("imagen"), &NucleoLibretro::imagen);
	ClassDB::bind_method(D_METHOD("mapa_info"), &NucleoLibretro::mapa_info);
	ClassDB::bind_method(D_METHOD("discos"), &NucleoLibretro::discos);
	ClassDB::bind_method(D_METHOD("disco_actual"), &NucleoLibretro::disco_actual);
	ClassDB::bind_method(D_METHOD("cambiar_disco", "indice"), &NucleoLibretro::cambiar_disco);
	ClassDB::bind_method(D_METHOD("ruta_disco", "indice"), &NucleoLibretro::ruta_disco);
	ClassDB::bind_method(D_METHOD("nombre_disco", "indice"), &NucleoLibretro::nombre_disco);
	ClassDB::bind_method(D_METHOD("opciones"), &NucleoLibretro::opciones);
	ClassDB::bind_method(D_METHOD("poner_opcion", "clave", "valor"), &NucleoLibretro::poner_opcion);
	ClassDB::bind_method(D_METHOD("poner_opciones_iniciales", "valores"), &NucleoLibretro::poner_opciones_iniciales);
}

// ---------- Biblioteca dinámica ----------

void *NucleoLibretro::simbolo(const char *nombre) {
#ifdef _WIN32
	return (void *)GetProcAddress((HMODULE)lib, nombre);
#else
	return dlsym(lib, nombre);
#endif
}

void NucleoLibretro::cerrar_lib() {
	if (!lib) return;
#ifdef _WIN32
	FreeLibrary((HMODULE)lib);
#else
	dlclose(lib);
#endif
	lib = nullptr;
}

// Llamar antes de cargar_nucleo: algunos núcleos piden la carpeta de BIOS en retro_init.
void NucleoLibretro::poner_directorios(const String &sistema, const String &guardado) {
	dir_sistema = sistema.utf8().get_data();
	dir_guardado = guardado.utf8().get_data();
}

bool NucleoLibretro::cargar_nucleo(const String &ruta) {
	descargar();
	if (activo && activo != this) {
		err = "Ya hay otro núcleo en marcha.";
		return false;
	}
	CharString r = ruta.utf8();
#ifdef _WIN32
	lib = (void *)LoadLibraryW((LPCWSTR)ruta.utf16().get_data());
#else
	lib = dlopen(r.get_data(), RTLD_NOW | RTLD_LOCAL);
#endif
	if (!lib) {
		err = "No se pudo abrir el núcleo: " + ruta;
		return false;
	}
#define CARGAR(var, nombre)                                    \
	*(void **)&var = simbolo(nombre);                          \
	if (!var) {                                                \
		err = String("Al núcleo le falta ") + nombre;          \
		cerrar_lib();                                          \
		return false;                                          \
	}
	CARGAR(r_init, "retro_init");
	CARGAR(r_deinit, "retro_deinit");
	CARGAR(r_get_system_info, "retro_get_system_info");
	CARGAR(r_get_system_av_info, "retro_get_system_av_info");
	CARGAR(r_set_environment, "retro_set_environment");
	CARGAR(r_set_video_refresh, "retro_set_video_refresh");
	CARGAR(r_set_audio_sample, "retro_set_audio_sample");
	CARGAR(r_set_audio_sample_batch, "retro_set_audio_sample_batch");
	CARGAR(r_set_input_poll, "retro_set_input_poll");
	CARGAR(r_set_input_state, "retro_set_input_state");
	CARGAR(r_load_game, "retro_load_game");
	CARGAR(r_unload_game, "retro_unload_game");
	CARGAR(r_run, "retro_run");
	CARGAR(r_reset, "retro_reset");
	CARGAR(r_get_memory_data, "retro_get_memory_data");
	CARGAR(r_get_memory_size, "retro_get_memory_size");
	CARGAR(r_serialize_size, "retro_serialize_size");
	CARGAR(r_serialize, "retro_serialize");
	CARGAR(r_unserialize, "retro_unserialize");
#undef CARGAR
	*(void **)&r_set_controller_port_device = simbolo("retro_set_controller_port_device");
	tipos_mando.clear();
	activo = this;
	r_set_environment(cb_entorno);
	r_init();
	r_get_system_info(&info);
	return true;
}

// ---------- Juego ----------

bool NucleoLibretro::cargar_juego(const String &rom, const String &sistema, const String &guardado) {
	if (!lib) {
		err = "No hay núcleo cargado.";
		return false;
	}
	dir_sistema = sistema.utf8().get_data();
	dir_guardado = guardado.utf8().get_data();
	ruta_rom = rom.utf8().get_data();

	retro_game_info juego{};
	juego.path = ruta_rom.c_str();
	if (!info.need_fullpath) {
		std::ifstream f(ruta_rom, std::ios::binary);
		if (!f) {
			err = "No se pudo leer la ROM.";
			return false;
		}
		datos_rom.assign(std::istreambuf_iterator<char>(f), {});
		juego.data = datos_rom.data();
		juego.size = datos_rom.size();
	}
	r_set_video_refresh(cb_video);
	r_set_audio_sample(cb_audio);
	r_set_audio_sample_batch(cb_audio_lote);
	r_set_input_poll(cb_sondeo);
	r_set_input_state(cb_estado);
	anotar("[plaii] cargando " + ruta_rom + " · sistema: " + dir_sistema);
	const size_t antes = g_registro.size();
	if (!r_load_game(&juego)) {
		err = err_hw.empty() ? "El núcleo no pudo abrir el juego." : String::utf8(err_hw.c_str());
		// Lo último que dijo el núcleo suele explicar por qué (BIOS, formato, OpenGL…).
		for (size_t i = g_registro.size(); i-- > 0 && i + 1 > antes - (antes > 0 ? 1 : 0);) {
			const std::string &l = g_registro[i];
			if (l.rfind("[error]", 0) == 0 || l.rfind("[aviso]", 0) == 0) {
				err += String(" (") + String::utf8(l.substr(l.find(']') + 2).c_str()) + ")";
				break;
			}
			if (i == 0) break;
		}
		if (hw_activo) gl.destruir();
		hw_activo = false;
		return false;
	}
	juego_cargado = true;
	r_get_system_av_info(&av);
	if (hw_activo) {
		// Framebuffer al tamaño máximo que anuncia el núcleo; después, context_reset.
		if (!gl.preparar_fbo(av.geometry.max_width, av.geometry.max_height, hw.depth, hw.stencil)) {
			err = "No se pudo preparar el framebuffer de OpenGL.";
			GuardaGL g(this);
			r_unload_game();
			juego_cargado = false;
			return false;
		}
		GuardaGL g(this);
		if (hw.context_reset) hw.context_reset();
	}

	// Mando en cada puerto: como hace RetroArch. Algunos núcleos (Dolphin) no leen nada hasta que
	// el frontend dice qué hay conectado. Se elige el mando normal o su primera variante.
	if (r_set_controller_port_device) {
		for (unsigned p = 0; p < 4; p++) {
			unsigned tipo = RETRO_DEVICE_JOYPAD;
			if (p < tipos_mando.size() && !tipos_mando[p].empty()) {
				bool hay_normal = false;
				unsigned primero = 0;
				for (auto &t : tipos_mando[p]) {
					if (t.first == RETRO_DEVICE_JOYPAD) hay_normal = true;
					if (!primero && (t.first & RETRO_DEVICE_MASK) == RETRO_DEVICE_JOYPAD) primero = t.first;
				}
				if (!hay_normal && primero) tipo = primero;
				for (auto &t : tipos_mando[p])
					if (t.first == tipo && p == 0) anotar("[plaii] mando en el puerto 1: " + t.second);
			}
			GuardaGL g(this);
			r_set_controller_port_device(p, tipo);
		}
	}

	// SRAM: <guardado>/<nombre del juego>.srm
	std::string base = ruta_rom.substr(ruta_rom.find_last_of("/\\") + 1);
	base = base.substr(0, base.find_last_of('.'));
	ruta_sram = dir_guardado + "/" + base + ".srm";
	size_t tam = r_get_memory_size(RETRO_MEMORY_SAVE_RAM);
	void *mem = r_get_memory_data(RETRO_MEMORY_SAVE_RAM);
	if (tam && mem) {
		std::ifstream f(ruta_sram, std::ios::binary);
		if (f) f.read((char *)mem, tam);
	}

	unsigned w = av.geometry.max_width, h = av.geometry.max_height;
	img = Image::create_empty(w, h, false, Image::FORMAT_RGBA8);
	tex = ImageTexture::create_from_image(img);
	return true;
}

bool NucleoLibretro::guardar_sram() {
	if (!juego_cargado) return false;
	size_t tam = r_get_memory_size(RETRO_MEMORY_SAVE_RAM);
	void *mem = r_get_memory_data(RETRO_MEMORY_SAVE_RAM);
	if (!tam || !mem) return true;   // el juego no guarda
	std::ofstream f(ruta_sram, std::ios::binary | std::ios::trunc);
	if (!f) return false;
	f.write((const char *)mem, tam);
	return (bool)f;
}

void NucleoLibretro::ejecutar_frame() {
	if (!juego_cargado) return;
	if (hilo_activo) {
		pedir_frames(1);
		esperar();
		return;
	}
	auto t0 = std::chrono::steady_clock::now();
	{
		GuardaGL g(this);
		auto t1 = std::chrono::steady_clock::now();
		r_run();
		auto t2 = std::chrono::steady_clock::now();
		ms_nucleo = ms_nucleo * 0.95 + std::chrono::duration<double, std::milli>(t2 - t1).count() * 0.05;
		ms_cambio = ms_cambio * 0.95 + std::chrono::duration<double, std::milli>(t1 - t0).count() * 0.05;
	}
	// Ya con el contexto de Godot: que espere (en la GPU) a la copia del frame.
	if (hay_valla) {
		gl.esperar_en_godot();
		hay_valla = false;
	}
	if (imagen_pendiente) subir_imagen();
	ms_total = ms_total * 0.95 + std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count() * 0.05;
}

void NucleoLibretro::subir_imagen() {
	imagen_pendiente = false;
	unsigned w = pend_w, h = pend_h;
	if (img.is_null() || img->get_width() != (int)w || img->get_height() != (int)h) {
		img = Image::create_from_data(w, h, false, Image::FORMAT_RGBA8, pixeles);
		tex->set_image(img);
	} else {
		img->set_data(w, h, false, Image::FORMAT_RGBA8, pixeles);
		tex->update(img);
	}
}

void NucleoLibretro::poner_ejes_jugador(int jugador, double lx, double ly, double rx, double ry, double l2, double r2) {
	if (jugador < 0 || jugador >= MAX_JUGADORES) return;
	double v[6] = {lx, ly, rx, ry, l2, r2};
	for (int i = 0; i < 6; i++) {
		double x = v[i] < -1 ? -1 : (v[i] > 1 ? 1 : v[i]);
		ejes[jugador][i] = (int16_t)(x * 32767);
	}
}

void NucleoLibretro::poner_puntero(double x, double y, bool pulsado) {
	x = x < -1 ? -1 : (x > 1 ? 1 : x);
	y = y < -1 ? -1 : (y > 1 ? 1 : y);
	puntero[0] = (int16_t)(x * 32767);
	puntero[1] = (int16_t)(y * 32767);
	puntero_pulsado = pulsado;
}

String NucleoLibretro::info_render() const {
	if (!hw_activo) return "software";
	const char *tipos[] = {"ninguno", "OpenGL", "OpenGL ES 2", "OpenGL", "OpenGL ES 3", "OpenGL ES", "Vulkan", "D3D11"};
	int t = (int)hw.context_type;
	String r = vformat(String::utf8("%s %d.%d (contexto ") + String::utf8(gl.version_real.c_str()) + " [" + String::utf8(gl.descripcion.c_str()) + String::utf8("], framebuffer propio %dx%d) · frames: %d por GPU, %d por CPU, %d repetidos · framebuffer pedido %d veces"),
		t >= 0 && t < 8 ? tipos[t] : "?", (int)hw.version_major, (int)hw.version_minor, (int)gl.ancho(), (int)gl.alto(),
		(int64_t)frames_hw, (int64_t)frames_sw, (int64_t)frames_repetidos, (int64_t)llamadas_fbo);
	if (gl.compartido()) r += vformat(String::utf8(" · último frame %dx%d"), (int)ultimo_w, (int)ultimo_h);
	else r += vformat(String::utf8(" · último frame %dx%d con imagen en el %d%%"), (int)ultimo_w, (int)ultimo_h, porcentaje_imagen);
	r += gl.compartido() ? String::utf8(" · imagen compartida con Godot (sin copiar a la CPU)") :
		String::utf8((" · imagen copiada a la CPU (" + gl.sin_compartir + ")").c_str());
	if (hilo_activo) r += vformat(String::utf8(" · núcleo en su hilo: %.1f ms por frame, espera de Godot %.1f ms"), ms_nucleo, ms_cambio);
	else r += vformat(String::utf8(" · por frame: núcleo %.1f ms, cambio de contexto %.1f ms, total %.1f ms"), ms_nucleo, ms_cambio, ms_total);
	if (salida_max_w) r += vformat(String::utf8(" · se reduce a %dx%d como máximo"), (int)salida_max_w, (int)salida_max_h);
	if (frames_agrandados) r += vformat(String::utf8(" · framebuffer agrandado %d veces"), (int64_t)frames_agrandados);
	return r;
}

PackedStringArray NucleoLibretro::registro() const {
	PackedStringArray r;
	for (const std::string &l : g_registro) r.push_back(String::utf8(l.c_str()));
	return r;
}

uintptr_t NucleoLibretro::cb_fbo_actual() {
	if (activo) activo->llamadas_fbo++;
	return activo ? activo->gl.fbo() : 0;
}

retro_proc_address_t NucleoLibretro::cb_funcion_gl(const char *sym) {
	return activo ? (retro_proc_address_t)activo->gl.funcion(sym) : nullptr;
}

PackedByteArray NucleoLibretro::guardar_estado() {
	PackedByteArray res;
	if (!juego_cargado) return res;
	en_hilo([&]() {
		GuardaGL g(this);
		size_t tam = r_serialize_size();
		if (!tam) return;
		res.resize(tam);
		if (!r_serialize(res.ptrw(), tam)) res.clear();
	});
	return res;
}

bool NucleoLibretro::cargar_estado(const PackedByteArray &datos) {
	if (!juego_cargado || datos.is_empty()) return false;
	bool ok = false;
	en_hilo([&]() {
		GuardaGL g(this);
		ok = r_unserialize(datos.ptr(), datos.size());
	});
	return ok;
}

void NucleoLibretro::reiniciar() {
	if (!juego_cargado) return;
	en_hilo([&]() {
		GuardaGL g(this);
		r_reset();
	});
}

// ---------- Hilo del núcleo (núcleos 3D) ----------
// El núcleo corre en su propio hilo con su contexto siempre activo: no se cambia de contexto en cada
// frame y emula mientras Godot dibuja. Godot pide tandas de frames y las recoge al siguiente vuelta.

void NucleoLibretro::arrancar_hilo() {
	if (hilo_activo || !hw_activo || !juego_cargado) return;
	parar_hilo = false;
	pedidos = 0;
	tarea = nullptr;
	hilo_activo = true;
	hilo = std::thread([this]() { bucle_hilo(); });
}

void NucleoLibretro::detener_hilo() {
	if (!hilo_activo) return;
	{
		std::lock_guard<std::mutex> lk(m_hilo);
		parar_hilo = true;
	}
	cv_hilo.notify_all();
	hilo.join();
	hilo_activo = false;
}

void NucleoLibretro::bucle_hilo() {
	id_hilo = std::this_thread::get_id();
	gl.activar();   // el contexto se queda activo en este hilo
	std::unique_lock<std::mutex> lk(m_hilo);
	while (true) {
		cv_hilo.wait(lk, [this]() { return parar_hilo || tarea != nullptr || pedidos > 0; });
		if (tarea) {
			const std::function<void()> *f = tarea;
			lk.unlock();
			(*f)();
			lk.lock();
			tarea = nullptr;
			cv_hecho.notify_all();
			continue;
		}
		if (parar_hilo) break;
		int n = pedidos;
		lk.unlock();
		for (int i = 0; i < n; i++) {
			auto t1 = std::chrono::steady_clock::now();
			r_run();
			ms_nucleo = ms_nucleo * 0.95 + std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t1).count() * 0.05;
		}
		if (presentar_pendiente) {
			presentar_pendiente = false;
			unsigned t = 0, ow = 0, oh = 0;
			if (gl.presentar(ultimo_w, ultimo_h, hw.bottom_left_origin, salida_max_w, salida_max_h, t, ow, oh)) {
				tex_gl = t;
				tex_gl_w = ow;
				tex_gl_h = oh;
				hay_valla = true;
			}
		}
		lk.lock();
		pedidos -= n;
		if (pedidos <= 0) {
			pedidos = 0;
			cv_hecho.notify_all();
		}
	}
	lk.unlock();
	gl.restaurar();
	id_hilo = std::thread::id();
}

void NucleoLibretro::en_hilo(const std::function<void()> &f) {
	if (!hilo_activo || std::this_thread::get_id() == id_hilo) {
		f();
		return;
	}
	std::unique_lock<std::mutex> lk(m_hilo);
	cv_hecho.wait(lk, [this]() { return pedidos == 0 && tarea == nullptr; });
	tarea = &f;
	cv_hilo.notify_all();
	cv_hecho.wait(lk, [this]() { return tarea == nullptr; });
}

void NucleoLibretro::pedir_frames(int n) {
	if (!juego_cargado || n <= 0) return;
	if (!hilo_activo) {
		for (int i = 0; i < n; i++) ejecutar_frame();
		return;
	}
	{
		std::lock_guard<std::mutex> lk(m_hilo);
		pedidos += n;
	}
	cv_hilo.notify_all();
}

void NucleoLibretro::esperar() {
	if (!hilo_activo) return;
	auto t0 = std::chrono::steady_clock::now();
	{
		std::unique_lock<std::mutex> lk(m_hilo);
		cv_hecho.wait(lk, [this]() { return pedidos == 0 && tarea == nullptr; });
	}
	ms_cambio = ms_cambio * 0.95 + std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count() * 0.05;
	if (hay_valla) {
		gl.esperar_en_godot();
		hay_valla = false;
	}
	if (imagen_pendiente) subir_imagen();
}

void NucleoLibretro::descargar() {
	detener_hilo();
	if (juego_cargado) {
		guardar_sram();
		GuardaGL g(this);
		if (hw_activo && hw.context_destroy) hw.context_destroy();
		r_unload_game();
		juego_cargado = false;
	}
	if (lib) {
		{
			GuardaGL g(this);
			r_deinit();
		}
		cerrar_lib();
	}
	if (hw_activo) gl.destruir();
	hw_activo = false;
	hw = retro_hw_render_callback{};
	err_hw.clear();
	if (activo == this) activo = nullptr;
	descriptores.clear();
	mapa = retro_memory_map{};
	disco = retro_disk_control_ext_callback{};
	hay_disco = false;
	opciones_nucleo.clear();
	orden_opciones.clear();
	categorias_nucleo.clear();
	datos_rom.clear();
	audio.clear();
}

void *NucleoLibretro::memoria(unsigned id, size_t *tam) const {
	if (!juego_cargado) {
		*tam = 0;
		return nullptr;
	}
	*tam = r_get_memory_size(id);
	return r_get_memory_data(id);
}

String NucleoLibretro::mapa_info() const {
	String s = String::num_int64(mapa.num_descriptors) + " descriptores";
	for (unsigned i = 0; i < mapa.num_descriptors; i++) {
		const retro_memory_descriptor &d = mapa.descriptors[i];
		s += vformat(" | %x+%x ptr=%s off=%x sel=%x", (int64_t)d.start, (int64_t)d.len, d.ptr ? "si" : "no", (int64_t)d.offset, (int64_t)d.select);
	}
	return s;
}

// ---------- Opciones del núcleo ----------

void NucleoLibretro::registrar_opcion(const char *clave, const char *desc, const char *info, const char *def,
		const retro_core_option_value *valores, const char *categoria) {
	if (!clave) return;
	Opcion o;
	o.descripcion = desc ? desc : clave;
	o.info = info ? info : "";
	o.categoria = categoria ? categoria : "";
	for (auto *v = valores; v && v->value; v++)
		o.valores.push_back({v->value, v->label ? v->label : v->value});
	o.por_defecto = def ? def : (o.valores.empty() ? "" : o.valores[0].first);
	auto ini = iniciales.find(clave);
	o.actual = ini != iniciales.end() ? ini->second : o.por_defecto;
	if (opciones_nucleo.find(clave) == opciones_nucleo.end()) orden_opciones.push_back(clave);
	opciones_nucleo[clave] = o;
}

void NucleoLibretro::registrar_categorias(const retro_core_option_v2_category *cats) {
	for (auto *k = cats; k && k->key; k++)
		categorias_nucleo[k->key] = k->desc ? k->desc : k->key;
}

void NucleoLibretro::poner_opciones_iniciales(const Dictionary &valores) {
	iniciales.clear();
	Array claves = valores.keys();
	for (int i = 0; i < claves.size(); i++)
		iniciales[String(claves[i]).utf8().get_data()] = String(valores[claves[i]]).utf8().get_data();
}

Array NucleoLibretro::opciones() const {
	Array res;
	for (const auto &clave : orden_opciones) {
		const Opcion &o = opciones_nucleo.at(clave);
		Dictionary d;
		d["clave"] = String::utf8(clave.c_str());
		d["nombre"] = String::utf8(o.descripcion.c_str());
		d["info"] = String::utf8(o.info.c_str());
		d["actual"] = String::utf8(o.actual.c_str());
		d["por_defecto"] = String::utf8(o.por_defecto.c_str());
		d["categoria"] = String::utf8(o.categoria.c_str());
		auto cat = categorias_nucleo.find(o.categoria);
		d["nombre_categoria"] = cat != categorias_nucleo.end() ? String::utf8(cat->second.c_str()) : String();
		Array vals, etqs;
		for (auto &v : o.valores) {
			vals.append(String::utf8(v.first.c_str()));
			etqs.append(String::utf8(v.second.c_str()));
		}
		d["valores"] = vals;
		d["etiquetas"] = etqs;
		res.append(d);
	}
	return res;
}

void NucleoLibretro::poner_opcion(const String &clave, const String &valor) {
	auto it = opciones_nucleo.find(clave.utf8().get_data());
	if (it == opciones_nucleo.end()) return;
	std::string v = valor.utf8().get_data();
	en_hilo([&]() {
		it->second.actual = v;
		opciones_cambiadas = true;
	});
}

// ---------- Discos ----------

int NucleoLibretro::discos() const {
	return (hay_disco && disco.get_num_images) ? (int)disco.get_num_images() : 0;
}

int NucleoLibretro::disco_actual() const {
	return (hay_disco && disco.get_image_index) ? (int)disco.get_image_index() : 0;
}

bool NucleoLibretro::cambiar_disco(int indice) {
	if (!hay_disco || !disco.set_eject_state || !disco.set_image_index) return false;
	if (indice < 0 || indice >= discos()) return false;
	bool ok = false;
	en_hilo([&]() {
		disco.set_eject_state(true);
		ok = disco.set_image_index((unsigned)indice);
		disco.set_eject_state(false);
	});
	return ok;
}

String NucleoLibretro::ruta_disco(int indice) const {
	char buf[2048] = {0};
	if (hay_disco && disco.get_image_path && disco.get_image_path((unsigned)indice, buf, sizeof(buf)))
		return String::utf8(buf);
	return String();
}

String NucleoLibretro::nombre_disco(int indice) const {
	char buf[512] = {0};
	if (hay_disco && disco.get_image_label && disco.get_image_label((unsigned)indice, buf, sizeof(buf)) && buf[0])
		return String::utf8(buf);
	return "Disco " + String::num_int64(indice + 1);
}

double NucleoLibretro::proporcion() const {
	if (av.geometry.aspect_ratio > 0) return av.geometry.aspect_ratio;
	return av.geometry.base_height ? (double)av.geometry.base_width / av.geometry.base_height : 1.5;
}

PackedVector2Array NucleoLibretro::leer_audio() {
	std::lock_guard<std::mutex> g(m_audio);
	PackedVector2Array res;
	size_t n = audio.size() / 2;
	res.resize(n);
	Vector2 *p = res.ptrw();
	for (size_t i = 0; i < n; i++) p[i] = Vector2(audio[2 * i], audio[2 * i + 1]);
	audio.clear();
	return res;
}

// ---------- Llamadas de libretro ----------

void NucleoLibretro::cb_log(enum retro_log_level level, const char *fmt, ...) {
	if (level < RETRO_LOG_INFO) return;
	char buf[1024];
	va_list va;
	va_start(va, fmt);
	vsnprintf(buf, sizeof(buf), fmt, va);
	va_end(va);
	static const char *niveles[] = {"debug", "info", "aviso", "error"};
	std::string linea = std::string("[") + niveles[level < 4 ? level : 3] + "] " + buf;
	while (!linea.empty() && (linea.back() == '\n' || linea.back() == '\r')) linea.pop_back();
	anotar(linea);
	if (level >= RETRO_LOG_WARN) UtilityFunctions::print("[núcleo] ", String::utf8(buf).strip_edges());
}

bool NucleoLibretro::cb_entorno(unsigned cmd, void *data) {
	NucleoLibretro *n = activo;
	switch (cmd) {
		case RETRO_ENVIRONMENT_GET_LOG_INTERFACE:
			((retro_log_callback *)data)->log = cb_log;
			return true;
		case RETRO_ENVIRONMENT_GET_CAN_DUPE:
			*(bool *)data = true;
			return true;
		case RETRO_ENVIRONMENT_SET_PIXEL_FORMAT: {
			auto f = *(const retro_pixel_format *)data;
			if (f > RETRO_PIXEL_FORMAT_RGB565) return false;
			if (n) n->formato = f;
			return true;
		}
		case RETRO_ENVIRONMENT_GET_SYSTEM_DIRECTORY:
			*(const char **)data = (n && !n->dir_sistema.empty()) ? n->dir_sistema.c_str() : nullptr;
			return n && !n->dir_sistema.empty();
		case RETRO_ENVIRONMENT_GET_SAVE_DIRECTORY:
			*(const char **)data = (n && !n->dir_guardado.empty()) ? n->dir_guardado.c_str() : nullptr;
			return n && !n->dir_guardado.empty();
		case RETRO_ENVIRONMENT_GET_INPUT_BITMASKS:
			return true;
		case RETRO_ENVIRONMENT_SET_CONTROLLER_INFO:
			if (n && data) {
				n->tipos_mando.clear();
				for (const retro_controller_info *ci = (const retro_controller_info *)data; ci->types || ci->num_types; ci++) {
					std::vector<std::pair<unsigned, std::string>> v;
					for (unsigned k = 0; k < ci->num_types; k++)
						v.push_back({ci->types[k].id, ci->types[k].desc ? ci->types[k].desc : ""});
					n->tipos_mando.push_back(v);
					if (n->tipos_mando.size() >= 8) break;
				}
			}
			return true;
		case RETRO_ENVIRONMENT_SET_GEOMETRY:
			if (n) n->av.geometry = *(const retro_game_geometry *)data;
			return true;
		case RETRO_ENVIRONMENT_GET_DISK_CONTROL_INTERFACE_VERSION:
			*(unsigned *)data = 1;
			return true;
		case RETRO_ENVIRONMENT_SET_DISK_CONTROL_INTERFACE:
			if (n) {
				n->disco = retro_disk_control_ext_callback{};
				memcpy(&n->disco, data, sizeof(retro_disk_control_callback));
				n->hay_disco = true;
			}
			return true;
		case RETRO_ENVIRONMENT_SET_DISK_CONTROL_EXT_INTERFACE:
			if (n) {
				n->disco = *(const retro_disk_control_ext_callback *)data;
				n->hay_disco = true;
			}
			return true;
		case RETRO_ENVIRONMENT_GET_CORE_OPTIONS_VERSION:
			*(unsigned *)data = 2;
			return true;
		case RETRO_ENVIRONMENT_SET_VARIABLES:
			if (n) {
				for (auto *v = (const retro_variable *)data; v->key; v++) {
					// «Descripción; valor1|valor2|…»
					std::string s = v->value ? v->value : "";
					size_t pc = s.find("; ");
					std::string desc = pc == std::string::npos ? s : s.substr(0, pc);
					std::string resto = pc == std::string::npos ? "" : s.substr(pc + 2);
					std::vector<retro_core_option_value> vals;
					std::vector<std::string> trozos;
					size_t a = 0;
					while (a <= resto.size()) {
						size_t b = resto.find('|', a);
						trozos.push_back(resto.substr(a, b == std::string::npos ? std::string::npos : b - a));
						if (b == std::string::npos) break;
						a = b + 1;
					}
					for (auto &t : trozos) vals.push_back({t.c_str(), nullptr});
					vals.push_back({nullptr, nullptr});
					n->registrar_opcion(v->key, desc.c_str(), "", trozos.empty() ? "" : trozos[0].c_str(), vals.data());
				}
			}
			return true;
		case RETRO_ENVIRONMENT_SET_CORE_OPTIONS:
			if (n)
				for (auto *o = (const retro_core_option_definition *)data; o->key; o++)
					n->registrar_opcion(o->key, o->desc, o->info, o->default_value, o->values);
			return true;
		case RETRO_ENVIRONMENT_SET_CORE_OPTIONS_INTL:
			if (n)
				for (auto *o = ((const retro_core_options_intl *)data)->us; o && o->key; o++)
					n->registrar_opcion(o->key, o->desc, o->info, o->default_value, o->values);
			return true;
		case RETRO_ENVIRONMENT_SET_CORE_OPTIONS_V2:
			if (n && data) {
				n->registrar_categorias(((const retro_core_options_v2 *)data)->categories);
				for (auto *o = ((const retro_core_options_v2 *)data)->definitions; o && o->key; o++)
					n->registrar_opcion(o->key, o->desc_categorized ? o->desc_categorized : o->desc,
						o->info_categorized ? o->info_categorized : o->info, o->default_value, o->values, o->category_key);
			}
			return true;
		case RETRO_ENVIRONMENT_SET_CORE_OPTIONS_V2_INTL:
			if (n && data) {
				auto *intl = (const retro_core_options_v2_intl *)data;
				if (intl->us) {
					n->registrar_categorias(intl->us->categories);
					for (auto *o = intl->us->definitions; o && o->key; o++)
						n->registrar_opcion(o->key, o->desc_categorized ? o->desc_categorized : o->desc,
							o->info_categorized ? o->info_categorized : o->info, o->default_value, o->values, o->category_key);
				}
			}
			return true;
		case RETRO_ENVIRONMENT_SET_CORE_OPTIONS_DISPLAY:
			return true;
		case RETRO_ENVIRONMENT_GET_VARIABLE: {
			auto *v = (retro_variable *)data;
			v->value = nullptr;
			if (!n || !v->key) return false;
			auto it = n->opciones_nucleo.find(v->key);
			if (it == n->opciones_nucleo.end()) return false;
			v->value = it->second.actual.c_str();
			return true;
		}
		case RETRO_ENVIRONMENT_GET_VARIABLE_UPDATE:
			*(bool *)data = n && n->opciones_cambiadas;
			if (n) n->opciones_cambiadas = false;
			return true;
		case RETRO_ENVIRONMENT_SET_MEMORY_MAPS:
			if (n && data) {
				auto *m = (const retro_memory_map *)data;
				n->descriptores.assign(m->descriptors, m->descriptors + m->num_descriptors);
				n->mapa.descriptors = n->descriptores.data();
				n->mapa.num_descriptors = (unsigned)n->descriptores.size();
				n->mapa_version++;
			}
			return true;
		case RETRO_ENVIRONMENT_SET_SYSTEM_AV_INFO:
			if (n) {
				n->av = *(const retro_system_av_info *)data;
				if (n->hw_activo && n->juego_cargado)
					n->gl.preparar_fbo(n->av.geometry.max_width, n->av.geometry.max_height, n->hw.depth, n->hw.stencil);
			}
			return true;
		case RETRO_ENVIRONMENT_GET_PREFERRED_HW_RENDER:
#ifdef __ANDROID__
			if (data) *(unsigned *)data = RETRO_HW_CONTEXT_OPENGLES3;   // Android: solo GLES
#else
			if (data) *(unsigned *)data = RETRO_HW_CONTEXT_OPENGL_CORE;
#endif
			return true;
		case RETRO_ENVIRONMENT_SET_HW_SHARED_CONTEXT:
			return true;
		case RETRO_ENVIRONMENT_SET_HW_RENDER: {
			if (!n || !data) return false;
			retro_hw_render_callback *cb = (retro_hw_render_callback *)data;
			anotar("[plaii] el núcleo pide render por hardware: tipo " + std::to_string((int)cb->context_type) + " versión " +
				std::to_string(cb->version_major) + "." + std::to_string(cb->version_minor) +
				(cb->depth ? " +profundidad" : "") + (cb->stencil ? " +stencil" : "") + (cb->bottom_left_origin ? " origen abajo" : " origen arriba"));
			bool es = false, core = false;
			int mayor = 2, menor = 1;
			switch (cb->context_type) {
				case RETRO_HW_CONTEXT_OPENGL: break;
				case RETRO_HW_CONTEXT_OPENGL_CORE:
					core = true;
					mayor = cb->version_major ? cb->version_major : 3;
					menor = cb->version_major ? cb->version_minor : 3;
					break;
#ifndef _WIN32
				case RETRO_HW_CONTEXT_OPENGLES2: es = true; mayor = 2; menor = 0; break;
				case RETRO_HW_CONTEXT_OPENGLES3: es = true; mayor = 3; menor = 0; break;
				case RETRO_HW_CONTEXT_OPENGLES_VERSION: es = true; mayor = cb->version_major; menor = cb->version_minor; break;
#endif
				default:
					return false;   // Vulkan, Direct3D: el núcleo probará otro
			}
			if (!n->gl.crear(mayor, menor, core, es, cb->debug_context, n->err_hw)) {
				cb_log(RETRO_LOG_ERROR, "%s", n->err_hw.c_str());
				anotar("[plaii] no se pudo crear el contexto OpenGL " + std::to_string(mayor) + "." + std::to_string(menor) + ": " + n->err_hw);
				return false;
			}
			anotar("[plaii] contexto OpenGL " + std::to_string(mayor) + "." + std::to_string(menor) + (core ? " core" : "") + (es ? " ES" : "") + " creado");
			cb->get_current_framebuffer = cb_fbo_actual;
			cb->get_proc_address = cb_funcion_gl;
			n->hw = *cb;
			n->hw_activo = true;
			return true;
		}
		default:
			return false;
	}
}

void NucleoLibretro::cb_video(const void *data, unsigned w, unsigned h, size_t pitch) {
	NucleoLibretro *n = activo;
	if (n && (!data || w == 0 || h == 0)) n->frames_repetidos++;
	if (!n || !data || w == 0 || h == 0) return;   // frame repetido
	if (data == RETRO_HW_FRAME_BUFFER_VALID) {
		if (!n->hw_activo) return;
		if (n->frames_hw++ == 0) anotar("[plaii] primer frame por GPU: " + std::to_string(w) + "x" + std::to_string(h) +
				" (framebuffer " + std::to_string(n->gl.ancho()) + "x" + std::to_string(n->gl.alto()) + ")");
		// El núcleo dibuja más grande de lo que anunció (p. ej. PPSSPP con resolución interna ×4):
		// se agranda el framebuffer y este frame se descarta (se dibujó fuera).
		if (w > n->gl.ancho() || h > n->gl.alto()) {
			unsigned nw = w > n->gl.ancho() ? w : n->gl.ancho(), nh = h > n->gl.alto() ? h : n->gl.alto();
			anotar("[plaii] el núcleo dibuja a " + std::to_string(w) + "x" + std::to_string(h) + " y el framebuffer era de " +
				std::to_string(n->gl.ancho()) + "x" + std::to_string(n->gl.alto()) + ": se agranda");
			n->gl.preparar_fbo(nw, nh, n->hw.depth, n->hw.stencil);
			n->frames_agrandados++;
			return;
		}
		n->ultimo_w = w;
		n->ultimo_h = h;
		unsigned ow = 0, oh = 0;
		// Con el contexto compartido con Godot, la imagen no pasa por la CPU.
		if (n->gl.compartido() && n->hilo_activo) {
			n->presentar_pendiente = true;   // el hilo la copia una vez, al final de la tanda
			return;
		}
		if (n->gl.compartido()) {
			unsigned t = 0;
			if (n->gl.presentar(w, h, n->hw.bottom_left_origin, n->salida_max_w, n->salida_max_h, t, ow, oh)) {
				n->tex_gl = t;
				n->tex_gl_w = ow;
				n->tex_gl_h = oh;
				n->hay_valla = true;
				return;
			}
		}
		if (!n->gl.leer(w, h, n->hw.bottom_left_origin, n->salida_max_w, n->salida_max_h, n->lectura, ow, oh))
			return;   // el primer frame (lectura asíncrona): aún no hay imagen
		n->pixeles.resize(ow * oh * 4);
		memcpy(n->pixeles.ptrw(), n->lectura.data(), (size_t)ow * oh * 4);
		w = ow;
		h = oh;
		// Cada segundo, cuánta imagen tiene el frame (para el diagnóstico de «pantalla negra»).
		if (n->frames_leidos++ % 60 == 0) {
			const uint8_t *px = n->pixeles.ptr();
			unsigned total = 0, con = 0;
			for (unsigned i = 0; i < w * h; i += 97, total++)
				if (px[i * 4] > 8 || px[i * 4 + 1] > 8 || px[i * 4 + 2] > 8) con++;
			n->porcentaje_imagen = total ? (int)(con * 100 / total) : 0;
		}
		n->pend_w = w;
		n->pend_h = h;
		n->imagen_pendiente = true;
		return;
	}
	n->frames_sw++;
	n->pixeles.resize(w * h * 4);
	uint8_t *dst = n->pixeles.ptrw();
	const uint8_t *src = (const uint8_t *)data;
	for (unsigned y = 0; y < h; y++) {
		const uint8_t *fila = src + y * pitch;
		uint8_t *o = dst + y * w * 4;
		for (unsigned x = 0; x < w; x++, o += 4) {
			if (n->formato == RETRO_PIXEL_FORMAT_XRGB8888) {
				uint32_t p = ((const uint32_t *)fila)[x];
				o[0] = (p >> 16) & 0xff; o[1] = (p >> 8) & 0xff; o[2] = p & 0xff;
			} else if (n->formato == RETRO_PIXEL_FORMAT_RGB565) {
				uint16_t p = ((const uint16_t *)fila)[x];
				uint8_t r = (p >> 11) & 0x1f, g = (p >> 5) & 0x3f, b = p & 0x1f;
				o[0] = (r << 3) | (r >> 2); o[1] = (g << 2) | (g >> 4); o[2] = (b << 3) | (b >> 2);
			} else {
				uint16_t p = ((const uint16_t *)fila)[x];
				uint8_t r = (p >> 10) & 0x1f, g = (p >> 5) & 0x1f, b = p & 0x1f;
				o[0] = (r << 3) | (r >> 2); o[1] = (g << 3) | (g >> 2); o[2] = (b << 3) | (b >> 2);
			}
			o[3] = 255;
		}
	}
	n->pend_w = w;
	n->pend_h = h;
	n->imagen_pendiente = true;
}

void NucleoLibretro::cb_audio(int16_t l, int16_t r) {
	if (!activo) return;
	std::lock_guard<std::mutex> g(activo->m_audio);
	activo->audio.push_back(l / 32768.0f);
	activo->audio.push_back(r / 32768.0f);
}

size_t NucleoLibretro::cb_audio_lote(const int16_t *data, size_t frames) {
	if (!activo) return frames;
	std::lock_guard<std::mutex> g(activo->m_audio);
	auto &a = activo->audio;
	if (a.size() > 48000 * 2) a.clear();   // no acumular si nadie lo consume
	for (size_t i = 0; i < frames * 2; i++) a.push_back(data[i] / 32768.0f);
	return frames;
}

int16_t NucleoLibretro::cb_estado(unsigned port, unsigned device, unsigned index, unsigned id) {
	if (!activo || port >= (unsigned)MAX_JUGADORES) return 0;
	const int b = activo->botones[port];
	const int16_t *e = activo->ejes[port];
	device &= RETRO_DEVICE_MASK;   // las variantes (mando de GameCube, Wiimote…) cuentan como su tipo base
	if (device == RETRO_DEVICE_ANALOG) {
		if (index == RETRO_DEVICE_INDEX_ANALOG_LEFT || index == RETRO_DEVICE_INDEX_ANALOG_RIGHT)
			return e[index * 2 + (id == RETRO_DEVICE_ID_ANALOG_Y ? 1 : 0)];
		if (index == RETRO_DEVICE_INDEX_ANALOG_BUTTON) {
			// Gatillos analógicos; los demás botones, todo o nada.
			if (id == RETRO_DEVICE_ID_JOYPAD_L2) return e[4];
			if (id == RETRO_DEVICE_ID_JOYPAD_R2) return e[5];
			return ((b >> id) & 1) ? 0x7fff : 0;
		}
		return 0;
	}
	if (device == RETRO_DEVICE_POINTER) {
		if (port != 0) return 0;
		switch (id) {
			case RETRO_DEVICE_ID_POINTER_X: return activo->puntero[0];
			case RETRO_DEVICE_ID_POINTER_Y: return activo->puntero[1];
			case RETRO_DEVICE_ID_POINTER_PRESSED: return activo->puntero_pulsado ? 1 : 0;
			case RETRO_DEVICE_ID_POINTER_COUNT: return 1;
		}
		return 0;
	}
	if (device != RETRO_DEVICE_JOYPAD) return 0;
	if (id == RETRO_DEVICE_ID_JOYPAD_MASK) return (int16_t)b;
	return (b >> id) & 1;
}

// Imagen del último frame (capturas, miniaturas de los estados): con la imagen compartida se lee
// entonces de la GPU, una vez.
Ref<Image> NucleoLibretro::imagen() {
	if (hw_activo && gl.compartido() && tex_gl) {
		unsigned w = 0, h = 0;
		bool ok = false;
		en_hilo([&]() { ok = gl.leer_presentada(lectura, w, h); });
		if (ok && w && h) {
			PackedByteArray d;
			d.resize(w * h * 4);
			memcpy(d.ptrw(), lectura.data(), (size_t)w * h * 4);
			return Image::create_from_data(w, h, false, Image::FORMAT_RGBA8, d);
		}
	}
	return img.is_valid() ? (Ref<Image>)img->duplicate() : Ref<Image>();
}

// Imagen reducida a ancho×alto como máximo (vídeos): con la imagen compartida se reduce en la GPU.
Ref<Image> NucleoLibretro::imagen_reducida(int ancho, int alto) {
	if (hw_activo && gl.compartido() && tex_gl) {
		unsigned w = 0, h = 0;
		bool ok = false;
		en_hilo([&]() { ok = gl.leer_presentada(lectura, w, h, ancho, alto); });
		if (ok && w && h) {
			PackedByteArray d;
			d.resize(w * h * 4);
			memcpy(d.ptrw(), lectura.data(), (size_t)w * h * 4);
			return Image::create_from_data(w, h, false, Image::FORMAT_RGBA8, d);
		}
	}
	return imagen();
}

Dictionary NucleoLibretro::tiempos() const {
	Dictionary d;
	d["nucleo_ms"] = ms_nucleo;
	d["cambio_ms"] = ms_cambio;
	d["total_ms"] = ms_total;
	d["compartida"] = hw_activo && gl.compartido();
	d["motivo"] = String::utf8(gl.sin_compartir.c_str());
	d["hilo"] = hilo_activo;
	return d;
}
