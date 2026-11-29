#include "contexto_gl.h"

#include <cstring>
#include <vector>

#ifdef _WIN32
#include <windows.h>
#else
#include <dlfcn.h>
#endif

// ---------- Lo poco de OpenGL que usa Plaii (cargado en tiempo de ejecución) ----------

#define GL_FRAMEBUFFER 0x8D40
#define GL_READ_FRAMEBUFFER 0x8CA8
#define GL_FRAMEBUFFER_BINDING 0x8CA6
#define GL_RENDERBUFFER_BINDING 0x8CA7
#define GL_READ_FRAMEBUFFER_BINDING 0x8CAA
#define GL_RENDERBUFFER 0x8D41
#define GL_COLOR_ATTACHMENT0 0x8CE0
#define GL_DEPTH_STENCIL_ATTACHMENT 0x821A
#define GL_DEPTH_ATTACHMENT 0x8D00
#define GL_DEPTH24_STENCIL8 0x88F0
#define GL_DEPTH_COMPONENT24 0x81A6
#define GL_RGBA8 0x8058
#define GL_RGBA 0x1908
#define GL_UNSIGNED_BYTE 0x1401
#define GL_PACK_ALIGNMENT 0x0D05
#define GL_PACK_ROW_LENGTH 0x0D02
#define GL_PIXEL_PACK_BUFFER 0x88EB
#define GL_PIXEL_PACK_BUFFER_BINDING 0x88ED
#define GL_FRAMEBUFFER_COMPLETE 0x8CD5
#define GL_DRAW_FRAMEBUFFER 0x8CA9
#define GL_SCISSOR_TEST 0x0C11
#define GL_COLOR_BUFFER_BIT 0x4000
#define GL_LINEAR 0x2601
#define GL_STREAM_READ 0x88E1
#define GL_MAP_READ_BIT 0x0001

#ifdef _WIN32
#define GLAPI __stdcall
#else
#define GLAPI
#endif

typedef void(GLAPI *PGenFramebuffers)(int, unsigned *);
typedef void(GLAPI *PDeleteFramebuffers)(int, const unsigned *);
typedef void(GLAPI *PBindFramebuffer)(unsigned, unsigned);
typedef void(GLAPI *PGenRenderbuffers)(int, unsigned *);
typedef void(GLAPI *PDeleteRenderbuffers)(int, const unsigned *);
typedef void(GLAPI *PBindRenderbuffer)(unsigned, unsigned);
typedef void(GLAPI *PRenderbufferStorage)(unsigned, unsigned, int, int);
typedef void(GLAPI *PFramebufferRenderbuffer)(unsigned, unsigned, unsigned, unsigned);
typedef unsigned(GLAPI *PCheckFramebufferStatus)(unsigned);
typedef void(GLAPI *PReadPixels)(int, int, int, int, unsigned, unsigned, void *);
typedef void(GLAPI *PPixelStorei)(unsigned, int);
typedef void(GLAPI *PGetIntegerv)(unsigned, int *);
typedef void(GLAPI *PBindBuffer)(unsigned, unsigned);
typedef void(GLAPI *PGenBuffers)(int, unsigned *);
typedef void(GLAPI *PDeleteBuffers)(int, const unsigned *);
typedef void(GLAPI *PBufferData)(unsigned, ptrdiff_t, const void *, unsigned);
typedef void *(GLAPI *PMapBufferRange)(unsigned, ptrdiff_t, ptrdiff_t, unsigned);
typedef unsigned char(GLAPI *PUnmapBuffer)(unsigned);
typedef void(GLAPI *PBlitFramebuffer)(int, int, int, int, int, int, int, int, unsigned, unsigned);
typedef unsigned char(GLAPI *PIsEnabled)(unsigned);
typedef void(GLAPI *PEnableDisable)(unsigned);

static PGenFramebuffers gGenFramebuffers;
static PDeleteFramebuffers gDeleteFramebuffers;
static PBindFramebuffer gBindFramebuffer;
static PGenRenderbuffers gGenRenderbuffers;
static PDeleteRenderbuffers gDeleteRenderbuffers;
static PBindRenderbuffer gBindRenderbuffer;
static PRenderbufferStorage gRenderbufferStorage;
static PFramebufferRenderbuffer gFramebufferRenderbuffer;
static PCheckFramebufferStatus gCheckFramebufferStatus;
static PReadPixels gReadPixels;
static PPixelStorei gPixelStorei;
static PGetIntegerv gGetIntegerv;
static PBindBuffer gBindBuffer;
// Opcionales: lectura asíncrona (PBO) y reducción en la GPU. Sin ellas se lee como antes.
static PGenBuffers gGenBuffers;
static PDeleteBuffers gDeleteBuffers;
static PBufferData gBufferData;
static PMapBufferRange gMapBufferRange;
static PUnmapBuffer gUnmapBuffer;
static PBlitFramebuffer gBlitFramebuffer;
static PIsEnabled gIsEnabled;
static PEnableDisable gEnable, gDisable;

bool ContextoGL::cargar_gl() {
#define F(var, tipo, nombre) var = (tipo)funcion(nombre); if (!var) return false;
	F(gGenFramebuffers, PGenFramebuffers, "glGenFramebuffers");
	F(gDeleteFramebuffers, PDeleteFramebuffers, "glDeleteFramebuffers");
	F(gBindFramebuffer, PBindFramebuffer, "glBindFramebuffer");
	F(gGenRenderbuffers, PGenRenderbuffers, "glGenRenderbuffers");
	F(gDeleteRenderbuffers, PDeleteRenderbuffers, "glDeleteRenderbuffers");
	F(gBindRenderbuffer, PBindRenderbuffer, "glBindRenderbuffer");
	F(gRenderbufferStorage, PRenderbufferStorage, "glRenderbufferStorage");
	F(gFramebufferRenderbuffer, PFramebufferRenderbuffer, "glFramebufferRenderbuffer");
	F(gCheckFramebufferStatus, PCheckFramebufferStatus, "glCheckFramebufferStatus");
	F(gReadPixels, PReadPixels, "glReadPixels");
	F(gPixelStorei, PPixelStorei, "glPixelStorei");
	F(gGetIntegerv, PGetIntegerv, "glGetIntegerv");
	F(gBindBuffer, PBindBuffer, "glBindBuffer");
#undef F
	gGenBuffers = (PGenBuffers)funcion("glGenBuffers");
	gDeleteBuffers = (PDeleteBuffers)funcion("glDeleteBuffers");
	gBufferData = (PBufferData)funcion("glBufferData");
	gMapBufferRange = (PMapBufferRange)funcion("glMapBufferRange");
	gUnmapBuffer = (PUnmapBuffer)funcion("glUnmapBuffer");
	gBlitFramebuffer = (PBlitFramebuffer)funcion("glBlitFramebuffer");
	gIsEnabled = (PIsEnabled)funcion("glIsEnabled");
	gEnable = (PEnableDisable)funcion("glEnable");
	gDisable = (PEnableDisable)funcion("glDisable");
	// Qué contexto dio de verdad el controlador (para el diagnóstico).
	typedef const unsigned char *(GLAPI *PGetString)(unsigned);
	PGetString gs = (PGetString)funcion("glGetString");
	if (gs) {
		const unsigned char *v = gs(0x1F02), *r = gs(0x1F01);
		descripcion = std::string(v ? (const char *)v : "?") + " · " + (r ? (const char *)r : "?");
	}
	return true;
}

ContextoGL::~ContextoGL() { destruir(); }

#ifdef _WIN32
// ================= Windows: WGL con una ventana oculta =================

#define WGL_CONTEXT_MAJOR_VERSION_ARB 0x2091
#define WGL_CONTEXT_MINOR_VERSION_ARB 0x2092
#define WGL_CONTEXT_FLAGS_ARB 0x2094
#define WGL_CONTEXT_PROFILE_MASK_ARB 0x9126
#define WGL_CONTEXT_CORE_PROFILE_BIT_ARB 0x0001
#define WGL_CONTEXT_COMPATIBILITY_PROFILE_BIT_ARB 0x0002
#define WGL_CONTEXT_DEBUG_BIT_ARB 0x0001
typedef HGLRC(WINAPI *PCrearContextoAtributos)(HDC, HGLRC, const int *);

static HMODULE opengl32 = nullptr;

bool ContextoGL::crear(int mayor, int menor, bool core, bool es, bool depuracion, std::string &error) {
	destruir();
	if (es) {
		error = "OpenGL ES no está disponible en Windows.";
		return false;
	}
	if (!opengl32) opengl32 = LoadLibraryA("opengl32.dll");
	static bool registrada = false;
	HINSTANCE inst = GetModuleHandleA(nullptr);
	if (!registrada) {
		WNDCLASSA wc{};
		wc.style = CS_OWNDC;
		wc.lpfnWndProc = DefWindowProcA;
		wc.hInstance = inst;
		wc.lpszClassName = "PlaiiGL";
		RegisterClassA(&wc);
		registrada = true;
	}
	HWND w = CreateWindowA("PlaiiGL", "PlaiiGL", WS_OVERLAPPEDWINDOW, 0, 0, 16, 16, nullptr, nullptr, inst, nullptr);
	if (!w) {
		error = "No se pudo crear la ventana de OpenGL.";
		return false;
	}
	HDC hdc = GetDC(w);
	PIXELFORMATDESCRIPTOR pfd{};
	pfd.nSize = sizeof(pfd);
	pfd.nVersion = 1;
	pfd.dwFlags = PFD_DRAW_TO_WINDOW | PFD_SUPPORT_OPENGL | PFD_DOUBLEBUFFER;
	pfd.iPixelType = PFD_TYPE_RGBA;
	pfd.cColorBits = 32;
	pfd.cDepthBits = 24;
	pfd.cStencilBits = 8;
	int pf = ChoosePixelFormat(hdc, &pfd);
	if (!pf || !SetPixelFormat(hdc, pf, &pfd)) {
		ReleaseDC(w, hdc);
		DestroyWindow(w);
		error = "No se pudo elegir el formato de OpenGL.";
		return false;
	}
	ventana = w;
	dc = hdc;
	HDC pdc = wglGetCurrentDC();
	HGLRC pctx = wglGetCurrentContext();
	HGLRC basico = wglCreateContext(hdc);
	if (!basico) {
		error = "El controlador no da un contexto de OpenGL.";
		destruir();
		return false;
	}
	wglMakeCurrent(hdc, basico);
	auto crear_attr = (PCrearContextoAtributos)wglGetProcAddress("wglCreateContextAttribsARB");
	HGLRC final_ctx = basico;
	if (crear_attr && (mayor >= 3 || core)) {
		// Como RetroArch: con perfil core se pide la versión más alta que dé el controlador (un núcleo
		// que pide 3.1 recibe 4.6 core); si no, la pedida.
		HGLRC moderno = nullptr;
		int versiones[][2] = {{4, 6}, {4, 5}, {4, 3}, {4, 1}, {3, 3}, {3, 2}, {mayor, menor}};
		for (auto &v : versiones) {
			if (moderno) break;
			if (!core && !(v[0] == mayor && v[1] == menor)) continue;
			if (v[0] < mayor || (v[0] == mayor && v[1] < menor)) continue;
			int attr[] = {WGL_CONTEXT_MAJOR_VERSION_ARB, v[0], WGL_CONTEXT_MINOR_VERSION_ARB, v[1],
					WGL_CONTEXT_PROFILE_MASK_ARB, core ? WGL_CONTEXT_CORE_PROFILE_BIT_ARB : WGL_CONTEXT_COMPATIBILITY_PROFILE_BIT_ARB,
					WGL_CONTEXT_FLAGS_ARB, depuracion ? WGL_CONTEXT_DEBUG_BIT_ARB : 0, 0};
			moderno = crear_attr(hdc, nullptr, attr);
			if (moderno) {
				version_real = std::to_string(v[0]) + "." + std::to_string(v[1]);
			}
		}
		if (moderno) {
			wglMakeCurrent(hdc, moderno);
			wglDeleteContext(basico);
			final_ctx = moderno;
		} else if (core) {
			wglMakeCurrent(pdc, pctx);
			wglDeleteContext(basico);
			error = "La tarjeta gráfica no admite OpenGL " + std::to_string(mayor) + "." + std::to_string(menor) + ".";
			destruir();
			return false;
		}
	}
	ctx = final_ctx;
	bool ok = cargar_gl();
	wglMakeCurrent(pdc, pctx);
	if (!ok) {
		error = "Faltan funciones de OpenGL (framebuffers).";
		destruir();
		return false;
	}
	return true;
}

void ContextoGL::destruir() {
	if (ctx) {
		activar();
		if (fbo_id) gDeleteFramebuffers(1, &fbo_id);
		if (color_id) gDeleteRenderbuffers(1, &color_id);
		if (prof_id) gDeleteRenderbuffers(1, &prof_id);
		liberar_auxiliares(true);
		restaurar();
		wglDeleteContext((HGLRC)ctx);
		ctx = nullptr;
	}
	fbo_id = color_id = prof_id = fbo_w = fbo_h = 0;
	if (dc) ReleaseDC((HWND)ventana, (HDC)dc);
	if (ventana) DestroyWindow((HWND)ventana);
	dc = ventana = nullptr;
	activaciones = 0;
}

void ContextoGL::activar() {
	if (!ctx) return;
	if (activaciones++ > 0) return;
	prev_dc = wglGetCurrentDC();
	prev_ctx = wglGetCurrentContext();
	wglMakeCurrent((HDC)dc, (HGLRC)ctx);
}

void ContextoGL::restaurar() {
	if (!ctx || activaciones == 0) return;
	if (--activaciones > 0) return;
	wglMakeCurrent((HDC)prev_dc, (HGLRC)prev_ctx);
}

void *ContextoGL::funcion(const char *nombre) {
	void *p = (void *)wglGetProcAddress(nombre);
	if (p == nullptr || p == (void *)1 || p == (void *)2 || p == (void *)3 || p == (void *)-1) {
		if (!opengl32) opengl32 = LoadLibraryA("opengl32.dll");
		p = (void *)GetProcAddress(opengl32, nombre);
	}
	return p;
}

#else
// ================= Linux: EGL (pbuffer), sin depender de él al enlazar =================

typedef void *EGLDisplay, *EGLContext, *EGLSurface, *EGLConfig;
typedef int EGLint;
typedef unsigned EGLBoolean, EGLenum;
#define EGL_DEFAULT_DISPLAY ((void *)0)
#define EGL_NO_CONTEXT ((EGLContext)0)
#define EGL_NO_SURFACE ((EGLSurface)0)
#define EGL_NO_DISPLAY ((EGLDisplay)0)
#define EGL_SURFACE_TYPE 0x3033
#define EGL_PBUFFER_BIT 0x0001
#define EGL_RENDERABLE_TYPE 0x3040
#define EGL_OPENGL_BIT 0x0008
#define EGL_OPENGL_ES2_BIT 0x0004
#define EGL_OPENGL_ES3_BIT 0x00000040
#define EGL_RED_SIZE 0x3024
#define EGL_GREEN_SIZE 0x3023
#define EGL_BLUE_SIZE 0x3022
#define EGL_ALPHA_SIZE 0x3021
#define EGL_DEPTH_SIZE 0x3025
#define EGL_STENCIL_SIZE 0x3026
#define EGL_NONE 0x3038
#define EGL_WIDTH 0x3057
#define EGL_HEIGHT 0x3056
#define EGL_OPENGL_API 0x30A2
#define EGL_OPENGL_ES_API 0x30A0
#define EGL_CONTEXT_MAJOR_VERSION 0x3098
#define EGL_CONTEXT_MINOR_VERSION 0x30FB
#define EGL_CONTEXT_OPENGL_PROFILE_MASK 0x30FD
#define EGL_CONTEXT_OPENGL_CORE_PROFILE_BIT 0x00000001
#define EGL_CONTEXT_OPENGL_COMPATIBILITY_PROFILE_BIT 0x00000002
#define EGL_CONTEXT_OPENGL_DEBUG 0x31B0
#define EGL_DRAW 0x3059
#define EGL_READ 0x305A
#define EGL_TRUE 1

static void *libegl = nullptr, *libglx = nullptr;
static EGLDisplay (*eGetDisplay)(void *);
static EGLBoolean (*eInitialize)(EGLDisplay, EGLint *, EGLint *);
static EGLBoolean (*eBindAPI)(EGLenum);
static EGLenum (*eQueryAPI)();
static EGLBoolean (*eChooseConfig)(EGLDisplay, const EGLint *, EGLConfig *, EGLint, EGLint *);
static EGLSurface (*eCreatePbufferSurface)(EGLDisplay, EGLConfig, const EGLint *);
static EGLContext (*eCreateContext)(EGLDisplay, EGLConfig, EGLContext, const EGLint *);
static EGLBoolean (*eMakeCurrent)(EGLDisplay, EGLSurface, EGLSurface, EGLContext);
static EGLBoolean (*eDestroyContext)(EGLDisplay, EGLContext);
static EGLBoolean (*eDestroySurface)(EGLDisplay, EGLSurface);
static EGLContext (*eGetCurrentContext)();
static EGLDisplay (*eGetCurrentDisplay)();
static EGLSurface (*eGetCurrentSurface)(EGLint);
static void *(*eGetProcAddress)(const char *);
// GLX: para devolver el contexto de Godot cuando usa GLX (X11).
static void *(*xGetCurrentContext)();
static void *(*xGetCurrentDisplay)();
static unsigned long (*xGetCurrentDrawable)();
static unsigned long (*xGetCurrentReadDrawable)();
static int (*xMakeContextCurrent)(void *, unsigned long, unsigned long, void *);

static bool cargar_egl(std::string &error) {
	if (libegl) return true;
	libegl = dlopen("libEGL.so.1", RTLD_NOW | RTLD_GLOBAL);
	if (!libegl) libegl = dlopen("libEGL.so", RTLD_NOW | RTLD_GLOBAL);
	if (!libegl) {
		error = "Falta libEGL (controladores de OpenGL).";
		return false;
	}
#define S(var, nombre) *(void **)(&var) = dlsym(libegl, nombre); if (!var) { error = std::string("EGL sin ") + nombre; dlclose(libegl); libegl = nullptr; return false; }
	S(eGetDisplay, "eglGetDisplay");
	S(eInitialize, "eglInitialize");
	S(eBindAPI, "eglBindAPI");
	S(eQueryAPI, "eglQueryAPI");
	S(eChooseConfig, "eglChooseConfig");
	S(eCreatePbufferSurface, "eglCreatePbufferSurface");
	S(eCreateContext, "eglCreateContext");
	S(eMakeCurrent, "eglMakeCurrent");
	S(eDestroyContext, "eglDestroyContext");
	S(eDestroySurface, "eglDestroySurface");
	S(eGetCurrentContext, "eglGetCurrentContext");
	S(eGetCurrentDisplay, "eglGetCurrentDisplay");
	S(eGetCurrentSurface, "eglGetCurrentSurface");
	S(eGetProcAddress, "eglGetProcAddress");
#undef S
	libglx = dlopen("libGLX.so.0", RTLD_NOW | RTLD_GLOBAL);
	if (!libglx) libglx = dlopen("libGL.so.1", RTLD_NOW | RTLD_GLOBAL);
	if (libglx) {
		*(void **)(&xGetCurrentContext) = dlsym(libglx, "glXGetCurrentContext");
		*(void **)(&xGetCurrentDisplay) = dlsym(libglx, "glXGetCurrentDisplay");
		*(void **)(&xGetCurrentDrawable) = dlsym(libglx, "glXGetCurrentDrawable");
		*(void **)(&xGetCurrentReadDrawable) = dlsym(libglx, "glXGetCurrentReadDrawable");
		*(void **)(&xMakeContextCurrent) = dlsym(libglx, "glXMakeContextCurrent");
	}
	return true;
}

bool ContextoGL::crear(int mayor, int menor, bool core, bool es, bool depuracion, std::string &error) {
	destruir();
	if (!cargar_egl(error)) return false;
	EGLDisplay d = eGetDisplay(EGL_DEFAULT_DISPLAY);
	if (d == EGL_NO_DISPLAY || !eInitialize(d, nullptr, nullptr)) {
		error = "No se pudo iniciar EGL.";
		return false;
	}
	dpy = d;
	EGLenum api_prev = eQueryAPI();
	eBindAPI(es ? EGL_OPENGL_ES_API : EGL_OPENGL_API);
	EGLint attr[] = {EGL_SURFACE_TYPE, EGL_PBUFFER_BIT, EGL_RENDERABLE_TYPE,
			es ? (mayor >= 3 ? EGL_OPENGL_ES3_BIT : EGL_OPENGL_ES2_BIT) : EGL_OPENGL_BIT,
			EGL_RED_SIZE, 8, EGL_GREEN_SIZE, 8, EGL_BLUE_SIZE, 8, EGL_ALPHA_SIZE, 8,
			EGL_DEPTH_SIZE, 24, EGL_STENCIL_SIZE, 8, EGL_NONE};
	EGLConfig cfg = nullptr;
	EGLint n = 0;
	if (!eChooseConfig(d, attr, &cfg, 1, &n) || n < 1) {
		eBindAPI(api_prev);
		error = "EGL no ofrece una configuración de OpenGL adecuada.";
		return false;
	}
	EGLint psup[] = {EGL_WIDTH, 16, EGL_HEIGHT, 16, EGL_NONE};
	superficie = eCreatePbufferSurface(d, cfg, psup);
	// Con perfil core se prueba primero la versión más alta (como RetroArch); si no, la pedida.
	int versiones[][2] = {{4, 6}, {4, 5}, {4, 3}, {4, 1}, {3, 3}, {3, 2}, {mayor, menor}};
	for (auto &v : versiones) {
		if (ctx) break;
		if ((es || !core) && !(v[0] == mayor && v[1] == menor)) continue;
		if (v[0] < mayor || (v[0] == mayor && v[1] < menor)) continue;
		std::vector<EGLint> cattr = {EGL_CONTEXT_MAJOR_VERSION, v[0], EGL_CONTEXT_MINOR_VERSION, v[1]};
		if (!es && v[0] >= 3) {
			cattr.push_back(EGL_CONTEXT_OPENGL_PROFILE_MASK);
			cattr.push_back(core ? EGL_CONTEXT_OPENGL_CORE_PROFILE_BIT : EGL_CONTEXT_OPENGL_COMPATIBILITY_PROFILE_BIT);
		}
		if (depuracion) {
			cattr.push_back(EGL_CONTEXT_OPENGL_DEBUG);
			cattr.push_back(EGL_TRUE);
		}
		cattr.push_back(EGL_NONE);
		ctx = eCreateContext(d, cfg, EGL_NO_CONTEXT, cattr.data());
		if (ctx) version_real = std::to_string(v[0]) + "." + std::to_string(v[1]);
	}
	eBindAPI(api_prev);
	if (!ctx) {
		error = "La tarjeta gráfica no admite OpenGL " + std::to_string(mayor) + "." + std::to_string(menor) + (es ? " ES." : ".");
		destruir();
		return false;
	}
	activar();
	bool ok = cargar_gl();
	restaurar();
	if (!ok) {
		error = "Faltan funciones de OpenGL (framebuffers).";
		destruir();
		return false;
	}
	return true;
}

void ContextoGL::destruir() {
	if (ctx) {
		activar();
		if (gDeleteFramebuffers) {
			if (fbo_id) gDeleteFramebuffers(1, &fbo_id);
			if (color_id) gDeleteRenderbuffers(1, &color_id);
			if (prof_id) gDeleteRenderbuffers(1, &prof_id);
			liberar_auxiliares(true);
		}
		restaurar();
		eDestroyContext(dpy, ctx);
		ctx = nullptr;
	}
	if (superficie) eDestroySurface(dpy, superficie);
	superficie = nullptr;
	fbo_id = color_id = prof_id = fbo_w = fbo_h = 0;
	aux.clear();
	pbo[0] = pbo[1] = 0;
	pbo_cap[0] = pbo_cap[1] = 0;
	pbo_lleno[0] = pbo_lleno[1] = false;
	activaciones = 0;
}

void ContextoGL::activar() {
	if (!ctx) return;
	if (activaciones++ > 0) return;
	prev_egl_ctx = eGetCurrentContext();
	prev_egl_dpy = eGetCurrentDisplay();
	prev_egl_draw = eGetCurrentSurface(EGL_DRAW);
	prev_egl_read = eGetCurrentSurface(EGL_READ);
	prev_glx_ctx = xGetCurrentContext ? xGetCurrentContext() : nullptr;
	if (prev_glx_ctx) {
		prev_glx_dpy = xGetCurrentDisplay();
		prev_glx_draw = xGetCurrentDrawable();
		prev_glx_read = xGetCurrentReadDrawable ? xGetCurrentReadDrawable() : prev_glx_draw;
		// Con libglvnd un hilo solo puede tener un contexto (GLX o EGL): se suelta el de Godot.
		if (xMakeContextCurrent) xMakeContextCurrent(prev_glx_dpy, 0, 0, nullptr);
	}
	eMakeCurrent(dpy, superficie, superficie, ctx);
}

void ContextoGL::restaurar() {
	if (!ctx || activaciones == 0) return;
	if (--activaciones > 0) return;
	if (prev_egl_ctx) {
		eMakeCurrent(prev_egl_dpy, prev_egl_draw, prev_egl_read, prev_egl_ctx);
	} else {
		eMakeCurrent(dpy, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
		if (prev_glx_ctx && xMakeContextCurrent)
			xMakeContextCurrent(prev_glx_dpy, prev_glx_draw, prev_glx_read, prev_glx_ctx);
	}
}

void *ContextoGL::funcion(const char *nombre) {
	void *f = eGetProcAddress ? eGetProcAddress(nombre) : nullptr;
	if (f) return f;
	// Android (EGL 1.4): eglGetProcAddress no da las funciones básicas de GLES; están en la biblioteca.
	static void *libgles = nullptr;
	if (!libgles) {
		libgles = dlopen("libGLESv3.so", RTLD_NOW | RTLD_GLOBAL);
		if (!libgles) libgles = dlopen("libGLESv2.so", RTLD_NOW | RTLD_GLOBAL);
	}
	return libgles ? dlsym(libgles, nombre) : nullptr;
}
#endif

// ---------- Común ----------

bool ContextoGL::preparar_fbo(unsigned ancho, unsigned alto, bool profundidad, bool plantilla) {
	if (!ctx) return false;
	if (fbo_id && ancho == fbo_w && alto == fbo_h) return true;
	activar();
	// Se reutilizan los mismos objetos (solo cambia su tamaño): algunos núcleos guardan el número
	// del framebuffer y no lo vuelven a pedir.
	int fb_prev = 0, rb_prev = 0;
	gGetIntegerv(GL_FRAMEBUFFER_BINDING, &fb_prev);
	gGetIntegerv(GL_RENDERBUFFER_BINDING, &rb_prev);
	if (!fbo_id) gGenFramebuffers(1, &fbo_id);
	if (!color_id) gGenRenderbuffers(1, &color_id);
	gBindFramebuffer(GL_FRAMEBUFFER, fbo_id);
	gBindRenderbuffer(GL_RENDERBUFFER, color_id);
	gRenderbufferStorage(GL_RENDERBUFFER, GL_RGBA8, ancho, alto);
	gFramebufferRenderbuffer(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_RENDERBUFFER, color_id);
	if (profundidad || plantilla) {
		if (!prof_id) gGenRenderbuffers(1, &prof_id);
		gBindRenderbuffer(GL_RENDERBUFFER, prof_id);
		gRenderbufferStorage(GL_RENDERBUFFER, GL_DEPTH24_STENCIL8, ancho, alto);
		gFramebufferRenderbuffer(GL_FRAMEBUFFER, GL_DEPTH_STENCIL_ATTACHMENT, GL_RENDERBUFFER, prof_id);
	}
	bool ok = gCheckFramebufferStatus(GL_FRAMEBUFFER) == GL_FRAMEBUFFER_COMPLETE;
	gBindRenderbuffer(GL_RENDERBUFFER, rb_prev);
	gBindFramebuffer(GL_FRAMEBUFFER, fb_prev);
	fbo_w = ancho;
	fbo_h = alto;
	restaurar();
	return ok;
}

ContextoGL::Aux &ContextoGL::aux_de(unsigned w, unsigned h) {
	for (Aux &a : aux)
		if (a.w == w && a.h == h) return a;
	if (aux.size() >= 8) liberar_auxiliares(false);
	Aux a;
	a.w = w;
	a.h = h;
	gGenFramebuffers(1, &a.fbo);
	gGenRenderbuffers(1, &a.rb);
	int rb_prev = 0;
	gGetIntegerv(GL_RENDERBUFFER_BINDING, &rb_prev);
	gBindRenderbuffer(GL_RENDERBUFFER, a.rb);
	gRenderbufferStorage(GL_RENDERBUFFER, GL_RGBA8, w, h);
	gBindRenderbuffer(GL_RENDERBUFFER, rb_prev);
	gBindFramebuffer(GL_DRAW_FRAMEBUFFER, a.fbo);
	gFramebufferRenderbuffer(GL_DRAW_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_RENDERBUFFER, a.rb);
	aux.push_back(a);
	return aux.back();
}

void ContextoGL::liberar_auxiliares(bool tambien_pbo) {
	for (Aux &a : aux) {
		gDeleteFramebuffers(1, &a.fbo);
		gDeleteRenderbuffers(1, &a.rb);
	}
	aux.clear();
	if (tambien_pbo && pbo[0] && gDeleteBuffers) gDeleteBuffers(2, pbo);
	if (tambien_pbo) {
		pbo[0] = pbo[1] = 0;
		pbo_cap[0] = pbo_cap[1] = 0;
		pbo_lleno[0] = pbo_lleno[1] = false;
	}
}

bool ContextoGL::leer(unsigned w, unsigned h, bool abajo_izquierda, unsigned max_w, unsigned max_h,
		std::vector<uint8_t> &salida, unsigned &ow, unsigned &oh) {
	if (!ctx || !fbo_id) return false;
	if (w > fbo_w) w = fbo_w;
	if (h > fbo_h) h = fbo_h;
	activar();
	int lectura_prev = 0, dibujo_prev = 0, pack_prev = 0, alin_prev = 4, fila_prev = 0;
	gGetIntegerv(GL_READ_FRAMEBUFFER_BINDING, &lectura_prev);
	gGetIntegerv(GL_FRAMEBUFFER_BINDING, &dibujo_prev);
	gGetIntegerv(GL_PIXEL_PACK_BUFFER_BINDING, &pack_prev);
	gGetIntegerv(GL_PACK_ALIGNMENT, &alin_prev);
	gGetIntegerv(GL_PACK_ROW_LENGTH, &fila_prev);
	unsigned origen = fbo_id, sw = w, sh = h;
	// Más grande que la pantalla (resolución interna ×4, ×8…): se reduce en la GPU, por mitades
	// (suavizado de verdad) y solo se pasa a la CPU lo que se va a ver.
	if (max_w && max_h && gBlitFramebuffer && (w > max_w || h > max_h)) {
		double esc = (double)max_w / w < (double)max_h / h ? (double)max_w / w : (double)max_h / h;
		unsigned tw = (unsigned)(w * esc + 0.5), th = (unsigned)(h * esc + 0.5);
		if (tw < 1) tw = 1;
		if (th < 1) th = 1;
		bool tijera = gIsEnabled && gIsEnabled(GL_SCISSOR_TEST);
		if (tijera && gDisable) gDisable(GL_SCISSOR_TEST);
		while (sw != tw || sh != th) {
			unsigned nw = sw / 2 > tw ? sw / 2 : tw, nh = sh / 2 > th ? sh / 2 : th;
			Aux &a = aux_de(nw, nh);
			gBindFramebuffer(GL_READ_FRAMEBUFFER, origen);
			gBindFramebuffer(GL_DRAW_FRAMEBUFFER, a.fbo);
			gBlitFramebuffer(0, 0, sw, sh, 0, 0, nw, nh, GL_COLOR_BUFFER_BIT, GL_LINEAR);
			origen = a.fbo;
			sw = nw;
			sh = nh;
		}
		if (tijera && gEnable) gEnable(GL_SCISSOR_TEST);
	}
	gBindFramebuffer(GL_READ_FRAMEBUFFER, origen);
	gPixelStorei(GL_PACK_ALIGNMENT, 1);
	gPixelStorei(GL_PACK_ROW_LENGTH, 0);
	bool hay = false;
	if (gGenBuffers && gBufferData && gMapBufferRange && gUnmapBuffer) {
		// Lectura asíncrona con dos búferes: se pide este frame y se recoge el anterior (ya listo),
		// así la CPU no espera a la GPU. Un frame de retraso.
		if (!pbo[0]) gGenBuffers(2, pbo);
		int i = pbo_i, j = 1 - pbo_i;
		size_t bytes = (size_t)sw * sh * 4;
		gBindBuffer(GL_PIXEL_PACK_BUFFER, pbo[i]);
		if (pbo_cap[i] < bytes) {
			gBufferData(GL_PIXEL_PACK_BUFFER, (ptrdiff_t)bytes, nullptr, GL_STREAM_READ);
			pbo_cap[i] = bytes;
		}
		gReadPixels(0, 0, sw, sh, GL_RGBA, GL_UNSIGNED_BYTE, nullptr);
		pbo_w[i] = sw;
		pbo_h[i] = sh;
		pbo_lleno[i] = true;
		if (pbo_lleno[j]) {
			gBindBuffer(GL_PIXEL_PACK_BUFFER, pbo[j]);
			size_t b2 = (size_t)pbo_w[j] * pbo_h[j] * 4;
			void *m = gMapBufferRange(GL_PIXEL_PACK_BUFFER, 0, (ptrdiff_t)b2, GL_MAP_READ_BIT);
			if (m) {
				salida.resize(b2);
				memcpy(salida.data(), m, b2);
				gUnmapBuffer(GL_PIXEL_PACK_BUFFER);
				ow = pbo_w[j];
				oh = pbo_h[j];
				hay = true;
			}
		}
		pbo_i = j;
	} else {
		gBindBuffer(GL_PIXEL_PACK_BUFFER, 0);
		salida.resize((size_t)sw * sh * 4);
		gReadPixels(0, 0, sw, sh, GL_RGBA, GL_UNSIGNED_BYTE, salida.data());
		ow = sw;
		oh = sh;
		hay = true;
	}
	gPixelStorei(GL_PACK_ALIGNMENT, alin_prev);
	gPixelStorei(GL_PACK_ROW_LENGTH, fila_prev);
	gBindBuffer(GL_PIXEL_PACK_BUFFER, pack_prev);
	gBindFramebuffer(GL_DRAW_FRAMEBUFFER, dibujo_prev);
	gBindFramebuffer(GL_READ_FRAMEBUFFER, lectura_prev);
	restaurar();
	if (!hay) return false;
	// OpenGL lee de abajo arriba; Godot quiere la primera fila arriba.
	uint8_t *destino = salida.data();
	if (abajo_izquierda) {
		std::vector<uint8_t> tmp(ow * 4);
		for (unsigned y = 0; y < oh / 2; y++) {
			uint8_t *a = destino + (size_t)y * ow * 4, *b = destino + (size_t)(oh - 1 - y) * ow * 4;
			memcpy(tmp.data(), a, ow * 4);
			memcpy(a, b, ow * 4);
			memcpy(b, tmp.data(), ow * 4);
		}
	}
	for (size_t k = 0; k < (size_t)ow * oh; k++) destino[k * 4 + 3] = 255;
	return true;
}
