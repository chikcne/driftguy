#pragma once

#include "enemies_fast.h"
#include "terrain_fast.h"
#include "world_fast.h"

#include <cstdint>
#include <vector>

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/callable.hpp>
#include <godot_cpp/variant/color.hpp>
#include <godot_cpp/variant/packed_color_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/rid.hpp>
#include <godot_cpp/variant/string.hpp>
#include <godot_cpp/variant/variant.hpp>
#include <godot_cpp/variant/vector3.hpp>

namespace godot {

class FastCombat : public RefCounted {
	GDCLASS(FastCombat, RefCounted)

public:
	static constexpr int MAX_BULLETS = 400;
	static constexpr int MAX_MINES = 96;
	static constexpr int MAX_GRENADES = 192;
	static constexpr int MAX_NETS = 32;
	static constexpr int MAX_NET_NODES = 96;
	static constexpr int MAX_NET_CORDS = 512;
	static constexpr int MAX_NET_CORD_INSTANCES = 4096;
	static constexpr int MAX_NET_NEAR = 64;
	static constexpr int MAX_PICKUPS = 500;
	static constexpr int MAX_REPAIR_BATCH = 64;

	static constexpr int MODE_AIR = 0;
	static constexpr int MODE_GROUND = 1;
	static constexpr int NET_MODE_PELLET = 0;
	static constexpr int NET_MODE_EXPAND = 1;
	static constexpr int NET_MODE_GROUND = 2;
	static constexpr int PICKUP_LOOSE = 0;
	static constexpr int PICKUP_HOMING = 1;

	struct BulletData {
		double x = 0.0, y = 0.0, z = 0.0;
		double vx = 0.0, vz = 0.0;
		double life = 0.0;
		double damage = 0.0;
		int pierce = 0;
		FastEnemy *last_hit = nullptr;
	};

	struct MineData {
		double x = 0.0, y = 0.0, z = 0.0;
		double vx = 0.0, vy = 0.0, vz = 0.0;
		double yaw = 0.0;
		double fuse = 0.0, max_fuse = 4.0;
		double radius = 0.0, damage = 0.0, trigger = 0.0;
		double seek = 0.0, seek_timer = 0.0;
		Ref<FastEnemy> target_ref;
		FastEnemy *target = nullptr;
		int mode = MODE_AIR;
	};

	struct GrenadeData {
		double x = 0.0, y = 0.0, z = 0.0;
		double vx = 0.0, vy = 0.0, vz = 0.0;
		double yaw = 0.0, pitch = 0.0, roll = 0.0;
		double spin_yaw = 0.0, spin_pitch = 0.0, spin_roll = 0.0;
		int mode = MODE_AIR;
		double fuse = 0.0, max_fuse = 1.5, age = 0.0;
		double radius = 0.0, damage = 0.0;
		double kick_cooldown = 0.0;
		Variant trail;
		bool is_submunition = false;
		double scale = 1.0;
		int cluster_count = 0;
		double cluster_radius = 0.0;
		double cluster_damage = 0.0;
	};

	struct NetData {
		double x = 0.0, y = 0.0, z = 0.0;
		double start_x = 0.0, start_y = 0.0, start_z = 0.0;
		double target_x = 0.0, target_y = 0.0, target_z = 0.0;
		double pop_x = 0.0, pop_y = 0.0, pop_z = 0.0;
		double pellet_vx = 0.0, pellet_vy = 0.0, pellet_vz = 0.0;
		double pellet_yaw = 0.0, pellet_pitch = 0.0, pellet_roll = 0.0;
		double flight_time = 0.0, flight_duration = 0.2;
		double expand_time = 0.0, expand_duration = 0.4;
		double max_target_h = 1.8;
		double radius = 5.0, live_radius = 0.52;
		double duration = 3.0, hold_timer = 0.0, max_hold = 3.0;
		double age = 0.0, flutter_seed = 0.0;
		int mode = NET_MODE_PELLET;
		Vector3 pos[MAX_NET_NODES];
		Vector3 prev_pos[MAX_NET_NODES];
		Vector3 vel[MAX_NET_NODES];
		uint8_t on_ground[MAX_NET_NODES];
		uint8_t hit_mode[MAX_NET_NODES];
		float hit_vx[MAX_NET_NODES];
		float hit_vz[MAX_NET_NODES];
		int near_count = 0;
		Ref<FastEnemy> near_refs[MAX_NET_NEAR];
		FastEnemy *near_ptrs[MAX_NET_NEAR];
	};

	struct PickupData {
		bool is_repair = false;
		double x = 0.0, z = 0.0;
		double vx = 0.0, vz = 0.0;
		double value = 1.0;
		double phase = 0.0;
		uint8_t state = PICKUP_LOOSE;
		bool spawned = false;
	};

	// Pools
	BulletData bullets[MAX_BULLETS];
	int bullet_count = 0;

	MineData mines[MAX_MINES];
	int mine_count = 0;

	GrenadeData grenades[MAX_GRENADES];
	int grenade_count = 0;

	std::vector<NetData> nets;

	PickupData pickups[MAX_PICKUPS];
	int pickup_count = 0;
	int spawned_revision = 0;

	// Timers / angles
	double shot_angle = 0.0;
	double turret_angle = 0.0;
	double gun_cooldown = 0.0;
	double mine_cooldown = 0.0;
	double grenade_cooldown = 0.0;
	double net_cooldown = 0.0;
	double net_aim_angle = 0.0;

	// Shared net topology
	int net_node_count = 0;
	int net_center_idx = 0;
	int net_visible_cord_count = 0;
	double net_eff_drag = 0.9;
	std::vector<Vector2> net_rest_xz;
	std::vector<float> net_inv_mass;
	std::vector<float> net_air_drag;
	std::vector<uint8_t> net_is_perim;
	std::vector<int32_t> net_perim_idx;
	std::vector<int32_t> net_interior_idx;
	std::vector<int32_t> net_weight_idx;
	std::vector<int32_t> net_weight_inner_idx;
	std::vector<int32_t> net_cord_a;
	std::vector<int32_t> net_cord_b;
	std::vector<float> net_cord_rest;
	std::vector<uint8_t> net_cord_kind;

	// MultiMesh batches (16 total)
	sim_fast::FastMultiMesh bullet_batch;       // bit 0
	sim_fast::FastMultiMesh mine_batch;         // bit 1
	sim_fast::FastMultiMesh mine_beacon_batch;  // bit 2
	sim_fast::FastMultiMesh mine_halo_batch;    // bit 3
	sim_fast::FastMultiMesh grenade_batch;      // bit 4
	sim_fast::FastMultiMesh grenade_spark_batch;// bit 5
	sim_fast::FastMultiMesh net_pellet_batch;   // bit 6
	sim_fast::FastMultiMesh net_cord_batch;     // bit 7
	sim_fast::FastMultiMesh net_weight_batch;   // bit 8
	sim_fast::FastMultiMesh net_knot_batch;     // bit 9
	sim_fast::FastMultiMesh scrap_batch;        // bit 10
	sim_fast::FastMultiMesh scrap_halo_batch;   // bit 11
	sim_fast::FastMultiMesh scrap_beacon_batch; // bit 12
	sim_fast::FastMultiMesh repair_batch;       // bit 13
	sim_fast::FastMultiMesh repair_halo_batch;  // bit 14
	sim_fast::FastMultiMesh repair_beacon_batch;// bit 15

	sim_fast::FastView view;

	FastCombat();

	void setup_batches(
			const RID &bullet_mm,
			const RID &mine_mm, const RID &mine_beacon_mm, const RID &mine_halo_mm,
			const RID &grenade_mm, const RID &grenade_spark_mm,
			const RID &net_pellet_mm, const RID &net_cord_mm, const RID &net_weight_mm, const RID &net_knot_mm,
			int net_weight_cap, int net_knot_cap,
			const RID &scrap_mm, const RID &scrap_halo_mm, const RID &scrap_beacon_mm,
			const RID &repair_mm, const RID &repair_halo_mm, const RID &repair_beacon_mm);

	void setup_net_topology(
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
			const PackedByteArray &cord_kind);

	void set_view(bool active, double cx, double cz, double ux, double uz, double hu, double hv);
	void clear();

	// Gun
	double update_gun(double dt, double cycle_scale,
			double car_x, double car_z, double car_vx, double car_vz,
			int gun_barrels, double gun_fire_rate, double gun_damage, int gun_pierce,
			double gun_blind_bonus, bool magnetized,
			const Array &active_enemies, Object *fast_enemies_obj,
			const Callable &on_shot);

	int get_bullet_count() const { return bullet_count; }
	double get_bullet_x(int i) const { return (i >= 0 && i < bullet_count) ? bullets[i].x : 0.0; }
	double get_bullet_z(int i) const { return (i >= 0 && i < bullet_count) ? bullets[i].z : 0.0; }
	double get_bullet_damage(int i) const { return (i >= 0 && i < bullet_count) ? bullets[i].damage : 0.0; }
	void remove_bullet(int i) {
		if (i >= 0 && i < bullet_count) {
			bullets[i] = bullets[--bullet_count];
		}
	}

	// Explosives
	void update_mines(double dt, double cycle_scale,
			double car_x, double car_z, double car_vx, double car_vz, double car_heading,
			double mine_interval, int explosive_count, double mine_radius, double mine_damage,
			double mine_trigger, double mine_seek_range,
			const Array &active_enemies, Object *fast_enemies_obj,
			const Callable &on_explode, const Callable &on_mine_drop);

	void update_grenades(double dt, double cycle_scale,
			double car_x, double car_z, double car_vx, double car_vz, double car_heading,
			double grenade_interval, int explosive_count, double grenade_radius, double grenade_damage,
			int cluster_count, double cluster_radius, double cluster_damage,
			const Array &active_enemies, const Array &wrecks,
			Object *fast_enemies_obj, Object *fast_world_obj, Object *trail_pool_obj,
			const Callable &on_explode, const Callable &on_grenade_toss, const Callable &on_grenade_kick);

	// Capture nets
	double update_nets(double dt, double cycle_scale,
			double car_x, double car_z, double car_heading,
			double net_interval, double net_radius, double net_duration,
			const Array &active_enemies, const Array &wrecks, Object *fast_enemies_obj,
			const Callable &on_net_launch, const Callable &on_net_land, const Callable &on_net_pop);

	// Pickups
	void drop_pickup(bool is_repair, double x, double z, int pieces, double value_each);
	void place_pickup(bool is_repair, double x, double z, double value, bool spawned);
	void place_pickup_cluster(bool is_repair, double x, double z, int pieces, double value_each);
	void update_pickups(double dt, double car_x, double car_z, double car_speed,
			double magnet_radius, const Callable &on_collect);
	int get_spawned_revision() const { return spawned_revision; }
	PackedFloat64Array get_spawned_pickups_packed() const;

	int get_live_pickup_count() const { return pickup_count; }
	int abandon_far_pickups(double car_x, double car_z, double abandon_dist, double oos_dist, int budget);
	PackedFloat32Array get_live_pickups_near(double x, double z, double radius) const;
	void take_pickup_at(int index);

	// One radius per segment. Colors may be [sheath,core,...] or one sheath
	// per segment with the stock white core. Both targets use instance colors.
	void pack_bolt_segments(const PackedVector3Array &seg_starts, const PackedVector3Array &seg_ends,
			const PackedFloat32Array &radii, const PackedColorArray &colors, const RID &sheath_mm, const RID &core_mm);
	int find_nearest_unstruck(Object *enemies_fast_obj, double x, double z, double max_dist,
			const PackedInt32Array &struck_indices) const;
	// Extra targets: triples (x, z, score) for each hunting train car in script order.
	PackedInt32Array select_rocket_targets(Object *enemies_fast_obj, double car_x, double car_z,
			double max_range, int count, const PackedFloat64Array &extra_targets) const;
	PackedInt32Array query_flame_cone(Object *enemies_fast_obj, double origin_x, double origin_z,
			double aim, double cone_len, double arc) const;

	// Unified MultiMesh renderer (returns 16-bit visibility mask)
	int render_all(double time_s);

protected:
	static void _bind_methods();

private:
	sim_fast::FastMultiMesh bolt_sheath, bolt_core;
	void remove_pickup_at(int index);
	void _spawn_mines(double car_x, double car_z, double car_vx, double car_vz, double car_heading,
			int explosive_count, double mine_radius, double mine_damage, double mine_trigger, double mine_seek_range);
	void _spawn_grenades(double car_x, double car_z, double car_vx, double car_vz, double car_heading,
			int explosive_count, double grenade_radius, double grenade_damage,
			int cluster_count, double cluster_radius, double cluster_damage, Object *trail_pool_obj);
	void _spawn_cluster_bomblets(const GrenadeData &parent, Object *trail_pool_obj);
	bool _try_kick_grenade_by_circle(GrenadeData &g, double cx, double cz, double cvx, double cvz,
			double c_radius, const Callable &on_kick);

	bool _try_launch_net(double car_x, double car_z, double car_heading,
			double net_radius, double net_duration, FastEnemySystem *fenemies);
	void _deploy_net_from_pellet(NetData &n);
	Vector2i _step_net_physics(NetData &n, double dt, FastEnemySystem *fenemies, const Array &wrecks);
	bool _point_in_net_polygon(const NetData &n, double px, double pz) const;
	bool _enemy_under_net(const NetData &n, const FastEnemy *e) const;
	int _snare_enemies_under_net(NetData &n, FastEnemySystem *fenemies, bool initial_impact);

	void _push_net_cord_seg(const Vector3 &p0, const Vector3 &p1, float thick, float cr, float cg, float cb);
	void _push_draped_net_cord(const Vector3 &p0, const Vector3 &p1, float thick, float cr, float cg, float cb,
			int veh_count, const double *nex, const double *nez, const double *nefx, const double *nefz,
			const double *nhl, const double *nhw, const double *ntop, const double *ncr);
};

} // namespace godot
