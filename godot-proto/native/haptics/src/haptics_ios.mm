// Core Haptics backend, compiled into the iOS build only.
#include "haptics.h"

#import <CoreHaptics/CoreHaptics.h>
#import <Foundation/Foundation.h>

using namespace godot;

static CHHapticEngine *engine = nil;
static bool engine_running = false;

static bool hardware_supported() {
	static int cached = -1;
	if (cached < 0) {
		cached = CHHapticEngine.capabilitiesForHardware.supportsHaptics ? 1 : 0;
	}
	return cached == 1;
}

static CHHapticEngine *ensure_engine() {
	if (!hardware_supported()) {
		return nil;
	}
	if (engine == nil) {
		NSError *err = nil;
		engine = [[CHHapticEngine alloc] initAndReturnError:&err];
		if (engine == nil) {
			return nil;
		}
		engine.playsHapticsOnly = YES;
		engine.autoShutdownEnabled = YES; // Sleeps when idle; restarts on start below.
		engine.stoppedHandler = ^(CHHapticEngineStoppedReason reason) {
			engine_running = false;
		};
		engine.resetHandler = ^{
			engine_running = false;
		};
	}
	if (!engine_running) {
		NSError *err = nil;
		if (![engine startAndReturnError:&err]) {
			return nil;
		}
		engine_running = true;
	}
	return engine;
}

bool Haptics::is_supported() const {
	return hardware_supported();
}

void Haptics::play(float intensity, float sharpness, float duration) {
	@autoreleasepool {
		CHHapticEngine *eng = ensure_engine();
		if (eng == nil) {
			return;
		}
		float i = intensity < 0.0f ? 0.0f : (intensity > 1.0f ? 1.0f : intensity);
		float s = sharpness < 0.0f ? 0.0f : (sharpness > 1.0f ? 1.0f : sharpness);
		NSArray<CHHapticEventParameter *> *params = @[
			[[CHHapticEventParameter alloc] initWithParameterID:CHHapticEventParameterIDHapticIntensity value:i],
			[[CHHapticEventParameter alloc] initWithParameterID:CHHapticEventParameterIDHapticSharpness value:s],
		];
		CHHapticEvent *event = nil;
		if (duration > 0.0f) {
			event = [[CHHapticEvent alloc] initWithEventType:CHHapticEventTypeHapticContinuous parameters:params relativeTime:0 duration:duration];
		} else {
			event = [[CHHapticEvent alloc] initWithEventType:CHHapticEventTypeHapticTransient parameters:params relativeTime:0];
		}
		NSError *err = nil;
		CHHapticPattern *pattern = [[CHHapticPattern alloc] initWithEvents:@[ event ] parameters:@[] error:&err];
		if (pattern == nil) {
			return;
		}
		id<CHHapticPatternPlayer> player = [eng createPlayerWithPattern:pattern error:&err];
		if (player == nil) {
			// The engine may have stopped behind our back (app backgrounded); retry once.
			engine_running = false;
			eng = ensure_engine();
			player = eng ? [eng createPlayerWithPattern:pattern error:&err] : nil;
			if (player == nil) {
				return;
			}
		}
		if (![player startAtTime:CHHapticTimeImmediate error:&err]) {
			engine_running = false;
		}
	}
}
