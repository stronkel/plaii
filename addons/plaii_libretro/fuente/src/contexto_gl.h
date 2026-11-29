// Plaii · contexto OpenGL propio para los núcleos libretro con render por hardware (PS2, GC/Wii, PSP).
// El núcleo dibuja en un framebuffer de un contexto aparte (EGL en Linux, WGL en Windows), así no toca
// el estado de OpenGL de Godot; cada frame se lee la imagen a la CPU y se pasa a una textura de Godot.
// Antes de llamar al núcleo se activa este contexto y después se devuelve el de Godot.
#pragma once

#include <cstdint>
#include <string>
#include <vector>

class ContextoGL {
public:
	~ContextoGL();
	// core: perfil core (true) o compatibilidad; es: OpenGL ES (solo Linux).
	bool crear(int mayor, int menor, bool core, bool es, bool depuracion, std::string &error);
	void destruir();
	bool listo() const { return ctx != nullptr; }

	void activar();     // guarda el contexto actual (el de Godot) y activa el propio
	void restaurar();   // vuelve al de Godot

	void *funcion(const char *nombre);
	// Framebuffer donde dibuja el núcleo; se rehace si cambia el tamaño.
	bool preparar_fbo(unsigned ancho, unsigned alto, bool profundidad, bool plantilla);
	unsigned fbo() const { return fbo_id; }
	unsigned ancho() const { return fbo_w; }
	unsigned alto() const { return fbo_h; }
	// Lee el frame w×h (desde abajo si abajo_izquierda) a RGBA8 de arriba abajo, reducido en la GPU
	// si pasa de max_w×max_h (0 = sin límite). Asíncrono: devuelve el frame anterior (false el primero).
	bool leer(unsigned w, unsigned h, bool abajo_izquierda, unsigned max_w, unsigned max_h,
			std::vector<uint8_t> &salida, unsigned &ow, unsigned &oh);
	// Imagen compartida con Godot (sin pasar por la CPU): el frame se copia, reducido y al derecho,
	// a una de tres texturas del grupo de objetos compartido con el contexto de Godot.
	bool compartido() const { return compartir; }
	bool presentar(unsigned w, unsigned h, bool abajo_izquierda, unsigned max_w, unsigned max_h,
			unsigned &textura, unsigned &ow, unsigned &oh);
	void esperar_en_godot();   // con el contexto de Godot activo: espera (en la GPU) a la copia
	bool leer_presentada(std::vector<uint8_t> &salida, unsigned &ow, unsigned &oh, unsigned max_w = 0, unsigned max_h = 0);   // capturas y vídeo
	std::string version_real;   // versión de OpenGL pedida que aceptó el controlador
	std::string descripcion;    // GL_VERSION · GL_RENDERER
	std::string sin_compartir;  // por qué no se comparte la imagen con Godot (si no se puede)

private:
	void *ctx = nullptr;
	unsigned fbo_id = 0, color_id = 0, prof_id = 0;
	unsigned fbo_w = 0, fbo_h = 0;
	int activaciones = 0;
#ifdef _WIN32
	void *ventana = nullptr, *dc = nullptr;
	void *prev_dc = nullptr, *prev_ctx = nullptr;
	bool mismo_formato = false;
#else
	void *dpy = nullptr, *superficie = nullptr;
	int modo = 0;                      // 0 EGL aparte · 1 EGL compartido · 2 GLX compartido
	void *glx_dpy = nullptr;
	unsigned long glx_dib = 0;
	bool crear_glx(int mayor, int menor, bool core, bool depuracion);
	void *prev_egl_dpy = nullptr, *prev_egl_ctx = nullptr, *prev_egl_draw = nullptr, *prev_egl_read = nullptr;
	void *prev_glx_dpy = nullptr, *prev_glx_ctx = nullptr;
	unsigned long prev_glx_draw = 0, prev_glx_read = 0;
#endif
	bool cargar_gl();
	struct Aux { unsigned fbo = 0, rb = 0, w = 0, h = 0; };
	std::vector<Aux> aux;          // framebuffers intermedios para reducir
	unsigned pbo[2] = {0, 0}, pbo_w[2] = {0, 0}, pbo_h[2] = {0, 0};
	size_t pbo_cap[2] = {0, 0};
	bool pbo_lleno[2] = {false, false};
	int pbo_i = 0;
	Aux &aux_de(unsigned w, unsigned h);
	struct Salida { unsigned tex = 0, fbo = 0, w = 0, h = 0; };
	Salida salidas[3];
	int salida_i = 0, ultima = -1;
	void *valla = nullptr;
	bool compartir = false;
	void liberar_salidas();
	void liberar_auxiliares(bool tambien_pbo);
};
