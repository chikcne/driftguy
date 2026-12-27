#pragma once

#include "smoke_fast.h"
#include "terrain_fast.h"
#include "world_fast.h"

#include <string>
#include <unordered_map>
#include <vector>

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>
#include <godot_cpp/variant/callable.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/rid.hpp>
#include <godot_cpp/variant/string.hpp>

namespace godot {

#define SIM_PROP_DEF(Type, Name, Default) \
	Type Name = Default; \
	void set_##Name(Type v) { Name = v; } \
	Type get_##Name() const { return Name; }

class FastEnemySpec : public RefCounted {
	GDCLASS(FastEnemySpec, RefCounted)

public:
	static constexpr int FACE_FRONT = 0;
	static constexpr int FACE_SIDE = 1;
	static constexpr int FACE_REAR = 2;

	static constexpr int KIND_BIKE = 0;
	static constexpr int KIND_BUGGY = 1;
	static constexpr int KIND_TRUCK = 2;
	static constexpr int KIND_INTERCEPTOR = 3;
	static constexpr int KIND_RIG = 4;
	static constexpr int KIND_OTHER = 5;

	String kind;
	String id;
	int kind_code = KIND_OTHER;
	int batch_slot = -1;

	void set_kind(const String &v);
	String get_kind() const { return kind; }
	void set_id(const String &v) { id = v; }
	String get_id() const { return id; }

	SIM_PROP_DEF(bool, molotov, false)
	SIM_PROP_DEF(bool, monster, false)
	SIM_PROP_DEF(bool, fragile, false)
	SIM_PROP_DEF(bool, recycles, true)
	SIM_PROP_DEF(bool, anchored, false)
	SIM_PROP_DEF(double, hit_scale, 1.0)
	SIM_PROP_DEF(double, radius, 1.0)
	SIM_PROP_DEF(double, hp, 10.0)
	SIM_PROP_DEF(double, speed, 10.0)
	SIM_PROP_DEF(double, accel, 10.0)
	SIM_PROP_DEF(double, turn, 2.0)
	SIM_PROP_DEF(double, grip, 2.0)
	SIM_PROP_DEF(double, damage, 5.0)
	SIM_PROP_DEF(double, scrap, 1.0)
	SIM_PROP_DEF(double, half_length, 1.0)
	SIM_PROP_DEF(double, half_width, 0.5)
	SIM_PROP_DEF(double, height, 1.8)
	SIM_PROP_DEF(double, mass, 1.0)
	SIM_PROP_DEF(double, sway, 0.5)
	SIM_PROP_DEF(double, wreck_seconds, 1.0)
	SIM_PROP_DEF(double, wreck_spin, 2.0)
	SIM_PROP_DEF(double, front_armor, 0.0)
	SIM_PROP_DEF(double, side_armor, 0.0)
	SIM_PROP_DEF(double, rear_armor, 0.0)
	SIM_PROP_DEF(double, front_bonus, 0.0)
	SIM_PROP_DEF(double, side_bonus, 0.0)
	SIM_PROP_DEF(double, rear_bonus, 0.0)
	SIM_PROP_DEF(double, ram_arc, 14.0)

	inline double armor_for_face(int face) const {
		if (face == FACE_FRONT) return front_armor;
		if (face == FACE_SIDE) return side_armor;
		return rear_armor;
	}

	inline double bonus_for_face(int face) const {
		if (face == FACE_FRONT) return front_bonus;
		if (face == FACE_SIDE) return side_bonus;
		return rear_bonus;
	}

protected:
	static void _bind_methods();
};

class FastEnemy : public RefCounted {
	GDCLASS(FastEnemy, RefCounted)

public:
	static constexpr int LIFE_ACTIVE = 0;
	static constexpr int LIFE_WRECK = 1;
	static constexpr int LIFE_GONE = 2;
	static constexpr int LIFE_BURROWED = 3;

	static constexpr int AI_SETUP = 0;
	static constexpr int AI_CHARGE = 1;
	static constexpr int AI_RECOVER = 2;

	static constexpr int PIPE_IDLE = 0;
	static constexpr int PIPE_WINDUP = 1;
	static constexpr int PIPE_FOLLOW = 2;

	static constexpr int AVOID_FREE = 0;
	static constexpr int AVOID_COMMITTED = 1;

	static constexpr int AKIRA_OFF = 0;
	static constexpr int AKIRA_SLIDING = 1;

	Ref<FastEnemySpec> spec_ref;
	FastEnemySpec *spec_ptr = nullptr;

	void set_spec(const Ref<FastEnemySpec> &v) {
		spec_ref = v;
		spec_ptr = v.ptr();
	}
	Ref<FastEnemySpec> get_spec() const { return spec_ref; }

	SIM_PROP_DEF(double, x, 0.0)
	SIM_PROP_DEF(double, z, 0.0)
	SIM_PROP_DEF(double, bar_lift, 0.0)
	SIM_PROP_DEF(double, heading, 0.0)
	SIM_PROP_DEF(double, vx, 0.0)
	SIM_PROP_DEF(double, vz, 0.0)
	SIM_PROP_DEF(double, hp, 10.0)
	SIM_PROP_DEF(double, max_hp, 10.0)
	SIM_PROP_DEF(int, life, LIFE_ACTIVE)
	SIM_PROP_DEF(double, hit_cooldown, 0.0)
	SIM_PROP_DEF(double, blind_timer, 0.0)
	SIM_PROP_DEF(double, slow_timer, 0.0)
	SIM_PROP_DEF(double, ember_timer, 0.0)
	SIM_PROP_DEF(double, toxic_timer, 0.0)
	SIM_PROP_DEF(double, vapor_timer, 0.0)
	SIM_PROP_DEF(double, static_charge, 0.0)
	SIM_PROP_DEF(double, chill_timer, 0.0)
	SIM_PROP_DEF(double, chill_buildup, 0.0)
	SIM_PROP_DEF(double, seize_timer, 0.0)
	SIM_PROP_DEF(double, ferro_timer, 0.0)
	SIM_PROP_DEF(double, brimstone_timer, 0.0)
	SIM_PROP_DEF(double, phosphorus_timer, 0.0)
	SIM_PROP_DEF(double, phosphorus_fx_timer, 0.0)
	SIM_PROP_DEF(double, resin_timer, 0.0)
	SIM_PROP_DEF(double, mix_timer, 0.0)
	SIM_PROP_DEF(double, mix_drag, 0.0)
	SIM_PROP_DEF(double, mix_vuln, 0.0)
	SIM_PROP_DEF(double, mix_sway, 0.0)
	SIM_PROP_DEF(double, black_ice_timer, 0.0)
	SIM_PROP_DEF(double, pitch_timer, 0.0)
	SIM_PROP_DEF(double, oil_timer, 0.0)
	SIM_PROP_DEF(double, oil_slip, 0.0)
	SIM_PROP_DEF(double, oil_spin_dir, 1.0)
	SIM_PROP_DEF(double, burn_timer, 0.0)
	SIM_PROP_DEF(double, burn_fx_timer, 0.0)
	SIM_PROP_DEF(double, net_timer, 0.0)
	SIM_PROP_DEF(double, saw_cooldown, 0.0)
	SIM_PROP_DEF(double, flash_cooldown, 0.0)
	SIM_PROP_DEF(double, flinch, 0.0)
	SIM_PROP_DEF(double, dust_timer, 0.0)
	SIM_PROP_DEF(double, flank, 0.0)
	SIM_PROP_DEF(double, knock_x, 0.0)
	SIM_PROP_DEF(double, knock_z, 0.0)
	SIM_PROP_DEF(double, blind, 0.0)
	SIM_PROP_DEF(double, reel, 0.0)
	SIM_PROP_DEF(double, spin, 0.0)
	SIM_PROP_DEF(double, sway_phase, 0.0)
	SIM_PROP_DEF(double, sway_rate, 6.0)
	SIM_PROP_DEF(double, bump_cooldown, 0.0)
	SIM_PROP_DEF(double, wall_hit_cooldown, 0.0)
	SIM_PROP_DEF(double, wreck, 0.0)
	SIM_PROP_DEF(double, wreck_age, 0.0)
	SIM_PROP_DEF(double, wreck_side, 1.0)
	SIM_PROP_DEF(double, tilt, 0.0)
	SIM_PROP_DEF(double, fx_timer, 0.0)
	SIM_PROP_DEF(int, ai_state, AI_SETUP)
	SIM_PROP_DEF(double, ai_timer, 0.0)
	SIM_PROP_DEF(double, ai_side, 1.0)
	SIM_PROP_DEF(int, avoid_state, AVOID_FREE)
	SIM_PROP_DEF(double, avoid_side, 0.0)
	SIM_PROP_DEF(double, avoid_timer, 0.0)
	SIM_PROP_DEF(int, pipe_state, PIPE_IDLE)
	SIM_PROP_DEF(double, pipe_timer, 0.0)
	SIM_PROP_DEF(double, pipe_cooldown, 0.0)
	SIM_PROP_DEF(double, pipe_side, 1.0)
	SIM_PROP_DEF(int, akira_state, AKIRA_OFF)
	SIM_PROP_DEF(double, akira_timer, 0.0)
	SIM_PROP_DEF(double, akira_duration, 0.85)
	SIM_PROP_DEF(double, akira_dir, 1.0)
	SIM_PROP_DEF(double, akira_blend, 0.0)
	SIM_PROP_DEF(double, akira_cooldown, 0.0)
	SIM_PROP_DEF(double, akira_dust_timer, 0.0)
	SIM_PROP_DEF(double, akira_spark_timer, 0.0)
	SIM_PROP_DEF(int, avoid_phase, 0)
	SIM_PROP_DEF(bool, avoid_cached, false)
	SIM_PROP_DEF(bool, avoid_hit, false)
	SIM_PROP_DEF(double, avoid_delta, 0.0)
	SIM_PROP_DEF(double, avoid_speed, 1.0)
	SIM_PROP_DEF(double, avoid_bias, 0.0)
	SIM_PROP_DEF(double, torch_timer, 0.0)
	SIM_PROP_DEF(int, mon_state, 0)
	SIM_PROP_DEF(double, mon_timer, 0.0)
	SIM_PROP_DEF(double, mon_cooldown, 0.0)
	SIM_PROP_DEF(double, mon_x, 0.0)
	SIM_PROP_DEF(double, mon_z, 0.0)
	SIM_PROP_DEF(double, mon_anim, 0.0)
	SIM_PROP_DEF(double, mon_phase, 0.0)

	// Fast native track state (replaces 4 Packed*Arrays per enemy)
	double track_hx[4] = {0.0, 0.0, 0.0, 0.0};
	double track_hz[4] = {0.0, 0.0, 0.0, 0.0};
	double track_times[4] = {0.0, 0.0, 0.0, 0.0};
	double track_intensities[4] = {0.0, 0.0, 0.0, 0.0};
	uint8_t track_active[4] = {0, 0, 0, 0};
	bool track_any = false;

	void clear_tracks() {
		track_active[0] = 0;
		track_active[1] = 0;
		track_active[2] = 0;
		track_active[3] = 0;
		track_any = false;
	}

protected:
	static void _bind_methods();
};

#undef SIM_PROP_DEF

struct FastEnemyStats {
	double smoke_damage = 0.0;
	double compound_linger_scale = 1.0;
	double compound_power = 1.0;
	double static_charge_rate = 0.0;
	double static_jolt_damage = 0.0;
	double coolant_chill = 0.0;
	double coolant_seize_duration = 0.0;
	double blister_dps = 0.0;
	double oil_spin_torque = 0.0;
	double oil_slip = 0.0;
	double burning_oil_dps = 0.0;
	double flame_burn_dps = 0.0;
	double flame_dps = 0.0;
	double vapor_blast_damage = 0.0;
	double toxic_dps = 0.0;
	double flashover_damage = 0.0;
	double net_dps = 0.0;
	double brimstone_sway = 0.0;
	double ash_slow = 0.0;
	double ferro_drag = 0.0;
	double ferro_knockback = 0.0;
	double resin_drag = 0.0;
	double ram_front_armor = 0.0;
	double ram_front_bonus = 0.0;
	double ram_plow_mass = 1.0;
	double ram_plow_wedge = 0.0;
	double sandblast = 0.0;
	double net_vuln = 0.0;
	double brimstone_vuln = 0.0;
	double vapor_vuln = 0.0;
	double shatter_damage = 0.0;
	bool fuel_air = false;
	bool thermal_shock = false;
	bool white_phosphorus = false;
	bool slag_coat = false;
	bool ram_immune = false;
};

class FastEnemySystem : public RefCounted {
	GDCLASS(FastEnemySystem, RefCounted)

public:
	static constexpr int MAX_ENEMIES = 200;
	static constexpr int MAX_BATCHES = 8;
	static constexpr int SMOKE_DAMAGE_KINDS = 160;
	static constexpr double GRID_CELL = 4.0;
	static constexpr int GRID_SPAN = 128;
	static constexpr int GRID_HALF = 64;
	static constexpr double GRID_SLACK = 2.0;

	struct MixInfo {
		bool valid = false;
		bool ignite = false;
		float damage_mult = 1.0f;
		float linger_mult = 1.0f;
		float blind_mult = 1.0f;
		float charge_rate_mult = 1.0f;
		float seize_rate_mult = 1.0f;
		float bonus_dps = 0.0f;
		float drag_bonus = 0.0f;
		float vuln_bonus = 0.0f;
		float sway_bonus = 0.0f;
	};

	MixInfo mix_table[SMOKE_DAMAGE_KINDS];

	// MultiMesh render batches
	int vehicle_batch_count = 0;
	sim_fast::FastMultiMesh active_batches[MAX_BATCHES];
	sim_fast::FastMultiMesh wreck_batches[MAX_BATCHES];
	sim_fast::FastMultiMesh riders_batch;
	sim_fast::FastMultiMesh legs_batch;
	sim_fast::FastMultiMesh arms_batch;
	sim_fast::FastMultiMesh pipes_batch;
	sim_fast::FastMultiMesh bottles_batch;
	sim_fast::FastView view;

	// Broadphase grid + live cached pointers over active array
	int grid_head[GRID_SPAN * GRID_SPAN];
	int grid_next[MAX_ENEMIES];
	int grid_ox = -GRID_HALF;
	int grid_oz = -GRID_HALF;
	bool grid_valid = false;
	double grid_max_radius = 0.0;
	Ref<FastEnemy> active_refs[MAX_ENEMIES];
	FastEnemy *active_ptrs[MAX_ENEMIES] = {};
	int active_count = 0;
	int frame = 0;

	// Current vulnerability/shatter stats cached for hurt()
	double net_vuln = 0.0;
	double brimstone_vuln = 0.0;
	double vapor_vuln = 0.0;
	double shatter_damage = 0.0;

	// Queues drained by main.gd
	PackedVector2Array flashovers;
	PackedVector2Array static_jolts;
	PackedVector2Array shatters;

	// Track segments emitted during update_enemies (9 doubles per segment)
	PackedFloat64Array track_segments;

	// Updated car state after update_enemies
	double out_car_x = 0.0;
	double out_car_z = 0.0;
	double out_car_vx = 0.0;
	double out_car_vz = 0.0;
	double out_car_yaw_rate = 0.0;
	bool out_car_dirty = false;

	FastEnemySystem();

	void setup_vehicle_batch(int slot, const RID &active_mm, const RID &wreck_mm, Object *spec_obj);
	void setup_rider_batches(const RID &riders_mm, const RID &legs_mm, const RID &arms_mm,
			const RID &pipes_mm, const RID &bottles_mm);
	void set_mix_table(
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
			const PackedFloat32Array &sway_bonus);
	void set_view(bool active, double cx, double cz, double ux, double uz, double hu, double hv);
	void clear_state();
	void invalidate_grid() { grid_valid = false; }

	// Fast C++ damage / query / grid API (shared with GDScript and FastCombat)
	void hurt_fast(FastEnemy *e, double amount, bool is_impact = false);
	void hurt_enemy(Object *enemy_obj, double amount, bool is_impact = false);
	bool snare_fast(FastEnemy *e, double duration, bool initial_impact = false);
	void ignite_fast(FastEnemy *e, double duration);
	void stagger_fast(FastEnemy *e, double strength);

	void sync_active_cache(const Array &active);
	// Retain the live script Array. Call set_active once before the first
	// update, then invalidate_grid after swap-removals as usual.
	void set_active(const Array &active);
	void refresh_active();
	bool has_monster_state(int state);
	void set_freeze_braking(float rate) { freeze_braking = rate; }
	// Only ids in fuse_by_id use native steering. Supply resolved fuse_seconds
	// for driverless bomber specs, including variants, and specials.on_fx.
	void configure_bombers(const Dictionary &fuse_by_id, double prime_range, double hurt_frac,
			double prime_speed_mult, const Callable &on_fx);
	void drive_toward_one(Ref<FastEnemy> e, double tx, double tz, double desired_dist, double dt,
			Object *world_fast_obj, double speed_mult, double coolant_chill, double oil_slip);
	void pack_raider_coats(const RID &clumps_mm, const RID &ice_mm, float time_s, const Color &ember_col,
			const Color &toxic_col, const Color &static_col, float freeze_buildup, float min_ice);
	void pack_vehicle_lamps(const RID &beam_mm, const RID &glow_mm, float lamps_on, float car_x, float car_z,
			float car_heading, float car_hl, float car_hw, const Dictionary &own_glows, const PackedStringArray &unlit_kinds);
	// Selector only. Dismiss active[index] for each result in order. Indices
	// already account for each preceding swap-removal.
	PackedInt32Array evict_farthest_for_room(int count, float car_x, float car_z, const PackedStringArray &keep_kinds);
	void rebuild_grid_from_cache(double center_x, double center_z);
	void ensure_grid(const Array &active, double center_x, double center_z);
	FastEnemy *first_within_fast(double x, double z, double pad);
	void all_within_fast(double x, double z, double pad, std::vector<FastEnemy *> &out);
	FastEnemy *nearest_ferro_fast(double x, double z, double max_dist, FastEnemy *exclude);

	Variant first_within(const Array &active, double x, double z, double pad);
	Array all_within(const Array &active, double x, double z, double pad);
	void hurt_area(const Array &active, double x, double z, double radius, double damage);
	void ignite_area(const Array &active, double x, double z, double radius, double duration);
	int snare_area(const Array &active, double x, double z, double radius, double duration, bool initial_impact);
	void sweep_dead(Array active, Array wrecks, const Callable &on_wreck, const Callable &on_kill);

	// Full native update loop (returns car_dirty; call get_car_* and drain_track_segments)
	bool update_enemies(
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
			double track_time);

	// Full native MultiMesh rendering (returns visibility bitmask + fills monsters_to_draw)
	// Bit layout: bits 0..7 = active_batches, bits 8..15 = wreck_batches,
	// bits 16..20 = riders, legs, arms, pipes, bottles.
	int render_enemies(const Array &active, const Array &wrecks, double time_s, Array monsters_out);

	double get_car_x() const { return out_car_x; }
	double get_car_z() const { return out_car_z; }
	double get_car_vx() const { return out_car_vx; }
	double get_car_vz() const { return out_car_vz; }
	double get_car_yaw_rate() const { return out_car_yaw_rate; }
	bool has_events() const {
		return !flashovers.is_empty() || !static_jolts.is_empty() || !shatters.is_empty();
	}
	PackedVector2Array drain_flashovers();
	PackedVector2Array drain_static_jolts();
	PackedVector2Array drain_shatters();
	PackedFloat64Array drain_track_segments();

protected:
	static void _bind_methods();

private:
	// A weapon query can refresh the pointer list without rebuilding the
	// spatial grid. Subsequent coil jumps reuse the refreshed list.
	Array active_source;
	float freeze_braking = 0;
	Dictionary bomber_fuses;
	double bomber_range = 0, bomber_hurt_frac = 0, bomber_speed_mult = 1;
	Callable bomber_fx;
	sim_fast::FastMultiMesh coat_clumps, coat_ice, lamp_beams, lamp_glows;

	struct CarState {
		double x = 0.0;
		double z = 0.0;
		double vx = 0.0;
		double vz = 0.0;
		double heading = 0.0;
		double speed = 0.0;
		double yaw_rate = 0.0;
		bool dash_hit = false;
		bool dirty = false;
	};

	static inline int classify_face(double nx, double nz, double fx, double fz, double rx, double rz);
	static inline double face_vuln(int face);
	static inline double enemy_solid_damage_fraction(double impact_speed);
	static inline void end_akira_slide(FastEnemy *e);
	static inline void enter_ai(FastEnemy *e, int state);
	static inline void commit_avoid(FastEnemy *e, double seconds);
	static inline void tick_avoid(FastEnemy *e, double dt);
	static void begin_wreck(FastEnemy *e);

	void _steer_car(FastEnemy *e, double dt, const CarState &car, const FastEnemyStats &st, const FastWorld *world);
	void _steer_bike(FastEnemy *e, double dt, const CarState &car, const FastEnemyStats &st, const FastWorld *world, const Callable &on_akira);
	void _begin_akira_slide(FastEnemy *e, double dir, const Callable &on_akira);
	void _step_akira_slide(FastEnemy *e, double dt, const FastEnemyStats &st);
	void _drive_toward(FastEnemy *e, double dt, double target_x, double target_z,
			const FastEnemyStats &st, const FastWorld *world, double speed_mult, bool charging_target,
			bool special = false, double desired_dist = 999.0);
	void _steer_bomber(FastEnemy *e, double dt, const CarState &car, const FastEnemyStats &st,
			const FastWorld *world, double fuse);
	void _collide_with_car(FastEnemy *e, CarState &car, Object *car_obj, const FastEnemyStats &st,
			double damage_scale, const Callable &on_player_hit, const Callable &on_bump, bool wrecked, CarState *steering_car);
	void _update_biker_pipe(FastEnemy *e, double dt, const CarState &car, FastSmoke *smoke,
			double damage_scale, const Callable &on_throw_pipe, const Callable &on_throw_molotov);
	void _release_biker_pipe(FastEnemy *e, const CarState &car, FastSmoke *smoke,
			double damage_scale, const Callable &on_throw_pipe, const Callable &on_throw_molotov);
	void _update_akira_fx(FastEnemy *e, double dt, const CarState &car, FastSmoke *smoke, const Callable &on_scrape);
	void _update_torch(FastEnemy *e, double dt, FastSmoke *smoke);
	void _update_enemy_tracks(FastEnemy *e, const CarState &car, double track_min_step, double track_time, bool wrecked);
	void _mark_enemy_wheel(FastEnemy *e, int slot, double wx, double wz, double half_width,
			bool sliding, double intensity, double min_step_sq, double track_time);
	void _separate_fast();
	void _bump_into_fast(FastEnemy *wreck, const Callable &on_bump);
	void _draw_enemy_fast(FastEnemy *e, double time_s);
	void _draw_wreck_fast(FastEnemy *e, double time_s);
};

} // namespace godot
