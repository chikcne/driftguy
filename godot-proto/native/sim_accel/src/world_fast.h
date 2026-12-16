#pragma once

#include "terrain_fast.h"

#include <cstdint>
#include <unordered_set>
#include <vector>

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_int64_array.hpp>

namespace godot {

class FastWorld : public RefCounted {
	GDCLASS(FastWorld, RefCounted)

public:
	static constexpr double COLLIDER_CELL = 16.0;
	static constexpr int GRID_SPAN = 24; // (VIEW_RADIUS_CHUNKS * 2 + 1) * 4 + GRID_MARGIN * 2 = 24
	static constexpr int AVOID_MAX_OBS = 48;
	static constexpr int MAX_LOOSE_BOUNDS = 128;

	int grid_ox = 0;
	int grid_oz = 0;
	std::vector<int32_t> col_start;
	std::vector<double> col_x;
	std::vector<double> col_z;
	std::vector<double> col_r;
	std::vector<uint8_t> col_hard;

	std::vector<int32_t> root_start;
	std::vector<double> root_x;
	std::vector<double> root_z;
	std::vector<double> root_r;
	std::vector<double> root_hold;
	std::vector<int64_t> root_id;
	std::vector<uint8_t> root_uprooted; // per entry in root_*
	std::unordered_set<int64_t> uprooted_ids;

	// Lightweight loose body bounds for fast shove early-out in C++ enemy update.
	struct LooseBound {
		double x = 0.0;
		double z = 0.0;
		double reach = 0.0;
	};
	int loose_count = 0;
	double loose_min_x = 0.0;
	double loose_max_x = 0.0;
	double loose_min_z = 0.0;
	double loose_max_z = 0.0;
	LooseBound loose_bounds[MAX_LOOSE_BOUNDS];

	FastWorld();

	void clear_grid();
	void reset_uprooted();
	void mark_uprooted(int64_t plant_id);
	void sync_grid(int ox, int oz,
			const PackedInt32Array &p_col_start,
			const PackedFloat64Array &p_col_x,
			const PackedFloat64Array &p_col_z,
			const PackedFloat64Array &p_col_r,
			const PackedByteArray &p_col_hard,
			const PackedInt32Array &p_root_start,
			const PackedFloat64Array &p_root_x,
			const PackedFloat64Array &p_root_z,
			const PackedFloat64Array &p_root_r,
			const PackedFloat64Array &p_root_hold,
			const PackedInt64Array &p_root_id);

	void clear_loose_bounds();
	void sync_loose_bounds(const PackedFloat64Array &xs, const PackedFloat64Array &zs, const PackedFloat64Array &reaches);
	void add_loose_bound(double x, double z, double reach);

	// Direct C++ hot-path methods (called by FastEnemySystem, FastCombat, etc.)
	bool resolve_fast(double &bx, double &bz, double radius, double &out_nx, double &out_nz, bool &out_hard) const;

	void steer_around_obstacles_fast(
			double x,
			double z,
			double heading,
			double desired_heading,
			double radius,
			double speed,
			double mass,
			double turn_rate,
			double target_dist,
			double prev_side,
			double &out_heading,
			double &out_speed_factor,
			double &out_side_bias,
			bool &out_avoiding) const;

	// Returns true if (mx, mz, radius + plow_extend) may overlap any non-uprooted
	// rooted plant or any loose body; when false, World.shove() is guaranteed a no-op.
	bool may_shove_fast(double mx, double mz, double radius, double plow_extend = 0.0) const;

	// GDScript-friendly wrappers
	PackedFloat64Array resolve_xy(double x, double z, double radius) const;
	PackedFloat64Array steer_around_obstacles_xy(
			double x, double z, double heading, double desired_heading,
			double radius, double speed, double mass, double turn_rate,
			double target_dist, double prev_side) const;

protected:
	static void _bind_methods();

private:
	static inline double ray_free_dist(const double *obs_x, const double *obs_z, const double *obs_r,
			int obs_count, double ux, double uz, double max_dist);
};

} // namespace godot
