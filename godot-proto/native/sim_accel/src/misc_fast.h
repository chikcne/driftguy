#pragma once

#include "enemies_fast.h"
#include "terrain_fast.h"
#include "world_fast.h"

#include <cstdint>
#include <deque>
#include <vector>

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/aabb.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/projection.hpp>
#include <godot_cpp/variant/rid.hpp>
#include <godot_cpp/variant/string.hpp>
#include <godot_cpp/variant/transform3d.hpp>
#include <godot_cpp/variant/vector2.hpp>

namespace godot {

// ---------------------------------------------------------------------------
// FastTracks: native ring-buffer skid-track geometry & incremental GPU patcher
// ---------------------------------------------------------------------------
class FastTracks : public RefCounted {
	GDCLASS(FastTracks, RefCounted)

public:
	struct WindowMax {
		struct Entry {
			int64_t stamp;
			double val;
		};
		std::deque<Entry> dq;

		void clear() { dq.clear(); }
		inline void push(int64_t stamp, double val, int window) {
			while (!dq.empty() && dq.back().val <= val) {
				dq.pop_back();
			}
			dq.push_back({stamp, val});
			const int64_t cutoff = stamp - window;
			while (!dq.empty() && dq.front().stamp <= cutoff) {
				dq.pop_front();
			}
		}
		inline double top() const { return dq.empty() ? 0.0 : dq.front().val; }
	};

	int max_quads = 2400;
	double lift = 0.065;
	int cursor = 0;
	int dirty_from = 0;
	int dirty_count = 0;
	int64_t written = 0;
	PackedVector3Array verts;
	PackedVector2Array uvs;
	WindowMax bounds[6];

	void setup(int p_max_quads, double p_lift);
	void clear();
	void add_segment(double x0, double z0, double x1, double z1, double half_width,
			double t0, double t1, double i0, double i1);
	void add_segments_batch(const PackedFloat64Array &segs);
	// Patches GPU vertex/UV regions directly when can_patch is true; returns true if rebuilt needed.
	bool flush_to_mesh(const RID &mesh_rid, bool can_patch);
	AABB compute_bounds() const;
	PackedVector3Array get_verts() const { return verts; }
	PackedVector2Array get_uvs() const { return uvs; }
	int get_dirty_count() const { return dirty_count; }

protected:
	static void _bind_methods();

private:
	void _write_quad(double x0, double z0, double x1, double z1,
			double dx, double dz, double length, double half_width,
			double t0, double t1, double i0, double i1);
};

// ---------------------------------------------------------------------------
// FastLooseBody + FastLoose: native 120 Hz rigid-body physics for loose debris
// ---------------------------------------------------------------------------
#define LOOSE_PROP(Type, Name, Default) \
	Type Name = Default; \
	void set_##Name(Type v) { Name = v; } \
	Type get_##Name() const { return Name; }

class FastLooseBody : public RefCounted {
	GDCLASS(FastLooseBody, RefCounted)

public:
	static constexpr int BODY_AWAKE = 0;
	static constexpr int BODY_ASLEEP = 1;
	static constexpr int BODY_DEAD = 2;

	String kind;
	void set_kind(const String &v) { kind = v; }
	String get_kind() const { return kind; }

	LOOSE_PROP(double, x, 0.0)
	LOOSE_PROP(double, y, 0.0)
	LOOSE_PROP(double, z, 0.0)
	LOOSE_PROP(double, vx, 0.0)
	LOOSE_PROP(double, vy, 0.0)
	LOOSE_PROP(double, vz, 0.0)
	LOOSE_PROP(double, qx, 0.0)
	LOOSE_PROP(double, qy, 0.0)
	LOOSE_PROP(double, qz, 0.0)
	LOOSE_PROP(double, qw, 1.0)
	LOOSE_PROP(double, wx, 0.0)
	LOOSE_PROP(double, wy, 0.0)
	LOOSE_PROP(double, wz, 0.0)
	LOOSE_PROP(double, scale, 1.0)
	LOOSE_PROP(double, scale_y, 1.0)
	LOOSE_PROP(double, origin, 0.0)
	LOOSE_PROP(double, mass, 1.0)
	LOOSE_PROP(double, inertia, 1.0)
	LOOSE_PROP(double, reach, 1.0)
	LOOSE_PROP(double, girth, 0.5)
	LOOSE_PROP(int, state, BODY_AWAKE)
	LOOSE_PROP(double, calm, 0.0)
	LOOSE_PROP(double, max_hp, 0.0)
	LOOSE_PROP(double, hp, 0.0)
	LOOSE_PROP(double, flinch, 0.0)
	LOOSE_PROP(int, drops_given, 0)

	PackedFloat32Array points;
	void set_points(const PackedFloat32Array &v) { points = v; }
	PackedFloat32Array get_points() const { return points; }

protected:
	static void _bind_methods();
};

#undef LOOSE_PROP

class FastLoose : public RefCounted {
	GDCLASS(FastLoose, RefCounted)

public:
	double leftover = 0.0;
	// Packed wreck hit events (9 doubles each: x, y, z, vx, vz, yaw, damage, drops, destroyed)
	PackedFloat64Array wreck_events_packed;

	void reset() {
		leftover = 0.0;
		wreck_events_packed.clear();
	}

	// Returns true if any body moved or was removed (dirty).
	bool step_bodies(double dt, double focus_x, double focus_z, Array bodies, Object *fast_world_obj);
	PackedFloat64Array drain_wreck_events();

protected:
	static void _bind_methods();

private:
	static inline void orient(const FastLooseBody *b, double out[9]);
	static inline void punch(FastLooseBody *b, double rx, double ry, double rz, double jx, double jy, double jz);
	void damage_wreck(FastLooseBody *b, double damage);
	void integrate(FastLooseBody *b, double dt, const FastWorld *world);
};

// ---------------------------------------------------------------------------
// FastHud: native 3D->2D projection & clustering for enemy bars & arrows
// ---------------------------------------------------------------------------
class FastHud : public RefCounted {
	GDCLASS(FastHud, RefCounted)

public:
	// Returns flat PackedFloat32Array with 7 floats per bar: (px, py, w, h, frac, flinch, style).
	static PackedFloat32Array compute_health_bars(
			const Array &enemies,
			const Array &loose_bodies,
			const Transform3D &inv_cam,
			const Projection &cam_proj,
			const Vector2 &vp_size);

	// Returns flat PackedFloat32Array with 6 floats per arrow: (px, py, angle, sc, alpha, pack).
	static PackedFloat32Array compute_indicator_arrows(
			const PackedFloat64Array &points,
			bool allow_pack,
			double car_x,
			double car_z,
			const Transform3D &inv_cam,
			const Projection &cam_proj,
			const Vector2 &vp_size,
			double cx,
			double cy,
			double reach_x,
			double reach_y,
			double min_scale);

	// Extracts (x, z) pairs for all enemies not in skipped_set (empty fast-path skips dict check).
	static PackedFloat64Array gather_enemy_points(const Array &enemies, const Array &tracked_members);

protected:
	static void _bind_methods();
};

} // namespace godot
