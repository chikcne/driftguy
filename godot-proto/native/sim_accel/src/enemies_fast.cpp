#include "enemies_fast.h"

#include <algorithm>
#include <cmath>
#include <cstring>
#include <limits>

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

using namespace sim_fast;

namespace godot {

// ---------------------------------------------------------------------------
// Constants (1:1 match with scripts/enemies.gd, scripts/models.gd, scripts/upgrades.gd)
// ---------------------------------------------------------------------------
namespace {
constexpr double ENEMY_VIEW_PAD = 10.0;
constexpr double SMOKE_THRESHOLD = 0.2;
constexpr double SMOKE_FULL_DENSITY = 3.0;
constexpr double SMOKE_DENSITY_CAP = 2.5;
constexpr double KIND_SHARE_THRESHOLD = 0.25;
constexpr double ASH_LINGER = 0.5;
constexpr double EMBER_LINGER = 1.2;
constexpr double TOXIC_LINGER = 3.0;
constexpr double VAPOR_LINGER = 2.4;
constexpr double COOLANT_LINGER = 1.6;
constexpr double COOLANT_SEIZE_BUILDUP = 1.4;
constexpr double FERRO_LINGER = 2.8;
constexpr double BRIMSTONE_LINGER = 2.8;
constexpr double RESIN_LINGER = 2.0;
constexpr double PHOSPHORUS_DURATION = 4.0;
constexpr double PHOSPHORUS_FX_INTERVAL = 0.25;
constexpr double STEAM_DPS = 14.0;
constexpr double OIL_THRESHOLD = 0.14;
constexpr double OIL_LINGER = 1.15;
constexpr double OIL_SLIP_RISE = 8.5;
constexpr double OIL_SLIP_FADE = 2.4;
constexpr double OIL_MAX_SPIN = 5.6;
constexpr double OIL_ACCEL_LOSS = 0.58;
constexpr double OIL_SIDE_KICK = 11.5;
constexpr double OIL_NO_AKIRA = 0.25;
constexpr double OIL_SLIDE_ABORT = 0.35;
constexpr double BURN_LINGER = 2.0;
constexpr double FLASHOVER_COOLDOWN = 1.5;
constexpr double BURN_FX_INTERVAL = 0.16;
constexpr double HIT_COOLDOWN = 0.45;
constexpr double BLINDED_SPEED_FACTOR = 0.72;
constexpr double BLINDED_LINGER = 0.25;
constexpr double NET_HOLD_DRAG = 14.0;
constexpr double DUST_INTERVAL = 0.3;
constexpr double DUST_VISIBLE_RANGE = 75.0;
constexpr double STIR_RATE = 1.6;

constexpr int COMP_ASH = 0;
constexpr int COMP_EMBER = 1;
constexpr int COMP_TOXIC = 2;
constexpr int COMP_VAPOR = 3;
constexpr int COMP_STATIC = 4;
constexpr int COMP_COOLANT = 5;
constexpr int COMP_FERRO = 6;
constexpr int COMP_BRIMSTONE = 7;
constexpr int COMP_RESIN = 8;

constexpr double PIPE_REDRAW_SECONDS = 0.45;
constexpr double AVOID_SIGHT_SECONDS = 0.65;
constexpr double AVOID_CONTACT_SECONDS = 0.75;

constexpr double AKIRA_EXIT_AT = 0.78;
constexpr double AKIRA_EXIT_SPAN = 0.22;
constexpr double AKIRA_FX_FADE_AT = 0.80;
constexpr double AKIRA_FX_FADE_SPAN = 0.20;

constexpr double BLIND_WILD_THROW = 0.25;
constexpr double BLIND_NO_AKIRA = 0.35;
constexpr double BLIND_SLIDE_UNSIGHTED = 0.45;
constexpr double BLIND_SLIDE_ABORT = 0.6;
constexpr double BLIND_NO_THROW = 0.65;
constexpr double BLIND_SIGHT_LOSS = 1.6;
constexpr double SIGHT_MIN = 0.05;
constexpr double SIGHT_SHARP = 0.5;
constexpr double REEL_NO_AKIRA = 0.25;
constexpr double REEL_SLIDE_ABORT = 0.4;

constexpr double PLAYER_HALF_LENGTH = 2.15;
constexpr double PLAYER_PLOW_EXTRA_LENGTH = 0.22;
constexpr double PLAYER_HALF_WIDTH = 0.92;
constexpr double PLAYER_MASS = 1.0;
constexpr double COLLISION_MIN_SPEED = 5.0;
constexpr double COLLISION_DAMAGE_PER_SPEED = 0.40;
constexpr double FACE_VULN_FRONT = 1.0;
constexpr double FACE_VULN_SIDE = 1.5;
constexpr double FACE_VULN_REAR = 1.15;
constexpr double BIKE_LETHAL_CRASH_SPEED = 9.0;
constexpr double ENEMY_SOLID_MIN_SPEED = 30.0 / 3.6;
constexpr double ENEMY_SOLID_MID_SPEED = 80.0 / 3.6;
constexpr double ENEMY_SOLID_KILL_SPEED = 120.0 / 3.6;
constexpr double ENEMY_SOLID_MID_FRAC = 0.50;
constexpr double ENEMY_WALL_HIT_COOLDOWN = 0.35;

constexpr double PIPE_WINDUP_SECONDS = 0.36;
constexpr double PIPE_FOLLOW_SECONDS = 0.28;
constexpr double PIPE_COOLDOWN_SECONDS = 1.7;
constexpr double PIPE_RANGE_MIN = 2.6;
constexpr double PIPE_RANGE_MAX = 15.5;
constexpr double PIPE_PASS_OFFSET = 4.0;
constexpr double PIPE_THROW_SPEED = 34.0;
constexpr double GIB_GRAVITY = 30.0;

constexpr double MOLOTOV_BIKE_STANDOFF = 15.0;
constexpr double MOLOTOV_BIKE_AHEAD = 7.0;
constexpr double MOLOTOV_BIKE_PEEL = 9.0;
constexpr double MOLOTOV_BIKE_HOLD_SECONDS = 4.0;
constexpr double MOLOTOV_BIKE_PEEL_SECONDS = 1.6;
constexpr double MOLOTOV_BIKE_TORCH_INTERVAL = 0.2;
constexpr double MOLOTOV_BIKE_RANGE_MIN = 6.0;
constexpr double MOLOTOV_BIKE_RANGE_MAX = 24.0;
constexpr double MOLOTOV_BIKE_COOLDOWN_SECONDS = 3.4;
constexpr double MOLOTOV_BIKE_LEAD_SPEED = 22.0;
constexpr double MOLOTOV_BIKE_SPREAD = 1.6;
constexpr double MOLOTOV_BIKE_BLIND_SPREAD = 9.0;
constexpr double PIPE_SMOKE_LOS_THRESHOLD = 0.25;
constexpr double PIPE_CLEAR_SPREAD = 0.04;
constexpr double PIPE_OBSCURED_SPREAD = 0.68;

constexpr double BLAST_KNOCK = 11.0;
constexpr double KNOCK_FADE = 5.0;
constexpr double BLIND_RISE = 4.0;
constexpr double BLIND_FADE = 1.3;
constexpr double REEL_FADE = 1.1;
constexpr double REEL_STEER_LOSS = 0.85;
constexpr double SPIN_FADE = 2.5;
constexpr double SWAY_ANGLE = 0.6;
constexpr double SWAY_KICK = 16.0;
constexpr double SWAY_GRIP_LOSS = 0.82;
constexpr double SWAY_FISHTAIL = 0.17;
constexpr double BIKE_SWAY_ROLL = 0.3;
constexpr double CAR_SWAY_ROLL = 0.11;

constexpr double RIDER_SEAT_X = 0.0;
constexpr double RIDER_SEAT_Y = 0.9;
constexpr double RIDER_SEAT_Z = -0.27;
constexpr double RIDER_SHOULDER_X = 0.29;
constexpr double RIDER_SHOULDER_Y = 0.5;
constexpr double RIDER_SHOULDER_Z = 0.17;
constexpr double RIDER_HIP_X = 0.25;
constexpr double RIDER_HIP_Y = -0.04;
constexpr double RIDER_HIP_Z = -0.02;

constexpr double RIDER_WIGGLE_ROLL = 0.3;
constexpr double RIDER_WIGGLE_YAW = 0.38;
constexpr double RIDER_RECOIL = -0.24;
constexpr double ARM_GRIP_YAW = 0.1;
constexpr double ARM_GRIP_PITCH = 0.48;
constexpr double ARM_GRIP_LENGTH = 1.12;
constexpr double ARM_COVER_YAW = -0.86;
constexpr double ARM_COVER_PITCH = -0.5;
constexpr double ARM_COVER_LENGTH = 0.75;
constexpr double ARM_RUB = 0.09;

constexpr double WRECK_SECONDS_SPREAD = 0.25;
constexpr double WRECK_SPIN_UP = 6.0;
constexpr double WRECK_VEER = 1.1;
constexpr double WRECK_VEER_FADE = 1.6;
constexpr double WRECK_ROLL_DRAG = 0.45;
constexpr double WRECK_SLIDE_DRAG = 1.2;
constexpr double WRECK_TILT_PER_SLIP = 0.035;
constexpr double WRECK_TILT_MAX = 0.42;
constexpr double WRECK_CRASH_SPEED = 7.0;
constexpr double WRECK_FX_INTERVAL = 0.05;
constexpr double WRECK_FUSE = 0.35;
constexpr int WRECK_FLASH_COUNT = 3;
constexpr double WRECK_FLASH_ON = 0.095;
constexpr double WRECK_FLASH_OFF = 0.080;
constexpr double WRECK_FLASH_PERIOD = WRECK_FLASH_ON + WRECK_FLASH_OFF;
constexpr double WRECK_FLASH_TOTAL = WRECK_FLASH_COUNT * WRECK_FLASH_ON + (WRECK_FLASH_COUNT - 1) * WRECK_FLASH_OFF;
constexpr double WRECK_FLASH_SCALE_POP = 0.14;
constexpr double BIKE_LAY_ANGLE = 1.38;
constexpr double BIKE_LAY_RATE = 8.0;
constexpr double BIKE_SPIN_FADE = 3.2;
constexpr double BIKE_SLIDE_DRAG = 1.5;
constexpr double BUMP_COOLDOWN = 0.5;
constexpr double BUMP_DAMAGE = 0.3;
constexpr double BUMP_SHOVE = 5.0;
constexpr double BUMP_SPIN = 5.0;

constexpr double TRACK_VISIBLE_RANGE = 95.0;
constexpr double ENEMY_TRACK_SLIP_SPEED = 3.0;
constexpr double ENEMY_TRACK_SLIP_RATIO = 0.14;
constexpr double ENEMY_TRACK_HEAVY_SLIP = 6.5;

constexpr double AKIRA_MIN_SPEED = 14.5;
constexpr double AKIRA_MIN_TURN_ERR = 1.05;
constexpr double AKIRA_VISIBLE_RANGE = 55.0;
constexpr double AKIRA_DURATION_MIN = 0.72;
constexpr double AKIRA_DURATION_MAX = 1.02;
constexpr double AKIRA_COOLDOWN_MIN = 2.6;
constexpr double AKIRA_COOLDOWN_MAX = 4.4;
constexpr double AKIRA_SLIP_ANGLE = 1.42;
constexpr double AKIRA_WHIP_RATE = 11.5;
constexpr double AKIRA_ARC_RATE = 0.72;
constexpr double AKIRA_BRAKE_DRAG = 2.05;
constexpr double AKIRA_LEAN_ANGLE = 0.92;
constexpr double AKIRA_DUST_INTERVAL = 0.045;
constexpr double AKIRA_SPARK_INTERVAL = 0.065;
constexpr double AKIRA_ABORT_SPEED = 4.5;
} // namespace

// ---------------------------------------------------------------------------
// FastEnemySpec
// ---------------------------------------------------------------------------
void FastEnemySpec::set_kind(const String &v) {
	kind = v;
	if (v == "bike") kind_code = KIND_BIKE;
	else if (v == "buggy") kind_code = KIND_BUGGY;
	else if (v == "truck") kind_code = KIND_TRUCK;
	else if (v == "interceptor") kind_code = KIND_INTERCEPTOR;
	else if (v == "rig") kind_code = KIND_RIG;
	else kind_code = KIND_OTHER;
}

#define BIND_PROP_FLOAT(Cls, Name) \
	ClassDB::bind_method(D_METHOD("set_" #Name, "v"), &Cls::set_##Name); \
	ClassDB::bind_method(D_METHOD("get_" #Name), &Cls::get_##Name); \
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, #Name), "set_" #Name, "get_" #Name);

#define BIND_PROP_INT(Cls, Name) \
	ClassDB::bind_method(D_METHOD("set_" #Name, "v"), &Cls::set_##Name); \
	ClassDB::bind_method(D_METHOD("get_" #Name), &Cls::get_##Name); \
	ADD_PROPERTY(PropertyInfo(Variant::INT, #Name), "set_" #Name, "get_" #Name);

#define BIND_PROP_BOOL(Cls, Name) \
	ClassDB::bind_method(D_METHOD("set_" #Name, "v"), &Cls::set_##Name); \
	ClassDB::bind_method(D_METHOD("get_" #Name), &Cls::get_##Name); \
	ADD_PROPERTY(PropertyInfo(Variant::BOOL, #Name), "set_" #Name, "get_" #Name);

#define BIND_PROP_STRING(Cls, Name) \
	ClassDB::bind_method(D_METHOD("set_" #Name, "v"), &Cls::set_##Name); \
	ClassDB::bind_method(D_METHOD("get_" #Name), &Cls::get_##Name); \
	ADD_PROPERTY(PropertyInfo(Variant::STRING, #Name), "set_" #Name, "get_" #Name);

void FastEnemySpec::_bind_methods() {
	BIND_PROP_STRING(FastEnemySpec, kind)
	BIND_PROP_STRING(FastEnemySpec, id)
	BIND_PROP_BOOL(FastEnemySpec, molotov)
	BIND_PROP_BOOL(FastEnemySpec, monster)
	BIND_PROP_BOOL(FastEnemySpec, fragile)
	BIND_PROP_BOOL(FastEnemySpec, recycles)
	BIND_PROP_BOOL(FastEnemySpec, anchored)
	BIND_PROP_FLOAT(FastEnemySpec, hit_scale)
	BIND_PROP_FLOAT(FastEnemySpec, radius)
	BIND_PROP_FLOAT(FastEnemySpec, hp)
	BIND_PROP_FLOAT(FastEnemySpec, speed)
	BIND_PROP_FLOAT(FastEnemySpec, accel)
	BIND_PROP_FLOAT(FastEnemySpec, turn)
	BIND_PROP_FLOAT(FastEnemySpec, grip)
	BIND_PROP_FLOAT(FastEnemySpec, damage)
	BIND_PROP_FLOAT(FastEnemySpec, scrap)
	BIND_PROP_FLOAT(FastEnemySpec, half_length)
	BIND_PROP_FLOAT(FastEnemySpec, half_width)
	BIND_PROP_FLOAT(FastEnemySpec, height)
	BIND_PROP_FLOAT(FastEnemySpec, mass)
	BIND_PROP_FLOAT(FastEnemySpec, sway)
	BIND_PROP_FLOAT(FastEnemySpec, wreck_seconds)
	BIND_PROP_FLOAT(FastEnemySpec, wreck_spin)
	BIND_PROP_FLOAT(FastEnemySpec, front_armor)
	BIND_PROP_FLOAT(FastEnemySpec, side_armor)
	BIND_PROP_FLOAT(FastEnemySpec, rear_armor)
	BIND_PROP_FLOAT(FastEnemySpec, front_bonus)
	BIND_PROP_FLOAT(FastEnemySpec, side_bonus)
	BIND_PROP_FLOAT(FastEnemySpec, rear_bonus)
	BIND_PROP_FLOAT(FastEnemySpec, ram_arc)
	ClassDB::bind_method(D_METHOD("armor_for_face", "face"), &FastEnemySpec::armor_for_face);
	ClassDB::bind_method(D_METHOD("bonus_for_face", "face"), &FastEnemySpec::bonus_for_face);
}

// ---------------------------------------------------------------------------
// FastEnemy
// ---------------------------------------------------------------------------
void FastEnemy::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_spec", "v"), &FastEnemy::set_spec);
	ClassDB::bind_method(D_METHOD("get_spec"), &FastEnemy::get_spec);
	ADD_PROPERTY(PropertyInfo(Variant::OBJECT, "spec", PROPERTY_HINT_RESOURCE_TYPE, "FastEnemySpec"), "set_spec", "get_spec");

	BIND_PROP_FLOAT(FastEnemy, x)
	BIND_PROP_FLOAT(FastEnemy, z)
	BIND_PROP_FLOAT(FastEnemy, bar_lift)
	BIND_PROP_FLOAT(FastEnemy, heading)
	BIND_PROP_FLOAT(FastEnemy, vx)
	BIND_PROP_FLOAT(FastEnemy, vz)
	BIND_PROP_FLOAT(FastEnemy, hp)
	BIND_PROP_FLOAT(FastEnemy, max_hp)
	BIND_PROP_INT(FastEnemy, life)
	BIND_PROP_FLOAT(FastEnemy, hit_cooldown)
	BIND_PROP_FLOAT(FastEnemy, blind_timer)
	BIND_PROP_FLOAT(FastEnemy, slow_timer)
	BIND_PROP_FLOAT(FastEnemy, ember_timer)
	BIND_PROP_FLOAT(FastEnemy, toxic_timer)
	BIND_PROP_FLOAT(FastEnemy, vapor_timer)
	BIND_PROP_FLOAT(FastEnemy, static_charge)
	BIND_PROP_FLOAT(FastEnemy, chill_timer)
	BIND_PROP_FLOAT(FastEnemy, chill_buildup)
	BIND_PROP_FLOAT(FastEnemy, seize_timer)
	BIND_PROP_FLOAT(FastEnemy, ferro_timer)
	BIND_PROP_FLOAT(FastEnemy, brimstone_timer)
	BIND_PROP_FLOAT(FastEnemy, phosphorus_timer)
	BIND_PROP_FLOAT(FastEnemy, phosphorus_fx_timer)
	BIND_PROP_FLOAT(FastEnemy, resin_timer)
	BIND_PROP_FLOAT(FastEnemy, mix_timer)
	BIND_PROP_FLOAT(FastEnemy, mix_drag)
	BIND_PROP_FLOAT(FastEnemy, mix_vuln)
	BIND_PROP_FLOAT(FastEnemy, mix_sway)
	BIND_PROP_FLOAT(FastEnemy, black_ice_timer)
	BIND_PROP_FLOAT(FastEnemy, pitch_timer)
	BIND_PROP_FLOAT(FastEnemy, oil_timer)
	BIND_PROP_FLOAT(FastEnemy, oil_slip)
	BIND_PROP_FLOAT(FastEnemy, oil_spin_dir)
	BIND_PROP_FLOAT(FastEnemy, burn_timer)
	BIND_PROP_FLOAT(FastEnemy, burn_fx_timer)
	BIND_PROP_FLOAT(FastEnemy, net_timer)
	BIND_PROP_FLOAT(FastEnemy, saw_cooldown)
	BIND_PROP_FLOAT(FastEnemy, flash_cooldown)
	BIND_PROP_FLOAT(FastEnemy, flinch)
	BIND_PROP_FLOAT(FastEnemy, dust_timer)
	BIND_PROP_FLOAT(FastEnemy, flank)
	BIND_PROP_FLOAT(FastEnemy, knock_x)
	BIND_PROP_FLOAT(FastEnemy, knock_z)
	BIND_PROP_FLOAT(FastEnemy, blind)
	BIND_PROP_FLOAT(FastEnemy, reel)
	BIND_PROP_FLOAT(FastEnemy, spin)
	BIND_PROP_FLOAT(FastEnemy, sway_phase)
	BIND_PROP_FLOAT(FastEnemy, sway_rate)
	BIND_PROP_FLOAT(FastEnemy, bump_cooldown)
	BIND_PROP_FLOAT(FastEnemy, wall_hit_cooldown)
	BIND_PROP_FLOAT(FastEnemy, wreck)
	BIND_PROP_FLOAT(FastEnemy, wreck_age)
	BIND_PROP_FLOAT(FastEnemy, wreck_side)
	BIND_PROP_FLOAT(FastEnemy, tilt)
	BIND_PROP_FLOAT(FastEnemy, fx_timer)
	BIND_PROP_INT(FastEnemy, ai_state)
	BIND_PROP_FLOAT(FastEnemy, ai_timer)
	BIND_PROP_FLOAT(FastEnemy, ai_side)
	BIND_PROP_INT(FastEnemy, avoid_state)
	BIND_PROP_FLOAT(FastEnemy, avoid_side)
	BIND_PROP_FLOAT(FastEnemy, avoid_timer)
	BIND_PROP_INT(FastEnemy, pipe_state)
	BIND_PROP_FLOAT(FastEnemy, pipe_timer)
	BIND_PROP_FLOAT(FastEnemy, pipe_cooldown)
	BIND_PROP_FLOAT(FastEnemy, pipe_side)
	BIND_PROP_INT(FastEnemy, akira_state)
	BIND_PROP_FLOAT(FastEnemy, akira_timer)
	BIND_PROP_FLOAT(FastEnemy, akira_duration)
	BIND_PROP_FLOAT(FastEnemy, akira_dir)
	BIND_PROP_FLOAT(FastEnemy, akira_blend)
	BIND_PROP_FLOAT(FastEnemy, akira_cooldown)
	BIND_PROP_FLOAT(FastEnemy, akira_dust_timer)
	BIND_PROP_FLOAT(FastEnemy, akira_spark_timer)
	BIND_PROP_INT(FastEnemy, avoid_phase)
	BIND_PROP_BOOL(FastEnemy, avoid_cached)
	BIND_PROP_BOOL(FastEnemy, avoid_hit)
	BIND_PROP_FLOAT(FastEnemy, avoid_delta)
	BIND_PROP_FLOAT(FastEnemy, avoid_speed)
	BIND_PROP_FLOAT(FastEnemy, avoid_bias)
	BIND_PROP_FLOAT(FastEnemy, torch_timer)
	BIND_PROP_INT(FastEnemy, mon_state)
	BIND_PROP_FLOAT(FastEnemy, mon_timer)
	BIND_PROP_FLOAT(FastEnemy, mon_cooldown)
	BIND_PROP_FLOAT(FastEnemy, mon_x)
	BIND_PROP_FLOAT(FastEnemy, mon_z)
	BIND_PROP_FLOAT(FastEnemy, mon_anim)
	BIND_PROP_FLOAT(FastEnemy, mon_phase)
	ClassDB::bind_method(D_METHOD("clear_tracks"), &FastEnemy::clear_tracks);
}

#undef BIND_PROP_FLOAT
#undef BIND_PROP_INT
#undef BIND_PROP_BOOL
#undef BIND_PROP_STRING

// ---------------------------------------------------------------------------
// FastEnemySystem
// ---------------------------------------------------------------------------
FastEnemySystem::FastEnemySystem() {
	std::memset(grid_head, -1, sizeof(grid_head));
	std::memset(grid_next, -1, sizeof(grid_next));
	std::memset(active_ptrs, 0, sizeof(active_ptrs));
}

void FastEnemySystem::setup_vehicle_batch(int slot, const RID &active_mm, const RID &wreck_mm, Object *spec_obj) {
	if (slot < 0 || slot >= MAX_BATCHES) return;
	if (slot >= vehicle_batch_count) vehicle_batch_count = slot + 1;
	active_batches[slot].init(active_mm, MAX_ENEMIES, false, false);
	wreck_batches[slot].init(wreck_mm, MAX_ENEMIES, false, true);
	FastEnemySpec *sp = Object::cast_to<FastEnemySpec>(spec_obj);
	if (sp) {
		sp->batch_slot = slot;
	}
}

void FastEnemySystem::setup_rider_batches(const RID &riders_mm, const RID &legs_mm, const RID &arms_mm,
		const RID &pipes_mm, const RID &bottles_mm) {
	riders_batch.init(riders_mm, MAX_ENEMIES, false, false);
	legs_batch.init(legs_mm, MAX_ENEMIES * 2, false, false);
	arms_batch.init(arms_mm, MAX_ENEMIES * 2, false, false);
	pipes_batch.init(pipes_mm, MAX_ENEMIES, false, false);
	bottles_batch.init(bottles_mm, MAX_ENEMIES, false, false);
}

void FastEnemySystem::set_mix_table(
		const PackedByteArray &valid,
		const PackedFloat32Array &damage_mult,
		const PackedFloat32Array &linger_mult,
		const PackedFloat32Array &blind_mult,
		const PackedFloat32Array &charge_rate_mult,
		const PackedFloat32Array &seize_rate_mult,
		const PackedFloat32Array &bonus_dps,
		const PackedByteArray &ignite,
		const PackedFloat32Array &drag_bonus,
		const PackedFloat32Array &vuln_bonus,
		const PackedFloat32Array &sway_bonus) {
	const int n = std::min(static_cast<int>(valid.size()), SMOKE_DAMAGE_KINDS);
	for (int i = 0; i < SMOKE_DAMAGE_KINDS; ++i) {
		mix_table[i] = MixInfo{};
	}
	for (int i = 0; i < n; ++i) {
		MixInfo &m = mix_table[i];
		m.valid = valid[i] != 0;
		m.damage_mult = damage_mult[i];
		m.linger_mult = linger_mult[i];
		m.blind_mult = blind_mult[i];
		m.charge_rate_mult = charge_rate_mult[i];
		m.seize_rate_mult = seize_rate_mult[i];
		m.bonus_dps = bonus_dps[i];
		m.ignite = ignite[i] != 0;
		m.drag_bonus = drag_bonus[i];
		m.vuln_bonus = vuln_bonus[i];
		m.sway_bonus = sway_bonus[i];
	}
}

void FastEnemySystem::set_view(bool active, double cx, double cz, double ux, double uz, double hu, double hv) {
	view.active = active;
	view.cx = cx;
	view.cz = cz;
	view.ux = ux;
	view.uz = uz;
	view.half_u = hu;
	view.half_v = hv;
}

void FastEnemySystem::clear_state() {
	set_active(Array());
	flashovers.clear();
	static_jolts.clear();
	shatters.clear();
	track_segments.clear();
}

int FastEnemySystem::classify_face(double nx, double nz, double fx, double fz, double rx, double rz) {
	const double fwd = nx * fx + nz * fz;
	const double side = std::abs(nx * rx + nz * rz);
	if (std::abs(fwd) >= side) {
		return fwd > 0.0 ? FastEnemySpec::FACE_FRONT : FastEnemySpec::FACE_REAR;
	}
	return FastEnemySpec::FACE_SIDE;
}

double FastEnemySystem::face_vuln(int face) {
	if (face == FastEnemySpec::FACE_SIDE) return FACE_VULN_SIDE;
	if (face == FastEnemySpec::FACE_REAR) return FACE_VULN_REAR;
	return FACE_VULN_FRONT;
}

double FastEnemySystem::enemy_solid_damage_fraction(double impact_speed) {
	if (impact_speed <= ENEMY_SOLID_MIN_SPEED) return 0.0;
	if (impact_speed <= ENEMY_SOLID_MID_SPEED) {
		return ENEMY_SOLID_MID_FRAC * (impact_speed - ENEMY_SOLID_MIN_SPEED) / (ENEMY_SOLID_MID_SPEED - ENEMY_SOLID_MIN_SPEED);
	}
	return ENEMY_SOLID_MID_FRAC + (1.0 - ENEMY_SOLID_MID_FRAC) * (impact_speed - ENEMY_SOLID_MID_SPEED) / (ENEMY_SOLID_KILL_SPEED - ENEMY_SOLID_MID_SPEED);
}

void FastEnemySystem::end_akira_slide(FastEnemy *e) {
	e->akira_state = FastEnemy::AKIRA_OFF;
	e->akira_timer = 0.0;
}

void FastEnemySystem::enter_ai(FastEnemy *e, int state) {
	e->ai_state = state;
	e->ai_timer = 0.0;
}

void FastEnemySystem::commit_avoid(FastEnemy *e, double seconds) {
	e->avoid_state = FastEnemy::AVOID_COMMITTED;
	e->avoid_timer = seconds;
}

void FastEnemySystem::tick_avoid(FastEnemy *e, double dt) {
	e->avoid_timer = maxd(0.0, e->avoid_timer - dt);
	if (e->avoid_timer <= 0.0) {
		e->avoid_state = FastEnemy::AVOID_FREE;
	}
}

void FastEnemySystem::begin_wreck(FastEnemy *e) {
	const FastEnemySpec *spec = e->spec_ptr;
	const double swing = e->spin + std::sin(e->sway_phase) * maxd(e->blind, maxd(e->reel, e->oil_slip));
	if (std::abs(swing) > 0.2) {
		e->wreck_side = sign_d(swing);
	} else {
		e->wreck_side = UtilityFunctions::randf() < 0.5 ? -1.0 : 1.0;
	}
	e->wreck = spec->wreck_seconds * (1.0 + rand_signed(WRECK_SECONDS_SPREAD));
	e->wreck_age = 0.0;
	e->fx_timer = 0.0;
	e->flinch = 1.0;
	e->net_timer = 0.0;
	end_akira_slide(e);
	e->akira_blend = 0.0;
}

void FastEnemySystem::hurt_fast(FastEnemy *e, double amount, bool is_impact) {
	if (e->net_timer > 0.0) {
		amount *= 1.0 + net_vuln;
	}
	if (e->brimstone_timer > 0.0 && brimstone_vuln > 0.0) {
		amount *= 1.0 + brimstone_vuln;
	}
	if (e->mix_timer > 0.0 && e->mix_vuln > 0.0) {
		amount *= 1.0 + e->mix_vuln;
	}
	if (is_impact && e->vapor_timer > 0.0 && vapor_vuln > 0.0) {
		amount *= 1.0 + vapor_vuln;
	}
	const double landed = mind(amount, e->hp);
	if (landed <= 0.0) {
		return;
	}
	e->hp -= amount;
	if (e->seize_timer > 0.0 && shatter_damage > 0.0 && (amount >= 20.0 || e->hp <= 0.0)) {
		e->seize_timer = 0.0;
		shatters.append(Vector2(static_cast<real_t>(e->x), static_cast<real_t>(e->z)));
	}
}

void FastEnemySystem::hurt_enemy(Object *enemy_obj, double amount, bool is_impact) {
	FastEnemy *e = Object::cast_to<FastEnemy>(enemy_obj);
	if (e) hurt_fast(e, amount, is_impact);
}

bool FastEnemySystem::snare_fast(FastEnemy *e, double duration, bool initial_impact) {
	if (duration <= 0.0 || e->life != FastEnemy::LIFE_ACTIVE) {
		return false;
	}
	const bool was_free = e->net_timer <= 0.0;
	e->net_timer = maxd(e->net_timer, duration);
	end_akira_slide(e);
	if (initial_impact || was_free) {
		e->vx *= 0.25;
		e->vz *= 0.25;
		e->spin *= 0.25;
		e->flinch = maxd(e->flinch, 0.75);
		return true;
	}
	return false;
}

void FastEnemySystem::ignite_fast(FastEnemy *e, double duration) {
	if (duration <= 0.0 || e->life != FastEnemy::LIFE_ACTIVE) return;
	e->burn_timer = maxd(e->burn_timer, duration);
}

void FastEnemySystem::stagger_fast(FastEnemy *e, double strength) {
	e->reel = maxd(e->reel, strength);
	e->vx *= 1.0 - 0.5 * strength;
	e->vz *= 1.0 - 0.5 * strength;
	e->flinch = 1.0;
	end_akira_slide(e);
}

void FastEnemySystem::set_active(const Array &active) {
	grid_valid = false;
	sync_active_cache(active);
}

void FastEnemySystem::refresh_active() {
	// Script can replace an element or clear its spec without resizing.
	sync_active_cache(active_source);
}

void FastEnemySystem::sync_active_cache(const Array &active) {
	if (&active != &active_source) active_source = active;
	FastEnemy *next[MAX_ENEMIES];
	int n = active.size() <= MAX_ENEMIES ? int(active.size()) : 0;
	bool changed = n != active_count;
	for (int i = 0; i < n; ++i) {
		Object *obj = active[i].get_type() == Variant::OBJECT ? static_cast<Object *>(active[i]) : nullptr;
		next[i] = obj == active_ptrs[i] ? active_ptrs[i] : Object::cast_to<FastEnemy>(obj);
		if (!next[i] || !next[i]->spec_ptr) {
			// Reject the entire snapshot. Skipping a slot would shift every
			// subsequent index returned to the caller.
			n = 0;
			changed = true;
			break;
		}
		changed |= next[i] != active_ptrs[i];
	}
	if (!changed) return;
	grid_valid = false;
	for (int i = 0; i < std::max(active_count, n); ++i) {
		FastEnemy *e = i < n ? next[i] : nullptr;
		if (active_ptrs[i] != e) {
			active_refs[i] = Ref<FastEnemy>(e);
			active_ptrs[i] = e;
		}
	}
	active_count = n;
}

void FastEnemySystem::rebuild_grid_from_cache(double center_x, double center_z) {
	std::memset(grid_head, -1, sizeof(grid_head));
	grid_ox = static_cast<int>(std::floor(center_x / GRID_CELL)) - GRID_HALF;
	grid_oz = static_cast<int>(std::floor(center_z / GRID_CELL)) - GRID_HALF;
	grid_max_radius = 0.0;
	for (int i = 0; i < active_count; ++i) {
		FastEnemy *e = active_ptrs[i];
		int gx = static_cast<int>(std::floor(e->x / GRID_CELL)) - grid_ox;
		int gz = static_cast<int>(std::floor(e->z / GRID_CELL)) - grid_oz;
		if (gx < 0) gx = 0; else if (gx >= GRID_SPAN) gx = GRID_SPAN - 1;
		if (gz < 0) gz = 0; else if (gz >= GRID_SPAN) gz = GRID_SPAN - 1;
		const int cell = gz * GRID_SPAN + gx;
		grid_next[i] = grid_head[cell];
		grid_head[cell] = i;
		const double r = e->spec_ptr->radius;
		if (r > grid_max_radius) grid_max_radius = r;
	}
	grid_valid = true;
}

void FastEnemySystem::ensure_grid(const Array &active, double center_x, double center_z) {
	sync_active_cache(active);
	if (!grid_valid) {
		rebuild_grid_from_cache(center_x, center_z);
	}
}

FastEnemy *FastEnemySystem::first_within_fast(double x, double z, double pad) {
	if (active_count <= 0) return nullptr;
	const double reach_pad = pad + grid_max_radius + GRID_SLACK;
	int min_x = static_cast<int>(std::floor((x - reach_pad) / GRID_CELL)) - grid_ox;
	int max_x = static_cast<int>(std::floor((x + reach_pad) / GRID_CELL)) - grid_ox;
	int min_z = static_cast<int>(std::floor((z - reach_pad) / GRID_CELL)) - grid_oz;
	int max_z = static_cast<int>(std::floor((z + reach_pad) / GRID_CELL)) - grid_oz;
	if (min_x < 0) min_x = 0; else if (min_x >= GRID_SPAN) min_x = GRID_SPAN - 1;
	if (max_x < 0) max_x = 0; else if (max_x >= GRID_SPAN) max_x = GRID_SPAN - 1;
	if (min_z < 0) min_z = 0; else if (min_z >= GRID_SPAN) min_z = GRID_SPAN - 1;
	if (max_z < 0) max_z = 0; else if (max_z >= GRID_SPAN) max_z = GRID_SPAN - 1;

	int best_idx = active_count;
	for (int gz = min_z; gz <= max_z; ++gz) {
		const int row = gz * GRID_SPAN;
		for (int gx = min_x; gx <= max_x; ++gx) {
			int idx = grid_head[row + gx];
			while (idx >= 0) {
				if (idx < best_idx) {
					FastEnemy *e = active_ptrs[idx];
					const double reach = e->spec_ptr->radius + pad;
					const double dx = e->x - x;
					const double dz = e->z - z;
					if (dx * dx + dz * dz <= reach * reach) {
						best_idx = idx;
					}
				}
				idx = grid_next[idx];
			}
		}
	}
	return best_idx < active_count ? active_ptrs[best_idx] : nullptr;
}

void FastEnemySystem::all_within_fast(double x, double z, double pad, std::vector<FastEnemy *> &out) {
	out.clear();
	if (active_count <= 0) return;
	const double reach_pad = pad + grid_max_radius + GRID_SLACK;
	int min_x = static_cast<int>(std::floor((x - reach_pad) / GRID_CELL)) - grid_ox;
	int max_x = static_cast<int>(std::floor((x + reach_pad) / GRID_CELL)) - grid_ox;
	int min_z = static_cast<int>(std::floor((z - reach_pad) / GRID_CELL)) - grid_oz;
	int max_z = static_cast<int>(std::floor((z + reach_pad) / GRID_CELL)) - grid_oz;
	if (min_x < 0) min_x = 0; else if (min_x >= GRID_SPAN) min_x = GRID_SPAN - 1;
	if (max_x < 0) max_x = 0; else if (max_x >= GRID_SPAN) max_x = GRID_SPAN - 1;
	if (min_z < 0) min_z = 0; else if (min_z >= GRID_SPAN) min_z = GRID_SPAN - 1;
	if (max_z < 0) max_z = 0; else if (max_z >= GRID_SPAN) max_z = GRID_SPAN - 1;

	int near_idx[MAX_ENEMIES];
	int near_n = 0;
	for (int gz = min_z; gz <= max_z; ++gz) {
		const int row = gz * GRID_SPAN;
		for (int gx = min_x; gx <= max_x; ++gx) {
			int idx = grid_head[row + gx];
			while (idx >= 0) {
				FastEnemy *e = active_ptrs[idx];
				const double reach = e->spec_ptr->radius + pad;
				const double dx = e->x - x;
				const double dz = e->z - z;
				if (dx * dx + dz * dz <= reach * reach) {
					near_idx[near_n++] = idx;
				}
				idx = grid_next[idx];
			}
		}
	}
	if (near_n > 1) {
		std::sort(near_idx, near_idx + near_n);
	}
	out.reserve(near_n);
	for (int i = 0; i < near_n; ++i) {
		out.push_back(active_ptrs[near_idx[i]]);
	}
}

FastEnemy *FastEnemySystem::nearest_ferro_fast(double x, double z, double max_dist, FastEnemy *exclude) {
	if (active_count <= 0) return nullptr;
	const double reach_pad = max_dist + GRID_SLACK;
	int min_x = static_cast<int>(std::floor((x - reach_pad) / GRID_CELL)) - grid_ox;
	int max_x = static_cast<int>(std::floor((x + reach_pad) / GRID_CELL)) - grid_ox;
	int min_z = static_cast<int>(std::floor((z - reach_pad) / GRID_CELL)) - grid_oz;
	int max_z = static_cast<int>(std::floor((z + reach_pad) / GRID_CELL)) - grid_oz;
	if (min_x < 0) min_x = 0; else if (min_x >= GRID_SPAN) min_x = GRID_SPAN - 1;
	if (max_x < 0) max_x = 0; else if (max_x >= GRID_SPAN) max_x = GRID_SPAN - 1;
	if (min_z < 0) min_z = 0; else if (min_z >= GRID_SPAN) min_z = GRID_SPAN - 1;
	if (max_z < 0) max_z = 0; else if (max_z >= GRID_SPAN) max_z = GRID_SPAN - 1;

	FastEnemy *best = nullptr;
	double best_sq = max_dist * max_dist;
	int best_idx = active_count;
	for (int gz = min_z; gz <= max_z; ++gz) {
		const int row = gz * GRID_SPAN;
		for (int gx = min_x; gx <= max_x; ++gx) {
			int idx = grid_head[row + gx];
			while (idx >= 0) {
				FastEnemy *e = active_ptrs[idx];
				if (e->ferro_timer > 0.0 && e != exclude) {
					const double dx = e->x - x;
					const double dz = e->z - z;
					const double d_sq = dx * dx + dz * dz;
					if (d_sq < best_sq || (d_sq == best_sq && idx < best_idx)) {
						best_sq = d_sq;
						best = e;
						best_idx = idx;
					}
				}
				idx = grid_next[idx];
			}
		}
	}
	return best;
}

Variant FastEnemySystem::first_within(const Array &active, double x, double z, double pad) {
	if (active.is_empty()) return Variant();
	ensure_grid(active, x, z);
	FastEnemy *e = first_within_fast(x, z, pad);
	return e ? Variant(e) : Variant();
}

Array FastEnemySystem::all_within(const Array &active, double x, double z, double pad) {
	Array out;
	if (active.is_empty()) return out;
	ensure_grid(active, x, z);
	std::vector<FastEnemy *> hits;
	all_within_fast(x, z, pad, hits);
	out.resize(static_cast<int>(hits.size()));
	for (size_t i = 0; i < hits.size(); ++i) {
		out[static_cast<int>(i)] = hits[i];
	}
	return out;
}

// all_within_fast walks a padded square of 4 m cells and sorts matches.
// A 15 m blast (+ 4.2 m max radius + 2 m slack) visits 121-144 cells
// before following links. With ~100 enemies scan the cached grid pointers
// directly, in active order, avoiding both Variant casts and a second pass.
void FastEnemySystem::hurt_area(const Array &active, double x, double z, double radius, double damage) {
	const int n = active.size();
	const bool cached = n <= MAX_ENEMIES && UtilityFunctions::is_same(active_source, active);
	if (cached) {
		refresh_active();
		if (active_count != n) return;
	}
	for (int i = 0; i < n; ++i) {
		FastEnemy *e = cached ? active_ptrs[i] : Object::cast_to<FastEnemy>(static_cast<Object *>(active[i]));
		if (!e || !e->spec_ptr) continue;
		const double reach = radius + e->spec_ptr->radius;
		const double dx = e->x - x;
		const double dz = e->z - z;
		const double dist_sq = dx * dx + dz * dz;
		if (dist_sq > reach * reach) continue;
		hurt_fast(e, damage, true);
		e->flinch = 1.0;
		double dist = std::sqrt(dist_sq);
		if (dist < 0.001) dist = 1.0;
		double knock = BLAST_KNOCK * (1.0 - (0.6 * dist) / reach);
		if (e->ferro_timer > 0.0) knock *= 1.45;
		e->knock_x = (dx / dist) * knock;
		e->knock_z = (dz / dist) * knock;
	}
}

void FastEnemySystem::ignite_area(const Array &active, double x, double z, double radius, double duration) {
	if (duration <= 0.0) return;
	const int n = active.size();
	const bool cached = n <= MAX_ENEMIES && UtilityFunctions::is_same(active_source, active);
	if (cached) {
		refresh_active();
		if (active_count != n) return;
	}
	for (int i = 0; i < n; ++i) {
		FastEnemy *e = cached ? active_ptrs[i] : Object::cast_to<FastEnemy>(static_cast<Object *>(active[i]));
		if (!e || !e->spec_ptr) continue;
		const double reach = radius + e->spec_ptr->radius;
		const double dx = e->x - x;
		const double dz = e->z - z;
		if (dx * dx + dz * dz <= reach * reach) {
			ignite_fast(e, duration);
		}
	}
}

int FastEnemySystem::snare_area(const Array &active, double x, double z, double radius, double duration, bool initial_impact) {
	if (duration <= 0.0) return 0;
	int caught = 0;
	const int n = active.size();
	for (int i = 0; i < n; ++i) {
		FastEnemy *e = Object::cast_to<FastEnemy>(static_cast<Object *>(active[i]));
		const double reach = radius + e->spec_ptr->radius;
		const double dx = e->x - x;
		const double dz = e->z - z;
		if (dx * dx + dz * dz > reach * reach) continue;
		if (snare_fast(e, duration, initial_impact)) caught++;
	}
	return caught;
}

void FastEnemySystem::sweep_dead(Array active, Array wrecks, const Callable &on_wreck, const Callable &on_kill) {
	for (int i = static_cast<int>(active.size()) - 1; i >= 0; --i) {
		Variant v = active[i];
		FastEnemy *e = Object::cast_to<FastEnemy>(static_cast<Object *>(v));
		if (e->hp > 0.0) continue;
		const int last = static_cast<int>(active.size()) - 1;
		active[i] = active[last];
		active.pop_back();
		invalidate_grid();
		if (e->spec_ptr->monster || (e->blind_timer <= 0.0 && e->oil_slip < 0.4)) {
			e->life = FastEnemy::LIFE_GONE;
			if (on_kill.is_valid()) on_kill.call(v);
			continue;
		}
		e->life = FastEnemy::LIFE_WRECK;
		begin_wreck(e);
		wrecks.append(v);
		if (on_wreck.is_valid()) on_wreck.call(v);
	}
}

void FastEnemySystem::_steer_car(FastEnemy *e, double dt, const CarState &car, const FastEnemyStats &st, const FastWorld *world) {
	const FastEnemySpec *spec = e->spec_ptr;
	e->ai_timer += dt;

	const double pfx = std::sin(car.heading);
	const double pfz = std::cos(car.heading);
	const double prx = pfz;
	const double prz = -pfx;

	const double rel_x = e->x - car.x;
	const double rel_z = e->z - car.z;
	const double distance = std::sqrt(rel_x * rel_x + rel_z * rel_z) + 0.001;
	const double along = rel_x * pfx + rel_z * pfz;
	const double across = rel_x * prx + rel_z * prz;
	const double arc = spec->ram_arc;

	const double lead = clampd(distance / maxd(14.0, spec->speed), 0.08, 0.75);
	const double pred_x = car.x + car.vx * lead;
	const double pred_z = car.z + car.vz * lead;

	double target_x = pred_x;
	double target_z = pred_z;
	double speed_mult = 1.0;

	if (e->ai_state == FastEnemy::AI_SETUP) {
		if (std::abs(across) > 3.5) {
			e->ai_side = sign_d(across);
		}
		const double stage_out = arc * 0.95;
		const double stage_ahead = arc * 0.45;
		target_x = pred_x + prx * (e->ai_side * stage_out) + pfx * stage_ahead;
		target_z = pred_z + prz * (e->ai_side * stage_out) + pfz * stage_ahead;

		const bool in_flank_band = std::abs(across) > 5.0 && std::abs(along) < arc * 1.15 && distance < arc * 1.65;
		const double to_player_x = -rel_x / distance;
		const double to_player_z = -rel_z / distance;
		const double fx = std::sin(e->heading);
		const double fz = std::cos(e->heading);
		const double facing_player = fx * to_player_x + fz * to_player_z;
		if ((in_flank_band && facing_player > 0.25) || (distance < arc * 1.1 && e->ai_timer > 1.2) || e->ai_timer > 4.5) {
			enter_ai(e, FastEnemy::AI_CHARGE);
		}
	} else if (e->ai_state == FastEnemy::AI_CHARGE) {
		const double charge_lead = clampd(distance / maxd(16.0, spec->speed * 1.1), 0.04, 0.55);
		target_x = car.x + car.vx * charge_lead;
		target_z = car.z + car.vz * charge_lead;
		speed_mult = 1.12;

		const double fx = std::sin(e->heading);
		const double fz = std::cos(e->heading);
		const bool passed = ((-rel_x) * fx + (-rel_z) * fz) < -2.5 && distance < arc;
		if (passed || e->ai_timer > 3.2) {
			enter_ai(e, FastEnemy::AI_RECOVER);
		}
	} else {
		const double recover_time = 1.1 + (arc - 12.0) * 0.045;
		const double out_x = rel_x / distance;
		const double out_z = rel_z / distance;
		const double fx = std::sin(e->heading);
		const double fz = std::cos(e->heading);
		target_x = e->x + (out_x * 0.75 + fx * 0.65) * arc;
		target_z = e->z + (out_z * 0.75 + fz * 0.65) * arc;
		if (e->ai_timer >= recover_time || distance > arc * 1.45) {
			enter_ai(e, FastEnemy::AI_SETUP);
			if (std::abs(across) > 2.5) {
				e->ai_side = sign_d(across);
			} else {
				e->ai_side = -e->ai_side;
			}
		}
	}

	_drive_toward(e, dt, target_x, target_z, st, world, speed_mult, e->ai_state == FastEnemy::AI_CHARGE);
}

void FastEnemySystem::_begin_akira_slide(FastEnemy *e, double dir, const Callable &on_akira) {
	e->akira_dir = dir >= 0.0 ? 1.0 : -1.0;
	e->akira_duration = UtilityFunctions::randf_range(AKIRA_DURATION_MIN, AKIRA_DURATION_MAX);
	e->akira_state = FastEnemy::AKIRA_SLIDING;
	e->akira_timer = e->akira_duration;
	e->akira_cooldown = UtilityFunctions::randf_range(AKIRA_COOLDOWN_MIN, AKIRA_COOLDOWN_MAX);
	e->akira_dust_timer = 0.0;
	e->akira_spark_timer = 0.0;
	if (on_akira.is_valid()) {
		on_akira.call(e);
	}
}

void FastEnemySystem::_step_akira_slide(FastEnemy *e, double dt, const FastEnemyStats &st) {
	const double spd = std::sqrt(e->vx * e->vx + e->vz * e->vz);
	if (e->blind >= BLIND_SLIDE_ABORT || e->reel >= REEL_SLIDE_ABORT || e->oil_slip >= OIL_SLIDE_ABORT || spd < AKIRA_ABORT_SPEED) {
		end_akira_slide(e);
		return;
	}
	e->akira_timer = maxd(0.0, e->akira_timer - dt);
	if (e->akira_timer <= 0.0) {
		e->akira_state = FastEnemy::AKIRA_OFF;
	}
	const double prog = 1.0 - e->akira_timer / maxd(0.01, e->akira_duration);
	double vel_angle = std::atan2(e->vx, e->vz);
	const double arc_delta = e->akira_dir * AKIRA_ARC_RATE * (1.0 - 0.35 * prog) * dt;
	vel_angle += arc_delta;

	const double drag = AKIRA_BRAKE_DRAG * (e->slow_timer > 0.0 ? 1.15 : 1.0);
	const double new_spd = spd * std::exp(-drag * dt);
	e->vx = std::sin(vel_angle) * new_spd;
	e->vz = std::cos(vel_angle) * new_spd;

	const double target_slip = AKIRA_SLIP_ANGLE * (prog < AKIRA_EXIT_AT ? 1.0 : lerpd(1.0, 0.25, (prog - AKIRA_EXIT_AT) / AKIRA_EXIT_SPAN));
	const double target_heading = vel_angle + e->akira_dir * target_slip;
	const double h_err = wrap_angle(target_heading - e->heading);
	e->heading += clampd(h_err, -AKIRA_WHIP_RATE * dt, AKIRA_WHIP_RATE * dt);

	if (prog > AKIRA_EXIT_AT) {
		double exit_push = ((prog - AKIRA_EXIT_AT) / AKIRA_EXIT_SPAN) * e->spec_ptr->accel * 1.15 * dt;
		if (e->slow_timer > 0.0) {
			exit_push *= 1.0 - st.ash_slow;
		}
		e->vx += std::sin(e->heading) * exit_push;
		e->vz += std::cos(e->heading) * exit_push;
	}
}

void FastEnemySystem::_steer_bike(FastEnemy *e, double dt, const CarState &car, const FastEnemyStats &st,
		const FastWorld *world, const Callable &on_akira) {
	const FastEnemySpec *spec = e->spec_ptr;
	e->ai_timer += dt;

	if (e->akira_state == FastEnemy::AKIRA_SLIDING) {
		const double spd = std::sqrt(e->vx * e->vx + e->vz * e->vz);
		if (spd > 4.0 && e->blind < BLIND_SLIDE_UNSIGHTED && world) {
			const double vel_angle = std::atan2(e->vx, e->vz);
			double ah, aspd, abias;
			bool avoiding = false;
			world->steer_around_obstacles_fast(e->x, e->z, vel_angle, vel_angle, spec->radius,
					spd, spec->mass, spec->turn, 10.0, e->avoid_side, ah, aspd, abias, avoiding);
			if (avoiding) {
				end_akira_slide(e);
			}
		}
		if (e->akira_state == FastEnemy::AKIRA_SLIDING) {
			_step_akira_slide(e, dt, st);
			return;
		}
	}

	const double pfx = std::sin(car.heading);
	const double pfz = std::cos(car.heading);
	const double prx = pfz;
	const double prz = -pfx;

	const double rel_x = e->x - car.x;
	const double rel_z = e->z - car.z;
	const double distance = std::sqrt(rel_x * rel_x + rel_z * rel_z) + 0.001;
	const double along = rel_x * pfx + rel_z * pfz;
	const double across = rel_x * prx + rel_z * prz;

	const double lead = clampd(distance / maxd(16.0, spec->speed), 0.05, 0.55);
	const double pred_x = car.x + car.vx * lead;
	const double pred_z = car.z + car.vz * lead;

	double target_x = pred_x;
	double target_z = pred_z;
	double speed_mult = 1.0;
	bool just_peeled = false;

	if (e->ai_state == FastEnemy::AI_SETUP) {
		if (std::abs(across) > 2.5) {
			e->ai_side = sign_d(across);
		}
		if (spec->molotov) {
			target_x = pred_x + prx * (e->ai_side * MOLOTOV_BIKE_STANDOFF) + pfx * MOLOTOV_BIKE_AHEAD;
			target_z = pred_z + prz * (e->ai_side * MOLOTOV_BIKE_STANDOFF) + pfz * MOLOTOV_BIKE_AHEAD;
			if (distance < MOLOTOV_BIKE_RANGE_MAX - 2.0 || e->ai_timer > 3.5) {
				enter_ai(e, FastEnemy::AI_CHARGE);
			}
		} else {
			target_x = pred_x + prx * (e->ai_side * 7.5) - pfx * 5.5;
			target_z = pred_z + prz * (e->ai_side * 7.5) - pfz * 5.5;
			if (distance < 16.5 || e->ai_timer > 3.5) {
				enter_ai(e, FastEnemy::AI_CHARGE);
			}
		}
	} else if (e->ai_state == FastEnemy::AI_CHARGE) {
		if (spec->molotov) {
			target_x = pred_x + prx * (e->ai_side * MOLOTOV_BIKE_STANDOFF) + pfx * (MOLOTOV_BIKE_AHEAD + 3.0);
			target_z = pred_z + prz * (e->ai_side * MOLOTOV_BIKE_STANDOFF) + pfz * (MOLOTOV_BIKE_AHEAD + 3.0);
			speed_mult = clampd(maxd(spec->speed * 0.85, car.speed + 3.0) / spec->speed, 0.8, 1.12);
			if (e->ai_timer > MOLOTOV_BIKE_HOLD_SECONDS) {
				enter_ai(e, FastEnemy::AI_RECOVER);
				just_peeled = true;
			}
		} else {
			target_x = pred_x + prx * (e->ai_side * PIPE_PASS_OFFSET) + pfx * 6.0;
			target_z = pred_z + prz * (e->ai_side * PIPE_PASS_OFFSET) + pfz * 6.0;
			const double desired_spd = maxd(spec->speed * 0.9, car.speed + 6.0);
			speed_mult = clampd(desired_spd / spec->speed, 0.8, 1.12);
			if (along > 6.5 || e->ai_timer > 2.8) {
				enter_ai(e, FastEnemy::AI_RECOVER);
				just_peeled = true;
			}
		}
	} else {
		if (e->ai_timer <= dt * 1.6) {
			just_peeled = true;
		}
		if (spec->molotov) {
			const double peel = MOLOTOV_BIKE_STANDOFF + MOLOTOV_BIKE_PEEL;
			target_x = car.x + prx * (e->ai_side * peel) + pfx * MOLOTOV_BIKE_AHEAD;
			target_z = car.z + prz * (e->ai_side * peel) + pfz * MOLOTOV_BIKE_AHEAD;
			if (e->ai_timer >= MOLOTOV_BIKE_PEEL_SECONDS) {
				enter_ai(e, FastEnemy::AI_SETUP);
			}
		} else {
			target_x = car.x + prx * (e->ai_side * 15.0) + pfx * 11.0;
			target_z = car.z + prz * (e->ai_side * 15.0) + pfz * 11.0;
			if (e->ai_timer >= 1.45 || distance > 16.5) {
				enter_ai(e, FastEnemy::AI_SETUP);
				if (UtilityFunctions::randf() < 0.35) {
					e->ai_side = -e->ai_side;
				}
			}
		}
	}

	if (along > 0.5 && along < 12.5 && std::abs(across) < 4.2) {
		const double dodge_side = std::abs(across) > 0.4 ? sign_d(across) : e->ai_side;
		target_x += prx * (dodge_side * 10.0);
		target_z += prz * (dodge_side * 10.0);
	}

	if (e->akira_cooldown <= 0.0 && e->avoid_state == FastEnemy::AVOID_FREE && e->blind < BLIND_NO_AKIRA
			&& e->reel < REEL_NO_AKIRA && e->oil_slip < OIL_NO_AKIRA && e->pipe_state != FastEnemy::PIPE_WINDUP
			&& distance < AKIRA_VISIBLE_RANGE) {
		const double spd = std::sqrt(e->vx * e->vx + e->vz * e->vz);
		if (spd >= AKIRA_MIN_SPEED) {
			const double vel_angle = std::atan2(e->vx, e->vz);
			const double desired = std::atan2(target_x - e->x, target_z - e->z);
			const double turn_err = wrap_angle(desired - vel_angle);
			const bool can_slide = std::abs(turn_err) >= AKIRA_MIN_TURN_ERR || (just_peeled && spd >= 16.0 && UtilityFunctions::randf() < 0.62);
			if (can_slide) {
				double ah, aspd, abias;
				bool avoiding = false;
				if (world) {
					world->steer_around_obstacles_fast(e->x, e->z, vel_angle, vel_angle, spec->radius,
							spd, spec->mass, spec->turn, 12.0, 0.0, ah, aspd, abias, avoiding);
				}
				if (!avoiding) {
					if (std::abs(turn_err) >= AKIRA_MIN_TURN_ERR) {
						_begin_akira_slide(e, sign_d(turn_err), on_akira);
					} else {
						const double peel_dir = (distance < 8.5 && along > 0.0) ? e->ai_side
							: (std::abs(turn_err) > 0.25 ? sign_d(turn_err) : e->ai_side);
						_begin_akira_slide(e, peel_dir, on_akira);
					}
					_step_akira_slide(e, dt, st);
					return;
				}
			}
		}
	}

	_drive_toward(e, dt, target_x, target_z, st, world, speed_mult, false);
}

void FastEnemySystem::configure_bombers(const Dictionary &fuse_by_id, double prime_range, double hurt_frac,
		double prime_speed_mult, const Callable &on_fx) {
	bomber_fuses = fuse_by_id;
	bomber_range = prime_range;
	bomber_hurt_frac = hurt_frac;
	bomber_speed_mult = prime_speed_mult;
	bomber_fx = on_fx;
}

void FastEnemySystem::drive_toward_one(Ref<FastEnemy> e, double tx, double tz, double desired_dist, double dt,
		Object *world_fast_obj, double speed_mult, double coolant_chill, double oil_slip) {
	if (e.is_null() || !e->spec_ptr) return;
	FastEnemyStats st;
	st.coolant_chill = coolant_chill;
	st.oil_slip = oil_slip;
	_drive_toward(e.ptr(), dt, tx, tz, st, Object::cast_to<FastWorld>(world_fast_obj),
			speed_mult, false, true, desired_dist);
}

void FastEnemySystem::_steer_bomber(FastEnemy *e, double dt, const CarState &car, const FastEnemyStats &st,
		const FastWorld *world, double fuse) {
#ifdef __clang__
#pragma clang fp contract(off)
#endif
	constexpr int CHASE = 0, PRIMED = 1, DETONATE = 10;
	const bool frozen = e->seize_timer > 0;
	if (e->mon_state == CHASE) {
		const double dx = car.x - e->x, dz = car.z - e->z;
		const double dist = std::sqrt(dx * dx + dz * dz) + 0.001;
		e->mon_phase += dt * 5;
		const bool hurt = bomber_hurt_frac > 0 && e->hp <= e->max_hp * bomber_hurt_frac
				&& dist <= maxd(22, bomber_range * 1.9);
		if (!frozen && (dist <= bomber_range || e->burn_timer > 0 || hurt)) {
			e->mon_state = PRIMED;
			e->mon_timer = fuse;
			if (bomber_fx.is_valid()) bomber_fx.call("prime", e->x, e->z, 1.0);
		}
		const double lead = clampd(dist / maxd(14, e->spec_ptr->speed), 0.05, 0.55);
		_drive_toward(e, dt, car.x + car.vx * lead, car.z + car.vz * lead, st, world, 1, false, true);
		return;
	}
	fuse = maxd(0.15, fuse);
	e->mon_timer = mind(e->mon_timer, fuse);
	if (!frozen) e->mon_timer -= dt;
	e->mon_phase += dt * (10 + 18 * e->mon_anim);
	e->mon_anim = clampd(1 - e->mon_timer / fuse, 0, 1);
	if (e->mon_timer <= 0) {
		e->mon_state = DETONATE;
		return;
	}
	double tx = car.x + car.vx * 0.2, tz = car.z + car.vz * 0.2;
	if (e->blind >= BLIND_WILD_THROW) {
		const double wild = e->heading + std::sin(e->sway_phase * 1.4) * 1.15;
		tx = e->x + std::sin(wild) * 20;
		tz = e->z + std::cos(wild) * 20;
	}
	_drive_toward(e, dt, tx, tz, st, world, bomber_speed_mult, false, true);
}

void FastEnemySystem::_drive_toward(FastEnemy *e, double dt, double target_x, double target_z,
		const FastEnemyStats &st, const FastWorld *world, double speed_mult, bool charging_target,
		bool special, double desired_dist) {
	const FastEnemySpec *spec = e->spec_ptr;
	const SteeringMath madd{special};
	const double loose = maxd(e->blind, e->reel) * spec->sway;
	const double tdx = target_x - e->x;
	const double tdz = target_z - e->z;
	const double target_dist = std::sqrt(tdx * tdx + tdz * tdz);
	double base_desired = std::atan2(tdx, tdz);
	double avoid_speed = 1.0;
	bool is_avoiding = false;

	const double sight = clampd(madd(-e->blind, BLIND_SIGHT_LOSS, 1.0), 0.0, 1.0);
	if (sight > SIGHT_MIN) {
		const double cur_spd = std::sqrt(madd(e->vx, e->vx, e->vz * e->vz));
		const double look_cap = charging_target ? (target_dist + 1.0) : desired_dist;
		if (!e->avoid_cached || ((e->avoid_phase + frame) & 1) == 0) {
			const double prev_side = e->avoid_state == FastEnemy::AVOID_COMMITTED ? e->avoid_side : 0.0;
			double ah = base_desired, aspd = 1.0, abias = prev_side;
			bool ahit = false;
			if (world) {
				world->steer_around_obstacles_fast(
					e->x, e->z, e->heading, base_desired, spec->radius,
					maxd(cur_spd, spec->speed * 0.6), spec->mass, spec->turn,
					look_cap, prev_side, ah, aspd, abias, ahit, special
				);
			}
			e->avoid_cached = true;
			e->avoid_hit = ahit;
			e->avoid_delta = wrap_angle(ah - base_desired);
			e->avoid_speed = aspd;
			e->avoid_bias = abias;
		}
		if (e->avoid_hit) {
			is_avoiding = true;
			base_desired = wrap_angle(madd(e->avoid_delta, sight, base_desired));
			avoid_speed = lerpd(1.0, e->avoid_speed, sight);
			e->avoid_side = e->avoid_bias;
			commit_avoid(e, AVOID_SIGHT_SECONDS);
		} else {
			tick_avoid(e, dt);
			if (e->avoid_state == FastEnemy::AVOID_FREE) {
				e->avoid_side = 0.0;
			}
		}
	} else {
		tick_avoid(e, dt);
		e->avoid_cached = false;
	}

	double desired = madd(std::sin(e->sway_phase) * SWAY_ANGLE, loose, base_desired);
	if (!special && e->brimstone_timer > 0.0 && st.brimstone_sway > 0.0) {
		desired += std::sin(e->sway_phase * 1.9) * 0.42 * st.brimstone_sway;
	}
	if (e->mix_timer > 0.0 && (special || e->mix_sway > 0.0)) {
		desired = madd(std::sin(e->sway_phase * 2.3) * 0.36, e->mix_sway, desired);
	}
	const double err = wrap_angle(desired - e->heading);
	const double turn_boost = (is_avoiding && sight > SIGHT_SHARP) ? 1.25 : 1.0;
	const double chill_factor = e->chill_timer > 0.0 ? (1.0 - st.coolant_chill) : 1.0;
	const double turn = e->seize_timer > 0.0 ? 0.0
		: spec->turn * turn_boost * dt * madd(-REEL_STEER_LOSS, e->reel, 1.0) * madd(-0.55, e->oil_slip, 1.0) * chill_factor;
	e->heading += clampd(err, -turn, turn);

	const double fx = std::sin(e->heading);
	const double fz = std::cos(e->heading);
	double cap = spec->speed * speed_mult * avoid_speed;
	if (e->blind_timer > 0.0) cap *= BLINDED_SPEED_FACTOR;
	if (!special && e->slow_timer > 0.0) cap *= 1.0 - st.ash_slow;
	if (!special && e->ferro_timer > 0.0) cap *= 1.0 - st.ferro_drag;
	if (e->mix_timer > 0.0 && e->mix_drag > 0.0) cap *= 1.0 - mind(0.45, e->mix_drag);
	if (e->pitch_timer > 0.0) cap *= 0.45;
	if (std::abs(err) > 1.2) cap *= 0.65;

	double eff_accel = spec->accel * madd(-OIL_ACCEL_LOSS, e->oil_slip, 1.0) * chill_factor;
	if (!special && e->vapor_timer > 0.0) eff_accel *= 0.75;
	if (!special && e->resin_timer > 0.0) eff_accel *= 1.0 - st.resin_drag;
	if (e->seize_timer > 0.0) eff_accel *= 0.15;

	const double forward = move_toward_d(madd(e->vx, fx, e->vz * fz), cap, eff_accel * dt);
	const double oil_grip_loss = !special && e->black_ice_timer > 0.0 ? 0.96 : maxd(st.oil_slip, 0.8) * e->oil_slip;
	const double grip = spec->grip * madd(-SWAY_GRIP_LOSS, loose, 1.0) * (1.0 - oil_grip_loss);
	const double oil_kick = e->oil_spin_dir * OIL_SIDE_KICK * e->oil_slip * (madd(0.6, spec->sway, 0.4));
	const double sway_kick = std::cos(e->sway_phase) * SWAY_KICK * loose;
	const double lateral = madd(e->vx, fz, -e->vz * fx);
	const double side_slip = (special ? madd(sway_kick + oil_kick, dt, lateral)
			: lateral + sway_kick * dt + oil_kick * dt) * std::exp(-grip * dt);
	e->vx = madd(fx, forward, fz * side_slip);
	e->vz = madd(fz, forward, -fx * side_slip);
}

void FastEnemySystem::_collide_with_car(FastEnemy *e, CarState &car, Object *car_obj, const FastEnemyStats &st,
		double damage_scale, const Callable &on_player_hit, const Callable &on_bump, bool wrecked, CarState *steering_car) {
	const FastEnemySpec *spec = e->spec_ptr;
	const double p_hl = PLAYER_HALF_LENGTH + (st.ram_front_armor > 0.0 ? PLAYER_PLOW_EXTRA_LENGTH : 0.0);
	const double p_hw = PLAYER_HALF_WIDTH;
	const double e_hl = spec->half_length;
	const double e_hw = spec->half_width;

	const double dx = e->x - car.x;
	const double dz = e->z - car.z;
	const double broad = std::sqrt(p_hl * p_hl + p_hw * p_hw) + std::sqrt(e_hl * e_hl + e_hw * e_hw);
	if (dx * dx + dz * dz >= broad * broad) return;

	const double pfx = std::sin(car.heading);
	const double pfz = std::cos(car.heading);
	const double prx = pfz;
	const double prz = -pfx;

	const double efx = std::sin(e->heading);
	const double efz = std::cos(e->heading);
	const double erx = efz;
	const double erz = -efx;

	const double ax_arr[4] = {pfx, prx, efx, erx};
	const double az_arr[4] = {pfz, prz, efz, erz};
	double best_depth = std::numeric_limits<double>::infinity();
	double nx = 0.0, nz = 0.0;
	for (int i = 0; i < 4; ++i) {
		const double ax = ax_arr[i];
		const double az = az_arr[i];
		const double center_dist = dx * ax + dz * az;
		const double proj_p = p_hl * std::abs(pfx * ax + pfz * az) + p_hw * std::abs(prx * ax + prz * az);
		const double proj_e = e_hl * std::abs(efx * ax + efz * az) + e_hw * std::abs(erx * ax + erz * az);
		const double overlap = proj_p + proj_e - std::abs(center_dist);
		if (overlap <= 0.0) return;
		if (overlap < best_depth) {
			best_depth = overlap;
			const double s = center_dist >= 0.0 ? 1.0 : -1.0;
			nx = ax * s;
			nz = az * s;
		}
	}

	const double closing = maxd(0.0, (car.vx - e->vx) * nx + (car.vz - e->vz) * nz);
	if (spec->anchored) {
		car.x -= nx * best_depth;
		car.z -= nz * best_depth;
		car.vx -= nx * closing * 0.9;
		car.vz -= nz * closing * 0.9;
		car.dirty = true;
	} else {
		e->x += nx * best_depth;
		e->z += nz * best_depth;
	}

	const double mass_total = PLAYER_MASS + spec->mass;
	const bool dash_hit = car.dash_hit;
	if (dash_hit) {
		const double dash_mass_scale = clampd(1.55 / (0.55 + spec->mass), 0.38, 1.2);
		const double push_mag = mind(42.0, (14.0 + mind(closing, 60.0) * 0.42) * dash_mass_scale);
		double side_sign = sign_d(dx * prx + dz * prz);
		if (side_sign == 0.0) {
			side_sign = UtilityFunctions::randf() < 0.5 ? -1.0 : 1.0;
		}
		const double rear_align = maxd(0.0, -(nx * pfx + nz * pfz));
		double kx = nx + prx * side_sign * rear_align * 0.65;
		double kz = nz + prz * side_sign * rear_align * 0.65;
		const double klen = maxd(0.001, std::sqrt(kx * kx + kz * kz));
		kx /= klen;
		kz /= klen;
		const double along_k = e->vx * kx + e->vz * kz;
		if (along_k < push_mag) {
			const double dv = push_mag - along_k;
			e->vx += kx * dv;
			e->vz += kz * dv;
		}
		e->knock_x = kx * push_mag * 0.45;
		e->knock_z = kz * push_mag * 0.45;
		e->spin = clampd(e->spin + side_sign * BUMP_SPIN * dash_mass_scale, -BUMP_SPIN * 1.4, BUMP_SPIN * 1.4);
		e->reel = maxd(e->reel, clampd(0.55 + dash_mass_scale * 0.35, 0.55, 1.0));
		e->flinch = 1.0;
		const double shove = mind(closing * 0.08, 2.0) * (spec->mass / mass_total);
		car.vx -= nx * shove;
		car.vz -= nz * shove;
		car.yaw_rate += (nx * pfz - nz * pfx) * shove * 0.03;
		car.dirty = true;
	} else {
		double plow_blend = 0.0;
		if (wrecked && st.ram_plow_mass > 1.0) {
			plow_blend = smoothstep_d(-0.25, 0.25, nx * pfx + nz * pfz);
		}
		const double eff_player_mass = PLAYER_MASS * lerpd(1.0, st.ram_plow_mass, plow_blend);
		const double eff_enemy_mass = spec->mass * ((st.slag_coat && e->ferro_timer > 0.0 && e->slow_timer > 0.0) ? 0.45 : 1.0);
		const double eff_mass_total = eff_player_mass + eff_enemy_mass;
		const double ferro_kb = e->ferro_timer > 0.0 ? (1.0 + st.ferro_knockback) : 1.0;
		const double enemy_push = (2.5 + closing * 0.65) * (eff_player_mass / eff_mass_total) * 1.4 * ferro_kb;
		if (plow_blend > 0.001) {
			const double spd = std::sqrt(car.vx * car.vx + car.vz * car.vz);
			const double dir_x = spd > 1.0 ? car.vx / spd : pfx;
			const double dir_z = spd > 1.0 ? car.vz / spd : pfz;
			const double perp_x = dir_z;
			const double perp_z = -dir_x;
			const double side_sign = (dx * perp_x + dz * perp_z) >= 0.0 ? 1.0 : -1.0;
			const double wedge = enemy_push * st.ram_plow_wedge * plow_blend;
			e->vx += nx * enemy_push + side_sign * perp_x * wedge;
			e->vz += nz * enemy_push + side_sign * perp_z * wedge;
			e->spin = clampd(e->spin + side_sign * BUMP_SPIN * 0.45 * plow_blend, -BUMP_SPIN * 1.4, BUMP_SPIN * 1.4);
		} else {
			e->vx += nx * enemy_push;
			e->vz += nz * enemy_push;
		}
		const double shove = mind(closing * 0.3, 6.5) * (spec->mass / eff_mass_total) * 1.4;
		car.vx -= nx * shove;
		car.vz -= nz * shove;
		car.yaw_rate += (nx * pfz - nz * pfx) * shove * 0.09;
		car.dirty = true;
	}

	if (wrecked) return;
	if (closing <= COLLISION_MIN_SPEED) return;
	if (e->hit_cooldown > 0.0) return;
	e->hit_cooldown = HIT_COOLDOWN;

	const int player_face = classify_face(nx, nz, pfx, pfz, prx, prz);
	const int enemy_face = classify_face(-nx, -nz, efx, efz, erx, erz);

	const bool fragile = spec->fragile;
	const double enemy_mass_mult = (fragile ? 0.45 : clampd(std::sqrt(spec->mass / PLAYER_MASS), 0.75, 2.2)) * spec->hit_scale;
	const double player_mass_mult = fragile ? 2.4 : clampd(std::sqrt(PLAYER_MASS / spec->mass), 0.5, 1.35);

	const double eff = closing - COLLISION_MIN_SPEED;
	const double base_impact = eff * COLLISION_DAMAGE_PER_SPEED;

	const double p_armor = player_face == FastEnemySpec::FACE_FRONT ? st.ram_front_armor : 0.0;
	const double p_bonus = player_face == FastEnemySpec::FACE_FRONT ? st.ram_front_bonus : 0.0;
	const double e_armor = spec->armor_for_face(enemy_face);
	const double e_bonus = spec->bonus_for_face(enemy_face);

	const bool plow_hit = player_face == FastEnemySpec::FACE_FRONT && st.ram_front_armor > 0.0;
	const double raw_to_player = (base_impact * enemy_mass_mult + e_bonus) * face_vuln(player_face) * damage_scale;
	double dmg_to_player = maxd(0.0, raw_to_player - p_armor);
	if (dash_hit) dmg_to_player *= 0.5;
	if (plow_hit && st.ram_immune) dmg_to_player = 0.0;

	const double raw_to_enemy = (base_impact * player_mass_mult + p_bonus) * face_vuln(enemy_face);
	double dmg_to_enemy = maxd(0.0, raw_to_enemy - e_armor);
	if (plow_hit && e->slow_timer > 0.0) dmg_to_enemy *= 1.0 + st.sandblast;
	if (fragile && closing >= BIKE_LETHAL_CRASH_SPEED) {
		dmg_to_enemy = maxd(dmg_to_enemy, e->max_hp);
	}

	if (dmg_to_enemy > 0.0) {
		hurt_fast(e, dmg_to_enemy, true);
		e->flinch = 1.0;
		if (enemy_face == FastEnemySpec::FACE_SIDE) {
			double spin_dir = sign_d(nx * efz - nz * efx);
			if (spin_dir == 0.0) spin_dir = 1.0;
			e->spin = clampd(e->spin + spin_dir * mind(eff * 0.25, BUMP_SPIN), -BUMP_SPIN, BUMP_SPIN);
			e->reel = maxd(e->reel, clampd(eff / 22.0, 0.25, 1.0));
		}
	}

	if (!plow_hit && on_bump.is_valid()) {
		on_bump.call(e, clampd(eff / 25.0, 0.25, 1.0));
	}
	if (on_player_hit.is_valid()) {
		// Sync car state before callback since _hurt_player reads _car.x/z/vx/vz
		if (car_obj && car.dirty) {
			car_obj->set("x", car.x);
			car_obj->set("z", car.z);
			car_obj->set("vx", car.vx);
			car_obj->set("vz", car.vz);
			car_obj->set("yaw_rate", car.yaw_rate);
		}
		on_player_hit.call(e, dmg_to_player, closing, plow_hit);
		if (steering_car && car_obj) {
			steering_car->x = car_obj->get("x");
			steering_car->z = car_obj->get("z");
			steering_car->vx = car_obj->get("vx");
			steering_car->vz = car_obj->get("vz");
		}
	}

	end_akira_slide(e);
	enter_ai(e, FastEnemy::AI_RECOVER);
}

void FastEnemySystem::_release_biker_pipe(FastEnemy *e, const CarState &car, FastSmoke *smoke,
		double damage_scale, const Callable &on_throw_pipe, const Callable &on_throw_molotov) {
	const FastEnemySpec *spec = e->spec_ptr;
	if (spec->molotov) {
		if (!on_throw_molotov.is_valid()) return;
		const double bfx = std::sin(e->heading);
		const double bfz = std::cos(e->heading);
		const double hx = e->x + bfz * (e->pipe_side * 0.55) + bfx * 0.35;
		const double hz = e->z - bfx * (e->pipe_side * 0.55) + bfz * 0.35;
		const double hy = FastTerrain::ground_height(hx, hz) + 1.75;
		const double dx = car.x - hx;
		const double dz = car.z - hz;
		const double obs = smoke ? smoke->obscuration_along_ray(e->x, e->z, car.x, car.z) : 0.0;
		const bool obscured = obs >= PIPE_SMOKE_LOS_THRESHOLD || e->blind >= BLIND_WILD_THROW || e->oil_slip >= 0.35;
		double aim_x = car.x;
		double aim_z = car.z;
		double spread = MOLOTOV_BIKE_BLIND_SPREAD;
		if (!obscured) {
			const double lead = clampd(std::sqrt(dx * dx + dz * dz) / MOLOTOV_BIKE_LEAD_SPEED, 0.55, 1.4) * 0.85;
			aim_x += car.vx * lead;
			aim_z += car.vz * lead;
			spread = MOLOTOV_BIKE_SPREAD;
		}
		aim_x += rand_signed(spread);
		aim_z += rand_signed(spread);
		on_throw_molotov.call(hx, hy, hz, aim_x, aim_z, spec->damage * damage_scale);
		return;
	}
	if (!on_throw_pipe.is_valid()) return;
	const double bfx = std::sin(e->heading);
	const double bfz = std::cos(e->heading);
	const double brx = bfz;
	const double brz = -bfx;

	const double hx = e->x + brx * (e->pipe_side * 0.55) + bfx * 0.35;
	const double hz = e->z + brz * (e->pipe_side * 0.55) + bfz * 0.35;
	const double hy = FastTerrain::ground_height(hx, hz) + 1.55;

	const double dx = car.x - hx;
	const double dz = car.z - hz;
	const double dist = maxd(0.5, std::sqrt(dx * dx + dz * dz));

	const double obs = smoke ? smoke->obscuration_along_ray(e->x, e->z, car.x, car.z) : 0.0;
	const bool obscured = obs >= PIPE_SMOKE_LOS_THRESHOLD || e->blind >= BLIND_WILD_THROW || e->oil_slip >= 0.35;

	double pvx = 0.0, pvy = 0.0, pvz = 0.0;
	double throw_yaw = std::atan2(dx, dz);

	if (!obscured) {
		const double est_t = clampd(dist / PIPE_THROW_SPEED, 0.08, 0.7);
		const double aim_x = car.x + car.vx * est_t * 0.92;
		const double aim_z = car.z + car.vz * est_t * 0.92;
		const double adx = aim_x - hx;
		const double adz = aim_z - hz;
		const double aim_dist = maxd(0.5, std::sqrt(adx * adx + adz * adz));
		const double flight_t = clampd(aim_dist / PIPE_THROW_SPEED, 0.08, 0.72);
		throw_yaw = std::atan2(adx, adz) + rand_signed(PIPE_CLEAR_SPREAD);
		const double horiz_spd = clampd((aim_dist / flight_t) * (1.0 + 0.12 * flight_t), 14.0, 56.0);
		pvx = std::sin(throw_yaw) * horiz_spd;
		pvz = std::cos(throw_yaw) * horiz_spd;
		const double target_y = FastTerrain::ground_height(aim_x, aim_z) + 0.95;
		pvy = (target_y - hy) / flight_t + 0.5 * GIB_GRAVITY * flight_t;
	} else {
		const double spread = rand_signed(PIPE_OBSCURED_SPREAD);
		throw_yaw = std::atan2(dx, dz) + spread;
		const double flight_t = clampd(dist / PIPE_THROW_SPEED, 0.1, 0.72);
		const double horiz_spd = clampd((dist / flight_t) * UtilityFunctions::randf_range(0.84, 1.16), 14.0, 48.0);
		pvx = std::sin(throw_yaw) * horiz_spd;
		pvz = std::cos(throw_yaw) * horiz_spd;
		const double target_y = FastTerrain::ground_height(car.x, car.z) + 0.95;
		pvy = (target_y - hy) / flight_t + 0.5 * GIB_GRAVITY * flight_t + rand_signed(1.6);
	}
	on_throw_pipe.call(hx, hy, hz, pvx, pvy, pvz, throw_yaw, spec->damage * damage_scale, e);
}

void FastEnemySystem::_update_biker_pipe(FastEnemy *e, double dt, const CarState &car, FastSmoke *smoke,
		double damage_scale, const Callable &on_throw_pipe, const Callable &on_throw_molotov) {
	e->pipe_cooldown = maxd(0.0, e->pipe_cooldown - dt);
	if (e->blind >= BLIND_NO_THROW || e->akira_state == FastEnemy::AKIRA_SLIDING || e->net_timer > 0.0) {
		e->pipe_state = FastEnemy::PIPE_IDLE;
		e->pipe_timer = 0.0;
		return;
	}

	const double bfx = std::sin(e->heading);
	const double bfz = std::cos(e->heading);
	const double brx = bfz;
	const double brz = -bfx;
	const double to_car_x = car.x - e->x;
	const double to_car_z = car.z - e->z;
	const double dist = std::sqrt(to_car_x * to_car_x + to_car_z * to_car_z);

	if (e->pipe_state == FastEnemy::PIPE_IDLE) {
		const double side_dot = to_car_x * brx + to_car_z * brz;
		if (std::abs(side_dot) > 0.25) {
			e->pipe_side = sign_d(side_dot);
		}
		if (e->pipe_cooldown > 0.0 || e->ai_state == FastEnemy::AI_RECOVER) return;
		const double range_min = e->spec_ptr->molotov ? MOLOTOV_BIKE_RANGE_MIN : PIPE_RANGE_MIN;
		const double range_max = e->spec_ptr->molotov ? MOLOTOV_BIKE_RANGE_MAX : PIPE_RANGE_MAX;
		if (dist >= range_min && dist <= range_max && e->ai_state == FastEnemy::AI_CHARGE) {
			e->pipe_side = std::abs(side_dot) > 0.1 ? sign_d(side_dot) : -e->ai_side;
			e->pipe_state = FastEnemy::PIPE_WINDUP;
			e->pipe_timer = PIPE_WINDUP_SECONDS;
		}
	} else if (e->pipe_state == FastEnemy::PIPE_WINDUP) {
		e->pipe_timer -= dt;
		if (e->pipe_timer <= 0.0) {
			_release_biker_pipe(e, car, smoke, damage_scale, on_throw_pipe, on_throw_molotov);
			e->pipe_state = FastEnemy::PIPE_FOLLOW;
			e->pipe_timer = PIPE_FOLLOW_SECONDS;
			e->pipe_cooldown = e->spec_ptr->molotov ? MOLOTOV_BIKE_COOLDOWN_SECONDS : PIPE_COOLDOWN_SECONDS;
			enter_ai(e, FastEnemy::AI_RECOVER);
		}
	} else {
		e->pipe_timer -= dt;
		if (e->pipe_timer <= 0.0) {
			e->pipe_state = FastEnemy::PIPE_IDLE;
		}
	}
}

void FastEnemySystem::_update_akira_fx(FastEnemy *e, double dt, const CarState &car, FastSmoke *smoke, const Callable &on_scrape) {
	if (e->akira_state == FastEnemy::AKIRA_SLIDING) {
		const double prog = 1.0 - e->akira_timer / maxd(0.01, e->akira_duration);
		const double target_blend = prog < AKIRA_FX_FADE_AT ? 1.0 : clampd((1.0 - prog) / AKIRA_FX_FADE_SPAN, 0.0, 1.0);
		e->akira_blend = damp(e->akira_blend, target_blend, target_blend > e->akira_blend ? 18.0 : 10.0, dt);
	} else {
		e->akira_blend = damp(e->akira_blend, 0.0, 10.0, dt);
		return;
	}
	if (std::abs(e->x - car.x) > DUST_VISIBLE_RANGE || std::abs(e->z - car.z) > DUST_VISIBLE_RANGE) return;
	const double spd = std::sqrt(e->vx * e->vx + e->vz * e->vz);
	if (spd < 5.0) return;

	const double fx = std::sin(e->heading);
	const double fz = std::cos(e->heading);
	const double rx = fz;
	const double rz = -fx;

	e->akira_dust_timer -= dt;
	if (e->akira_dust_timer <= 0.0) {
		e->akira_dust_timer = AKIRA_DUST_INTERVAL;
		if (smoke) {
			const double wheel_zs[2] = {0.85, -0.80};
			for (int wi = 0; wi < 2; ++wi) {
				const double wx = e->x + fx * wheel_zs[wi];
				const double wz = e->z + fz * wheel_zs[wi];
				smoke->emit(
					FastSmoke::PUFF_DUST,
					wx + rand_signed(0.18),
					FastTerrain::ground_height(wx, wz) + 0.28,
					wz + rand_signed(0.18),
					e->vx * 0.15 + rx * (e->akira_dir * 2.2) + rand_signed(0.9),
					UtilityFunctions::randf_range(1.1, 2.3),
					e->vz * 0.15 + rz * (e->akira_dir * 2.2) + rand_signed(0.9),
					UtilityFunctions::randf_range(0.55, 0.85),
					1.25,
					UtilityFunctions::randf_range(0.85, 1.35),
					0.68,
					0.35
				);
			}
		}
	}

	e->akira_spark_timer -= dt;
	if (e->akira_spark_timer <= 0.0 && spd > 8.5) {
		e->akira_spark_timer = AKIRA_SPARK_INTERVAL;
		if (on_scrape.is_valid()) {
			on_scrape.call(e);
		}
	}
}

void FastEnemySystem::_update_torch(FastEnemy *e, double dt, FastSmoke *smoke) {
	e->torch_timer -= dt;
	if (e->torch_timer > 0.0) return;
	e->torch_timer = MOLOTOV_BIKE_TORCH_INTERVAL * UtilityFunctions::randf_range(0.8, 1.25);
	if (!view.in_view(e->x, e->z, 4.0) || !smoke) return;
	const double tx = e->x - std::sin(e->heading) * 1.1;
	const double tz = e->z - std::cos(e->heading) * 1.1;
	smoke->emit(
		FastSmoke::PUFF_FIRE,
		tx, FastTerrain::ground_height(tx, tz) + 2.25, tz,
		e->vx * 0.55, UtilityFunctions::randf_range(0.8, 1.6), e->vz * 0.55,
		0.3, 0.55, UtilityFunctions::randf_range(0.24, 0.36), 0.8, 1.6
	);
}

void FastEnemySystem::_mark_enemy_wheel(FastEnemy *e, int slot, double wx, double wz, double half_width,
		bool sliding, double intensity, double min_step_sq, double track_time) {
	if (!sliding) {
		e->track_active[slot] = 0;
		return;
	}
	if (e->track_active[slot] == 0) {
		e->track_hx[slot] = wx;
		e->track_hz[slot] = wz;
		e->track_times[slot] = track_time;
		e->track_intensities[slot] = intensity;
		e->track_active[slot] = 1;
		return;
	}
	const double px = e->track_hx[slot];
	const double pz = e->track_hz[slot];
	const double dx = wx - px;
	const double dz = wz - pz;
	if (dx * dx + dz * dz < min_step_sq) return;

	const int base = track_segments.size();
	track_segments.resize(base + 9);
	double *dst = track_segments.ptrw() + base;
	dst[0] = px;
	dst[1] = pz;
	dst[2] = wx;
	dst[3] = wz;
	dst[4] = half_width;
	dst[5] = e->track_times[slot];
	dst[6] = track_time;
	dst[7] = e->track_intensities[slot];
	dst[8] = intensity;

	e->track_hx[slot] = wx;
	e->track_hz[slot] = wz;
	e->track_times[slot] = track_time;
	e->track_intensities[slot] = intensity;
}

void FastEnemySystem::_update_enemy_tracks(FastEnemy *e, const CarState &car, double track_min_step, double track_time, bool wrecked) {
	if (std::abs(e->x - car.x) > TRACK_VISIBLE_RANGE || std::abs(e->z - car.z) > TRACK_VISIBLE_RANGE) {
		if (e->track_any) e->clear_tracks();
		return;
	}
	const FastEnemySpec *spec = e->spec_ptr;
	const bool is_bike = spec->kind_code == FastEnemySpec::KIND_BIKE;
	const double spd = std::sqrt(e->vx * e->vx + e->vz * e->vz);
	const double side_slip = std::abs(e->vx * std::cos(e->heading) - e->vz * std::sin(e->heading));
	const double slip_ratio = side_slip / (spd + 1.0);
	const bool is_akira = is_bike && !wrecked && e->akira_blend > 0.25 && spd > 4.0;

	bool drifting = false;
	bool heavy = false;
	double intensity = 0.0;

	if (wrecked) {
		drifting = spd > 3.5;
		heavy = spd > 5.5;
		intensity = clampd(spd / 12.0, 0.35, 1.0);
	} else if (is_akira) {
		drifting = true;
		heavy = true;
		intensity = lerpd(0.75, 1.3, e->akira_blend) * clampd(spd / 12.0, 0.5, 1.0);
	} else {
		drifting = (spd > 5.0 && side_slip > ENEMY_TRACK_SLIP_SPEED && slip_ratio > ENEMY_TRACK_SLIP_RATIO) || (e->oil_slip > 0.25 && spd > 4.0);
		heavy = drifting && (side_slip > ENEMY_TRACK_HEAVY_SLIP || e->blind > BLIND_NO_AKIRA || e->reel > REEL_NO_AKIRA || e->oil_slip > 0.25);
		intensity = clampd((side_slip - ENEMY_TRACK_SLIP_SPEED) / 8.0, 0.28, 1.0);
		if (e->oil_slip > 0.25) {
			intensity = maxd(intensity, 0.55 + 0.45 * e->oil_slip);
		}
	}

	if (!drifting) {
		if (e->track_any) e->clear_tracks();
		return;
	}

	const double loose = maxd(e->blind, e->reel) * spec->sway;
	const double yaw = e->heading + (wrecked ? 0.0 : std::sin(e->sway_phase + 1.3) * SWAY_FISHTAIL * loose);
	const double fx = std::sin(yaw);
	const double fz = std::cos(yaw);
	const double min_step_sq = track_min_step * track_min_step;
	e->track_any = true;

	if (is_bike) {
		_mark_enemy_wheel(e, 0, e->x - fx * 0.80, e->z - fz * 0.80, 0.12, true, intensity, min_step_sq, track_time);
		_mark_enemy_wheel(e, 1, e->x + fx * 0.85, e->z + fz * 0.85, 0.10, heavy, intensity * 0.92, min_step_sq, track_time);
		const bool boot_on = is_akira && e->akira_blend > 0.42;
		const double boot_across = e->akira_dir * 0.68;
		_mark_enemy_wheel(e, 2, e->x + fx * 0.05 + fz * boot_across, e->z + fz * 0.05 - fx * boot_across, 0.07, boot_on, intensity * 0.65, min_step_sq, track_time);
		e->track_active[3] = 0;
		return;
	}

	double rear_x = 1.0, rear_z = -1.05, front_x = 0.95, front_z = 1.05, half_w = 0.16;
	if (spec->kind_code == FastEnemySpec::KIND_INTERCEPTOR) {
		rear_x = 1.0; rear_z = -1.30; front_x = 0.95; front_z = 1.30; half_w = 0.16;
	} else if (spec->kind_code == FastEnemySpec::KIND_TRUCK) {
		rear_x = 1.2; rear_z = -2.2; front_x = 1.2; front_z = 1.8; half_w = 0.21;
	} else if (spec->kind_code == FastEnemySpec::KIND_RIG) {
		rear_x = 1.45; rear_z = -4.3; front_x = 1.45; front_z = 3.6; half_w = 0.25;
	}

	_mark_enemy_wheel(e, 0, e->x + fx * rear_z - fz * rear_x, e->z + fz * rear_z + fx * rear_x, half_w, true, intensity, min_step_sq, track_time);
	_mark_enemy_wheel(e, 1, e->x + fx * rear_z + fz * rear_x, e->z + fz * rear_z - fx * rear_x, half_w, true, intensity, min_step_sq, track_time);
	_mark_enemy_wheel(e, 2, e->x + fx * front_z - fz * front_x, e->z + fz * front_z + fx * front_x, half_w * 0.88, heavy, intensity * 0.78, min_step_sq, track_time);
	_mark_enemy_wheel(e, 3, e->x + fx * front_z + fz * front_x, e->z + fz * front_z - fx * front_x, half_w * 0.88, heavy, intensity * 0.78, min_step_sq, track_time);
}

void FastEnemySystem::_separate_fast() {
	const int n = active_count;
	if (n < 2) return;

	double sep_x[MAX_ENEMIES];
	double sep_z[MAX_ENEMIES];
	double sep_r[MAX_ENEMIES];
	double sep_m[MAX_ENEMIES];
	for (int i = 0; i < n; ++i) {
		FastEnemy *e = active_ptrs[i];
		sep_x[i] = e->x;
		sep_z[i] = e->z;
		sep_r[i] = e->spec_ptr->radius;
		sep_m[i] = e->spec_ptr->mass;
	}

	int near_buf[MAX_ENEMIES];
	bool moved = false;
	for (int i = 0; i < n - 1; ++i) {
		double ax = sep_x[i];
		double az = sep_z[i];
		const double ar = sep_r[i];
		const double pad = (ar + grid_max_radius) * 0.9 + GRID_SLACK;
		int min_x = static_cast<int>(std::floor((ax - pad) / GRID_CELL)) - grid_ox;
		int max_x = static_cast<int>(std::floor((ax + pad) / GRID_CELL)) - grid_ox;
		int min_z = static_cast<int>(std::floor((az - pad) / GRID_CELL)) - grid_oz;
		int max_z = static_cast<int>(std::floor((az + pad) / GRID_CELL)) - grid_oz;
		if (min_x < 0) min_x = 0; else if (min_x >= GRID_SPAN) min_x = GRID_SPAN - 1;
		if (max_x < 0) max_x = 0; else if (max_x >= GRID_SPAN) max_x = GRID_SPAN - 1;
		if (min_z < 0) min_z = 0; else if (min_z >= GRID_SPAN) min_z = GRID_SPAN - 1;
		if (max_z < 0) max_z = 0; else if (max_z >= GRID_SPAN) max_z = GRID_SPAN - 1;

		int near_n = 0;
		for (int gz = min_z; gz <= max_z; ++gz) {
			const int row = gz * GRID_SPAN;
			for (int gx = min_x; gx <= max_x; ++gx) {
				int j = grid_head[row + gx];
				while (j >= 0) {
					if (j > i) near_buf[near_n++] = j;
					j = grid_next[j];
				}
			}
		}
		if (near_n == 0) continue;
		if (near_n > 1) std::sort(near_buf, near_buf + near_n);

		const double am = sep_m[i];
		bool a_moved = false;
		for (int ni = 0; ni < near_n; ++ni) {
			const int j = near_buf[ni];
			const double reach = (ar + sep_r[j]) * 0.9;
			const double dx = sep_x[j] - ax;
			if (dx > reach || dx < -reach) continue;
			const double dz = sep_z[j] - az;
			const double dist_sq = dx * dx + dz * dz;
			if (dist_sq >= reach * reach) continue;
			double dist = std::sqrt(dist_sq);
			if (dist < 0.001) dist = 0.001;
			const double overlap = (reach - dist) * 0.5;
			const double bm = sep_m[j];
			const double total = am + bm;
			const double nx = dx / dist;
			const double nz = dz / dist;
			ax -= nx * overlap * (bm / total) * 2.0;
			az -= nz * overlap * (bm / total) * 2.0;
			sep_x[j] += nx * overlap * (am / total) * 2.0;
			sep_z[j] += nz * overlap * (am / total) * 2.0;
			FastEnemy *ea = active_ptrs[i];
			FastEnemy *eb = active_ptrs[j];
			if (ea->resin_timer > 0.0 || eb->resin_timer > 0.0) {
				const double avg_vx = (ea->vx + eb->vx) * 0.5;
				const double avg_vz = (ea->vz + eb->vz) * 0.5;
				ea->vx = lerpd(ea->vx, avg_vx, 0.35);
				ea->vz = lerpd(ea->vz, avg_vz, 0.35);
				eb->vx = lerpd(eb->vx, avg_vx, 0.35);
				eb->vz = lerpd(eb->vz, avg_vz, 0.35);
			}
			a_moved = true;
		}
		if (a_moved) {
			sep_x[i] = ax;
			sep_z[i] = az;
			moved = true;
		}
	}

	if (moved) {
		for (int i = 0; i < n; ++i) {
			active_ptrs[i]->x = sep_x[i];
			active_ptrs[i]->z = sep_z[i];
		}
	}
}

void FastEnemySystem::_bump_into_fast(FastEnemy *wreck, const Callable &on_bump) {
	if (active_count <= 0) return;
	const FastEnemySpec *wspec = wreck->spec_ptr;
	const double pad = (wspec->radius + grid_max_radius) * 0.9 + GRID_SLACK;
	int min_x = static_cast<int>(std::floor((wreck->x - pad) / GRID_CELL)) - grid_ox;
	int max_x = static_cast<int>(std::floor((wreck->x + pad) / GRID_CELL)) - grid_ox;
	int min_z = static_cast<int>(std::floor((wreck->z - pad) / GRID_CELL)) - grid_oz;
	int max_z = static_cast<int>(std::floor((wreck->z + pad) / GRID_CELL)) - grid_oz;
	if (min_x < 0) min_x = 0; else if (min_x >= GRID_SPAN) min_x = GRID_SPAN - 1;
	if (max_x < 0) max_x = 0; else if (max_x >= GRID_SPAN) max_x = GRID_SPAN - 1;
	if (min_z < 0) min_z = 0; else if (min_z >= GRID_SPAN) min_z = GRID_SPAN - 1;
	if (max_z < 0) max_z = 0; else if (max_z >= GRID_SPAN) max_z = GRID_SPAN - 1;

	int near_buf[MAX_ENEMIES];
	int near_n = 0;
	for (int gz = min_z; gz <= max_z; ++gz) {
		const int row = gz * GRID_SPAN;
		for (int gx = min_x; gx <= max_x; ++gx) {
			int idx = grid_head[row + gx];
			while (idx >= 0) {
				near_buf[near_n++] = idx;
				idx = grid_next[idx];
			}
		}
	}
	if (near_n == 0) return;
	if (near_n > 1) std::sort(near_buf, near_buf + near_n);

	for (int ni = 0; ni < near_n; ++ni) {
		FastEnemy *other = active_ptrs[near_buf[ni]];
		const FastEnemySpec *ospec = other->spec_ptr;
		const double reach = (wspec->radius + ospec->radius) * 0.9;
		const double dx = other->x - wreck->x;
		if (dx > reach || dx < -reach) continue;
		const double dz = other->z - wreck->z;
		const double dist_sq = dx * dx + dz * dz;
		if (dist_sq >= reach * reach) continue;
		double dist = std::sqrt(dist_sq);
		if (dist < 0.001) dist = 0.001;
		const double nx = dx / dist;
		const double nz = dz / dist;
		const double share = wspec->mass / (wspec->mass + ospec->mass);
		const double overlap = reach - dist;
		other->x += nx * overlap * share;
		other->z += nz * overlap * share;
		wreck->x -= nx * overlap * (1.0 - share);
		wreck->z -= nz * overlap * (1.0 - share);
		if (other->bump_cooldown > 0.0) continue;
		other->bump_cooldown = BUMP_COOLDOWN;
		const double closing = maxd(0.0, (wreck->vx - other->vx) * nx + (wreck->vz - other->vz) * nz);
		const double str_val = mind(1.0, share * 2.0);
		const double kick = (BUMP_SHOVE + closing) * str_val;
		other->vx += nx * kick;
		other->vz += nz * kick;
		wreck->vx -= nx * closing * (1.0 - share);
		wreck->vz -= nz * closing * (1.0 - share);
		double side = sign_d(nx * std::cos(other->heading) - nz * std::sin(other->heading));
		if (side == 0.0) side = 1.0;
		other->spin = clampd(other->spin + side * BUMP_SPIN * str_val, -BUMP_SPIN, BUMP_SPIN);
		other->reel = maxd(other->reel, str_val);
		other->flinch = 1.0;
		hurt_fast(other, wspec->damage * BUMP_DAMAGE);
		if (on_bump.is_valid()) {
			on_bump.call(other, str_val);
		}
	}
}

bool FastEnemySystem::update_enemies(
		double dt,
		Array active,
		Array wrecks,
		Object *car_obj,
		const PackedFloat64Array &stats_arr,
		Object *world_obj,
		Object *fast_world_obj,
		Object *fast_smoke_obj,
		double damage_scale,
		const Callable &on_player_hit,
		const Callable &on_wreck,
		const Callable &on_bump,
		const Callable &on_scrape,
		const Callable &on_kill,
		const Callable &on_throw_pipe,
		const Callable &on_akira,
		const Callable &on_throw_molotov,
		const Callable &on_monster_steer,
		bool has_tracks,
		double track_min_step,
		double track_time) {
	// Unpack stats_arr (44 doubles: 36 stats + 8 car state values)
	const double *sa = stats_arr.ptr();
	FastEnemyStats st;
	st.smoke_damage = sa[0];
	st.compound_linger_scale = sa[1];
	st.compound_power = sa[2];
	st.static_charge_rate = sa[3];
	st.static_jolt_damage = sa[4];
	st.coolant_chill = sa[5];
	st.coolant_seize_duration = sa[6];
	st.blister_dps = sa[7];
	st.oil_spin_torque = sa[8];
	st.oil_slip = sa[9];
	st.burning_oil_dps = sa[10];
	st.flame_burn_dps = sa[11];
	st.flame_dps = sa[12];
	st.vapor_blast_damage = sa[13];
	st.toxic_dps = sa[14];
	st.flashover_damage = sa[15];
	st.net_dps = sa[16];
	st.brimstone_sway = sa[17];
	st.ash_slow = sa[18];
	st.ferro_drag = sa[19];
	st.ferro_knockback = sa[20];
	st.resin_drag = sa[21];
	st.ram_front_armor = sa[22];
	st.ram_front_bonus = sa[23];
	st.ram_plow_mass = sa[24];
	st.ram_plow_wedge = sa[25];
	st.sandblast = sa[26];
	st.net_vuln = sa[27];
	st.brimstone_vuln = sa[28];
	st.vapor_vuln = sa[29];
	st.shatter_damage = sa[30];
	st.fuel_air = sa[31] > 0.5;
	st.thermal_shock = sa[32] > 0.5;
	st.white_phosphorus = sa[33] > 0.5;
	st.slag_coat = sa[34] > 0.5;
	st.ram_immune = sa[35] > 0.5;

	CarState car;
	car.x = sa[36];
	car.z = sa[37];
	car.vx = sa[38];
	car.vz = sa[39];
	car.heading = sa[40];
	car.speed = sa[41];
	car.yaw_rate = sa[42];
	car.dash_hit = sa[43] > 0.5;
	car.dirty = false;

	// Script steering sees only collisions published to the car for callbacks.
	CarState steering_car = car;
	net_vuln = st.net_vuln;
	brimstone_vuln = st.brimstone_vuln;
	vapor_vuln = st.vapor_vuln;
	shatter_damage = st.shatter_damage;
	frame++;

	FastWorld *world = Object::cast_to<FastWorld>(fast_world_obj);
	FastSmoke *smoke = Object::cast_to<FastSmoke>(fast_smoke_obj);

	const double stir = mind(1.0, STIR_RATE * dt);
	const double knock_fade = std::exp(-KNOCK_FADE * dt);
	const double spin_fade = std::exp(-SPIN_FADE * dt);
	const double net_drag = std::exp(-NET_HOLD_DRAG * dt);

	sync_active_cache(active);
	FastSmokeSample cloud;

	for (int idx = 0; idx < active_count; ++idx) {
		FastEnemy *e = active_ptrs[idx];
		const FastEnemySpec *spec = e->spec_ptr;
		e->knock_x *= knock_fade;
		e->knock_z *= knock_fade;
		e->hit_cooldown -= dt;
		e->blind_timer -= dt;
		e->slow_timer -= dt;
		e->ember_timer -= dt;
		e->toxic_timer -= dt;
		e->vapor_timer = maxd(0.0, e->vapor_timer - dt);
		e->chill_timer = maxd(0.0, e->chill_timer - dt);
		e->seize_timer = maxd(0.0, e->seize_timer - dt);
		e->ferro_timer = maxd(0.0, e->ferro_timer - dt);
		e->brimstone_timer = maxd(0.0, e->brimstone_timer - dt);
		e->phosphorus_timer = maxd(0.0, e->phosphorus_timer - dt);
		e->resin_timer = maxd(0.0, e->resin_timer - dt);
		if (e->mix_timer > 0.0) {
			e->mix_timer = maxd(0.0, e->mix_timer - dt);
			if (e->mix_timer <= 0.0) {
				e->mix_drag = 0.0;
				e->mix_vuln = 0.0;
				e->mix_sway = 0.0;
			}
		}
		e->black_ice_timer = maxd(0.0, e->black_ice_timer - dt);
		e->pitch_timer = maxd(0.0, e->pitch_timer - dt);
		e->oil_timer = maxd(0.0, e->oil_timer - dt);
		e->burn_timer = maxd(0.0, e->burn_timer - dt);
		e->net_timer = maxd(0.0, e->net_timer - dt);
		e->saw_cooldown -= dt;
		e->flash_cooldown -= dt;
		e->flinch = maxd(0.0, e->flinch - dt * 4.0);
		e->bump_cooldown -= dt;
		e->wall_hit_cooldown -= dt;
		e->reel = maxd(0.0, e->reel - REEL_FADE * dt);
		const double eff_spin_fade = e->oil_slip > 0.01 ? std::exp(-SPIN_FADE * (1.0 - 0.72 * e->oil_slip) * dt) : spin_fade;
		e->spin *= eff_spin_fade;
		e->heading += e->spin * dt;
		e->sway_phase += e->sway_rate * dt;
		e->akira_cooldown = maxd(0.0, e->akira_cooldown - dt);

		bool in_static = false;
		bool in_coolant = false;
		if (smoke) {
			smoke->sample_fast(e->x, e->z, cloud, e->vx, e->vz, stir);
		} else {
			cloud = FastSmokeSample{};
		}
		if (cloud.total > SMOKE_THRESHOLD) {
			const double density = mind(SMOKE_DENSITY_CAP, cloud.total / SMOKE_FULL_DENSITY);
			const int dk = cloud.dominant_kind;
			const MixInfo *mix = (dk >= 0 && dk < SMOKE_DAMAGE_KINDS && mix_table[dk].valid) ? &mix_table[dk] : nullptr;
			const double mix_dmg_mult = mix ? static_cast<double>(mix->damage_mult) : 1.0;
			const double mix_linger = (mix ? static_cast<double>(mix->linger_mult) : 1.0) * st.compound_linger_scale;
			const double mix_blind = mix ? static_cast<double>(mix->blind_mult) : 1.0;
			hurt_fast(e, st.smoke_damage * mix_dmg_mult * density * dt);
			e->flinch = maxd(e->flinch, 0.6);
			e->blind_timer = maxd(e->blind_timer, BLINDED_LINGER * mix_blind);
			const double share = cloud.total * KIND_SHARE_THRESHOLD;
			if (cloud.by_comp[COMP_ASH] > share) {
				e->slow_timer = maxd(e->slow_timer, ASH_LINGER * mix_linger);
			}
			if (cloud.by_comp[COMP_EMBER] > share) {
				e->ember_timer = maxd(e->ember_timer, EMBER_LINGER * mix_linger);
			}
			if (cloud.by_comp[COMP_TOXIC] > share) {
				e->toxic_timer = maxd(e->toxic_timer, TOXIC_LINGER * mix_linger);
			}
			if (cloud.by_comp[COMP_VAPOR] > share) {
				e->vapor_timer = maxd(e->vapor_timer, VAPOR_LINGER * mix_linger);
			}
			if (cloud.by_comp[COMP_STATIC] > share && st.static_charge_rate > 0.0) {
				in_static = true;
				const double charge_mult = mix ? static_cast<double>(mix->charge_rate_mult) : 1.0;
				e->static_charge += st.static_charge_rate * charge_mult * dt;
			}
			if (cloud.by_comp[COMP_COOLANT] > share && st.coolant_chill > 0.0) {
				in_coolant = true;
				e->chill_timer = maxd(e->chill_timer, COOLANT_LINGER * mix_linger);
				const double seize_mult = mix ? static_cast<double>(mix->seize_rate_mult) : 1.0;
				e->chill_buildup += dt * seize_mult;
				if (e->chill_buildup >= COOLANT_SEIZE_BUILDUP && e->seize_timer <= 0.0) {
					e->chill_buildup = 0.0;
					e->seize_timer = st.coolant_seize_duration * mix_linger;
				}
			}
			if (cloud.by_comp[COMP_FERRO] > share) {
				e->ferro_timer = maxd(e->ferro_timer, FERRO_LINGER * mix_linger);
			}
			if (cloud.by_comp[COMP_BRIMSTONE] > share) {
				e->brimstone_timer = maxd(e->brimstone_timer, BRIMSTONE_LINGER * mix_linger);
			}
			if (cloud.by_comp[COMP_RESIN] > share) {
				e->resin_timer = maxd(e->resin_timer, RESIN_LINGER * mix_linger);
			}
			if (cloud.steam > share) {
				e->blind_timer = maxd(e->blind_timer, BLINDED_LINGER * 2.0);
				hurt_fast(e, STEAM_DPS * dt);
			}
			if (mix) {
				if (mix->bonus_dps > 0.0f) {
					hurt_fast(e, static_cast<double>(mix->bonus_dps) * st.compound_power * density * dt);
				}
				if (mix->ignite) {
					e->burn_timer = maxd(e->burn_timer, BURN_LINGER * mix_linger);
				}
				if (mix->drag_bonus > 0.0f || mix->vuln_bonus > 0.0f || mix->sway_bonus > 0.0f) {
					e->mix_timer = maxd(e->mix_timer, 2.0 * mix_linger);
					e->mix_drag = maxd(e->mix_drag, static_cast<double>(mix->drag_bonus));
					e->mix_vuln = maxd(e->mix_vuln, static_cast<double>(mix->vuln_bonus));
					e->mix_sway = maxd(e->mix_sway, static_cast<double>(mix->sway_bonus));
				}
				if (cloud.pull_x != 0.0 || cloud.pull_z != 0.0) {
					const double inv_mass = 1.0 / maxd(0.5, spec->mass);
					e->vx += cloud.pull_x * inv_mass * dt;
					e->vz += cloud.pull_z * inv_mass * dt;
				}
			}
			if (st.blister_dps > 0.0 && cloud.by_comp[COMP_TOXIC] > share && cloud.by_comp[COMP_BRIMSTONE] > share) {
				hurt_fast(e, st.blister_dps * dt);
			}
		}

		if (!in_static) {
			e->static_charge = maxd(0.0, e->static_charge - 0.35 * dt);
		} else if (e->static_charge >= 1.0) {
			e->static_charge = 0.0;
			hurt_fast(e, st.static_jolt_damage);
			e->reel = maxd(e->reel, 0.7);
			e->flinch = 1.0;
			static_jolts.append(Vector2(static_cast<real_t>(e->x), static_cast<real_t>(e->z)));
			if (smoke) smoke->trigger_heat_at(e->x, e->z, spec->radius + 1.5, false, false, true);
		}
		if (!in_coolant) {
			e->chill_buildup = maxd(0.0, e->chill_buildup - 0.5 * dt);
		}
		if (cloud.black_ice > OIL_THRESHOLD) {
			e->black_ice_timer = OIL_LINGER * st.compound_linger_scale;
			e->oil_slip = 1.0;
		}
		if (cloud.pitch > OIL_THRESHOLD) {
			e->pitch_timer = OIL_LINGER * st.compound_linger_scale;
		}
		if (cloud.oil + cloud.burning_oil + cloud.black_ice + cloud.pitch > OIL_THRESHOLD) {
			if (e->oil_timer <= 0.0) {
				const double cur_side = e->vx * std::cos(e->heading) - e->vz * std::sin(e->heading);
				if (std::abs(e->spin) > 0.4) {
					e->oil_spin_dir = sign_d(e->spin);
				} else if (std::abs(cur_side) > 0.8) {
					e->oil_spin_dir = sign_d(cur_side);
				} else {
					e->oil_spin_dir = UtilityFunctions::randf() < 0.5 ? -1.0 : 1.0;
				}
			}
			e->oil_timer = OIL_LINGER * st.compound_linger_scale;
			if (e->burn_timer > 0.0 && (cloud.oil > OIL_THRESHOLD || cloud.pitch > OIL_THRESHOLD) && smoke) {
				smoke->trigger_heat_at(e->x, e->z, spec->radius + 1.4, st.fuel_air || st.flame_dps > 0.0, st.thermal_shock, true);
			}
		}
		if (e->oil_timer > 0.0) {
			e->oil_slip = mind(1.0, e->oil_slip + OIL_SLIP_RISE * dt);
		} else {
			e->oil_slip = maxd(0.0, e->oil_slip - OIL_SLIP_FADE * dt);
		}
		if (e->oil_slip > 0.05 && e->net_timer <= 0.0) {
			const double cur_spd = std::sqrt(e->vx * e->vx + e->vz * e->vz);
			if (cur_spd > 3.5) {
				const double torque = maxd(st.oil_spin_torque, 7.0) * e->oil_slip * clampd(cur_spd / 14.0, 0.35, 1.35) * (0.45 + 0.55 * spec->sway);
				const double max_s = OIL_MAX_SPIN * (0.45 + 0.55 * spec->sway);
				e->spin = clampd(e->spin + e->oil_spin_dir * torque * dt, -max_s, max_s);
			}
		}
		if (cloud.burning_oil > OIL_THRESHOLD && st.burning_oil_dps > 0.0) {
			const double burn_density = clampd(cloud.burning_oil / 1.1, 0.6, 1.5);
			hurt_fast(e, st.burning_oil_dps * burn_density * dt);
			e->burn_timer = maxd(e->burn_timer, BURN_LINGER * st.compound_linger_scale);
			e->flinch = maxd(e->flinch, 0.7);
		}
		if (e->burn_timer > 0.0) {
			hurt_fast(e, maxd(st.flame_burn_dps, 8.0) * dt);
			if (st.white_phosphorus && e->brimstone_timer > 0.0) {
				e->phosphorus_timer = maxd(e->phosphorus_timer, PHOSPHORUS_DURATION * st.compound_linger_scale);
			}
			e->burn_fx_timer -= dt;
			if (e->burn_fx_timer <= 0.0) {
				e->burn_fx_timer = BURN_FX_INTERVAL * UtilityFunctions::randf_range(0.75, 1.3);
				if (smoke && std::abs(e->x - car.x) < DUST_VISIBLE_RANGE && std::abs(e->z - car.z) < DUST_VISIBLE_RANGE) {
					const double gnd_b = FastTerrain::ground_height(e->x, e->z);
					smoke->emit(
						FastSmoke::PUFF_FIRE,
						e->x + rand_signed(spec->half_width * 0.7),
						gnd_b + 0.75 + spec->radius * 0.25,
						e->z + rand_signed(spec->half_width * 0.7),
						e->vx * 0.35 + rand_signed(1.0),
						UtilityFunctions::randf_range(2.0, 3.8),
						e->vz * 0.35 + rand_signed(1.0),
						0.32 + spec->radius * 0.14,
						1.05,
						UtilityFunctions::randf_range(0.22, 0.38),
						0.85,
						2.0
					);
				}
			}
		}
		if (e->phosphorus_timer > 0.0) {
			hurt_fast(e, maxd(st.flame_burn_dps * 0.75, 10.0) * dt);
			e->phosphorus_fx_timer -= dt;
			if (e->phosphorus_fx_timer <= 0.0) {
				e->phosphorus_fx_timer = PHOSPHORUS_FX_INTERVAL;
				if (smoke) {
					smoke->trigger_heat_at(e->x, e->z, spec->radius + 1.8, st.fuel_air || st.vapor_blast_damage > 0.0, st.thermal_shock, true);
					if (std::abs(e->x - car.x) < DUST_VISIBLE_RANGE && std::abs(e->z - car.z) < DUST_VISIBLE_RANGE) {
						const double gnd_p = FastTerrain::ground_height(e->x, e->z);
						smoke->emit(
							FastSmoke::PUFF_FIRE,
							e->x, gnd_p + 0.55, e->z,
							rand_signed(0.8), UtilityFunctions::randf_range(1.8, 3.2), rand_signed(0.8),
							0.55, 1.1, 0.55, 0.9, 1.8
						);
					}
				}
			}
		}
		if (e->toxic_timer > 0.0) {
			hurt_fast(e, st.toxic_dps * dt);
			if (e->burn_timer > 0.0 && st.flashover_damage > 0.0 && e->flash_cooldown <= 0.0) {
				e->flash_cooldown = FLASHOVER_COOLDOWN;
				flashovers.append(Vector2(static_cast<real_t>(e->x), static_cast<real_t>(e->z)));
			}
		}
		if (e->net_timer > 0.0 && st.net_dps > 0.0) {
			hurt_fast(e, st.net_dps * dt);
		}
		if (e->blind_timer > 0.0) {
			e->blind = mind(1.0, e->blind + BLIND_RISE * dt);
		} else {
			e->blind = maxd(0.0, e->blind - BLIND_FADE * dt);
		}

		if (e->net_timer > 0.0) {
			end_akira_slide(e);
			e->vx *= net_drag;
			e->vz *= net_drag;
			e->spin *= net_drag;
		} else if (spec->monster) {
			if (!bomber_fuses.is_empty() && spec->kind == "bomber" && bomber_fuses.has(spec->id)) {
				_steer_bomber(e, dt, steering_car, st, world, bomber_fuses[spec->id]);
			} else if (on_monster_steer.is_valid()) {
				on_monster_steer.call(e);
			}
		} else if (spec->kind_code == FastEnemySpec::KIND_BIKE) {
			_steer_bike(e, dt, car, st, world, on_akira);
		} else {
			_steer_car(e, dt, car, st, world);
		}

		e->x += e->vx * dt;
		e->z += e->vz * dt;

		if (world) {
			double cnx = 0.0, cnz = 0.0;
			bool chard = false;
			if (world->resolve_fast(e->x, e->z, spec->radius, cnx, cnz, chard)) {
				const double fx = std::sin(e->heading);
				const double fz = std::cos(e->heading);
				const double into = e->vx * cnx + e->vz * cnz;
				if (into < 0.0) {
					const double impact = -into;
					e->vx -= into * cnx * 1.2;
					e->vz -= into * cnz * 1.2;
					if (e->akira_state == FastEnemy::AKIRA_SLIDING) {
						end_akira_slide(e);
					}
					if (chard && e->wall_hit_cooldown <= 0.0 && impact > ENEMY_SOLID_MIN_SPEED) {
						const int hit_face = classify_face(-cnx, -cnz, fx, fz, fz, -fx);
						const double frac = enemy_solid_damage_fraction(impact) * face_vuln(hit_face);
						if (frac > 0.0) {
							e->wall_hit_cooldown = ENEMY_WALL_HIT_COOLDOWN;
							double dmg = e->max_hp * frac;
							if (frac >= 1.0) dmg = maxd(dmg, e->hp);
							hurt_fast(e, dmg);
							e->flinch = 1.0;
							e->reel = maxd(e->reel, clampd(frac, 0.2, 0.9));
							if (on_bump.is_valid()) {
								on_bump.call(e, clampd(frac, 0.25, 1.0));
							}
						}
					}
				}
				const double cross = cnx * fz - cnz * fx;
				const double slide_side = cross >= 0.0 ? -1.0 : 1.0;
				if (e->avoid_state == FastEnemy::AVOID_FREE) {
					e->avoid_side = slide_side;
				}
				commit_avoid(e, maxd(e->avoid_timer, AVOID_CONTACT_SECONDS));
				const double tx = -cnz * e->avoid_side;
				const double tz = cnx * e->avoid_side;
				e->vx += tx * 1.6;
				e->vz += tz * 1.6;
			}
			if (world_obj && world->may_shove_fast(e->x, e->z, spec->radius, 0.0)) {
				world_obj->call("shove_enemy", e, spec->radius, spec->mass);
			}
		}

		_collide_with_car(e, car, car_obj, st, damage_scale, on_player_hit, on_bump, false, &steering_car);

		if (spec->kind_code == FastEnemySpec::KIND_BIKE) {
			_update_biker_pipe(e, dt, car, smoke, damage_scale, on_throw_pipe, on_throw_molotov);
			_update_akira_fx(e, dt, car, smoke, on_scrape);
			if (spec->molotov) {
				_update_torch(e, dt, smoke);
			}
		}

		if (has_tracks && !spec->monster) {
			_update_enemy_tracks(e, car, track_min_step, track_time, false);
		}

		e->dust_timer -= dt;
		if (e->dust_timer <= 0.0) {
			e->dust_timer = DUST_INTERVAL;
			const double spd = std::sqrt(e->vx * e->vx + e->vz * e->vz);
			if (smoke && spd > 6.0 && std::abs(e->x - car.x) < DUST_VISIBLE_RANGE && std::abs(e->z - car.z) < DUST_VISIBLE_RANGE) {
				const double back = spec->half_length;
				const double dx = e->x - std::sin(e->heading) * back + rand_signed(spec->half_width);
				const double dz = e->z - std::cos(e->heading) * back + rand_signed(spec->half_width);
				smoke->emit(
					FastSmoke::PUFF_DUST,
					dx, FastTerrain::ground_height(dx, dz) + 0.3, dz,
					e->vx * 0.2, 0.8, e->vz * 0.2,
					0.5 + spec->radius * 0.25, 0.9, 1.3, 0.4, 0.2
				);
			}
		}
	}

	rebuild_grid_from_cache(car.x, car.z);
	_separate_fast();
	sweep_dead(active, wrecks, on_wreck, on_kill);
	if (!grid_valid) {
		sync_active_cache(active);
		rebuild_grid_from_cache(car.x, car.z);
	}

	// Update wrecks
	for (int i = static_cast<int>(wrecks.size()) - 1; i >= 0; --i) {
		Variant wv = wrecks[i];
		FastEnemy *e = Object::cast_to<FastEnemy>(static_cast<Object *>(wv));
		const FastEnemySpec *spec = e->spec_ptr;
		const bool is_bike = spec->kind_code == FastEnemySpec::KIND_BIKE;
		e->wreck -= dt;
		e->wreck_age += dt;
		e->hit_cooldown -= dt;
		e->flinch = maxd(maxd(0.0, e->flinch - dt * 4.0), 1.0 - e->wreck / WRECK_FUSE);

		const double spin_target = e->wreck_side * spec->wreck_spin * (is_bike ? std::exp(-BIKE_SPIN_FADE * e->wreck_age) : 1.0);
		e->spin = damp(e->spin, spin_target, WRECK_SPIN_UP, dt);
		e->heading += e->spin * dt;

		const double veer = e->wreck_side * WRECK_VEER * std::exp(-WRECK_VEER_FADE * e->wreck_age) * dt;
		const double c = std::cos(veer);
		const double s = std::sin(veer);
		const double nvx = e->vx * c + e->vz * s;
		const double nvz = e->vz * c - e->vx * s;
		const double fx = std::sin(e->heading);
		const double fz = std::cos(e->heading);
		const double forward = (nvx * fx + nvz * fz) * std::exp(-(is_bike ? BIKE_SLIDE_DRAG : WRECK_ROLL_DRAG) * dt);
		const double slip = (nvx * fz - nvz * fx) * std::exp(-(is_bike ? BIKE_SLIDE_DRAG : WRECK_SLIDE_DRAG) * dt);
		e->vx = fx * forward + fz * slip;
		e->vz = fz * forward - fx * slip;
		e->x += e->vx * dt;
		e->z += e->vz * dt;
		if (is_bike) {
			e->tilt = damp(e->tilt, e->wreck_side * BIKE_LAY_ANGLE, BIKE_LAY_RATE, dt);
		} else {
			e->tilt = damp(e->tilt, clampd(-slip * WRECK_TILT_PER_SLIP, -WRECK_TILT_MAX, WRECK_TILT_MAX), 9.0, dt);
		}

		if (world) {
			double cnx = 0.0, cnz = 0.0;
			bool chard = false;
			if (world->resolve_fast(e->x, e->z, spec->radius, cnx, cnz, chard)) {
				const double into = e->vx * cnx + e->vz * cnz;
				if (into < 0.0) {
					e->vx -= into * cnx * 1.2;
					e->vz -= into * cnz * 1.2;
					if (into < -WRECK_CRASH_SPEED) {
						e->wreck = 0.0;
					}
				}
			}
			if (world_obj && world->may_shove_fast(e->x, e->z, spec->radius, 0.0)) {
				world_obj->call("shove_enemy", e, spec->radius, spec->mass);
			}
		}

		_collide_with_car(e, car, car_obj, st, damage_scale, on_player_hit, on_bump, true, nullptr);
		_bump_into_fast(e, on_bump);
		if (has_tracks) {
			_update_enemy_tracks(e, car, track_min_step, track_time, true);
		}

		e->fx_timer -= dt;
		if (e->fx_timer <= 0.0) {
			e->fx_timer = WRECK_FX_INTERVAL;
			if (std::abs(e->x - car.x) < DUST_VISIBLE_RANGE && std::abs(e->z - car.z) < DUST_VISIBLE_RANGE) {
				const double spd = std::sqrt(e->vx * e->vx + e->vz * e->vz);
				const double sx = e->x + rand_signed(spec->half_length) * fx + rand_signed(spec->half_width) * fz;
				const double sz = e->z + rand_signed(spec->half_length) * fz - rand_signed(spec->half_width) * fx;
				const double gnd = FastTerrain::ground_height(sx, sz);
				if (smoke && spd > 4.0) {
					smoke->emit(
						FastSmoke::PUFF_DUST,
						sx, gnd + 0.3, sz,
						e->vx * 0.15, 1.0, e->vz * 0.15,
						0.5 + spec->radius * 0.3, 1.1, UtilityFunctions::randf_range(0.9, 1.5), 0.5, 0.2
					);
				}
				const double cooked = e->wreck_age / maxd(0.001, e->wreck_age + maxd(0.0, e->wreck));
				if (smoke && UtilityFunctions::randf() < cooked) {
					const bool burning = e->wreck < WRECK_FUSE || UtilityFunctions::randf() < cooked * 0.3;
					smoke->emit(
						burning ? FastSmoke::PUFF_FIRE : FastSmoke::PUFF_SOOT,
						e->x, gnd + 0.6 + spec->radius * 0.3, e->z,
						e->vx * 0.3, UtilityFunctions::randf_range(1.5, 3.5), e->vz * 0.3,
						0.3 + spec->radius * 0.18, 1.2,
						burning ? UtilityFunctions::randf_range(0.25, 0.45) : UtilityFunctions::randf_range(0.6, 1.0),
						0.8, burning ? 1.5 : 0.8
					);
				}
				if (is_bike && spd > 3.0 && on_scrape.is_valid()) {
					on_scrape.call(wv);
				}
			}
		}

		if (e->wreck > 0.0) continue;
		const int wlast = static_cast<int>(wrecks.size()) - 1;
		wrecks[i] = wrecks[wlast];
		wrecks.pop_back();
		e->life = FastEnemy::LIFE_GONE;
		if (on_kill.is_valid()) {
			on_kill.call(wv);
		}
	}

	if (freeze_braking > 0) {
		const double hold = std::exp(-freeze_braking * dt);
		refresh_active();
		for (int i = 0; i < active_count; ++i) {
			auto *e = active_ptrs[i];
			if (e->seize_timer <= 0 || e->spec_ptr->anchored) continue;
			e->chill_buildup = 0;
			e->vx *= hold;
			e->vz *= hold;
		}
	}

	out_car_x = car.x;
	out_car_z = car.z;
	out_car_vx = car.vx;
	out_car_vz = car.vz;
	out_car_yaw_rate = car.yaw_rate;
	out_car_dirty = car.dirty;
	return car.dirty;
}

void FastEnemySystem::_draw_enemy_fast(FastEnemy *e, double time_s) {
	const FastEnemySpec *spec = e->spec_ptr;
	const int slot = spec->batch_slot;
	if (slot < 0 || slot >= vehicle_batch_count) return;
	const bool is_bike = spec->kind_code == FastEnemySpec::KIND_BIKE;
	const double loose = maxd(maxd(e->blind, e->reel), e->oil_slip * 0.9) * spec->sway;
	const double yaw = e->heading + std::sin(e->sway_phase + 1.3) * SWAY_FISHTAIL * loose;
	double sh = 0.0, spitch = 0.0, sroll = 0.0;
	FastTerrain::sample_slope(e->x, e->z, yaw, spec->half_length, spec->half_width, sh, spitch, sroll);
	const double net_struggle = e->net_timer > 0.0 ? (0.035 * std::sin(time_s * 38.0 + e->flank * 13.0)) : 0.0;
	const double shake = e->flinch * 0.07 * std::sin(time_s * 55.0 + e->flank * 9.0) + net_struggle;
	const double lean = clampd((e->vx * std::cos(e->heading) - e->vz * std::sin(e->heading)) * 0.02, -0.3, 0.3);
	const double sway = std::sin(e->sway_phase) * (is_bike ? BIKE_SWAY_ROLL : CAR_SWAY_ROLL) * loose;
	const double akira = is_bike ? e->akira_blend : 0.0;
	const double akira_roll = -e->akira_dir * AKIRA_LEAN_ANGLE * akira;
	const double effective_lean = lerpd(lean, akira_roll, akira);
	const double roll = sroll + effective_lean + sway + shake;
	const double bike_lift = 0.08 * akira;

	active_batches[slot].push_ypr(
		static_cast<float>(e->x), static_cast<float>(sh + bike_lift), static_cast<float>(e->z),
		static_cast<float>(yaw), static_cast<float>(spitch), static_cast<float>(roll),
		static_cast<float>(1.0 + shake), static_cast<float>(1.0 - shake), static_cast<float>(1.0 + shake)
	);
	if (!is_bike) return;

	const double blind = smoothstep_d(0.0, 1.0, e->blind);
	const double wiggle = time_s * 11.0 + e->flank * 9.0;
	const Transform3D mount = FastMultiMesh::make_sim_transform(
		static_cast<float>(e->x), static_cast<float>(sh + bike_lift), static_cast<float>(e->z),
		static_cast<float>(yaw), static_cast<float>(spitch), static_cast<float>(roll),
		1.0f, 1.0f, 1.0f
	);
	double seat_yaw = std::sin(wiggle * 0.73) * RIDER_WIGGLE_YAW * blind;
	double seat_pitch = RIDER_RECOIL * blind;
	double seat_roll = std::sin(wiggle) * RIDER_WIGGLE_ROLL * blind;

	if (akira > 0.001) {
		seat_yaw += -e->akira_dir * 0.44 * akira;
		seat_pitch += -0.32 * akira;
		seat_roll += e->akira_dir * 0.28 * akira;
	}

	const double weapon_side = e->pipe_side;
	const bool choking = e->blind >= BLIND_NO_THROW;
	if (!choking && akira < 0.35) {
		if (e->pipe_state == FastEnemy::PIPE_WINDUP) {
			const double u = smoothstep_d(0.0, 1.0, 1.0 - clampd(e->pipe_timer / PIPE_WINDUP_SECONDS, 0.0, 1.0));
			seat_yaw -= weapon_side * 0.32 * u;
			seat_pitch -= 0.14 * u;
		} else if (e->pipe_state == FastEnemy::PIPE_FOLLOW) {
			const double f = clampd(e->pipe_timer / PIPE_FOLLOW_SECONDS, 0.0, 1.0);
			seat_yaw += weapon_side * 0.35 * f;
			seat_roll += weapon_side * 0.14 * f;
		}
	}

	const Transform3D seat = riders_batch.push_under(
		mount,
		static_cast<float>(RIDER_SEAT_X), static_cast<float>(RIDER_SEAT_Y), static_cast<float>(RIDER_SEAT_Z),
		static_cast<float>(seat_yaw), static_cast<float>(seat_pitch), static_cast<float>(seat_roll),
		1.0f, 1.0f, 1.0f
	);

	const double sides[2] = {-1.0, 1.0};
	for (int si = 0; si < 2; ++si) {
		const double side = sides[si];
		double leg_yaw = 0.0, leg_pitch = 0.0, leg_roll = 0.0, leg_sz = 1.0;
		if (akira > 0.001) {
			if (side * e->akira_dir > 0.0) {
				leg_yaw = side * 0.78 * akira;
				leg_pitch = 0.44 * akira;
				leg_roll = -side * 0.42 * akira;
				leg_sz = lerpd(1.0, 1.22, akira);
			} else {
				leg_pitch = -0.10 * akira;
			}
		}
		(void)legs_batch.push_under(
			seat,
			static_cast<float>(side * RIDER_HIP_X), static_cast<float>(RIDER_HIP_Y), static_cast<float>(RIDER_HIP_Z),
			static_cast<float>(leg_yaw), static_cast<float>(leg_pitch), static_cast<float>(leg_roll),
			1.0f, 1.0f, static_cast<float>(leg_sz)
		);
	}

	const bool has_pipe_in_hand = (!choking) && (akira < 0.35)
		&& (e->pipe_state == FastEnemy::PIPE_WINDUP || (e->pipe_state == FastEnemy::PIPE_IDLE && e->pipe_cooldown <= PIPE_REDRAW_SECONDS));

	for (int si = 0; si < 2; ++si) {
		const double side = sides[si];
		double arm_yaw = side * lerpd(ARM_GRIP_YAW, ARM_COVER_YAW, blind);
		double arm_pitch = lerpd(ARM_GRIP_PITCH, ARM_COVER_PITCH, blind) + (std::sin(wiggle * 1.7 + side) * ARM_RUB - side * 0.07) * blind;
		double arm_len = lerpd(ARM_GRIP_LENGTH, ARM_COVER_LENGTH, blind);
		const bool is_throw_arm = (side * weapon_side > 0.0) && !choking && akira < 0.35;
		double pipe_yaw = 0.0, pipe_pitch = 0.0;

		if (is_throw_arm) {
			if (e->pipe_state == FastEnemy::PIPE_IDLE) {
				if (has_pipe_in_hand) {
					arm_yaw = side * 0.45;
					arm_pitch = 0.30;
					arm_len = 1.0;
					pipe_yaw = side * 0.2;
					pipe_pitch = -0.65;
				}
			} else if (e->pipe_state == FastEnemy::PIPE_WINDUP) {
				const double u = smoothstep_d(0.0, 1.0, 1.0 - clampd(e->pipe_timer / PIPE_WINDUP_SECONDS, 0.0, 1.0));
				arm_yaw = side * lerpd(0.45, 2.05, u);
				arm_pitch = lerpd(0.30, -1.05, u);
				arm_len = 1.08;
				pipe_yaw = side * lerpd(0.2, 0.35, u);
				pipe_pitch = lerpd(-0.65, 0.35, u);
			} else {
				const double f = clampd(e->pipe_timer / PIPE_FOLLOW_SECONDS, 0.0, 1.0);
				arm_yaw = side * lerpd(ARM_GRIP_YAW, 1.15, f);
				arm_pitch = lerpd(ARM_GRIP_PITCH, -0.05, f);
				arm_len = lerpd(ARM_GRIP_LENGTH, 1.18, f);
			}
		}
		if (akira > 0.001 && !choking) {
			arm_yaw = lerpd(arm_yaw, side * 0.16 + e->akira_dir * 0.22, akira);
			arm_pitch = lerpd(arm_pitch, 0.56, akira);
			arm_len = lerpd(arm_len, 1.24, akira);
		}
		const Transform3D arm_xf = arms_batch.push_under(
			seat,
			static_cast<float>(side * RIDER_SHOULDER_X), static_cast<float>(RIDER_SHOULDER_Y), static_cast<float>(RIDER_SHOULDER_Z),
			static_cast<float>(arm_yaw), static_cast<float>(arm_pitch), 0.0f,
			1.0f, 1.0f, static_cast<float>(arm_len)
		);
		if (is_throw_arm && has_pipe_in_hand) {
			FastMultiMesh &wbatch = spec->molotov ? bottles_batch : pipes_batch;
			(void)wbatch.push_under(arm_xf, 0.0f, 0.0f, 0.72f, static_cast<float>(pipe_yaw), static_cast<float>(pipe_pitch), 0.0f, 1.0f, 1.0f, 1.0f);
		}
	}
}

void FastEnemySystem::_draw_wreck_fast(FastEnemy *e, double time_s) {
	const FastEnemySpec *spec = e->spec_ptr;
	const int slot = spec->batch_slot;
	if (slot < 0 || slot >= vehicle_batch_count) return;
	double sh = 0.0, spitch = 0.0, sroll = 0.0;
	FastTerrain::sample_slope(e->x, e->z, e->heading, spec->half_length, spec->half_width, sh, spitch, sroll);
	const double shake = e->flinch * 0.07 * std::sin(time_s * 55.0 + e->flank * 9.0);
	const double lift = spec->half_width * std::abs(std::sin(e->tilt));

	float cr = 0.0f, cg = 0.0f, cb = 0.0f, ca = 1.0f;
	if (e->wreck_age < WRECK_FLASH_TOTAL) {
		const double cycle_t = std::fmod(maxd(0.0, e->wreck_age), WRECK_FLASH_PERIOD);
		if (cycle_t < WRECK_FLASH_ON) {
			const double u = cycle_t / WRECK_FLASH_ON;
			cr = static_cast<float>(1.0 - smoothstep_d(0.75, 1.0, u) * 0.15);
			cg = static_cast<float>(1.0 - smoothstep_d(0.18, 0.50, u));
			cb = 0.0f;
			ca = 0.0f;
		} else {
			cr = 0.0f; cg = 0.0f; cb = 1.0f; ca = 0.0f;
		}
	}
	const double pop = 1.0 + WRECK_FLASH_SCALE_POP * static_cast<double>(cr);
	wreck_batches[slot].push_ypr_custom(
		static_cast<float>(e->x), static_cast<float>(sh + lift), static_cast<float>(e->z),
		static_cast<float>(e->heading), static_cast<float>(spitch), static_cast<float>(sroll + e->tilt + shake),
		static_cast<float>((1.0 + shake) * pop), static_cast<float>((1.0 - shake) * pop), static_cast<float>((1.0 + shake) * pop),
		cr, cg, cb, ca
	);
}

int FastEnemySystem::render_enemies(const Array &active, const Array &wrecks, double time_s, Array monsters_out) {
	monsters_out.clear();
	for (int s = 0; s < vehicle_batch_count; ++s) {
		active_batches[s].begin();
		wreck_batches[s].begin();
	}
	riders_batch.begin();
	legs_batch.begin();
	arms_batch.begin();
	pipes_batch.begin();
	bottles_batch.begin();

	const bool cull = view.active;
	const double vcx = view.cx;
	const double vcz = view.cz;
	const double vux = view.ux;
	const double vuz = view.uz;
	const double reach_u = view.half_u + ENEMY_VIEW_PAD;
	const double reach_v = view.half_v + ENEMY_VIEW_PAD;

	const int an = active.size();
	for (int i = 0; i < an; ++i) {
		Variant v = active[i];
		FastEnemy *e = Object::cast_to<FastEnemy>(static_cast<Object *>(v));
		if (cull) {
			const double dx = e->x - vcx;
			const double dz = e->z - vcz;
			if (std::abs(dx * vux + dz * vuz) > reach_u || std::abs(dx * vuz - dz * vux) > reach_v) continue;
		}
		if (e->spec_ptr->monster) {
			monsters_out.append(v);
		} else {
			_draw_enemy_fast(e, time_s);
		}
	}

	const int wn = wrecks.size();
	if (wn > 0) {
		FastEnemy *wptrs[MAX_ENEMIES];
		const int wcap = std::min(wn, MAX_ENEMIES);
		for (int i = 0; i < wcap; ++i) {
			wptrs[i] = Object::cast_to<FastEnemy>(static_cast<Object *>(wrecks[i]));
		}
		for (int pass = 0; pass < 2; ++pass) {
			const bool want_flashing = (pass == 0);
			for (int i = 0; i < wcap; ++i) {
				FastEnemy *e = wptrs[i];
				if ((e->wreck_age < WRECK_FLASH_TOTAL) != want_flashing) continue;
				if (cull) {
					const double dx = e->x - vcx;
					const double dz = e->z - vcz;
					if (std::abs(dx * vux + dz * vuz) > reach_u || std::abs(dx * vuz - dz * vux) > reach_v) continue;
				}
				_draw_wreck_fast(e, time_s);
			}
		}
	}

	int mask = 0;
	for (int s = 0; s < vehicle_batch_count; ++s) {
		if (active_batches[s].commit() > 0) mask |= (1 << s);
		if (wreck_batches[s].commit() > 0) mask |= (1 << (8 + s));
	}
	if (riders_batch.commit() > 0) mask |= (1 << 16);
	if (legs_batch.commit() > 0) mask |= (1 << 17);
	if (arms_batch.commit() > 0) mask |= (1 << 18);
	if (pipes_batch.commit() > 0) mask |= (1 << 19);
	if (bottles_batch.commit() > 0) mask |= (1 << 20);
	return mask;
}

PackedVector2Array FastEnemySystem::drain_flashovers() {
	PackedVector2Array out = flashovers;
	flashovers.clear();
	return out;
}

PackedVector2Array FastEnemySystem::drain_static_jolts() {
	PackedVector2Array out = static_jolts;
	static_jolts.clear();
	return out;
}

PackedVector2Array FastEnemySystem::drain_shatters() {
	PackedVector2Array out = shatters;
	shatters.clear();
	return out;
}

PackedFloat64Array FastEnemySystem::drain_track_segments() {
	PackedFloat64Array out = track_segments;
	track_segments.clear();
	return out;
}

void FastEnemySystem::pack_raider_coats(const RID &clumps_mm, const RID &ice_mm, float time_s,
		const Color &ember_col, const Color &toxic_col, const Color &static_col, float freeze_buildup, float min_ice) {
	static constexpr double clumps[][3] = {
		{-0.70, 0.55, 0.34}, {0.70, 0.10, 0.38}, {-0.40, -0.65, 0.36},
		{0.45, 0.85, 0.28}, {0.05, -0.15, 0.30}
	};
	coat_clumps.begin_for(clumps_mm, true);
	coat_ice.begin_for(ice_mm, false);
	refresh_active();
	const int tick = int(time_s * 16.0);
	for (int i = 0; i < active_count; ++i) {
		const auto *e = active_ptrs[i];
		const bool ember = e->ember_timer > 0, toxic = e->toxic_timer > 0;
		const double ice = e->seize_timer > 0 ? 1.0 : e->chill_buildup / maxd(freeze_buildup, 0.0001);
		if (!(ember || toxic || e->static_charge > 0 || ice > min_ice) || !view.in_view(e->x, e->z, 6)) continue;
		const auto *spec = e->spec_ptr;
		const double ground = FastTerrain::ground_height(e->x, e->z);
		if (ember || toxic) {
			const double fx = std::sin(e->heading), fz = std::cos(e->heading);
			const double throb = 1.0 + 0.22 * std::sin(time_s * 9.0 + i);
			for (int c = 0; c < 5; ++c) {
				const bool red = ember && (!toxic || c % 2 == 0);
				const Color &tint = red ? ember_col : toxic_col;
				const double across = clumps[c][0] * spec->half_width, along = clumps[c][1] * spec->half_length;
				const double rad = clumps[c][2] * mind(spec->height, 2.4) * (red ? throb : 1);
				coat_clumps.push_ypr_color(e->x + fx * along + fz * across, ground + spec->height * 0.92,
						e->z + fz * along - fx * across, e->heading, 0, 0, rad, rad * 0.7, rad,
						tint.r, tint.g, tint.b, tint.a);
			}
		}
		for (int f = 0; f < std::ceil(e->static_charge * 5.0); ++f) {
			const double roll = hash2(tick + f * 13, i), turn = roll * kTau;
			const double out = 1 + 0.4 * hash2(f, tick);
			const Color tint = f % 2 ? Color(1, 1, 1) : static_col;
			coat_clumps.push_ypr_color(e->x + std::sin(turn) * spec->half_width * out,
					ground + spec->height * (0.5 + 0.7 * std::fmod(roll * 7, 1.0)),
					e->z + std::cos(turn) * spec->half_length * out, turn, roll * 3, 0, 0.12, 0.12, 0.75,
					tint.r, tint.g, tint.b, tint.a);
		}
		if (ice > min_ice) {
			const double tall = spec->height * 1.25 * mind(ice, 1);
			coat_ice.push_ypr(e->x, ground + tall * 0.5, e->z, e->heading, 0, 0,
					spec->half_width * 2.5, tall, spec->half_length * 2.3);
		}
	}
	coat_clumps.commit();
	coat_ice.commit();
}

void FastEnemySystem::pack_vehicle_lamps(const RID &beam_mm, const RID &glow_mm, float lamps_on,
		float car_x, float car_z, float car_heading, float car_hl, float car_hw,
		const Dictionary &own_glows, const PackedStringArray &unlit_kinds) {
	lamp_beams.begin_for(beam_mm, false);
	lamp_glows.begin_for(glow_mm, true);
	auto glow = [&](double x, double y, double z, double w, double h, const Color &c) {
		lamp_glows.push_ypr_color(x, y, z, 0, 0, 0, w, h, 1, c.r, c.g, c.b, 1);
	};
	auto pair = [&](double x, double z, double fx, double fz, double hl, double hw) {
		const double y = FastTerrain::ground_height(x, z) + 0.8;
		glow(x + fx * hl, y, z + fz * hl, hw * 2 + 1.5, 1.5, Color(1, 0.93, 0.76));
		glow(x - fx * hl, y, z - fz * hl, hw * 2 + 1.1, 1.1, Color(1, 0.16, 0.1));
	};
	if (lamps_on > 0.01f) {
		refresh_active();
		pair(car_x, car_z, std::sin(double(car_heading)), std::cos(double(car_heading)), car_hl, car_hw);
		for (int i = 0; i < active_count && lamp_beams.count < lamp_beams.capacity; ++i) {
			const auto *e = active_ptrs[i];
			if (e->life != FastEnemy::LIFE_ACTIVE) continue;
			const auto *spec = e->spec_ptr;
			const double fx = std::sin(e->heading), fz = std::cos(e->heading);
			if (own_glows.has(spec->id)) {
				const Array glows = own_glows[spec->id];
				const double ground = FastTerrain::ground_height(e->x, e->z);
				for (int j = 0; j < glows.size() && lamp_glows.count < lamp_glows.capacity; ++j) {
					const Array g = glows[j];
					if (g.size() < 3) continue;
					const Vector3 at = g[0];
					const double metres = g[2];
					glow(e->x + fx * at.z + fz * at.x, ground + at.y, e->z + fz * at.z - fx * at.x,
							metres, metres, g[1]);
				}
				continue;
			}
			if (unlit_kinds.has(spec->kind)) continue;
			const double reach = 6 + spec->half_length * 2.2, width = 2.2 + spec->half_width * 2.6;
			const double ahead = spec->half_length + reach * 0.5;
			const double x = e->x + fx * ahead, z = e->z + fz * ahead;
			float *dst = lamp_beams.alloc_slot();
			dst[0] = fz * width; dst[1] = 0; dst[2] = -fx * reach; dst[3] = x;
			dst[4] = 0;          dst[5] = 8; dst[6] = 0;           dst[7] = FastTerrain::ground_height(x, z);
			dst[8] = fx * width; dst[9] = 0; dst[10] = fz * reach; dst[11] = -z;
			pair(e->x, e->z, fx, fz, spec->half_length, spec->half_width);
		}
	}
	lamp_beams.commit();
	lamp_glows.commit();
}

PackedInt32Array FastEnemySystem::evict_farthest_for_room(int count, float car_x, float car_z,
		const PackedStringArray &keep_kinds) {
	PackedInt32Array result;
	if (count <= 0) return result;
	refresh_active();
	double distances[MAX_ENEMIES] = {};
	for (int i = 0; i < active_count; ++i) {
		const auto *e = active_ptrs[i];
		const auto *s = e->spec_ptr;
		if (s->monster || !s->recycles || s->kind_code == FastEnemySpec::KIND_RIG || keep_kinds.has(s->kind)) continue;
		const double dx = e->x - car_x, dz = e->z - car_z, d2 = dx * dx + dz * dz;
		if (d2 <= 55 * 55 || (view.active && view.in_view(e->x, e->z, 8))) continue;
		// These properties belong to the Enemy script subclass.
		if (bool(e->get("keep")) || int(e->get("tier")) > 0 || bool(e->get("final_boss"))) continue;
		distances[i] = d2;
	}
	for (int n = active_count; n > 0 && result.size() < count; --n) {
		const int index = std::max_element(distances, distances + n) - distances;
		if (distances[index] == 0) break;
		result.push_back(index);
		distances[index] = distances[n - 1];
	}
	return result;
}

bool FastEnemySystem::has_monster_state(int state) {
	refresh_active();
	for (int i = 0; i < active_count; ++i) {
		if (active_ptrs[i]->mon_state == state) return true;
	}
	return false;
}

void FastEnemySystem::_bind_methods() {
	ClassDB::bind_method(D_METHOD("has_monster_state", "state"), &FastEnemySystem::has_monster_state);
	ClassDB::bind_method(D_METHOD("set_active", "active"), &FastEnemySystem::set_active);
	ClassDB::bind_method(D_METHOD("set_freeze_braking", "rate"), &FastEnemySystem::set_freeze_braking);
	ClassDB::bind_method(D_METHOD("configure_bombers", "fuse_by_id", "prime_range", "hurt_frac", "prime_speed_mult", "on_fx"), &FastEnemySystem::configure_bombers);
	ClassDB::bind_method(D_METHOD("drive_toward_one", "e", "tx", "tz", "desired_dist", "dt", "world_fast_obj", "speed_mult", "coolant_chill", "oil_slip"), &FastEnemySystem::drive_toward_one);
	ClassDB::bind_method(D_METHOD("pack_raider_coats", "clumps_mm", "ice_mm", "time_s", "ember_col", "toxic_col", "static_col", "freeze_buildup", "min_ice"), &FastEnemySystem::pack_raider_coats);
	ClassDB::bind_method(D_METHOD("pack_vehicle_lamps", "beam_mm", "glow_mm", "lamps_on", "car_x", "car_z", "car_heading", "car_hl", "car_hw", "own_glows", "unlit_kinds"), &FastEnemySystem::pack_vehicle_lamps);
	ClassDB::bind_method(D_METHOD("evict_farthest_for_room", "count", "car_x", "car_z", "keep_kinds"), &FastEnemySystem::evict_farthest_for_room);
	ClassDB::bind_method(D_METHOD("setup_vehicle_batch", "slot", "active_mm", "wreck_mm", "spec_obj"), &FastEnemySystem::setup_vehicle_batch);
	ClassDB::bind_method(D_METHOD("setup_rider_batches", "riders_mm", "legs_mm", "arms_mm", "pipes_mm", "bottles_mm"), &FastEnemySystem::setup_rider_batches);
	ClassDB::bind_method(D_METHOD("set_mix_table", "valid", "damage_mult", "linger_mult", "blind_mult",
			"charge_rate_mult", "seize_rate_mult", "bonus_dps", "ignite", "drag_bonus", "vuln_bonus", "sway_bonus"), &FastEnemySystem::set_mix_table);
	ClassDB::bind_method(D_METHOD("set_view", "active", "cx", "cz", "ux", "uz", "hu", "hv"), &FastEnemySystem::set_view);
	ClassDB::bind_method(D_METHOD("clear_state"), &FastEnemySystem::clear_state);
	ClassDB::bind_method(D_METHOD("invalidate_grid"), &FastEnemySystem::invalidate_grid);
	ClassDB::bind_method(D_METHOD("hurt_enemy", "enemy_obj", "amount", "is_impact"), &FastEnemySystem::hurt_enemy, DEFVAL(false));
	ClassDB::bind_method(D_METHOD("first_within", "active", "x", "z", "pad"), &FastEnemySystem::first_within);
	ClassDB::bind_method(D_METHOD("all_within", "active", "x", "z", "pad"), &FastEnemySystem::all_within);
	ClassDB::bind_method(D_METHOD("hurt_area", "active", "x", "z", "radius", "damage"), &FastEnemySystem::hurt_area);
	ClassDB::bind_method(D_METHOD("ignite_area", "active", "x", "z", "radius", "duration"), &FastEnemySystem::ignite_area);
	ClassDB::bind_method(D_METHOD("snare_area", "active", "x", "z", "radius", "duration", "initial_impact"), &FastEnemySystem::snare_area, DEFVAL(false));
	ClassDB::bind_method(D_METHOD("sweep_dead", "active", "wrecks", "on_wreck", "on_kill"), &FastEnemySystem::sweep_dead);
	ClassDB::bind_method(D_METHOD("update_enemies", "dt", "active", "wrecks", "car_obj", "stats_arr",
			"world_obj", "fast_world_obj", "fast_smoke_obj", "damage_scale",
			"on_player_hit", "on_wreck", "on_bump", "on_scrape", "on_kill",
			"on_throw_pipe", "on_akira", "on_throw_molotov", "on_monster_steer",
			"has_tracks", "track_min_step", "track_time"), &FastEnemySystem::update_enemies);
	ClassDB::bind_method(D_METHOD("render_enemies", "active", "wrecks", "time_s", "monsters_out"), &FastEnemySystem::render_enemies);
	ClassDB::bind_method(D_METHOD("get_car_x"), &FastEnemySystem::get_car_x);
	ClassDB::bind_method(D_METHOD("get_car_z"), &FastEnemySystem::get_car_z);
	ClassDB::bind_method(D_METHOD("get_car_vx"), &FastEnemySystem::get_car_vx);
	ClassDB::bind_method(D_METHOD("get_car_vz"), &FastEnemySystem::get_car_vz);
	ClassDB::bind_method(D_METHOD("get_car_yaw_rate"), &FastEnemySystem::get_car_yaw_rate);
	ClassDB::bind_method(D_METHOD("has_events"), &FastEnemySystem::has_events);
	ClassDB::bind_method(D_METHOD("drain_flashovers"), &FastEnemySystem::drain_flashovers);
	ClassDB::bind_method(D_METHOD("drain_static_jolts"), &FastEnemySystem::drain_static_jolts);
	ClassDB::bind_method(D_METHOD("drain_shatters"), &FastEnemySystem::drain_shatters);
	ClassDB::bind_method(D_METHOD("drain_track_segments"), &FastEnemySystem::drain_track_segments);
}

} // namespace godot
