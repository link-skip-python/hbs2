#include "slicer.h"
#include "ai_brain.h"
#include "ai_library.h"

#include <gdextension_interface.h>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/defs.hpp>
#include <godot_cpp/godot.hpp>

using namespace godot;

static void initialize(ModuleInitializationLevel level) {
	if (level != MODULE_INITIALIZATION_LEVEL_SCENE) return;
	GDREGISTER_CLASS(G2Slicer);
	GDREGISTER_CLASS(G2BehaviourLibrary);
	GDREGISTER_CLASS(G2Brain);
}

static void uninitialize(ModuleInitializationLevel level) {}

extern "C" {
GDExtensionBool GDE_EXPORT hbs2_init(GDExtensionInterfaceGetProcAddress get_proc, const GDExtensionClassLibraryPtr lib, GDExtensionInitialization *init) {
	GDExtensionBinding::InitObject o(get_proc, lib, init);
	o.register_initializer(initialize);
	o.register_terminator(uninitialize);
	o.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return o.init();
}
}
