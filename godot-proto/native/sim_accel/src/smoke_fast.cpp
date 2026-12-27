#include "smoke_fast.h"

#include <godot_cpp/core/class_db.hpp>

using namespace godot;
using namespace sim_fast;

namespace {
constexpr double VAPOR_SPREAD_DELAY = 0.035;
constexpr double VAPOR_SPREAD_REACH = 2.4;
constexpr double STATIC_SPREAD_DELAY = 0.025;
constexpr double STATIC_SPREAD_REACH = 2.6;
constexpr double STATIC_SURGE_COOLDOWN = 0.55;

constexpr double OIL_SETTLE_SECONDS = 0.22;
constexpr double OIL_MAX_RADIUS = 3.1;
constexpr double OIL_GROWTH_TIME_CAP = 0.85;
constexpr double OIL_AIR_DRAG = 7.5;
constexpr double OIL_SINK_SPEED = -7.5;
constexpr double OIL_SLICK_HEIGHT = 0.14;
constexpr double OIL_SPREAD_DELAY = 0.055;
constexpr double OIL_SPREAD_REACH = 2.1;
constexpr double OIL_BURN_LIFE = 5.2;
constexpr double OIL_FLAME_INTERVAL = 0.34;
constexpr int OIL_FLAME_HEADROOM = 260;

constexpr double MAX_RADIUS = 8.0;
constexpr double SQUASH_RADIUS = 4.5;
constexpr double AIR_DRAG = 2.2;
constexpr double JET_DRAG = 0.35;
constexpr double HEAT_FADE_SECONDS = 1.5;
constexpr double HOT_RISE_SPEED = 2.4;
constexpr double COOL_RISE_SPEED = 0.3;
constexpr double LOFT_MIN = 0.6;
constexpr double LOFT_SPREAD = 0.9;
constexpr double CEILING_HEIGHT = 10.0;
constexpr double GROUND_HUG = 0.55;
constexpr double WAKE_PULL = 4.0;
constexpr double WAKE_CARRY = 0.6;
constexpr double WAKE_LEAD = 2.0;
constexpr double WAKE_HALF_WIDTH = 1.8;
constexpr double WAKE_FLARE = 0.22;
constexpr double WAKE_INFLOW = 0.25;
constexpr double BOW_PUSH = 0.35;
constexpr double WAKE_UPWASH = 0.08;
constexpr double WAKE_CHURN = 3.0;
constexpr double VIGOR_FADE_SECONDS = 1.8;
constexpr double VIGOR_MAX = 1.6;
constexpr double BILLOW_WAVENUMBER = 0.85;
constexpr double BILLOW_HEIGHT_WAVENUMBER = 0.57;
constexpr double BILLOW_ROLL = BILLOW_HEIGHT_WAVENUMBER / BILLOW_WAVENUMBER;
constexpr double BILLOW_CALM = 0.45;
constexpr double BILLOW_GAIN = 2.6;
constexpr double EDDY_WAVENUMBER = 2.2;
constexpr double EDDY_SHEAR = 1.3;
constexpr double EDDY_CALM = 0.2;
constexpr double EDDY_GAIN = 1.8;
constexpr double WAVE_SCALE = static_cast<double>(FastSmoke::WAVE_SIZE) / kTau;
constexpr double DILUTION_EXPONENT = 0.8;
constexpr int FLOOR_REFRESH_MASK = 3;
constexpr int REACH_REFRESH_MASK = 31;
constexpr double NOISE_RISE = 0.35;
constexpr double VIEW_SLACK = 3.0;
} // namespace

FastSmoke::FastSmoke() {
	for (int i = 0; i < WAVE_SIZE; ++i) {
		wave[i] = static_cast<float>(std::sin((static_cast<double>(i) / static_cast<double>(WAVE_SIZE)) * kTau));
	}
	for (int i = 0; i < GRID_SPAN * GRID_SPAN; ++i) {
		grid_head[i] = -1;
	}
	for (int i = 0; i < TOTAL_KINDS; ++i) {
		kind_turbulence[i] = 1.0f;
	}
}

void FastSmoke::setup(const RID &p_dense_mm, const RID &p_dust_mm) {
	dense_mm.init(p_dense_mm, MAX_DENSE, true, true);
	dust_mm.init(p_dust_mm, MAX_DUST, true, true);
}

void FastSmoke::set_dense_shadow_multimesh(const RID &shadow_mm) {
	if (dense_shadow.rid == shadow_mm) return;
	dense_shadow.begin();
	dense_shadow.commit();
	if (!shadow_mm.is_valid()) {
		// Keep the buffer for sunrise. An empty RID skips packing and upload.
		dense_shadow.rid = RID();
		return;
	}
	dense_shadow.begin_for(shadow_mm, true, true);
	dense_shadow.commit();
}

void FastSmoke::set_dense_lod_multimesh(const RID &lod_mm, float threshold) {
	dense_lod.begin();
	dense_lod.commit();
	dense_lod.begin_for(lod_mm, true, true);
	dense_lod.commit();
	lod_radius_threshold = threshold;
}

void FastSmoke::set_kind_tables(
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
) {
	const int n = p_colors.size() < TOTAL_KINDS ? p_colors.size() : TOTAL_KINDS;
	const Color *cols = p_colors.ptr();
	const float *glows = p_glows.ptr();
	const Color *scols = p_sec_colors.ptr();
	const float *smix = p_sec_mix.ptr();
	const uint8_t *cmode = p_color_mode.ptr();
	const int32_t *masks = p_mask.ptr();
	const float *sparks = p_spark_interval.ptr();
	const float *pulls = p_pull_force.ptr();
	const float *turbs = p_turbulence.ptr();
	const int32_t *afx = p_ambient_fx.ptr();
	const float *afxr = p_ambient_fx_rate.ptr();
	for (int i = 0; i < n; ++i) {
		look_r[i] = cols[i].r;
		look_g[i] = cols[i].g;
		look_b[i] = cols[i].b;
		look_a[i] = cols[i].a;
		look_glow[i] = glows[i];
		look_sec_r[i] = scols[i].r;
		look_sec_g[i] = scols[i].g;
		look_sec_b[i] = scols[i].b;
		look_sec_a[i] = scols[i].a;
		look_sec_mix[i] = smix[i];
		look_color_mode[i] = cmode[i];
		kind_mask[i] = masks[i];
		kind_spark_interval[i] = sparks[i];
		kind_pull_force[i] = pulls[i];
		kind_turbulence[i] = turbs[i];
		kind_ambient_fx[i] = afx[i];
		kind_ambient_fx_rate[i] = afxr[i];
	}
}

void FastSmoke::set_mix_flags(bool p_dry_lightning, bool p_black_ice, bool p_blister_cloud, bool p_pitch_pit) {
	mix_dry_lightning = p_dry_lightning;
	mix_black_ice = p_black_ice;
	mix_blister_cloud = p_blister_cloud;
	mix_pitch_pit = p_pitch_pit;
}

void FastSmoke::set_prewarm(bool p_active, const Vector3 &p_pos) {
	prewarm_active = p_active;
	prewarm_pos = p_pos;
}

void FastSmoke::set_view(bool p_active, double p_cx, double p_cz, double p_ux, double p_uz, double p_hu, double p_hv) {
	view.active = p_active;
	view.cx = p_cx;
	view.cz = p_cz;
	view.ux = p_ux;
	view.uz = p_uz;
	view.half_u = p_hu;
	view.half_v = p_hv;
}

void FastSmoke::clear() {
	count = 0;
	grid_reach = 0.0;
	dry_lightning_cd = 0.0;
	ambient_fx_cd = 0.0;
	oil_drop_cd = 0.0;
	burning_oil_count = 0;
	slick_count = 0;
	react_active_count = 0;
	vapor_blasts.clear();
	steam_flashes.clear();
	static_surges.clear();
	dry_lightning_bolts.clear();
	for (int i = 0; i < GRID_SPAN * GRID_SPAN; ++i) {
		grid_head[i] = -1;
	}
	dense_mm.begin();
	dense_mm.commit();
	dense_shadow.begin();
	dense_shadow.commit();
	dense_lod.begin();
	dense_lod.commit();
	dust_mm.begin();
	dust_mm.commit();
}

void FastSmoke::_refresh_oil_slope(int i, double x, double z) {
	const double front = FastTerrain::ground_height(x, z + 1.2);
	const double back = FastTerrain::ground_height(x, z - 1.2);
	const double right = FastTerrain::ground_height(x + 1.2, z);
	const double left = FastTerrain::ground_height(x - 1.2, z);
	slope_pitch[i] = static_cast<float>(-std::atan2(front - back, 2.4));
	slope_roll[i] = static_cast<float>(std::atan2(right - left, 2.4));
}

void FastSmoke::emit(int p_kind, double x, double y, double z, double p_vx, double p_vy, double p_vz,
		double p_radius, double p_growth, double p_life, double p_density, double p_heat) {
	int i = count;
	if (i >= MAX_PUFFS) {
		i = static_cast<int>(UtilityFunctions::randi() % MAX_PUFFS);
		// Adjust active counters when overwriting an existing slot.
		if (kind[i] == PUFF_BURNING_OIL) burning_oil_count--;
		if (is_slick(kind[i])) slick_count--;
		if (react_kind[i] != REACT_NONE) react_active_count--;
	} else {
		count++;
	}
	kind[i] = static_cast<uint8_t>(p_kind);
	if (p_kind == PUFF_BURNING_OIL) burning_oil_count++;
	if (is_slick(p_kind)) slick_count++;
	px[i] = static_cast<float>(x);
	py[i] = static_cast<float>(y);
	pz[i] = static_cast<float>(z);
	vx[i] = static_cast<float>(p_vx);
	vy[i] = static_cast<float>(p_vy);
	vz[i] = static_cast<float>(p_vz);
	age[i] = 0.0f;
	life[i] = static_cast<float>(p_life);
	start_radius[i] = static_cast<float>(p_radius);
	radius[i] = static_cast<float>(p_radius);
	growth[i] = static_cast<float>(p_growth);
	density[i] = static_cast<float>(p_density);
	strength[i] = 0.0f;
	const double r1 = UtilityFunctions::randf();
	heat[i] = static_cast<float>(p_heat * (LOFT_MIN + LOFT_SPREAD * r1 * r1));
	vigor[i] = static_cast<float>(mind(VIGOR_MAX, 0.35 + std::sqrt(p_vx * p_vx + p_vy * p_vy + p_vz * p_vz) * 0.12));
	floor_y[i] = static_cast<float>(FastTerrain::ground_height(x, z));
	const float sd = static_cast<float>(UtilityFunctions::randf());
	seed_arr[i] = sd;
	phase[i] = static_cast<uint8_t>(static_cast<int>(sd * 4096.0f) & 1);
	burn_age[i] = 0.0f;
	burn_spread[i] = 0;
	burn_fx[i] = static_cast<float>(UtilityFunctions::randf() * OIL_FLAME_INTERVAL);
	react_kind[i] = REACT_NONE;
	react_age[i] = 0.0f;
	if (is_slick(p_kind)) {
		_refresh_oil_slope(i, x, z);
	} else {
		slope_pitch[i] = 0.0f;
		slope_roll[i] = 0.0f;
	}
	if (p_kind < DAMAGING_KINDS) {
		const double max_r = is_slick(p_kind) ? OIL_MAX_RADIUS : MAX_RADIUS;
		grid_reach = maxd(grid_reach, mind(max_r, p_radius + maxd(0.0, p_growth) * std::sqrt(p_life)));
	}
}

void FastSmoke::_remove_at(int i) {
	if (kind[i] == PUFF_BURNING_OIL) burning_oil_count--;
	if (is_slick(kind[i])) slick_count--;
	if (react_kind[i] != REACT_NONE) react_active_count--;
	count--;
	const int last = count;
	if (i == last) {
		return;
	}
	px[i] = px[last];
	py[i] = py[last];
	pz[i] = pz[last];
	vx[i] = vx[last];
	vy[i] = vy[last];
	vz[i] = vz[last];
	age[i] = age[last];
	life[i] = life[last];
	start_radius[i] = start_radius[last];
	growth[i] = growth[last];
	radius[i] = radius[last];
	density[i] = density[last];
	strength[i] = strength[last];
	heat[i] = heat[last];
	vigor[i] = vigor[last];
	floor_y[i] = floor_y[last];
	seed_arr[i] = seed_arr[last];
	kind[i] = kind[last];
	phase[i] = phase[last];
	flow_x[i] = flow_x[last];
	flow_y[i] = flow_y[last];
	flow_z[i] = flow_z[last];
	burn_age[i] = burn_age[last];
	burn_spread[i] = burn_spread[last];
	burn_fx[i] = burn_fx[last];
	react_kind[i] = react_kind[last];
	react_age[i] = react_age[last];
	slope_pitch[i] = slope_pitch[last];
	slope_roll[i] = slope_roll[last];
}

Vector2i FastSmoke::update_smoke(double dt, double t, double car_x, double car_z,
		double car_vx, double car_vz, double car_fx, double car_fz,
		double fan_power, double fan_range) {
	frame++;
	const double prevailing_angle = t * 0.05;
	const double prevailing_x = std::cos(prevailing_angle) * 1.1;
	const double prevailing_z = std::sin(prevailing_angle) * 1.1;
	drift.x += static_cast<float>(prevailing_x * dt);
	drift.y += static_cast<float>(NOISE_RISE * dt);
	drift.z -= static_cast<float>(prevailing_z * dt);

	const double heat_keep = std::exp(-dt / HEAT_FADE_SECONDS);
	const double vigor_keep = std::exp(-dt / VIGOR_FADE_SECONDS);
	const double oil_drag = std::exp(-OIL_AIR_DRAG * dt);
	const double oil_sink_blend = 1.0 - std::exp(-12.0 * dt);

	const double car_speed = std::sqrt(car_vx * car_vx + car_vz * car_vz);
	const bool moving = car_speed > 0.5;
	const double travel_x = moving ? (car_vx / car_speed) : car_fx;
	const double travel_z = moving ? (car_vz / car_speed) : car_fz;
	const double wake_gate = clampd(car_speed / 6.0, 0.0, 1.0);
	const double wake_length = mind(12.0, 2.5 + car_speed * 0.4);
	const double wake_reach = wake_length + WAKE_LEAD;
	const double wake_reach_sq = wake_gate > 0.0 ? wake_reach * wake_reach : 0.0;
	const double fan_reach_sq = fan_power > 0.0 ? fan_range * fan_range : 0.0;
	const double near_sq = maxd(wake_reach_sq, fan_reach_sq);

	const double wind_p1_x = t * 0.25;
	const double wind_p1_z = -t * 0.21;
	const double wind_p2_x = -t * 0.6;
	const double wind_p2_z = t * 0.5;
	const double billow_px = t * 0.9;
	const double billow_pz = -t * 0.7;
	const double eddy_px = -t * 1.9;
	const double eddy_pz = t * 1.6;

	dense_mm.begin();
	dust_mm.begin();
	dense_shadow.begin();
	dense_lod.begin();
	const bool shadows = dense_shadow.rid.is_valid();
	const bool lod = dense_lod.rid.is_valid();
	constexpr double SHADOW_PAD = 3.0;
	float *dense_ptr = dense_mm.buf.ptrw();
	float *dust_ptr = dust_mm.buf.ptrw();
	int dense_count = 0;
	int dust_count = 0;

	const bool cull = view.active;
	const double view_cx = view.cx;
	const double view_cz = view.cz;
	const double view_ux = view.ux;
	const double view_uz = view.uz;
	const double view_half_u = view.half_u;
	const double view_half_v = view.half_v;

	int i = count - 1;
	while (i >= 0) {
		const double a = static_cast<double>(age[i]) + dt;
		const double lf = static_cast<double>(life[i]);
		if (a >= lf) {
			_remove_at(i);
			i--;
			continue;
		}
		age[i] = static_cast<float>(a);
		double x = static_cast<double>(px[i]);
		double z = static_cast<double>(pz[i]);
		double fl = static_cast<double>(floor_y[i]);
		const int k = kind[i];
		const bool is_oil = is_slick(k);
		const double h = static_cast<double>(py[i]) - fl;
		const double sr = static_cast<double>(start_radius[i]);
		const double gr = static_cast<double>(growth[i]);
		const double sqrt_a = std::sqrt(a);
		const double rad = is_oil
			? mind(OIL_MAX_RADIUS, sr + gr * mind(sqrt_a, OIL_GROWTH_TIME_CAP))
			: mind(MAX_RADIUS, sr + gr * sqrt_a);
		double vig = static_cast<double>(vigor[i]) * vigor_keep;
		const double warmth = static_cast<double>(heat[i]) * heat_keep;
		heat[i] = static_cast<float>(warmth);

		const bool visual = k >= DAMAGING_KINDS;
		bool coast = false;
		if (cull && visual) {
			const double reach = rad + h + VIEW_SLACK;
			const double vdx = x - view_cx;
			const double vdz = z - view_cz;
			const double u = std::abs(vdx * view_ux + vdz * view_uz);
			const double v = std::abs(vdx * view_uz - vdz * view_ux);
			coast = u > view_half_u + reach || v > view_half_v + reach;
			if (coast && (!shadows || k == PUFF_DUST || rad <= 0.65
					|| u > view_half_u + reach + SHADOW_PAD || v > view_half_v + reach + SHADOW_PAD)) {
				vigor[i] = static_cast<float>(vig);
				radius[i] = static_cast<float>(rad);
				px[i] = static_cast<float>(x + static_cast<double>(vx[i]) * dt);
				pz[i] = static_cast<float>(z + static_cast<double>(vz[i]) * dt);
				py[i] = static_cast<float>(mind(static_cast<double>(py[i]) + static_cast<double>(vy[i]) * dt, fl + CEILING_HEIGHT));
				i--;
				continue;
			}
		}

		double y;
		const double ph = rad / (1.0 + rad / SQUASH_RADIUS);
		double oil_settle = 0.0;
		if (coast) {
			// The extra shadow margin only changes drawing, never the puff trajectory.
			x += static_cast<double>(vx[i]) * dt;
			z += static_cast<double>(vz[i]) * dt;
			y = mind(static_cast<double>(py[i]) + static_cast<double>(vy[i]) * dt, fl + CEILING_HEIGHT);
			vigor[i] = static_cast<float>(vig);
		} else if (is_oil) {
			const double st = clampd(a / OIL_SETTLE_SECONDS, 0.0, 1.0);
			oil_settle = st * st * (3.0 - 2.0 * st);
			if (oil_settle < 0.999) {
				double pvx = static_cast<double>(vx[i]) * oil_drag;
				double pvz = static_cast<double>(vz[i]) * oil_drag;
				double pvy = lerpd(static_cast<double>(vy[i]), OIL_SINK_SPEED, oil_sink_blend);
				x += pvx * dt;
				z += pvz * dt;
				fl = FastTerrain::ground_height(x, z);
				floor_y[i] = static_cast<float>(fl);
				_refresh_oil_slope(i, x, z);
				y = static_cast<double>(py[i]) + pvy * dt;
				const double oil_rest = fl + lerpd(0.22, 0.07, oil_settle);
				if (y < oil_rest) {
					y = oil_rest;
					if (pvy < 0.0) pvy = 0.0;
				}
				vx[i] = static_cast<float>(pvx);
				vy[i] = static_cast<float>(pvy);
				vz[i] = static_cast<float>(pvz);
			} else {
				vx[i] = 0.0f;
				vy[i] = 0.0f;
				vz[i] = 0.0f;
				y = fl + 0.07;
			}
			vigor[i] = 0.0f;
		} else {
			const bool full = ((phase[i] + frame) & 1) == 0 || a <= dt * 2.0;
			double fdt = dt;
			if (visual && !full) {
				x += static_cast<double>(vx[i]) * dt;
				z += static_cast<double>(vz[i]) * dt;
				y = static_cast<double>(py[i]) + static_cast<double>(vy[i]) * dt;
				const double rest_c = fl + ph * GROUND_HUG;
				if (y < rest_c) {
					y = rest_c;
					if (vy[i] < 0.0f) vy[i] = 0.0f;
				}
				vigor[i] = static_cast<float>(vig);
			} else {
				if (visual && a > dt * 2.0) {
					fdt = dt * 2.0;
				}
				double fx_val, fy_val, fz_val;
				const double dx = x - car_x;
				const double dz = z - car_z;
				const double dist_sq = dx * dx + dz * dz;
				if (full) {
					const int a1 = static_cast<int>((x * 0.07 + wind_p1_x) * WAVE_SCALE);
					const int b1 = static_cast<int>((z * 0.07 + wind_p1_z) * WAVE_SCALE);
					const int a2 = static_cast<int>((x * 0.23 + wind_p2_x) * WAVE_SCALE);
					const int b2 = static_cast<int>((z * 0.23 + wind_p2_z) * WAVE_SCALE);
					fx_val = prevailing_x - wave[a1 & WAVE_MASK] * wave[b1 & WAVE_MASK] - 0.8 * wave[a2 & WAVE_MASK] * wave[b2 & WAVE_MASK];
					fz_val = prevailing_z - wave[(a1 + WAVE_QUARTER) & WAVE_MASK] * wave[(b1 + WAVE_QUARTER) & WAVE_MASK]
							- 0.8 * wave[(a2 + WAVE_QUARTER) & WAVE_MASK] * wave[(b2 + WAVE_QUARTER) & WAVE_MASK];

					const int a3 = static_cast<int>((x * BILLOW_WAVENUMBER + billow_px) * WAVE_SCALE);
					const int b3 = static_cast<int>((z * BILLOW_WAVENUMBER + billow_pz) * WAVE_SCALE);
					const int c3 = static_cast<int>(h * BILLOW_HEIGHT_WAVENUMBER * WAVE_SCALE);
					const double sin_a = wave[a3 & WAVE_MASK];
					const double cos_a = wave[(a3 + WAVE_QUARTER) & WAVE_MASK];
					const double sin_b = wave[b3 & WAVE_MASK];
					const double cos_b = wave[(b3 + WAVE_QUARTER) & WAVE_MASK];
					const double sin_c = wave[c3 & WAVE_MASK];
					const double cos_c = wave[(c3 + WAVE_QUARTER) & WAVE_MASK];
					const double turbulence = static_cast<double>(kind_turbulence[k]);
					const double billow = (BILLOW_CALM + BILLOW_GAIN * vig) * turbulence;
					fx_val += billow * (BILLOW_ROLL * cos_a * cos_c - sin_a * sin_b);
					fz_val += billow * (BILLOW_ROLL * sin_b * cos_c - cos_a * cos_b);
					fy_val = COOL_RISE_SPEED + HOT_RISE_SPEED * warmth + billow * (sin_a - cos_b) * sin_c;

					const int a4 = static_cast<int>((x * EDDY_WAVENUMBER + h * EDDY_SHEAR + eddy_px) * WAVE_SCALE);
					const int b4 = static_cast<int>((z * EDDY_WAVENUMBER + eddy_pz) * WAVE_SCALE);
					const double eddy = (EDDY_CALM + EDDY_GAIN * vig) / (1.0 + 0.35 * rad) * turbulence;
					fx_val -= eddy * wave[a4 & WAVE_MASK] * wave[b4 & WAVE_MASK];
					fz_val -= eddy * wave[(a4 + WAVE_QUARTER) & WAVE_MASK] * wave[(b4 + WAVE_QUARTER) & WAVE_MASK];
					if ((kind_ambient_fx[k] & FX_VORTEX_SWIRL) != 0 && kind_ambient_fx_rate[k] > 0.01f) {
						const double rate = static_cast<double>(kind_ambient_fx_rate[k]);
						const int ph_swirl = static_cast<int>((t * rate * 2.0 + static_cast<double>(seed_arr[i]) * kTau + h * 0.4) * WAVE_SCALE);
						const double swirl = mind(rate, 2.0);
						fx_val += swirl * wave[(ph_swirl + WAVE_QUARTER) & WAVE_MASK];
						fz_val += swirl * wave[ph_swirl & WAVE_MASK];
						if (dist_sq < 100.0) {
							const double local_swirl = 0.2 * swirl * (1.0 - dist_sq * 0.01);
							fx_val -= dz * local_swirl;
							fz_val += dx * local_swirl;
						}
					}
					flow_x[i] = static_cast<float>(fx_val);
					flow_y[i] = static_cast<float>(fy_val);
					flow_z[i] = static_cast<float>(fz_val);
				} else {
					fx_val = static_cast<double>(flow_x[i]);
					fy_val = static_cast<double>(flow_y[i]);
					fz_val = static_cast<double>(flow_z[i]);
				}

				double pvx = static_cast<double>(vx[i]);
				double pvy = static_cast<double>(vy[i]);
				double pvz = static_cast<double>(vz[i]);
				const double slip_x = fx_val - pvx;
				const double slip_y = fy_val - pvy;
				const double slip_z = fz_val - pvz;
				const double drag_step = (AIR_DRAG + JET_DRAG * std::sqrt(slip_x * slip_x + slip_y * slip_y + slip_z * slip_z)) * fdt;
				const double follow = drag_step / (1.0 + drag_step);
				pvx += slip_x * follow;
				pvy += slip_y * follow;
				pvz += slip_z * follow;

				if (dist_sq < near_sq) {
					if (dist_sq < wake_reach_sq) {
						const double behind = -(dx * travel_x + dz * travel_z);
						const double across = dx * travel_z - dz * travel_x;
						const double half_w = WAKE_HALF_WIDTH + (behind > 0.0 ? behind * WAKE_FLARE : 0.0);
						const double offset = across / half_w;
						const double core = 1.0 - offset * offset;
						const double taper = (behind < 0.0) ? (1.0 + behind / WAKE_LEAD) : (1.0 - behind / wake_length);
						if (core > 0.0 && taper > 0.0) {
							const double hold = wake_gate * core * taper;
							const double pull = mind(1.0, hold * WAKE_PULL * fdt);
							double side_coef = 0.0;
							if (behind < 0.0) {
								side_coef = BOW_PUSH * (across >= 0.0 ? 1.0 : -1.0);
							} else if (behind > 1.0) {
								side_coef = -WAKE_INFLOW * offset;
							}
							const double sideways = side_coef * car_speed * pull;
							pvx += (car_vx * WAKE_CARRY - pvx) * pull + travel_z * sideways;
							pvz += (car_vz * WAKE_CARRY - pvz) * pull - travel_x * sideways;
							pvy += car_speed * WAKE_UPWASH * pull;
							vig = mind(VIGOR_MAX, vig + hold * WAKE_CHURN * fdt);
						}
					}
					if (dist_sq < fan_reach_sq && dist_sq > 0.01) {
						const double dist = std::sqrt(dist_sq);
						const double behind = clampd(0.3 - (dx * car_fx + dz * car_fz) / dist, 0.0, 1.0);
						const double push = fan_power * (1.0 - dist / fan_range) * (0.4 + 0.6 * behind) * fdt;
						pvx += (dx / dist) * push;
						pvz += (dz / dist) * push;
					}
				}

				x += pvx * dt;
				z += pvz * dt;
				if (((i + (visual ? (frame >> 1) : frame)) & (visual ? 1 : FLOOR_REFRESH_MASK)) == 0) {
					fl = FastTerrain::ground_height(x, z);
					floor_y[i] = static_cast<float>(fl);
				}
				y = static_cast<double>(py[i]) + pvy * dt;
				const double ceiling = fl + CEILING_HEIGHT;
				if (y > ceiling) {
					pvy -= (y - ceiling) * 3.0 * fdt;
				}
				const double rest = fl + ph * GROUND_HUG;
				if (y < rest) {
					y = rest;
					if (pvy < 0.0) pvy = 0.0;
				}
				vx[i] = static_cast<float>(pvx);
				vy[i] = static_cast<float>(pvy);
				vz[i] = static_cast<float>(pvz);
				vigor[i] = static_cast<float>(vig);
			}
		}

		const double life_frac = a / lf;
		const double fade_in = clampd(a / 0.12, 0.0, 1.0);
		const double fade_start = is_oil ? 0.74 : 0.5;
		const double f_t = clampd((life_frac - fade_start) / (1.0 - fade_start), 0.0, 1.0);
		const double fade_out = 1.0 - f_t * f_t * (3.0 - 2.0 * f_t);
		const double dilution = std::pow(sr / rad, is_oil ? 0.35 : DILUTION_EXPONENT);
		const double str_val = static_cast<double>(density[i]) * dilution * fade_in * fade_out;

		strength[i] = static_cast<float>(str_val);
		radius[i] = static_cast<float>(rad);
		px[i] = static_cast<float>(x);
		py[i] = static_cast<float>(y);
		pz[i] = static_cast<float>(z);

		bool shadow_only = false;
		if (cull) {
			const double reach = rad + (y - fl) + VIEW_SLACK;
			const double vdx = x - view_cx;
			const double vdz = z - view_cz;
			const double u = std::abs(vdx * view_ux + vdz * view_uz);
			const double v = std::abs(vdx * view_uz - vdz * view_ux);
			shadow_only = u > view_half_u + reach || v > view_half_v + reach;
			if (shadow_only && (!shadows || k == PUFF_DUST || rad <= 0.65
					|| u > view_half_u + reach + SHADOW_PAD || v > view_half_v + reach + SHADOW_PAD)) {
				i--;
				continue;
			}
		}

		if (k == PUFF_DUST) {
			if (dust_count < MAX_DUST && str_val > 0.02) {
				const float rx = static_cast<float>(rad * 0.85);
				const float ry = static_cast<float>(ph * 0.65);
				float *dst = dust_ptr + static_cast<size_t>(dust_count) * 20;
				dst[0] = rx;   dst[1] = 0.0f; dst[2] = 0.0f; dst[3] = static_cast<float>(x);
				dst[4] = 0.0f; dst[5] = ry;   dst[6] = 0.0f; dst[7] = static_cast<float>(y);
				dst[8] = 0.0f; dst[9] = 0.0f; dst[10] = rx;  dst[11] = static_cast<float>(-z);
				dst[12] = look_r[k]; dst[13] = look_g[k]; dst[14] = look_b[k]; dst[15] = look_a[k];
				dst[16] = static_cast<float>(mind(0.42, str_val * 0.9));
				dst[17] = 0.0f; dst[18] = 0.0f; dst[19] = 1.0f;
				dust_count++;
			}
		} else {
			if ((shadow_only || dense_count + dense_lod.count < MAX_DENSE) && str_val > 0.015) {
				const double vis = clampd(str_val * 2.4, 0.0, 1.0);
				const double s_vis = std::sqrt(vis);
				const float sd = seed_arr[i];
				const double yaw = static_cast<double>(sd) * kTau;
				const float c_y = static_cast<float>(std::cos(yaw));
				const float s_y = static_cast<float>(std::sin(yaw));
				const bool low = !shadow_only && lod && rad < lod_radius_threshold && dense_lod.count < dense_lod.capacity;
				float shadow_data[20];
				float *dst = shadow_only ? shadow_data : low ? dense_lod.alloc_slot()
						: dense_ptr + static_cast<size_t>(dense_count++) * 20;
				if (is_oil) {
					const float rx = static_cast<float>(rad * lerpd(0.72, 1.12, oil_settle) * s_vis);
					const float ry = static_cast<float>(lerpd(0.28, OIL_SLICK_HEIGHT, oil_settle) * s_vis);
					const Basis disc(
						Vector3(c_y * rx, 0.0f, s_y * rx),
						Vector3(0.0f, ry, 0.0f),
						Vector3(-s_y * rx, 0.0f, c_y * rx)
					);
					const Basis slope_b = Basis::from_euler(
						Vector3(static_cast<float>(-slope_pitch[i] * oil_settle), 0.0f, static_cast<float>(slope_roll[i] * oil_settle)),
						EulerOrder::EULER_ORDER_YXZ
					);
					const Basis b = slope_b * disc;
					dst[0] = b.rows[0][0]; dst[1] = b.rows[0][1]; dst[2] = b.rows[0][2]; dst[3] = static_cast<float>(x);
					dst[4] = b.rows[1][0]; dst[5] = b.rows[1][1]; dst[6] = b.rows[1][2]; dst[7] = static_cast<float>(y);
					dst[8] = b.rows[2][0]; dst[9] = b.rows[2][1]; dst[10] = b.rows[2][2]; dst[11] = static_cast<float>(-z);
					dst[12] = look_r[k]; dst[13] = look_g[k]; dst[14] = look_b[k]; dst[15] = look_a[k];
					const float glow_v = (k == PUFF_BURNING_OIL || k == PUFF_BLACK_ICE)
						? static_cast<float>(look_glow[k] * (1.0 - life_frac * 0.25))
						: 0.0f;
					const float slick_code = static_cast<float>(1.0 - (0.76 + 0.23 * oil_settle));
					dst[16] = glow_v; dst[17] = static_cast<float>(life_frac); dst[18] = sd; dst[19] = slick_code;
				} else {
					const float rx = static_cast<float>(rad * 0.92 * s_vis);
					const float ry = static_cast<float>(ph * 0.96 * s_vis);
					dst[0] = c_y * rx; dst[1] = 0.0f; dst[2] = -s_y * rx; dst[3] = static_cast<float>(x);
					dst[4] = 0.0f;     dst[5] = ry;   dst[6] = 0.0f;      dst[7] = static_cast<float>(y);
					dst[8] = s_y * rx; dst[9] = 0.0f; dst[10] = c_y * rx; dst[11] = static_cast<float>(-z);
					float pr = look_r[k], pg = look_g[k], pb = look_b[k], pa = look_a[k];
					const float sm = look_sec_mix[k];
					if (sm > 0.001f) {
						const uint8_t cm = look_color_mode[k];
						float mix_t = 0.0f;
						if (cm == COLOR_MODE_AGE_FADE) {
							mix_t = clampf(static_cast<float>(life_frac) * sm, 0.0f, 1.0f);
						} else if (cm == COLOR_MODE_SWIRL) {
							const float sw = 0.5f + 0.5f * std::sin(sd * static_cast<float>(kTau * 3.0) + static_cast<float>(life_frac) * 4.0f);
							mix_t = sw * sm;
						}
						if (mix_t > 0.0f) {
							pr = lerpf(pr, look_sec_r[k], mix_t);
							pg = lerpf(pg, look_sec_g[k], mix_t);
							pb = lerpf(pb, look_sec_b[k], mix_t);
							pa = lerpf(pa, look_sec_a[k], mix_t);
						}
					}
					dst[12] = pr; dst[13] = pg; dst[14] = pb; dst[15] = pa;
					dst[16] = static_cast<float>(look_glow[k] * (1.0 - life_frac));
					dst[17] = static_cast<float>(life_frac);
					dst[18] = sd;
					dst[19] = 1.0f;
				}
				if (shadows && rad > 0.65 && dst[15] > 0.25f) {
					if (float *slot = dense_shadow.alloc_slot()) std::memcpy(slot, dst, 20 * sizeof(float));
				}
			}
		}
		i--;
	}

	if ((frame & REACH_REFRESH_MASK) == 0) {
		_refresh_grid_reach();
	}
	_rebuild_grid(car_x, car_z);
	if (burning_oil_count > 0) {
		_propagate_burning_oil(dt);
	}
	_propagate_reactions(dt);

	if (prewarm_active) {
		if (dense_count == 0) {
			float *dst = dense_ptr;
			dst[0] = 0.001f; dst[1] = 0; dst[2] = 0; dst[3] = prewarm_pos.x;
			dst[4] = 0; dst[5] = 0.001f; dst[6] = 0; dst[7] = prewarm_pos.y;
			dst[8] = 0; dst[9] = 0; dst[10] = 0.001f; dst[11] = prewarm_pos.z;
			dst[12] = look_r[PUFF_FIRE]; dst[13] = look_g[PUFF_FIRE]; dst[14] = look_b[PUFF_FIRE]; dst[15] = look_a[PUFF_FIRE];
			dst[16] = 0.0f; dst[17] = 1.0f; dst[18] = 0.0f; dst[19] = 1.0f;
			dense_count = 1;
		}
		if (dust_count == 0) {
			float *dst = dust_ptr;
			dst[0] = 0.001f; dst[1] = 0; dst[2] = 0; dst[3] = prewarm_pos.x;
			dst[4] = 0; dst[5] = 0.001f; dst[6] = 0; dst[7] = prewarm_pos.y;
			dst[8] = 0; dst[9] = 0; dst[10] = 0.001f; dst[11] = prewarm_pos.z;
			dst[12] = 1.0f; dst[13] = 1.0f; dst[14] = 1.0f; dst[15] = 0.0f;
			dst[16] = 0.0f; dst[17] = 0.0f; dst[18] = 0.0f; dst[19] = 1.0f;
			dust_count = 1;
		}
	}

	dense_mm.count = dense_count;
	dust_mm.count = dust_count;
	dense_mm.commit();
	dust_mm.commit();
	if (shadows) dense_shadow.commit();
	if (lod) dense_lod.commit();
	return Vector2i(dense_count, dust_count);
}

void FastSmoke::sample_fast(double x, double z, FastSmokeSample &out, double stir_vx, double stir_vz, double stir_gain) {
	for (int c = 0; c < COMP_COUNT; ++c) {
		out.by_comp[c] = 0.0;
	}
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
	double pull_w = 0.0;

	const double reach = grid_reach;
	int min_x = static_cast<int>(std::floor((x - reach) * (1.0 / GRID_CELL))) - grid_origin_x;
	int max_x = static_cast<int>(std::floor((x + reach) * (1.0 / GRID_CELL))) - grid_origin_x;
	int min_z = static_cast<int>(std::floor((z - reach) * (1.0 / GRID_CELL))) - grid_origin_z;
	int max_z = static_cast<int>(std::floor((z + reach) * (1.0 / GRID_CELL))) - grid_origin_z;
	if (min_x < 0) min_x = 0;
	if (max_x >= GRID_SPAN) max_x = GRID_SPAN - 1;
	if (min_z < 0) min_z = 0;
	if (max_z >= GRID_SPAN) max_z = GRID_SPAN - 1;

	for (int gz = min_z; gz <= max_z; ++gz) {
		const int row = gz * GRID_SPAN;
		for (int gx = min_x; gx <= max_x; ++gx) {
			int idx = grid_head[row + gx];
			while (idx >= 0) {
				const double dx = static_cast<double>(px[idx]) - x;
				const double dz = static_cast<double>(pz[idx]) - z;
				const double r = static_cast<double>(radius[idx]);
				const double r_sq = r * r;
				const double dist_sq = dx * dx + dz * dz;
				if (dist_sq < r_sq) {
					const double contribution = static_cast<double>(strength[idx]) * (1.0 - dist_sq / r_sq);
					const int k = kind[idx];
					if (k < SMOKE_DAMAGE_KINDS) {
						total += contribution;
						int cm = kind_mask[k];
						while (cm != 0) {
							const int c = __builtin_ctz(static_cast<unsigned>(cm));
							out.by_comp[c] += contribution;
							cm &= cm - 1;
						}
						if (k == PUFF_STEAM) {
							steam += contribution;
						}
						if (contribution > dominant_strength && k != PUFF_WHITE) {
							dominant_strength = contribution;
							dominant_kind = k;
						}
						const double pf = static_cast<double>(kind_pull_force[k]);
						if (pf > 0.0 && dist_sq > 0.04) {
							const double inv_d = 1.0 / std::sqrt(dist_sq);
							const double w = contribution * pf;
							pull_x += dx * inv_d * w;
							pull_z += dz * inv_d * w;
							pull_w += contribution;
						}
						if (stir_gain > 0.0) {
							const double dvx = stir_vx - static_cast<double>(vx[idx]);
							const double dvz = stir_vz - static_cast<double>(vz[idx]);
							const double churn = std::sqrt(dvx * dvx + dvz * dvz) * stir_gain;
							vx[idx] = static_cast<float>(static_cast<double>(vx[idx]) + dvx * stir_gain);
							vz[idx] = static_cast<float>(static_cast<double>(vz[idx]) + dvz * stir_gain);
							vigor[idx] = static_cast<float>(mind(VIGOR_MAX, static_cast<double>(vigor[idx]) + churn * 0.12));
						}
					} else if (k == PUFF_OIL) {
						oil += contribution;
					} else if (k == PUFF_BURNING_OIL) {
						burning_oil += contribution;
					} else if (k == PUFF_BLACK_ICE) {
						black_ice += contribution;
					} else if (k == PUFF_PITCH) {
						pitch += contribution;
					}
				}
				idx = grid_next[idx];
			}
		}
	}

	out.total = total;
	out.oil = oil;
	out.burning_oil = burning_oil;
	out.black_ice = black_ice;
	out.pitch = pitch;
	out.steam = steam;
	out.dominant_kind = dominant_kind;
	out.dominant_strength = dominant_strength;
	if (pull_w > 0.01) {
		out.pull_x = pull_x / pull_w;
		out.pull_z = pull_z / pull_w;
	} else {
		out.pull_x = 0.0;
		out.pull_z = 0.0;
	}
}

PackedFloat64Array FastSmoke::sample_to_packed(double x, double z, double stir_vx, double stir_vz, double stir_gain) {
	FastSmokeSample s;
	sample_fast(x, z, s, stir_vx, stir_vz, stir_gain);
	PackedFloat64Array out;
	out.resize(19);
	double *p = out.ptrw();
	p[0] = s.total;
	p[1] = s.oil;
	p[2] = s.burning_oil;
	p[3] = s.black_ice;
	p[4] = s.pitch;
	p[5] = s.steam;
	p[6] = static_cast<double>(s.dominant_kind);
	p[7] = s.dominant_strength;
	p[8] = s.pull_x;
	p[9] = s.pull_z;
	for (int c = 0; c < COMP_COUNT; ++c) {
		p[10 + c] = s.by_comp[c];
	}
	return out;
}

double FastSmoke::sample_density(double x, double z) const {
	double total = 0.0;
	const double reach = grid_reach;
	int min_x = static_cast<int>(std::floor((x - reach) * (1.0 / GRID_CELL))) - grid_origin_x;
	int max_x = static_cast<int>(std::floor((x + reach) * (1.0 / GRID_CELL))) - grid_origin_x;
	int min_z = static_cast<int>(std::floor((z - reach) * (1.0 / GRID_CELL))) - grid_origin_z;
	int max_z = static_cast<int>(std::floor((z + reach) * (1.0 / GRID_CELL))) - grid_origin_z;
	if (min_x < 0) min_x = 0;
	if (max_x >= GRID_SPAN) max_x = GRID_SPAN - 1;
	if (min_z < 0) min_z = 0;
	if (max_z >= GRID_SPAN) max_z = GRID_SPAN - 1;
	for (int gz = min_z; gz <= max_z; ++gz) {
		const int row = gz * GRID_SPAN;
		for (int gx = min_x; gx <= max_x; ++gx) {
			int idx = grid_head[row + gx];
			while (idx >= 0) {
				if (kind[idx] < SMOKE_DAMAGE_KINDS) {
					const double dx = static_cast<double>(px[idx]) - x;
					const double dz = static_cast<double>(pz[idx]) - z;
					const double r = static_cast<double>(radius[idx]);
					const double r_sq = r * r;
					const double dist_sq = dx * dx + dz * dz;
					if (dist_sq < r_sq) {
						total += static_cast<double>(strength[idx]) * (1.0 - dist_sq / r_sq);
					}
				}
				idx = grid_next[idx];
			}
		}
	}
	return total;
}

double FastSmoke::obscuration_along_ray(double x0, double z0, double x1, double z1) const {
	const double dx = x1 - x0;
	const double dz = z1 - z0;
	const double dist = std::sqrt(dx * dx + dz * dz);
	if (dist < 0.01) {
		return sample_density(x0, z0);
	}
	int steps = static_cast<int>(std::ceil(dist / 2.5));
	if (steps < 2) steps = 2;
	if (steps > 12) steps = 12;
	double peak = 0.0;
	double accum = 0.0;
	for (int i = 0; i <= steps; ++i) {
		const double t = static_cast<double>(i) / static_cast<double>(steps);
		const double d = sample_density(x0 + dx * t, z0 + dz * t);
		if (d > peak) peak = d;
		accum += d;
	}
	return maxd(peak, accum / static_cast<double>(steps + 1) * 1.6);
}

void FastSmoke::shockwave(double x, double z, double reach, double spd) {
	const double reach_sq = reach * reach;
	const double inv_reach = 1.0 / reach;
	const float settle_cut = static_cast<float>(OIL_SETTLE_SECONDS * 0.6);
	// The damage grid omits visual puffs and emissions since the last tick.
	// Reject on X before touching the other arrays, including for overwritten slots.
	for (int i = 0; i < count; ++i) {
		const double dx = static_cast<double>(px[i]) - x;
		const double dx_sq = dx * dx;
		if (dx_sq > reach_sq) continue;
		const double dz = static_cast<double>(pz[i]) - z;
		const double dist_sq = dx_sq + dz * dz;
		if (dist_sq > reach_sq || dist_sq < 0.01 || (is_slick(kind[i]) && age[i] >= settle_cut)) {
			continue;
		}
		const double dist = std::sqrt(dist_sq);
		const double kick = spd * (1.0 - dist * inv_reach);
		const double inv_d = kick / dist;
		vx[i] = static_cast<float>(static_cast<double>(vx[i]) + dx * inv_d);
		vz[i] = static_cast<float>(static_cast<double>(vz[i]) + dz * inv_d);
		vy[i] = static_cast<float>(static_cast<double>(vy[i]) + kick * 0.25);
		vigor[i] = static_cast<float>(VIGOR_MAX);
	}
}

void FastSmoke::_append_spaced(PackedVector2Array &arr, double x, double z, double min_dist) {
	const double min_sq = min_dist * min_dist;
	const int n = arr.size();
	const Vector2 *pts = arr.ptr();
	for (int i = 0; i < n; ++i) {
		const double dx = static_cast<double>(pts[i].x) - x;
		const double dz = static_cast<double>(pts[i].y) - z;
		if (dx * dx + dz * dz < min_sq) {
			return;
		}
	}
	arr.append(Vector2(static_cast<float>(x), static_cast<float>(z)));
}

void FastSmoke::_ignite_puff(int idx, bool from_pitch) {
	if (kind[idx] != PUFF_BURNING_OIL) {
		if (!is_slick(kind[idx])) slick_count++;
		kind[idx] = PUFF_BURNING_OIL;
		burning_oil_count++;
	}
	burn_age[idx] = 0.0f;
	burn_spread[idx] = 0;
	burn_fx[idx] = static_cast<float>(UtilityFunctions::randf_range(0.02, 0.12));
	const double burn_mult = from_pitch ? 1.35 : 1.0;
	life[idx] = static_cast<float>(maxd(static_cast<double>(life[idx]),
		static_cast<double>(age[idx]) + OIL_BURN_LIFE * burn_mult * UtilityFunctions::randf_range(0.88, 1.12)));
}

void FastSmoke::_flash_to_steam(int idx) {
	if (kind[idx] == PUFF_BURNING_OIL) burning_oil_count--;
	if (is_slick(kind[idx])) slick_count--;
	kind[idx] = PUFF_STEAM;
	start_radius[idx] = static_cast<float>(mind(MAX_RADIUS * 0.75, static_cast<double>(radius[idx]) * 1.45));
	growth[idx] = static_cast<float>(maxd(static_cast<double>(growth[idx]), 2.2));
	density[idx] = static_cast<float>(mind(1.4, static_cast<double>(density[idx]) * 1.35));
	life[idx] = static_cast<float>(maxd(static_cast<double>(life[idx]), static_cast<double>(age[idx]) + 3.4));
	vy[idx] = static_cast<float>(maxd(static_cast<double>(vy[idx]), 2.6));
	grid_reach = maxd(grid_reach, mind(MAX_RADIUS, static_cast<double>(start_radius[idx]) + static_cast<double>(growth[idx]) * std::sqrt(static_cast<double>(life[idx]))));
	_append_spaced(steam_flashes, static_cast<double>(px[idx]), static_cast<double>(pz[idx]), 3.2);
}

int FastSmoke::trigger_heat_at(double x, double z, double reach_pad, bool allow_vapor, bool allow_steam, bool allow_oil) {
	int ignited = 0;
	const double search = grid_reach + reach_pad;
	int min_x = static_cast<int>(std::floor((x - search) * (1.0 / GRID_CELL))) - grid_origin_x;
	int max_x = static_cast<int>(std::floor((x + search) * (1.0 / GRID_CELL))) - grid_origin_x;
	int min_z = static_cast<int>(std::floor((z - search) * (1.0 / GRID_CELL))) - grid_origin_z;
	int max_z = static_cast<int>(std::floor((z + search) * (1.0 / GRID_CELL))) - grid_origin_z;
	if (min_x < 0) min_x = 0;
	if (max_x >= GRID_SPAN) max_x = GRID_SPAN - 1;
	if (min_z < 0) min_z = 0;
	if (max_z >= GRID_SPAN) max_z = GRID_SPAN - 1;
	for (int gz = min_z; gz <= max_z; ++gz) {
		const int row = gz * GRID_SPAN;
		for (int gx = min_x; gx <= max_x; ++gx) {
			int idx = grid_head[row + gx];
			while (idx >= 0) {
				const int k = kind[idx];
				if (allow_oil && (k == PUFF_OIL || k == PUFF_PITCH)) {
					const double dx = static_cast<double>(px[idx]) - x;
					const double dz = static_cast<double>(pz[idx]) - z;
					const double r = static_cast<double>(radius[idx]) + reach_pad;
					if (dx * dx + dz * dz <= r * r) {
						_ignite_puff(idx, k == PUFF_PITCH);
						ignited++;
					}
				} else if (allow_vapor && (kind_mask[k] & BIT_VAPOR) != 0 && react_kind[idx] == REACT_NONE) {
					const double dx = static_cast<double>(px[idx]) - x;
					const double dz = static_cast<double>(pz[idx]) - z;
					const double r = static_cast<double>(radius[idx]) + reach_pad;
					if (dx * dx + dz * dz <= r * r) {
						react_kind[idx] = REACT_VAPOR_POP;
						react_age[idx] = 0.0f;
						react_active_count++;
					}
				} else if (allow_steam && (kind_mask[k] & BIT_COOLANT) != 0) {
					const double dx = static_cast<double>(px[idx]) - x;
					const double dz = static_cast<double>(pz[idx]) - z;
					const double r = static_cast<double>(radius[idx]) + reach_pad;
					if (dx * dx + dz * dz <= r * r) {
						_flash_to_steam(idx);
					}
				}
				idx = grid_next[idx];
			}
		}
	}
	return ignited;
}

int FastSmoke::trigger_arc_at(double x, double z, double reach_pad, bool allow_conduit, bool allow_spark_oil) {
	int oil_ignited = 0;
	const double search = grid_reach + reach_pad;
	int min_x = static_cast<int>(std::floor((x - search) * (1.0 / GRID_CELL))) - grid_origin_x;
	int max_x = static_cast<int>(std::floor((x + search) * (1.0 / GRID_CELL))) - grid_origin_x;
	int min_z = static_cast<int>(std::floor((z - search) * (1.0 / GRID_CELL))) - grid_origin_z;
	int max_z = static_cast<int>(std::floor((z + search) * (1.0 / GRID_CELL))) - grid_origin_z;
	if (min_x < 0) min_x = 0;
	if (max_x >= GRID_SPAN) max_x = GRID_SPAN - 1;
	if (min_z < 0) min_z = 0;
	if (max_z >= GRID_SPAN) max_z = GRID_SPAN - 1;
	for (int gz = min_z; gz <= max_z; ++gz) {
		const int row = gz * GRID_SPAN;
		for (int gx = min_x; gx <= max_x; ++gx) {
			int idx = grid_head[row + gx];
			while (idx >= 0) {
				const int k = kind[idx];
				if (allow_conduit && (kind_mask[k] & BIT_STATIC) != 0 && react_kind[idx] == REACT_NONE) {
					const double dx = static_cast<double>(px[idx]) - x;
					const double dz = static_cast<double>(pz[idx]) - z;
					const double r = static_cast<double>(radius[idx]) + reach_pad;
					if (dx * dx + dz * dz <= r * r) {
						react_kind[idx] = REACT_STATIC_SURGE;
						react_age[idx] = 0.0f;
						react_active_count++;
					}
				} else if (allow_spark_oil && (k == PUFF_OIL || k == PUFF_PITCH)) {
					const double dx = static_cast<double>(px[idx]) - x;
					const double dz = static_cast<double>(pz[idx]) - z;
					const double r = static_cast<double>(radius[idx]) + reach_pad;
					if (dx * dx + dz * dz <= r * r) {
						_ignite_puff(idx, k == PUFF_PITCH);
						oil_ignited++;
					}
				}
				idx = grid_next[idx];
			}
		}
	}
	return oil_ignited;
}

Vector3 FastSmoke::find_nearest_oil(double x, double z, double max_range) const {
	if (slick_count <= 0) {
		return Vector3(0.0f, 0.0f, -1.0f);
	}
	double best_sq = max_range * max_range;
	double best_x = 0.0;
	double best_z = 0.0;
	bool found = false;
	const double search = max_range + grid_reach;
	int min_x = static_cast<int>(std::floor((x - search) * (1.0 / GRID_CELL))) - grid_origin_x;
	int max_x = static_cast<int>(std::floor((x + search) * (1.0 / GRID_CELL))) - grid_origin_x;
	int min_z = static_cast<int>(std::floor((z - search) * (1.0 / GRID_CELL))) - grid_origin_z;
	int max_z = static_cast<int>(std::floor((z + search) * (1.0 / GRID_CELL))) - grid_origin_z;
	if (min_x < 0) min_x = 0;
	if (max_x >= GRID_SPAN) max_x = GRID_SPAN - 1;
	if (min_z < 0) min_z = 0;
	if (max_z >= GRID_SPAN) max_z = GRID_SPAN - 1;
	for (int gz = min_z; gz <= max_z; ++gz) {
		const int row = gz * GRID_SPAN;
		for (int gx = min_x; gx <= max_x; ++gx) {
			int idx = grid_head[row + gx];
			while (idx >= 0) {
				if ((kind[idx] == PUFF_OIL || kind[idx] == PUFF_PITCH) && strength[idx] > 0.12f) {
					const double dx = static_cast<double>(px[idx]) - x;
					const double dz = static_cast<double>(pz[idx]) - z;
					const double d_sq = dx * dx + dz * dz;
					if (d_sq < best_sq) {
						best_sq = d_sq;
						best_x = static_cast<double>(px[idx]);
						best_z = static_cast<double>(pz[idx]);
						found = true;
					}
				}
				idx = grid_next[idx];
			}
		}
	}
	if (found) {
		return Vector3(static_cast<float>(best_x), static_cast<float>(best_z), static_cast<float>(best_sq));
	}
	return Vector3(0.0f, 0.0f, -1.0f);
}

void FastSmoke::_propagate_burning_oil(double dt) {
	const int n = count;
	for (int i = 0; i < n; ++i) {
		if (kind[i] != PUFF_BURNING_OIL) {
			continue;
		}
		const double ba = static_cast<double>(burn_age[i]) + dt;
		burn_age[i] = static_cast<float>(ba);
		if (burn_spread[i] == 0 && ba >= OIL_SPREAD_DELAY) {
			burn_spread[i] = 1;
			const double x = static_cast<double>(px[i]);
			const double z = static_cast<double>(pz[i]);
			const double r_self = static_cast<double>(radius[i]);
			const double search = r_self + OIL_SPREAD_REACH + grid_reach;
			int min_x = static_cast<int>(std::floor((x - search) * (1.0 / GRID_CELL))) - grid_origin_x;
			int max_x = static_cast<int>(std::floor((x + search) * (1.0 / GRID_CELL))) - grid_origin_x;
			int min_z = static_cast<int>(std::floor((z - search) * (1.0 / GRID_CELL))) - grid_origin_z;
			int max_z = static_cast<int>(std::floor((z + search) * (1.0 / GRID_CELL))) - grid_origin_z;
			if (min_x < 0) min_x = 0;
			if (max_x >= GRID_SPAN) max_x = GRID_SPAN - 1;
			if (min_z < 0) min_z = 0;
			if (max_z >= GRID_SPAN) max_z = GRID_SPAN - 1;
			for (int gz = min_z; gz <= max_z; ++gz) {
				const int row = gz * GRID_SPAN;
				for (int gx = min_x; gx <= max_x; ++gx) {
					int j = grid_head[row + gx];
					while (j >= 0) {
						if (kind[j] == PUFF_OIL || kind[j] == PUFF_PITCH) {
							const double dx = static_cast<double>(px[j]) - x;
							const double dz = static_cast<double>(pz[j]) - z;
							const double bridge = r_self + static_cast<double>(radius[j]) + OIL_SPREAD_REACH;
							if (dx * dx + dz * dz <= bridge * bridge) {
								_ignite_puff(j, kind[j] == PUFF_PITCH);
							}
						}
						j = grid_next[j];
					}
				}
			}
		}

		burn_fx[i] -= static_cast<float>(dt);
		if (burn_fx[i] <= 0.0f) {
			burn_fx[i] = static_cast<float>(OIL_FLAME_INTERVAL * UtilityFunctions::randf_range(0.75, 1.35));
			if (count < MAX_PUFFS - OIL_FLAME_HEADROOM && view.in_view(static_cast<double>(px[i]), static_cast<double>(pz[i]), static_cast<double>(radius[i]) + 3.0)) {
				const double fx_x = static_cast<double>(px[i]) + rand_signed(static_cast<double>(radius[i]) * 0.45);
				const double fx_z = static_cast<double>(pz[i]) + rand_signed(static_cast<double>(radius[i]) * 0.45);
				const bool soot = UtilityFunctions::randf() < 0.22;
				emit(
					soot ? PUFF_SOOT : PUFF_FIRE,
					fx_x, static_cast<double>(floor_y[i]) + 0.35, fx_z,
					rand_signed(1.2),
					soot ? UtilityFunctions::randf_range(3.2, 5.8) : UtilityFunctions::randf_range(2.6, 5.2),
					rand_signed(1.2),
					soot ? UtilityFunctions::randf_range(0.5, 0.9) : UtilityFunctions::randf_range(0.45, 0.85),
					soot ? 1.6 : 1.35,
					soot ? UtilityFunctions::randf_range(0.7, 1.25) : UtilityFunctions::randf_range(0.32, 0.58),
					soot ? 0.6 : 0.85,
					soot ? 1.6 : 2.4
				);
			}
		}
	}
}

void FastSmoke::_emit_ambient_fx(int i, int flags, double rate) {
	int choices[5];
	int n = 0;
	static const int kAll[5] = {FX_CINDERS, FX_SPARKS, FX_SOOT, FX_FROST_MIST, FX_OIL_DROPLETS};
	for (int f = 0; f < 5; ++f) {
		if (flags & kAll[f]) {
			choices[n++] = kAll[f];
		}
	}
	if (n == 0) return;
	const int fx = choices[static_cast<int>(UtilityFunctions::randi_range(0, n - 1))];
	if (fx == FX_OIL_DROPLETS && (oil_drop_cd > 0.0 || static_cast<double>(py[i]) - static_cast<double>(floor_y[i]) >= 3.5)) {
		return;
	}
	const double x = static_cast<double>(px[i]) + rand_signed(static_cast<double>(radius[i]) * 0.55);
	const double z = static_cast<double>(pz[i]) + rand_signed(static_cast<double>(radius[i]) * 0.55);
	switch (fx) {
		case FX_CINDERS:
			emit(PUFF_FIRE, x, static_cast<double>(py[i]), z, rand_signed(1.4), UtilityFunctions::randf_range(3.5, 5.5),
				rand_signed(1.4), 0.24, 0.42, 0.52, 0.9, 2.2);
			break;
		case FX_SPARKS:
			emit(PUFF_SPARK, x, static_cast<double>(py[i]) + 0.3, z, rand_signed(3.0), UtilityFunctions::randf_range(2.5, 4.5),
				rand_signed(3.0), 0.32, 0.85, 0.26, 1.0, 1.2);
			break;
		case FX_SOOT:
			emit(PUFF_SOOT, x, static_cast<double>(py[i]), z, rand_signed(1.2), UtilityFunctions::randf_range(2.0, 3.8),
				rand_signed(1.2), 0.48, 0.95, 1.15, 0.65, 1.4);
			break;
		case FX_FROST_MIST:
			emit(PUFF_MIST, x, static_cast<double>(floor_y[i]) + 0.35, z, rand_signed(1.6), 0.15,
				rand_signed(1.6), 0.6, 1.15, 1.3, 0.55, 0.0);
			break;
		case FX_OIL_DROPLETS:
			oil_drop_cd = maxd(0.25, 0.7 / rate);
			emit(PUFF_PITCH, x, static_cast<double>(py[i]), z, rand_signed(0.6), -4.0,
				rand_signed(0.6), 0.65, 0.45, 2.6, 0.85, 0.0);
			break;
	}
}

void FastSmoke::_propagate_reactions(double dt) {
	dry_lightning_cd = maxd(0.0, dry_lightning_cd - dt);
	ambient_fx_cd = maxd(0.0, ambient_fx_cd - dt);
	oil_drop_cd = maxd(0.0, oil_drop_cd - dt);
	const int n = count;
	const int phase_slice = frame & 3;
	const bool check_oil_mix = (mix_black_ice || mix_pitch_pit) && slick_count > 0;
	for (int i = 0; i < n; ++i) {
		const uint8_t rk = react_kind[i];
		if (rk != REACT_NONE) {
			if (rk == REACT_VAPOR_POP) {
				const double ra = static_cast<double>(react_age[i]) + dt;
				react_age[i] = static_cast<float>(ra);
				if (ra >= VAPOR_SPREAD_DELAY) {
					const double x = static_cast<double>(px[i]);
					const double z = static_cast<double>(pz[i]);
					const double r_self = static_cast<double>(radius[i]);
					const double search = r_self + VAPOR_SPREAD_REACH + grid_reach;
					int min_x = static_cast<int>(std::floor((x - search) * (1.0 / GRID_CELL))) - grid_origin_x;
					int max_x = static_cast<int>(std::floor((x + search) * (1.0 / GRID_CELL))) - grid_origin_x;
					int min_z = static_cast<int>(std::floor((z - search) * (1.0 / GRID_CELL))) - grid_origin_z;
					int max_z = static_cast<int>(std::floor((z + search) * (1.0 / GRID_CELL))) - grid_origin_z;
					if (min_x < 0) min_x = 0;
					if (max_x >= GRID_SPAN) max_x = GRID_SPAN - 1;
					if (min_z < 0) min_z = 0;
					if (max_z >= GRID_SPAN) max_z = GRID_SPAN - 1;
					for (int gz = min_z; gz <= max_z; ++gz) {
						const int row = gz * GRID_SPAN;
						for (int gx = min_x; gx <= max_x; ++gx) {
							int j = grid_head[row + gx];
							while (j >= 0) {
								if ((kind_mask[kind[j]] & BIT_VAPOR) != 0 && react_kind[j] == REACT_NONE) {
									const double dx = static_cast<double>(px[j]) - x;
									const double dz = static_cast<double>(pz[j]) - z;
									const double bridge = r_self + static_cast<double>(radius[j]) + VAPOR_SPREAD_REACH;
									if (dx * dx + dz * dz <= bridge * bridge) {
										react_kind[j] = REACT_VAPOR_POP;
										react_age[j] = 0.0f;
										react_active_count++;
									}
								}
								j = grid_next[j];
							}
						}
					}
					_append_spaced(vapor_blasts, x, z, 2.8);
					if (count < MAX_PUFFS - 60 && view.in_view(x, z, r_self + 3.0)) {
						emit(
							PUFF_FIRE, x, static_cast<double>(py[i]) + 0.3, z,
							rand_signed(2.0), UtilityFunctions::randf_range(3.0, 5.5), rand_signed(2.0),
							maxd(0.8, r_self * 0.65), 2.2, 0.35, 1.0, 2.5
						);
					}
					react_kind[i] = REACT_NONE;
					react_active_count--;
					age[i] = life[i];
				}
			} else if (rk == REACT_STATIC_SURGE) {
				const double ra = static_cast<double>(react_age[i]) + dt;
				react_age[i] = static_cast<float>(ra);
				if (ra >= STATIC_SPREAD_DELAY) {
					const double x = static_cast<double>(px[i]);
					const double z = static_cast<double>(pz[i]);
					const double r_self = static_cast<double>(radius[i]);
					const double search = r_self + STATIC_SPREAD_REACH + grid_reach;
					int min_x = static_cast<int>(std::floor((x - search) * (1.0 / GRID_CELL))) - grid_origin_x;
					int max_x = static_cast<int>(std::floor((x + search) * (1.0 / GRID_CELL))) - grid_origin_x;
					int min_z = static_cast<int>(std::floor((z - search) * (1.0 / GRID_CELL))) - grid_origin_z;
					int max_z = static_cast<int>(std::floor((z + search) * (1.0 / GRID_CELL))) - grid_origin_z;
					if (min_x < 0) min_x = 0;
					if (max_x >= GRID_SPAN) max_x = GRID_SPAN - 1;
					if (min_z < 0) min_z = 0;
					if (max_z >= GRID_SPAN) max_z = GRID_SPAN - 1;
					for (int gz = min_z; gz <= max_z; ++gz) {
						const int row = gz * GRID_SPAN;
						for (int gx = min_x; gx <= max_x; ++gx) {
							int j = grid_head[row + gx];
							while (j >= 0) {
								if ((kind_mask[kind[j]] & BIT_STATIC) != 0 && react_kind[j] == REACT_NONE) {
									const double dx = static_cast<double>(px[j]) - x;
									const double dz = static_cast<double>(pz[j]) - z;
									const double bridge = r_self + static_cast<double>(radius[j]) + STATIC_SPREAD_REACH;
									if (dx * dx + dz * dz <= bridge * bridge) {
										react_kind[j] = REACT_STATIC_SURGE;
										react_age[j] = 0.0f;
										react_active_count++;
									}
								} else if (kind[j] == PUFF_OIL || kind[j] == PUFF_PITCH) {
									const double dx = static_cast<double>(px[j]) - x;
									const double dz = static_cast<double>(pz[j]) - z;
									const double bridge = r_self + static_cast<double>(radius[j]) + 1.2;
									if (dx * dx + dz * dz <= bridge * bridge) {
										_ignite_puff(j, kind[j] == PUFF_PITCH);
									}
								}
								j = grid_next[j];
							}
						}
					}
					_append_spaced(static_surges, x, z, 3.0);
					if (count < MAX_PUFFS - 60 && view.in_view(x, z, r_self + 3.0)) {
						emit(
							PUFF_SPARK, x, static_cast<double>(py[i]) + 0.4, z,
							rand_signed(2.5), UtilityFunctions::randf_range(2.2, 4.4), rand_signed(2.5),
							0.55, 1.4, 0.24, 1.0, 1.2
						);
					}
					react_kind[i] = REACT_SURGE_COOLDOWN;
					react_age[i] = 0.0f;
				}
			} else if (rk == REACT_SURGE_COOLDOWN) {
				const double ra = static_cast<double>(react_age[i]) + dt;
				react_age[i] = static_cast<float>(ra);
				if (ra >= STATIC_SURGE_COOLDOWN) {
					react_kind[i] = REACT_NONE;
					react_active_count--;
				}
			}
		}

		if ((i & 3) != phase_slice) {
			continue;
		}
		const int k = kind[i];
		const float spark_int = kind_spark_interval[k];
		if (spark_int > 0.0f && dry_lightning_cd <= 0.0 && strength[i] > 0.18f) {
			dry_lightning_cd = static_cast<double>(spark_int);
			_append_spaced(dry_lightning_bolts, static_cast<double>(px[i]), static_cast<double>(pz[i]), 3.5);
			if (count < MAX_PUFFS - 60 && view.in_view(static_cast<double>(px[i]), static_cast<double>(pz[i]), static_cast<double>(radius[i]) + 3.0)) {
				emit(
					PUFF_SPARK, static_cast<double>(px[i]), static_cast<double>(py[i]) + 0.5, static_cast<double>(pz[i]),
					rand_signed(2.0), UtilityFunctions::randf_range(2.5, 4.5), rand_signed(2.0),
					0.65, 1.5, 0.26, 1.0, 1.2
				);
			}
		}
		if (k < SMOKE_DAMAGE_KINDS) {
			const int afx = kind_ambient_fx[k];
			const double afx_rate = static_cast<double>(kind_ambient_fx_rate[k]);
			if ((afx & ~FX_VORTEX_SWIRL) != 0 && afx_rate > 0.01 && ambient_fx_cd <= 0.0
					&& strength[i] > 0.18f && count < MAX_PUFFS - 140
					&& view.in_view(static_cast<double>(px[i]), static_cast<double>(pz[i]), static_cast<double>(radius[i]) + 3.0)) {
				ambient_fx_cd = maxd(0.035, 0.16 / afx_rate);
				_emit_ambient_fx(i, afx, afx_rate);
			}
		}
		if (!check_oil_mix || k != PUFF_OIL) {
			continue;
		}
		const int gx = static_cast<int>(std::floor(static_cast<double>(px[i]) * (1.0 / GRID_CELL))) - grid_origin_x;
		const int gz = static_cast<int>(std::floor(static_cast<double>(pz[i]) * (1.0 / GRID_CELL))) - grid_origin_z;
		if (gx < 0 || gz < 0 || gx >= GRID_SPAN || gz >= GRID_SPAN) {
			continue;
		}
		int j = grid_head[gz * GRID_SPAN + gx];
		while (j >= 0) {
			if (j != i) {
				const int kj_mask = kind_mask[kind[j]];
				if (mix_black_ice && (kj_mask & BIT_COOLANT) != 0) {
					const double dx = static_cast<double>(px[j]) - static_cast<double>(px[i]);
					const double dz = static_cast<double>(pz[j]) - static_cast<double>(pz[i]);
					const double r = static_cast<double>(radius[i]) + static_cast<double>(radius[j]);
					if (dx * dx + dz * dz <= r * r) {
						kind[i] = PUFF_BLACK_ICE;
						life[i] = static_cast<float>(maxd(static_cast<double>(life[i]), static_cast<double>(age[i]) + 6.5));
						break;
					}
				} else if (mix_pitch_pit && (kj_mask & BIT_RESIN) != 0) {
					const double dx = static_cast<double>(px[j]) - static_cast<double>(px[i]);
					const double dz = static_cast<double>(pz[j]) - static_cast<double>(pz[i]);
					const double r = static_cast<double>(radius[i]) + static_cast<double>(radius[j]);
					if (dx * dx + dz * dz <= r * r) {
						kind[i] = PUFF_PITCH;
						life[i] = static_cast<float>(maxd(static_cast<double>(life[i]), static_cast<double>(age[i]) + 8.5));
						break;
					}
				}
			}
			j = grid_next[j];
		}
	}
}

void FastSmoke::_refresh_grid_reach() {
	double reach = 0.0;
	for (int i = 0; i < count; ++i) {
		if (kind[i] < DAMAGING_KINDS) {
			reach = maxd(reach, mind(MAX_RADIUS, static_cast<double>(start_radius[i]) + maxd(0.0, static_cast<double>(growth[i])) * std::sqrt(static_cast<double>(life[i]))));
		}
	}
	grid_reach = reach;
}

void FastSmoke::_rebuild_grid(double center_x, double center_z) {
	std::memset(grid_head, -1, sizeof(grid_head));
	grid_origin_x = static_cast<int>(std::floor(center_x * (1.0 / GRID_CELL))) - GRID_HALF;
	grid_origin_z = static_cast<int>(std::floor(center_z * (1.0 / GRID_CELL))) - GRID_HALF;
	for (int i = 0; i < count; ++i) {
		if (kind[i] >= DAMAGING_KINDS) {
			continue;
		}
		const int gx = static_cast<int>(std::floor(static_cast<double>(px[i]) * (1.0 / GRID_CELL))) - grid_origin_x;
		const int gz = static_cast<int>(std::floor(static_cast<double>(pz[i]) * (1.0 / GRID_CELL))) - grid_origin_z;
		if (gx < 0 || gz < 0 || gx >= GRID_SPAN || gz >= GRID_SPAN) {
			continue;
		}
		const int cell = gz * GRID_SPAN + gx;
		grid_next[i] = grid_head[cell];
		grid_head[cell] = i;
	}
}

PackedFloat32Array FastSmoke::get_px_array() const {
	PackedFloat32Array arr;
	arr.resize(count);
	if (count > 0) std::memcpy(arr.ptrw(), px, sizeof(float) * static_cast<size_t>(count));
	return arr;
}

PackedFloat32Array FastSmoke::get_py_array() const {
	PackedFloat32Array arr;
	arr.resize(count);
	if (count > 0) std::memcpy(arr.ptrw(), py, sizeof(float) * static_cast<size_t>(count));
	return arr;
}

PackedFloat32Array FastSmoke::get_pz_array() const {
	PackedFloat32Array arr;
	arr.resize(count);
	if (count > 0) std::memcpy(arr.ptrw(), pz, sizeof(float) * static_cast<size_t>(count));
	return arr;
}

PackedByteArray FastSmoke::get_kind_array() const {
	PackedByteArray arr;
	arr.resize(count);
	if (count > 0) std::memcpy(arr.ptrw(), kind, static_cast<size_t>(count));
	return arr;
}

PackedFloat32Array FastSmoke::get_start_radius_array() const {
	PackedFloat32Array arr;
	arr.resize(count);
	if (count > 0) std::memcpy(arr.ptrw(), start_radius, sizeof(float) * static_cast<size_t>(count));
	return arr;
}

PackedFloat32Array FastSmoke::get_density_array() const {
	PackedFloat32Array arr;
	arr.resize(count);
	if (count > 0) std::memcpy(arr.ptrw(), density, sizeof(float) * static_cast<size_t>(count));
	return arr;
}

PackedVector2Array FastSmoke::drain_vapor_blasts() {
	PackedVector2Array out = vapor_blasts;
	vapor_blasts.clear();
	return out;
}

PackedVector2Array FastSmoke::drain_steam_flashes() {
	PackedVector2Array out = steam_flashes;
	steam_flashes.clear();
	return out;
}

PackedVector2Array FastSmoke::drain_static_surges() {
	PackedVector2Array out = static_surges;
	static_surges.clear();
	return out;
}

PackedVector2Array FastSmoke::drain_dry_lightning_bolts() {
	PackedVector2Array out = dry_lightning_bolts;
	dry_lightning_bolts.clear();
	return out;
}

void FastSmoke::emit_fireball_puffs(double x, double y, double z, double radius) {
	for (int i = 0; i < 9; ++i) {
		const double px0 = x + rand_signed(radius * 0.5);
		const double pz0 = z + rand_signed(radius * 0.5);
		const double vx0 = rand_signed(7.0);
		const double vy0 = UtilityFunctions::randf_range(2.0, 7.0);
		const double vz0 = rand_signed(7.0);
		const double r0 = UtilityFunctions::randf_range(1.0, 1.8);
		const double l0 = UtilityFunctions::randf_range(0.4, 0.8);
		emit(PUFF_FIRE, px0, y, pz0, vx0, vy0, vz0, r0, 3.0, l0, 0.9, 2.5);
	}
	for (int i = 0; i < 4; ++i) {
		const double px0 = x + rand_signed(radius * 0.3);
		const double pz0 = z + rand_signed(radius * 0.3);
		const double vx0 = rand_signed(2.0);
		const double vy0 = UtilityFunctions::randf_range(5.0, 9.0);
		const double vz0 = rand_signed(2.0);
		const double r0 = UtilityFunctions::randf_range(1.0, 1.5);
		const double l0 = UtilityFunctions::randf_range(1.4, 2.2);
		emit(PUFF_SOOT, px0, y + 1.0, pz0, vx0, vy0, vz0, r0, 2.2, l0, 0.85, 2.5);
	}
}

void FastSmoke::emit_kill_puffs(double x, double y, double z, double evx, double evz, double radius, int puff_count) {
	for (int i = 0; i < puff_count; ++i) {
		const int pk = (i % 3 == 0) ? PUFF_FIRE : PUFF_SOOT;
		const double px0 = x + rand_signed(radius);
		const double pz0 = z + rand_signed(radius);
		const double vx0 = evx * 0.3 + rand_signed(3.0);
		const double vy0 = UtilityFunctions::randf_range(2.0, 5.0);
		const double vz0 = evz * 0.3 + rand_signed(3.0);
		const double r0 = UtilityFunctions::randf_range(0.6, 1.1) * (0.7 + radius * 0.3);
		const double l0 = UtilityFunctions::randf_range(0.9, 1.8);
		emit(pk, px0, y, pz0, vx0, vy0, vz0, r0, 1.6, l0, 0.85, 2.0);
	}
}

void FastSmoke::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_dense_shadow_multimesh", "shadow_mm"), &FastSmoke::set_dense_shadow_multimesh);
	ClassDB::bind_method(D_METHOD("set_dense_lod_multimesh", "lod_mm", "lod_radius_threshold"), &FastSmoke::set_dense_lod_multimesh);
	ClassDB::bind_method(D_METHOD("setup", "dense_mm", "dust_mm"), &FastSmoke::setup);
	ClassDB::bind_method(D_METHOD("set_kind_tables", "colors", "glows", "sec_colors", "sec_mix", "color_mode", "mask", "spark_interval", "pull_force", "turbulence", "ambient_fx", "ambient_fx_rate"), &FastSmoke::set_kind_tables);
	ClassDB::bind_method(D_METHOD("set_mix_flags", "dry_lightning", "black_ice", "blister_cloud", "pitch_pit"), &FastSmoke::set_mix_flags);
	ClassDB::bind_method(D_METHOD("set_prewarm", "active", "pos"), &FastSmoke::set_prewarm);
	ClassDB::bind_method(D_METHOD("set_view", "active", "cx", "cz", "ux", "uz", "hu", "hv"), &FastSmoke::set_view);
	ClassDB::bind_method(D_METHOD("clear"), &FastSmoke::clear);
	ClassDB::bind_method(D_METHOD("emit", "kind", "x", "y", "z", "vx", "vy", "vz", "radius", "growth", "life", "density", "heat"), &FastSmoke::emit);
	ClassDB::bind_method(D_METHOD("emit_fireball_puffs", "x", "y", "z", "radius"), &FastSmoke::emit_fireball_puffs);
	ClassDB::bind_method(D_METHOD("emit_kill_puffs", "x", "y", "z", "vx", "vz", "radius", "puff_count"), &FastSmoke::emit_kill_puffs);
	ClassDB::bind_method(D_METHOD("update_smoke", "dt", "t", "car_x", "car_z", "car_vx", "car_vz", "car_fx", "car_fz", "fan_power", "fan_range"), &FastSmoke::update_smoke);
	ClassDB::bind_method(D_METHOD("sample_to_packed", "x", "z", "stir_vx", "stir_vz", "stir_gain"), &FastSmoke::sample_to_packed);
	ClassDB::bind_method(D_METHOD("sample_density", "x", "z"), &FastSmoke::sample_density);
	ClassDB::bind_method(D_METHOD("obscuration_along_ray", "x0", "z0", "x1", "z1"), &FastSmoke::obscuration_along_ray);
	ClassDB::bind_method(D_METHOD("shockwave", "x", "z", "reach", "spd"), &FastSmoke::shockwave);
	ClassDB::bind_method(D_METHOD("trigger_heat_at", "x", "z", "reach_pad", "allow_vapor", "allow_steam", "allow_oil"), &FastSmoke::trigger_heat_at);
	ClassDB::bind_method(D_METHOD("trigger_arc_at", "x", "z", "reach_pad", "allow_conduit", "allow_spark_oil"), &FastSmoke::trigger_arc_at);
	ClassDB::bind_method(D_METHOD("find_nearest_oil", "x", "z", "max_range"), &FastSmoke::find_nearest_oil);
	ClassDB::bind_method(D_METHOD("get_count"), &FastSmoke::get_count);
	ClassDB::bind_method(D_METHOD("get_drift"), &FastSmoke::get_drift);
	ClassDB::bind_method(D_METHOD("has_reactions"), &FastSmoke::has_reactions);
	ClassDB::bind_method(D_METHOD("get_px_array"), &FastSmoke::get_px_array);
	ClassDB::bind_method(D_METHOD("get_py_array"), &FastSmoke::get_py_array);
	ClassDB::bind_method(D_METHOD("get_pz_array"), &FastSmoke::get_pz_array);
	ClassDB::bind_method(D_METHOD("get_kind_array"), &FastSmoke::get_kind_array);
	ClassDB::bind_method(D_METHOD("get_start_radius_array"), &FastSmoke::get_start_radius_array);
	ClassDB::bind_method(D_METHOD("get_density_array"), &FastSmoke::get_density_array);
	ClassDB::bind_method(D_METHOD("drain_vapor_blasts"), &FastSmoke::drain_vapor_blasts);
	ClassDB::bind_method(D_METHOD("drain_steam_flashes"), &FastSmoke::drain_steam_flashes);
	ClassDB::bind_method(D_METHOD("drain_static_surges"), &FastSmoke::drain_static_surges);
	ClassDB::bind_method(D_METHOD("drain_dry_lightning_bolts"), &FastSmoke::drain_dry_lightning_bolts);
}
