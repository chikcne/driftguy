#pragma once

#include "terrain_fast.h"

#include <cstdint>
#include <unordered_set>
#include <vector>

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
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

	// gx0/gz0 already include Route's origin.
	PackedVector2Array path_coords_grid(const PackedFloat64Array &path_z, const PackedFloat64Array &path_s,
			double path_x0, double step, double gx0, double gz0, double cell, int side, double reach) const;
	// Append side path_style_at values (one per column) after side^2 UVs for UV2.
	// Returns Mesh.ARRAY_MAX slots. CUSTOM0 uses RGBA_FLOAT (RGB input gets W=0).
	Array build_ground_arrays(int base_ix, int base_iz, int side, float cell_size,
			const PackedVector2Array &path_corners, const PackedFloat32Array &field, bool has_field) const;

	// In chunk iteration order: [PackedFloat64Array cols, PackedFloat64Array roots,
	// optional Array rooted_objects]. Cols and trailing dyn_cols: x,z,r,hard,flat.
	// Roots: x,z,r,hold,id (World's 40-bit ids fit doubles). Omit uprooted
	// records or mark_uprooted(id). Optional objects align with root records.
	// Origin is in cell indices (_grid_ox, _grid_oz). Returns in order:
	// col_start,x,z,r,hard,flat, root_start,x,z,r,hold,id,root_objects.
	Array build_collider_grid(const Array &chunk_col_data, const PackedFloat32Array &dyn_cols,
			float grid_origin_x, float grid_origin_z, int grid_cells, float cell_size);
	// Offsets and counts are in instances. Target is transform-only, 12 floats each.
	int pack_visible_scenery(const PackedFloat32Array &chunk_transforms, const PackedInt32Array &chunk_offsets,
			const PackedInt32Array &chunk_counts, const PackedByteArray &visible_chunks, const RID &multimesh_rid);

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
			bool &out_avoiding, bool scripted = false) const;

	// Returns true if (mx, mz, radius + plow_extend) may overlap any non-uprooted
	// rooted plant or any loose body; when false, World.shove() is guaranteed a no-op.
	bool may_shove_fast(double mx, double mz, double radius, double plow_extend = 0.0) const;

	// Conservative broad phase. Exact lava, skin and frost rules stay in Lava.
	PackedInt32Array lava_raiders(const Array &active, double highest, double skin, const PackedFloat64Array &slag) const;
	PackedFloat32Array lava_drops(const PackedFloat32Array &drops, double highest) const;
	double nearest_path_sample(const PackedFloat64Array &z, double x0, double step, double gx, double gz) const;

	Array step_ground_fires(PackedFloat64Array state, double dt, double light_every, double ignite_every, double puff_rate,
			double car_x, double car_z, bool view_active, double cx, double cz, double ux, double uz, double half_u, double half_v) const;

	bool any_enemy_in_box(const Array &active, double x, double z, double half_extent) const;

	// GDScript-friendly wrappers
	double cached_lava_depth(double x, double z, double level, const PackedFloat64Array &cells, const PackedFloat64Array &shape) const;
	int patch_at(double x, double z, const PackedFloat64Array &circles) const;
	PackedFloat64Array resolve_xy(double x, double z, double radius) const;
	PackedFloat64Array steer_around_obstacles_xy(
			double x, double z, double heading, double desired_heading,
			double radius, double speed, double mass, double turn_rate,
			double target_dist, double prev_side) const;

protected:
	static void _bind_methods();

private:
	int grid_span = GRID_SPAN;
	double grid_cell = COLLIDER_CELL;
	sim_fast::FastMultiMesh scenery;

	static inline double ray_free_dist(const double *obs_x, const double *obs_z, const double *obs_r,
			int obs_count, double ux, double uz, double max_dist, bool scripted);
};

} // namespace godot
