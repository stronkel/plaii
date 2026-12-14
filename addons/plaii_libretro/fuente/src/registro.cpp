#include "nucleo_libretro.h"
#include "cliente_logros.h"
#include "discord_ipc.h"
#include "entrada_sistema.h"
#include "decodificador_flac.h"

#include <gdextension_interface.h>
#include <godot_cpp/core/defs.hpp>
#include <godot_cpp/godot.hpp>

#ifndef _WIN32
#include <csignal>
#endif

using namespace godot;

static void iniciar(ModuleInitializationLevel nivel) {
	if (nivel == MODULE_INITIALIZATION_LEVEL_SCENE) {
#ifndef _WIN32
		// Escribir en una conexión que el otro lado ya cerró (Discord, la red de un núcleo…) manda
		// SIGPIPE, que en Linux cierra el programa entero sin avisar. Se ignora: el envío da error y ya.
		std::signal(SIGPIPE, SIG_IGN);
#endif
		GDREGISTER_CLASS(NucleoLibretro);
		GDREGISTER_CLASS(ClienteLogros);
		GDREGISTER_CLASS(DiscordIPC);
		GDREGISTER_CLASS(EntradaSistema);
		GDREGISTER_CLASS(DecodificadorFlac);
	}
}

static void terminar(ModuleInitializationLevel) {}

extern "C" GDExtensionBool GDE_EXPORT plaii_libretro_init(GDExtensionInterfaceGetProcAddress p,
		GDExtensionClassLibraryPtr lib, GDExtensionInitialization *init) {
	GDExtensionBinding::InitObject obj(p, lib, init);
	obj.register_initializer(iniciar);
	obj.register_terminator(terminar);
	obj.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return obj.init();
}
