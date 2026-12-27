#include "world_fast.h"
#include "enemies_fast.h"

#include <algorithm>
#include <cmath>
#include <numeric>
#include <godot_cpp/classes/mesh.hpp>
#include <godot_cpp/variant/packed_color_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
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
	col_start.assign(grid_span * grid_span + 1, 0);
	root_start.assign(grid_span * grid_span + 1, 0);
}

void FastWorld::clear_grid() {
	col_start.assign(grid_span * grid_span + 1, 0);
	root_start.assign(grid_span * grid_span + 1, 0);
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
	grid_span = GRID_SPAN;
	grid_cell = COLLIDER_CELL;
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
	const int min_x = std::max(static_cast<int>(std::floor((bx - radius) / grid_cell)) - grid_ox, 0);
	const int max_x = std::min(static_cast<int>(std::floor((bx + radius) / grid_cell)) - grid_ox, grid_span - 1);
	const int min_z = std::max(static_cast<int>(std::floor((bz - radius) / grid_cell)) - grid_oz, 0);
	const int max_z = std::min(static_cast<int>(std::floor((bz + radius) / grid_cell)) - grid_oz, grid_span - 1);
	bool hit = false;
	const int32_t *cs = col_start.data();
	const double *cx = col_x.data();
	const double *cz = col_z.data();
	const double *cr = col_r.data();
	const uint8_t *ch = col_hard.data();
	for (int gz = min_z; gz <= max_z; ++gz) {
		const int row = gz * grid_span;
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
		int obs_count, double ux, double uz, double max_dist, bool scripted) {
	const SteeringMath madd{scripted};
	double best = max_dist;
	for (int i = 0; i < obs_count; ++i) {
		const double rx = obs_x[i];
		const double rz = obs_z[i];
		const double r = obs_r[i];
		const double r_sq = r * r;
		const double dist_sq = rx * rx + rz * rz;
		const double proj = madd(rx, ux, rz * uz);
		if (dist_sq < r_sq) {
			if (proj > -0.15) {
				return 0.0;
			}
			continue;
		}
		if (proj <= 0.0 || proj - r >= best) {
			continue;
		}
		const double perp_sq = madd(-proj, proj, dist_sq);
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
		bool &out_avoiding, bool scripted) const {
	const SteeringMath madd{scripted};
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
	const int min_x = std::max(static_cast<int>(std::floor((mind(x, mind(end_x1, end_x2)) - pad) / grid_cell)) - grid_ox, 0);
	const int max_x = std::min(static_cast<int>(std::floor((maxd(x, maxd(end_x1, end_x2)) + pad) / grid_cell)) - grid_ox, grid_span - 1);
	const int min_z = std::max(static_cast<int>(std::floor((mind(z, mind(end_z1, end_z2)) - pad) / grid_cell)) - grid_oz, 0);
	const int max_z = std::min(static_cast<int>(std::floor((maxd(z, maxd(end_z1, end_z2)) + pad) / grid_cell)) - grid_oz, grid_span - 1);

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
		const int row = gz * grid_span;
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
					obs_x[obs_count] = scripted ? float(rx) : rx;
					obs_z[obs_count] = scripted ? float(rz) : rz;
					obs_r[obs_count] = scripted ? float(cr[k] + radius + 0.9) : cr[k] + radius + 0.9;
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
					obs_x[obs_count] = scripted ? float(rx) : rx;
					obs_z[obs_count] = scripted ? float(rz) : rz;
					obs_r[obs_count] = scripted ? float(rtr[k] + radius + 0.75) : rtr[k] + radius + 0.75;
					obs_count++;
				}
			}
		}
	}

	if (obs_count == 0) {
		return;
	}

	const double desired_free = ray_free_dist(obs_x, obs_z, obs_r, obs_count, dfx, dfz, lookahead, scripted);
	const double current_free = ray_free_dist(obs_x, obs_z, obs_r, obs_count, cfx, cfz, lookahead * 0.65, scripted);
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
		const double free_d = ray_free_dist(obs_x, obs_z, obs_r, obs_count, ux, uz, lookahead, scripted);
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
	const double turn_slow = clampd(madd(-maxd(0.0, turn_need - 0.55), 0.38, 1.0), 0.45, 1.0);
	out_speed_factor = mind(tight, turn_slow);
}

bool FastWorld::may_shove_fast(double mx, double mz, double radius, double plow_extend) const {
	// 1) Check non-uprooted rooted plants in grid cells covering query_r.
	const double query_r = radius + plow_extend;
	if (!root_x.empty()) {
		const int min_x = std::max(static_cast<int>(std::floor((mx - query_r) / grid_cell)) - grid_ox, 0);
		const int max_x = std::min(static_cast<int>(std::floor((mx + query_r) / grid_cell)) - grid_ox, grid_span - 1);
		const int min_z = std::max(static_cast<int>(std::floor((mz - query_r) / grid_cell)) - grid_oz, 0);
		const int max_z = std::min(static_cast<int>(std::floor((mz + query_r) / grid_cell)) - grid_oz, grid_span - 1);
		const int32_t *rs = root_start.data();
		const double *rtx = root_x.data();
		const double *rtz = root_z.data();
		const double *rtr = root_r.data();
		const uint8_t *rtu = root_uprooted.data();
		for (int gz = min_z; gz <= max_z; ++gz) {
			const int row = gz * grid_span;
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
			out_heading, out_speed, out_side, out_avoiding, true);
	double *p = out.ptrw();
	p[0] = out_heading;
	p[1] = out_speed;
	p[2] = out_side;
	p[3] = out_avoiding ? 1.0 : 0.0;
	return out;
}

PackedVector2Array FastWorld::path_coords_grid(const PackedFloat64Array &path_z, const PackedFloat64Array &path_s,
		double path_x0, double step, double gx0, double gz0, double cell, int side, double reach) const {
	PackedVector2Array out;
	if (side <= 0 || side > 512 || step <= 0 || cell <= 0 || reach < 0 || path_z.size() < 2 ||
			path_z.size() > INT32_MAX || path_s.size() < path_z.size()) return out;
	for (double v : {path_x0, step, gx0, gz0, cell, reach}) if (!std::isfinite(v)) return out;
	const double span = cell * (side - 1);
	const double lo = (gx0 - reach - path_x0) / step, hi = (gx0 + span + reach - path_x0) / step;
	if (!std::isfinite(lo) || !std::isfinite(hi)) return out;
	const int first = int(clampd(std::floor(lo), 0, path_z.size() - 1));
	const int last = int(clampd(std::floor(hi), -1, path_z.size() - 2));
	const double *z = path_z.ptr(), *s = path_s.ptr();
	struct Segment { double x, z, dz, length_sq, start, end; };
	std::vector<Segment> segments;
	for (int i = first; i <= last; ++i) {
		if (!std::isfinite(z[i]) || !std::isfinite(z[i + 1]) || !std::isfinite(s[i]) || !std::isfinite(s[i + 1])) return {};
		if (maxd(z[i], z[i + 1]) < gz0 - reach || mind(z[i], z[i + 1]) > gz0 + span + reach) continue;
		const double dz = z[i + 1] - z[i];
		segments.push_back({path_x0 + i * step, z[i], dz, step * step + dz * dz, s[i], s[i + 1]});
	}
	if (segments.empty()) return out;
	if (out.resize(int64_t(side) * side) != OK) return {};
	Vector2 *dst = out.ptrw();
	for (int row = 0; row < side; ++row) {
		const double gz = gz0 + row * cell;
		for (int col = 0; col < side; ++col) {
			const double gx = gx0 + col * cell;
			double best = std::numeric_limits<double>::infinity();
			Vector2 found(1000, 0);
			for (const auto &seg : segments) {
				const double x0 = gx - seg.x, z0 = gz - seg.z;
				const double t = clampd((x0 * step + z0 * seg.dz) / seg.length_sq, 0, 1);
				const double dx = x0 - step * t, dz = z0 - seg.dz * t;
				const double d = dx * dx + dz * dz;
				if (d < best) {
					best = d;
					const double sign = dx * seg.dz - dz * step > 0 ? 1.0 : -1.0;
					found = Vector2(sign * std::sqrt(d), lerpd(seg.start, seg.end, t));
				}
			}
			*dst++ = found;
		}
	}
	return out;
}

Array FastWorld::build_ground_arrays(int base_ix, int base_iz, int side, float cell_size,
		const PackedVector2Array &path_corners, const PackedFloat32Array &field, bool has_field) const {
	if (side < 2 || side > 512 || !std::isfinite(cell_size) || cell_size <= 0 || cell_size > 4096 ||
			int64_t(base_ix) + side > INT32_MAX || int64_t(base_iz) + side > INT32_MAX) return {};
	const int64_t corners = int64_t(side) * side;
	const int64_t n = int64_t(side - 1) * (side - 1) * 6;
	const int stride = field.size() == corners * 4 ? 4 : 3;
	if (has_field && field.size() != corners * stride) return {};
	if (!path_corners.is_empty() && path_corners.size() != corners && path_corners.size() != corners + side) return {};
	for (const auto &p : path_corners) if (!p.is_finite()) return {};
	if (has_field) for (float f : field) if (!std::isfinite(f)) return {};
	const Vector2 *path = path_corners.size() >= corners ? path_corners.ptr() : nullptr;
	const Vector2 *style = path_corners.size() >= corners + side ? path + corners : nullptr;
	const float *src = has_field ? field.ptr() : nullptr;
	std::vector<double> h(corners);
	std::vector<Vector3> points(corners);
	for (int z = 0; z < side; ++z) {
		for (int x = 0; x < side; ++x) {
			const int c = z * side + x;
			h[c] = FastTerrain::vertex_height(base_ix + x, base_iz + z);
			points[c] = Vector3((base_ix + x) * double(cell_size), h[c], -(base_iz + z) * double(cell_size));
		}
	}
	PackedVector3Array vertices, normals;
	PackedColorArray colors;
	PackedVector2Array uv, uv2;
	PackedFloat32Array custom;
	if (vertices.resize(n) != OK || normals.resize(n) != OK || colors.resize(n) != OK ||
			uv.resize(n) != OK || uv2.resize(n) != OK || (has_field && custom.resize(n * 4) != OK)) return {};
	Vector3 *v = vertices.ptrw(), *normal = normals.ptrw();
	Color *color = colors.ptrw();
	Vector2 *u = uv.ptrw(), *u2 = uv2.ptrw();
	float *data = has_field ? custom.ptrw() : nullptr;
	const Color light = Color::hex(0xf2c893ff), dark = Color::hex(0xe3a873ff), shadow = Color::hex(0xcf8c5fff);
	for (int z = 0; z < side - 1; ++z) {
		for (int x = 0; x < side - 1; ++x) {
			const int ix = base_ix + x, iz = base_iz + z, a = z * side + x;
			const double patch = 0.5 + 0.5 * std::sin(ix * 0.19 + 1.7) * std::cos(iz * 0.23 - 0.6);
			auto triangle = [&](int b, int c, double grain) {
				Color sand = light.lerp(dark, clampd(0.55 - ((h[a] + h[b] + h[c]) / 3.0) * 0.09
						+ (grain - 0.5) * 0.3 + (patch - 0.5) * 0.35, 0, 1));
				if (patch > 0.9 && grain > 0.5) sand = sand.lerp(shadow, 0.5f);
				Vector3 face = (points[b] - points[a]).cross(points[c] - points[a]).normalized();
				if (face.y < 0) face = -face;
				for (int corner : {a, c, b}) {
					*v++ = points[corner];
					*normal++ = face;
					*color++ = sand;
					*u++ = path ? path[corner] : Vector2(1000, 0);
					*u2++ = style ? style[corner % side] : Vector2(1, 0);
					if (data) {
						const float *p = src + corner * stride;
						std::copy_n(p, 3, data);
						data[3] = stride == 4 ? p[3] : 0;
						data += 4;
					}
				}
			};
			triangle(a + 1, a + side + 1, hash2(uint32_t(ix) * 2, iz));
			triangle(a + side + 1, a + side, hash2(uint32_t(ix) * 2 + 1, iz));
		}
	}
	Array out;
	if (out.resize(Mesh::ARRAY_MAX) != OK) return {};
	out[Mesh::ARRAY_VERTEX] = vertices;
	out[Mesh::ARRAY_NORMAL] = normals;
	out[Mesh::ARRAY_COLOR] = colors;
	out[Mesh::ARRAY_TEX_UV] = uv;
	out[Mesh::ARRAY_TEX_UV2] = uv2;
	if (has_field) out[Mesh::ARRAY_CUSTOM0] = custom;
	return out;
}

template <typename Packed, typename T>
static Packed pack_grid_column(const std::vector<T> &values) {
	Packed result;
	if (result.resize(values.size()) != OK) return {};
	if (!values.empty()) std::copy(values.begin(), values.end(), result.ptrw());
	return result;
}

Array FastWorld::build_collider_grid(const Array &chunk_col_data, const PackedFloat32Array &dyn_cols,
		float grid_origin_x, float grid_origin_z, int grid_cells, float cell_size) {
	if (grid_cells <= 0 || grid_cells > 512 || !std::isfinite(cell_size) || cell_size <= 0 ||
			!std::isfinite(grid_origin_x) || !std::isfinite(grid_origin_z) ||
			std::abs(grid_origin_x) > 1e9 || std::abs(grid_origin_z) > 1e9 ||
			dyn_cols.size() % 5 || chunk_col_data.size() > 4096) return {};
	struct Chunk { PackedFloat64Array cols, roots; Array objects; };
	std::vector<Chunk> chunks;
	chunks.reserve(chunk_col_data.size());
	for (int i = 0; i < chunk_col_data.size(); ++i) {
		if (chunk_col_data[i].get_type() != Variant::ARRAY) return {};
		const Array entry = chunk_col_data[i];
		if (entry.size() < 2 || entry[0].get_type() != Variant::PACKED_FLOAT64_ARRAY ||
				entry[1].get_type() != Variant::PACKED_FLOAT64_ARRAY ||
				(entry.size() > 2 && entry[2].get_type() != Variant::ARRAY)) return {};
		Chunk chunk{entry[0], entry[1], entry.size() > 2 ? Array(entry[2]) : Array()};
		if (chunk.cols.size() % 5 || chunk.roots.size() % 5 ||
				(!chunk.objects.is_empty() && chunk.objects.size() != chunk.roots.size() / 5)) return {};
		chunks.push_back(chunk);
	}
	// Clip before narrowing. A tiny cell or a distant finite coordinate
	// can overflow int even if no part of the circle touches this grid.
	auto cell_of = [&](double pos, int origin) {
		return int(clampd(std::floor(pos / cell_size) - origin, -1, grid_cells));
	};
	int64_t entries = 0;
	const int64_t cells = int64_t(grid_cells) * grid_cells;
	std::vector<int32_t> col_counts(cells + 1), root_counts(cells + 1);

	PackedByteArray flat;
	Array objects;
	std::vector<int32_t> cols, roots;
	// First tally, then scatter from the same traversal so even overlapping
	// entries and the trailing dynamic colliders retain script order.
	auto visit = [&](const auto &records, const Array *plants, bool fill) {
		const auto *p = records.ptr();
		auto &starts = plants ? root_counts : col_counts;
		auto &cursor = plants ? roots : cols;
		for (int64_t i = 0; i < records.size(); i += 5, p += 5) {
			const double x = p[0], z = p[1], r = p[2];
			if (!fill && (!std::isfinite(x) || !std::isfinite(z) || !std::isfinite(r) || r < 0 ||
					!std::isfinite(p[3]) || !std::isfinite(p[4]) || (plants && std::abs(p[4]) >= 0x1p63))) return false;
			if (plants && uprooted_ids.count(int64_t(p[4]))) continue;
			const int x0 = std::max(0, cell_of(x - r, int(grid_origin_x)));
			const int x1 = std::min(grid_cells - 1, cell_of(x + r, int(grid_origin_x)));
			const int z0 = std::max(0, cell_of(z - r, int(grid_origin_z)));
			const int z1 = std::min(grid_cells - 1, cell_of(z + r, int(grid_origin_z)));
			if (!fill) {
				entries += int64_t(x1 - x0 + 1) * (z1 - z0 + 1);
				if (entries > (1 << 20)) return false;
			}
			for (int gz = z0; gz <= z1; ++gz) {
				for (int gx = x0; gx <= x1; ++gx) {
					const int cell = gz * grid_cells + gx;
					if (!fill) {
						++starts[cell + 1];
						continue;
					}
					const int k = cursor[cell]++;
					if (plants) {
						root_x[k] = x;
						root_z[k] = z;
						root_r[k] = r;
						root_hold[k] = p[3];
						root_id[k] = int64_t(p[4]);
						if (!plants->is_empty()) objects[k] = (*plants)[i / 5];
					} else {
						col_x[k] = x;
						col_z[k] = z;
						col_r[k] = r;
						col_hard[k] = p[3] != 0;
						flat[k] = p[4] != 0;
					}
				}
			}
		}
		return true;
	};
	auto walk = [&](bool fill) {
		for (const Chunk &chunk : chunks) {
			if (!visit(chunk.roots, &chunk.objects, fill) || !visit(chunk.cols, nullptr, fill)) return false;
		}
		return visit(dyn_cols, nullptr, fill);
	};
	if (!walk(false)) return {};
	grid_span = grid_cells;
	grid_cell = cell_size;
	grid_ox = int(grid_origin_x);
	grid_oz = int(grid_origin_z);
	col_start.swap(col_counts);
	root_start.swap(root_counts);
	std::partial_sum(col_start.begin(), col_start.end(), col_start.begin());
	std::partial_sum(root_start.begin(), root_start.end(), root_start.begin());
	cols = col_start;
	roots = root_start;
	const int nc = cols.back(), nr = roots.back();
	col_x.resize(nc);
	col_z.resize(nc);
	col_r.resize(nc);
	col_hard.resize(nc);
	if (flat.resize(nc) != OK || objects.resize(nr) != OK) {
		clear_grid();
		return {};
	}
	root_x.resize(nr);
	root_z.resize(nr);
	root_r.resize(nr);
	root_hold.resize(nr);
	root_id.resize(nr);
	root_uprooted.assign(nr, 0);
	walk(true);
	return Array::make(pack_grid_column<PackedInt32Array>(col_start), pack_grid_column<PackedFloat64Array>(col_x),
			pack_grid_column<PackedFloat64Array>(col_z), pack_grid_column<PackedFloat64Array>(col_r),
			pack_grid_column<PackedByteArray>(col_hard), flat, pack_grid_column<PackedInt32Array>(root_start),
			pack_grid_column<PackedFloat64Array>(root_x), pack_grid_column<PackedFloat64Array>(root_z),
			pack_grid_column<PackedFloat64Array>(root_r), pack_grid_column<PackedFloat64Array>(root_hold),
			pack_grid_column<PackedInt64Array>(root_id), objects);
}

int FastWorld::pack_visible_scenery(const PackedFloat32Array &chunk_transforms, const PackedInt32Array &chunk_offsets,
		const PackedInt32Array &chunk_counts, const PackedByteArray &visible_chunks, const RID &multimesh_rid) {
	scenery.begin_for(multimesh_rid, false);
	const int n = std::min({chunk_offsets.size(), chunk_counts.size(), visible_chunks.size()});
	float *dst = scenery.buf.ptrw();
	const float *src = chunk_transforms.ptr();
	for (int i = 0; i < n && scenery.count < scenery.capacity; ++i) {
		if (!visible_chunks[i]) continue;
		const int offset = chunk_offsets[i], count = std::min(chunk_counts[i], scenery.capacity - scenery.count);
		if (offset < 0 || count <= 0 || int64_t(offset) + count > chunk_transforms.size() / 12) continue;
		std::copy_n(src + 12LL * offset, 12LL * count, dst + 12LL * scenery.count);
		scenery.count += count;
	}
	return scenery.commit();
}

// Use Lava._cached's populated terrain vertices. Cache misses stay in script
// so the route, cold road and outpost masks have one authoritative builder.
double FastWorld::cached_lava_depth(double x, double z, double level, const PackedFloat64Array &cells,
		const PackedFloat64Array &shape) const {
#ifdef __clang__
#pragma clang fp contract(off)
#endif
	constexpr int stride = 4;
	if (cells.size() != (1 << (FastTerrain::CACHE_BITS * 2)) * stride || shape.size() != 7) return NAN;
	const double gx = x / FastTerrain::CELL_SIZE, gz = z / FastTerrain::CELL_SIZE;
	const int ix = int(std::floor(gx)), iz = int(std::floor(gz));
	const double *cache = cells.ptr();
	auto vertex = [&](int i, int j) -> const double * {
		const int offset = ((i & FastTerrain::CACHE_MASK) | ((j & FastTerrain::CACHE_MASK) << FastTerrain::CACHE_BITS)) * stride;
		return cache[offset] == i * FastTerrain::CACHE_KEY_SCALE + j ? cache + offset : nullptr;
	};
	const double tx = gx - ix, tz = gz - iz;
	const auto *a = vertex(ix, iz), *b = vertex(ix + 1, iz + 1);
	const auto *mid = tx >= tz ? vertex(ix + 1, iz) : vertex(ix, iz + 1);
	if (!a || !b || !mid) return NAN;
	// Match the Vector3 operations in Lava.field_at, including real_t rounding.
	const Vector2 v00(a[1], a[2]), v11(b[1], b[2]), other(mid[1], mid[2]);
	const Vector2 field = tx >= tz ? v00 + (other - v00) * tx + (v11 - other) * tz
			: v00 + (v11 - other) * tx + (other - v00) * tz;
	const double *s = shape.ptr();
	const double lift = s[0] * clampd(1 - (field.x - s[1]) / s[2], 0, 1);
	const double crust = clampd(1 + (s[3] - field.y) / s[4], 0, 1);
	return maxd(FastTerrain::ground_height(x, z) + lift - level, crust * s[5] - s[6]);
}

int FastWorld::patch_at(double x, double z, const PackedFloat64Array &circles) const {
	const double *p = circles.ptr();
	for (int i = 0; i + 2 < circles.size(); i += 3) {
		const double dx = p[i] - x, dz = p[i + 1] - z;
		if (dx * dx + dz * dz < p[i + 2]) return i / 3;
	}
	return -1;
}

// Border fades only lower the tide, and both the dry lift and crust only
// raise the floor. Keep a small margin for rounding at either threshold.
// Slag can burn even on high ground. Only open lava melts a pickup.
PackedInt32Array FastWorld::lava_raiders(const Array &active, double highest, double skin, const PackedFloat64Array &slag) const {
	PackedInt32Array out;
	for (int i = active.size() - 1; i >= 0; --i) {
		const auto *e = Object::cast_to<FastEnemy>(static_cast<Object *>(active[i]));
		if (!e || FastTerrain::ground_height(e->x, e->z) <= highest + skin + 1e-6 ||
				(!slag.is_empty() && patch_at(e->x, e->z, slag) >= 0)) {
			out.push_back(i);
		}
	}
	return out;
}

PackedFloat32Array FastWorld::lava_drops(const PackedFloat32Array &drops, double highest) const {
	PackedFloat32Array out;
	const float *src = drops.ptr();
	for (int i = 0; i + 2 < drops.size(); i += 3) {
		if (FastTerrain::ground_height(src[i], src[i + 1]) > highest + 1e-6) continue;
		out.push_back(src[i]);
		out.push_back(src[i + 1]);
		out.push_back(src[i + 2]);
	}
	return out;
}

// Route.Line.nearest, shared by the navigation HUD and the final boss
// trigger. Preserve its search order, end clamp and strict tie break.
double FastWorld::nearest_path_sample(const PackedFloat64Array &z, double x0, double step, double gx, double gz) const {
#ifdef __clang__
#pragma clang fp contract(off)
#endif
	if (z.size() < 2 || step <= 0) return 0;
	const double *p = z.ptr();
	const double end = z.size() - 1;
	auto at_z = [&](double at) {
		const double f = mind(at, end - 0.0001);
		const int i = int(f);
		return p[i] + (p[i + 1] - p[i]) * (f - i);
	};
	const double here = clampd((gx - x0) / step, 0, end);
	const double off = std::abs(gz - at_z(here)) + std::abs(x0 + here * step - gx);
	if (off < 0.05) return here;
	double low = maxd(0, here - off / step);
	const double high = mind(end, here + off / step);
	double best = here, best_sq = std::numeric_limits<double>::infinity();
	int steps = int(clampd(std::ceil(high - low), 2, 48));
	double stride = (high - low) / steps;
	for (int pass = 0; pass < 4; ++pass) {
		for (int i = 0; i <= steps; ++i) {
			const double at = clampd(low + stride * i, 0, end);
			const double dx = x0 + at * step - gx, dz = at_z(at) - gz;
			const double d = dx * dx + dz * dz;
			if (d < best_sq) {
				best_sq = d;
				best = at;
			}
		}
		if (stride <= 0.02) break;
		low = best - stride;
		steps = 8;
		stride = stride * 2.0 / steps;
	}
	return best;
}

// HellFires owns the objects and applies events in reverse order. Compact
// the matching timer rows in one pass, preserving the order of survivors.
Array FastWorld::step_ground_fires(PackedFloat64Array state, double dt, double light_every, double ignite_every, double puff_rate,
		double car_x, double car_z, bool view_active, double cx, double cz, double ux, double uz, double half_u, double half_v) const {
#ifdef __clang__
#pragma clang fp contract(off)
#endif
	constexpr int stride = 7, expired = 1, light = 2, ignite = 4, touching = 8;
	PackedInt32Array events;
	double *data = state.ptrw();
	int kept = 0;
	for (int i = 0; i < state.size() / stride; ++i) {
		auto *row = data + stride * i;
		const double x = row[0], z = row[1], radius = row[2];
		int flags = 0, puffs = 0;
		if ((row[3] -= dt) <= 0) {
			flags = expired;
		} else {
			if ((row[4] -= dt) <= 0) {
				row[4] = light_every;
				flags |= light;
			}
			if ((row[5] -= dt) <= 0) {
				row[5] = ignite_every;
				flags |= ignite;
			}
			const double dx = x - car_x, dz = z - car_z;
			if (std::sqrt(dx * dx + dz * dz) < radius + 0.6) flags |= touching;
			const double vx = x - cx, vz = z - cz, pad = radius + 3.0;
			if (!view_active || (std::abs(vx * ux + vz * uz) <= half_u + pad && std::abs(vx * uz - vz * ux) <= half_v + pad)) {
				row[6] += puff_rate * radius * radius * dt;
				if (row[6] >= 1.0) {
					puffs = int(std::floor(row[6]));
					row[6] -= puffs;
				}
			}
			if (kept != i) std::copy_n(row, stride, data + stride * kept);
			++kept;
		}
		if (flags || puffs) {
			events.push_back(i);
			events.push_back(flags);
			events.push_back(puffs);
		}
	}
	state.resize(kept * stride);
	return Array::make(state, events);
}

bool FastWorld::any_enemy_in_box(const Array &active, double x, double z, double half_extent) const {
	for (int i = 0; i < active.size(); ++i) {
		const auto *e = Object::cast_to<FastEnemy>(static_cast<Object *>(active[i]));
		if (e && std::abs(e->x - x) <= half_extent && std::abs(e->z - z) <= half_extent) return true;
	}
	return false;
}

void FastWorld::_bind_methods() {
	ClassDB::bind_method(D_METHOD("any_enemy_in_box", "active", "x", "z", "half_extent"), &FastWorld::any_enemy_in_box);
	ClassDB::bind_method(D_METHOD("step_ground_fires", "state", "dt", "light_every", "ignite_every", "puff_rate",
			"car_x", "car_z", "view_active", "cx", "cz", "ux", "uz", "half_u", "half_v"), &FastWorld::step_ground_fires);
	ClassDB::bind_method(D_METHOD("lava_raiders", "active", "highest", "skin", "slag"), &FastWorld::lava_raiders);
	ClassDB::bind_method(D_METHOD("lava_drops", "drops", "highest"), &FastWorld::lava_drops);
	ClassDB::bind_method(D_METHOD("nearest_path_sample", "z", "x0", "step", "gx", "gz"), &FastWorld::nearest_path_sample);
	ClassDB::bind_method(D_METHOD("cached_lava_depth", "x", "z", "level", "cells", "shape"), &FastWorld::cached_lava_depth);
	ClassDB::bind_method(D_METHOD("patch_at", "x", "z", "circles"), &FastWorld::patch_at);
	ClassDB::bind_method(D_METHOD("path_coords_grid", "path_z", "path_s", "path_x0", "step", "gx0", "gz0", "cell", "side", "reach"), &FastWorld::path_coords_grid);
	ClassDB::bind_method(D_METHOD("build_ground_arrays", "base_ix", "base_iz", "side", "cell_size", "path_corners", "field", "has_field"), &FastWorld::build_ground_arrays);
	ClassDB::bind_method(D_METHOD("build_collider_grid", "chunk_col_data", "dyn_cols", "grid_origin_x", "grid_origin_z", "grid_cells", "cell_size"), &FastWorld::build_collider_grid);
	ClassDB::bind_method(D_METHOD("pack_visible_scenery", "chunk_transforms", "chunk_offsets", "chunk_counts", "visible_chunks", "multimesh_rid"), &FastWorld::pack_visible_scenery);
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
