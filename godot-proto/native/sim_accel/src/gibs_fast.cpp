#include "gibs_fast.h"

#include <godot_cpp/core/class_db.hpp>

using namespace godot;
using namespace sim_fast;

namespace {
constexpr double RIDER_HEIGHT = 1.1;
constexpr double RIDER_THICKNESS = 0.34;
constexpr double GIB_VIEW_PAD = 14.0;
constexpr double GRAVITY = 30.0;
constexpr double AIR_DRAG = 0.25;
constexpr double BOUNCE = 0.36;
constexpr double WHEEL_BOUNCE = 0.58;
constexpr double BOUNCE_KEEP = 0.72;
constexpr double SETTLE_SPEED = 3.0;
constexpr double SLIDE_FRICTION = 4.5;
constexpr double ROLL_FRICTION = 0.55;
constexpr double TOPPLE_SPEED = 2.2;
constexpr double TOPPLE_FRICTION = 3.0;
constexpr double REST_SPEED = 0.5;
constexpr double FADE_SECONDS = 0.6;
constexpr double INHERIT = 0.45;
constexpr double TRAIL_INTERVAL = 0.06;
constexpr double TRAIL_SECONDS = 1.4;
constexpr int TRAIL_SMOKE_CAP = 1200;
constexpr double HALF_TURN = kPi;

inline double nearest_half_turn(double angle) {
	return std::round(angle / HALF_TURN) * HALF_TURN;
}
} // namespace

void FastGibs::setup_batch(int shape_id, const RID &mm_rid, bool tinted) {
	if (shape_id < 0 || shape_id >= NUM_SHAPES) return;
	shape_tinted[shape_id] = tinted;
	batches[shape_id].init(mm_rid, MAX_GIBS, tinted, false);
}

void FastGibs::register_recipe(const String &kind, const PackedInt32Array &shape_ids,
		const PackedVector3Array &sizes, const PackedVector3Array &ats,
		const PackedColorArray &colors, const PackedFloat32Array &hefts,
		const PackedFloat32Array &clearances, const PackedFloat32Array &rest_clearances) {
	std::vector<PartData> parts;
	const int n = shape_ids.size();
	parts.reserve(static_cast<size_t>(n));
	for (int i = 0; i < n; ++i) {
		PartData p;
		p.shape_id = shape_ids[i];
		p.tinted = (p.shape_id >= 0 && p.shape_id < NUM_SHAPES) ? shape_tinted[p.shape_id] : false;
		const Vector3 sz = sizes[i];
		const Vector3 at = ats[i];
		const Color col = colors[i];
		p.sx = sz.x; p.sy = sz.y; p.sz = sz.z;
		p.ax = at.x; p.ay = at.y; p.az = at.z;
		p.cr = col.r; p.cg = col.g; p.cb = col.b;
		p.heft = hefts[i];
		p.clearance = clearances[i];
		p.rest_clearance = rest_clearances[i];
		parts.push_back(p);
	}
	recipes[std::string(kind.utf8().get_data())] = std::move(parts);
}

void FastGibs::set_view(bool active, double cx, double cz, double ux, double uz, double hu, double hv) {
	view.active = active;
	view.cx = cx;
	view.cz = cz;
	view.ux = ux;
	view.uz = uz;
	view.half_u = hu;
	view.half_v = hv;
}

void FastGibs::_commit_all() {
	int mask = 0;
	for (int s = 0; s < NUM_SHAPES; ++s) {
		if (batches[s].commit() > 0) {
			mask |= (1 << s);
		}
	}
	visible_mask = mask;
}

void FastGibs::clear() {
	for (int i = 0; i < MAX_GIBS; ++i) {
		pool[i].live = false;
		pool[i].source_enemy = Variant();
	}
	live_count = 0;
	for (int s = 0; s < NUM_SHAPES; ++s) {
		batches[s].begin();
	}
	_commit_all();
	drawn = false;
}

int FastGibs::prewarm(double sim_x, double y, double sim_z) {
	batches[SHAPE_SPARK].begin();
	batches[SHAPE_SPARK].push_ypr(static_cast<float>(sim_x), static_cast<float>(y), static_cast<float>(sim_z),
		0.0f, 0.0f, 0.0f, 0.001f, 0.001f, 0.001f);
	batches[SHAPE_SPARK].commit();
	visible_mask |= (1 << SHAPE_SPARK);
	return visible_mask;
}

int FastGibs::end_prewarm() {
	if (live_count == 0) {
		batches[SHAPE_SPARK].begin();
		batches[SHAPE_SPARK].commit();
		visible_mask &= ~(1 << SHAPE_SPARK);
	}
	return visible_mask;
}

FastGibs::GibData &FastGibs::_take(int shape_id) {
	GibData &g = pool[cursor];
	cursor = (cursor + 1) % MAX_GIBS;
	spawned_this_frame++;
	if (!g.live) {
		live_count++;
	}
	g.live = true;
	g.shape_id = shape_id;
	g.tinted = shape_tinted[shape_id];
	g.damage = 0.0;
	g.source_enemy = Variant();
	return g;
}

void FastGibs::burst(const String &kind, double x, double z, double heading, double vx, double vz,
		double push_x, double push_z, double power, bool burning) {
	auto it = recipes.find(std::string(kind.utf8().get_data()));
	if (it == recipes.end()) return;
	const std::vector<PartData> &pieces = it->second;
	const double fx = std::sin(heading);
	const double fz = std::cos(heading);
	const double base = FastTerrain::ground_height(x, z);
	const double trail_chance = burning ? 0.5 : 0.16;
	const int stride = _thinning_stride();
	const double sqrt_pow = std::sqrt(power);
	int index = -1;
	for (const PartData &piece : pieces) {
		index++;
		if (index % stride != 0) continue;
		const double off_x = piece.az * fx + piece.ax * fz;
		const double off_z = piece.az * fz - piece.ax * fx;
		const double reach = std::sqrt(off_x * off_x + off_z * off_z);
		const double stray = UtilityFunctions::randf() * kTau;
		const double dir_x = reach > 0.25 ? (off_x / reach) : std::sin(stray);
		const double dir_z = reach > 0.25 ? (off_z / reach) : std::cos(stray);
		const double heft = piece.heft;
		const double fling = UtilityFunctions::randf_range(3.5, 10.0) * power * heft;
		GibData &g = _take(piece.shape_id);
		g.mode = MODE_AIR;
		g.x = x + off_x;
		g.y = base + piece.ay;
		g.z = z + off_z;
		g.vx = vx * INHERIT + push_x + dir_x * fling + (UtilityFunctions::randf() * 2.0 - 1.0) * 2.5;
		g.vz = vz * INHERIT + push_z + dir_z * fling + (UtilityFunctions::randf() * 2.0 - 1.0) * 2.5;
		g.vy = UtilityFunctions::randf_range(7.0, 15.0) * sqrt_pow * heft + piece.ay * 0.8;
		g.yaw = heading;
		g.pitch = 0.0;
		g.roll = 0.0;
		const double spin = 15.0 * heft;
		g.spin_yaw = (UtilityFunctions::randf() * 2.0 - 1.0) * spin;
		g.spin_pitch = (UtilityFunctions::randf() * 2.0 - 1.0) * spin;
		g.spin_roll = (UtilityFunctions::randf() * 2.0 - 1.0) * spin;
		g.sx = static_cast<float>(piece.sx);
		g.sy = static_cast<float>(piece.sy);
		g.sz = static_cast<float>(piece.sz);
		const float ch = static_cast<float>(burning ? UtilityFunctions::randf_range(0.3, 0.7) : UtilityFunctions::randf_range(0.82, 1.0));
		g.cr = piece.cr * ch;
		g.cg = piece.cg * ch;
		g.cb = piece.cb * ch;
		g.rest_clearance = piece.rest_clearance;
		g.clearance = piece.clearance;
		g.age = 0.0;
		g.life = UtilityFunctions::randf_range(4.5, 7.5);
		if (UtilityFunctions::randf() < trail_chance) {
			g.trail = (burning && UtilityFunctions::randf() < 0.6) ? TRAIL_FIRE : TRAIL_SOOT;
		} else {
			g.trail = TRAIL_NONE;
		}
		g.trail_timer = UtilityFunctions::randf() * TRAIL_INTERVAL;
	}
}

void FastGibs::throw_rider(double x, double z, double heading, double vx, double vy, double vz, double from_y) {
	GibData &g = _take(SHAPE_RIDER);
	g.mode = MODE_AIR;
	g.x = x;
	g.y = maxd(FastTerrain::ground_height(x, z) + RIDER_HEIGHT, from_y);
	g.z = z;
	g.vx = vx;
	g.vy = vy;
	g.vz = vz;
	g.yaw = heading;
	g.pitch = -HALF_TURN * 0.5;
	g.roll = 0.0;
	g.spin_yaw = rand_signed(4.0);
	g.spin_pitch = UtilityFunctions::randf_range(5.0, 9.0) * (UtilityFunctions::randf() < 0.7 ? -1.0 : 1.0);
	g.spin_roll = rand_signed(5.0);
	g.sx = 1.0f; g.sy = 1.0f; g.sz = 1.0f;
	g.clearance = 0.45;
	g.rest_clearance = RIDER_THICKNESS * 0.5;
	g.age = 0.0;
	g.life = UtilityFunctions::randf_range(4.5, 6.5);
	g.trail = TRAIL_NONE;
}

void FastGibs::throw_pipe(double x, double y, double z, double vx, double vy, double vz,
		double yaw, double damage, const Variant &source_enemy) {
	GibData &g = _take(SHAPE_PIPE);
	g.mode = MODE_THROWN;
	g.x = x;
	g.y = y;
	g.z = z;
	g.vx = vx;
	g.vy = vy;
	g.vz = vz;
	g.yaw = yaw;
	g.pitch = 0.0;
	g.roll = 0.0;
	g.spin_yaw = rand_signed(6.0);
	g.spin_pitch = UtilityFunctions::randf_range(12.0, 18.0);
	g.spin_roll = rand_signed(8.0);
	g.sx = 0.16f; g.sy = 0.16f; g.sz = 1.1f;
	// Palette.METAL = Color("#8f959a")
	g.cr = 0.560784f; g.cg = 0.584314f; g.cb = 0.603922f;
	g.clearance = 0.16;
	g.rest_clearance = 0.09;
	g.age = 0.0;
	g.life = UtilityFunctions::randf_range(4.0, 5.5);
	g.trail = TRAIL_NONE;
	g.damage = damage;
	g.source_enemy = source_enemy;
}

void FastGibs::throw_wrench(double x, double y, double z, double vx, double vy, double vz,
		double yaw, double damage, const Variant &source_enemy) {
	throw_pipe(x, y, z, vx, vy, vz, yaw, damage, source_enemy);
	int idx = (cursor - 1 + MAX_GIBS) % MAX_GIBS;
	GibData &g = pool[idx];
	g.sx = 0.42f; g.sy = 0.14f; g.sz = 0.85f;
	// Palette.RUST_LIGHT = Color("#b86b3a")
	g.cr = 0.721569f; g.cg = 0.419608f; g.cb = 0.227451f;
}

void FastGibs::sparks(double x, double y, double z, int count, double spd, double vx, double vz) {
	const int stride = _thinning_stride();
	if (stride > 1) {
		count = (count + stride - 1) / stride;
	}
	for (int i = 0; i < count; ++i) {
		const double angle = UtilityFunctions::randf() * kTau;
		const double out = UtilityFunctions::randf_range(0.3, 1.0) * spd;
		const double sz = UtilityFunctions::randf_range(0.12, 0.26);
		GibData &g = _take(SHAPE_SPARK);
		g.mode = MODE_AIR;
		g.x = x;
		g.y = y;
		g.z = z;
		g.vx = vx * INHERIT + std::sin(angle) * out;
		g.vz = vz * INHERIT + std::cos(angle) * out;
		g.vy = UtilityFunctions::randf_range(0.3, 1.0) * spd;
		g.yaw = angle;
		g.pitch = 0.0;
		g.roll = 0.0;
		g.spin_yaw = (UtilityFunctions::randf() * 2.0 - 1.0) * 20.0;
		g.spin_pitch = (UtilityFunctions::randf() * 2.0 - 1.0) * 20.0;
		g.spin_roll = (UtilityFunctions::randf() * 2.0 - 1.0) * 20.0;
		g.sx = static_cast<float>(sz);
		g.sy = static_cast<float>(sz);
		g.sz = static_cast<float>(sz * UtilityFunctions::randf_range(1.0, 2.5));
		g.clearance = sz * 0.5;
		g.rest_clearance = sz * 0.5;
		g.age = 0.0;
		g.life = UtilityFunctions::randf_range(0.35, 0.9);
		g.trail = TRAIL_NONE;
	}
}

void FastGibs::_fly(GibData &g, double dt, FastSmoke *smoke) {
	const double drag = std::exp(-AIR_DRAG * dt);
	g.vy -= GRAVITY * dt;
	g.vx *= drag;
	g.vz *= drag;
	g.x += g.vx * dt;
	g.y += g.vy * dt;
	g.z += g.vz * dt;
	g.yaw += g.spin_yaw * dt;
	g.pitch += g.spin_pitch * dt;
	g.roll += g.spin_roll * dt;

	if (g.trail != TRAIL_NONE && g.age < TRAIL_SECONDS) {
		g.trail_timer -= dt;
		if (g.trail_timer <= 0.0 && smoke != nullptr && smoke->count < TRAIL_SMOKE_CAP) {
			g.trail_timer = TRAIL_INTERVAL;
			const bool fire = g.trail == TRAIL_FIRE && g.age < TRAIL_SECONDS * 0.6;
			smoke->emit(
				fire ? FastSmoke::PUFF_FIRE : FastSmoke::PUFF_SOOT,
				g.x, g.y, g.z,
				g.vx * 0.15, 1.0, g.vz * 0.15,
				UtilityFunctions::randf_range(0.3, 0.5), 1.1,
				fire ? UtilityFunctions::randf_range(0.3, 0.5) : UtilityFunctions::randf_range(0.5, 0.9),
				0.7, fire ? 1.2 : 0.5
			);
		}
	}

	const double fl = FastTerrain::ground_height(g.x, g.z) + g.clearance;
	if (g.y > fl || g.vy > 0.0) {
		return;
	}
	g.mode = MODE_AIR;
	g.y = fl;
	const double impact = -g.vy;
	const double spd = std::sqrt(g.vx * g.vx + g.vz * g.vz);
	if (g.shape_id == SHAPE_SPARK) {
		g.life = mind(g.life, g.age + 0.12);
	}
	if (impact > SETTLE_SPEED) {
		g.vy = impact * (g.shape_id == SHAPE_WHEEL ? WHEEL_BOUNCE : BOUNCE);
		g.vx *= BOUNCE_KEEP;
		g.vz *= BOUNCE_KEEP;
		const double tumble = clampd(spd * 0.9 + impact * 0.5, 2.0, 14.0);
		g.spin_yaw = rand_signed(tumble);
		g.spin_pitch = rand_signed(tumble);
		g.spin_roll = rand_signed(tumble);
		return;
	}
	g.vy = 0.0;
	g.mode = MODE_GROUND;
}

void FastGibs::_settle(GibData &g, double dt) {
	const double spd = std::sqrt(g.vx * g.vx + g.vz * g.vz);
	double friction = SLIDE_FRICTION;
	bool done = spd < REST_SPEED;
	if (g.shape_id == SHAPE_WHEEL) {
		if (spd > TOPPLE_SPEED) {
			friction = ROLL_FRICTION;
			g.yaw += wrap_angle(std::atan2(g.vx, g.vz) - g.yaw) * mind(1.0, 12.0 * dt);
			g.pitch += (spd / maxd(0.05, g.clearance)) * dt;
			g.roll = damp(g.roll, nearest_half_turn(g.roll), 12.0, dt);
			done = false;
		} else {
			friction = TOPPLE_FRICTION;
			const double lying = nearest_half_turn(g.roll - HALF_TURN * 0.5) + HALF_TURN * 0.5;
			g.roll = damp(g.roll, lying, 8.0, dt);
			g.pitch = damp(g.pitch, nearest_half_turn(g.pitch), 8.0, dt);
			g.clearance = damp(g.clearance, g.rest_clearance, 8.0, dt);
			done = done && std::abs(g.roll - lying) < 0.04;
		}
	} else {
		const double flat_p = nearest_half_turn(g.pitch);
		const double flat_r = nearest_half_turn(g.roll);
		g.pitch = damp(g.pitch, flat_p, 14.0, dt);
		g.roll = damp(g.roll, flat_r, 14.0, dt);
		g.spin_yaw *= std::exp(-3.0 * dt);
		g.yaw += g.spin_yaw * dt;
		g.clearance = damp(g.clearance, g.rest_clearance, 14.0, dt);
		done = done && (std::abs(g.pitch - flat_p) + std::abs(g.roll - flat_r)) < 0.04;
	}

	const double slow = std::exp(-friction * dt);
	g.vx *= slow;
	g.vz *= slow;
	g.x += g.vx * dt;
	g.z += g.vz * dt;
	g.y = FastTerrain::ground_height(g.x, g.z) + g.clearance;
	if (!done) {
		return;
	}
	g.mode = MODE_REST;
	g.clearance = g.rest_clearance;
	g.y = FastTerrain::ground_height(g.x, g.z) + g.clearance;
	g.rest_xform = FastMultiMesh::make_sim_transform(
		static_cast<float>(g.x), static_cast<float>(g.y), static_cast<float>(g.z),
		static_cast<float>(g.yaw), static_cast<float>(g.pitch), static_cast<float>(g.roll),
		g.sx, g.sy, g.sz
	);
}

void FastGibs::_check_pipe_hit_car(GibData &g, double prev_x, double prev_y, double prev_z,
		double car_x, double car_z, double car_vx, double car_vz, double car_heading, Array &hits) {
	const double gnd = FastTerrain::ground_height(car_x, car_z);
	const double pfx = std::sin(car_heading);
	const double pfz = std::cos(car_heading);
	const double prx = pfz;
	const double prz = -pfx;
	constexpr double hit_hl = 2.35;
	constexpr double hit_hw = 1.15;

	bool hit = false;
	double hx = g.x, hy = g.y, hz = g.z;
	double local_f = 0.0, local_r = 0.0;
	static const double kFracs[2] = {0.5, 1.0};
	for (int fi = 0; fi < 2; ++fi) {
		const double frac = kFracs[fi];
		const double sx = lerpd(prev_x, g.x, frac);
		const double sy = lerpd(prev_y, g.y, frac);
		const double sz = lerpd(prev_z, g.z, frac);
		if (sy < gnd - 0.1 || sy > gnd + 2.25) continue;
		const double dx = sx - car_x;
		const double dz = sz - car_z;
		const double lf = dx * pfx + dz * pfz;
		const double lr = dx * prx + dz * prz;
		if (std::abs(lf) <= hit_hl && std::abs(lr) <= hit_hw) {
			hit = true;
			hx = sx; hy = sy; hz = sz;
			local_f = lf; local_r = lr;
			break;
		}
	}
	if (!hit) return;

	g.mode = MODE_AIR;
	g.x = hx; g.y = hy; g.z = hz;
	const double pen_f = hit_hl - std::abs(local_f);
	const double pen_r = hit_hw - std::abs(local_r);
	double nx = 0.0, nz = 0.0;
	if (pen_f < pen_r) {
		const double s = local_f >= 0.0 ? 1.0 : -1.0;
		nx = pfx * s; nz = pfz * s;
	} else {
		const double s = local_r >= 0.0 ? 1.0 : -1.0;
		nx = prx * s; nz = prz * s;
	}
	const double rvx = g.vx - car_vx;
	const double rvz = g.vz - car_vz;
	const double impact_spd = std::sqrt(rvx * rvx + rvz * rvz);
	const double vn = rvx * nx + rvz * nz;
	if (vn < 0.0) {
		g.vx -= 1.45 * vn * nx;
		g.vz -= 1.45 * vn * nz;
	}
	g.vx = g.vx * 0.45 + car_vx * 0.35 + nx * UtilityFunctions::randf_range(4.0, 8.0);
	g.vz = g.vz * 0.45 + car_vz * 0.35 + nz * UtilityFunctions::randf_range(4.0, 8.0);
	g.vy = UtilityFunctions::randf_range(5.5, 9.5);
	g.spin_yaw = rand_signed(18.0);
	g.spin_pitch = rand_signed(20.0);
	g.spin_roll = rand_signed(18.0);
	sparks(g.x, g.y, g.z, 6, 12.0, car_vx, car_vz);

	Array ev;
	ev.resize(6);
	ev[0] = g.source_enemy;
	ev[1] = g.damage;
	ev[2] = impact_spd;
	ev[3] = g.x;
	ev[4] = g.y;
	ev[5] = g.z;
	hits.append(ev);
}

Array FastGibs::update_gibs(double dt, Object *smoke_obj, bool has_car,
		double car_x, double car_z, double car_vx, double car_vz, double car_heading) {
	Array hits;
	spawned_this_frame = 0;
	if (live_count == 0 && !drawn) {
		return hits;
	}
	FastSmoke *smoke = Object::cast_to<FastSmoke>(smoke_obj);
	for (int s = 0; s < NUM_SHAPES; ++s) {
		batches[s].begin();
	}
	const bool cull = view.active;
	const double view_cx = view.cx;
	const double view_cz = view.cz;
	const double view_ux = view.ux;
	const double view_uz = view.uz;
	const double reach_u = view.half_u + GIB_VIEW_PAD;
	const double reach_v = view.half_v + GIB_VIEW_PAD;

	for (int i = 0; i < MAX_GIBS; ++i) {
		GibData &g = pool[i];
		if (!g.live) continue;
		const double a = g.age + dt;
		g.age = a;
		const double lf = g.life;
		if (a >= lf) {
			g.live = false;
			g.source_enemy = Variant();
			live_count--;
			continue;
		}
		const int mode = g.mode;
		if (mode == MODE_AIR || mode == MODE_THROWN) {
			const double prev_x = g.x, prev_y = g.y, prev_z = g.z;
			_fly(g, dt, smoke);
			if (g.mode == MODE_THROWN && has_car) {
				_check_pipe_hit_car(g, prev_x, prev_y, prev_z, car_x, car_z, car_vx, car_vz, car_heading, hits);
			}
		} else if (mode == MODE_GROUND) {
			_settle(g, dt);
		}
		if (cull) {
			const double dx = g.x - view_cx;
			const double dz = g.z - view_cz;
			if (std::abs(dx * view_ux + dz * view_uz) > reach_u || std::abs(dx * view_uz - dz * view_ux) > reach_v) {
				continue;
			}
		}
		FastMultiMesh &batch = batches[g.shape_id];
		const double fade = mind(1.0, (lf - a) / FADE_SECONDS);
		if (fade >= 1.0) {
			if (g.mode == MODE_REST) {
				if (g.tinted) {
					batch.push_transform_color(g.rest_xform, g.cr, g.cg, g.cb, 1.0f);
				} else {
					batch.push_transform(g.rest_xform);
				}
			} else {
				if (g.tinted) {
					batch.push_ypr_color(static_cast<float>(g.x), static_cast<float>(g.y), static_cast<float>(g.z),
						static_cast<float>(g.yaw), static_cast<float>(g.pitch), static_cast<float>(g.roll),
						g.sx, g.sy, g.sz, g.cr, g.cg, g.cb, 1.0f);
				} else {
					batch.push_ypr(static_cast<float>(g.x), static_cast<float>(g.y), static_cast<float>(g.z),
						static_cast<float>(g.yaw), static_cast<float>(g.pitch), static_cast<float>(g.roll),
						g.sx, g.sy, g.sz);
				}
			}
		} else {
			const double sink = (g.mode == MODE_AIR || g.mode == MODE_THROWN) ? 0.0 : g.clearance * (1.0 - fade);
			const float ff = static_cast<float>(fade);
			if (g.tinted) {
				batch.push_ypr_color(static_cast<float>(g.x), static_cast<float>(g.y - sink), static_cast<float>(g.z),
					static_cast<float>(g.yaw), static_cast<float>(g.pitch), static_cast<float>(g.roll),
					g.sx * ff, g.sy * ff, g.sz * ff, g.cr, g.cg, g.cb, 1.0f);
			} else {
				batch.push_ypr(static_cast<float>(g.x), static_cast<float>(g.y - sink), static_cast<float>(g.z),
					static_cast<float>(g.yaw), static_cast<float>(g.pitch), static_cast<float>(g.roll),
					g.sx * ff, g.sy * ff, g.sz * ff);
			}
		}
	}
	_commit_all();
	drawn = live_count > 0;
	return hits;
}

void FastGibs::_bind_methods() {
	ClassDB::bind_method(D_METHOD("setup_batch", "shape_id", "mm_rid", "tinted"), &FastGibs::setup_batch);
	ClassDB::bind_method(D_METHOD("register_recipe", "kind", "shape_ids", "sizes", "ats", "colors", "hefts", "clearances", "rest_clearances"), &FastGibs::register_recipe);
	ClassDB::bind_method(D_METHOD("set_view", "active", "cx", "cz", "ux", "uz", "hu", "hv"), &FastGibs::set_view);
	ClassDB::bind_method(D_METHOD("clear"), &FastGibs::clear);
	ClassDB::bind_method(D_METHOD("prewarm", "sim_x", "y", "sim_z"), &FastGibs::prewarm);
	ClassDB::bind_method(D_METHOD("end_prewarm"), &FastGibs::end_prewarm);
	ClassDB::bind_method(D_METHOD("burst", "kind", "x", "z", "heading", "vx", "vz", "push_x", "push_z", "power", "burning"), &FastGibs::burst);
	ClassDB::bind_method(D_METHOD("throw_rider", "x", "z", "heading", "vx", "vy", "vz", "from_y"), &FastGibs::throw_rider);
	ClassDB::bind_method(D_METHOD("throw_pipe", "x", "y", "z", "vx", "vy", "vz", "yaw", "damage", "source_enemy"), &FastGibs::throw_pipe);
	ClassDB::bind_method(D_METHOD("throw_wrench", "x", "y", "z", "vx", "vy", "vz", "yaw", "damage", "source_enemy"), &FastGibs::throw_wrench);
	ClassDB::bind_method(D_METHOD("sparks", "x", "y", "z", "count", "spd", "vx", "vz"), &FastGibs::sparks);
	ClassDB::bind_method(D_METHOD("update_gibs", "dt", "smoke_obj", "has_car", "car_x", "car_z", "car_vx", "car_vz", "car_heading"), &FastGibs::update_gibs);
	ClassDB::bind_method(D_METHOD("get_live_count"), &FastGibs::get_live_count);
	ClassDB::bind_method(D_METHOD("get_visible_mask"), &FastGibs::get_visible_mask);
}
