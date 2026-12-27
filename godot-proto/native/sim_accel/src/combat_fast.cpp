#include "combat_fast.h"

#include <algorithm>
#include <cmath>
#include <cstring>
#include <limits>

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

using namespace sim_fast;

namespace godot {

namespace {
constexpr double BULLET_SPEED = 58.0;
constexpr double BULLET_LIFE = 0.8;
constexpr double BULLET_RADIUS = 0.35;
constexpr double SPIRAL_STEP = 0.41;
constexpr double MUZZLE_HEIGHT = 1.9;
constexpr double MUZZLE_OFFSET = 1.2;

constexpr double MINE_DROP_REAR = 2.45;
constexpr double MINE_GRAVITY = 28.0;
constexpr double MINE_GROUND_DRAG = 9.0;
constexpr double MINE_SEEK_ACCEL = 90.0;
constexpr double MINE_SEEK_INTERVAL = 0.15;
constexpr double MINE_SEEK_SPIN = 9.0;
constexpr double MINE_FUSE = 4.0;

constexpr double GRENADE_DROP_REAR = 2.25;
constexpr double GRENADE_LAUNCH_HEIGHT = 1.15;
constexpr double GRENADE_CLEARANCE = 0.36;
constexpr double GRENADE_PHYS_RADIUS = 0.42;
constexpr double GRENADE_COLLIDE_RADIUS = 0.55;
constexpr double CLUSTER_PARENT_SCALE = 1.15;
constexpr double CLUSTER_BOMBLET_SCALE = 0.62;
constexpr double GRENADE_GRAVITY = 30.0;
constexpr double GRENADE_AIR_DRAG = 0.25;
constexpr double GRENADE_BOUNCE = 0.54;
constexpr double GRENADE_BOUNCE_KEEP = 0.80;
constexpr double GRENADE_SETTLE_SPEED = 2.4;
constexpr double GRENADE_SLIDE_FRICTION = 2.2;
constexpr double GRENADE_WALL_BOUNCE = 0.65;
constexpr double GRENADE_KICK_COOLDOWN = 0.12;
constexpr double GRENADE_PLAYER_GRACE = 0.28;
constexpr double GRENADE_FUSE = 1.5;
constexpr double CLUSTER_FUSE_MIN = 0.72;
constexpr double CLUSTER_FUSE_MAX = 0.96;

constexpr double NET_CAR_CLEARANCE = 1.45;
constexpr double NET_MIN_RANGE = 2.0;
constexpr double NET_MAX_RANGE = 15.0;
constexpr double NET_LAUNCH_HEIGHT = 1.55;
constexpr double NET_LAUNCH_FORWARD = 1.25;
constexpr double NET_PELLET_SPEED = 26.0;
constexpr double NET_PELLET_MIN_TIME = 0.16;
constexpr double NET_PELLET_MAX_TIME = 0.28;
constexpr double NET_PELLET_GRAVITY = 34.0;
constexpr double NET_POP_FRAC = 0.45;
constexpr double NET_EXPAND_MIN_TIME = 0.38;
constexpr double NET_EXPAND_MAX_TIME = 0.48;
constexpr double NET_GRAVITY = 34.0;
constexpr double NET_LEAD_FACTOR = 0.50;
constexpr double NET_MAX_LEAD = 5.0;
constexpr int NET_SOLVER_ITERS = 3;
constexpr double NET_MAX_NODE_SPEED = 95.0;
constexpr double NET_FADE_SECONDS = 0.32;
constexpr double NET_ROOF_CLEARANCE = 0.28;
constexpr double NET_OBB_PAD = 0.28;

// Palette rope colors: ROPE_DARK (#4e321e), ROPE (#6e472b), ROPE_LIGHT (#8f623c)
constexpr float ROPE_DARK_R = 78.0f / 255.0f;
constexpr float ROPE_DARK_G = 50.0f / 255.0f;
constexpr float ROPE_DARK_B = 30.0f / 255.0f;
constexpr float ROPE_R = 110.0f / 255.0f;
constexpr float ROPE_G = 71.0f / 255.0f;
constexpr float ROPE_B = 43.0f / 255.0f;
constexpr float ROPE_LIGHT_R = 143.0f / 255.0f;
constexpr float ROPE_LIGHT_G = 98.0f / 255.0f;
constexpr float ROPE_LIGHT_B = 60.0f / 255.0f;

constexpr double REPAIR_DROP_VALUE = 20.0;
constexpr double PICKUP_VIEW_PAD = 6.0;
constexpr double COLLECT_RADIUS = 2.2;
constexpr double MAGNET_ACCEL = 90.0;
constexpr double MAGNET_TOP_SPEED = 55.0;
constexpr double SCATTER_FRICTION = 3.5;
constexpr double HOVER_HEIGHT = 0.7;
constexpr double SCRAP_HOVER_HEIGHT = 1.4;
constexpr double SCRAP_RENDER_SCALE = 2.1;

inline double fposmod_d(double a, double b) {
	double r = std::fmod(a, b);
	if (r < 0.0) r += b;
	return r;
}
} // namespace

FastCombat::FastCombat() {
	nets.reserve(MAX_NETS);
}

void FastCombat::setup_batches(
		const RID &bullet_mm,
		const RID &mine_mm, const RID &mine_beacon_mm, const RID &mine_halo_mm,
		const RID &grenade_mm, const RID &grenade_spark_mm,
		const RID &net_pellet_mm, const RID &net_cord_mm, const RID &net_weight_mm, const RID &net_knot_mm,
		int net_weight_cap, int net_knot_cap,
		const RID &scrap_mm, const RID &scrap_halo_mm, const RID &scrap_beacon_mm,
		const RID &repair_mm, const RID &repair_halo_mm, const RID &repair_beacon_mm) {
	bullet_batch.init(bullet_mm, MAX_BULLETS, false, false);
	mine_batch.init(mine_mm, MAX_MINES, false, false);
	mine_beacon_batch.init(mine_beacon_mm, MAX_MINES, true, false);
	mine_halo_batch.init(mine_halo_mm, MAX_MINES, true, false);
	grenade_batch.init(grenade_mm, MAX_GRENADES, false, false);
	grenade_spark_batch.init(grenade_spark_mm, MAX_GRENADES, true, false);
	net_pellet_batch.init(net_pellet_mm, MAX_NETS, false, false);
	net_cord_batch.init(net_cord_mm, MAX_NET_CORD_INSTANCES, true, false);
	net_weight_batch.init(net_weight_mm, net_weight_cap, false, false);
	net_knot_batch.init(net_knot_mm, net_knot_cap, false, false);
	scrap_batch.init(scrap_mm, MAX_PICKUPS, false, false);
	scrap_halo_batch.init(scrap_halo_mm, MAX_PICKUPS, true, false);
	scrap_beacon_batch.init(scrap_beacon_mm, MAX_PICKUPS, true, false);
	repair_batch.init(repair_mm, MAX_REPAIR_BATCH, false, false);
	repair_halo_batch.init(repair_halo_mm, MAX_REPAIR_BATCH, true, false);
	repair_beacon_batch.init(repair_beacon_mm, MAX_REPAIR_BATCH, true, false);
}

void FastCombat::setup_net_topology(
		int node_count, int center_idx, int visible_cord_count, double eff_drag,
		const PackedVector2Array &rest_xz,
		const PackedFloat32Array &inv_mass,
		const PackedFloat32Array &air_drag,
		const PackedByteArray &is_perim,
		const PackedInt32Array &perim_idx,
		const PackedInt32Array &interior_idx,
		const PackedInt32Array &weight_idx,
		const PackedInt32Array &weight_inner_idx,
		const PackedInt32Array &cord_a,
		const PackedInt32Array &cord_b,
		const PackedFloat32Array &cord_rest,
		const PackedByteArray &cord_kind) {
	net_node_count = std::min(node_count, MAX_NET_NODES);
	net_center_idx = center_idx;
	net_visible_cord_count = visible_cord_count;
	net_eff_drag = eff_drag;

	net_rest_xz.assign(rest_xz.ptr(), rest_xz.ptr() + rest_xz.size());
	net_inv_mass.assign(inv_mass.ptr(), inv_mass.ptr() + inv_mass.size());
	net_air_drag.assign(air_drag.ptr(), air_drag.ptr() + air_drag.size());
	net_is_perim.assign(is_perim.ptr(), is_perim.ptr() + is_perim.size());
	net_perim_idx.assign(perim_idx.ptr(), perim_idx.ptr() + perim_idx.size());
	net_interior_idx.assign(interior_idx.ptr(), interior_idx.ptr() + interior_idx.size());
	net_weight_idx.assign(weight_idx.ptr(), weight_idx.ptr() + weight_idx.size());
	net_weight_inner_idx.assign(weight_inner_idx.ptr(), weight_inner_idx.ptr() + weight_inner_idx.size());
	net_cord_a.assign(cord_a.ptr(), cord_a.ptr() + cord_a.size());
	net_cord_b.assign(cord_b.ptr(), cord_b.ptr() + cord_b.size());
	net_cord_rest.assign(cord_rest.ptr(), cord_rest.ptr() + cord_rest.size());
	net_cord_kind.assign(cord_kind.ptr(), cord_kind.ptr() + cord_kind.size());
}

void FastCombat::set_view(bool active, double cx, double cz, double ux, double uz, double hu, double hv) {
	view.active = active;
	view.cx = cx;
	view.cz = cz;
	view.ux = ux;
	view.uz = uz;
	view.half_u = hu;
	view.half_v = hv;
}

void FastCombat::clear() {
	bullet_count = 0;
	for (int i = 0; i < mine_count; ++i) {
		mines[i].target_ref.unref();
		mines[i].target = nullptr;
	}
	mine_count = 0;
	for (int i = 0; i < grenade_count; ++i) {
		grenades[i].trail = Variant();
	}
	grenade_count = 0;
	nets.clear();
	pickup_count = 0;
	spawned_revision++;
	shot_angle = 0.0;
	turret_angle = 0.0;
	gun_cooldown = 0.0;
	mine_cooldown = 0.0;
	grenade_cooldown = 0.0;
	net_cooldown = 0.0;
	net_aim_angle = 0.0;
}

// ---------------------------------------------------------------------------
// Gun (spiral turret + bullets + Ferro homing via enemy spatial grid)
// ---------------------------------------------------------------------------
double FastCombat::update_gun(double dt, double cycle_scale,
		double car_x, double car_z, double car_vx, double car_vz,
		int gun_barrels, double gun_fire_rate, double gun_damage, int gun_pierce,
		double gun_blind_bonus, bool magnetized,
		const Array &active_enemies, Object *fast_enemies_obj,
		const Callable &on_shot) {
	if (gun_barrels > 0) {
		const double interval = 1.0 / gun_fire_rate;
		gun_cooldown = mind(gun_cooldown - dt * cycle_scale, interval);
		while (gun_cooldown <= 0.0) {
			gun_cooldown += interval;
			shot_angle = fposmod_d(shot_angle + SPIRAL_STEP, kTau);
			const double base_h = FastTerrain::ground_height(car_x, car_z) + MUZZLE_HEIGHT;
			for (int barrel = 0; barrel < gun_barrels; ++barrel) {
				if (bullet_count >= MAX_BULLETS) break;
				const double direction = shot_angle + (static_cast<double>(barrel) * kTau) / static_cast<double>(gun_barrels);
				const double dx = std::sin(direction);
				const double dz = std::cos(direction);
				BulletData &b = bullets[bullet_count++];
				b.x = car_x + dx * MUZZLE_OFFSET;
				b.y = base_h;
				b.z = car_z + dz * MUZZLE_OFFSET;
				b.vx = dx * BULLET_SPEED + car_vx * 0.5;
				b.vz = dz * BULLET_SPEED + car_vz * 0.5;
				b.life = BULLET_LIFE;
				b.damage = gun_damage;
				b.pierce = gun_pierce;
				b.last_hit = nullptr;
			}
			if (on_shot.is_valid()) {
				on_shot.call();
			}
		}
		const double progress = 1.0 - gun_cooldown / interval;
		turret_angle = shot_angle + SPIRAL_STEP * progress;
	}

	if (bullet_count == 0) return turret_angle;

	FastEnemySystem *fenemies = Object::cast_to<FastEnemySystem>(fast_enemies_obj);
	if (fenemies) {
		fenemies->ensure_grid(active_enemies, car_x, car_z);
	}

	for (int i = bullet_count - 1; i >= 0; --i) {
		BulletData &b = bullets[i];
		b.life -= dt;
		if (magnetized && fenemies && fenemies->active_count > 0) {
			FastEnemy *best_e = fenemies->nearest_ferro_fast(b.x, b.z, 10.0, b.last_hit);
			if (best_e) {
				const double spd = std::sqrt(b.vx * b.vx + b.vz * b.vz);
				if (spd > 1.0) {
					const double cur_a = std::atan2(b.vx, b.vz);
					const double want_a = std::atan2(best_e->x - b.x, best_e->z - b.z);
					const double next_a = cur_a + clampd(wrap_angle(want_a - cur_a), -2.6 * dt, 2.6 * dt);
					b.vx = std::sin(next_a) * spd;
					b.vz = std::cos(next_a) * spd;
				}
			}
		}
		b.x += b.vx * dt;
		b.z += b.vz * dt;
		bool spent = b.life <= 0.0;
		if (!spent && fenemies && fenemies->active_count > 0) {
			FastEnemy *enemy = fenemies->first_within_fast(b.x, b.z, BULLET_RADIUS);
			if (enemy && enemy != b.last_hit) {
				double damage = b.damage;
				if (enemy->blind_timer > 0.0) {
					damage *= 1.0 + gun_blind_bonus;
				}
				fenemies->hurt_fast(enemy, damage, false);
				enemy->flinch = 1.0;
				b.last_hit = enemy;
				b.pierce -= 1;
				spent = b.pierce < 0;
			}
		}
		if (spent) {
			bullets[i] = bullets[--bullet_count];
		}
	}
	return turret_angle;
}

// ---------------------------------------------------------------------------
// Mines
// ---------------------------------------------------------------------------
void FastCombat::_spawn_mines(double car_x, double car_z, double car_vx, double car_vz, double car_heading,
		int explosive_count, double mine_radius, double mine_damage, double mine_trigger, double mine_seek_range) {
	const double fx = std::sin(car_heading);
	const double fz = std::cos(car_heading);
	const double rx = fz;
	const double rz = -fx;
	const int cnt = std::max(1, explosive_count);
	const double spread = cnt == 1 ? 0.0 : (cnt == 2 ? 1.15 : 1.55);

	for (int i = 0; i < cnt; ++i) {
		if (mine_count >= MAX_MINES) break;
		const double t = cnt == 1 ? 0.0 : (static_cast<double>(i) / static_cast<double>(cnt - 1) * 2.0 - 1.0);
		const double lateral = t * spread + rand_signed(0.2);
		const double rear = MINE_DROP_REAR + std::abs(t) * 0.35 + rand_signed(0.15);
		const double mx = car_x - fx * rear + rx * lateral;
		const double mz = car_z - fz * rear + rz * lateral;
		MineData &m = mines[mine_count++];
		m.x = mx;
		m.z = mz;
		m.y = FastTerrain::ground_height(mx, mz) + 0.45;
		m.vx = car_vx * 0.14 + rx * t * 2.6;
		m.vz = car_vz * 0.14 + rz * t * 2.6;
		m.vy = 1.8;
		m.yaw = UtilityFunctions::randf() * kTau;
		m.fuse = MINE_FUSE;
		m.max_fuse = MINE_FUSE;
		m.radius = mine_radius;
		m.damage = mine_damage;
		m.trigger = mine_trigger;
		m.seek = mine_seek_range;
		m.seek_timer = UtilityFunctions::randf() * MINE_SEEK_INTERVAL;
		m.target_ref.unref();
		m.target = nullptr;
		m.mode = MODE_AIR;
	}
}

void FastCombat::update_mines(double dt, double cycle_scale,
		double car_x, double car_z, double car_vx, double car_vz, double car_heading,
		double mine_interval, int explosive_count, double mine_radius, double mine_damage,
		double mine_trigger, double mine_seek_range,
		const Array &active_enemies, Object *fast_enemies_obj,
		const Callable &on_explode, const Callable &on_mine_drop) {
	if (mine_interval > 0.0) {
		mine_cooldown = mind(mine_cooldown - dt * cycle_scale, mine_interval);
		if (mine_cooldown <= 0.0) {
			mine_cooldown += mine_interval;
			_spawn_mines(car_x, car_z, car_vx, car_vz, car_heading, explosive_count,
					mine_radius, mine_damage, mine_trigger, mine_seek_range);
			if (on_mine_drop.is_valid()) on_mine_drop.call();
		}
	} else {
		mine_cooldown = 0.0;
	}

	if (mine_count == 0) return;

	FastEnemySystem *fenemies = Object::cast_to<FastEnemySystem>(fast_enemies_obj);
	if (fenemies) {
		fenemies->ensure_grid(active_enemies, car_x, car_z);
	}

	const double drag = std::exp(-MINE_GROUND_DRAG * dt);
	for (int i = mine_count - 1; i >= 0; --i) {
		MineData &m = mines[i];
		m.fuse -= dt;
		if (m.mode == MODE_AIR) {
			m.vy -= MINE_GRAVITY * dt;
			m.x += m.vx * dt;
			m.y += m.vy * dt;
			m.z += m.vz * dt;
			const double fl = FastTerrain::ground_height(m.x, m.z);
			if (m.y <= fl) {
				m.y = fl;
				m.vy = 0.0;
				m.mode = MODE_GROUND;
			}
		} else {
			if (m.seek > 0.0 && fenemies) {
				m.seek_timer -= dt;
				if (m.seek_timer <= 0.0) {
					m.seek_timer = MINE_SEEK_INTERVAL;
					FastEnemy *found = fenemies->first_within_fast(m.x, m.z, m.seek);
					m.target = found;
					m.target_ref = found ? Ref<FastEnemy>(found) : Ref<FastEnemy>();
				}
				if (m.target && m.target->life == FastEnemy::LIFE_ACTIVE) {
					const double dx = m.target->x - m.x;
					const double dz = m.target->z - m.z;
					const double dist = std::sqrt(dx * dx + dz * dz);
					if (dist >= 0.1) {
						m.vx += (dx / dist) * MINE_SEEK_ACCEL * dt;
						m.vz += (dz / dist) * MINE_SEEK_ACCEL * dt;
						m.yaw += MINE_SEEK_SPIN * dt;
					}
				}
			}
			m.vx *= drag;
			m.vz *= drag;
			m.x += m.vx * dt;
			m.z += m.vz * dt;
			m.y = FastTerrain::ground_height(m.x, m.z);
		}

		bool triggered = m.fuse <= 0.0;
		if (!triggered && fenemies && fenemies->active_count > 0) {
			triggered = fenemies->first_within_fast(m.x, m.z, m.trigger) != nullptr;
		}
		if (triggered) {
			const double ex = m.x, ez = m.z, er = m.radius, ed = m.damage;
			m.target_ref.unref();
			m.target = nullptr;
			mines[i] = mines[--mine_count];
			mines[mine_count].target_ref.unref();
			mines[mine_count].target = nullptr;
			if (on_explode.is_valid()) {
				on_explode.call(ex, ez, er, ed);
			}
		}
	}
}

// ---------------------------------------------------------------------------
// Grenades
// ---------------------------------------------------------------------------
void FastCombat::_spawn_grenades(double car_x, double car_z, double car_vx, double car_vz, double car_heading,
		int explosive_count, double grenade_radius, double grenade_damage,
		int cluster_count, double cluster_radius, double cluster_damage, Object *trail_pool_obj) {
	const double fx = std::sin(car_heading);
	const double fz = std::cos(car_heading);
	const int cnt = std::max(1, explosive_count);
	const double max_fan = cnt == 1 ? 0.0 : (cnt == 2 ? 0.36 : 0.52);

	for (int i = 0; i < cnt; ++i) {
		if (grenade_count >= MAX_GRENADES) break;
		const double t = cnt == 1 ? 0.0 : (static_cast<double>(i) / static_cast<double>(cnt - 1) * 2.0 - 1.0);
		const double angle = car_heading + kPi + t * max_fan + rand_signed(0.12);
		const double throw_spd = UtilityFunctions::randf_range(9.5, 13.5);
		const double gx = car_x - fx * GRENADE_DROP_REAR + fz * t * 0.55;
		const double gz = car_z - fz * GRENADE_DROP_REAR - fx * t * 0.55;
		GrenadeData &g = grenades[grenade_count++];
		g.x = gx;
		g.z = gz;
		g.y = FastTerrain::ground_height(gx, gz) + GRENADE_LAUNCH_HEIGHT;
		g.vx = car_vx * 0.42 + std::sin(angle) * throw_spd;
		g.vz = car_vz * 0.42 + std::cos(angle) * throw_spd;
		g.vy = UtilityFunctions::randf_range(7.0, 10.5);
		g.yaw = angle;
		g.pitch = UtilityFunctions::randf() * kTau;
		g.roll = UtilityFunctions::randf() * kTau;
		g.spin_yaw = rand_signed(12.0);
		g.spin_pitch = UtilityFunctions::randf_range(9.0, 16.0) * (UtilityFunctions::randf() < 0.5 ? -1.0 : 1.0);
		g.spin_roll = rand_signed(12.0);
		g.mode = MODE_AIR;
		g.fuse = GRENADE_FUSE;
		g.max_fuse = GRENADE_FUSE;
		g.age = 0.0;
		g.radius = grenade_radius;
		g.damage = grenade_damage;
		g.kick_cooldown = 0.0;
		g.is_submunition = false;
		g.cluster_count = cluster_count;
		g.cluster_radius = cluster_radius;
		g.cluster_damage = cluster_damage;
		g.scale = cluster_count > 0 ? CLUSTER_PARENT_SCALE : 1.0;
		g.trail = trail_pool_obj ? trail_pool_obj->call("acquire", g.x, g.y + 0.25 * g.scale, g.z, g.scale) : Variant();
	}
}

void FastCombat::_spawn_cluster_bomblets(const GrenadeData &parent, Object *trail_pool_obj) {
	const int cnt = parent.cluster_count;
	const double base_angle = UtilityFunctions::randf() * kTau;
	const double gnd = FastTerrain::ground_height(parent.x, parent.z);
	const double launch_y = maxd(parent.y, gnd + 0.55);
	for (int k = 0; k < cnt; ++k) {
		if (grenade_count >= MAX_GRENADES) break;
		const double angle = base_angle + (static_cast<double>(k) / static_cast<double>(cnt)) * kTau + rand_signed(0.28);
		const double out_spd = UtilityFunctions::randf_range(6.8, 10.8);
		GrenadeData &b = grenades[grenade_count++];
		b.x = parent.x + std::sin(angle) * 0.45;
		b.z = parent.z + std::cos(angle) * 0.45;
		b.y = launch_y;
		b.vx = parent.vx * 0.18 + std::sin(angle) * out_spd;
		b.vz = parent.vz * 0.18 + std::cos(angle) * out_spd;
		b.vy = UtilityFunctions::randf_range(7.2, 10.6);
		b.yaw = angle;
		b.pitch = UtilityFunctions::randf() * kTau;
		b.roll = UtilityFunctions::randf() * kTau;
		b.spin_yaw = rand_signed(18.0);
		b.spin_pitch = UtilityFunctions::randf_range(12.0, 20.0) * (UtilityFunctions::randf() < 0.5 ? -1.0 : 1.0);
		b.spin_roll = rand_signed(18.0);
		b.mode = MODE_AIR;
		const double fuse = UtilityFunctions::randf_range(CLUSTER_FUSE_MIN, CLUSTER_FUSE_MAX);
		b.fuse = fuse;
		b.max_fuse = fuse;
		b.age = 0.0;
		b.radius = parent.cluster_radius;
		b.damage = parent.cluster_damage;
		b.kick_cooldown = 0.14;
		b.is_submunition = true;
		b.scale = CLUSTER_BOMBLET_SCALE;
		b.trail = trail_pool_obj ? trail_pool_obj->call("acquire", b.x, b.y + 0.25 * b.scale, b.z, b.scale) : Variant();
		b.cluster_count = 0;
		b.cluster_radius = 0.0;
		b.cluster_damage = 0.0;
	}
}

bool FastCombat::_try_kick_grenade_by_circle(GrenadeData &g, double cx, double cz, double cvx, double cvz,
		double c_radius, const Callable &on_kick) {
	const double reach = c_radius + GRENADE_COLLIDE_RADIUS * g.scale;
	const double dx = g.x - cx;
	const double dz = g.z - cz;
	const double dist_sq = dx * dx + dz * dz;
	if (dist_sq > reach * reach) return false;
	const double dist = std::sqrt(dist_sq);
	double nx = 0.0, nz = 0.0;
	if (dist > 0.01) {
		nx = dx / dist;
		nz = dz / dist;
	} else {
		const double a = UtilityFunctions::randf() * kTau;
		nx = std::sin(a);
		nz = std::cos(a);
	}
	g.x = cx + nx * (reach + 0.18);
	g.z = cz + nz * (reach + 0.18);
	const double cspd = std::sqrt(cvx * cvx + cvz * cvz);
	const double punt = maxd(8.5, cspd * 0.7) + UtilityFunctions::randf_range(3.0, 7.0);
	g.vx = cvx * 0.85 + nx * punt + rand_signed(2.5);
	g.vz = cvz * 0.85 + nz * punt + rand_signed(2.5);
	g.vy = maxd(g.vy, UtilityFunctions::randf_range(6.5, 11.5) + mind(4.5, cspd * 0.16));
	g.mode = MODE_AIR;
	g.spin_yaw = rand_signed(20.0);
	g.spin_pitch = rand_signed(22.0);
	g.spin_roll = rand_signed(20.0);
	g.kick_cooldown = GRENADE_KICK_COOLDOWN;
	if (on_kick.is_valid()) {
		on_kick.call(g.x, g.y, g.z, g.vx, g.vz);
	}
	return true;
}

void FastCombat::update_grenades(double dt, double cycle_scale,
		double car_x, double car_z, double car_vx, double car_vz, double car_heading,
		double grenade_interval, int explosive_count, double grenade_radius, double grenade_damage,
		int cluster_count, double cluster_radius, double cluster_damage,
		const Array &active_enemies, const Array &wrecks,
		Object *fast_enemies_obj, Object *fast_world_obj, Object *trail_pool_obj,
		const Callable &on_explode, const Callable &on_grenade_toss, const Callable &on_grenade_kick) {
	if (grenade_interval > 0.0) {
		grenade_cooldown = mind(grenade_cooldown - dt * cycle_scale, grenade_interval);
		if (grenade_cooldown <= 0.0) {
			grenade_cooldown += grenade_interval;
			_spawn_grenades(car_x, car_z, car_vx, car_vz, car_heading, explosive_count,
					grenade_radius, grenade_damage, cluster_count, cluster_radius, cluster_damage, trail_pool_obj);
			if (on_grenade_toss.is_valid()) on_grenade_toss.call();
		}
	} else {
		grenade_cooldown = 0.0;
	}

	if (grenade_count == 0) return;

	FastEnemySystem *fenemies = Object::cast_to<FastEnemySystem>(fast_enemies_obj);
	FastWorld *fworld = Object::cast_to<FastWorld>(fast_world_obj);
	if (fenemies) {
		fenemies->ensure_grid(active_enemies, car_x, car_z);
	}

	const int wn = std::min(static_cast<int>(wrecks.size()), FastEnemySystem::MAX_ENEMIES);
	FastEnemy *wptrs[FastEnemySystem::MAX_ENEMIES];
	for (int i = 0; i < wn; ++i) {
		wptrs[i] = Object::cast_to<FastEnemy>(static_cast<Object *>(wrecks[i]));
	}

	const double air_drag = std::exp(-GRENADE_AIR_DRAG * dt);
	const double ground_drag = std::exp(-GRENADE_SLIDE_FRICTION * dt);
	const double spin_damp = std::exp(-4.0 * dt);
	std::vector<GrenadeData> pending_clusters;

	for (int i = grenade_count - 1; i >= 0; --i) {
		GrenadeData &g = grenades[i];
		const double clearance = GRENADE_CLEARANCE * g.scale;
		g.age += dt;
		g.fuse -= dt;
		g.kick_cooldown = maxd(0.0, g.kick_cooldown - dt);

		if (g.mode == MODE_AIR) {
			g.vy -= GRENADE_GRAVITY * dt;
			g.vx *= air_drag;
			g.vz *= air_drag;
			g.x += g.vx * dt;
			g.y += g.vy * dt;
			g.z += g.vz * dt;
			g.yaw += g.spin_yaw * dt;
			g.pitch += g.spin_pitch * dt;
			g.roll += g.spin_roll * dt;

			const double fl = FastTerrain::ground_height(g.x, g.z) + clearance;
			if (g.y <= fl && g.vy <= 0.0) {
				g.y = fl;
				const double impact = -g.vy;
				const double spd = std::sqrt(g.vx * g.vx + g.vz * g.vz);
				if (impact > GRENADE_SETTLE_SPEED) {
					g.vy = impact * GRENADE_BOUNCE;
					g.vx *= GRENADE_BOUNCE_KEEP;
					g.vz *= GRENADE_BOUNCE_KEEP;
					const double tumble = clampd(spd * 0.9 + impact * 0.6, 3.0, 16.0);
					g.spin_yaw = rand_signed(tumble);
					g.spin_pitch = rand_signed(tumble);
					g.spin_roll = rand_signed(tumble);
				} else {
					g.vy = 0.0;
					g.mode = MODE_GROUND;
				}
			}
		} else {
			g.vx *= ground_drag;
			g.vz *= ground_drag;
			g.x += g.vx * dt;
			g.z += g.vz * dt;
			const double spd = std::sqrt(g.vx * g.vx + g.vz * g.vz);
			if (spd > 0.2) {
				g.yaw += wrap_angle(std::atan2(g.vx, g.vz) - g.yaw) * mind(1.0, 8.0 * dt);
				g.pitch += (spd / clearance) * dt;
			} else {
				g.spin_yaw *= spin_damp;
				g.yaw += g.spin_yaw * dt;
			}
			g.y = FastTerrain::ground_height(g.x, g.z) + clearance;
		}

		if (fworld) {
			double cnx = 0.0, cnz = 0.0;
			bool chard = false;
			if (fworld->resolve_fast(g.x, g.z, GRENADE_PHYS_RADIUS * g.scale, cnx, cnz, chard)) {
				const double into = g.vx * cnx + g.vz * cnz;
				if (into < 0.0) {
					g.vx -= (1.0 + GRENADE_WALL_BOUNCE) * into * cnx;
					g.vz -= (1.0 + GRENADE_WALL_BOUNCE) * into * cnz;
					g.spin_yaw = rand_signed(16.0);
					g.spin_pitch = rand_signed(16.0);
				}
			}
		}

		if (g.kick_cooldown <= 0.0) {
			const double gnd = FastTerrain::ground_height(g.x, g.z);
			if (g.y <= gnd + 2.3) {
				const double collide_r = GRENADE_COLLIDE_RADIUS * g.scale;
				bool kicked = false;
				if (fenemies && fenemies->active_count > 0) {
					FastEnemy *kicker = fenemies->first_within_fast(g.x, g.z, collide_r);
					if (kicker) {
						kicked = _try_kick_grenade_by_circle(g, kicker->x, kicker->z, kicker->vx, kicker->vz, kicker->spec_ptr->radius, on_grenade_kick);
					}
				}
				if (!kicked) {
					for (int wi = 0; wi < wn; ++wi) {
						FastEnemy *we = wptrs[wi];
						if (_try_kick_grenade_by_circle(g, we->x, we->z, we->vx, we->vz, we->spec_ptr->radius, on_grenade_kick)) {
							kicked = true;
							break;
						}
					}
				}
				if (!kicked && g.age > GRENADE_PLAYER_GRACE) {
					_try_kick_grenade_by_circle(g, car_x, car_z, car_vx, car_vz, 1.45, on_grenade_kick);
				}
			}
		}

		if (trail_pool_obj && g.trail.get_type() != Variant::NIL) {
			trail_pool_obj->call("move", g.trail, g.x, g.y + 0.25 * g.scale, g.z);
		}

		if (g.fuse <= 0.0) {
			if (trail_pool_obj && g.trail.get_type() != Variant::NIL) {
				trail_pool_obj->call("release", g.trail);
			}
			GrenadeData copy = g;
			copy.trail = Variant();
			g.trail = Variant();
			grenades[i] = grenades[--grenade_count];
			grenades[grenade_count].trail = Variant();
			if (on_explode.is_valid()) {
				on_explode.call(copy.x, copy.z, copy.radius, copy.damage);
			}
			if (!copy.is_submunition && copy.cluster_count > 0) {
				pending_clusters.push_back(copy);
			}
		}
	}

	for (const GrenadeData &parent : pending_clusters) {
		_spawn_cluster_bomblets(parent, trail_pool_obj);
	}
}

// ---------------------------------------------------------------------------
// Capture Nets (81-node PBD cloth + 3D vehicle OBB draping)
// ---------------------------------------------------------------------------
bool FastCombat::_point_in_net_polygon(const NetData &n, double px, double pz) const {
	const int cnt = static_cast<int>(net_perim_idx.size());
	if (cnt < 3) return false;
	bool inside = false;
	Vector3 prev = n.pos[net_perim_idx[cnt - 1]];
	for (int k = 0; k < cnt; ++k) {
		const Vector3 curr = n.pos[net_perim_idx[k]];
		if ((static_cast<double>(curr.z) > pz) != (static_cast<double>(prev.z) > pz)) {
			const double x_int = (static_cast<double>(prev.x) - static_cast<double>(curr.x)) * (pz - static_cast<double>(curr.z))
				/ (static_cast<double>(prev.z) - static_cast<double>(curr.z)) + static_cast<double>(curr.x);
			if (px < x_int) {
				inside = !inside;
			}
		}
		prev = curr;
	}
	return inside;
}

bool FastCombat::_enemy_under_net(const NetData &n, const FastEnemy *e) const {
	const double dx = e->x - n.x;
	const double dz = e->z - n.z;
	const double max_r = n.live_radius + e->spec_ptr->half_length;
	if (dx * dx + dz * dz > max_r * max_r) return false;
	if (_point_in_net_polygon(n, e->x, e->z)) return true;
	if (e->spec_ptr->half_length > 1.0) {
		const double efx = std::sin(e->heading);
		const double efz = std::cos(e->heading);
		const double probe = e->spec_ptr->half_length * 0.55;
		if (_point_in_net_polygon(n, e->x + efx * probe, e->z + efz * probe)) return true;
		if (_point_in_net_polygon(n, e->x - efx * probe, e->z - efz * probe)) return true;
	}
	return false;
}

int FastCombat::_snare_enemies_under_net(NetData &n, FastEnemySystem *fenemies, bool initial_impact) {
	if (n.hold_timer <= 0.0 || !fenemies) return 0;
	int caught = 0;
	for (int i = 0; i < n.near_count; ++i) {
		FastEnemy *e = n.near_ptrs[i];
		if (!e || e->life != FastEnemy::LIFE_ACTIVE) continue;
		if (_enemy_under_net(n, e)) {
			if (fenemies->snare_fast(e, n.hold_timer, initial_impact)) {
				caught++;
			}
		}
	}
	return caught;
}

bool FastCombat::_try_launch_net(double car_x, double car_z, double car_heading,
		double net_radius, double net_duration, FastEnemySystem *fenemies) {
	if (!fenemies || fenemies->active_count <= 0) return false;
	const double min_range = NET_CAR_CLEARANCE + NET_MIN_RANGE;
	const double max_range = NET_CAR_CLEARANCE + NET_MAX_RANGE;
	const double min_sq = min_range * min_range;

	const int an = fenemies->active_count;
	FastEnemy *candidates[FastEnemySystem::MAX_ENEMIES];
	int cand_n = 0;
	for (int i = 0; i < an; ++i) {
		FastEnemy *e = fenemies->active_ptrs[i];
		const double max_reach = max_range + e->spec_ptr->radius;
		const double dx = e->x - car_x;
		const double dz = e->z - car_z;
		const double dist_sq = dx * dx + dz * dz;
		if (dist_sq >= min_sq && dist_sq <= max_reach * max_reach) {
			candidates[cand_n++] = e;
		}
	}
	if (cand_n == 0) return false;

	FastEnemy *best = nullptr;
	int best_total = -1;
	int best_fresh = -1;
	double best_dist_sq = std::numeric_limits<double>::infinity();

	for (int ci = 0; ci < cand_n; ++ci) {
		FastEnemy *c = candidates[ci];
		int total = 0;
		int fresh = 0;
		for (int oi = 0; oi < an; ++oi) {
			FastEnemy *other = fenemies->active_ptrs[oi];
			const double reach = net_radius + other->spec_ptr->radius;
			const double dx = other->x - c->x;
			const double dz = other->z - c->z;
			if (dx * dx + dz * dz <= reach * reach) {
				total++;
				if (other->net_timer <= 0.35) fresh++;
			}
		}
		const double cdx = c->x - car_x;
		const double cdz = c->z - car_z;
		const double dist_sq = cdx * cdx + cdz * cdz;
		if (total > best_total
				|| (total == best_total && fresh > best_fresh)
				|| (total == best_total && fresh == best_fresh && dist_sq < best_dist_sq)) {
			best = c;
			best_total = total;
			best_fresh = fresh;
			best_dist_sq = dist_sq;
		}
	}
	if (!best) return false;

	double sum_x = 0.0, sum_z = 0.0;
	int cluster_count = 0;
	double free_vx = 0.0, free_vz = 0.0;
	int free_count = 0;
	double max_target_h = best->spec_ptr->height;
	for (int oi = 0; oi < an; ++oi) {
		FastEnemy *other = fenemies->active_ptrs[oi];
		const double reach = net_radius + other->spec_ptr->radius;
		const double dx = other->x - best->x;
		const double dz = other->z - best->z;
		if (dx * dx + dz * dz <= reach * reach) {
			sum_x += other->x;
			sum_z += other->z;
			cluster_count++;
			max_target_h = maxd(max_target_h, other->spec_ptr->height);
			if (other->net_timer <= 0.0) {
				free_vx += other->vx;
				free_vz += other->vz;
				free_count++;
			}
		}
	}

	double aim_x = best->x;
	double aim_z = best->z;
	if (cluster_count > 1) {
		const double cx = sum_x / static_cast<double>(cluster_count);
		const double cz = sum_z / static_cast<double>(cluster_count);
		int centroid_count = 0;
		for (int oi = 0; oi < an; ++oi) {
			FastEnemy *other = fenemies->active_ptrs[oi];
			const double reach = net_radius + other->spec_ptr->radius;
			const double dx = other->x - cx;
			const double dz = other->z - cz;
			if (dx * dx + dz * dz <= reach * reach) centroid_count++;
		}
		if (centroid_count >= best_total) {
			aim_x = cx;
			aim_z = cz;
		}
	}

	const double fx = std::sin(car_heading);
	const double fz = std::cos(car_heading);
	const double sx = car_x + fx * NET_LAUNCH_FORWARD;
	const double sz = car_z + fz * NET_LAUNCH_FORWARD;
	const double sy = FastTerrain::ground_height(sx, sz) + NET_LAUNCH_HEIGHT;

	const double to_x = aim_x - sx;
	const double to_z = aim_z - sz;
	const double dist = std::sqrt(to_x * to_x + to_z * to_z);
	double pellet_t = clampd((dist * NET_POP_FRAC) / NET_PELLET_SPEED, NET_PELLET_MIN_TIME, NET_PELLET_MAX_TIME);
	double expand_t = clampd(NET_EXPAND_MIN_TIME + dist * 0.006, NET_EXPAND_MIN_TIME, NET_EXPAND_MAX_TIME);
	const double lead_t = pellet_t + expand_t;

	double lead_x = 0.0, lead_z = 0.0;
	if (free_count > 0) {
		lead_x = (free_vx / static_cast<double>(free_count)) * lead_t * NET_LEAD_FACTOR;
		lead_z = (free_vz / static_cast<double>(free_count)) * lead_t * NET_LEAD_FACTOR;
		const double lead_len = std::sqrt(lead_x * lead_x + lead_z * lead_z);
		if (lead_len > NET_MAX_LEAD) {
			lead_x *= NET_MAX_LEAD / lead_len;
			lead_z *= NET_MAX_LEAD / lead_len;
		}
	}

	double tx = aim_x + lead_x;
	double tz = aim_z + lead_z;
	const double from_car_x = tx - car_x;
	const double from_car_z = tz - car_z;
	const double from_car_dist = std::sqrt(from_car_x * from_car_x + from_car_z * from_car_z);
	if (from_car_dist < 0.001) {
		tx = car_x + fx * min_range;
		tz = car_z + fz * min_range;
	} else if (from_car_dist < min_range) {
		tx = car_x + (from_car_x / from_car_dist) * min_range;
		tz = car_z + (from_car_z / from_car_dist) * min_range;
	} else if (from_car_dist > max_range) {
		tx = car_x + (from_car_x / from_car_dist) * max_range;
		tz = car_z + (from_car_z / from_car_dist) * max_range;
	}

	const double flight_dx = tx - sx;
	const double flight_dz = tz - sz;
	const double flight_dist = std::sqrt(flight_dx * flight_dx + flight_dz * flight_dz);
	pellet_t = clampd((flight_dist * NET_POP_FRAC) / NET_PELLET_SPEED, NET_PELLET_MIN_TIME, NET_PELLET_MAX_TIME);
	expand_t = clampd(NET_EXPAND_MIN_TIME + flight_dist * 0.006, NET_EXPAND_MIN_TIME, NET_EXPAND_MAX_TIME);
	if (max_target_h > 2.2) {
		expand_t = mind(NET_EXPAND_MAX_TIME + 0.06, expand_t + (max_target_h - 2.2) * 0.03);
	}
	net_aim_angle = std::atan2(flight_dx, flight_dz);

	const double origin_y = sy + 0.35;
	const double px = lerpd(sx, tx, NET_POP_FRAC);
	const double pz = lerpd(sz, tz, NET_POP_FRAC);
	const double land_y = FastTerrain::ground_height(tx, tz) + 0.35 + maxd(0.0, max_target_h - 2.6) * 0.35;
	const double pop_ground = maxd(FastTerrain::ground_height(px, pz), FastTerrain::ground_height(tx, tz));
	const double py = maxd(origin_y + 1.15, pop_ground + maxd(3.25, max_target_h + 1.35));
	const double pvx = (px - sx) / maxd(0.05, pellet_t);
	const double pvz = (pz - sz) / maxd(0.05, pellet_t);
	const double pvy = ((py - origin_y) + 0.5 * NET_PELLET_GRAVITY * pellet_t * pellet_t) / maxd(0.05, pellet_t);

	if (static_cast<int>(nets.size()) >= MAX_NETS) {
		nets.erase(nets.begin());
	}
	nets.emplace_back();
	NetData &n = nets.back();
	n.start_x = sx; n.start_y = origin_y; n.start_z = sz;
	n.x = sx; n.y = origin_y; n.z = sz;
	n.target_x = tx; n.target_y = land_y; n.target_z = tz;
	n.pop_x = px; n.pop_y = py; n.pop_z = pz;
	n.pellet_vx = pvx; n.pellet_vy = pvy; n.pellet_vz = pvz;
	n.pellet_yaw = net_aim_angle;
	n.pellet_pitch = -std::atan2(pvy, maxd(0.1, std::sqrt(pvx * pvx + pvz * pvz)));
	n.pellet_roll = 0.0;
	n.flight_time = 0.0; n.flight_duration = pellet_t;
	n.expand_time = 0.0; n.expand_duration = expand_t;
	n.max_target_h = max_target_h;
	n.radius = net_radius;
	n.live_radius = 0.52;
	n.duration = net_duration;
	n.hold_timer = 0.0;
	n.max_hold = net_duration;
	n.age = 0.0;
	n.flutter_seed = UtilityFunctions::randf() * kTau;
	n.mode = NET_MODE_PELLET;
	n.near_count = 0;
	return true;
}

void FastCombat::_deploy_net_from_pellet(NetData &n) {
	const double k = net_eff_drag;
	const double expand_t = maxd(0.25, n.expand_duration);
	const double df = (1.0 - std::exp(-k * expand_t)) / k;
	const double g_over_k = NET_GRAVITY / k;
	const double base_vx = (n.target_x - n.x) / maxd(0.05, df);
	const double base_vz = (n.target_z - n.z) / maxd(0.05, df);
	const double base_vy = ((n.target_y - n.y) + g_over_k * expand_t) / maxd(0.05, df) - g_over_k;
	const Vector3 base_vel(static_cast<real_t>(base_vx), static_cast<real_t>(base_vy), static_cast<real_t>(base_vz));

	const double bundle_r = 0.52;
	const double exp_t = expand_t * 0.84;
	const double exp_drag = (1.0 - std::exp(-k * exp_t)) / k;
	const double expand_rate = (n.radius - bundle_r) * 1.02 / maxd(0.14, exp_drag);

	const Basis pop_basis = Basis::from_euler(Vector3(
		static_cast<real_t>(-0.14 + UtilityFunctions::randf_range(-0.05, 0.05)),
		static_cast<real_t>(n.pellet_yaw + UtilityFunctions::randf_range(-0.55, 0.55)),
		static_cast<real_t>(UtilityFunctions::randf_range(-0.10, 0.10))
	), EulerOrder::EULER_ORDER_YXZ);
	const double spin_sign = UtilityFunctions::randf() < 0.5 ? 1.0 : -1.0;
	const Vector3 omega = Vector3(
		static_cast<real_t>(UtilityFunctions::randf_range(-0.12, 0.12)),
		static_cast<real_t>(spin_sign),
		static_cast<real_t>(UtilityFunctions::randf_range(-0.12, 0.12))
	).normalized() * static_cast<real_t>(UtilityFunctions::randf_range(2.2, 3.3));
	const Vector3 origin(static_cast<real_t>(n.x), static_cast<real_t>(n.y), static_cast<real_t>(n.z));

	for (int j = 0; j < net_node_count; ++j) {
		const Vector2 rest = net_rest_xz[j];
		const double r_norm = mind(1.0, static_cast<double>(rest.length()));
		const Vector3 dir3 = pop_basis.xform(Vector3(rest.x, 0.0f, rest.y));
		Vector3 p = origin + dir3 * static_cast<real_t>(bundle_r);
		const double billow_y = lerpd(0.95, -0.35, r_norm * r_norm);
		p.y += static_cast<real_t>(lerpd(0.14, -0.04, r_norm));
		const Vector3 expand_v = dir3 * static_cast<real_t>(expand_rate);
		const Vector3 spin_v = omega.cross(dir3 * static_cast<real_t>(n.radius * 0.24));
		Vector3 v = base_vel + expand_v + spin_v + Vector3(0.0f, static_cast<real_t>(billow_y), 0.0f);
		v += Vector3(static_cast<real_t>(rand_signed(0.45)), static_cast<real_t>(rand_signed(0.55)), static_cast<real_t>(rand_signed(0.45)));
		n.pos[j] = p;
		n.prev_pos[j] = p;
		n.vel[j] = v;
		n.on_ground[j] = 0;
		n.hit_mode[j] = 0;
		n.hit_vx[j] = 0.0f;
		n.hit_vz[j] = 0.0f;
	}
	n.live_radius = bundle_r;
}

Vector2i FastCombat::_step_net_physics(NetData &n, double dt, FastEnemySystem *fenemies, const Array &wrecks) {
	if (dt <= 0.0001) return Vector2i(0, 0);

	// Release previous refs
	for (int i = 0; i < n.near_count; ++i) {
		n.near_refs[i].unref();
		n.near_ptrs[i] = nullptr;
	}
	n.near_count = 0;

	double near_efx[MAX_NET_NEAR];
	double near_efz[MAX_NET_NEAR];
	double near_top_y[MAX_NET_NEAR];
	double near_hl[MAX_NET_NEAR];
	double near_hw[MAX_NET_NEAR];
	double near_cr_sq[MAX_NET_NEAR];
	double near_ex[MAX_NET_NEAR];
	double near_ez[MAX_NET_NEAR];
	float near_vx[MAX_NET_NEAR];
	float near_vz[MAX_NET_NEAR];

	const double broad_r = n.radius + 7.5;
	const double broad_sq = broad_r * broad_r;

	auto gather_enemy = [&](FastEnemy *e) {
		if (!e || n.near_count >= MAX_NET_NEAR) return;
		const double dx = e->x - n.x;
		const double dz = e->z - n.z;
		if (dx * dx + dz * dz > broad_sq) return;
		const FastEnemySpec *spec = e->spec_ptr;
		const double gnd = FastTerrain::ground_height(e->x, e->z);
		const double veh_h = (e->life == FastEnemy::LIFE_WRECK && spec->kind_code == FastEnemySpec::KIND_BIKE) ? 0.75 : spec->height;
		const double hl = spec->half_length + NET_OBB_PAD;
		const double hw = spec->half_width + NET_OBB_PAD;
		const int idx = n.near_count++;
		n.near_refs[idx] = Ref<FastEnemy>(e);
		n.near_ptrs[idx] = e;
		near_ex[idx] = e->x;
		near_ez[idx] = e->z;
		near_vx[idx] = static_cast<float>(e->vx);
		near_vz[idx] = static_cast<float>(e->vz);
		near_efx[idx] = std::sin(e->heading);
		near_efz[idx] = std::cos(e->heading);
		near_top_y[idx] = gnd + veh_h + NET_ROOF_CLEARANCE;
		near_hl[idx] = hl;
		near_hw[idx] = hw;
		near_cr_sq[idx] = hl * hl + hw * hw;
	};

	if (fenemies) {
		for (int i = 0; i < fenemies->active_count; ++i) {
			gather_enemy(fenemies->active_ptrs[i]);
		}
	}
	const int wn = wrecks.size();
	for (int i = 0; i < wn; ++i) {
		gather_enemy(Object::cast_to<FastEnemy>(static_cast<Object *>(wrecks[i])));
	}

	const int steps = dt > 0.024 ? 2 : 1;
	const double sub_dt = dt / static_cast<double>(steps);
	const float sub_dt_f = static_cast<float>(sub_dt);
	const float inv_sub_dt_f = static_cast<float>(1.0 / sub_dt);
	const float ground_damp = static_cast<float>(std::exp(-12.0 * sub_dt));
	const float settled_damp = static_cast<float>(std::exp(-8.5 * sub_dt));
	const float settled_y_damp = static_cast<float>(std::exp(-0.85 * sub_dt));
	const bool airborne = n.mode == NET_MODE_EXPAND;
	const int near_count = n.near_count;
	const bool collide_vehicles = n.mode == NET_MODE_GROUND || n.expand_time >= n.expand_duration * 0.35;
	const int cord_count = static_cast<int>(net_cord_a.size());
	const int vis_cord_count = net_visible_cord_count;
	const int node_count = net_node_count;
	const float n_radius = static_cast<float>(n.radius);

	const int32_t *ca_ptr = net_cord_a.data();
	const int32_t *cb_ptr = net_cord_b.data();
	const float *crest_ptr = net_cord_rest.data();
	const float *inv_m_ptr = net_inv_mass.data();
	const uint8_t *perim_ptr = net_is_perim.data();
	const float *air_drag_ptr = net_air_drag.data();

	int total_veh_hits = 0;
	int total_ground_hits = 0;

	// Precompute air drag exp factors for the 2 distinct drag values (perim 0.45 vs interior 1.55)
	const float drag_perim = airborne ? static_cast<float>(std::exp(-0.45 * sub_dt)) : 1.0f;
	const float drag_inter = airborne ? static_cast<float>(std::exp(-1.55 * sub_dt)) : 1.0f;

	for (int s = 0; s < steps; ++s) {
		for (int j = 0; j < node_count; ++j) {
			Vector3 v = n.vel[j];
			v.y -= static_cast<float>(NET_GRAVITY) * sub_dt_f;
			if (airborne) {
				const float d = perim_ptr[j] ? drag_perim : drag_inter;
				(void)air_drag_ptr;
				v *= d;
				if (perim_ptr[j] == 0) {
					const double ph = n.age * 13.0 + static_cast<double>(j) * 1.15 + n.flutter_seed;
					v.x += static_cast<float>(std::sin(ph) * 3.2) * sub_dt_f;
					v.z += static_cast<float>(std::cos(ph * 0.87) * 3.2) * sub_dt_f;
					v.y += static_cast<float>(std::sin(ph * 1.31) * 2.4) * sub_dt_f;
				}
			} else {
				v.x *= settled_damp;
				v.z *= settled_damp;
				v.y *= settled_y_damp;
			}
			n.prev_pos[j] = n.pos[j];
			n.pos[j] += v * sub_dt_f;
			n.on_ground[j] = 0;
			n.hit_mode[j] = 0;
			n.hit_vx[j] = 0.0f;
			n.hit_vz[j] = 0.0f;
		}

		for (int iter = 0; iter < NET_SOLVER_ITERS; ++iter) {
			for (int c = 0; c < cord_count; ++c) {
				const int a = ca_ptr[c];
				const int b = cb_ptr[c];
				Vector3 pa = n.pos[a];
				Vector3 pb = n.pos[b];
				const float dx = pb.x - pa.x;
				const float dy = pb.y - pa.y;
				const float dz = pb.z - pa.z;
				const float d_sq = dx * dx + dy * dy + dz * dz;
				const float rest = crest_ptr[c] * n_radius;
				const float max_sq = rest * rest;
				if (d_sq > max_sq) {
					const float d = std::sqrt(d_sq);
					const float wa = inv_m_ptr[a];
					const float wb = inv_m_ptr[b];
					const float corr = (d - rest) / (d * (wa + wb));
					const float ca = corr * wa;
					const float cb = corr * wb;
					n.pos[a] = Vector3(pa.x + dx * ca, pa.y + dy * ca, pa.z + dz * ca);
					n.pos[b] = Vector3(pb.x - dx * cb, pb.y - dy * cb, pb.z - dz * cb);
				} else if (c < vis_cord_count) {
					const float min_d = rest * 0.18f;
					if (d_sq < min_d * min_d && d_sq > 0.000001f) {
						const float d = std::sqrt(d_sq);
						const float wa = inv_m_ptr[a];
						const float wb = inv_m_ptr[b];
						const float corr = (min_d - d) * 0.18f / (d * (wa + wb));
						const float ca = corr * wa;
						const float cb = corr * wb;
						n.pos[a] = Vector3(pa.x - dx * ca, pa.y - dy * ca, pa.z - dz * ca);
						n.pos[b] = Vector3(pb.x + dx * cb, pb.y + dy * cb, pb.z + dz * cb);
					}
				}
			}

			for (int j = 0; j < node_count; ++j) {
				double px = n.pos[j].x;
				double py = n.pos[j].y;
				double pz = n.pos[j].z;
				const double prev_y = n.prev_pos[j].y;
				const bool is_perim = perim_ptr[j] == 1;
				if (collide_vehicles && near_count > 0) {
					for (int ei = 0; ei < near_count; ++ei) {
						const double dx = px - near_ex[ei];
						const double dz = pz - near_ez[ei];
						if (dx * dx + dz * dz > near_cr_sq[ei]) continue;
						const double efx = near_efx[ei];
						const double efz = near_efz[ei];
						double local_f = dx * efx + dz * efz;
						double local_r = dx * efz - dz * efx;
						const double hl = near_hl[ei];
						const double hw = near_hw[ei];
						if (std::abs(local_f) >= hl || std::abs(local_r) >= hw) continue;
						const double top_y = near_top_y[ei];
						if (py >= top_y) continue;
						const double pen_top = top_y - py;
						const double pen_f = hl - std::abs(local_f);
						const double pen_r = hw - std::abs(local_r);
						if (!is_perim || prev_y >= top_y - 0.85 || pen_top <= mind(pen_f, pen_r) * 1.65) {
							py = top_y;
							n.hit_mode[j] = 2;
							n.hit_vx[j] = near_vx[ei];
							n.hit_vz[j] = near_vz[ei];
						} else {
							if (pen_f < pen_r) {
								local_f = local_f >= 0.0 ? hl : -hl;
							} else {
								local_r = local_r >= 0.0 ? hw : -hw;
							}
							px = near_ex[ei] + local_f * efx + local_r * efz;
							pz = near_ez[ei] + local_f * efz - local_r * efx;
							if (n.hit_mode[j] == 0) {
								n.hit_mode[j] = 1;
								n.hit_vx[j] = near_vx[ei];
								n.hit_vz[j] = near_vz[ei];
							}
						}
					}
				}
				const double gnd_y = FastTerrain::ground_height(px, pz) + (is_perim ? 0.16 : 0.10);
				if (py < gnd_y) {
					py = gnd_y;
					n.on_ground[j] = 1;
				}
				n.pos[j] = Vector3(static_cast<real_t>(px), static_cast<real_t>(py), static_cast<real_t>(pz));
			}
		}

		total_veh_hits = 0;
		total_ground_hits = 0;
		const float max_spd_sq = static_cast<float>(NET_MAX_NODE_SPEED * NET_MAX_NODE_SPEED);
		for (int j = 0; j < node_count; ++j) {
			Vector3 v = (n.pos[j] - n.prev_pos[j]) * inv_sub_dt_f;
			const float spd_sq = v.length_squared();
			if (spd_sq > max_spd_sq) {
				v *= static_cast<float>(NET_MAX_NODE_SPEED) / std::sqrt(spd_sq);
			}
			const uint8_t hm = n.hit_mode[j];
			if (hm == 2) {
				total_veh_hits++;
				v.x = lerpf(v.x, n.hit_vx[j], 0.85f);
				v.z = lerpf(v.z, n.hit_vz[j], 0.85f);
				v.y = minf(v.y, 0.0f);
			} else if (hm == 1) {
				total_veh_hits++;
				v.x = lerpf(v.x, n.hit_vx[j], 0.45f);
				v.z = lerpf(v.z, n.hit_vz[j], 0.45f);
			}
			if (n.on_ground[j] == 1) {
				total_ground_hits++;
				v.x *= ground_damp;
				v.z *= ground_damp;
				v.y = maxf(0.0f, v.y) * 0.05f;
			}
			n.vel[j] = v;
		}
	}

	double sx = 0.0, sy = 0.0, sz = 0.0;
	for (int j = 0; j < node_count; ++j) {
		sx += n.pos[j].x;
		sy += n.pos[j].y;
		sz += n.pos[j].z;
	}
	const double inv_n = 1.0 / static_cast<double>(node_count);
	n.x = sx * inv_n;
	n.y = sy * inv_n;
	n.z = sz * inv_n;

	double max_r_sq = 0.0;
	for (int32_t pi : net_perim_idx) {
		const double rdx = static_cast<double>(n.pos[pi].x) - n.x;
		const double rdz = static_cast<double>(n.pos[pi].z) - n.z;
		const double d_sq = rdx * rdx + rdz * rdz;
		if (d_sq > max_r_sq) max_r_sq = d_sq;
	}
	n.live_radius = std::sqrt(max_r_sq);
	return Vector2i(total_veh_hits, total_ground_hits);
}

double FastCombat::update_nets(double dt, double cycle_scale,
		double car_x, double car_z, double car_heading,
		double net_interval, double net_radius, double net_duration,
		const Array &active_enemies, const Array &wrecks, Object *fast_enemies_obj,
		const Callable &on_net_launch, const Callable &on_net_land, const Callable &on_net_pop) {
	FastEnemySystem *fenemies = Object::cast_to<FastEnemySystem>(fast_enemies_obj);
	if (fenemies) {
		fenemies->sync_active_cache(active_enemies);
	}

	if (net_interval > 0.0 && net_radius > 0.0) {
		net_cooldown = maxd(0.0, net_cooldown - dt * cycle_scale);
		if (net_cooldown <= 0.0) {
			if (_try_launch_net(car_x, car_z, car_heading, net_radius, net_duration, fenemies)) {
				net_cooldown = net_interval;
				if (on_net_launch.is_valid()) {
					on_net_launch.call(nets.back().start_x, nets.back().start_z);
				}
			}
		}
	} else {
		net_cooldown = 0.0;
	}

	for (int i = static_cast<int>(nets.size()) - 1; i >= 0; --i) {
		NetData &n = nets[i];
		n.age += dt;
		if (n.mode == NET_MODE_PELLET) {
			n.flight_time += dt;
			const double step_t = mind(n.flight_time, n.flight_duration);
			const double vx = n.pellet_vx;
			const double vz = n.pellet_vz;
			const double vy = n.pellet_vy - NET_PELLET_GRAVITY * step_t;
			n.x = n.start_x + vx * step_t;
			n.y = n.start_y + n.pellet_vy * step_t - 0.5 * NET_PELLET_GRAVITY * step_t * step_t;
			n.z = n.start_z + vz * step_t;
			const double hspd = std::sqrt(vx * vx + vz * vz);
			n.pellet_yaw = std::atan2(vx, vz);
			n.pellet_pitch = -std::atan2(vy, maxd(0.1, hspd)) + n.age * 4.5;
			n.pellet_roll = n.age * 11.0 + n.flutter_seed;
			if (n.flight_time >= n.flight_duration) {
				const double rem_dt = n.flight_time - n.flight_duration;
				n.x = n.pop_x; n.y = n.pop_y; n.z = n.pop_z;
				n.pellet_vy = vy;
				n.mode = NET_MODE_EXPAND;
				n.expand_time = 0.0;
				_deploy_net_from_pellet(n);
				if (on_net_pop.is_valid()) {
					on_net_pop.call(n.x, n.y, n.z);
				}
				if (rem_dt > 0.0001) {
					n.expand_time += rem_dt;
					(void)_step_net_physics(n, rem_dt, fenemies, wrecks);
				}
			}
			continue;
		}

		const Vector2i touch = _step_net_physics(n, dt, fenemies, wrecks);
		const int veh_hits = touch.x;
		const int ground_hits = touch.y;

		if (n.mode == NET_MODE_EXPAND) {
			n.expand_time += dt;
			if ((n.expand_time >= n.expand_duration * 0.62 && n.live_radius >= n.radius * 0.78 && (veh_hits >= 2 || ground_hits >= 8))
					|| (n.expand_time >= n.expand_duration * 0.85 && (veh_hits >= 1 || ground_hits >= 6))
					|| n.expand_time >= n.expand_duration + 0.30) {
				n.mode = NET_MODE_GROUND;
				n.hold_timer = n.duration;
				n.max_hold = n.duration;
				const int caught = _snare_enemies_under_net(n, fenemies, true);
				if (on_net_land.is_valid()) {
					on_net_land.call(n.x, n.z, maxd(1.5, n.live_radius), caught);
				}
			}
		} else {
			n.hold_timer -= dt;
			if (n.hold_timer > 0.0) {
				_snare_enemies_under_net(n, fenemies, false);
			} else {
				const int last = static_cast<int>(nets.size()) - 1;
				if (i != last) {
					nets[i] = std::move(nets[last]);
				}
				nets.pop_back();
			}
		}
	}
	return net_aim_angle;
}

// ---------------------------------------------------------------------------
// Pickups
// ---------------------------------------------------------------------------
void FastCombat::drop_pickup(bool is_repair, double x, double z, int pieces, double value_each) {
	for (int i = 0; i < pieces; ++i) {
		if (pickup_count >= MAX_PICKUPS) {
			for (int k = 0; k < pickup_count; ++k) {
				if (pickups[k].is_repair == is_repair) {
					pickups[k].value += value_each;
					break;
				}
			}
			continue;
		}
		const double angle = UtilityFunctions::randf() * kTau;
		const double spd = UtilityFunctions::randf_range(2.0, 9.0);
		PickupData &p = pickups[pickup_count++];
		p.is_repair = is_repair;
		p.x = x;
		p.z = z;
		p.vx = std::sin(angle) * spd;
		p.vz = std::cos(angle) * spd;
		p.value = value_each;
		p.phase = UtilityFunctions::randf() * kTau;
		p.state = PICKUP_LOOSE;
		p.spawned = false;
	}
}

void FastCombat::place_pickup(bool is_repair, double x, double z, double value, bool spawned) {
	if (pickup_count >= MAX_PICKUPS) return;
	PickupData &p = pickups[pickup_count++];
	p.is_repair = is_repair;
	p.x = x;
	p.z = z;
	p.vx = 0.0;
	p.vz = 0.0;
	p.value = value;
	p.phase = UtilityFunctions::randf() * kTau;
	p.state = PICKUP_LOOSE;
	p.spawned = spawned;
	if (spawned) spawned_revision++;
}

void FastCombat::place_pickup_cluster(bool is_repair, double x, double z, int pieces, double value_each) {
	if (pieces <= 1) {
		place_pickup(is_repair, x, z, value_each, true);
		return;
	}
	const double base_angle = UtilityFunctions::randf() * kTau;
	const double ring_r = 2.45;
	for (int i = 0; i < pieces; ++i) {
		const double angle = base_angle + (static_cast<double>(i) / static_cast<double>(pieces)) * kTau + UtilityFunctions::randf_range(-0.2, 0.2);
		const double dist = ring_r * UtilityFunctions::randf_range(0.8, 1.15);
		place_pickup(is_repair, x + std::sin(angle) * dist, z + std::cos(angle) * dist, value_each, true);
	}
}

void FastCombat::update_pickups(double dt, double car_x, double car_z, double car_speed,
		double magnet_radius, const Callable &on_collect) {
	if (pickup_count == 0) return;
	const double friction = std::exp(-SCATTER_FRICTION * dt);
	const double steer_to_car = mind(1.0, 6.0 * dt);
	const double top = MAGNET_TOP_SPEED + car_speed;
	const String scrap_str("scrap");
	const String repair_str("repair");

	for (int i = pickup_count - 1; i >= 0; --i) {
		PickupData &item = pickups[i];
		const double dx = car_x - item.x;
		const double dz = car_z - item.z;
		double dist = std::sqrt(dx * dx + dz * dz);
		if (dist < 0.001) dist = 0.001;
		if (dist < COLLECT_RADIUS) {
			const bool is_rep = item.is_repair;
			const double val = item.value;
			remove_pickup_at(i);
			if (on_collect.is_valid()) {
				on_collect.call(is_rep ? repair_str : scrap_str, val);
			}
			continue;
		}
		if (dist < magnet_radius) {
			item.state = PICKUP_HOMING;
		}
		if (item.state == PICKUP_HOMING) {
			if (item.spawned) ++spawned_revision;
			const double inv_d = 1.0 / dist;
			const double ndx = dx * inv_d;
			const double ndz = dz * inv_d;
			item.vx += ndx * MAGNET_ACCEL * dt;
			item.vz += ndz * MAGNET_ACCEL * dt;
			const double spd = std::sqrt(item.vx * item.vx + item.vz * item.vz);
			const double along = (item.vx * dx + item.vz * dz) * inv_d;
			const double target_spd = maxd(along, spd);
			item.vx += (ndx * target_spd - item.vx) * steer_to_car;
			item.vz += (ndz * target_spd - item.vz) * steer_to_car;
			if (spd > top) {
				const double s = top / spd;
				item.vx *= s;
				item.vz *= s;
			}
		} else {
			item.vx *= friction;
			item.vz *= friction;
		}
		item.x += item.vx * dt;
		item.z += item.vz * dt;
	}
}

void FastCombat::remove_pickup_at(int index) {
	// Swapping a placed cache into a loose piece's slot can reorder HUD arrows.
	if (pickups[index].spawned || pickups[pickup_count - 1].spawned) ++spawned_revision;
	pickups[index] = pickups[--pickup_count];
}

void FastCombat::take_pickup_at(int index) {
	if (index >= 0 && index < pickup_count) remove_pickup_at(index);
}

int FastCombat::abandon_far_pickups(double car_x, double car_z, double abandon_dist, double oos_dist, int budget) {
	const int before = pickup_count;
	// Retire genuinely distant pieces before spending the soft budget.
	// World caches stay until the hard distance even under drop pressure.
	for (int i = before - 1; i >= 0; --i) {
		const double away = maxd(std::abs(pickups[i].x - car_x), std::abs(pickups[i].z - car_z));
		if (away >= abandon_dist) remove_pickup_at(i);
	}
	for (int i = pickup_count - 1; i >= 0 && pickup_count > budget; --i) {
		const auto &p = pickups[i];
		if (!p.spawned && maxd(std::abs(p.x - car_x), std::abs(p.z - car_z)) >= oos_dist) remove_pickup_at(i);
	}
	return before - pickup_count;
}

PackedFloat32Array FastCombat::get_live_pickups_near(double x, double z, double radius) const {
	PackedFloat32Array result;
	const double rr = double(radius) * radius;
	if (result.resize(pickup_count * 3) != OK) return {};
	float *out = result.ptrw();
	int n = 0;
	for (int i = 0; i < pickup_count; ++i) {
		const double dx = pickups[i].x - x, dz = pickups[i].z - z;
		if (dx * dx + dz * dz > rr) continue;
		out[n++] = pickups[i].x;
		out[n++] = pickups[i].z;
		out[n++] = i;
	}
	result.resize(n);
	return result;
}

void FastCombat::pack_bolt_segments(const PackedVector3Array &seg_starts, const PackedVector3Array &seg_ends,
		const PackedFloat32Array &radii, const PackedColorArray &colors, const RID &sheath_mm, const RID &core_mm) {
	bolt_sheath.begin_for(sheath_mm, true);
	bolt_core.begin_for(core_mm, true);
	const int n = std::min({seg_starts.size(), seg_ends.size(), radii.size()});
	const bool pairs = colors.size() >= 2 * n;
	for (int i = 0; i < n; ++i) {
		const Vector3 delta = seg_ends[i] - seg_starts[i];
		const double length = delta.length();
		if (length < 0.01) continue;
		const Vector3 mid = (seg_starts[i] + seg_ends[i]) * 0.5f;
		const double dx = delta.x, dz = delta.z;
		const double yaw = std::atan2(dx, dz);
		const double pitch = -std::atan2(delta.y, std::sqrt(dx * dx + dz * dz));
		const Basis basis = Basis::from_euler(Vector3(-pitch, -yaw, 0), EulerOrder::EULER_ORDER_YXZ);
		auto push = [&](FastMultiMesh &batch, float r, const Color &tint) {
			const Transform3D xf(basis.scaled_local(Vector3(r, r, length)), Vector3(mid.x, mid.y, -mid.z));
			batch.push_transform_color(xf, tint.r, tint.g, tint.b, tint.a);
		};
		push(bolt_sheath, radii[i], i < colors.size() ? colors[pairs ? 2 * i : i] : Color(0.08, 0.58, 1));
		push(bolt_core, radii[i] * 0.48, pairs ? colors[2 * i + 1] : Color(0.96, 0.99, 1));
	}
	bolt_sheath.commit();
	bolt_core.commit();
}

int FastCombat::find_nearest_unstruck(Object *enemies_fast_obj, double x, double z, double max_dist,
		const PackedInt32Array &struck_indices) const {
	auto *system = Object::cast_to<FastEnemySystem>(enemies_fast_obj);
	if (!system) return -1;
	system->refresh_active();
	int best = -1;
	double best_sq = std::numeric_limits<double>::infinity();
	for (int i = 0; i < system->active_count; ++i) {
		const auto *e = system->active_ptrs[i];
		const double dx = e->x - x, dz = e->z - z, reach = max_dist + e->spec_ptr->radius;
		const double d = dx * dx + dz * dz;
		if (d >= best_sq || d > reach * reach || struck_indices.has(i)) continue;
		best = i;
		best_sq = d;
	}
	return best;
}

PackedInt32Array FastCombat::select_rocket_targets(Object *enemies_fast_obj, double car_x, double car_z,
		double max_range, int count, const PackedFloat64Array &extra_targets) const {
	PackedInt32Array out;
	if (count <= 0 || count > 1024 || extra_targets.size() % 3) return out;
	auto *system = Object::cast_to<FastEnemySystem>(enemies_fast_obj);
	if (system) system->refresh_active();
	struct Target { double score; int index; };
	std::vector<Target> top;
	const int n = system ? system->active_count : 0;
	top.reserve(std::min(count, n + int(extra_targets.size() / 3)));
	auto consider = [&](double x, double z, double reach, double score, int index) {
		if (score <= -1.0 || (int(top.size()) == count && score <= top.back().score)) return;
		const double dx = x - car_x, dz = z - car_z;
		if (dx * dx + dz * dz > reach * reach) return;
		// Insert after ties, including enemy/train ties. Keep at most count entries.
		if (int(top.size()) == count) top.pop_back();
		auto pos = std::upper_bound(top.begin(), top.end(), score,
				[](double s, const Target &t) { return s > t.score; });
		top.insert(pos, {score, index});
	};
	for (int i = 0; i < n; ++i) {
		const auto *e = system->active_ptrs[i];
		consider(e->x, e->z, max_range + e->spec_ptr->radius, e->hp, i);
	}
	for (int i = 0; i < extra_targets.size(); i += 3) {
		consider(extra_targets[i], extra_targets[i + 1], max_range + 1.55, extra_targets[i + 2], -1 - i / 3); // TrainSystem.HALF_WIDTH
	}
	if (top.empty()) return out;
	if (out.resize(count) != OK) return {};
	int32_t *dst = out.ptrw();
	for (int i = 0; i < count; ++i) dst[i] = top[i % top.size()].index;
	return out;
}

PackedInt32Array FastCombat::query_flame_cone(Object *enemies_fast_obj, double origin_x, double origin_z,
		double aim, double cone_len, double arc) const {
	PackedInt32Array result;
	auto *system = Object::cast_to<FastEnemySystem>(enemies_fast_obj);
	if (!system) return result;
	system->refresh_active();
	for (int i = 0; i < system->active_count; ++i) {
		const auto *e = system->active_ptrs[i];
		const double dx = e->x - origin_x, dz = e->z - origin_z, r = e->spec_ptr->radius;
		const double reach = cone_len + r, d2 = dx * dx + dz * dz;
		if (d2 > reach * reach) continue;
		const double dist = std::sqrt(d2);
		if (dist < 2.2 || std::abs(wrap_angle(std::atan2(dx, dz) - aim)) <= arc + std::atan2(r, maxd(1, dist))) {
			result.push_back(i);
		}
	}
	return result;
}

PackedFloat64Array FastCombat::get_spawned_pickups_packed() const {
	// Triples of (is_repair ? 1.0 : 0.0, x, z) for spawned pickups only.
	int cnt = 0;
	for (int i = 0; i < pickup_count; ++i) {
		if (pickups[i].spawned) cnt++;
	}
	PackedFloat64Array out;
	if (cnt == 0) return out;
	out.resize(cnt * 3);
	double *dst = out.ptrw();
	int k = 0;
	for (int i = 0; i < pickup_count; ++i) {
		if (pickups[i].spawned) {
			dst[k++] = pickups[i].is_repair ? 1.0 : 0.0;
			dst[k++] = pickups[i].x;
			dst[k++] = pickups[i].z;
		}
	}
	return out;
}

// ---------------------------------------------------------------------------
// Unified MultiMesh Rendering
// ---------------------------------------------------------------------------
void FastCombat::_push_net_cord_seg(const Vector3 &p0, const Vector3 &p1, float thick, float cr, float cg, float cb) {
	const float dx = p1.x - p0.x;
	const float dy = p1.y - p0.y;
	const float dz = p1.z - p0.z;
	const float len_sq = dx * dx + dy * dy + dz * dz;
	if (len_sq < 0.0001f) return;
	const float len = std::sqrt(len_sq);
	const float mx = (p0.x + p1.x) * 0.5f;
	const float my = (p0.y + p1.y) * 0.5f;
	const float mz = (p0.z + p1.z) * 0.5f;
	const float horiz = std::sqrt(dx * dx + dz * dz);
	const float yaw = std::atan2(dx, dz);
	const float pitch = -std::atan2(dy, horiz);
	net_cord_batch.push_ypr_color(mx, my, mz, yaw, pitch, 0.0f, thick, thick, len, cr, cg, cb, 1.0f);
}

void FastCombat::_push_draped_net_cord(const Vector3 &p0, const Vector3 &p1, float thick, float cr, float cg, float cb,
		int veh_count, const double *nex, const double *nez, const double *nefx, const double *nefz,
		const double *nhl, const double *nhw, const double *ntop, const double *ncr) {
	const double min_x = mind(p0.x, p1.x);
	const double max_x = maxd(p0.x, p1.x);
	const double min_z = mind(p0.z, p1.z);
	const double max_z = maxd(p0.z, p1.z);

	double hit_t0[16];
	double hit_t1[16];
	double hit_y[16];
	int hits = 0;

	for (int vi = 0; vi < veh_count; ++vi) {
		const double top_y = ntop[vi];
		if (p0.y >= top_y && p1.y >= top_y) continue;
		const double ex = nex[vi];
		const double ez = nez[vi];
		const double c_r = ncr[vi];
		if (ex + c_r < min_x || ex - c_r > max_x || ez + c_r < min_z || ez - c_r > max_z) continue;

		const double efx = nefx[vi];
		const double efz = nefz[vi];
		const double dx0 = p0.x - ex;
		const double dz0 = p0.z - ez;
		const double f0 = dx0 * efx + dz0 * efz;
		const double r0 = dx0 * efz - dz0 * efx;
		const double dx1 = p1.x - ex;
		const double dz1 = p1.z - ez;
		const double f1 = dx1 * efx + dz1 * efz;
		const double r1 = dx1 * efz - dz1 * efx;
		const double hl = nhl[vi];
		const double hw = nhw[vi];

		double t0 = 0.0;
		double t1 = 1.0;
		const double df = f1 - f0;
		if (std::abs(df) < 0.0001) {
			if (std::abs(f0) >= hl) continue;
		} else {
			const double inv_df = 1.0 / df;
			double ta = (-hl - f0) * inv_df;
			double tb = (hl - f0) * inv_df;
			if (ta > tb) std::swap(ta, tb);
			t0 = maxd(t0, ta);
			t1 = mind(t1, tb);
			if (t0 >= t1) continue;
		}

		const double dr = r1 - r0;
		if (std::abs(dr) < 0.0001) {
			if (std::abs(r0) >= hw) continue;
		} else {
			const double inv_dr = 1.0 / dr;
			double ta = (-hw - r0) * inv_dr;
			double tb = (hw - r0) * inv_dr;
			if (ta > tb) std::swap(ta, tb);
			t0 = maxd(t0, ta);
			t1 = mind(t1, tb);
			if (t0 >= t1) continue;
		}

		const double y_enter = lerpd(p0.y, p1.y, t0);
		const double y_exit = lerpd(p0.y, p1.y, t1);
		if (y_enter >= top_y && y_exit >= top_y) continue;

		if (hits < 16) {
			hit_t0[hits] = t0;
			hit_t1[hits] = t1;
			hit_y[hits] = top_y;
			hits++;
		}
	}

	if (hits == 0) {
		_push_net_cord_seg(p0, p1, thick, cr, cg, cb);
		return;
	}

	if (hits == 1) {
		const double t0 = hit_t0[0];
		const double t1 = hit_t1[0];
		const float ty = static_cast<float>(hit_y[0]);
		Vector3 prev = p0;
		if (t0 <= 0.02) {
			prev.y = maxf(prev.y, ty);
		} else {
			Vector3 q0 = p0.lerp(p1, static_cast<real_t>(t0));
			q0.y = maxf(q0.y, ty);
			_push_net_cord_seg(prev, q0, thick, cr, cg, cb);
			prev = q0;
		}
		if (t1 >= 0.98) {
			Vector3 q_end = p1;
			q_end.y = maxf(q_end.y, ty);
			_push_net_cord_seg(prev, q_end, thick, cr, cg, cb);
		} else {
			Vector3 q1 = p0.lerp(p1, static_cast<real_t>(t1));
			q1.y = maxf(q1.y, ty);
			if (t1 - t0 > 0.04) {
				_push_net_cord_seg(prev, q1, thick, cr, cg, cb);
				prev = q1;
			}
			_push_net_cord_seg(prev, p1, thick, cr, cg, cb);
		}
		return;
	}

	double breaks[36];
	int bcount = 0;
	breaks[bcount++] = 0.0;
	breaks[bcount++] = 1.0;
	for (int h = 0; h < hits; ++h) {
		if (hit_t0[h] > 0.02 && hit_t0[h] < 0.98) breaks[bcount++] = hit_t0[h];
		if (hit_t1[h] > 0.02 && hit_t1[h] < 0.98) breaks[bcount++] = hit_t1[h];
	}
	std::sort(breaks, breaks + bcount);

	double prev_t = breaks[0];
	Vector3 prev_pt = p0;
	for (int h = 0; h < hits; ++h) {
		if (prev_t >= hit_t0[h] - 0.025 && prev_t <= hit_t1[h] + 0.025) {
			prev_pt.y = maxf(prev_pt.y, static_cast<float>(hit_y[h]));
		}
	}
	for (int bi = 1; bi < bcount; ++bi) {
		const double t = breaks[bi];
		if (t - prev_t < 0.02 && bi < bcount - 1) continue;
		Vector3 pt = p0.lerp(p1, static_cast<real_t>(t));
		for (int h = 0; h < hits; ++h) {
			if (t >= hit_t0[h] - 0.025 && t <= hit_t1[h] + 0.025) {
				pt.y = maxf(pt.y, static_cast<float>(hit_y[h]));
			}
		}
		_push_net_cord_seg(prev_pt, pt, thick, cr, cg, cb);
		prev_t = t;
		prev_pt = pt;
	}
}

int FastCombat::render_all(double time_s) {
	int mask = 0;

	// 1. Bullets
	bullet_batch.begin();
	for (int i = 0; i < bullet_count; ++i) {
		const BulletData &b = bullets[i];
		bullet_batch.push_ypr(static_cast<float>(b.x), static_cast<float>(b.y), static_cast<float>(b.z),
			static_cast<float>(std::atan2(b.vx, b.vz)), 0.0f, 0.0f, 1.0f, 1.0f, 1.0f);
	}
	if (bullet_batch.commit() > 0) mask |= (1 << 0);

	// 2. Mines
	mine_batch.begin();
	mine_beacon_batch.begin();
	mine_halo_batch.begin();
	for (int i = 0; i < mine_count; ++i) {
		const MineData &m = mines[i];
		mine_batch.push_ypr(static_cast<float>(m.x), static_cast<float>(m.y), static_cast<float>(m.z),
			static_cast<float>(m.yaw), 0.0f, 0.0f, 1.0f, 1.0f, 1.0f);
		const double urgency = 1.0 - clampd(m.fuse / maxd(0.01, m.max_fuse), 0.0, 1.0);
		const double rate = lerpd(4.0, 22.0, urgency * urgency);
		const float blink = static_cast<float>(0.5 + 0.5 * std::sin(time_s * rate * kPi));
		const float sc = 0.95f + 0.65f * blink;
		mine_beacon_batch.push_ypr_color(static_cast<float>(m.x), static_cast<float>(m.y), static_cast<float>(m.z),
			static_cast<float>(m.yaw), 0.0f, 0.0f, sc, sc, sc,
			lerpf(0.65f, 1.0f, blink), lerpf(0.10f, 0.58f, blink), lerpf(0.06f, 0.22f, blink), 1.0f);
		const float halo_diam = static_cast<float>(maxd(2.6, m.trigger * 1.45));
		const float halo_intensity = m.mode == MODE_GROUND ? 0.92f : 0.45f;
		const float halo_y = static_cast<float>(FastTerrain::ground_height(m.x, m.z) + 0.34);
		mine_halo_batch.push_ypr_color(static_cast<float>(m.x), halo_y, static_cast<float>(m.z),
			0.0f, 0.0f, 0.0f, halo_diam, 1.0f, halo_diam,
			static_cast<float>(fposmod_d(m.yaw / kTau, 1.0)), halo_intensity, 0.0f, 1.0f);
	}
	if (mine_batch.commit() > 0) mask |= (1 << 1);
	if (mine_beacon_batch.commit() > 0) mask |= (1 << 2);
	if (mine_halo_batch.commit() > 0) mask |= (1 << 3);

	// 3. Grenades
	grenade_batch.begin();
	grenade_spark_batch.begin();
	for (int i = 0; i < grenade_count; ++i) {
		const GrenadeData &g = grenades[i];
		const float gs = static_cast<float>(g.scale);
		grenade_batch.push_ypr(static_cast<float>(g.x), static_cast<float>(g.y), static_cast<float>(g.z),
			static_cast<float>(g.yaw), static_cast<float>(g.pitch), static_cast<float>(g.roll), gs, gs, gs);
		const double urgency = 1.0 - clampd(g.fuse / maxd(0.01, g.max_fuse), 0.0, 1.0);
		const float flash = static_cast<float>(0.5 + 0.5 * std::sin(time_s * lerpd(10.0, 34.0, urgency) * kPi));
		const float sc = (0.9f + 0.95f * flash) * gs;
		const float br = 1.0f;
		const float bg = g.is_submunition ? 0.28f : 0.45f;
		const float bb = g.is_submunition ? 0.08f : 0.12f;
		grenade_spark_batch.push_ypr_color(static_cast<float>(g.x), static_cast<float>(g.y), static_cast<float>(g.z),
			static_cast<float>(g.yaw), static_cast<float>(g.pitch), static_cast<float>(g.roll), sc, sc, sc,
			lerpf(br, 1.0f, flash), lerpf(bg, 0.98f, flash), lerpf(bb, 0.78f, flash), 1.0f);
	}
	if (grenade_batch.commit() > 0) mask |= (1 << 4);
	if (grenade_spark_batch.commit() > 0) mask |= (1 << 5);

	// 4. Capture Nets
	net_pellet_batch.begin();
	net_cord_batch.begin();
	net_weight_batch.begin();
	net_knot_batch.begin();

	double nex[MAX_NET_NEAR], nez[MAX_NET_NEAR], nefx[MAX_NET_NEAR], nefz[MAX_NET_NEAR];
	double nhl[MAX_NET_NEAR], nhw[MAX_NET_NEAR], ntop[MAX_NET_NEAR], ncr[MAX_NET_NEAR];

	const int vis_cords = net_visible_cord_count;
	const int32_t *ca_ptr = net_cord_a.data();
	const int32_t *cb_ptr = net_cord_b.data();
	const uint8_t *ck_ptr = net_cord_kind.data();

	for (const NetData &n : nets) {
		if (n.mode == NET_MODE_PELLET) {
			net_pellet_batch.push_ypr(static_cast<float>(n.x), static_cast<float>(n.y), static_cast<float>(n.z),
				static_cast<float>(n.pellet_yaw), static_cast<float>(n.pellet_pitch), static_cast<float>(n.pellet_roll),
				1.40f, 1.40f, 1.40f);
			continue;
		}
		double scale_f = 1.0;
		if (n.mode == NET_MODE_GROUND && n.hold_timer < NET_FADE_SECONDS) {
			const double fade = clampd(n.hold_timer / NET_FADE_SECONDS, 0.0, 1.0);
			scale_f = fade * fade * (3.0 - 2.0 * fade);
		}
		if (scale_f <= 0.01) continue;

		double unfurl_scale = 1.0;
		if (n.mode == NET_MODE_EXPAND && n.expand_time < 0.16) {
			unfurl_scale = lerpd(0.45, 1.0, smoothstep_d(0.0, 0.16, n.expand_time));
		}
		const float cord_scale = static_cast<float>(scale_f * unfurl_scale);

		const bool drape_active = n.mode == NET_MODE_GROUND || n.expand_time >= n.expand_duration * 0.35;
		int veh_count = 0;
		double max_top_y = -std::numeric_limits<double>::infinity();
		if (drape_active) {
			for (int ei = 0; ei < n.near_count; ++ei) {
				FastEnemy *e = n.near_ptrs[ei];
				if (!e || e->life == FastEnemy::LIFE_GONE) continue;
				const FastEnemySpec *spec = e->spec_ptr;
				const double gnd = FastTerrain::ground_height(e->x, e->z);
				const double veh_h = (e->life == FastEnemy::LIFE_WRECK && spec->kind_code == FastEnemySpec::KIND_BIKE) ? 0.75 : spec->height;
				const double top_y = gnd + veh_h + NET_ROOF_CLEARANCE;
				const double hl = spec->half_length + NET_OBB_PAD;
				const double hw = spec->half_width + NET_OBB_PAD;
				nex[veh_count] = e->x;
				nez[veh_count] = e->z;
				nefx[veh_count] = std::sin(e->heading);
				nefz[veh_count] = std::cos(e->heading);
				nhl[veh_count] = hl;
				nhw[veh_count] = hw;
				ntop[veh_count] = top_y;
				ncr[veh_count] = std::sqrt(hl * hl + hw * hw);
				if (top_y > max_top_y) max_top_y = top_y;
				veh_count++;
			}
		}

		for (int c = 0; c < vis_cords; ++c) {
			const Vector3 &p0 = n.pos[ca_ptr[c]];
			const Vector3 &p1 = n.pos[cb_ptr[c]];
			const uint8_t kind = ck_ptr[c];
			const float thick = (kind == 0 ? 0.24f : (kind == 1 ? 0.165f : 0.15f)) * cord_scale;
			const float cr = kind == 0 ? ROPE_DARK_R : (kind == 1 ? ROPE_R : ROPE_LIGHT_R);
			const float cg = kind == 0 ? ROPE_DARK_G : (kind == 1 ? ROPE_G : ROPE_LIGHT_G);
			const float cb = kind == 0 ? ROPE_DARK_B : (kind == 1 ? ROPE_B : ROPE_LIGHT_B);
			if (veh_count == 0 || (p0.y >= max_top_y && p1.y >= max_top_y)) {
				_push_net_cord_seg(p0, p1, thick, cr, cg, cb);
			} else {
				_push_draped_net_cord(p0, p1, thick, cr, cg, cb, veh_count, nex, nez, nefx, nefz, nhl, nhw, ntop, ncr);
			}
		}

		for (int32_t j : net_interior_idx) {
			const Vector3 &p = n.pos[j];
			const float k_sc = (j == net_center_idx ? 1.15f : 0.85f) * cord_scale;
			net_knot_batch.push_ypr(p.x, p.y, p.z, 0.0f, 0.0f, 0.0f, k_sc, k_sc, k_sc);
		}

		const float w_sc = static_cast<float>(1.25 * lerpd(0.75, 1.0, unfurl_scale) * scale_f);
		const int wcnt = static_cast<int>(net_weight_idx.size());
		for (int wi = 0; wi < wcnt; ++wi) {
			const Vector3 &p_out = n.pos[net_weight_idx[wi]];
			const Vector3 &p_in = n.pos[net_weight_inner_idx[wi]];
			const float sx = p_out.x - p_in.x;
			const float sy = p_out.y - p_in.y;
			const float sz = p_out.z - p_in.z;
			const float wyaw = std::atan2(sx, sz);
			const float wh = std::sqrt(sx * sx + sz * sz);
			const float wpitch = -std::atan2(sy, maxf(0.01f, wh)) * 0.45f;
			net_weight_batch.push_ypr(p_out.x, p_out.y, p_out.z, wyaw, wpitch, 0.0f, w_sc, w_sc, w_sc);
		}
	}
	if (net_pellet_batch.commit() > 0) mask |= (1 << 6);
	if (net_cord_batch.commit() > 0) mask |= (1 << 7);
	if (net_weight_batch.commit() > 0) mask |= (1 << 8);
	if (net_knot_batch.commit() > 0) mask |= (1 << 9);

	// 5. Pickups (scrap + repair with halos and beacons)
	scrap_batch.begin();
	scrap_halo_batch.begin();
	scrap_beacon_batch.begin();
	repair_batch.begin();
	repair_halo_batch.begin();
	repair_beacon_batch.begin();

	const bool cull = view.active;
	const double vcx = view.cx;
	const double vcz = view.cz;
	const double vux = view.ux;
	const double vuz = view.uz;
	const double reach_u = view.half_u + PICKUP_VIEW_PAD;
	const double reach_v = view.half_v + PICKUP_VIEW_PAD;

	for (int i = 0; i < pickup_count; ++i) {
		const PickupData &item = pickups[i];
		if (cull) {
			const double dx = item.x - vcx;
			const double dz = item.z - vcz;
			if (std::abs(dx * vux + dz * vuz) > reach_u || std::abs(dx * vuz - dz * vux) > reach_v) {
				continue;
			}
		}
		const bool homing = item.state == PICKUP_HOMING;
		const double ground_h = FastTerrain::ground_height(item.x, item.z);
		const float phase_01 = static_cast<float>(fposmod_d(item.phase / kTau, 1.0));
		const float ix = static_cast<float>(item.x);
		const float iz = static_cast<float>(item.z);

		if (!item.is_repair) {
			const double tier_sz = item.value >= 5.0 ? 1.55 : (item.value >= 2.0 ? 1.25 : 1.0);
			const double base_sz = tier_sz * SCRAP_RENDER_SCALE;
			const double pulse = 1.0 + 0.08 * std::sin(time_s * 5.2 + item.phase);
			const float sz = static_cast<float>(base_sz * pulse * (homing ? 1.12 : 1.0));
			const float spin = static_cast<float>(time_s * (homing ? 7.2 : 2.6) + item.phase);
			const float tilt = static_cast<float>(0.44 + 0.16 * std::sin(time_s * 2.8 + item.phase));
			const float y = static_cast<float>(ground_h + SCRAP_HOVER_HEIGHT + std::sin(time_s * 3.6 + item.phase) * 0.24);
			scrap_batch.push_ypr(ix, y, iz, spin, tilt, 0.0f, sz, sz, sz);

			const float halo_diam = static_cast<float>(base_sz * 2.45);
			const float halo_intensity = homing ? 0.45f : 1.0f;
			scrap_halo_batch.push_ypr_color(ix, static_cast<float>(ground_h + 0.36), iz, 0.0f, 0.0f, 0.0f,
				halo_diam, 1.0f, halo_diam, phase_01, halo_intensity, 0.0f, 1.0f);

			const float beam_h = static_cast<float>((item.value >= 5.0 ? 9.2 : (item.value >= 2.0 ? 7.0 : 5.4)) * (homing ? 0.45 : 1.0));
			const float beam_w = static_cast<float>(base_sz * 0.72);
			const float beam_intensity = homing ? 0.22f : (item.value >= 5.0 ? 1.0f : (item.value >= 2.0 ? 0.9f : 0.82f));
			scrap_beacon_batch.push_ypr_color(ix, static_cast<float>(ground_h + 0.35), iz, 0.0f, 0.0f, 0.0f,
				beam_w, beam_h, beam_w, phase_01, beam_intensity, 0.0f, 1.0f);
		} else {
			const bool is_crate = item.value > REPAIR_DROP_VALUE;
			const double base_sz = is_crate ? 2.0 : 1.35;
			const double pulse = 1.0 + 0.07 * std::sin(time_s * 4.6 + item.phase);
			const float sz = static_cast<float>(base_sz * pulse * (homing ? 1.10 : 1.0));
			const float spin = static_cast<float>(time_s * (homing ? 6.5 : 2.4) + item.phase);
			const float tilt = static_cast<float>(0.40 + 0.14 * std::sin(time_s * 2.4 + item.phase));
			const float y = static_cast<float>(ground_h + HOVER_HEIGHT + 0.55 * base_sz + std::sin(time_s * 3.2 + item.phase) * 0.20);
			repair_batch.push_ypr(ix, y, iz, spin, tilt, 0.0f, sz, sz, sz);

			const float halo_diam = static_cast<float>(base_sz * 2.85);
			const float halo_intensity = homing ? 0.45f : 1.0f;
			repair_halo_batch.push_ypr_color(ix, static_cast<float>(ground_h + 0.36), iz, 0.0f, 0.0f, 0.0f,
				halo_diam, 1.0f, halo_diam, phase_01, halo_intensity, 0.0f, 1.0f);

			const float beam_h = static_cast<float>((is_crate ? 8.8 : 6.2) * (homing ? 0.45 : 1.0));
			const float beam_w = static_cast<float>(base_sz * 0.82);
			const float beam_intensity = homing ? 0.22f : (is_crate ? 0.96f : 0.84f);
			repair_beacon_batch.push_ypr_color(ix, static_cast<float>(ground_h + 0.35), iz, 0.0f, 0.0f, 0.0f,
				beam_w, beam_h, beam_w, phase_01, beam_intensity, 0.0f, 1.0f);
		}
	}
	if (scrap_batch.commit() > 0) mask |= (1 << 10);
	if (scrap_halo_batch.commit() > 0) mask |= (1 << 11);
	if (scrap_beacon_batch.commit() > 0) mask |= (1 << 12);
	if (repair_batch.commit() > 0) mask |= (1 << 13);
	if (repair_halo_batch.commit() > 0) mask |= (1 << 14);
	if (repair_beacon_batch.commit() > 0) mask |= (1 << 15);

	return mask;
}

void FastCombat::_bind_methods() {
	ClassDB::bind_method(D_METHOD("get_live_pickup_count"), &FastCombat::get_live_pickup_count);
	ClassDB::bind_method(D_METHOD("take_pickup_at", "index"), &FastCombat::take_pickup_at);
	ClassDB::bind_method(D_METHOD("abandon_far_pickups", "car_x", "car_z", "abandon_dist", "oos_dist", "budget"), &FastCombat::abandon_far_pickups);
	ClassDB::bind_method(D_METHOD("get_live_pickups_near", "x", "z", "radius"), &FastCombat::get_live_pickups_near);
	ClassDB::bind_method(D_METHOD("pack_bolt_segments", "seg_starts", "seg_ends", "radii", "colors", "sheath_mm", "core_mm"), &FastCombat::pack_bolt_segments);
	ClassDB::bind_method(D_METHOD("find_nearest_unstruck_f64", "enemies_fast_obj", "x", "z", "max_dist", "struck_indices"), &FastCombat::find_nearest_unstruck);
	ClassDB::bind_method(D_METHOD("select_rocket_targets_f64", "enemies_fast_obj", "car_x", "car_z", "max_range", "count", "extra_targets"), &FastCombat::select_rocket_targets);
	ClassDB::bind_method(D_METHOD("query_flame_cone_f64", "enemies_fast_obj", "origin_x", "origin_z", "heading", "cone_len", "half_arc"), &FastCombat::query_flame_cone);
	ClassDB::bind_method(D_METHOD("setup_batches",
			"bullet_mm", "mine_mm", "mine_beacon_mm", "mine_halo_mm",
			"grenade_mm", "grenade_spark_mm",
			"net_pellet_mm", "net_cord_mm", "net_weight_mm", "net_knot_mm",
			"net_weight_cap", "net_knot_cap",
			"scrap_mm", "scrap_halo_mm", "scrap_beacon_mm",
			"repair_mm", "repair_halo_mm", "repair_beacon_mm"), &FastCombat::setup_batches);
	ClassDB::bind_method(D_METHOD("setup_net_topology",
			"node_count", "center_idx", "visible_cord_count", "eff_drag",
			"rest_xz", "inv_mass", "air_drag", "is_perim",
			"perim_idx", "interior_idx", "weight_idx", "weight_inner_idx",
			"cord_a", "cord_b", "cord_rest", "cord_kind"), &FastCombat::setup_net_topology);
	ClassDB::bind_method(D_METHOD("set_view", "active", "cx", "cz", "ux", "uz", "hu", "hv"), &FastCombat::set_view);
	ClassDB::bind_method(D_METHOD("clear"), &FastCombat::clear);
	ClassDB::bind_method(D_METHOD("update_gun", "dt", "cycle_scale",
			"car_x", "car_z", "car_vx", "car_vz",
			"gun_barrels", "gun_fire_rate", "gun_damage", "gun_pierce",
			"gun_blind_bonus", "magnetized", "active_enemies", "fast_enemies_obj", "on_shot"), &FastCombat::update_gun);
	ClassDB::bind_method(D_METHOD("get_bullet_count"), &FastCombat::get_bullet_count);
	ClassDB::bind_method(D_METHOD("get_bullet_x", "i"), &FastCombat::get_bullet_x);
	ClassDB::bind_method(D_METHOD("get_bullet_z", "i"), &FastCombat::get_bullet_z);
	ClassDB::bind_method(D_METHOD("get_bullet_damage", "i"), &FastCombat::get_bullet_damage);
	ClassDB::bind_method(D_METHOD("remove_bullet", "i"), &FastCombat::remove_bullet);
	ClassDB::bind_method(D_METHOD("update_mines", "dt", "cycle_scale",
			"car_x", "car_z", "car_vx", "car_vz", "car_heading",
			"mine_interval", "explosive_count", "mine_radius", "mine_damage",
			"mine_trigger", "mine_seek_range", "active_enemies", "fast_enemies_obj",
			"on_explode", "on_mine_drop"), &FastCombat::update_mines);
	ClassDB::bind_method(D_METHOD("update_grenades", "dt", "cycle_scale",
			"car_x", "car_z", "car_vx", "car_vz", "car_heading",
			"grenade_interval", "explosive_count", "grenade_radius", "grenade_damage",
			"cluster_count", "cluster_radius", "cluster_damage",
			"active_enemies", "wrecks", "fast_enemies_obj", "fast_world_obj", "trail_pool_obj",
			"on_explode", "on_grenade_toss", "on_grenade_kick"), &FastCombat::update_grenades);
	ClassDB::bind_method(D_METHOD("update_nets", "dt", "cycle_scale",
			"car_x", "car_z", "car_heading", "net_interval", "net_radius", "net_duration",
			"active_enemies", "wrecks", "fast_enemies_obj",
			"on_net_launch", "on_net_land", "on_net_pop"), &FastCombat::update_nets);
	ClassDB::bind_method(D_METHOD("drop_pickup", "is_repair", "x", "z", "pieces", "value_each"), &FastCombat::drop_pickup);
	ClassDB::bind_method(D_METHOD("place_pickup", "is_repair", "x", "z", "value", "spawned"), &FastCombat::place_pickup);
	ClassDB::bind_method(D_METHOD("place_pickup_cluster", "is_repair", "x", "z", "pieces", "value_each"), &FastCombat::place_pickup_cluster);
	ClassDB::bind_method(D_METHOD("update_pickups", "dt", "car_x", "car_z", "car_speed",
			"magnet_radius", "on_collect"), &FastCombat::update_pickups);
	ClassDB::bind_method(D_METHOD("get_spawned_revision"), &FastCombat::get_spawned_revision);
	ClassDB::bind_method(D_METHOD("get_spawned_pickups_packed"), &FastCombat::get_spawned_pickups_packed);
	ClassDB::bind_method(D_METHOD("render_all", "time_s"), &FastCombat::render_all);
}

} // namespace godot
