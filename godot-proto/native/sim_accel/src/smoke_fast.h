#pragma once

#include "terrain_fast.h"

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_color_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/rid.hpp>
#include <godot_cpp/variant/vector3.hpp>

namespace godot {

struct FastSmokeSample {
	double total = 0.0;
	double oil = 0.0;
	double burning_oil = 0.0;
	double black_ice = 0.0;
	double pitch = 0.0;
	double steam = 0.0;
	int dominant_kind = 0;
	double dominant_strength = 0.0;
	double pull_x = 0.0;
	double pull_z = 0.0;
	double by_comp[9] = {0.0};
};

class FastSmoke : public RefCounted {
	GDCLASS(FastSmoke, RefCounted)

public:
	static constexpr int COMP_COUNT = 9;
	static constexpr int BIT_VAPOR = 1 << 3;
	static constexpr int BIT_STATIC = 1 << 4;
	static constexpr int BIT_COOLANT = 1 << 5;
	static constexpr int BIT_RESIN = 1 << 8;

	static constexpr int FX_NONE = 0;
	static constexpr int FX_CINDERS = 1 << 0;
	static constexpr int FX_SPARKS = 1 << 1;
	static constexpr int FX_SOOT = 1 << 2;
	static constexpr int FX_FROST_MIST = 1 << 3;
	static constexpr int FX_VORTEX_SWIRL = 1 << 4;
	static constexpr int FX_OIL_DROPLETS = 1 << 5;

	static constexpr int COLOR_MODE_SOLID = 0;
	static constexpr int COLOR_MODE_AGE_FADE = 1;
	static constexpr int COLOR_MODE_SWIRL = 2;

	static constexpr int PUFF_WHITE = 0;
	static constexpr int PUFF_STEAM = 10;
	static constexpr int SMOKE_DAMAGE_KINDS = 160;
	static constexpr int PUFF_OIL = 160;
	static constexpr int PUFF_BURNING_OIL = 161;
	static constexpr int PUFF_BLACK_ICE = 162;
	static constexpr int PUFF_PITCH = 163;
	static constexpr int DAMAGING_KINDS = 164;
	static constexpr int PUFF_DUST = 164;
	static constexpr int PUFF_FIRE = 165;
	static constexpr int PUFF_SOOT = 166;
	static constexpr int PUFF_SPARK = 167;
	static constexpr int PUFF_MIST = 168;
	static constexpr int TOTAL_KINDS = 169;

	static constexpr int REACT_NONE = 0;
	static constexpr int REACT_VAPOR_POP = 1;
	static constexpr int REACT_STATIC_SURGE = 2;
	static constexpr int REACT_SURGE_COOLDOWN = 3;

	static constexpr int MAX_PUFFS = 2200;
	static constexpr int MAX_DENSE = 1800;
	static constexpr int MAX_DUST = 600;
	static constexpr double GRID_CELL = 4.0;
	static constexpr int GRID_SPAN = 128;
	static constexpr int GRID_HALF = 64;
	static constexpr int WAVE_SIZE = 4096;
	static constexpr int WAVE_MASK = 4095;
	static constexpr int WAVE_QUARTER = 1024;

	static inline bool is_slick(int k) {
		return k >= PUFF_OIL && k <= PUFF_PITCH;
	}

	int count = 0;
	float px[MAX_PUFFS] = {};
	float py[MAX_PUFFS] = {};
	float pz[MAX_PUFFS] = {};
	float vx[MAX_PUFFS] = {};
	float vy[MAX_PUFFS] = {};
	float vz[MAX_PUFFS] = {};
	float age[MAX_PUFFS] = {};
	float life[MAX_PUFFS] = {};
	float start_radius[MAX_PUFFS] = {};
	float growth[MAX_PUFFS] = {};
	float radius[MAX_PUFFS] = {};
	float density[MAX_PUFFS] = {};
	float strength[MAX_PUFFS] = {};
	float heat[MAX_PUFFS] = {};
	float vigor[MAX_PUFFS] = {};
	float floor_y[MAX_PUFFS] = {};
	float seed_arr[MAX_PUFFS] = {};
	uint8_t kind[MAX_PUFFS] = {};
	uint8_t phase[MAX_PUFFS] = {};
	float flow_x[MAX_PUFFS] = {};
	float flow_y[MAX_PUFFS] = {};
	float flow_z[MAX_PUFFS] = {};
	float burn_age[MAX_PUFFS] = {};
	uint8_t burn_spread[MAX_PUFFS] = {};
	float burn_fx[MAX_PUFFS] = {};
	uint8_t react_kind[MAX_PUFFS] = {};
	float react_age[MAX_PUFFS] = {};
	float slope_pitch[MAX_PUFFS] = {};
	float slope_roll[MAX_PUFFS] = {};

	// Kind lookup tables (size TOTAL_KINDS).
	float look_r[TOTAL_KINDS] = {};
	float look_g[TOTAL_KINDS] = {};
	float look_b[TOTAL_KINDS] = {};
	float look_a[TOTAL_KINDS] = {};
	float look_glow[TOTAL_KINDS] = {};
	float look_sec_r[TOTAL_KINDS] = {};
	float look_sec_g[TOTAL_KINDS] = {};
	float look_sec_b[TOTAL_KINDS] = {};
	float look_sec_a[TOTAL_KINDS] = {};
	float look_sec_mix[TOTAL_KINDS] = {};
	uint8_t look_color_mode[TOTAL_KINDS] = {};
	int32_t kind_mask[TOTAL_KINDS] = {};
	float kind_spark_interval[TOTAL_KINDS] = {};
	float kind_pull_force[TOTAL_KINDS] = {};
	float kind_turbulence[TOTAL_KINDS] = {};
	int32_t kind_ambient_fx[TOTAL_KINDS] = {};
	float kind_ambient_fx_rate[TOTAL_KINDS] = {};

	float wave[WAVE_SIZE] = {};
	int32_t grid_head[GRID_SPAN * GRID_SPAN] = {};
	int32_t grid_next[MAX_PUFFS] = {};
	int grid_origin_x = 0;
	int grid_origin_z = 0;
	double grid_reach = 0.0;
	int frame = 0;
	Vector3 drift = Vector3(0, 0, 0);

	bool mix_dry_lightning = false;
	bool mix_black_ice = false;
	bool mix_blister_cloud = false;
	bool mix_pitch_pit = false;
	double dry_lightning_cd = 0.0;
	double ambient_fx_cd = 0.0;
	double oil_drop_cd = 0.0;
	int burning_oil_count = 0;
	int slick_count = 0;
	int react_active_count = 0;

	bool prewarm_active = false;
	Vector3 prewarm_pos = Vector3(0, 0, 0);

	sim_fast::FastMultiMesh dense_mm;
	sim_fast::FastMultiMesh dense_shadow, dense_lod;
	float lod_radius_threshold = 0;
	sim_fast::FastMultiMesh dust_mm;
	sim_fast::FastView view;

	PackedVector2Array vapor_blasts;
	PackedVector2Array steam_flashes;
	PackedVector2Array static_surges;
	PackedVector2Array dry_lightning_bolts;

	FastSmoke();

	void setup(const RID &p_dense_mm, const RID &p_dust_mm);
	// Both optional targets use the same 20-float layout as dense_mm.
	void set_dense_shadow_multimesh(const RID &shadow_mm);
	void set_dense_lod_multimesh(const RID &lod_mm, float lod_radius_threshold);
	void set_kind_tables(
		const PackedColorArray &p_colors,
		const PackedFloat32Array &p_glows,
		const PackedColorArray &p_sec_colors,
		const PackedFloat32Array &p_sec_mix,
		const PackedByteArray &p_color_mode,
		const PackedInt32Array &p_mask,
		const PackedFloat32Array &p_spark_interval,
		const PackedFloat32Array &p_pull_force,
		const PackedFloat32Array &p_turbulence,
		const PackedInt32Array &p_ambient_fx,
		const PackedFloat32Array &p_ambient_fx_rate
	);
	void set_mix_flags(bool p_dry_lightning, bool p_black_ice, bool p_blister_cloud, bool p_pitch_pit);
	void set_prewarm(bool p_active, const Vector3 &p_pos);
	void set_view(bool p_active, double p_cx, double p_cz, double p_ux, double p_uz, double p_hu, double p_hv);
	void clear();

	void emit(int p_kind, double x, double y, double z, double p_vx, double p_vy, double p_vz,
			double p_radius, double p_growth, double p_life, double p_density, double p_heat);
	void emit_fireball_puffs(double x, double y, double z, double radius);
	void emit_kill_puffs(double x, double y, double z, double vx, double vz, double radius, int puff_count);

	// Returns Vector2i(dense_count, dust_count).
	Vector2i update_smoke(double dt, double t, double car_x, double car_z,
			double car_vx, double car_vz, double car_fx, double car_fz,
			double fan_power, double fan_range);

	void sample_fast(double x, double z, FastSmokeSample &out, double stir_vx, double stir_vz, double stir_gain);
	PackedFloat64Array sample_to_packed(double x, double z, double stir_vx, double stir_vz, double stir_gain);
	double sample_density(double x, double z) const;
	double obscuration_along_ray(double x0, double z0, double x1, double z1) const;
	void shockwave(double x, double z, double reach, double spd);
	int trigger_heat_at(double x, double z, double reach_pad, bool allow_vapor, bool allow_steam, bool allow_oil);
	int trigger_arc_at(double x, double z, double reach_pad, bool allow_conduit, bool allow_spark_oil);
	Vector3 find_nearest_oil(double x, double z, double max_range) const;

	int get_count() const { return count; }
	Vector3 get_drift() const { return drift; }
	bool has_reactions() const {
		return !vapor_blasts.is_empty() || !steam_flashes.is_empty()
			|| !static_surges.is_empty() || !dry_lightning_bolts.is_empty();
	}
	PackedFloat32Array get_px_array() const;
	PackedFloat32Array get_py_array() const;
	PackedFloat32Array get_pz_array() const;
	PackedByteArray get_kind_array() const;
	PackedFloat32Array get_start_radius_array() const;
	PackedFloat32Array get_density_array() const;
	PackedVector2Array drain_vapor_blasts();
	PackedVector2Array drain_steam_flashes();
	PackedVector2Array drain_static_surges();
	PackedVector2Array drain_dry_lightning_bolts();

protected:
	static void _bind_methods();

private:
	void _refresh_oil_slope(int i, double x, double z);
	void _remove_at(int i);
	void _refresh_grid_reach();
	void _rebuild_grid(double center_x, double center_z);
	void _ignite_puff(int idx, bool from_pitch);
	void _flash_to_steam(int idx);
	void _propagate_burning_oil(double dt);
	void _emit_ambient_fx(int i, int flags, double rate);
	void _propagate_reactions(double dt);
	static void _append_spaced(PackedVector2Array &arr, double x, double z, double min_dist);
};

} // namespace godot
