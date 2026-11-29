#pragma once
// Teclado y ratón del sistema manejados con el mando: con una app de Media abierta (Netflix, YouTube…
// en el navegador), Plaii sigue leyendo el mando y lo convierte en flechas, Intro, Atrás y ratón.
// Windows: SendInput. Linux: XTest (X11 o XWayland; libXtst se carga al vuelo). Android: no hace nada.
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/string.hpp>

using namespace godot;

class EntradaSistema : public RefCounted {
	GDCLASS(EntradaSistema, RefCounted)

public:
	EntradaSistema() = default;
	~EntradaSistema() override;

	bool disponible();
	// Nombres: arriba abajo izquierda derecha intro escape espacio tab shift alt ctrl retroceso atras
	// f11 inicio fin repag avpag y cualquier letra o número suelto ("f", "k", "m"…).
	bool tecla(const String &nombre, bool pulsada);
	void mover_raton(int dx, int dy);
	void boton_raton(int boton, bool pulsado);   // 1 izquierdo · 2 derecho · 3 central
	void rueda(int pasos);                       // > 0 arriba

protected:
	static void _bind_methods();

private:
	bool abrir();
	void *dpy = nullptr;
	bool probado = false;
};
