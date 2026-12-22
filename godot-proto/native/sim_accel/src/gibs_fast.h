#pragma once

#include "smoke_fast.h"
#include "terrain_fast.h"

#include <string>
#include <unordered_map>
#include <vector>

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/color.hpp>
#include <godot_cpp/variant/packed_color_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/rid.hpp>
#include <godot_cpp/variant/string.hpp>
#include <godot_cpp/variant/transform3d.hpp>
#include <godot_cpp/variant/variant.hpp>

namespace godot {

class FastGibs : public RefCounted {
	GDCLASS(FastGibs, RefCounted)

public:
	static constexpr int SHAPE_BOX = 0;
	static constexpr int SHAPE_WHEEL = 1;
	static constexpr int SHAPE_PIPE = 2;
	static constexpr int SHAPE_SPIKE = 3;
	static constexpr int SHAPE_SKULL = 4;
	static constexpr int SHAPE_SPARK = 5;
	static constexpr int SHAPE_RIDER = 6;
	static constexpr int NUM_SHAPES = 7;

	static constexpr int MAX_GIBS = 640;
	static constexpr int THIN_HALF_AT = MAX_GIBS / 2;
	static constexpr int THIN_QUARTER_AT = MAX_GIBS * 3 / 4;

	static constexpr int MODE_AIR = 0;
	static constexpr int MODE_GROUND = 1;
	static constexpr int MODE_REST = 2;
	static constexpr int MODE_THROWN = 3;

	static constexpr int TRAIL_NONE = 0;
	static constexpr int TRAIL_SOOT = 1;
	static constexpr int TRAIL_FIRE = 2;

	struct PartData {
		int shape_id = 0;
		bool tinted = false;
		double sx = 1.0, sy = 1.0, sz = 1.0;
		double ax = 0.0, ay = 0.0, az = 0.0;
		float cr = 1.0f, cg = 1.0f, cb = 1.0f;
		double heft = 1.0;
		double clearance = 0.0;
		double rest_clearance = 0.0;
	};

	struct GibData {
		bool live = false;
		int shape_id = 0;
		bool tinted = false;
		int mode = MODE_AIR;
		double x = 0.0, y = 0.0, z = 0.0;
		double vx = 0.0, vy = 0.0, vz = 0.0;
		double yaw = 0.0, pitch = 0.0, roll = 0.0;
		double spin_yaw = 0.0, spin_pitch = 0.0, spin_roll = 0.0;
		float sx = 1.0f, sy = 1.0f, sz = 1.0f;
		float cr = 1.0f, cg = 1.0f, cb = 1.0f;
		double clearance = 0.0;
		double rest_clearance = 0.0;
		double age = 0.0;
		double life = 0.0;
		int trail = TRAIL_NONE;
		double trail_timer = 0.0;
		double damage = 0.0;
		Variant source_enemy;
		Transform3D rest_xform;
	};

	GibData pool[MAX_GIBS];
	sim_fast::FastMultiMesh batches[NUM_SHAPES];
	bool shape_tinted[NUM_SHAPES] = {true, false, true, true, true, false, false};
	sim_fast::FastView view;
	int cursor = 0;
	int live_count = 0;
	int spawned_this_frame = 0;
	bool drawn = false;
	int visible_mask = 0;
	std::unordered_map<std::string, std::vector<PartData>> recipes;

	FastGibs() = default;

	void setup_batch(int shape_id, const RID &mm_rid, bool tinted);
	void register_recipe(const String &kind, const PackedInt32Array &shape_ids,
			const PackedVector3Array &sizes, const PackedVector3Array &ats,
			const PackedColorArray &colors, const PackedFloat32Array &hefts,
			const PackedFloat32Array &clearances, const PackedFloat32Array &rest_clearances);
	void set_view(bool active, double cx, double cz, double ux, double uz, double hu, double hv);
	void clear();
	int prewarm(double sim_x, double y, double sim_z);
	int end_prewarm();

	void burst(const String &kind, double x, double z, double heading, double vx, double vz,
			double push_x, double push_z, double power, bool burning);
	void throw_rider(double x, double z, double heading, double vx, double vy, double vz, double from_y);
	void throw_pipe(double x, double y, double z, double vx, double vy, double vz,
			double yaw, double damage, const Variant &source_enemy);
	void throw_wrench(double x, double y, double z, double vx, double vy, double vz,
			double yaw, double damage, const Variant &source_enemy);
	void sparks(double x, double y, double z, int count, double spd, double vx, double vz);

	Array update_gibs(double dt, Object *smoke_obj, bool has_car,
			double car_x, double car_z, double car_vx, double car_vz, double car_heading);

	int get_live_count() const { return live_count; }
	int get_visible_mask() const { return visible_mask; }

protected:
	static void _bind_methods();

private:
	inline int _thinning_stride() const {
		if (spawned_this_frame < THIN_HALF_AT) return 1;
		if (spawned_this_frame < THIN_QUARTER_AT) return 2;
		return 4;
	}
	GibData &_take(int shape_id);
	void _fly(GibData &g, double dt, FastSmoke *smoke);
	void _settle(GibData &g, double dt);
	void _check_pipe_hit_car(GibData &g, double prev_x, double prev_y, double prev_z,
			double car_x, double car_z, double car_vx, double car_vz, double car_heading, Array &hits);
	void _commit_all();
};

} // namespace godot
