#include "entrada_sistema.h"

#include <godot_cpp/core/class_db.hpp>
#include <string>

#ifdef _WIN32
#include <windows.h>
#elif !defined(__ANDROID__)
#include <dlfcn.h>
#endif

void EntradaSistema::_bind_methods() {
	ClassDB::bind_method(D_METHOD("disponible"), &EntradaSistema::disponible);
	ClassDB::bind_method(D_METHOD("tecla", "nombre", "pulsada"), &EntradaSistema::tecla);
	ClassDB::bind_method(D_METHOD("mover_raton", "dx", "dy"), &EntradaSistema::mover_raton);
	ClassDB::bind_method(D_METHOD("boton_raton", "boton", "pulsado"), &EntradaSistema::boton_raton);
	ClassDB::bind_method(D_METHOD("rueda", "pasos"), &EntradaSistema::rueda);
}

// ---------- Windows ----------
#ifdef _WIN32

EntradaSistema::~EntradaSistema() {}
bool EntradaSistema::abrir() { return true; }
bool EntradaSistema::disponible() { return true; }

static WORD vk_de(const std::string &n, bool &extendida) {
	extendida = false;
	struct { const char *n; WORD vk; bool ext; } t[] = {
		{"arriba", VK_UP, true}, {"abajo", VK_DOWN, true}, {"izquierda", VK_LEFT, true}, {"derecha", VK_RIGHT, true},
		{"intro", VK_RETURN, false}, {"escape", VK_ESCAPE, false}, {"espacio", VK_SPACE, false}, {"tab", VK_TAB, false},
		{"shift", VK_SHIFT, false}, {"alt", VK_MENU, false}, {"ctrl", VK_CONTROL, false}, {"retroceso", VK_BACK, false},
		{"atras", VK_BROWSER_BACK, true}, {"f11", VK_F11, false}, {"inicio", VK_HOME, true}, {"fin", VK_END, true},
		{"repag", VK_PRIOR, true}, {"avpag", VK_NEXT, true},
		{"f1", VK_F1, false}, {"f2", VK_F2, false}, {"f3", VK_F3, false}, {"f4", VK_F4, false}, {"f5", VK_F5, false},
		{"f6", VK_F6, false}, {"f7", VK_F7, false}, {"f8", VK_F8, false}, {"f9", VK_F9, false}, {"f10", VK_F10, false},
		{"f12", VK_F12, false},
	};
	for (auto &e : t)
		if (n == e.n) { extendida = e.ext; return e.vk; }
	if (n.size() == 1) {
		char c = n[0];
		if (c >= 'a' && c <= 'z') return (WORD)(c - 'a' + 'A');
		if ((c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9')) return (WORD)c;
	}
	return 0;
}

bool EntradaSistema::tecla(const String &nombre, bool pulsada) {
	bool ext = false;
	WORD vk = vk_de(nombre.utf8().get_data(), ext);
	if (!vk) return false;
	INPUT in = {};
	in.type = INPUT_KEYBOARD;
	in.ki.wVk = vk;
	in.ki.wScan = (WORD)MapVirtualKeyW(vk, MAPVK_VK_TO_VSC);
	// Con código de tecla física: los juegos (DirectInput / Raw Input) leen ese, no la tecla virtual.
	in.ki.dwFlags = (pulsada ? 0 : KEYEVENTF_KEYUP) | (ext ? KEYEVENTF_EXTENDEDKEY : 0) | (in.ki.wScan ? KEYEVENTF_SCANCODE : 0);
	return SendInput(1, &in, sizeof(INPUT)) == 1;
}

void EntradaSistema::mover_raton(int dx, int dy) {
	INPUT in = {};
	in.type = INPUT_MOUSE;
	in.mi.dx = dx;
	in.mi.dy = dy;
	in.mi.dwFlags = MOUSEEVENTF_MOVE;
	SendInput(1, &in, sizeof(INPUT));
}

void EntradaSistema::boton_raton(int boton, bool pulsado) {
	INPUT in = {};
	in.type = INPUT_MOUSE;
	if (boton == 2) in.mi.dwFlags = pulsado ? MOUSEEVENTF_RIGHTDOWN : MOUSEEVENTF_RIGHTUP;
	else if (boton == 3) in.mi.dwFlags = pulsado ? MOUSEEVENTF_MIDDLEDOWN : MOUSEEVENTF_MIDDLEUP;
	else if (boton == 4 || boton == 5) {   // laterales (atrás / adelante)
		in.mi.dwFlags = pulsado ? MOUSEEVENTF_XDOWN : MOUSEEVENTF_XUP;
		in.mi.mouseData = boton == 4 ? XBUTTON1 : XBUTTON2;
	}
	else in.mi.dwFlags = pulsado ? MOUSEEVENTF_LEFTDOWN : MOUSEEVENTF_LEFTUP;
	SendInput(1, &in, sizeof(INPUT));
}

void EntradaSistema::rueda(int pasos) {
	INPUT in = {};
	in.type = INPUT_MOUSE;
	in.mi.dwFlags = MOUSEEVENTF_WHEEL;
	in.mi.mouseData = (DWORD)(pasos * WHEEL_DELTA);
	SendInput(1, &in, sizeof(INPUT));
}

// ---------- Linux (X11 / XWayland) ----------
#elif !defined(__ANDROID__)

typedef void *(*PXOpenDisplay)(const char *);
typedef int (*PXCloseDisplay)(void *);
typedef int (*PXFlush)(void *);
typedef unsigned char (*PXKeysymToKeycode)(void *, unsigned long);
typedef int (*PXTestFakeKeyEvent)(void *, unsigned, int, unsigned long);
typedef int (*PXTestFakeButtonEvent)(void *, unsigned, int, unsigned long);
typedef int (*PXTestFakeRelativeMotionEvent)(void *, int, int, unsigned long);
static PXOpenDisplay xOpen;
static PXCloseDisplay xClose;
static PXFlush xFlush;
static PXKeysymToKeycode xKeycode;
static PXTestFakeKeyEvent tKey;
static PXTestFakeButtonEvent tBoton;
static PXTestFakeRelativeMotionEvent tMover;

EntradaSistema::~EntradaSistema() {
	if (dpy && xClose) xClose(dpy);
}

bool EntradaSistema::abrir() {
	if (dpy) return true;
	if (probado) return false;
	probado = true;
	void *x11 = dlopen("libX11.so.6", RTLD_NOW | RTLD_GLOBAL);
	void *xtst = dlopen("libXtst.so.6", RTLD_NOW);
	if (!x11 || !xtst) return false;
	xOpen = (PXOpenDisplay)dlsym(x11, "XOpenDisplay");
	xClose = (PXCloseDisplay)dlsym(x11, "XCloseDisplay");
	xFlush = (PXFlush)dlsym(x11, "XFlush");
	xKeycode = (PXKeysymToKeycode)dlsym(x11, "XKeysymToKeycode");
	tKey = (PXTestFakeKeyEvent)dlsym(xtst, "XTestFakeKeyEvent");
	tBoton = (PXTestFakeButtonEvent)dlsym(xtst, "XTestFakeButtonEvent");
	tMover = (PXTestFakeRelativeMotionEvent)dlsym(xtst, "XTestFakeRelativeMotionEvent");
	if (!xOpen || !xFlush || !xKeycode || !tKey || !tBoton || !tMover) return false;
	dpy = xOpen(nullptr);
	return dpy != nullptr;
}

bool EntradaSistema::disponible() { return abrir(); }

static unsigned long keysym_de(const std::string &n) {
	struct { const char *n; unsigned long ks; } t[] = {
		{"arriba", 0xff52}, {"abajo", 0xff54}, {"izquierda", 0xff51}, {"derecha", 0xff53},
		{"intro", 0xff0d}, {"escape", 0xff1b}, {"espacio", 0x20}, {"tab", 0xff09},
		{"shift", 0xffe1}, {"alt", 0xffe9}, {"ctrl", 0xffe3}, {"retroceso", 0xff08},
		{"atras", 0x1008ff26}, {"f11", 0xffc8}, {"inicio", 0xff50}, {"fin", 0xff57},
		{"repag", 0xff55}, {"avpag", 0xff56},
		{"f1", 0xffbe}, {"f2", 0xffbf}, {"f3", 0xffc0}, {"f4", 0xffc1}, {"f5", 0xffc2}, {"f6", 0xffc3},
		{"f7", 0xffc4}, {"f8", 0xffc5}, {"f9", 0xffc6}, {"f10", 0xffc7}, {"f12", 0xffc9},
	};
	for (auto &e : t)
		if (n == e.n) return e.ks;
	if (n.size() == 1) {
		char c = n[0];
		if (c >= 'A' && c <= 'Z') c = c - 'A' + 'a';
		if ((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9')) return (unsigned long)c;
	}
	return 0;
}

bool EntradaSistema::tecla(const String &nombre, bool pulsada) {
	if (!abrir()) return false;
	unsigned long ks = keysym_de(nombre.utf8().get_data());
	unsigned char kc = ks ? xKeycode(dpy, ks) : 0;
	if (!kc) return false;
	tKey(dpy, kc, pulsada ? 1 : 0, 0);
	xFlush(dpy);
	return true;
}

void EntradaSistema::mover_raton(int dx, int dy) {
	if (!abrir()) return;
	tMover(dpy, dx, dy, 0);
	xFlush(dpy);
}

void EntradaSistema::boton_raton(int boton, bool pulsado) {
	if (!abrir()) return;
	tBoton(dpy, boton == 2 ? 3 : (boton == 3 ? 2 : (boton == 4 ? 8 : (boton == 5 ? 9 : 1))), pulsado ? 1 : 0, 0);
	xFlush(dpy);
}

void EntradaSistema::rueda(int pasos) {
	if (!abrir()) return;
	unsigned b = pasos > 0 ? 4 : 5;
	for (int i = 0; i < (pasos > 0 ? pasos : -pasos); i++) {
		tBoton(dpy, b, 1, 0);
		tBoton(dpy, b, 0, 0);
	}
	xFlush(dpy);
}

// ---------- Android: no hay navegador en modo app ----------
#else

EntradaSistema::~EntradaSistema() {}
bool EntradaSistema::abrir() { return false; }
bool EntradaSistema::disponible() { return false; }
bool EntradaSistema::tecla(const String &, bool) { return false; }
void EntradaSistema::mover_raton(int, int) {}
void EntradaSistema::boton_raton(int, bool) {}
void EntradaSistema::rueda(int) {}

#endif
