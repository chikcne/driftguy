#include "haptics.h"

#include <godot_cpp/core/class_db.hpp>

using namespace godot;

void Haptics::_bind_methods() {
	ClassDB::bind_method(D_METHOD("is_supported"), &Haptics::is_supported);
	ClassDB::bind_method(D_METHOD("play", "intensity", "sharpness", "duration"), &Haptics::play, DEFVAL(0.0));
}

#if defined(__APPLE__)
#include <TargetConditionals.h>
#endif

#if !(defined(__APPLE__) && TARGET_OS_IPHONE)
// Non-iOS builds (the macOS editor) only need the API to exist.
bool Haptics::is_supported() const { return false; }
void Haptics::play(float, float, float) {}
#endif
