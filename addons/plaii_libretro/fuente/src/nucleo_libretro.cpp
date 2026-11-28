#include "nucleo_libretro.h"

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <cstdarg>
#include <cstdio>
#include <cstring>
#include <fstream>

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
	ClassDB::bind_method(D_METHOD("guardar_sram"), &NucleoLibretro::guardar_sram);
	ClassDB::bind_method(D_METHOD("nombre_nucleo"), &NucleoLibretro::nombre_nucleo);
	ClassDB::bind_method(D_METHOD("error"), &NucleoLibretro::error);
	ClassDB::bind_method(D_METHOD("guardar_estado"), &NucleoLibretro::guardar_estado);
	ClassDB::bind_method(D_METHOD("cargar_estado", "datos"), &NucleoLibretro::cargar_estado);
	ClassDB::bind_method(D_METHOD("imagen"), &NucleoLibretro::imagen);
	ClassDB::bind_method(D_METHOD("mapa_info"), &NucleoLibretro::mapa_info);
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
	if (!r_load_game(&juego)) {
		err = "El núcleo no pudo abrir el juego.";
		return false;
	}
	juego_cargado = true;
	r_get_system_av_info(&av);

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
	if (juego_cargado) r_run();
}

PackedByteArray NucleoLibretro::guardar_estado() {
	PackedByteArray res;
	if (!juego_cargado) return res;
	size_t tam = r_serialize_size();
	if (!tam) return res;
	res.resize(tam);
	if (!r_serialize(res.ptrw(), tam)) res.clear();
	return res;
}

bool NucleoLibretro::cargar_estado(const PackedByteArray &datos) {
	if (!juego_cargado || datos.is_empty()) return false;
	return r_unserialize(datos.ptr(), datos.size());
}

void NucleoLibretro::reiniciar() {
	if (juego_cargado) r_reset();
}

void NucleoLibretro::descargar() {
	if (juego_cargado) {
		guardar_sram();
		r_unload_game();
		juego_cargado = false;
	}
	if (lib) {
		r_deinit();
		cerrar_lib();
	}
	if (activo == this) activo = nullptr;
	descriptores.clear();
	mapa = retro_memory_map{};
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

double NucleoLibretro::proporcion() const {
	if (av.geometry.aspect_ratio > 0) return av.geometry.aspect_ratio;
	return av.geometry.base_height ? (double)av.geometry.base_width / av.geometry.base_height : 1.5;
}

PackedVector2Array NucleoLibretro::leer_audio() {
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
	if (level < RETRO_LOG_WARN) return;
	char buf[1024];
	va_list va;
	va_start(va, fmt);
	vsnprintf(buf, sizeof(buf), fmt, va);
	va_end(va);
	UtilityFunctions::print("[núcleo] ", String::utf8(buf).strip_edges());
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
		case RETRO_ENVIRONMENT_SET_GEOMETRY:
			if (n) n->av.geometry = *(const retro_game_geometry *)data;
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
			if (n) n->av = *(const retro_system_av_info *)data;
			return true;
		default:
			return false;
	}
}

void NucleoLibretro::cb_video(const void *data, unsigned w, unsigned h, size_t pitch) {
	NucleoLibretro *n = activo;
	if (!n || !data || w == 0 || h == 0) return;   // frame repetido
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
	if (n->img.is_null() || n->img->get_width() != (int)w || n->img->get_height() != (int)h) {
		n->img = Image::create_from_data(w, h, false, Image::FORMAT_RGBA8, n->pixeles);
		n->tex->set_image(n->img);
	} else {
		n->img->set_data(w, h, false, Image::FORMAT_RGBA8, n->pixeles);
		n->tex->update(n->img);
	}
}

void NucleoLibretro::cb_audio(int16_t l, int16_t r) {
	if (!activo) return;
	activo->audio.push_back(l / 32768.0f);
	activo->audio.push_back(r / 32768.0f);
}

size_t NucleoLibretro::cb_audio_lote(const int16_t *data, size_t frames) {
	if (!activo) return frames;
	auto &a = activo->audio;
	if (a.size() > 48000 * 2) a.clear();   // no acumular si nadie lo consume
	for (size_t i = 0; i < frames * 2; i++) a.push_back(data[i] / 32768.0f);
	return frames;
}

int16_t NucleoLibretro::cb_estado(unsigned port, unsigned device, unsigned index, unsigned id) {
	if (!activo || port != 0 || device != RETRO_DEVICE_JOYPAD) return 0;
	if (id == RETRO_DEVICE_ID_JOYPAD_MASK) return (int16_t)activo->botones;
	return (activo->botones >> id) & 1;
}
