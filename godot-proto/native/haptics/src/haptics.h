#pragma once

#include <godot_cpp/classes/object.hpp>

namespace godot {

// Engine singleton "Haptics": Core Haptics on iOS (intensity + sharpness), no-op elsewhere.
class Haptics : public Object {
	GDCLASS(Haptics, Object)

protected:
	static void _bind_methods();

public:
	// True when the device has a Taptic Engine that Core Haptics can drive.
	bool is_supported() const;
	// intensity and sharpness are 0..1 (low sharpness = soft, deep thud; high =
	// crisp tick). duration <= 0 plays a single transient tap, otherwise a
	// continuous buzz of that many seconds.
	void play(float intensity, float sharpness, float duration);
};

} // namespace godot
