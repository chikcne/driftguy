#pragma once

#include <cmath>
#include <cstdint>
#include <cstring>

#include <godot_cpp/classes/rendering_server.hpp>
#include <godot_cpp/variant/basis.hpp>
#include <godot_cpp/variant/color.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/rid.hpp>
#include <godot_cpp/variant/transform3d.hpp>
#include <godot_cpp/variant/utility_functions.hpp>
#include <godot_cpp/variant/vector3.hpp>

namespace sim_fast {

constexpr double kPi = 3.14159265358979323846;
constexpr double kTau = 6.28318530717958647692;
constexpr double kHalfPi = 1.57079632679489661923;

// SimMath.hash2 uses unsigned 32-bit wraparound at each mix.
inline double hash2(uint32_t a, uint32_t b) {
	uint32_t h = a * 374761393u + b * 668265263u;
	h = (h ^ (h >> 13)) * 1274126177u;
	return (h ^ (h >> 16)) / 4294967296.0;
}

inline double clampd(double v, double lo, double hi) {
	return v < lo ? lo : (v > hi ? hi : v);
}

inline float clampf(float v, float lo, float hi) {
	return v < lo ? lo : (v > hi ? hi : v);
}

inline double mind(double a, double b) { return a < b ? a : b; }
inline double maxd(double a, double b) { return a > b ? a : b; }
inline float minf(float a, float b) { return a < b ? a : b; }
inline float maxf(float a, float b) { return a > b ? a : b; }

// Script operators round each product before adding. Preserve native FMA
// for regular vehicles, which have always used the C++ steering path.
struct SteeringMath {
	bool scripted;
	double operator()(double a, double b, double c) const {
		if (scripted) {
			volatile double product = a * b;
			return product + c;
		}
		return a * b + c;
	}
};

inline double lerpd(double a, double b, double t) { return a + (b - a) * t; }
inline float lerpf(float a, float b, float t) { return a + (b - a) * t; }

inline double smoothstep_d(double e0, double e1, double v) {
	double t = clampd((v - e0) / (e1 - e0), 0.0, 1.0);
	return t * t * (3.0 - 2.0 * t);
}

inline double wrap_angle(double angle) {
	double wrapped = std::fmod(angle + kPi, kTau);
	if (wrapped < 0.0) {
		wrapped += kTau;
	}
	return wrapped - kPi;
}

inline double damp(double from_val, double to_val, double rate, double dt) {
	return lerpd(from_val, to_val, 1.0 - std::exp(-rate * dt));
}

inline double move_toward_d(double current, double target, double max_delta) {
	double d = target - current;
	if (std::abs(d) <= max_delta) {
		return target;
	}
	return current + (d > 0.0 ? max_delta : -max_delta);
}

inline double sign_d(double v) {
	return v > 0.0 ? 1.0 : (v < 0.0 ? -1.0 : 0.0);
}

inline double rand_signed(double magnitude) {
	return (godot::UtilityFunctions::randf() * 2.0 - 1.0) * magnitude;
}

// ---------------------------------------------------------------------------
// Exact 1:1 port of DesertTerrain (128x128 direct-mapped double cache).
// ---------------------------------------------------------------------------
class FastTerrain {
public:
	static constexpr double CELL_SIZE = 4.0;
	static constexpr int CACHE_BITS = 7;
	static constexpr int CACHE_MASK = (1 << CACHE_BITS) - 1;
	static constexpr int CACHE_STRIDE = 5;
	static constexpr double CACHE_KEY_SCALE = 131072.0;
	static constexpr int CACHE_LEN = (1 << (CACHE_BITS * 2)) * CACHE_STRIDE;

	static double *cache_data() {
		static double cells[CACHE_LEN];
		static bool initialized = false;
		if (!initialized) {
			initialized = true;
			const double nan_val = std::nan("");
			for (int i = 0; i < CACHE_LEN; ++i) {
				cells[i] = nan_val;
			}
		}
		return cells;
	}

	static inline double vertex_height(int ix, int iz) {
		const double x = static_cast<double>(ix) * CELL_SIZE;
		const double z = static_cast<double>(iz) * CELL_SIZE;
		return 2.2 * std::sin(x * 0.021 + 1.3) * std::cos(z * 0.017 - 0.4)
			+ 1.5 * std::sin((x + z) * 0.011 + 2.1)
			+ 0.6 * std::sin(x * 0.063 - z * 0.047)
			+ 0.22 * std::sin(x * 0.21 + z * 0.17);
	}

	static inline double ground_height(double x, double z) {
		const double gx = x * (1.0 / CELL_SIZE);
		const double gz = z * (1.0 / CELL_SIZE);
		const double fx = std::floor(gx);
		const double fz = std::floor(gz);
		const int ix = static_cast<int>(fx);
		const int iz = static_cast<int>(fz);
		double *cells = cache_data();
		const int o = ((ix & CACHE_MASK) | ((iz & CACHE_MASK) << CACHE_BITS)) * CACHE_STRIDE;
		const double key = fx * CACHE_KEY_SCALE + fz;
		if (cells[o] != key) {
			cells[o] = key;
			cells[o + 1] = vertex_height(ix, iz);
			cells[o + 2] = vertex_height(ix + 1, iz);
			cells[o + 3] = vertex_height(ix, iz + 1);
			cells[o + 4] = vertex_height(ix + 1, iz + 1);
		}
		const double tx = gx - fx;
		const double tz = gz - fz;
		const double h00 = cells[o + 1];
		const double h11 = cells[o + 4];
		if (tx >= tz) {
			const double h10 = cells[o + 2];
			return h00 + (h10 - h00) * tx + (h11 - h10) * tz;
		}
		const double h01 = cells[o + 3];
		return h00 + (h11 - h01) * tx + (h01 - h00) * tz;
	}

	static inline void sample_slope(double x, double z, double heading, double half_length, double half_width,
			double &out_h, double &out_pitch, double &out_roll) {
		const double fx = std::sin(heading);
		const double fz = std::cos(heading);
		const double front = ground_height(x + fx * half_length, z + fz * half_length);
		const double back = ground_height(x - fx * half_length, z - fz * half_length);
		const double right = ground_height(x + fz * half_width, z - fx * half_width);
		const double left = ground_height(x - fz * half_width, z + fx * half_width);
		out_h = (front + back + right + left) * 0.25;
		out_pitch = -std::atan2(front - back, half_length * 2.0);
		out_roll = std::atan2(right - left, half_width * 2.0);
	}
};

// ---------------------------------------------------------------------------
// Camera view-rectangle (1:1 mirror of SimMath view_* fields).
// ---------------------------------------------------------------------------
struct FastView {
	bool active = false;
	double cx = 0.0;
	double cz = 0.0;
	double ux = 0.0;
	double uz = 1.0;
	double half_u = 0.0;
	double half_v = 0.0;

	inline bool in_view(double x, double z, double pad) const {
		if (!active) {
			return true;
		}
		const double dx = x - cx;
		const double dz = z - cz;
		return std::abs(dx * ux + dz * uz) <= half_u + pad
			&& std::abs(dx * uz - dz * ux) <= half_v + pad;
	}
};

// ---------------------------------------------------------------------------
// Fast MultiMesh buffer writer: packs Transform3D (+ optional Color + Custom)
// directly into a pre-allocated PackedFloat32Array and uploads in one
// RenderingServer::multimesh_set_buffer call.
// ---------------------------------------------------------------------------
struct FastMultiMesh {
	godot::RID rid;
	int capacity = 0;
	int stride = 12;
	bool use_colors = false;
	bool use_custom = false;
	int count = 0;
	godot::PackedFloat32Array buf;

	void init(const godot::RID &p_rid, int p_cap, bool p_colors, bool p_custom) {
		rid = p_rid;
		capacity = p_cap;
		use_colors = p_colors;
		use_custom = p_custom;
		stride = 12 + (p_colors ? 4 : 0) + (p_custom ? 4 : 0);
		buf.resize(capacity * stride);
		if (capacity > 0) {
			std::memset(buf.ptrw(), 0, sizeof(float) * static_cast<size_t>(capacity * stride));
		}
		count = 0;
	}

	// RID-only callers allocate the MultiMesh in script. Upload a full buffer
	// even when only its prefix is visible, and reuse it between frames.
	void begin_for(const godot::RID &target, bool colors, bool custom = false) {
		const int cap = target.is_valid()
			? godot::RenderingServer::get_singleton()->multimesh_get_instance_count(target) : 0;
		if (capacity != cap || colors != use_colors || custom != use_custom) {
			init(target, cap, colors, custom);
		}
		rid = target;
		count = 0;
	}

	inline void begin() { count = 0; }

	inline float *alloc_slot() {
		if (count >= capacity) {
			return nullptr;
		}
		float *p = buf.ptrw() + static_cast<size_t>(count) * stride;
		count++;
		return p;
	}

	static inline void write_transform_direct(float *dst, const godot::Transform3D &xf) {
		const godot::Basis &b = xf.basis;
		const godot::Vector3 &o = xf.origin;
		dst[0] = b.rows[0][0]; dst[1] = b.rows[0][1]; dst[2] = b.rows[0][2]; dst[3] = o.x;
		dst[4] = b.rows[1][0]; dst[5] = b.rows[1][1]; dst[6] = b.rows[1][2]; dst[7] = o.y;
		dst[8] = b.rows[2][0]; dst[9] = b.rows[2][1]; dst[10] = b.rows[2][2]; dst[11] = o.z;
	}

	static inline void write_sim_ypr(float *dst, float x, float y, float z,
			float yaw, float pitch, float roll, float sx, float sy, float sz) {
		if (pitch == 0.0f && roll == 0.0f) {
			if (yaw == 0.0f) {
				dst[0] = sx;   dst[1] = 0.0f; dst[2] = 0.0f; dst[3] = x;
				dst[4] = 0.0f; dst[5] = sy;   dst[6] = 0.0f; dst[7] = y;
				dst[8] = 0.0f; dst[9] = 0.0f; dst[10] = sz;  dst[11] = -z;
			} else {
				const float c = std::cos(yaw);
				const float s = std::sin(yaw);
				dst[0] = c * sx; dst[1] = 0.0f; dst[2] = -s * sz; dst[3] = x;
				dst[4] = 0.0f;   dst[5] = sy;   dst[6] = 0.0f;    dst[7] = y;
				dst[8] = s * sx; dst[9] = 0.0f; dst[10] = c * sz; dst[11] = -z;
			}
			return;
		}
		const godot::Basis b = godot::Basis::from_euler(
			godot::Vector3(-pitch, -yaw, roll), godot::EulerOrder::EULER_ORDER_YXZ);
		dst[0] = b.rows[0][0] * sx; dst[1] = b.rows[0][1] * sy; dst[2] = b.rows[0][2] * sz; dst[3] = x;
		dst[4] = b.rows[1][0] * sx; dst[5] = b.rows[1][1] * sy; dst[6] = b.rows[1][2] * sz; dst[7] = y;
		dst[8] = b.rows[2][0] * sx; dst[9] = b.rows[2][1] * sy; dst[10] = b.rows[2][2] * sz; dst[11] = -z;
	}

	static inline godot::Transform3D make_sim_transform(float x, float y, float z,
			float yaw, float pitch, float roll, float sx, float sy, float sz) {
		godot::Basis b = godot::Basis::from_euler(
			godot::Vector3(-pitch, -yaw, roll), godot::EulerOrder::EULER_ORDER_YXZ);
		b.rows[0][0] *= sx; b.rows[0][1] *= sy; b.rows[0][2] *= sz;
		b.rows[1][0] *= sx; b.rows[1][1] *= sy; b.rows[1][2] *= sz;
		b.rows[2][0] *= sx; b.rows[2][1] *= sy; b.rows[2][2] *= sz;
		return godot::Transform3D(b, godot::Vector3(x, y, -z));
	}

	inline void push_ypr(float x, float y, float z, float yaw, float pitch, float roll,
			float sx, float sy, float sz) {
		float *dst = alloc_slot();
		if (!dst) return;
		write_sim_ypr(dst, x, y, z, yaw, pitch, roll, sx, sy, sz);
	}

	inline void push_ypr_color(float x, float y, float z, float yaw, float pitch, float roll,
			float sx, float sy, float sz, float r, float g, float b, float a) {
		float *dst = alloc_slot();
		if (!dst) return;
		write_sim_ypr(dst, x, y, z, yaw, pitch, roll, sx, sy, sz);
		if (use_colors) {
			dst[12] = r; dst[13] = g; dst[14] = b; dst[15] = a;
		}
	}

	inline void push_ypr_custom(float x, float y, float z, float yaw, float pitch, float roll,
			float sx, float sy, float sz, float cr, float cg, float cb, float ca) {
		float *dst = alloc_slot();
		if (!dst) return;
		write_sim_ypr(dst, x, y, z, yaw, pitch, roll, sx, sy, sz);
		const int off = use_colors ? 16 : 12;
		if (use_custom) {
			dst[off] = cr; dst[off + 1] = cg; dst[off + 2] = cb; dst[off + 3] = ca;
		}
	}

	inline void push_transform(const godot::Transform3D &xf) {
		float *dst = alloc_slot();
		if (!dst) return;
		write_transform_direct(dst, xf);
	}

	inline void push_transform_color(const godot::Transform3D &xf, float r, float g, float b, float a) {
		float *dst = alloc_slot();
		if (!dst) return;
		write_transform_direct(dst, xf);
		if (use_colors) {
			dst[12] = r; dst[13] = g; dst[14] = b; dst[15] = a;
		}
	}

	inline godot::Transform3D push_under(const godot::Transform3D &parent_xf,
			float x, float y, float z, float yaw, float pitch, float roll,
			float sx, float sy, float sz) {
		godot::Transform3D world = parent_xf * make_sim_transform(x, y, z, yaw, pitch, roll, sx, sy, sz);
		push_transform(world);
		return world;
	}

	inline int commit() {
		godot::RenderingServer *rs = godot::RenderingServer::get_singleton();
		if (rid.is_valid()) {
			if (count > 0) {
				rs->multimesh_set_buffer(rid, buf);
			}
			rs->multimesh_set_visible_instances(rid, count);
		}
		return count;
	}
};

} // namespace sim_fast
