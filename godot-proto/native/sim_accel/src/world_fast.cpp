#include "world_fast.h"

#include <algorithm>
#include <cmath>
#include <limits>

#include <godot_cpp/core/class_db.hpp>

using namespace sim_fast;

namespace godot {

static constexpr double kAvoidAngles[15] = {
	0.0,
	0.22, -0.22,
	0.45, -0.45,
	0.72, -0.72,
	1.05, -1.05,
	1.45, -1.45,
	1.90, -1.90,
	2.35, -2.35,
};

FastWorld::FastWorld() {
	col_start.assign(GRID_SPAN * GRID_SPAN + 1, 0);
	root_start.assign(GRID_SPAN * GRID_SPAN + 1, 0);
}

void FastWorld::clear_grid() {
	col_start.assign(GRID_SPAN * GRID_SPAN + 1, 0);
	root_start.assign(GRID_SPAN * GRID_SPAN + 1, 0);
	col_x.clear();
	col_z.clear();
	col_r.clear();
	col_hard.clear();
	root_x.clear();
	root_z.clear();
	root_r.clear();
	root_hold.clear();
	root_id.clear();
	root_uprooted.clear();
}

void FastWorld::reset_uprooted() {
	uprooted_ids.clear();
	std::fill(root_uprooted.begin(), root_uprooted.end(), static_cast<uint8_t>(0));
}

void FastWorld::mark_uprooted(int64_t plant_id) {
	uprooted_ids.insert(plant_id);
	const size_t n = root_id.size();
	for (size_t i = 0; i < n; ++i) {
		if (root_id[i] == plant_id) {
			root_uprooted[i] = 1;
		}
	}
}

void FastWorld::sync_grid(int ox, int oz,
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
		const PackedInt64Array &p_root_id) {
	grid_ox = ox;
	grid_oz = oz;

	const int cs_n = p_col_start.size();
	col_start.resize(cs_n);
	if (cs_n > 0) {
		std::memcpy(col_start.data(), p_col_start.ptr(), sizeof(int32_t) * cs_n);
	}
	const int cn = p_col_x.size();
	col_x.resize(cn);
	col_z.resize(cn);
	col_r.resize(cn);
	col_hard.resize(cn);
	if (cn > 0) {
		std::memcpy(col_x.data(), p_col_x.ptr(), sizeof(double) * cn);
		std::memcpy(col_z.data(), p_col_z.ptr(), sizeof(double) * cn);
		std::memcpy(col_r.data(), p_col_r.ptr(), sizeof(double) * cn);
		std::memcpy(col_hard.data(), p_col_hard.ptr(), sizeof(uint8_t) * cn);
	}

	const int rs_n = p_root_start.size();
	root_start.resize(rs_n);
	if (rs_n > 0) {
		std::memcpy(root_start.data(), p_root_start.ptr(), sizeof(int32_t) * rs_n);
	}
	const int rn = p_root_x.size();
	root_x.resize(rn);
	root_z.resize(rn);
	root_r.resize(rn);
	root_hold.resize(rn);
	root_id.resize(rn);
	root_uprooted.assign(rn, 0);
	if (rn > 0) {
		std::memcpy(root_x.data(), p_root_x.ptr(), sizeof(double) * rn);
		std::memcpy(root_z.data(), p_root_z.ptr(), sizeof(double) * rn);
		std::memcpy(root_r.data(), p_root_r.ptr(), sizeof(double) * rn);
		std::memcpy(root_hold.data(), p_root_hold.ptr(), sizeof(double) * rn);
		std::memcpy(root_id.data(), p_root_id.ptr(), sizeof(int64_t) * rn);
		if (!uprooted_ids.empty()) {
			for (int i = 0; i < rn; ++i) {
				if (uprooted_ids.find(root_id[i]) != uprooted_ids.end()) {
					root_uprooted[i] = 1;
				}
			}
		}
	}
}

void FastWorld::clear_loose_bounds() {
	loose_count = 0;
}

void FastWorld::sync_loose_bounds(const PackedFloat64Array &xs, const PackedFloat64Array &zs, const PackedFloat64Array &reaches) {
	const int n = std::min(static_cast<int>(xs.size()), MAX_LOOSE_BOUNDS);
	loose_count = n;
	if (n == 0) {
		return;
	}
	const double *xp = xs.ptr();
	const double *zp = zs.ptr();
	const double *rp = reaches.ptr();
	double min_x = 1e30, max_x = -1e30, min_z = 1e30, max_z = -1e30;
	for (int i = 0; i < n; ++i) {
		const double x = xp[i];
		const double z = zp[i];
		const double r = rp[i];
		loose_bounds[i] = {x, z, r};
		if (x - r < min_x) min_x = x - r;
		if (x + r > max_x) max_x = x + r;
		if (z - r < min_z) min_z = z - r;
		if (z + r > max_z) max_z = z + r;
	}
	loose_min_x = min_x;
	loose_max_x = max_x;
	loose_min_z = min_z;
	loose_max_z = max_z;
}

void FastWorld::add_loose_bound(double x, double z, double reach) {
	if (loose_count >= MAX_LOOSE_BOUNDS) {
		return;
	}
	loose_bounds[loose_count] = {x, z, reach};
	if (loose_count == 0) {
		loose_min_x = x - reach;
		loose_max_x = x + reach;
		loose_min_z = z - reach;
		loose_max_z = z + reach;
	} else {
		if (x - reach < loose_min_x) loose_min_x = x - reach;
		if (x + reach > loose_max_x) loose_max_x = x + reach;
		if (z - reach < loose_min_z) loose_min_z = z - reach;
		if (z + reach > loose_max_z) loose_max_z = z + reach;
	}
	loose_count++;
}

bool FastWorld::resolve_fast(double &bx, double &bz, double radius, double &out_nx, double &out_nz, bool &out_hard) const {
	out_hard = false;
	if (col_x.empty()) {
		return false;
	}
	const int min_x = std::max(static_cast<int>(std::floor((bx - radius) / COLLIDER_CELL)) - grid_ox, 0);
	const int max_x = std::min(static_cast<int>(std::floor((bx + radius) / COLLIDER_CELL)) - grid_ox, GRID_SPAN - 1);
	const int min_z = std::max(static_cast<int>(std::floor((bz - radius) / COLLIDER_CELL)) - grid_oz, 0);
	const int max_z = std::min(static_cast<int>(std::floor((bz + radius) / COLLIDER_CELL)) - grid_oz, GRID_SPAN - 1);
	bool hit = false;
	const int32_t *cs = col_start.data();
	const double *cx = col_x.data();
	const double *cz = col_z.data();
	const double *cr = col_r.data();
	const uint8_t *ch = col_hard.data();
	for (int gz = min_z; gz <= max_z; ++gz) {
		const int row = gz * GRID_SPAN;
		for (int gx = min_x; gx <= max_x; ++gx) {
			const int start = cs[row + gx];
			const int end = cs[row + gx + 1];
			for (int k = start; k < end; ++k) {
				const double dx = bx - cx[k];
				const double dz = bz - cz[k];
				const double reach = radius + cr[k];
				const double dist_sq = dx * dx + dz * dz;
				if (dist_sq >= reach * reach) {
					continue;
				}
				double dist = std::sqrt(dist_sq);
				if (dist < 0.001) {
					dist = 0.001;
				}
				const double nx = dx / dist;
				const double nz = dz / dist;
				bx = cx[k] + nx * reach;
				bz = cz[k] + nz * reach;
				hit = true;
				out_nx = nx;
				out_nz = nz;
				if (ch[k] != 0) {
					out_hard = true;
				}
			}
		}
	}
	return hit;
}

double FastWorld::ray_free_dist(const double *obs_x, const double *obs_z, const double *obs_r,
		int obs_count, double ux, double uz, double max_dist) {
	double best = max_dist;
	for (int i = 0; i < obs_count; ++i) {
		const double rx = obs_x[i];
		const double rz = obs_z[i];
		const double r = obs_r[i];
		const double r_sq = r * r;
		const double dist_sq = rx * rx + rz * rz;
		const double proj = rx * ux + rz * uz;
		if (dist_sq < r_sq) {
			if (proj > -0.15) {
				return 0.0;
			}
			continue;
		}
		if (proj <= 0.0 || proj - r >= best) {
			continue;
		}
		const double perp_sq = dist_sq - proj * proj;
		if (perp_sq >= r_sq) {
			continue;
		}
		const double hit_d = proj - std::sqrt(r_sq - perp_sq);
		if (hit_d < best) {
			best = maxd(0.0, hit_d);
		}
	}
	return best;
}

void FastWorld::steer_around_obstacles_fast(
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
		bool &out_avoiding) const {
	out_heading = desired_heading;
	out_speed_factor = 1.0;
	out_side_bias = prev_side;
	out_avoiding = false;

	const double turn_pad = clampd(speed / maxd(0.6, turn_rate) * 0.25, 0.0, 7.0);
	const double base_look = clampd(radius * 2.5 + speed * 0.5 + turn_pad, 9.0, 26.0);
	const double lookahead = mind(base_look, maxd(radius + 1.5, target_dist));

	const double dfx = std::sin(desired_heading);
	const double dfz = std::cos(desired_heading);
	const double cfx = std::sin(heading);
	const double cfz = std::cos(heading);

	const double end_x1 = x + dfx * lookahead;
	const double end_z1 = z + dfz * lookahead;
	const double end_x2 = x + cfx * (lookahead * 0.75);
	const double end_z2 = z + cfz * (lookahead * 0.75);
	const double pad = radius + 5.0;
	const int min_x = std::max(static_cast<int>(std::floor((mind(x, mind(end_x1, end_x2)) - pad) / COLLIDER_CELL)) - grid_ox, 0);
	const int max_x = std::min(static_cast<int>(std::floor((maxd(x, maxd(end_x1, end_x2)) + pad) / COLLIDER_CELL)) - grid_ox, GRID_SPAN - 1);
	const int min_z = std::max(static_cast<int>(std::floor((mind(z, mind(end_z1, end_z2)) - pad) / COLLIDER_CELL)) - grid_oz, 0);
	const int max_z = std::min(static_cast<int>(std::floor((maxd(z, maxd(end_z1, end_z2)) + pad) / COLLIDER_CELL)) - grid_oz, GRID_SPAN - 1);

	double obs_x[AVOID_MAX_OBS];
	double obs_z[AVOID_MAX_OBS];
	double obs_r[AVOID_MAX_OBS];
	int obs_count = 0;
	const double root_hold_limit = mass * maxd(speed, 12.0) * 0.58;
	const double max_range_sq = (lookahead + pad) * (lookahead + pad);

	const int32_t *cs = col_start.data();
	const double *cx = col_x.data();
	const double *cz = col_z.data();
	const double *cr = col_r.data();
	const int32_t *rs = root_start.data();
	const double *rtx = root_x.data();
	const double *rtz = root_z.data();
	const double *rtr = root_r.data();
	const double *rth = root_hold.data();
	const uint8_t *rtu = root_uprooted.data();

	for (int gz = min_z; gz <= max_z; ++gz) {
		const int row = gz * GRID_SPAN;
		for (int gx = min_x; gx <= max_x; ++gx) {
			const int cell = row + gx;
			const int c_end = cs[cell + 1];
			for (int k = cs[cell]; k < c_end; ++k) {
				const double rx = cx[k] - x;
				const double rz = cz[k] - z;
				if (rx * rx + rz * rz > max_range_sq) {
					continue;
				}
				if (obs_count < AVOID_MAX_OBS) {
					obs_x[obs_count] = rx;
					obs_z[obs_count] = rz;
					obs_r[obs_count] = cr[k] + radius + 0.9;
					obs_count++;
				}
			}
			const int r_end = rs[cell + 1];
			for (int k = rs[cell]; k < r_end; ++k) {
				const double hold = rth[k];
				if (hold <= 0.0 || hold < root_hold_limit) {
					continue;
				}
				const double rx = rtx[k] - x;
				const double rz = rtz[k] - z;
				if (rx * rx + rz * rz > max_range_sq) {
					continue;
				}
				if (rtu[k] != 0) {
					continue;
				}
				if (obs_count < AVOID_MAX_OBS) {
					obs_x[obs_count] = rx;
					obs_z[obs_count] = rz;
					obs_r[obs_count] = rtr[k] + radius + 0.75;
					obs_count++;
				}
			}
		}
	}

	if (obs_count == 0) {
		return;
	}

	const double desired_free = ray_free_dist(obs_x, obs_z, obs_r, obs_count, dfx, dfz, lookahead);
	const double current_free = ray_free_dist(obs_x, obs_z, obs_r, obs_count, cfx, cfz, lookahead * 0.65);
	if (desired_free >= lookahead - 0.01 && current_free >= lookahead * 0.65 - 0.01) {
		return;
	}

	out_avoiding = true;

	double best_heading = desired_heading;
	double best_score = -std::numeric_limits<double>::infinity();
	double best_free = 0.0;
	double best_offset = 0.0;

	for (int i = 0; i < 15; ++i) {
		const double offset = kAvoidAngles[i];
		const double cand = wrap_angle(desired_heading + offset);
		const double ux = std::sin(cand);
		const double uz = std::cos(cand);
		const double free_d = ray_free_dist(obs_x, obs_z, obs_r, obs_count, ux, uz, lookahead);
		const double clear_ratio = free_d / lookahead;
		const double goal_align = std::cos(offset);
		const double turn_diff = std::abs(wrap_angle(cand - heading));
		const double heading_align = std::cos(turn_diff);

		double side_bonus = 0.0;
		if (prev_side != 0.0 && offset != 0.0 && (offset * prev_side > 0.0)) {
			side_bonus = 0.28;
		}

		double score = clear_ratio * 3.6 + goal_align * 1.15 + heading_align * 0.55 + side_bonus;
		if (free_d >= lookahead - 0.01) {
			score += 0.9;
		}
		if (score > best_score) {
			best_score = score;
			best_heading = cand;
			best_free = free_d;
			best_offset = offset;
		}
	}

	out_heading = best_heading;
	if (std::abs(best_offset) > 0.05) {
		out_side_bias = sign_d(best_offset);
	} else if (prev_side == 0.0) {
		out_side_bias = wrap_angle(best_heading - heading) >= 0.0 ? 1.0 : -1.0;
	}

	const double turn_need = std::abs(wrap_angle(best_heading - heading));
	const double tight = clampd(best_free / maxd(4.0, lookahead * 0.55), 0.35, 1.0);
	const double turn_slow = clampd(1.0 - maxd(0.0, turn_need - 0.55) * 0.38, 0.45, 1.0);
	out_speed_factor = mind(tight, turn_slow);
}

bool FastWorld::may_shove_fast(double mx, double mz, double radius, double plow_extend) const {
	// 1) Check non-uprooted rooted plants in grid cells covering query_r.
	const double query_r = radius + plow_extend;
	if (!root_x.empty()) {
		const int min_x = std::max(static_cast<int>(std::floor((mx - query_r) / COLLIDER_CELL)) - grid_ox, 0);
		const int max_x = std::min(static_cast<int>(std::floor((mx + query_r) / COLLIDER_CELL)) - grid_ox, GRID_SPAN - 1);
		const int min_z = std::max(static_cast<int>(std::floor((mz - query_r) / COLLIDER_CELL)) - grid_oz, 0);
		const int max_z = std::min(static_cast<int>(std::floor((mz + query_r) / COLLIDER_CELL)) - grid_oz, GRID_SPAN - 1);
		const int32_t *rs = root_start.data();
		const double *rtx = root_x.data();
		const double *rtz = root_z.data();
		const double *rtr = root_r.data();
		const uint8_t *rtu = root_uprooted.data();
		for (int gz = min_z; gz <= max_z; ++gz) {
			const int row = gz * GRID_SPAN;
			for (int gx = min_x; gx <= max_x; ++gx) {
				const int cell = row + gx;
				const int end = rs[cell + 1];
				for (int k = rs[cell]; k < end; ++k) {
					if (rtu[k] != 0) {
						continue;
					}
					const double dx = rtx[k] - mx;
					const double dz = rtz[k] - mz;
					const double reach = query_r + rtr[k];
					if (dx * dx + dz * dz < reach * reach) {
						return true;
					}
				}
			}
		}
	}

	// 2) Check loose bodies (fast AABB reject, then circle check matching LooseSystem.shove).
	if (loose_count > 0) {
		// Add small slack for bodies nudged earlier in the same frame before next loose.step.
		const double slack_r = query_r + 2.5;
		if (mx + slack_r >= loose_min_x && mx - slack_r <= loose_max_x &&
				mz + slack_r >= loose_min_z && mz - slack_r <= loose_max_z) {
			for (int i = 0; i < loose_count; ++i) {
				const LooseBound &b = loose_bounds[i];
				const double span = slack_r + b.reach;
				const double dx = b.x - mx;
				const double dz = b.z - mz;
				if (dx * dx + dz * dz < span * span) {
					return true;
				}
			}
		}
	}
	return false;
}

PackedFloat64Array FastWorld::resolve_xy(double x, double z, double radius) const {
	PackedFloat64Array out;
	out.resize(6);
	double bx = x;
	double bz = z;
	double nx = 0.0;
	double nz = 0.0;
	bool hard = false;
	const bool hit = resolve_fast(bx, bz, radius, nx, nz, hard);
	double *p = out.ptrw();
	p[0] = hit ? 1.0 : 0.0;
	p[1] = bx;
	p[2] = bz;
	p[3] = nx;
	p[4] = nz;
	p[5] = hard ? 1.0 : 0.0;
	return out;
}

PackedFloat64Array FastWorld::steer_around_obstacles_xy(
		double x, double z, double heading, double desired_heading,
		double radius, double speed, double mass, double turn_rate,
		double target_dist, double prev_side) const {
	PackedFloat64Array out;
	out.resize(4);
	double out_heading = desired_heading;
	double out_speed = 1.0;
	double out_side = prev_side;
	bool out_avoiding = false;
	steer_around_obstacles_fast(x, z, heading, desired_heading, radius, speed, mass, turn_rate, target_dist, prev_side,
			out_heading, out_speed, out_side, out_avoiding);
	double *p = out.ptrw();
	p[0] = out_heading;
	p[1] = out_speed;
	p[2] = out_side;
	p[3] = out_avoiding ? 1.0 : 0.0;
	return out;
}

void FastWorld::_bind_methods() {
	ClassDB::bind_method(D_METHOD("clear_grid"), &FastWorld::clear_grid);
	ClassDB::bind_method(D_METHOD("reset_uprooted"), &FastWorld::reset_uprooted);
	ClassDB::bind_method(D_METHOD("mark_uprooted", "plant_id"), &FastWorld::mark_uprooted);
	ClassDB::bind_method(D_METHOD("sync_grid", "ox", "oz",
			"col_start", "col_x", "col_z", "col_r", "col_hard",
			"root_start", "root_x", "root_z", "root_r", "root_hold", "root_id"), &FastWorld::sync_grid);
	ClassDB::bind_method(D_METHOD("clear_loose_bounds"), &FastWorld::clear_loose_bounds);
	ClassDB::bind_method(D_METHOD("sync_loose_bounds", "xs", "zs", "reaches"), &FastWorld::sync_loose_bounds);
	ClassDB::bind_method(D_METHOD("add_loose_bound", "x", "z", "reach"), &FastWorld::add_loose_bound);
	ClassDB::bind_method(D_METHOD("resolve_xy", "x", "z", "radius"), &FastWorld::resolve_xy);
	ClassDB::bind_method(D_METHOD("steer_around_obstacles_xy", "x", "z", "heading", "desired_heading",
			"radius", "speed", "mass", "turn_rate", "target_dist", "prev_side"), &FastWorld::steer_around_obstacles_xy);
}

} // namespace godot
