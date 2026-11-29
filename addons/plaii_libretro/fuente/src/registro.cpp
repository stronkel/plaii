#include "nucleo_libretro.h"
#include "cliente_logros.h"
#include "discord_ipc.h"
#include "entrada_sistema.h"

#include <gdextension_interface.h>
#include <godot_cpp/core/defs.hpp>
#include <godot_cpp/godot.hpp>

using namespace godot;

static void iniciar(ModuleInitializationLevel nivel) {
	if (nivel == MODULE_INITIALIZATION_LEVEL_SCENE) {
		GDREGISTER_CLASS(NucleoLibretro);
		GDREGISTER_CLASS(ClienteLogros);
		GDREGISTER_CLASS(DiscordIPC);
		GDREGISTER_CLASS(EntradaSistema);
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
