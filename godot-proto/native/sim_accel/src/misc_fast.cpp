#include "misc_fast.h"

#include <algorithm>
#include <cmath>
#include <cstring>
#include <unordered_set>

#include <godot_cpp/classes/rendering_server.hpp>
#include <godot_cpp/core/class_db.hpp>

using namespace sim_fast;

namespace godot {

// ===========================================================================
// FastTracks
// ===========================================================================
namespace {
constexpr double TRACK_MAX_STEP = 6.0;
}

void FastTracks::setup(int p_max_quads, double p_lift) {
	max_quads = p_max_quads;
	lift = p_lift;
	cursor = 0;
	dirty_from = 0;
	dirty_count = 0;
	written = 0;
	verts.resize(max_quads * 6);
	uvs.resize(max_quads * 6);
	std::memset(verts.ptrw(), 0, sizeof(Vector3) * static_cast<size_t>(max_quads * 6));
	std::memset(uvs.ptrw(), 0, sizeof(Vector2) * static_cast<size_t>(max_quads * 6));
	for (int i = 0; i < 6; ++i) bounds[i].clear();
}

void FastTracks::clear() {
	cursor = 0;
	dirty_from = 0;
	dirty_count = 0;
	written = 0;
	if (!verts.is_empty()) {
		std::memset(verts.ptrw(), 0, sizeof(Vector3) * static_cast<size_t>(verts.size()));
	}
	if (!uvs.is_empty()) {
		std::memset(uvs.ptrw(), 0, sizeof(Vector2) * static_cast<size_t>(uvs.size()));
	}
	for (int i = 0; i < 6; ++i) bounds[i].clear();
}

void FastTracks::_write_quad(double x0, double z0, double x1, double z1,
		double dx, double dz, double length, double half_width,
		double t0, double t1, double i0, double i1) {
	const double sx = (dz / length) * half_width;
	const double sz = (-dx / length) * half_width;

	const float v0x = static_cast<float>(x0 - sx);
	const float v0z = static_cast<float>(-(z0 - sz));
	const float v0y = static_cast<float>(FastTerrain::ground_height(x0 - sx, z0 - sz) + lift);

	const float v1x = static_cast<float>(x0 + sx);
	const float v1z = static_cast<float>(-(z0 + sz));
	const float v1y = static_cast<float>(FastTerrain::ground_height(x0 + sx, z0 + sz) + lift);

	const float v2x = static_cast<float>(x1 - sx);
	const float v2z = static_cast<float>(-(z1 - sz));
	const float v2y = static_cast<float>(FastTerrain::ground_height(x1 - sx, z1 - sz) + lift);

	const float v3x = static_cast<float>(x1 + sx);
	const float v3z = static_cast<float>(-(z1 + sz));
	const float v3y = static_cast<float>(FastTerrain::ground_height(x1 + sx, z1 + sz) + lift);

	const Vector3 v0(v0x, v0y, v0z);
	const Vector3 v1(v1x, v1y, v1z);
	const Vector3 v2(v2x, v2y, v2z);
	const Vector3 v3(v3x, v3y, v3z);

	const Vector2 uv_start(static_cast<real_t>(t0), static_cast<real_t>(i0));
	const Vector2 uv_end(static_cast<real_t>(t1), static_cast<real_t>(i1));

	const int base = cursor * 6;
	Vector3 *vp = verts.ptrw() + base;
	vp[0] = v0; vp[1] = v2; vp[2] = v1;
	vp[3] = v1; vp[4] = v2; vp[5] = v3;

	Vector2 *up = uvs.ptrw() + base;
	up[0] = uv_start; up[1] = uv_end; up[2] = uv_start;
	up[3] = uv_start; up[4] = uv_end; up[5] = uv_end;

	written++;
	const double minx = mind(mind(v0x, v1x), mind(v2x, v3x));
	const double miny = mind(mind(v0y, v1y), mind(v2y, v3y));
	const double minz = mind(mind(v0z, v1z), mind(v2z, v3z));
	const double maxx = maxd(maxd(v0x, v1x), maxd(v2x, v3x));
	const double maxy = maxd(maxd(v0y, v1y), maxd(v2y, v3y));
	const double maxz = maxd(maxd(v0z, v1z), maxd(v2z, v3z));
	bounds[0].push(written, -minx, max_quads);
	bounds[1].push(written, -miny, max_quads);
	bounds[2].push(written, -minz, max_quads);
	bounds[3].push(written, maxx, max_quads);
	bounds[4].push(written, maxy, max_quads);
	bounds[5].push(written, maxz, max_quads);

	if (dirty_count == 0) {
		dirty_from = cursor;
	}
	dirty_count++;
	cursor = (cursor + 1) % max_quads;
}

void FastTracks::add_segment(double x0, double z0, double x1, double z1, double half_width,
		double t0, double t1, double i0, double i1) {
	const double dx = x1 - x0;
	const double dz = z1 - z0;
	const double length = std::sqrt(dx * dx + dz * dz);
	if (length < 0.001 || length >= TRACK_MAX_STEP) return;
	_write_quad(x0, z0, x1, z1, dx, dz, length, half_width, t0, t1, i0, i1);
}

void FastTracks::add_segments_batch(const PackedFloat64Array &segs) {
	const int n = segs.size();
	const double *p = segs.ptr();
	for (int i = 0; i + 8 < n; i += 9) {
		add_segment(p[i], p[i + 1], p[i + 2], p[i + 3], p[i + 4], p[i + 5], p[i + 6], p[i + 7], p[i + 8]);
	}
}

bool FastTracks::flush_to_mesh(const RID &mesh_rid, bool can_patch) {
	if (dirty_count == 0) return false;
	const int count = std::min(dirty_count, max_quads);
	const int from = count < max_quads ? dirty_from : 0;
	dirty_count = 0;
	if (!can_patch || !mesh_rid.is_valid()) {
		return true; // caller should call _build_surface()
	}
	RenderingServer *rs = RenderingServer::get_singleton();
	auto upload_span = [&](int span_from, int span_count) {
		const int begin_v = span_from * 6;
		const int v_count = span_count * 6;
		PackedByteArray vbytes;
		vbytes.resize(v_count * 12);
		float *vdst = reinterpret_cast<float *>(vbytes.ptrw());
		const Vector3 *vsrc = verts.ptr() + begin_v;
		for (int i = 0; i < v_count; ++i) {
			vdst[i * 3 + 0] = static_cast<float>(vsrc[i].x);
			vdst[i * 3 + 1] = static_cast<float>(vsrc[i].y);
			vdst[i * 3 + 2] = static_cast<float>(vsrc[i].z);
		}
		rs->mesh_surface_update_vertex_region(mesh_rid, 0, begin_v * 12, vbytes);

		PackedByteArray ubytes;
		ubytes.resize(v_count * 8);
		float *udst = reinterpret_cast<float *>(ubytes.ptrw());
		const Vector2 *usrc = uvs.ptr() + begin_v;
		for (int i = 0; i < v_count; ++i) {
			udst[i * 2 + 0] = static_cast<float>(usrc[i].x);
			udst[i * 2 + 1] = static_cast<float>(usrc[i].y);
		}
		rs->mesh_surface_update_attribute_region(mesh_rid, 0, begin_v * 8, ubytes);
	};

	const int first = std::min(count, max_quads - from);
	upload_span(from, first);
	if (count > first) {
		upload_span(0, count - first);
	}
	return false;
}

AABB FastTracks::compute_bounds() const {
	Vector3 low(0, 0, 0);
	Vector3 high(0, 0, 0);
	if (written > 0) {
		low = Vector3(static_cast<real_t>(-bounds[0].top()), static_cast<real_t>(-bounds[1].top()), static_cast<real_t>(-bounds[2].top()));
		high = Vector3(static_cast<real_t>(bounds[3].top()), static_cast<real_t>(bounds[4].top()), static_cast<real_t>(bounds[5].top()));
		if (written < max_quads) {
			low = low.min(Vector3(0, 0, 0));
			high = high.max(Vector3(0, 0, 0));
		}
	}
	return AABB(low, high - low);
}

void FastTracks::_bind_methods() {
	ClassDB::bind_method(D_METHOD("setup", "max_quads", "lift"), &FastTracks::setup);
	ClassDB::bind_method(D_METHOD("clear"), &FastTracks::clear);
	ClassDB::bind_method(D_METHOD("add_segment", "x0", "z0", "x1", "z1", "half_width", "t0", "t1", "i0", "i1"), &FastTracks::add_segment);
	ClassDB::bind_method(D_METHOD("add_segments_batch", "segs"), &FastTracks::add_segments_batch);
	ClassDB::bind_method(D_METHOD("flush_to_mesh", "mesh_rid", "can_patch"), &FastTracks::flush_to_mesh);
	ClassDB::bind_method(D_METHOD("compute_bounds"), &FastTracks::compute_bounds);
	ClassDB::bind_method(D_METHOD("get_verts"), &FastTracks::get_verts);
	ClassDB::bind_method(D_METHOD("get_uvs"), &FastTracks::get_uvs);
	ClassDB::bind_method(D_METHOD("get_dirty_count"), &FastTracks::get_dirty_count);
}

// ===========================================================================
// FastLooseBody + FastLoose
// ===========================================================================
namespace {
constexpr double LOOSE_STEP = 1.0 / 120.0;
constexpr int LOOSE_MAX_STEPS = 8;
constexpr double LOOSE_DESPAWN_DISTANCE = 240.0;
constexpr double LOOSE_GRAVITY = 22.0;
constexpr double LOOSE_GROUND_BOUNCE = 0.3;
constexpr double LOOSE_BOUNCE_MIN_SPEED = 3.0;
constexpr double LOOSE_GROUND_FRICTION = 0.7;
constexpr double LOOSE_GROUND_SPIN_DAMPING = 1.6;
constexpr double LOOSE_GROUND_SLIDE_DAMPING = 1.8;
constexpr double LOOSE_AIR_DAMPING = 0.6;
constexpr double LOOSE_SLEEP_SPEED_SQ = 0.3;
constexpr double LOOSE_SLEEP_SPIN_SQ = 0.6;
constexpr double LOOSE_SLEEP_SECONDS = 0.5;
constexpr double LOOSE_OBSTACLE_BOUNCE = 0.3;
constexpr int LOOSE_WRECK_SCRAP_STEPS = 5;
constexpr double LOOSE_WRECK_OBSTACLE_MIN_SPEED = 4.0;
constexpr double LOOSE_WRECK_OBSTACLE_DAMAGE_PER_IMPULSE = 1.8;
constexpr double LOOSE_WRECK_FLINCH_DECAY = 5.0;
} // namespace

#define BIND_LB_FLOAT(Name) \
	ClassDB::bind_method(D_METHOD("set_" #Name, "v"), &FastLooseBody::set_##Name); \
	ClassDB::bind_method(D_METHOD("get_" #Name), &FastLooseBody::get_##Name); \
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, #Name), "set_" #Name, "get_" #Name);

#define BIND_LB_INT(Name) \
	ClassDB::bind_method(D_METHOD("set_" #Name, "v"), &FastLooseBody::set_##Name); \
	ClassDB::bind_method(D_METHOD("get_" #Name), &FastLooseBody::get_##Name); \
	ADD_PROPERTY(PropertyInfo(Variant::INT, #Name), "set_" #Name, "get_" #Name);

void FastLooseBody::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_kind", "v"), &FastLooseBody::set_kind);
	ClassDB::bind_method(D_METHOD("get_kind"), &FastLooseBody::get_kind);
	ADD_PROPERTY(PropertyInfo(Variant::STRING, "kind"), "set_kind", "get_kind");
	BIND_LB_FLOAT(x)
	BIND_LB_FLOAT(y)
	BIND_LB_FLOAT(z)
	BIND_LB_FLOAT(vx)
	BIND_LB_FLOAT(vy)
	BIND_LB_FLOAT(vz)
	BIND_LB_FLOAT(qx)
	BIND_LB_FLOAT(qy)
	BIND_LB_FLOAT(qz)
	BIND_LB_FLOAT(qw)
	BIND_LB_FLOAT(wx)
	BIND_LB_FLOAT(wy)
	BIND_LB_FLOAT(wz)
	BIND_LB_FLOAT(scale)
	BIND_LB_FLOAT(scale_y)
	BIND_LB_FLOAT(origin)
	BIND_LB_FLOAT(mass)
	BIND_LB_FLOAT(inertia)
	BIND_LB_FLOAT(reach)
	BIND_LB_FLOAT(girth)
	BIND_LB_INT(state)
	BIND_LB_FLOAT(calm)
	BIND_LB_FLOAT(max_hp)
	BIND_LB_FLOAT(hp)
	BIND_LB_FLOAT(flinch)
	BIND_LB_INT(drops_given)
	ClassDB::bind_method(D_METHOD("set_points", "v"), &FastLooseBody::set_points);
	ClassDB::bind_method(D_METHOD("get_points"), &FastLooseBody::get_points);
	ADD_PROPERTY(PropertyInfo(Variant::PACKED_FLOAT32_ARRAY, "points"), "set_points", "get_points");
}

#undef BIND_LB_FLOAT
#undef BIND_LB_INT

void FastLoose::orient(const FastLooseBody *b, double out[9]) {
	const double qx = b->qx, qy = b->qy, qz = b->qz, qw = b->qw;
	out[0] = 1.0 - 2.0 * (qy * qy + qz * qz);
	out[1] = 2.0 * (qx * qy - qz * qw);
	out[2] = 2.0 * (qx * qz + qy * qw);
	out[3] = 2.0 * (qx * qy + qz * qw);
	out[4] = 1.0 - 2.0 * (qx * qx + qz * qz);
	out[5] = 2.0 * (qy * qz - qx * qw);
	out[6] = 2.0 * (qx * qz - qy * qw);
	out[7] = 2.0 * (qy * qz + qx * qw);
	out[8] = 1.0 - 2.0 * (qx * qx + qy * qy);
}

void FastLoose::punch(FastLooseBody *b, double rx, double ry, double rz, double jx, double jy, double jz) {
	b->vx += jx / b->mass;
	b->vy += jy / b->mass;
	b->vz += jz / b->mass;
	b->wx += (ry * jz - rz * jy) / b->inertia;
	b->wy += (rz * jx - rx * jz) / b->inertia;
	b->wz += (rx * jy - ry * jx) / b->inertia;
}

void FastLoose::damage_wreck(FastLooseBody *b, double damage) {
	if (b->state == FastLooseBody::BODY_DEAD || b->max_hp <= 0.0 || damage <= 0.0) return;
	b->hp = maxd(0.0, b->hp - damage);
	b->flinch = 1.0;
	const double damage_frac = 1.0 - (b->hp / b->max_hp);
	const int target_drops = std::min(LOOSE_WRECK_SCRAP_STEPS, static_cast<int>(std::floor(damage_frac * static_cast<double>(LOOSE_WRECK_SCRAP_STEPS) + 0.0001)));
	const int new_drops = std::max(0, target_drops - b->drops_given);
	b->drops_given = std::max(b->drops_given, target_drops);
	const bool destroyed = b->hp <= 0.0;
	if (destroyed) {
		b->state = FastLooseBody::BODY_DEAD;
	}
	const double yaw = std::atan2(2.0 * (b->qw * b->qy + b->qx * b->qz), 1.0 - 2.0 * (b->qy * b->qy + b->qz * b->qz));
	const int base = wreck_events_packed.size();
	wreck_events_packed.resize(base + 9);
	double *dst = wreck_events_packed.ptrw() + base;
	dst[0] = b->x;
	dst[1] = b->y;
	dst[2] = b->z;
	dst[3] = b->vx;
	dst[4] = b->vz;
	dst[5] = yaw;
	dst[6] = damage;
	dst[7] = static_cast<double>(new_drops);
	dst[8] = destroyed ? 1.0 : 0.0;
}

void FastLoose::integrate(FastLooseBody *b, double dt, const FastWorld *world) {
	b->vy -= LOOSE_GRAVITY * dt;
	b->x += b->vx * dt;
	b->y += b->vy * dt;
	b->z += b->vz * dt;

	const double qx = b->qx, qy = b->qy, qz = b->qz, qw = b->qw;
	const double wx = b->wx, wy = b->wy, wz = b->wz;
	const double half = dt * 0.5;
	b->qx = qx + half * (wx * qw + wy * qz - wz * qy);
	b->qy = qy + half * (wy * qw + wz * qx - wx * qz);
	b->qz = qz + half * (wz * qw + wx * qy - wy * qx);
	b->qw = qw - half * (wx * qx + wy * qy + wz * qz);
	double norm = std::sqrt(b->qx * b->qx + b->qy * b->qy + b->qz * b->qz + b->qw * b->qw);
	if (norm < 0.000001) norm = 1.0;
	b->qx /= norm; b->qy /= norm; b->qz /= norm; b->qw /= norm;

	double m[9];
	orient(b, m);
	const float *pts = b->points.ptr();
	const int plen = b->points.size();
	double sunk = 0.0;
	bool grounded = false;

	for (int i = 0; i < plen; i += 4) {
		const double lx = pts[i];
		const double ly = pts[i + 1];
		const double lz = pts[i + 2];
		const double sz = pts[i + 3];
		const double rx = m[0] * lx + m[1] * ly + m[2] * lz;
		const double ry = m[3] * lx + m[4] * ly + m[5] * lz - sz;
		const double rz = m[6] * lx + m[7] * ly + m[8] * lz;
		const double depth = FastTerrain::ground_height(b->x + rx, b->z + rz) - (b->y + ry);
		if (depth <= 0.0) continue;
		grounded = true;
		if (depth > sunk) sunk = depth;
		const double uy = b->vy + b->wz * rx - b->wx * rz;
		if (uy >= 0.0) continue;
		const double bounce = uy < -LOOSE_BOUNCE_MIN_SPEED ? LOOSE_GROUND_BOUNCE : 0.0;
		const double normal = (-(1.0 + bounce) * uy) / (1.0 / b->mass + (rx * rx + rz * rz) / b->inertia);
		punch(b, rx, ry, rz, 0.0, normal, 0.0);

		const double ux = b->vx + b->wy * rz - b->wz * ry;
		const double uz = b->vz + b->wx * ry - b->wy * rx;
		const double slide = std::sqrt(ux * ux + uz * uz);
		if (slide < 0.001) continue;
		const double tx = ux / slide;
		const double tz = uz / slide;
		const double ax = ry * tz;
		const double ay = rz * tx - rx * tz;
		const double az = -ry * tx;
		const double grip = mind(LOOSE_GROUND_FRICTION * normal, slide / (1.0 / b->mass + (ax * ax + ay * ay + az * az) / b->inertia));
		punch(b, rx, ry, rz, -grip * tx, 0.0, -grip * tz);
	}

	if (grounded) {
		b->y += sunk;
		const double spin = std::exp(-LOOSE_GROUND_SPIN_DAMPING * dt);
		const double slide_d = std::exp(-LOOSE_GROUND_SLIDE_DAMPING * dt);
		b->wx *= spin; b->wy *= spin; b->wz *= spin;
		b->vx *= slide_d; b->vz *= slide_d;
	} else {
		const double drag = std::exp(-LOOSE_AIR_DAMPING * dt);
		b->vx *= drag; b->vz *= drag;
	}

	if (world) {
		double nx = 0.0, nz = 0.0;
		bool hard = false;
		if (world->resolve_fast(b->x, b->z, b->girth, nx, nz, hard)) {
			const double into = b->vx * nx + b->vz * nz;
			if (into < 0.0) {
				b->vx -= (1.0 + LOOSE_OBSTACLE_BOUNCE) * into * nx;
				b->vz -= (1.0 + LOOSE_OBSTACLE_BOUNCE) * into * nz;
				if (b->max_hp > 0.0 && -into >= LOOSE_WRECK_OBSTACLE_MIN_SPEED) {
					damage_wreck(b, b->mass * (-into) * LOOSE_WRECK_OBSTACLE_DAMAGE_PER_IMPULSE);
				}
			}
		}
	}

	const double speed_sq = b->vx * b->vx + b->vy * b->vy + b->vz * b->vz;
	const double spin_sq = b->wx * b->wx + b->wy * b->wy + b->wz * b->wz;
	if (grounded && speed_sq < LOOSE_SLEEP_SPEED_SQ && spin_sq < LOOSE_SLEEP_SPIN_SQ) {
		b->calm += dt;
		if (b->calm > LOOSE_SLEEP_SECONDS && b->state == FastLooseBody::BODY_AWAKE) {
			b->state = FastLooseBody::BODY_ASLEEP;
			b->vx = 0.0; b->vy = 0.0; b->vz = 0.0;
			b->wx = 0.0; b->wy = 0.0; b->wz = 0.0;
		}
	} else {
		b->calm = 0.0;
	}
}

bool FastLoose::step_bodies(double dt, double focus_x, double focus_z, Array bodies, Object *fast_world_obj) {
	bool dirty = false;
	for (int i = static_cast<int>(bodies.size()) - 1; i >= 0; --i) {
		FastLooseBody *b = Object::cast_to<FastLooseBody>(static_cast<Object *>(bodies[i]));
		if (b->state == FastLooseBody::BODY_DEAD
				|| std::abs(b->x - focus_x) > LOOSE_DESPAWN_DISTANCE
				|| std::abs(b->z - focus_z) > LOOSE_DESPAWN_DISTANCE) {
			bodies.remove_at(i);
			dirty = true;
		} else if (b->flinch > 0.0) {
			b->flinch = maxd(0.0, b->flinch - dt * LOOSE_WRECK_FLINCH_DECAY);
		}
	}

	const int bn = bodies.size();
	FastLooseBody *bptrs[64];
	const int bcap = std::min(bn, 64);
	for (int i = 0; i < bcap; ++i) {
		bptrs[i] = Object::cast_to<FastLooseBody>(static_cast<Object *>(bodies[i]));
	}

	const FastWorld *world = Object::cast_to<FastWorld>(fast_world_obj);
	leftover += dt;
	int steps = 0;
	bool any_dead = false;
	while (leftover >= LOOSE_STEP) {
		leftover -= LOOSE_STEP;
		if (steps >= LOOSE_MAX_STEPS) {
			steps++;
			continue;
		}
		steps++;
		for (int i = 0; i < bcap; ++i) {
			FastLooseBody *b = bptrs[i];
			if (b->state == FastLooseBody::BODY_AWAKE) {
				integrate(b, LOOSE_STEP, world);
				if (b->state == FastLooseBody::BODY_DEAD) any_dead = true;
				dirty = true;
			}
		}
	}
	if (any_dead) {
		for (int i = static_cast<int>(bodies.size()) - 1; i >= 0; --i) {
			FastLooseBody *b = Object::cast_to<FastLooseBody>(static_cast<Object *>(bodies[i]));
			if (b->state == FastLooseBody::BODY_DEAD) {
				bodies.remove_at(i);
				dirty = true;
			}
		}
	}
	return dirty;
}

PackedFloat64Array FastLoose::drain_wreck_events() {
	PackedFloat64Array out = wreck_events_packed;
	wreck_events_packed.clear();
	return out;
}

void FastLoose::_bind_methods() {
	ClassDB::bind_method(D_METHOD("reset"), &FastLoose::reset);
	ClassDB::bind_method(D_METHOD("step_bodies", "dt", "focus_x", "focus_z", "bodies", "fast_world_obj"), &FastLoose::step_bodies);
	ClassDB::bind_method(D_METHOD("drain_wreck_events"), &FastLoose::drain_wreck_events);
}

// ===========================================================================
// FastHud
// ===========================================================================
namespace {
constexpr float BAR_OFFSCREEN_PAD = 40.0f;
constexpr double IND_MAX_RANGE = 185.0;
constexpr double IND_CLOSE_RANGE = 30.0;
constexpr double IND_CLUSTER_ANGLE = 0.22;
constexpr int IND_MAX_COUNT = 16;
constexpr float IND_ONSCREEN_PAD = 14.0f;

inline bool project_point(const Vector3 &world_pos, const Transform3D &inv_cam,
		const Projection &cam_proj, const Vector2 &vp_size,
		Vector3 &out_cam_local, float &out_sx, float &out_sy) {
	out_cam_local = inv_cam.xform(world_pos);
	if (out_cam_local.z >= -0.5f) {
		return false;
	}
	const Vector4 clip = cam_proj.xform(Vector4(out_cam_local.x, out_cam_local.y, out_cam_local.z, 1.0f));
	if (std::abs(clip.w) < 1e-6f) return false;
	const float inv_w = 1.0f / clip.w;
	out_sx = (clip.x * inv_w * 0.5f + 0.5f) * static_cast<float>(vp_size.x);
	out_sy = (-clip.y * inv_w * 0.5f + 0.5f) * static_cast<float>(vp_size.y);
	return true;
}
} // namespace

PackedFloat32Array FastHud::compute_health_bars(
		const Array &enemies,
		const Array &loose_bodies,
		const Transform3D &inv_cam,
		const Projection &cam_proj,
		const Vector2 &vp_size) {
	std::vector<float> out;
	out.reserve(enemies.size() * 7);
	const float vpw = static_cast<float>(vp_size.x);
	const float vph = static_cast<float>(vp_size.y);

	const int en = enemies.size();
	for (int i = 0; i < en; ++i) {
		FastEnemy *e = Object::cast_to<FastEnemy>(static_cast<Object *>(enemies[i]));
		if (!e || e->hp <= 0.0 || e->max_hp <= 0.0 || e->hp >= e->max_hp) continue;
		const FastEnemySpec *spec = e->spec_ptr;
		double height_offset = 2.5;
		float bar_w = 30.0f;
		float bar_h = 4.5f;
		float style = 0.0f;
		switch (spec->kind_code) {
			case FastEnemySpec::KIND_BIKE:
				height_offset = 2.4; bar_w = 24.0f; bar_h = 4.0f; break;
			case FastEnemySpec::KIND_BUGGY:
				height_offset = 2.5; bar_w = 30.0f; bar_h = 4.5f; break;
			case FastEnemySpec::KIND_INTERCEPTOR:
				height_offset = 2.2; bar_w = 32.0f; bar_h = 4.5f; break;
			case FastEnemySpec::KIND_TRUCK:
				height_offset = 3.7; bar_w = 38.0f; bar_h = 5.0f; break;
			case FastEnemySpec::KIND_RIG:
				height_offset = 5.3; bar_w = 56.0f; bar_h = 7.0f; style = 1.0f; break;
			default: {
				const String &k = spec->kind;
				if (k == "train") {
					height_offset = 6.2; bar_w = 40.0f; bar_h = 5.0f; style = 1.0f;
				} else if (k == "train_overall") {
					height_offset = 8.4; bar_w = 84.0f; bar_h = 8.0f; style = 1.0f;
				} else if (k == "camel") {
					height_offset = 6.6; bar_w = 42.0f; bar_h = 5.5f;
				} else if (k == "worm") {
					height_offset = spec->height * e->mon_anim + 2.0;
					bar_w = spec->radius > 3.0 ? 72.0f : 50.0f;
					bar_h = spec->radius > 3.0 ? 7.0f : 6.0f;
					style = 1.0f;
				} else if (k == "scarab") {
					height_offset = 1.9; bar_w = 18.0f; bar_h = 3.5f;
				} else if (k == "train_crew") {
					height_offset = 2.6 + e->bar_lift; bar_w = 20.0f; bar_h = 3.5f;
				}
				break;
			}
		}
		const Vector3 wpos(static_cast<real_t>(e->x),
			static_cast<real_t>(FastTerrain::ground_height(e->x, e->z) + height_offset),
			static_cast<real_t>(-e->z));
		Vector3 cam_local;
		float sx = 0.0f, sy = 0.0f;
		if (!project_point(wpos, inv_cam, cam_proj, vp_size, cam_local, sx, sy)) continue;
		if (sx < -BAR_OFFSCREEN_PAD || sx > vpw + BAR_OFFSCREEN_PAD
				|| sy < -BAR_OFFSCREEN_PAD || sy > vph + BAR_OFFSCREEN_PAD) continue;
		out.push_back(sx);
		out.push_back(sy);
		out.push_back(bar_w);
		out.push_back(bar_h);
		out.push_back(clampf(static_cast<float>(e->hp / e->max_hp), 0.0f, 1.0f));
		out.push_back(clampf(static_cast<float>(e->flinch), 0.0f, 1.0f));
		out.push_back(style);
	}

	const int ln = loose_bodies.size();
	for (int i = 0; i < ln; ++i) {
		FastLooseBody *b = Object::cast_to<FastLooseBody>(static_cast<Object *>(loose_bodies[i]));
		if (!b || b->state == FastLooseBody::BODY_DEAD || b->max_hp <= 0.0 || b->hp <= 0.0 || b->hp >= b->max_hp) continue;
		const Vector3 wpos(static_cast<real_t>(b->x), static_cast<real_t>(b->y + 1.85), static_cast<real_t>(-b->z));
		Vector3 cam_local;
		float sx = 0.0f, sy = 0.0f;
		if (!project_point(wpos, inv_cam, cam_proj, vp_size, cam_local, sx, sy)) continue;
		if (sx < -BAR_OFFSCREEN_PAD || sx > vpw + BAR_OFFSCREEN_PAD
				|| sy < -BAR_OFFSCREEN_PAD || sy > vph + BAR_OFFSCREEN_PAD) continue;
		out.push_back(sx);
		out.push_back(sy);
		out.push_back(38.0f);
		out.push_back(5.0f);
		out.push_back(clampf(static_cast<float>(b->hp / b->max_hp), 0.0f, 1.0f));
		out.push_back(clampf(static_cast<float>(b->flinch), 0.0f, 1.0f));
		out.push_back(2.0f);
	}

	PackedFloat32Array res;
	if (!out.empty()) {
		res.resize(static_cast<int>(out.size()));
		std::memcpy(res.ptrw(), out.data(), sizeof(float) * out.size());
	}
	return res;
}

PackedFloat32Array FastHud::compute_indicator_arrows(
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
		double min_scale) {
	const int pcount = points.size();
	if (pcount < 2) return PackedFloat32Array();
	const double *pts = points.ptr();
	const float vpw = static_cast<float>(vp_size.x);
	const float vph = static_cast<float>(vp_size.y);

	struct Cand {
		double key;
		double dist;
		double ux;
		double uy;
		double angle;
	};
	std::vector<Cand> cands;
	cands.reserve(pcount / 2);

	for (int p = 0; p + 1 < pcount; p += 2) {
		const double px = pts[p];
		const double pz = pts[p + 1];
		const double ddx = px - car_x;
		const double ddz = pz - car_z;
		const double dist = std::sqrt(ddx * ddx + ddz * ddz);
		if (dist > IND_MAX_RANGE) continue;

		const Vector3 wpos(static_cast<real_t>(px),
			static_cast<real_t>(FastTerrain::ground_height(px, pz) + 1.0),
			static_cast<real_t>(-pz));
		Vector3 cam_local;
		float proj_x = 0.0f, proj_y = 0.0f;
		double sx = 0.0, sy = 0.0;
		if (!project_point(wpos, inv_cam, cam_proj, vp_size, cam_local, proj_x, proj_y)) {
			sx = cam_local.x;
			sy = -cam_local.y;
		} else {
			if (proj_x >= -IND_ONSCREEN_PAD && proj_x <= vpw + IND_ONSCREEN_PAD
					&& proj_y >= -IND_ONSCREEN_PAD && proj_y <= vph + IND_ONSCREEN_PAD) {
				continue;
			}
			sx = static_cast<double>(proj_x) - cx;
			sy = static_cast<double>(proj_y) - cy;
		}
		const double slen = std::sqrt(sx * sx + sy * sy);
		if (slen < 0.0001) continue;
		const double ux = sx / slen;
		const double uy = sy / slen;
		const double key = std::round(dist * 1024.0) * 4096.0 + static_cast<double>(cands.size());
		cands.push_back({key, dist, ux, uy, std::atan2(uy, ux)});
	}

	if (cands.empty()) return PackedFloat32Array();
	std::sort(cands.begin(), cands.end(), [](const Cand &a, const Cand &b) { return a.key < b.key; });

	double cl_x[IND_MAX_COUNT], cl_y[IND_MAX_COUNT], cl_angle[IND_MAX_COUNT], cl_dist[IND_MAX_COUNT];
	int cl_count[IND_MAX_COUNT];
	int cl_n = 0;

	for (const Cand &c : cands) {
		const double weight = 1.0 / maxd(20.0, c.dist);
		int best_idx = -1;
		double best_diff = IND_CLUSTER_ANGLE;
		for (int i = 0; i < cl_n; ++i) {
			const double diff = std::abs(wrap_angle(c.angle - cl_angle[i]));
			if (diff < best_diff) {
				best_diff = diff;
				best_idx = i;
			}
		}
		if (best_idx >= 0) {
			cl_x[best_idx] += c.ux * weight;
			cl_y[best_idx] += c.uy * weight;
			cl_angle[best_idx] = std::atan2(cl_y[best_idx], cl_x[best_idx]);
			cl_dist[best_idx] = mind(cl_dist[best_idx], c.dist);
			cl_count[best_idx]++;
		} else if (cl_n < IND_MAX_COUNT) {
			cl_x[cl_n] = c.ux * weight;
			cl_y[cl_n] = c.uy * weight;
			cl_angle[cl_n] = c.angle;
			cl_dist[cl_n] = c.dist;
			cl_count[cl_n] = 1;
			cl_n++;
		}
	}

	PackedFloat32Array res;
	res.resize(cl_n * 6);
	float *dst = res.ptrw();
	const double min_alpha = min_scale > 0.6 ? 0.78 : 0.62;
	for (int i = 0; i < cl_n; ++i) {
		const double angle = cl_angle[i];
		const double dir_x = std::cos(angle);
		const double dir_y = std::sin(angle);
		const double reach = mind(reach_x / maxd(std::abs(dir_x), 0.0001), reach_y / maxd(std::abs(dir_y), 0.0001));
		const double closeness = clampd((IND_MAX_RANGE - cl_dist[i]) / (IND_MAX_RANGE - IND_CLOSE_RANGE), 0.0, 1.0);
		const bool pack = allow_pack && cl_count[i] >= 3;
		const double sc = lerpd(min_scale, 1.45, closeness) * (pack ? 1.12 : 1.0);
		const double alpha = lerpd(min_alpha, 0.98, closeness);
		dst[i * 6 + 0] = static_cast<float>(cx + dir_x * reach);
		dst[i * 6 + 1] = static_cast<float>(cy + dir_y * reach);
		dst[i * 6 + 2] = static_cast<float>(angle);
		dst[i * 6 + 3] = static_cast<float>(sc);
		dst[i * 6 + 4] = static_cast<float>(alpha);
		dst[i * 6 + 5] = pack ? 1.0f : 0.0f;
	}
	return res;
}

PackedFloat64Array FastHud::gather_enemy_points(const Array &enemies, const Array &tracked_members) {
	const int en = enemies.size();
	if (en == 0) return PackedFloat64Array();
	std::unordered_set<const Object *> skip;
	const int tn = tracked_members.size();
	if (tn > 0) {
		skip.reserve(tn * 2);
		for (int i = 0; i < tn; ++i) {
			skip.insert(static_cast<const Object *>(tracked_members[i]));
		}
	}
	PackedFloat64Array out;
	out.resize(en * 2);
	double *dst = out.ptrw();
	int k = 0;
	for (int i = 0; i < en; ++i) {
		Object *obj = static_cast<Object *>(enemies[i]);
		if (tn > 0 && skip.find(obj) != skip.end()) continue;
		FastEnemy *e = Object::cast_to<FastEnemy>(obj);
		if (!e) continue;
		dst[k++] = e->x;
		dst[k++] = e->z;
	}
	if (k != en * 2) out.resize(k);
	return out;
}

void FastHud::_bind_methods() {
	ClassDB::bind_static_method("FastHud", D_METHOD("compute_health_bars", "enemies", "loose_bodies", "inv_cam", "cam_proj", "vp_size"), &FastHud::compute_health_bars);
	ClassDB::bind_static_method("FastHud", D_METHOD("compute_indicator_arrows", "points", "allow_pack", "car_x", "car_z", "inv_cam", "cam_proj", "vp_size", "cx", "cy", "reach_x", "reach_y", "min_scale"), &FastHud::compute_indicator_arrows);
	ClassDB::bind_static_method("FastHud", D_METHOD("gather_enemy_points", "enemies", "tracked_members"), &FastHud::gather_enemy_points);
}

} // namespace godot
