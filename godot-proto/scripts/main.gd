extends Node3D

# Complete Driftguy game loop with True Twin-Stick touch + gamepad controls
# and responsive Portrait / Landscape framing (locked mid-round).

const MAX_FRAME_SECONDS := 1.0 / 20.0
const FOG_START_PORTRAIT := 145.0
const FOG_END_PORTRAIT := 360.0
const FOG_START_LANDSCAPE := 125.0
const FOG_END_LANDSCAPE := 320.0
const SUN_DIR_GODOT := Vector3(-0.5, -0.7, -0.42) # Matches sim (-0.5, -0.7, +0.42)
# Fixed North-Up Landscape Camera:
# Non-rotating overhead chase camera with smooth velocity look-ahead, speed zoom, and drift zoom.
const CAMERA_PITCH_LANDSCAPE_SLOW_RAD := deg_to_rad(53.5)
const CAMERA_PITCH_LANDSCAPE_FAST_RAD := deg_to_rad(50.5)
const CAMERA_DISTANCE_LANDSCAPE_SLOW := 78.0
const CAMERA_DISTANCE_LANDSCAPE_FAST := 102.0
const CAMERA_FOV_LANDSCAPE_SLOW_DEG := 33.5
const CAMERA_FOV_LANDSCAPE_FAST_DEG := 35.5
# Mobile landscape reference aspect ratio (iPhone ~19.5:9 / 996x460).
# Keeping tan(v_fov/2)^2 * aspect constant matches the visible gameplay area
# on 16:9, 16:10, and ultrawide PC displays to mobile regardless of resolution.
const MOBILE_REF_ASPECT := 996.0 / 460.0
const CAMERA_LOOK_AHEAD_LANDSCAPE := 0.36
const CAMERA_TARGET_FOLLOW_RATE := 5.0
const CAMERA_DRIFT_ZOOM_EXTRA := 7.0
const CAR_RADIUS := 1.45
const PLOW_SHOVE_EXTEND := 0.95
const WALL_BOUNCE := 0.3
const SOLID_DAMAGE_MIN_SPEED := 60.0 / 3.6 # Forgiving no-damage threshold (60 km/h normal impact)
const SOLID_DAMAGE_REF_SPEED := 100.0 / 3.6 # Head-on 100 km/h anchor -> 6 HP
const SOLID_DAMAGE_AT_REF := 6.0
const SOLID_DAMAGE_PER_SPEED := SOLID_DAMAGE_AT_REF / (SOLID_DAMAGE_REF_SPEED - SOLID_DAMAGE_MIN_SPEED)
const SOLID_DAMAGE_FLOOR := 1.0
const SOLID_DAMAGE_MAX := 25.0
const PLANT_TWIST := 0.35
const PLANT_TWIST_LIMIT := 1.6
const PLANT_THUD_IMPULSE := 1.2
const ROOT_SOIL_PUFFS := 7
const SMOKE_PUFFS_PER_SECOND := 22.0
const SMOKE_LIFE_SECONDS := 5.5
const SMOKE_GROWTH := 1.25
const SMOKE_CARRY := 0.45
const SMOKE_FLING := 1.5
const SMOKE_MIN_SIZE_SCALE := 0.12 # Puff radius/growth multiplier at near-zero intensity
const SMOKE_MIN_DENSITY_SCALE := 0.35
const SMOKE_MIN_LIFE_SCALE := 0.55
const SMOKE_OVERHEAT_GROWTH := 0.35 # Extra puff size per unit of smoke above 1.0
const SMOKE_MAX_INTENSITY := (CarBody.TYRE_MAX_HEAT - CarBody.TYRE_SMOKE_TEMP) / (1.0 - CarBody.TYRE_SMOKE_TEMP)
const SMOKE_MAX_SIZE_SCALE := 1.0 + (SMOKE_MAX_INTENSITY - 1.0) * SMOKE_OVERHEAT_GROWTH
const OIL_LEAK_REAR := 2.20
const OIL_LEAK_STEP := 1.15
const DUST_PER_METRE := 0.3
const HIT_INVULNERABILITY := 0.5
const LEVEL_UP_GRACE := 0.6
const DEATH_SECONDS := 1.3
const CRATE_INTERVAL_MIN := 50.0
const CRATE_INTERVAL_MAX := 80.0
const CRATE_INTERVAL_MEAN := (CRATE_INTERVAL_MIN + CRATE_INTERVAL_MAX) / 2.0
const CRATE_DISTANCE_MIN := 45.0
const CRATE_DISTANCE_MAX := 80.0
const CRATE_HEADING_SPREAD := 1.2
const CRATE_CLEARANCE := 2.5
const CACHE_EXTRA_SPREAD := 2.0
# A crate whose spot would be on screen is pushed further out along its
# heading, in steps of this many metres, so it never appears in plain view.
const CRATE_OFFSCREEN_STEP := 5.0
const CRATE_DISTANCE_LIMIT := 260.0
const BLAST_CHAIN_DELAY := 0.09
const MAX_BLASTS_PER_FRAME := 6 # the rest wait a frame, so a chain reaction ripples instead of stalling
const EMBER_BLAST_BURN_SECONDS := 2.0 # an ember blast leaves the raiders it reaches burning
const HELLMOUTH_BURN_SECONDS := 2.5
const RAM_SHOCK_COOLDOWN := 0.25
const AFTERBURNER_REACH := 11.0 # metres behind the exhausts
const AFTERBURNER_HALF_WIDTH := 1.4
const AFTERBURNER_SPREAD := 0.22 # the plume widens by this much for each metre behind
const AFTERBURNER_BURN_SECONDS := 2.5
const NAPALM_LIGHT_BEHIND := 3.0 # metres behind the leak, so the fire starts clear of the car
const BOSS_BLAST_RADIUS := 11.0
# War Train. Ramming a weak point costs the player nothing; the rest of the
# hull hurts like a wall, from a lower speed because it is moving too.
const TRAIN_HULL_MIN_SPEED := 7.0
const TRAIN_HULL_DAMAGE_BASE := 4.0
const TRAIN_HULL_DAMAGE_PER_SPEED := 0.9
const TRAIN_HULL_DAMAGE_MAX := 28.0
const TRAIN_PLOW_RAM_SCALE := 1.5
const TRAIN_DASH_RAM_SCALE := 1.4
const TRAIN_CAR_BLAST_RADIUS := 6.5
const TRAIN_CAR_BLAST_DAMAGE := 40.0
const TRAIN_CAR_SCRAP_PIECES := 8
const TRAIN_SHELL_ENEMY_DAMAGE := 40.0 # the train's shells do not care who is under them
const TRAIN_KILL_SCRAP_PIECES := 12
# A depot's hoard is worth this many levels at the level it is found, and
# never less than the minimum (in XP). Each depot met in a run holds more
# than the one before: another DEPOT_HOARD_LEVELS_STEP levels' worth, and
# from the second depot on an extra row of scrap.
const DEPOT_HOARD_LEVELS := 2.0
const DEPOT_HOARD_LEVELS_STEP := 1.0
const DEPOT_HOARD_MIN_XP := 90.0
const EMBER_GIB_POWER := 1.9
const RIDER_THROW_CARRY := 0.7
const RIDER_THROW_SIDE := 4.0
const HEARING_RANGE := 110.0
const TRACK_SLIP_SPEED := 2.5
const NITROUS_DRIFT_SECONDS_PER_TANK := 4.0
const NITROUS_SECONDS := 1.2
const NITROUS_ATTACK := 0.1
const NITROUS_FADE := 0.25
const NITROUS_PULLBACK := 24.0
const NITROUS_PULLBACK_SMOOTH_IN := 0.22
const NITROUS_PULLBACK_SMOOTH_OUT := 0.40
const NITROUS_VIEW_SMOOTH_IN := 0.18
const NITROUS_VIEW_SMOOTH_OUT := 0.36
const NITROUS_FOV_DEG := 6.0
const NITROUS_FOV_KICK_DEG := 0.0
const NITROUS_SHAKE := 0.18
const NITROUS_LOOK_AHEAD := 0.12
const NITROUS_FLAME_PUFFS_PER_SECOND := 36.0
const REVERSE_DASH_COOLDOWN := 2.0
const REVERSE_DASH_POWERED_DISTANCE := 25.4 # + ~2.6m arrest skid = ~28m (~half gameplay screen)
const REVERSE_DASH_MAX_SECONDS := 1.25
const REVERSE_DASH_CANCEL_DEBOUNCE := 0.2 # Re-tap cancels only after this long, so a double-tap can't kill the launch
const REVERSE_DASH_SHAKE_KICK := 1.15
const REVERSE_DASH_SHAKE := 0.68
const LEVEL_UP_PICK_GUARD := 0.55
const STICK_DEADZONE := 0.06
const DRIFT_PAD_STEER_FULL := 0.56
const DRIFT_PAD_STEER_EXPO := 1.15
const SECOND_THUMB_BRAKE_MIN := 0.45
const SECOND_THUMB_BRAKE_RAMP := 0.22
const BRAKE_HAPTIC_MS := 14
const BRAKE_HAPTIC_AMP := 0.75
const BRAKE_HAPTIC_COOLDOWN := 0.14
const PLOW_HAPTIC_MIN_MS := 28
const PLOW_HAPTIC_MAX_MS := 46
const PLOW_HAPTIC_MIN_AMP := 0.85
const PLOW_HAPTIC_MAX_AMP := 1.0
const PLOW_HAPTIC_ECHO_DELAY := 0.055
const PLOW_HAPTIC_ECHO_MS := 18
const PLOW_HAPTIC_ECHO_AMP := 0.55
# Gyro steering works like the thumb drift bar laid along the phone's roll:
# GYRO_PAD_RANGE_DEG of tilt = the bar's full width. So light tilt steers,
# past DRIFT_PAD_GRIP_ZONE (~23 deg) the handbrake ramps in and the car drifts,
# and at DRIFT_PAD_LOCK (~45 deg) the drift is at its tightest (drift lock).
const GYRO_PAD_RANGE_DEG := 48.0
const DRIFT_PAD_LOCK := 0.94
# Haptic detents so the wrists learn the range by feel. Edges have hysteresis
# (in bar units, ~1 deg) so a hand resting on a boundary doesn't buzz.
const GYRO_DETENT_HYST := 0.02
const GYRO_DETENT_COOLDOWN := 0.09
# Each detent: [intensity, sharpness, fallback ms, fallback amplitude].
# With the Haptics extension (iOS Core Haptics) sharpness sets the feel:
# centre ticks are crisp and light, drift is a deep thud, the lock a heavy
# clunk. Elsewhere Input.vibrate_handheld uses the fallback ms/amplitude.
const GYRO_HAPTIC_LEAVE_CENTER := [0.35, 0.9, 9, 0.35]
const GYRO_HAPTIC_CENTER := [0.55, 0.85, 12, 0.55]
const GYRO_HAPTIC_DRIFT := [0.85, 0.2, 18, 0.8]
const GYRO_HAPTIC_LOCK := [1.0, 0.05, 30, 1.0]
const GYRO_LOCK_RUMBLE_SECONDS := 0.07 # Low, short body under the lock clunk.
const GYRO_ZONE_CENTER := 0
const GYRO_ZONE_TURNING := 1
const GYRO_ZONE_DRIFT := 2
const GYRO_ZONE_LOCK := 3
const DRIFT_STICK_DEADZONE := 0.06

# "Drifting" has no single owner. Each system below asks its own question about
# the slide, tuned for its own feel, and they are deliberately not unified:
#
#   Drift input held   _last_tail_drifting: the drift stick is past DRIFT_STICK_DEADZONE.
#                      Feeds the stick-drift stat, the HUD arcs and the car model.
#   HUD car arcs       drift input, handbrake, or the rear sliding faster than ARCS_REAR_SLIP_SPEED.
#   Camera             drift angle between CAMERA_DRIFT_ANGLE_MIN and _FULL while moving
#                      faster than CAMERA_DRIFT_MIN_SPEED; a 0..1 blend, not a switch.
#   Stats              PlayerStats.DRIFT_MIN_ANGLE / DRIFT_MIN_SPEED while moving forward,
#                      with DRIFT_HOLD_SECONDS of grace (PlayerStats._drift_state).
#   Skid marks         per wheel: slip faster than TRACK_SLIP_SPEED, or a rear burnout
#                      past TRACK_BURNOUT_MIN. Tyre smoke follows tyre heat (CarBody).
#   Drift gates        rear tyre heat above GATE_HEAT_MIN at more than GATE_SPEED_MIN;
#                      heat remembers the slide, so no angle is checked at the line.
#   Handling           CarBody decides grip from the inputs and slip every substep and
#                      keeps no drifting flag of its own.
const ARCS_REAR_SLIP_SPEED := 4.5
const CAMERA_DRIFT_MIN_SPEED := 3.5
const CAMERA_DRIFT_ANGLE_MIN := deg_to_rad(12.0)
const CAMERA_DRIFT_ANGLE_FULL := deg_to_rad(46.0)
const TRACK_BURNOUT_MIN := 0.3
# Drift gates: XP = max XP x heat x gap x speed, each factor 0 at its threshold
# and 1 at its best. Stored tyre heat acts as the drift-quality multiplier
# (it already remembers the slide, so catching it at the line still counts).
const GATE_HEAT_MIN := 0.35 # Just past smoking
const GATE_GAP_ZERO := 18.0 # Strictly above World.GATE_GAP_MAX (16 m) so even the widest spawned gate pays
const GATE_SPEED_MIN := 40.0 / 3.6
const GATE_SPEED_FULL := 130.0 / 3.6
const GATE_XP_MAX_MIN := 30.0

# Reverse dash ability. This is when a dash may start and what ends it;
# CarBody.dash_state is what the wheels do with it, including the arrest skid
# that runs on into the cooldown.
#
#   READY --trigger--> ACTIVE --exit--> COOLDOWN --REVERSE_DASH_COOLDOWN--> READY
#
# Exits: pressing dash again once REVERSE_DASH_CANCEL_DEBOUNCE has passed
# (earlier presses are ignored), REVERSE_DASH_POWERED_DISTANCE covered,
# REVERSE_DASH_MAX_SECONDS elapsed, backing hard into a wall, or leaving
# GamePhase.PLAYING. Dying drops straight to READY with no cooldown.
const DASH_READY := 0
const DASH_ACTIVE := 1
const DASH_COOLDOWN := 3

# Nitrous burn. Tanks are banked separately (_gather_nitrous); this is only
# whether one is alight.
#
#   IDLE --trigger with a tank banked--> BURNING --NITROUS_SECONDS--> IDLE
#
# Starting a reverse dash or dying cuts a burn short (_cancel_nitrous) and the
# tank is lost. The machine is not ticked while dashing, so a trigger pressed
# mid-dash is dropped rather than queued. A burn freezes with the simulation
# and resumes when play does.
const NITRO_IDLE := 0
const NITRO_BURNING := 1


class PendingBlast:
	extends RefCounted
	var x: float
	var z: float
	var ready_at: float
	var seq: int
	var damage: float
	var radius: float
	var burn: float # seconds the raiders it reaches are left burning; 0 = none
	var chain_bombers: bool # whether this blast chain-primes nearby Nitro Bombers

	func _init(px: float, pz: float, p_damage: float, p_radius: float, p_burn: float = 0.0, p_chain_bombers: bool = false) -> void:
		x = px
		z = pz
		damage = p_damage
		radius = p_radius
		burn = p_burn
		chain_bombers = p_chain_bombers


var _car := CarBody.new()
var _spawner := EnemySystem.Spawner.new()
var _world: World
var _rails: Rails
# Set by tools that drive the car themselves (tools/drive_route.gd): called
# every simulated step for (steer -1..1, throttle 0..1, brake 0..1).
var autopilot: Callable
var _train: TrainSystem
var _monsters: MonsterSystem
var _specials: SpecialRaiders
var _biomes: BiomeDirector
var _train_hit := TrainSystem.Hit.new()
var _depots_met := 0 # depots that have streamed in this run
var _smoke: SmokeSystem
var _enemies: EnemySystem
var _combat: Combat
var _effects: Effects
var _gibs: GibSystem
var _tracks: SkidTracks
var _enemy_tracks: SkidTracks
var _audio: GameAudio
var _music: GameMusic
var _haptics: Object # "Haptics" engine singleton (addons/haptics), null if absent.
var _car_model: CarModel
var _camera: Camera3D
var _sun: DirectionalLight3D
var _env: Environment
var _look: WorldLook
var _vehicle_lights: VehicleLights
var _hud: GameHud
var _creator: Node = null
var _creator_return_to_dev := false
var _dev_sync: DevSyncClient = null
var _saved_emulate_touch := true
var _player_stats := PlayerStats.new()
# The run under way, kept through its game-over screen and null on the title.
# Other areas read these two by name.
var _run: RunState
var _profile: Profile = Profile.new()
var _run_menus: RunMenus
var _run_result := {} # what the run that just ended came to (RunState.finish)
var _forced_park := "" # an outpost id set by the Debug Menu or a tool: the round ends there on the next frame

var _contact := World.Contact.new()
var _shove := LooseSystem.ShoveResult.new()
const MAX_READY_BLASTS := 8192
var _blast_clock := 0.0
var _blast_seq := 0
var _ready_blasts: Array[PendingBlast] = []
var _ready_start := 0
var _ready_count := 0
var _immature_blasts: Array[PendingBlast] = []
var _surge_hits: Array[EnemySystem.Enemy] = []
var _smoke_acc := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _prev_wheel := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])

var _phase := GamePhase.TITLE
var _levels: Dictionary = {}
var _stats: Upgrades.Stats
var _hp := 100.0
var _scrap := 0.0
var _level := 1
var _kills := 0
var _time := 0.0
var _clock := 0.0
var _track_time := 0.0
var _invulnerable := 0.0
var _shake := 0.0
var _cam_target := Vector3.ZERO
var _cam_distance := CAMERA_DISTANCE_LANDSCAPE_SLOW
var _cam_pitch := CAMERA_PITCH_LANDSCAPE_SLOW_RAD
var _cam_fov := CAMERA_FOV_LANDSCAPE_SLOW_DEG
var _cam_drift_zoom := 0.0
var _cam_yaw := 0.0
var _cam_foreshortening := 0.8
var _is_landscape := true
# Gyro steering (pause-menu toggle): tilting the phone steers, and the camera
# rolls back by 75% of the tilt so the desert stays nearly level.
var _stabilizer := GyroStabilizer.new()
var _gyro_was_on := false
var _view_roll := 0.0
var _gyro_zone := GYRO_ZONE_CENTER
var _gyro_detent_cd := 0.0
var _touch_zone := GYRO_ZONE_CENTER
var _touch_sign := 0.0
var _touch_detent_cd := 0.0
var _dust_acc := 0.0
var _oil_leak_acc := 0.0
var _napalm_timer := 0.0
var _ram_shock_cooldown := 0.0
var _ram_shocks := PackedVector2Array() # plow hits this frame that set off the Juggernaut shockwave
var _prev_oil_pos := Vector2.ZERO
var _has_prev_oil_pos := false
var _death_timer := 0.0
var _smoke_output := 0.0
var _next_crate := 65.0
var _nitro_state := NITRO_IDLE
var _nitro_tanks := Upgrades.BASE_NITROUS_START_TANKS
var _nitro_charge := 0.0
var _nitro_burn := 0.0 # Seconds of burn left; only meaningful while NITRO_BURNING
var _nitro_level := 0.0
var _nitro_view := 0.0
var _nitro_view_vel := 0.0
var _nitro_pull := 0.0
var _nitro_pull_vel := 0.0
var _nitro_kick := 0.0
var _flame_acc := 0.0
var _dash_state := DASH_READY
var _reverse_dash_cooldown := 0.0 # Counts down through DASH_COOLDOWN
var _reverse_dash_distance := 0.0 # Powered distance covered by the current dash
var _reverse_dash_time := 0.0 # Seconds the current dash has been powered
var _pick_guard := 0.0
var _last_handbrake := false
var _last_tail_drifting := false
var _last_throttle := 0.0
var _left_in_brake_zone := false
var _brake_haptic_cd := 0.0
var _hb_was_held := false
var _hb_haptic_cd := 0.0
var _second_thumb_hold := 0.0
var _haptic_echo_timer := 0.0
var _haptic_echo_ms := 0
var _haptic_echo_amp := -1.0
var _train_haptic_cd := 0.0
var _train_haptic_prio := 0
var _train_ring_cd := 0.0
var _prewarm_frames := 0

# Edge-triggered keyboard/gamepad state
var _prev_nitro_key := false
var _prev_reverse_dash_input := false
var _prev_confirm_pad := false
var _prev_cancel_pad := false
var _prev_pause_pad := false
var _prev_menu_dir := 0

var _cb_player_hit: Callable
var _cb_wreck: Callable
var _cb_bump: Callable
var _cb_scrape: Callable
var _cb_kill: Callable
var _cb_collect: Callable
var _cb_shot: Callable
var _cb_explode: Callable
var _cb_saw_hit: Callable
var _cb_arc: Callable
var _cb_rocket_launch: Callable
var _cb_mine_drop: Callable
var _cb_grenade_toss: Callable
var _cb_grenade_kick: Callable
var _cb_net_launch: Callable
var _cb_net_land: Callable
var _cb_net_pop: Callable
var _cb_oil_ignite: Callable
var _cb_throw_pipe: Callable
var _cb_pipe_hit: Callable
var _cb_akira: Callable
var _cb_throw_molotov: Callable


func _ready() -> void:
	randomize()

	var shared_mat := StandardMaterial3D.new()
	shared_mat.vertex_color_use_as_albedo = true
	# Palette colours are authored as sRGB; without this they render pale and washed out.
	shared_mat.vertex_color_is_srgb = true
	shared_mat.roughness = 0.96
	shared_mat.metallic = 0.0
	shared_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	shared_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_setup_environment()
	_setup_camera()
	_look = WorldLook.new()
	_look.name = "WorldLook"
	add_child(_look)
	_look.setup(_camera, _sun, _env, shared_mat)

	_audio = GameAudio.new()
	if Engine.has_singleton("Haptics"):
		var h := Engine.get_singleton("Haptics")
		if h.call("is_supported"):
			_haptics = h
	_audio.name = "GameAudio"
	add_child(_audio)
	_audio.setup()
	_music = GameMusic.new()
	_music.name = "GameMusic"
	add_child(_music)
	_music.setup()

	_world = World.new()
	_world.name = "World"
	add_child(_world)
	_world.setup(_look.scenery_material, _look.ground_material)
	_look.biome_dressed.connect(_dress_world_for_biome)

	_rails = Rails.new()
	_rails.name = "Rails"
	add_child(_rails)
	_rails.setup(_look.scenery_material)

	_tracks = SkidTracks.new()
	_tracks.name = "SkidTracks"
	add_child(_tracks)
	_tracks.setup(4, 2400, Palette.SKID_MARK, 10.0, 16.0, 0.065, 0.35, 1)

	_enemy_tracks = SkidTracks.new()
	_enemy_tracks.name = "EnemySkidTracks"
	add_child(_enemy_tracks)
	_enemy_tracks.setup(0, 3200, Palette.ENEMY_SKID_MARK, 0.55, 3.0, 0.055, 0.52, 0)

	_smoke = SmokeSystem.new()
	_smoke.name = "SmokeSystem"
	add_child(_smoke)
	_smoke.setup(Palette.HAZE, FOG_START_PORTRAIT, FOG_END_PORTRAIT, SUN_DIR_GODOT.normalized(), _sun)
	_look.sun_shadows_changed.connect(_smoke.sync_sun_shadows)

	_enemies = EnemySystem.new()
	_enemies.name = "EnemySystem"
	add_child(_enemies)
	_enemies.setup(_look.mover_material)

	_monsters = MonsterSystem.new()
	_monsters.name = "MonsterSystem"
	add_child(_monsters)
	_monsters.setup(shared_mat, _enemies)

	_specials = SpecialRaiders.new()
	_specials.name = "SpecialRaiders"
	add_child(_specials)
	_specials.setup(_enemies)

	_train = TrainSystem.new()
	_train.name = "TrainSystem"
	add_child(_train)
	_train.setup(_look.mover_material)

	_combat = Combat.new()
	_combat.name = "Combat"
	add_child(_combat)
	_combat.setup(shared_mat)

	_effects = Effects.new()
	_effects.name = "Effects"
	add_child(_effects)
	_effects.setup()

	_gibs = GibSystem.new()
	_gibs.name = "GibSystem"
	add_child(_gibs)
	_gibs.setup(shared_mat)

	_car_model = CarModel.new()
	_car_model.name = "PlayerCar"
	add_child(_car_model)
	_car_model.build(_look.mover_material)
	_vehicle_lights = VehicleLights.new()
	_vehicle_lights.name = "VehicleLights"
	add_child(_vehicle_lights)
	_vehicle_lights.setup(_car_model, _enemies._fast if _enemies._can_set_active else null)

	_car.arcade_drift = true

	DevTuning.ensure_init()
	DevTuning.add_listener(Callable(self, "_on_dev_tuning_changed"))
	_dev_sync = DevSyncClient.new()
	_dev_sync.name = "DevSyncClient"
	add_child(_dev_sync)
	_dev_sync.sync_completed.connect(_on_dev_sync_completed)

	_profile.load_profile()
	_hud = GameHud.new()
	_hud.name = "GameHud"
	add_child(_hud)
	_hud.setup()
	_hud.apply_ui_theme(_audio.get_ui_theme())
	_hud.set_player_stats(_player_stats)
	_hud.set_profile(_profile)
	_hud.set_dev_sync_url(_dev_sync.get_url())
	_run_menus = RunMenus.new()
	_run_menus.name = "RunMenus"
	add_child(_run_menus)
	_run_menus.setup(_hud, _profile)
	_run_menus.continue_requested.connect(_continue_run)
	_run_menus.new_run_requested.connect(_begin_run)
	_run_menus.drive_on_requested.connect(_drive_on)
	_hud.retry_pressed.connect(_return_to_title)
	_hud.quit_to_title_pressed.connect(_return_to_title)
	_hud.abandon_pressed.connect(_finish_run.bind(RunState.END_ABANDONED))
	_hud.debug_run_requested.connect(_begin_run)
	_hud.debug_park_requested.connect(_debug_park)
	_hud.pause_pressed.connect(_toggle_pause)
	_hud.smoke_creator_pressed.connect(_open_smoke_creator)
	_hud.dev_sync_test_requested.connect(_on_dev_sync_test)
	_hud.dev_sync_push_requested.connect(_on_dev_sync_push)
	_hud.dev_sync_pull_requested.connect(_on_dev_sync_pull)
	_hud.dev_tuning_changed.connect(func() -> void: _on_dev_tuning_changed("*"))
	_hud.dev_knowledge_add_requested.connect(_on_dev_knowledge_add)
	_hud.dev_knowledge_clear_requested.connect(_on_dev_knowledge_clear)
	_hud.dev_unlock_all_outposts_requested.connect(_on_dev_unlock_all_outposts)
	_hud.dev_lock_outposts_requested.connect(_on_dev_lock_outposts)
	_hud.dev_toggle_biome_outposts_requested.connect(_on_dev_toggle_biome_outposts)
	_hud.dev_reset_all_progress_requested.connect(_on_dev_reset_all_progress)
	_hud.dev_snapshot_save_requested.connect(_on_dev_snapshot_save)
	_hud.dev_snapshot_load_requested.connect(_on_dev_snapshot_load)
	_hud.dev_snapshot_delete_requested.connect(_on_dev_snapshot_delete)
	_hud.resume_pressed.connect(func() -> void: _set_phase(GamePhase.PLAYING))
	_hud.mute_pressed.connect(_toggle_mute)
	_hud.upgrade_picked.connect(_apply_upgrade)
	_hud.debug_upgrade_changed.connect(_apply_debug_upgrade)
	_hud.debug_upgrades_reset.connect(_reset_debug_upgrades)
	_hud.debug_time_advanced.connect(_advance_debug_time)
	_hud.debug_train_requested.connect(_debug_send_train)
	_hud.debug_biome_requested.connect(_look.show_biome)
	_hud.debug_special_requested.connect(_debug_spawn_special)
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	elif DisplayServer.get_name() != "headless" and get_tree().current_scene == self:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
	_hud.set_controller_mode(_controller_connected())
	get_viewport().size_changed.connect(_on_viewport_resized)
	_sync_orientation_camera()

	_cb_player_hit = Callable(self, "_hurt_player")
	_cb_wreck = Callable(self, "_on_enemy_wrecked")
	_cb_bump = Callable(self, "_on_enemy_bumped")
	_cb_scrape = Callable(self, "_on_enemy_scrape")
	_cb_kill = Callable(self, "_on_enemy_killed")
	_cb_collect = Callable(self, "_collect")
	_cb_shot = Callable(_audio, "shot")
	_cb_explode = Callable(self, "_weapon_blast")
	_cb_saw_hit = Callable(self, "_on_saw_hit")
	_cb_arc = Callable(self, "_on_coil_arc")
	_cb_rocket_launch = Callable(_audio, "rocket_launch")
	_cb_mine_drop = Callable(_audio, "mine_drop")
	_cb_grenade_toss = Callable(_audio, "grenade_toss")
	_cb_grenade_kick = Callable(self, "_on_grenade_kick")
	_cb_net_launch = Callable(self, "_on_net_launch")
	_cb_net_land = Callable(self, "_on_net_land")
	_cb_net_pop = Callable(self, "_on_net_pop")
	_cb_oil_ignite = Callable(self, "_on_oil_ignite")
	_cb_throw_pipe = Callable(_gibs, "throw_pipe")
	_cb_pipe_hit = Callable(self, "_on_pipe_hit")
	_cb_akira = Callable(self, "_on_enemy_akira")
	_cb_throw_molotov = Callable(_train, "lob_molotov")
	_world.on_spawn_cache = Callable(self, "_on_spawn_cache")
	_world.on_spawn_depot = Callable(self, "_on_spawn_depot")
	_train.on_player_hit = Callable(self, "_on_train_player_hit")
	_train.on_sound = Callable(self, "_on_train_sound")
	_train.on_damaged = Callable(self, "_on_train_damaged")
	_train.on_car_destroyed = Callable(self, "_on_train_car_destroyed")
	_train.on_train_destroyed = Callable(self, "_on_train_destroyed")
	_train.on_crew_killed = Callable(self, "_on_train_crew_killed")
	_train.on_shell_landed = Callable(self, "_on_train_shell_landed")
	_train.on_throw_wrench = Callable(_gibs, "throw_wrench")
	_monsters.on_player_hit = Callable(self, "_on_monster_player_hit")
	_monsters.on_fx = Callable(self, "_on_monster_fx")
	_specials.on_player_hit = Callable(self, "_on_special_player_hit")
	_specials.on_blast = Callable(self, "_on_special_blast")
	_specials.on_scrap_spill = Callable(self, "_on_special_scrap_spill")
	_specials.on_hoarder_jackpot = Callable(self, "_on_hoarder_jackpot")
	_specials.on_fx = Callable(self, "_on_special_fx")
	_spawner.on_threat = Callable(self, "_on_threat")
	_biomes = BiomeDirector.new()
	_biomes.name = "BiomeDirector"
	add_child(_biomes)
	_biomes.setup(self)
	_train.on_petrol = _biomes.on_petrol

	_reset_run()
	_set_phase(GamePhase.TITLE)
	_begin_prewarm()
	if is_desktop_creator_available() and OS.get_cmdline_user_args().has("--smoke-creator"):
		call_deferred("_open_smoke_creator")


static func is_desktop_creator_available() -> bool:
	return true


func open_smoke_creator(initial_mask: int = -1) -> void:
	_open_smoke_creator(initial_mask)


func _open_smoke_creator(initial_mask: int = -1) -> void:
	_creator_return_to_dev = _hud != null and _hud.is_dev_mode_open()
	if _creator == null:
		var creator_script := load("res://scripts/smoke_creator_mode.gd") as Script
		_creator = creator_script.new()
		_creator.name = "SmokeCreatorMode"
		add_child(_creator)
		_creator.call("setup", _smoke, _car, _car_model, _enemies, _combat, _effects,
			_gibs, _tracks, _enemy_tracks, _world, _rails, _camera, _audio)
		_creator.connect("exit_requested", _close_smoke_creator)
		_creator.connect("test_drive_requested", _test_drive_from_creator)
		_creator.connect("push_to_dev_requested", _on_creator_push_to_dev)

	var mask := initial_mask
	if mask < 0:
		var owned := SmokeMixtures.owned_mask(_levels)
		mask = owned if owned > 0 else -1
	if _phase != GamePhase.CREATOR:
		_saved_emulate_touch = Input.emulate_touch_from_mouse
		Input.emulate_touch_from_mouse = false
		# The preview shares the world but never steps the train or its trails.
		_train.clear()
	_set_phase(GamePhase.CREATOR)
	_creator.call("enter", mask, _levels)


func _close_smoke_creator() -> void:
	var return_to_dev := _creator_return_to_dev
	_creator_return_to_dev = false
	if _creator != null:
		_creator.call("exit")
	Input.emulate_touch_from_mouse = _saved_emulate_touch
	_return_to_title()
	if return_to_dev and _hud != null:
		_hud.open_dev_mode_screen(DevModeUi.SCREEN_HUB)


func _on_dev_tuning_changed(_id: String) -> void:
	if _car == null:
		return
	_enemies.apply_tuning()
	_derive_stats()
	if _phase in [GamePhase.TITLE, GamePhase.PAUSED]:
		_update_camera(0.0)


func _on_dev_sync_test(url: String) -> void:
	if _dev_sync == null:
		return
	_dev_sync.set_url(url)
	_hud.set_dev_sync_url(_dev_sync.get_url())
	_hud.set_dev_sync_busy(true, "Testing connection to %s..." % _dev_sync.get_url())
	_dev_sync.test_connection()


func _on_dev_sync_push(url: String) -> void:
	if _dev_sync == null:
		return
	_dev_sync.set_url(url)
	_hud.set_dev_sync_url(_dev_sync.get_url())
	_hud.set_dev_sync_busy(true, "Pushing tuning & smoke mixes to dev Mac...")
	_dev_sync.push_to_dev(true)


func _on_dev_sync_pull(url: String) -> void:
	if _dev_sync == null:
		return
	_dev_sync.set_url(url)
	_hud.set_dev_sync_url(_dev_sync.get_url())
	_hud.set_dev_sync_busy(true, "Pulling latest tuning from dev Mac...")
	_dev_sync.pull_from_dev()


func _on_creator_push_to_dev() -> void:
	if _dev_sync == null:
		return
	_dev_sync.push_to_dev(true)


func _on_dev_sync_completed(action: String, ok: bool, message: String, data: Dictionary) -> void:
	if action == "pull" and ok:
		_smoke.sync_mix_tables()
		_on_dev_tuning_changed("*")
	if _hud != null:
		_hud.show_dev_sync_result(ok, message, data)
	if _phase == GamePhase.CREATOR and _creator != null:
		_creator.call("show_sync_toast", ok, message)


func _on_dev_knowledge_add(amount: int) -> void:
	_profile.knowledge = maxi(0, _profile.knowledge + amount)
	_profile.save_profile()
	_run_menus.show_title()
	var sign_str := "+%d" % amount if amount >= 0 else str(amount)
	_hud.show_dev_progress_status(true, "%s Knowledge (now %d unspent)." % [sign_str, _profile.knowledge])


func _on_dev_knowledge_clear() -> void:
	_profile.knowledge = 0
	_profile.save_profile()
	_run_menus.show_title()
	_hud.show_dev_progress_status(true, "Cleared unspent Knowledge to 0.")


func _on_dev_unlock_all_outposts() -> void:
	_profile.unlock_all_outposts()
	_profile.save_profile()
	_run_menus.show_title()
	_hud.show_dev_progress_status(true, "Unlocked all %d outposts." % _profile.unlocked_outposts.size())


func _on_dev_lock_outposts() -> void:
	_profile.lock_all_outposts()
	_profile.save_profile()
	_run_menus.show_title()
	_hud.show_dev_progress_status(true, "Locked outposts back to Desert only.")


func _on_dev_toggle_biome_outposts(biome_index: int) -> void:
	var has_both := _profile.is_unlocked(Route.outpost_id(biome_index, Route.KIND_PATH)) and _profile.is_unlocked(Route.outpost_id(biome_index, Route.KIND_RAIL))
	_profile.set_biome_outposts_unlocked(biome_index, not has_both)
	_profile.save_profile()
	_run_menus.show_title()
	var action := "Locked" if has_both else "Unlocked"
	_hud.show_dev_progress_status(true, "%s %s outposts." % [action, RunUi.biome_title(biome_index)])


func _on_dev_reset_all_progress() -> void:
	_profile.reset()
	_profile.save_profile()
	RunState.clear_save()
	_player_stats.reset_all_time()
	_player_stats.save_stats()
	_apply_meta_stage_switch()
	_hud.show_dev_progress_status(true, "Reset all progress to Driver #1. Saved snapshots were kept.", "__CLEAR__")


func _on_dev_snapshot_save(snap_name: String, overwrite_id: String) -> void:
	var res := MetaSnapshots.save_snapshot(snap_name, _profile, _player_stats, overwrite_id)
	if res.get("ok", false):
		var verb := "Updated" if not overwrite_id.is_empty() else "Saved"
		_hud.show_dev_progress_status(
			true,
			"%s snapshot '%s' (%s)." % [verb, str(res["name"]), str(res["filename"])],
			str(res["id"]),
		)
	else:
		_hud.show_dev_progress_status(false, str(res.get("error", "Could not save snapshot.")))


func _on_dev_snapshot_load(snap_id: String) -> void:
	var res := MetaSnapshots.load_snapshot(snap_id, _profile, _player_stats)
	if res.get("ok", false):
		_apply_meta_stage_switch()
		_hud.show_dev_progress_status(
			true,
			"Loaded snapshot '%s' (%s)." % [str(res["name"]), str(res["filename"])],
			str(res["id"]),
		)
	else:
		_hud.show_dev_progress_status(false, str(res.get("error", "Could not load snapshot.")))


func _on_dev_snapshot_delete(snap_id: String) -> void:
	var res := MetaSnapshots.delete_snapshot(snap_id)
	if res.get("ok", false):
		var clear_active := "__CLEAR__" if snap_id == _hud.get_dev_active_snapshot_id() else ""
		_hud.show_dev_progress_status(true, "Deleted snapshot %s." % str(res["filename"]), clear_active)
	else:
		_hud.show_dev_progress_status(false, str(res.get("error", "Could not delete snapshot.")))


func _apply_meta_stage_switch() -> void:
	_run_menus.close_title_screens()
	if _phase != GamePhase.TITLE:
		_return_to_title()
	else:
		_run = null
		_derive_stats()
		_run_menus.show_title()
	_hud.set_dev_mode_in_run(false)


func _test_drive_from_creator(custom_levels: Dictionary) -> void:
	if _creator != null:
		_creator.call("exit")
	Input.emulate_touch_from_mouse = _saved_emulate_touch
	# A test drive is a throwaway run. One that was under way stays saved at
	# its last outpost.
	_run = null
	_start_run()
	for k: String in custom_levels.keys():
		_levels[k] = int(custom_levels[k])
	_smoke.sync_mix_tables()
	_derive_stats()
	_hp = _stats.max_hp
	_sync_car_attachments()
	_hud.set_loadout(_levels)


func _begin_prewarm() -> void:
	# Render hidden nitro/blast/smoke/vignette shaders for a couple of startup frames
	# so Metal/Vulkan compiles their pipelines on the title screen instead of stalling on first nitro.
	var y := DesertTerrain.ground_height(_car.x, _car.z) + 0.5
	_hud.set_prewarm_shaders(true)
	_effects.prewarm(_car.x, y, _car.z)
	_combat.prewarm_trails(_car.x, y, _car.z)
	_gibs.prewarm(_car.x, y, _car.z)
	_train.prewarm(_car.x, y, _car.z)
	_enemies.prewarm(_car.x, y, _car.z)
	_vehicle_lights.set_prewarm(true, _car.x, y, _car.z)
	_car_model.set_prewarm_flames(true)
	_smoke.set_prewarm(true, _car.x, y, _car.z)
	_prewarm_frames = 3


func _end_prewarm() -> void:
	_prewarm_frames = 0
	_hud.set_prewarm_shaders(false)
	_effects.end_prewarm()
	_combat.end_prewarm_trails()
	_gibs.end_prewarm()
	_train.end_prewarm()
	_enemies.end_prewarm()
	_vehicle_lights.set_prewarm(false)
	_car_model.set_prewarm_flames(false)
	_smoke.set_prewarm(false)


func _input(event: InputEvent) -> void:
	RunUi.note_joypad_event(event)


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var code: Key = event.keycode
	if not OS.has_feature("mobile") and (code == KEY_F11 or ((code == KEY_ENTER or code == KEY_KP_ENTER) and event.alt_pressed)):
		var mode := DisplayServer.window_get_mode()
		if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	if _phase == GamePhase.CREATOR and _creator != null:
		_creator.call("handle_key_input", event)
		if _phase != GamePhase.CREATOR:
			_hud.play_ui_back()
		return
	if code == KEY_F2 and is_desktop_creator_available() and _phase in [GamePhase.TITLE, GamePhase.PLAYING, GamePhase.PAUSED]:
		_hud.play_ui_confirm()
		_open_smoke_creator()
		return
	if _hud.is_editing_layout():
		if event.keycode == KEY_ESCAPE:
			_hud.play_ui_back()
			_hud.end_layout_edit()
		return
	if _hud.is_dev_mode_open():
		var focus := get_viewport().gui_get_focus_owner()
		if focus is LineEdit:
			if code == KEY_ESCAPE:
				focus.release_focus()
			return
		if code == KEY_ESCAPE:
			_hud.play_ui_back()
			_hud.handle_dev_mode_back()
		return
	if _hud.is_debug_open():
		if code == KEY_ESCAPE or code == KEY_QUOTELEFT or code == KEY_F1:
			_hud.play_ui_back()
			_hud.close_debug_screen()
		return
	if _hud.is_build_open():
		if code == KEY_ESCAPE or code == KEY_P:
			_hud.play_ui_back()
			_hud.close_build_screen()
		return
	if code == KEY_M:
		_toggle_mute()
		return
	# The title, outpost and game-over screens have buttons that keyboard and
	# gamepad focus (RunMenus), so their keys never reach here.
	match _phase:
		GamePhase.PLAYING:
			if code == KEY_ESCAPE or code == KEY_P:
				_hud.play_ui_back()
				_set_phase(GamePhase.PAUSED)
			elif code == KEY_QUOTELEFT or code == KEY_F1:
				_hud.play_ui_confirm()
				_set_phase(GamePhase.PAUSED)
				_hud.open_debug_screen(_levels)
		GamePhase.PAUSED:
			if code == KEY_QUOTELEFT or code == KEY_F1:
				_hud.play_ui_confirm()
				_hud.open_debug_screen(_levels)
			elif code == KEY_ESCAPE or code == KEY_P or code == KEY_ENTER or code == KEY_KP_ENTER:
				_hud.play_ui_confirm()
				_set_phase(GamePhase.PLAYING)
		GamePhase.LEVELUP:
			if code == KEY_A or code == KEY_LEFT or code == KEY_W or code == KEY_UP:
				_hud.move_selection(-1)
			elif code == KEY_D or code == KEY_RIGHT or code == KEY_S or code == KEY_DOWN:
				_hud.move_selection(1)
			elif code == KEY_ENTER or code == KEY_KP_ENTER or code == KEY_SPACE:
				_hud.confirm_selection()


func _process(delta: float) -> void:
	var dt := minf(delta, MAX_FRAME_SECONDS)
	_clock += dt
	_hud.set_controller_mode(_controller_connected())
	_poll_gamepad_menus()

	match _phase:
		GamePhase.TITLE:
			_idle(dt)
		GamePhase.PLAYING:
			_simulate(dt)
		GamePhase.LEVELUP:
			_pick_guard = maxf(0.0, _pick_guard - dt)
		GamePhase.PAUSED:
			pass
		GamePhase.DYING:
			_death_timer -= dt
			_idle(dt)
			if _death_timer <= 0.0:
				_set_phase(GamePhase.GAMEOVER)
		GamePhase.GAMEOVER, GamePhase.OUTPOST:
			_idle(dt)
		GamePhase.CREATOR:
			if _creator != null:
				_creator.call("step", dt, _clock)

	var driving := _phase == GamePhase.PLAYING
	_audio.drive(
		dt,
		SimMath.saturate(_car.speed / _stats.top_speed),
		_last_throttle if driving else 0.0,
		_smoke_output,
		_nitro_level,
		driving,
	)
	_audio.flame(dt, _combat.flame_firing, driving)
	_music.follow(_phase, Route.biome_id_at(_car.x, _car.z), _time, dt)
	_hud.set_rush(_nitro_view if driving else 0.0)
	_look.follow(Route.look_blend_at(_car.x, _car.z))
	_look.show_run_time(0.0 if _phase == GamePhase.TITLE else _time)
	if _prewarm_frames > 0:
		_prewarm_frames -= 1
		if _prewarm_frames == 0:
			_end_prewarm()
	else:
		_vehicle_lights.show_lamps(_look.lamps_on, _car, _enemies.active)


func _active_joypad() -> int:
	return RunUi.active_joypad()


func _controller_connected() -> bool:
	return _active_joypad() >= 0


func _on_viewport_resized() -> void:
	_sync_orientation_camera()
	if _camera != null and _biomes != null:
		_update_camera(0.0)


func _sync_orientation_camera() -> void:
	_is_landscape = true
	if _env != null:
		_env.fog_depth_begin = FOG_START_LANDSCAPE
		_env.fog_depth_end = FOG_END_LANDSCAPE
	if _sun != null:
		_sun.directional_shadow_max_distance = 190.0


func _poll_gamepad_menus() -> void:
	if _phase == GamePhase.CREATOR:
		return
	var pad := _active_joypad()
	if pad < 0:
		_prev_confirm_pad = false
		_prev_cancel_pad = false
		_prev_pause_pad = false
		_prev_menu_dir = 0
		return
	var pad_confirm := Input.is_joy_button_pressed(pad, JOY_BUTTON_A)
	var pad_cancel := Input.is_joy_button_pressed(pad, JOY_BUTTON_B)
	var pad_pause := Input.is_joy_button_pressed(pad, JOY_BUTTON_START)
	var stick_x := Input.get_joy_axis(pad, JOY_AXIS_LEFT_X)
	var dir := 0
	if stick_x < -0.5 or Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_LEFT):
		dir = -1
	elif stick_x > 0.5 or Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_RIGHT):
		dir = 1

	var confirm_edge := pad_confirm and not _prev_confirm_pad
	var cancel_edge := pad_cancel and not _prev_cancel_pad
	var pause_edge := pad_pause and not _prev_pause_pad
	var dir_edge := dir if dir != _prev_menu_dir else 0
	_prev_confirm_pad = pad_confirm
	_prev_cancel_pad = pad_cancel
	_prev_pause_pad = pad_pause
	_prev_menu_dir = dir

	if _hud.is_editing_layout():
		# The menus are hidden behind the editor. Start or B closes it, as Escape does.
		if pause_edge or cancel_edge:
			_hud.play_ui_back()
			_hud.end_layout_edit()
		return
	if _hud.is_dev_mode_open():
		if pause_edge or cancel_edge:
			_hud.play_ui_back()
			_hud.handle_dev_mode_back()
		return
	if _hud.is_debug_open():
		if pause_edge or cancel_edge:
			_hud.play_ui_back()
			_hud.close_debug_screen()
		return
	if _hud.is_build_open():
		if pause_edge or cancel_edge:
			_hud.play_ui_back()
			_hud.close_build_screen()
		return
	if _hud.is_stats_open():
		if pause_edge or cancel_edge:
			_hud.play_ui_back()
			_hud.close_stats_screen()
		return

	# A goes to whichever button has focus on the title, pause, outpost and
	# game-over screens (RunMenus), so only Start / B are read here for those.
	match _phase:
		GamePhase.PLAYING:
			if pause_edge:
				_hud.play_ui_back()
				_set_phase(GamePhase.PAUSED)
		GamePhase.PAUSED:
			if pause_edge or cancel_edge:
				_hud.play_ui_confirm()
				_set_phase(GamePhase.PLAYING)
		GamePhase.LEVELUP:
			if dir_edge != 0:
				_hud.move_selection(dir_edge)
			if confirm_edge:
				_hud.confirm_selection()


func _toggle_pause() -> void:
	if _phase == GamePhase.PLAYING:
		_set_phase(GamePhase.PAUSED)
	elif _phase == GamePhase.PAUSED:
		_set_phase(GamePhase.PLAYING)


func _toggle_mute() -> void:
	_audio.toggle_mute()
	_hud.set_muted(_audio.muted)


# The only writer of _phase. See GamePhase for the transitions.
func _set_phase(new_phase: int) -> void:
	if _prewarm_frames > 0 and new_phase != GamePhase.TITLE:
		_end_prewarm()
	_phase = new_phase
	var trails_paused := new_phase == GamePhase.PAUSED or new_phase == GamePhase.LEVELUP
	_combat.set_trails_paused(trails_paused)
	_car_model.set_trails_paused(trails_paused)
	_train.set_trails_paused(trails_paused)
	_monsters.set_trails_paused(trails_paused)
	if new_phase == GamePhase.PLAYING:
		# Nitro and dash fire on a press seen during play. A button already down
		# when play starts or resumes (gamepad A confirms menus and is also
		# nitro) has to be let go and pressed again.
		_prev_nitro_key = true
		_prev_reverse_dash_input = true
		# However the phone is held now becomes straight ahead.
		if _hud.is_gyro_steering():
			_stabilizer.recenter()
			_gyro_was_on = true
			_gyro_zone = GYRO_ZONE_CENTER
		_touch_zone = GYRO_ZONE_CENTER
		_touch_sign = 0.0
		_hb_was_held = false
	if new_phase != GamePhase.PLAYING:
		var pad := _active_joypad()
		if pad >= 0:
			Input.stop_joy_vibration(pad)
		if _dashing():
			_end_reverse_dash()
	_hud.show_phase(new_phase)
	if new_phase == GamePhase.GAMEOVER:
		_hud.show_game_over_stats(float(_run_result.get("seconds", _time)), int(_run_result.get("kills", _kills)), int(_run_result.get("level", _level)))
		_hud.show_run_end(_run_result)
	if _run_menus != null:
		_run_menus.show_phase(new_phase)


# --- Runs and rounds. See design/PLAN.md, RunState and GamePhase. ---

# A new run sets out from `outpost_id` and opens in that outpost's screen. A
# run that was saved ends first, as abandoning it at its last outpost would.
# The Debug Menu's run row comes here too, with any outpost, locked or not.
func _begin_run(outpost_id: String) -> void:
	var saved := RunState.load_saved()
	if saved != null:
		saved.finish(_profile, RunState.END_ABANDONED, 1, 0.0, 0)
	_run = RunState.begin(outpost_id)
	_run.save()
	_player_stats.begin_run()
	_enter_outpost(_run.visit_without_arriving())


# Resumes the saved run in the outpost it was saved at.
func _continue_run() -> void:
	var saved := RunState.load_saved()
	if saved == null:
		_run_menus.show_title()
		return
	_run = saved
	_player_stats.begin_run()
	_enter_outpost(_run.visit_without_arriving())


func _enter_outpost(visit: Dictionary) -> void:
	if not visit.has("levels"):
		visit["levels"] = _run.levels.duplicate() if _run != null else _levels.duplicate()
	_set_phase(GamePhase.OUTPOST)
	_run_menus.open_outpost(_run, visit)


# Drive On: the next round starts from the outpost the run is at.
func _drive_on() -> void:
	if _phase != GamePhase.OUTPOST or _run == null:
		return
	_run_menus.close_outpost()
	_run.save()
	_start_run()


# Starts the round at the run's outpost: the clock at 0, the car at level 1
# with nothing fitted and full health, and the biome that outpost opens into
# laid out east of the origin. The tools and the creator's test drive call
# this with no run under way, and get a throwaway one in the Desert.
func _start_run() -> void:
	if _run == null or _run.ended:
		_run = RunState.new()
		_run.transient = true
		_player_stats.begin_run()
	_sync_orientation_camera()
	_reset_run()
	_set_phase(GamePhase.PLAYING)


# The round ends in `outpost_id`: the outpost pays for the levels reached, the
# run is saved there, and its screen opens.
func _park(outpost_id: String) -> void:
	_forced_park = ""
	_cancel_nitrous()
	_car.vx = 0.0
	_car.vz = 0.0
	_car.yaw_rate = 0.0
	_smoke_output = 0.0
	_audio.level_up()
	_enter_outpost(_run.arrive(outpost_id, _level, _time, _kills, _hp / maxf(1.0, _stats.max_hp), _levels, _scrap))


# Every way a run ends comes through here: the car destroyed, the run
# abandoned from the pause screen, or the final boss beaten. Its points become
# Knowledge and its save is deleted. A destroyed car reaches the game-over
# screen by way of DYING (_die); the others go straight there.
func _finish_run(reason: String) -> void:
	if _run == null or _run.ended:
		return
	_run_result = _run.finish(_profile, reason, _level, _time, _kills)
	_player_stats.note_run_result(_run_result)
	_player_stats.end_run(float(_run_result["seconds"]), int(_run_result["kills"]), int(_run_result["level"]))
	if reason != RunState.END_DIED:
		_cancel_nitrous()
		_smoke_output = 0.0
		_set_phase(GamePhase.GAMEOVER)


# Back to the title. A finished run is gone. One left from the pause screen
# stays saved at its last outpost, and Continue picks it up from there.
func _return_to_title() -> void:
	_run = null
	_run_result = {}
	_run_menus.close_outpost()
	_reset_run()
	_set_phase(GamePhase.TITLE)


# Called by the nemesis schedule when a nemesis of `biome_id` dies. `tier`
# counts the copies, from 1 for the one that arrives at midnight. Banks bonus
# upgrade points for the next outpost and opens both outposts at the far end
# of that biome as places to start a run; Hell's pays Knowledge instead.
func nemesis_killed(biome_id: String, tier: int) -> void:
	if _run == null or _run.ended:
		return
	var reward := _run.claim_nemesis(_profile, biome_id, tier)
	_run_menus.announce(RunMenus.nemesis_words(reward))


# Called when the final boss at the end of Hell dies: the run is won.
func win_run() -> void:
	_finish_run(RunState.END_WON)


# The Debug Menu's Park Now: ends the round at the next path outpost, by the
# same route as driving into it. Hell has none, so there it wins the run.
func _debug_park() -> void:
	if _run == null or _run.ended or _phase != GamePhase.PAUSED:
		return
	if _run.biome_index() >= Route.BIOME_ORDER.size() - 1:
		win_run()
		return
	_forced_park = Route.outpost_id(_run.biome_index() + 1, Route.KIND_PATH)
	_set_phase(GamePhase.PLAYING)


# The car's numbers: the round's upgrades, with the run's chassis and the
# profile's Knowledge multiplied on top.
func _derive_stats() -> void:
	_stats = Upgrades.derive_stats(_levels)
	Chassis.apply(_stats, _run, _profile)
	Upgrades.apply_to_car(_car, _stats)


func _reset_run() -> void:
	if _prewarm_frames > 0:
		_end_prewarm()
	if _run != null and not _run.ended:
		_levels = _run.levels.duplicate()
		_level = _run.level
		_scrap = _run.scrap
	else:
		_levels = Upgrades.empty_levels()
		_level = 1
		_scrap = 0.0
	_derive_stats()
	_hp = _stats.max_hp
	_kills = 0
	_time = 0.0
	_invulnerable = 0.0
	_shake = 0.0
	_haptic_echo_timer = 0.0
	_train_haptic_cd = 0.0
	_train_haptic_prio = 0
	_train_ring_cd = 0.0
	_blast_clock = 0.0
	_blast_seq = 0
	_ready_blasts.clear()
	_ready_start = 0
	_ready_count = 0
	_immature_blasts.clear()
	_surge_hits.clear()
	_next_crate = _roll_crate_interval()
	_nitro_state = NITRO_IDLE
	# Whole tanks, and what is left over as charge already in the next one.
	var start_tanks := int(floor(_stats.nitro_start_tanks + 0.0001))
	_nitro_tanks = mini(start_tanks, _stats.nitro_max_tanks)
	_nitro_charge = 0.0 if _nitro_tanks >= _stats.nitro_max_tanks else clampf(_stats.nitro_start_tanks - float(start_tanks), 0.0, 0.999)
	_forced_park = ""
	_nitro_burn = 0.0
	_nitro_level = 0.0
	_nitro_view = 0.0
	_nitro_view_vel = 0.0
	_nitro_pull = 0.0
	_nitro_pull_vel = 0.0
	_nitro_kick = 0.0
	_flame_acc = 0.0
	_dash_state = DASH_READY
	_reverse_dash_cooldown = 0.0
	_reverse_dash_distance = 0.0
	_reverse_dash_time = 0.0
	_dust_acc = 0.0
	_oil_leak_acc = 0.0
	_napalm_timer = 0.0
	_ram_shock_cooldown = 0.0
	_ram_shocks.clear()
	_prev_oil_pos = Vector2.ZERO
	_has_prev_oil_pos = false
	_smoke_output = 0.0
	_smoke_acc.fill(0.0)

	_car.reset()
	_car.heading = Route.START_HEADING
	_car_model.clear_trails()
	_enemies.clear()
	_spawner.reset()
	_biomes.reset()
	_train.clear()
	_depots_met = 0
	_combat.clear()
	_effects.clear()
	_gibs.clear()
	_track_time = 0.0
	_tracks.set_time(0.0)
	_tracks.clear_tracks()
	_enemy_tracks.set_time(0.0)
	_enemy_tracks.clear_tracks()
	_smoke.clear()
	# The corridor and the railway are laid out afresh each round, before the
	# world that builds around them. The round's outpost is at the origin.
	Route.generate(_run.run_seed if _run != null else 0, _run.outpost_id if _run != null else Route.outpost_id(0, Route.KIND_PATH))
	Rails.generate()
	_world.reset_world()
	# Initial scenery culling must use the new origin, even on a distant retry.
	_snap_camera()
	_world.update_around(0.0, 0.0)
	_rails.reset()
	_rails.update_around(0.0, 0.0)
	_remember_wheels()

	_car_model.visible = true
	_car_model.wear(_levels)
	_car_model.set_chassis_of(get("_run"))
	_hud.set_loadout(_levels)
	_hud.set_nitro(_nitro_tanks, _stats.nitro_max_tanks, 0.0, false)
	_hud.set_reverse_dash(GameHud.DASH_SHOW_READY, 0.0, DevTuning.reverse_dash_cooldown)
	_hud.clear_enemy_health_bars()
	_hud.clear_xp_popups()
	_hud.reset_car_arcs(Vector3(_car.x, DesertTerrain.ground_height(_car.x, _car.z) + 0.85, -_car.z), _camera)
	_hud.set_frame(_hp, _stats.max_hp, _scrap / maxf(1.0, Upgrades.scrap_needed(_level)), _level, 0.0, 0, 0.0, 0.0, Engine.get_frames_per_second())


func _idle(dt: float) -> void:
	if _phase == GamePhase.TITLE:
		_biomes.stage_next(Biomes.at_index(0))
	elif _phase == GamePhase.OUTPOST and _run != null:
		_biomes.stage_next(Biomes.at_index(Route.outpost_biome(_run.outpost_id)))
	_track_time += dt
	_tracks.set_time(_track_time)
	_enemy_tracks.set_time(_track_time)
	_world.step_world(dt, _car.x, _car.z)
	_effects.update_effects(dt)
	if _prewarm_frames == 0:
		_gibs.update_gibs(dt, _smoke)
	_update_smoke(dt)
	_update_car_visuals(dt)
	_view_roll = SimMath.damp(_view_roll, 0.0, 4.0, dt)
	_update_camera(dt)
	if _prewarm_frames == 0:
		_enemies.render_all(_clock)
	_train.render(_clock)
	_combat.render_all(_clock)


func _simulate(dt: float) -> void:
	Perf.begin()
	_time += dt
	_track_time += dt
	_tracks.set_time(_track_time)
	_enemy_tracks.set_time(_track_time)
	_invulnerable -= dt

	# Gather controls from True Twin-Stick Touch (Left Drive + Right Rear-Drift) + Keyboard + Gamepad
	var key_left := Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
	var key_right := Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
	var key_throttle := Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	var key_brake := Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	var key_handbrake := Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_SHIFT)
	var key_nitro := Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_N) or Input.is_key_pressed(KEY_F)
	var key_dash := Input.is_key_pressed(KEY_X) or Input.is_key_pressed(KEY_C)

	_brake_haptic_cd = maxf(0.0, _brake_haptic_cd - dt)
	_hb_haptic_cd = maxf(0.0, _hb_haptic_cd - dt)
	_train_ring_cd = maxf(0.0, _train_ring_cd - dt)
	if _train_haptic_cd > 0.0:
		_train_haptic_cd = maxf(0.0, _train_haptic_cd - dt)
		if _train_haptic_cd <= 0.0:
			_train_haptic_prio = 0
	if _haptic_echo_timer > 0.0:
		_haptic_echo_timer -= dt
		if _haptic_echo_timer <= 0.0:
			_haptic(_haptic_echo_ms, _haptic_echo_amp)
	var pad_id := _active_joypad()
	var pad_connected := pad_id >= 0
	var pad_steer := 0.0
	var pad_throttle := 0.0
	var pad_brake := 0.0
	var pad_handbrake := false
	var pad_handbrake_amount := 0.0
	var pad_nitro := false
	var pad_dash := false
	var pad_tail_drift_1d := 0.0
	if pad_connected:
		var sx := Input.get_joy_axis(pad_id, JOY_AXIS_LEFT_X)
		var pad_dz := maxf(0.10, _steer_deadzone())
		var abs_sx := absf(sx)
		if _is_pro_controls():
			# Controller Pro Mode (default): full-range pure steering + separate
			# handbrake button (RB / B / X).
			if abs_sx > pad_dz:
				var steer_full := clampf(1.0 / maxf(0.1, _steer_sensitivity()), pad_dz + 0.08, 1.0)
				var norm := clampf((abs_sx - pad_dz) / maxf(0.05, steer_full - pad_dz), 0.0, 1.0)
				pad_steer = pow(norm, _steer_expo()) * signf(sx)
		else:
			# Smart Drift mode: inner stick steers, outer stick progressively ramps handbrake.
			if abs_sx > pad_dz:
				var steer_full := clampf(DevTuning.drift_pad_steer_full / maxf(0.1, _steer_sensitivity()), pad_dz + 0.08, 0.96)
				var norm := clampf((abs_sx - pad_dz) / maxf(0.05, steer_full - pad_dz), 0.0, 1.0)
				pad_steer = pow(norm, _steer_expo()) * signf(sx)
			pad_handbrake_amount = _drift_bar_handbrake(abs_sx)
		var rx := Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_X)
		if absf(rx) > 0.14:
			pad_tail_drift_1d = clampf((absf(rx) - 0.14) / 0.86, 0.0, 1.0) * signf(rx)
		var rt := Input.get_joy_axis(pad_id, JOY_AXIS_TRIGGER_RIGHT)
		var lt := Input.get_joy_axis(pad_id, JOY_AXIS_TRIGGER_LEFT)
		pad_throttle = clampf((rt - 0.05) / 0.95, 0.0, 1.0) if rt > 0.05 else 0.0
		pad_brake = clampf((lt - 0.05) / 0.95, 0.0, 1.0) if lt > 0.05 else 0.0
		pad_handbrake = (
			Input.is_joy_button_pressed(pad_id, JOY_BUTTON_B)
			or Input.is_joy_button_pressed(pad_id, JOY_BUTTON_X)
			or Input.is_joy_button_pressed(pad_id, JOY_BUTTON_RIGHT_SHOULDER)
		)
		if pad_handbrake:
			pad_handbrake_amount = 1.0
		pad_nitro = Input.is_joy_button_pressed(pad_id, JOY_BUTTON_A)
		pad_dash = (
			Input.is_joy_button_pressed(pad_id, JOY_BUTTON_Y)
			or Input.is_joy_button_pressed(pad_id, JOY_BUTTON_LEFT_SHOULDER)
		)

	var brake := maxf(pad_brake, 1.0 if key_brake else 0.0)
	var handbrake := key_handbrake or pad_handbrake
	var handbrake_amount := maxf(pad_handbrake_amount, 1.0 if handbrake else 0.0)
	var steer := 0.0
	var throttle := 0.0

	var manual_drive := pad_connected or key_left or key_right or key_throttle or key_brake or key_handbrake
	if manual_drive:
		_left_in_brake_zone = false
		_hb_was_held = false
		_second_thumb_hold = 0.0
		_touch_zone = GYRO_ZONE_CENTER
		_touch_sign = 0.0
		_touch_detent_cd = maxf(0.0, _touch_detent_cd - dt)
		var key_steer := (1.0 if key_right else 0.0) - (1.0 if key_left else 0.0)
		steer = pad_steer if absf(pad_steer) > 0.01 else key_steer
		if brake <= 0.0:
			throttle = 1.0 if key_throttle else pad_throttle
	else:
		var touch_in := _sample_touch_drive(dt)
		steer = touch_in.x
		throttle = touch_in.y
		brake = maxf(brake, touch_in.z)
		handbrake_amount = maxf(handbrake_amount, _sample_touch_handbrake())
	var gyro_in := _apply_gyro_steer(dt, steer, key_left, key_right)
	steer = gyro_in.x
	handbrake_amount = maxf(handbrake_amount, gyro_in.y)
	if autopilot.is_valid():
		var piloted: Vector3 = autopilot.call(dt)
		steer = piloted.x
		throttle = piloted.y
		brake = piloted.z
	_hud.set_drive_feedback(throttle, brake)

	var drift_sign := -1.0 if _hud.is_drift_inverted() else 1.0
	var tail_drift_1d := pad_tail_drift_1d * drift_sign if pad_connected else 0.0

	var dash_pressed_now := key_dash or pad_dash
	var dash_trigger := (dash_pressed_now and not _prev_reverse_dash_input) or _hud.consume_touch_reverse_dash()
	_prev_reverse_dash_input = dash_pressed_now
	var reverse_dashing := _update_reverse_dash(dt, dash_trigger)

	var nitro_pressed_now := key_nitro or pad_nitro
	var nitro_trigger := (nitro_pressed_now and not _prev_nitro_key) or _hud.consume_touch_nitro()
	_prev_nitro_key = nitro_pressed_now
	var boost := 0.0 if reverse_dashing else _update_nitrous(dt, nitro_trigger)

	_last_handbrake = handbrake_amount > 0.05
	_last_tail_drifting = (
		_last_handbrake
		or absf(tail_drift_1d) > DRIFT_STICK_DEADZONE
		or (_car.speed > 6.0 and absf(_car.get_drift_angle()) > deg_to_rad(18.0))
	)
	_last_throttle = 0.0 if reverse_dashing else throttle

	var prev_x := _car.x
	var prev_z := _car.z
	_biomes.before_car_step()
	_car.step(dt, throttle, brake, steer, _last_handbrake, boost, tail_drift_1d, handbrake_amount)
	_biomes.after_car_step(dt)
	Perf.mark("input+car")
	_collide_car_with_world()
	_collide_car_with_train()
	if _dashing():
		var moved_x := _car.x - prev_x
		var moved_z := _car.z - prev_z
		_reverse_dash_distance += sqrt(moved_x * moved_x + moved_z * moved_z)
		if _reverse_dash_distance >= DevTuning.reverse_dash_distance:
			_end_reverse_dash()
	_check_drift_gates(dt, prev_x, prev_z)
	_player_stats.tick(dt, _car, Vector2(_car.x - prev_x, _car.z - prev_z).length(), _last_tail_drifting, boost > 0.01)
	_world.update_around(_car.x, _car.z)
	_rails.update_around(_car.x, _car.z)
	Perf.mark("world.collide+chunks")

	_emit_tyre_smoke(dt)
	_emit_oil_leak(dt)
	_emit_exhaust_flames(dt)
	_light_napalm_trail(dt)
	Perf.mark("emit_smoke")
	_spawner.update(dt, _time, _car, _enemies)
	_biomes.update(dt, _time)
	Perf.mark("spawner")
	_enemies.update_enemies(
		dt,
		_car,
		_stats,
		_world,
		_smoke,
		EnemySystem.Spawner.damage_scale_at(_time),
		_cb_player_hit,
		_cb_wreck,
		_cb_bump,
		_cb_scrape,
		_cb_kill,
		_cb_throw_pipe,
		_enemy_tracks,
		_track_time,
		_cb_akira,
		_cb_throw_molotov,
	)
	_monsters.update(dt, _car, _smoke, EnemySystem.Spawner.damage_scale_at(_time))
	_specials.update(dt, _time, _car, _smoke, EnemySystem.Spawner.damage_scale_at(_time))
	Perf.mark("enemies.update")
	_resolve_ram_shocks(dt)
	_resolve_smoke_reactions()
	_torch_with_exhaust(dt)
	_train.update(dt, _car, _smoke, _gibs, _enemies, EnemySystem.Spawner.damage_scale_at(_time), _stats.smoke_damage)
	Perf.mark("train.update")
	_world.step_world(dt, _car.x, _car.z)
	_process_wreck_events()
	Perf.mark("world.step")
	# Drift Dynamo: every weapon cycles faster while the car is sliding.
	var slide := SimMath.saturate(_car.slide_intensity())
	_combat.cycle_scale = 1.0 + _stats.drift_haste * slide
	_combat.update_gun(dt, _car, _stats, _enemies, _cb_shot)
	_train.absorb_bullets(_combat._fast)
	Perf.mark("combat.gun")
	_combat.update_explosives(
		dt,
		_car,
		_stats,
		_enemies,
		_world,
		_smoke,
		_cb_explode,
		_cb_mine_drop,
		_cb_grenade_toss,
		_cb_grenade_kick,
	)
	Perf.mark("combat.explosives")
	_combat.update_nets(dt, _car, _stats, _enemies, _cb_net_launch, _cb_net_land, _cb_net_pop)
	Perf.mark("combat.nets")
	_combat.update_flamethrower(dt, _car, _stats, _enemies, _smoke, _gibs, _cb_oil_ignite, _train)
	Perf.mark("combat.flame")
	_combat.update_saws(dt, _car, _stats, _enemies, _cb_saw_hit, _train)
	_combat.update_coil(dt, _car, _stats, _enemies, slide, _cb_arc, _train)
	_combat.update_rockets(dt, _car, _stats, _enemies, _smoke, _cb_explode, _cb_rocket_launch, _train)
	Perf.mark("combat.new_weapons")
	_enemies.sweep_dead(_cb_wreck, _cb_kill)
	_update_blasts(dt)
	_gather_nitrous(dt, slide)
	_update_crates(dt)
	_combat.update_pickups(dt, _car, _stats.magnet_radius, _cb_collect)
	Perf.mark("sweep+blasts+pickups")

	_effects.update_effects(dt)
	Perf.mark("effects")
	_gibs.update_gibs(dt, _smoke, _car, _cb_pipe_hit)
	Perf.mark("gibs")
	_update_smoke(dt)
	Perf.mark("smoke.update")
	_update_car_visuals(dt)
	_update_camera(dt)
	Perf.mark("car_visuals+camera")
	_enemies.render_all(_clock)
	_train.render(_clock)
	Perf.mark("enemies.render")
	_combat.render_all(_clock)
	Perf.mark("combat.render")
	_tracks.flush()
	_enemy_tracks.flush()
	Perf.mark("tracks.flush")

	var needed := Upgrades.scrap_needed(_level)
	_hud.set_frame(
		_hp,
		_stats.max_hp,
		_scrap / needed,
		_level,
		_time,
		_kills,
		_car.speed * 3.6,
		_smoke_output,
		Engine.get_frames_per_second(),
	)
	# The War Train adds its warning marker and its weak points' health bars.
	var threats: Array = _spawner.threats if _train.threats.is_empty() else _spawner.threats + _train.threats
	var bar_owners: Array = _enemies.active if _train.health_bars.is_empty() else _enemies.active + _train.health_bars
	_hud.set_enemy_indicators(_enemies.active, threats, _combat.pickup_indicators(), _car, _camera)
	_hud.set_enemy_health_bars(bar_owners, _camera, _world.get_loose_bodies())
	var arcs_drifting := _last_tail_drifting or _last_handbrake or absf(_car.rear_slip_speed) > ARCS_REAR_SLIP_SPEED
	_hud.update_car_arcs(
		dt,
		Vector3(_car.x, DesertTerrain.ground_height(_car.x, _car.z) + 0.85, -_car.z),
		_camera,
		arcs_drifting,
		_car.lateral_speed,
		_shake,
	)
	_hud.update_xp_popups(dt, Vector3(_car.x, DesertTerrain.ground_height(_car.x, _car.z) + 0.85, -_car.z), _camera)
	Perf.mark("hud.frame+indicators")
	_hud.set_threats(threats, _cam_foreshortening, _cam_yaw, _view_roll)
	# The gauge shows the burn draining, else a full bank, else the next tank charging.
	var nitro_burning := _nitro_state == NITRO_BURNING
	var nitro_fill := 0.0
	if nitro_burning:
		nitro_fill = _nitro_burn / maxf(0.1, _stats.nitro_seconds)
	elif _nitro_tanks >= _stats.nitro_max_tanks:
		nitro_fill = 1.0
	else:
		nitro_fill = _nitro_charge
	_hud.set_nitro(_nitro_tanks, _stats.nitro_max_tanks, nitro_fill, nitro_burning)
	_hud.set_reverse_dash(_dash_show(), _reverse_dash_cooldown, DevTuning.reverse_dash_cooldown)
	_run_menus.show_route(_car, _camera)
	Perf.mark("hud.threats+nitro")

	var parked := _forced_park if not _forced_park.is_empty() else Route.outpost_parked_in(_car.x, _car.z, _car.speed)
	if _hp <= 0.0:
		_die()
	elif not parked.is_empty():
		_park(parked)
	elif _scrap >= needed:
		_scrap -= needed
		_level += 1
		_audio.level_up()
		_hud.open_level_up(Upgrades.roll_choices(_levels, 3, _level), _levels)
		_pick_guard = LEVEL_UP_PICK_GUARD
		_set_phase(GamePhase.LEVELUP)


func _steer_deadzone() -> float:
	return _hud.get_steer_deadzone() if _hud != null else DRIFT_STICK_DEADZONE


func _steer_sensitivity() -> float:
	return _hud.get_steer_sensitivity() if _hud != null else 1.0


func _steer_expo() -> float:
	return _hud.get_steer_expo() if _hud != null else DevTuning.drift_pad_steer_expo


func _is_pro_controls() -> bool:
	return _hud.is_pro_controls() if _hud != null else false


func _are_haptic_detents_enabled() -> bool:
	return _hud.are_haptic_detents_enabled() if _hud != null else false


func _effective_steer_full(dz: float, for_gyro: bool = false) -> float:
	var pro := _is_pro_controls()
	if for_gyro:
		# Gyro sensitivity already scales the phone's full-tilt roll range.
		return 1.0 if pro else maxf(dz + 0.05, DevTuning.drift_pad_steer_full)
	var sens := maxf(0.1, _steer_sensitivity())
	if pro:
		return clampf(1.0 / sens, dz + 0.08, 1.0)
	return clampf(DevTuning.drift_pad_steer_full / sens, dz + 0.08, 0.96)


# Blends tilt steering (x) and tilt drift handbrake (y) in under any
# stick/key/drift-bar steer, and drives the camera roll.
func _apply_gyro_steer(dt: float, steer: float, key_left: bool, key_right: bool) -> Vector2:
	var gyro_on := _hud.is_gyro_steering()
	if gyro_on and not _gyro_was_on:
		_stabilizer.recenter()
		_gyro_zone = GYRO_ZONE_CENTER
	_gyro_was_on = gyro_on
	if not gyro_on:
		_view_roll = SimMath.damp(_view_roll, 0.0, 8.0, dt)
		return Vector2(steer, 0.0)
	# Without an IMU (desktop) A/D tilt a virtual phone, previewing the counter-rotation.
	_stabilizer.update(dt, key_left, key_right)
	_view_roll = _stabilizer.display_roll
	if absf(steer) > 0.01 or not _stabilizer.has_hardware_imu:
		return Vector2(steer, 0.0)
	var range_deg := clampf(DevTuning.gyro_pad_range_deg / maxf(0.1, _steer_sensitivity()), 15.0, 90.0)
	var x := clampf(_stabilizer.roll / deg_to_rad(range_deg), -1.0, 1.0)
	_update_gyro_detents(dt, absf(x))
	var hb := 0.0 if _is_pro_controls() else _drift_bar_handbrake(absf(x))
	return Vector2(_drift_bar_steer(x, true), hb)


func _classify_detent_zone(mag: float, prev_zone: int, for_gyro: bool = false) -> int:
	var dz := _steer_deadzone()
	var center_edge := maxf(0.025, dz)
	var center_hyst := minf(GYRO_DETENT_HYST, center_edge * 0.45)
	if _is_pro_controls():
		var lock_edge := maxf(center_edge + 0.08, minf(0.96, _effective_steer_full(dz, for_gyro)))
		var zone := GYRO_ZONE_CENTER
		if mag >= lock_edge:
			zone = GYRO_ZONE_LOCK
		elif mag > center_edge:
			zone = GYRO_ZONE_TURNING
		if zone < prev_zone:
			if prev_zone == GYRO_ZONE_LOCK and mag > lock_edge - GYRO_DETENT_HYST:
				zone = GYRO_ZONE_LOCK
			elif prev_zone == GYRO_ZONE_TURNING and mag > center_edge - center_hyst:
				zone = GYRO_ZONE_TURNING
		return zone
	var lock_edge := DevTuning.drift_pad_lock
	var zone := GYRO_ZONE_CENTER
	if mag >= lock_edge:
		zone = GYRO_ZONE_LOCK
	elif mag >= GameHud.DRIFT_PAD_GRIP_ZONE:
		zone = GYRO_ZONE_DRIFT
	elif mag > center_edge:
		zone = GYRO_ZONE_TURNING
	# Hysteresis: only step down a zone once clearly past its edge.
	if zone < prev_zone:
		var edges := [center_edge, GameHud.DRIFT_PAD_GRIP_ZONE, lock_edge]
		var held_edge: float = edges[prev_zone - 1]
		var h := center_hyst if prev_zone == GYRO_ZONE_TURNING else GYRO_DETENT_HYST
		if mag > held_edge - h:
			zone = prev_zone
	return zone


func _play_zone_detent(zone: int, prev: int, cd: float) -> bool:
	if zone > prev:
		# Stepping out: each threshold reached gets its own click (drift and lock
		# always fire; the light centre tick respects the cooldown).
		if zone == GYRO_ZONE_LOCK:
			_haptic_detent(GYRO_HAPTIC_LOCK)
			if _haptics != null:
				_haptics.call("play", 0.7, 0.0, GYRO_LOCK_RUMBLE_SECONDS)
			return true
		if zone == GYRO_ZONE_DRIFT:
			_haptic_detent(GYRO_HAPTIC_DRIFT)
			return true
		if cd <= 0.0:
			_haptic_detent(GYRO_HAPTIC_LEAVE_CENTER)
			return true
		return false
	if zone == GYRO_ZONE_CENTER and cd <= 0.0:
		_haptic_detent(GYRO_HAPTIC_CENTER)
		return true
	return false # Easing out of drift or lock: silent.


func _update_gyro_detents(dt: float, mag: float) -> void:
	_gyro_detent_cd = maxf(0.0, _gyro_detent_cd - dt)
	if not _are_haptic_detents_enabled():
		_gyro_zone = GYRO_ZONE_CENTER
		return
	var zone := _classify_detent_zone(mag, _gyro_zone, true)
	if zone == _gyro_zone:
		return
	var prev := _gyro_zone
	_gyro_zone = zone
	if _play_zone_detent(zone, prev, _gyro_detent_cd):
		_gyro_detent_cd = GYRO_DETENT_COOLDOWN


func _update_touch_detents(dt: float, axis_x: float, active: bool) -> void:
	_touch_detent_cd = maxf(0.0, _touch_detent_cd - dt)
	if not active or not _are_haptic_detents_enabled():
		_touch_zone = GYRO_ZONE_CENTER
		_touch_sign = 0.0
		return
	var mag := absf(axis_x)
	var center_edge := maxf(0.025, _steer_deadzone())
	var cur_sign := signf(axis_x) if mag > center_edge else 0.0
	var crossed_center := cur_sign != 0.0 and _touch_sign != 0.0 and cur_sign != _touch_sign
	if cur_sign != 0.0:
		_touch_sign = cur_sign
	var prev := GYRO_ZONE_CENTER if crossed_center else _touch_zone
	var zone := _classify_detent_zone(mag, prev, false)
	if zone == _touch_zone and not crossed_center:
		return
	_touch_zone = zone
	if zone == GYRO_ZONE_CENTER:
		_touch_sign = 0.0
	if crossed_center and zone == GYRO_ZONE_TURNING:
		if _touch_detent_cd <= 0.0:
			_haptic_detent(GYRO_HAPTIC_CENTER)
			_touch_detent_cd = GYRO_DETENT_COOLDOWN
		return
	if _play_zone_detent(zone, prev, _touch_detent_cd):
		_touch_detent_cd = GYRO_DETENT_COOLDOWN


# Drift bar position (-1..1) -> steer: full steer by _effective_steer_full().
func _drift_bar_steer(x: float, for_gyro: bool = false) -> float:
	var dz := _steer_deadzone()
	var abs_x := absf(x)
	if abs_x <= dz:
		return 0.0
	var steer_full := _effective_steer_full(dz, for_gyro)
	var norm := clampf((abs_x - dz) / maxf(0.05, steer_full - dz), 0.0, 1.0)
	return pow(norm, _steer_expo()) * signf(x)


# Drift bar |position| -> handbrake: ramps in past the grip zone, full at the lock.
func _drift_bar_handbrake(mag: float) -> float:
	if mag < GameHud.DRIFT_PAD_GRIP_ZONE:
		return 0.0
	return SimMath.smoothstep_f(GameHud.DRIFT_PAD_GRIP_ZONE, maxf(GameHud.DRIFT_PAD_GRIP_ZONE + 0.05, DevTuning.drift_pad_lock), mag)


func _sample_touch_drive(dt: float) -> Vector3:
	# Auto-Gas + Absolute Drift Swipe Pad + Foot Brake Button (+ Manual HB in Pro Controls):
	# - Car auto-accelerates at 100% throttle by default.
	# - Standard mode: inner zone (0..48%) steers; outer zone (48..94%) ramps handbrake.
	# - Pro mode: full bar steers linearly/expo; dedicated HB button controls handbrake.
	# - Brake button: progressive foot brakes (45% on tap -> 100% held over 0.22s).
	var pad := _hud.get_touch_layer()
	_update_touch_detents(dt, pad.right_axis_x, pad.right_active)

	var steer := _drift_bar_steer(pad.right_axis_x, false) if pad.right_active else 0.0

	var throttle := 1.0
	var brake := 0.0
	if pad.brake_held:
		_second_thumb_hold += dt
		var ramp := clampf(_second_thumb_hold / maxf(0.02, DevTuning.second_thumb_brake_ramp), 0.0, 1.0)
		throttle = 0.0
		brake = lerpf(DevTuning.second_thumb_brake_min, 1.0, ramp * ramp * (3.0 - 2.0 * ramp))
	else:
		_second_thumb_hold = 0.0

	var in_brake := brake > 0.0
	if in_brake and not _left_in_brake_zone and _brake_haptic_cd <= 0.0:
		_haptic(BRAKE_HAPTIC_MS, BRAKE_HAPTIC_AMP)
		_brake_haptic_cd = BRAKE_HAPTIC_COOLDOWN
	_left_in_brake_zone = in_brake

	var hb_held := _is_pro_controls() and pad.handbrake_held
	if hb_held and not _hb_was_held and _hb_haptic_cd <= 0.0:
		_haptic_detent(GYRO_HAPTIC_DRIFT)
		_hb_haptic_cd = GYRO_DETENT_COOLDOWN
	_hb_was_held = hb_held

	return Vector3(steer, throttle, brake)


func _sample_touch_handbrake() -> float:
	var pad := _hud.get_touch_layer()
	if _is_pro_controls():
		return 1.0 if pad.handbrake_held else 0.0
	# Outer zone of the swipe pad (48..94%) applies progressive handbrake for crisp
	# drift initiation and tight handbrake turns; easing back into 0..48% glides on throttle.
	if not pad.right_active:
		return 0.0
	return _drift_bar_handbrake(absf(pad.right_axis_x))


func _dashing() -> bool:
	return _dash_state == DASH_ACTIVE


# The dash state as the HUD's dash widgets show it.
func _dash_show() -> int:
	match _dash_state:
		DASH_ACTIVE:
			return GameHud.DASH_SHOW_ACTIVE
		DASH_COOLDOWN:
			return GameHud.DASH_SHOW_COOLING
	return GameHud.DASH_SHOW_READY


# Ticks the dash ability once per simulated frame, before the car steps.
# Returns whether the car is dashing this frame. The distance and wall exits
# are taken after the car has moved (_simulate, _collide_car_with_world).
func _update_reverse_dash(dt: float, trigger: bool) -> bool:
	if _dash_state == DASH_ACTIVE:
		var tap_cancel := trigger and _reverse_dash_time >= REVERSE_DASH_CANCEL_DEBOUNCE
		if tap_cancel or _reverse_dash_time >= REVERSE_DASH_MAX_SECONDS:
			_end_reverse_dash()
			return false
		_reverse_dash_time += dt
		return true

	if _dash_state == DASH_COOLDOWN:
		_reverse_dash_cooldown = maxf(0.0, _reverse_dash_cooldown - dt)
		if _reverse_dash_cooldown > 0.0:
			return false
		_dash_state = DASH_READY
	if trigger:
		_begin_reverse_dash()
		return true
	return false


func _begin_reverse_dash() -> void:
	_dash_state = DASH_ACTIVE
	_reverse_dash_distance = 0.0
	_reverse_dash_time = 0.0
	_cancel_nitrous()
	_car.start_reverse_dash()
	var fx := sin(_car.heading)
	var fz := cos(_car.heading)
	_effects.spawn_ring(_car.x, _car.z, 5.5)
	_smoke.shockwave(_car.x, _car.z, 7.0, 5.5)
	for w in 4:
		var spot := _wheel_pos(w)
		_smoke.emit(
			SmokeSystem.PUFF_DUST,
			spot.x, DesertTerrain.ground_height(spot.x, spot.y) + 0.35, spot.y,
			fx * 8.0 + SimMath.rand_signed(2.2),
			randf_range(1.2, 2.8),
			fz * 8.0 + SimMath.rand_signed(2.2),
			randf_range(0.6, 0.95), 1.35, randf_range(0.8, 1.3), 0.75, 0.4,
		)
	_shake = maxf(_shake, REVERSE_DASH_SHAKE_KICK)
	_audio.reverse_dash()
	_haptic(140)


func _end_reverse_dash() -> void:
	_dash_state = DASH_COOLDOWN
	_reverse_dash_cooldown = DevTuning.reverse_dash_cooldown
	_car.end_reverse_dash()


# Ticks the nitrous burn once per simulated frame and returns the boost level
# (0..1): a quick attack, full thrust, then a fade over the last NITROUS_FADE.
func _update_nitrous(dt: float, trigger: bool) -> float:
	if _nitro_state == NITRO_IDLE:
		if trigger:
			if _nitro_tanks > 0:
				_ignite_nitrous()
			else:
				_audio.nitro_empty()
		if _nitro_state == NITRO_IDLE:
			_nitro_level = 0.0
			return 0.0
	_nitro_burn = maxf(0.0, _nitro_burn - dt)
	var burned := _stats.nitro_seconds - _nitro_burn
	_nitro_level = minf(SimMath.saturate(burned / NITROUS_ATTACK), SimMath.saturate(_nitro_burn / NITROUS_FADE))
	if _nitro_burn <= 0.0:
		_nitro_state = NITRO_IDLE
	return _nitro_level


func _cancel_nitrous() -> void:
	_nitro_state = NITRO_IDLE
	_nitro_burn = 0.0
	_nitro_level = 0.0


func _ignite_nitrous() -> void:
	var fx := sin(_car.heading)
	var fz := cos(_car.heading)
	var ex := _car.x - fx * CarModel.EXHAUST_REAR
	var ez := _car.z - fz * CarModel.EXHAUST_REAR
	_nitro_tanks -= 1
	_nitro_state = NITRO_BURNING
	_nitro_burn = _stats.nitro_seconds
	_nitro_kick = 1.0
	_shake = maxf(_shake, 0.35)
	_effects.spawn_ring(ex, ez, 8.0)
	_gibs.sparks(ex, DesertTerrain.ground_height(ex, ez) + CarModel.EXHAUST_HEIGHT, ez, 14, 13.0, _car.vx - fx * 14.0, _car.vz - fz * 14.0)
	_smoke.shockwave(ex, ez, 9.0, 7.0)
	_audio.nitro_ignite()
	_hud.kick_rush()
	_haptic(220)


func _gather_nitrous(dt: float, slide: float) -> void:
	if _nitro_tanks >= _stats.nitro_max_tanks:
		_nitro_charge = 0.0
		return
	if _car.dash_state != CarBody.DASH_OFF or _car.forward_speed <= 0.0 or slide <= 0.0:
		return
	_nitro_charge += slide * dt / maxf(0.25, DevTuning.nitrous_drift_seconds_per_tank)
	while _nitro_charge >= 1.0 and _nitro_tanks < _stats.nitro_max_tanks:
		_nitro_charge -= 1.0
		_nitro_tanks += 1
		_audio.nitro_ready()
	if _nitro_tanks >= _stats.nitro_max_tanks:
		_nitro_charge = 0.0


func _emit_exhaust_flames(dt: float) -> void:
	if _nitro_level <= 0.0 or _stats.afterburner_dps <= 0.0:
		return
	var fx := sin(_car.heading)
	var fz := cos(_car.heading)
	_flame_acc += NITROUS_FLAME_PUFFS_PER_SECOND * _nitro_level * dt
	while _flame_acc >= 1.0:
		_flame_acc -= 1.0
		var side := -CarModel.EXHAUST_HALF_SPAN if randf() < 0.5 else CarModel.EXHAUST_HALF_SPAN
		var back := CarModel.EXHAUST_REAR + randf_range(0.4, 1.6)
		var x := _car.x - fx * back + fz * side
		var z := _car.z - fz * back - fx * side
		_smoke.emit(
			SmokeSystem.PUFF_FIRE,
			x, DesertTerrain.ground_height(x, z) + CarModel.EXHAUST_HEIGHT + 0.1, z,
			_car.vx * 0.55 - fx * 6.0 + SimMath.rand_signed(1.2),
			randf_range(0.2, 1.4),
			_car.vz * 0.55 - fz * 6.0 + SimMath.rand_signed(1.2),
			randf_range(0.3, 0.5), 1.4, randf_range(0.22, 0.42), 0.8, 2.5,
		)


func _collide_car_with_world() -> void:
	_plough_through_plants()
	if not _world.resolve(_car, CAR_RADIUS, _contact).hit:
		return
	var into := _car.vx * _contact.nx + _car.vz * _contact.nz
	if into >= 0.0:
		return
	var impact := -into
	var dash_hit := _car.has_dash_momentum()
	var bounce := DevTuning.wall_bounce
	_car.vx -= (1.0 + bounce) * into * _contact.nx
	_car.vz -= (1.0 + bounce) * into * _contact.nz
	_car.yaw_rate *= 0.6
	if _dashing() and impact > 8.0:
		var back_into := (-sin(_car.heading)) * _contact.nx + (-cos(_car.heading)) * _contact.nz
		if back_into < -0.5:
			_end_reverse_dash()
	if impact > 5.0:
		_shake = maxf(_shake, SimMath.saturate(impact / 25.0))
		_audio.thud(impact / 25.0)
		_haptic(100)
	var min_dmg_spd := DevTuning.solid_damage_min_kmh / 3.6
	if _contact.hard and not dash_hit and impact > min_dmg_spd:
		var pfx := sin(_car.heading)
		var pfz := cos(_car.heading)
		var prx := pfz
		var prz := -pfx
		var hit_face := EnemySystem.classify_face(-_contact.nx, -_contact.nz, pfx, pfz, prx, prz)
		var momentum := impact * EnemySystem.PLAYER_MASS
		var min_momentum := min_dmg_spd * EnemySystem.PLAYER_MASS
		var dmg_per_spd := DevTuning.solid_damage_at_ref / maxf(1.0, SOLID_DAMAGE_REF_SPEED - min_dmg_spd)
		var damage := minf((momentum - min_momentum) * dmg_per_spd * EnemySystem.face_vuln(hit_face), DevTuning.solid_damage_max)
		if damage >= SOLID_DAMAGE_FLOOR and _damage_player(damage):
			_shake = maxf(_shake, 0.25 + SimMath.saturate(impact / 35.0) * 0.45)
			var hx := _car.x - _contact.nx * CAR_RADIUS
			var hz := _car.z - _contact.nz * CAR_RADIUS
			var hy := DesertTerrain.ground_height(hx, hz) + 0.75
			var strength := SimMath.saturate(damage / 20.0)
			_gibs.sparks(hx, hy, hz, 4 + int(round(strength * 8.0)), 14.0, _car.vx * 0.35, _car.vz * 0.35)
			_audio.crunch(0.35 + strength * 0.5, 0.95)
			_haptic(180)


func _collide_car_with_train() -> void:
	var ram_scale := 1.0
	if _stats.ram_plow_mass > 1.0:
		ram_scale *= TRAIN_PLOW_RAM_SCALE
	if _car.has_dash_momentum():
		ram_scale *= TRAIN_DASH_RAM_SCALE
	var hit := _train.collide_car(_car, CAR_RADIUS, ram_scale, _train_hit)
	if hit.kind == TrainSystem.HIT_NONE:
		return
	var y := DesertTerrain.ground_height(hit.x, hit.z) + 0.9
	var strength := SimMath.saturate(hit.impact / 25.0)
	if hit.kind == TrainSystem.HIT_WEAK:
		# A weak point: _on_train_damaged delivers the full ram punch when damage
		# lands; glancing contacts inside hit_cooldown still kick up a light spark.
		if hit.impact > TrainSystem.WEAK_MIN_IMPACT and _train_haptic_cd <= 0.0:
			_gibs.sparks(hit.x, y, hit.z, 4, 15.0, _car.vx * 0.4, _car.vz * 0.4)
		return
	if _dashing() and hit.impact > 8.0:
		_end_reverse_dash()
	if hit.impact > 5.0:
		_shake = maxf(_shake, strength)
		_audio.thud(hit.impact / 25.0)
		_haptic(100)
	if hit.impact <= TRAIN_HULL_MIN_SPEED:
		return
	var damage := minf(TRAIN_HULL_DAMAGE_BASE + (hit.impact - TRAIN_HULL_MIN_SPEED) * TRAIN_HULL_DAMAGE_PER_SPEED, TRAIN_HULL_DAMAGE_MAX)
	if _damage_player(damage * DevTuning.train_crash_damage):
		_shake = maxf(_shake, 0.3 + strength * 0.45)
		_gibs.sparks(hit.x, y, hit.z, 5 + int(round(strength * 8.0)), 14.0, _car.vx * 0.35, _car.vz * 0.35)
		_audio.crunch(0.4 + strength * 0.5, 0.95)
		_haptic(180)


func _on_train_player_hit(damage: float, kind: String, x: float, z: float) -> void:
	if not _damage_player(damage):
		return
	if kind == "fire":
		_shake = maxf(_shake, 0.2)
		_audio.oil_ignite(1.0)
		_haptic(90)
		return
	_shake = maxf(_shake, 0.22)
	_gibs.sparks(x, DesertTerrain.ground_height(x, z) + 1.0, z, 5, 12.0, _car.vx * 0.4, _car.vz * 0.4)
	_audio.crunch(0.4, 1.0)
	_haptic(110)


func _on_train_sound(sound: String, x: float, z: float, strength: float) -> void:
	match sound:
		"horn":
			_audio.train_horn()
		"chuff":
			_audio.train_chuff(strength, _loudness_at(x, z))
		"brake":
			# Squared distance fade undone: these two carry much further.
			_audio.train_brake(strength, sqrt(_loudness_at(x, z)))
		"rev":
			_audio.train_rev(strength, sqrt(_loudness_at(x, z)))
		"artillery":
			_audio.train_artillery(maxf(0.35, sqrt(_loudness_at(x, z))))
		"whistle":
			_audio.train_shell_whistle(sqrt(_loudness_at(x, z)))
		"shot":
			_audio.train_shot(_loudness_at(x, z))
		"throw":
			_audio.train_throw(strength, _loudness_at(x, z))
		"molotov":
			_gibs.sparks(x, DesertTerrain.ground_height(x, z) + 0.4, z, 6, 11.0, 0.0, 0.0)
			_effects.spawn_ring(x, z, TrainSystem.FIRE_RADIUS)
			_audio.oil_ignite(_loudness_at(x, z))
		"crash":
			_fireball(x, z, BOSS_BLAST_RADIUS * 1.25)
			_enemies.hurt_area(x, z, BOSS_BLAST_RADIUS * 1.25, TRAIN_CAR_BLAST_DAMAGE * 1.5)
			_gibs.sparks(x, DesertTerrain.ground_height(x, z) + 2.0, z, 28, 28.0, 0.0, 0.0)
			_shake = maxf(_shake, 0.9 * maxf(0.35, _nearness_at(x, z)))
			_audio.ram_smash(1.0, maxf(0.4, sqrt(_loudness_at(x, z))))
			_haptic(300)


# One of the train's shells came down: raiders caught under it are hurt as
# well as the player.
func _on_train_shell_landed(x: float, z: float, radius: float, damage: float) -> void:
	_fireball(x, z, radius)
	_biomes.on_shell(x, z, radius)
	_enemies.hurt_area(x, z, radius, TRAIN_SHELL_ENEMY_DAMAGE)
	var dx := _car.x - x
	var dz := _car.z - z
	var reach := radius + 0.8
	if dx * dx + dz * dz < reach * reach and _damage_player(damage):
		_shake = maxf(_shake, 0.5)
		_haptic(160)
	else:
		_shake = maxf(_shake, 0.25 * _nearness_at(x, z))


# Smoke finished one of the crew: they topple off the side of the car. The
# train sends a replacement up by itself.
func _on_train_crew_killed(member: TrainSystem.Crew, car: TrainSystem.TrainCar, train_speed: float) -> void:
	var fx := sin(car.heading)
	var fz := cos(car.heading)
	var carry := train_speed * RIDER_THROW_CARRY
	var side := 1.0 if randf() < 0.5 else -1.0
	_gibs.throw_rider(
		member.x, member.z, member.aim,
		fx * carry + fz * side * RIDER_THROW_SIDE * 0.6,
		randf_range(3.0, 5.0),
		fz * carry - fx * side * RIDER_THROW_SIDE * 0.6,
		member.y,
	)
	_audio.train_throw(0.5, _loudness_at(member.x, member.z))


# Unified tactile & visual juice whenever any weapon or hazard damages a train
# car or its weak point (ram, saw blades, bullets, blasts, static coil, fire).
func _on_train_damaged(
	_car_hit: TrainSystem.TrainCar,
	is_weak: bool,
	kind: int,
	damage: float,
	hx: float,
	hy: float,
	hz: float,
	nx: float,
	nz: float,
	hurt_frac: float,
) -> void:
	var strength := SimMath.saturate(damage / 28.0)
	var near := _nearness_at(hx, hz)
	var loud := _loudness_at(hx, hz)
	var spray := lerpf(5.0, 13.0, strength) * (1.25 if is_weak else 0.85)
	var svx := nx * spray
	var svz := nz * spray

	match kind:
		TrainSystem.DMG_SAW:
			if is_weak:
				_gibs.sparks(hx, hy, hz, 8 + int(round(strength * 5.0)), 19.0 + strength * 6.0, svx, svz)
				if _train_ring_cd <= 0.0:
					_train_ring_cd = 0.22
					_effects.spawn_ring(hx, hz, 2.2)
				_audio.saw_bite(maxf(0.45, loud))
				_audio.train_weak_hit(0.55 + strength * 0.45, hurt_frac, maxf(0.5, loud))
				_shake = maxf(_shake, (0.10 + 0.07 * strength) * maxf(0.35, near))
				_haptic_train(lerpf(0.76, 0.94, hurt_frac * 0.5 + strength * 0.5), 0.96, 0.0, 18, 0.85, 2, 0.065)
			else:
				_gibs.sparks(hx, hy, hz, 4, 15.0, svx, svz)
				_audio.saw_bite(loud * 0.85)
				_audio.train_hull_hit(0.35 + strength * 0.35, loud * 0.85)
				_shake = maxf(_shake, 0.05 * near)
				_haptic_train(0.44, 0.78, 0.0, 12, 0.5, 1, 0.08)

		TrainSystem.DMG_BULLET:
			if is_weak:
				_gibs.sparks(hx, hy, hz, 5, 16.0, svx, svz)
				if _train_ring_cd <= 0.0:
					_train_ring_cd = 0.26
					_effects.spawn_ring(hx, hz, 1.8)
				_audio.train_weak_hit(0.42 + strength * 0.4, hurt_frac, maxf(0.4, loud))
				_shake = maxf(_shake, 0.07 * maxf(0.3, near))
				_haptic_train(0.56, 0.93, 0.0, 12, 0.65, 1, 0.065)
			else:
				_gibs.sparks(hx, hy, hz, 2, 12.0, svx, svz)
				_audio.train_hull_hit(0.28 + strength * 0.25, loud * 0.75)
				if near > 0.25:
					_haptic_train(0.28, 0.82, 0.0, 9, 0.35, 1, 0.085)

		TrainSystem.DMG_RAM:
			if is_weak:
				_gibs.sparks(hx, hy, hz, 12 + int(round(strength * 10.0)), 22.0, _car.vx * 0.35 + svx * 0.5, _car.vz * 0.35 + svz * 0.5)
				_effects.spawn_ring(hx, hz, lerpf(2.6, 4.4, strength))
				_audio.ram_smash(maxf(0.45, strength), 1.0)
				_audio.train_weak_hit(0.95, hurt_frac, 1.0)
				_shake = maxf(_shake, 0.24 + strength * 0.32)
				_haptic_train(1.0, 0.72, 0.0, int(round(lerpf(float(PLOW_HAPTIC_MIN_MS), float(PLOW_HAPTIC_MAX_MS), strength))), PLOW_HAPTIC_MAX_AMP, 3, 0.09, 0.78, 0.14, 0.065)
			else:
				_gibs.sparks(hx, hy, hz, 5, 15.0, svx, svz)
				_audio.train_hull_hit(0.6 + strength * 0.3, 1.0)

		TrainSystem.DMG_SHOCK:
			if is_weak:
				_gibs.sparks(hx, hy, hz, 9, 20.0, svx, svz)
				_effects.spawn_ring(hx, hz, 2.8)
				_audio.zap(maxf(0.5, loud))
				_audio.train_weak_hit(0.7 + strength * 0.3, hurt_frac, maxf(0.5, loud))
				_shake = maxf(_shake, 0.16 * maxf(0.4, near))
				_haptic_train(0.88, 1.0, 0.0, 22, 0.9, 3, 0.07, 0.48, 0.92, 0.045)
			else:
				_gibs.sparks(hx, hy, hz, 6, 17.0, svx, svz)
				_effects.spawn_ring(hx, hz, 2.0)
				_audio.zap(loud)
				_audio.train_hull_hit(0.5, loud)
				_haptic_train(0.58, 0.96, 0.0, 14, 0.65, 2, 0.08)
			_arc_through_ground(hx, hz, 2.2)

		TrainSystem.DMG_BLAST:
			if is_weak:
				_gibs.sparks(hx, hy, hz, 10 + int(round(strength * 6.0)), 24.0, svx, svz)
				_effects.spawn_ring(hx, hz, 2.8 + strength * 1.4)
				_audio.train_weak_hit(0.85, hurt_frac, maxf(0.5, loud))
				_shake = maxf(_shake, (0.22 + strength * 0.25) * maxf(0.35, near))
				var amp := maxf(0.45, near)
				_haptic_train(0.95 * amp, 0.82, 0.0, 32, 0.95 * amp, 3, 0.08, 0.80 * amp, 0.12, 0.07)
			else:
				_gibs.sparks(hx, hy, hz, 5, 16.0, svx, svz)
				_audio.train_hull_hit(0.55, loud)
				var amp := maxf(0.35, near)
				_haptic_train(0.55 * amp, 0.25, 0.0, 18, 0.55 * amp, 2, 0.09)

		TrainSystem.DMG_FIRE:
			if is_weak:
				_gibs.sparks(hx, hy, hz, 5, 14.0, svx, svz)
				_smoke.emit(
					SmokeSystem.PUFF_FIRE, hx, hy, hz,
					svx * 0.25 + SimMath.rand_signed(1.0), randf_range(1.6, 3.4), svz * 0.25 + SimMath.rand_signed(1.0),
					randf_range(0.42, 0.68), 1.35, randf_range(0.35, 0.65), 0.85, 2.4,
				)
				if _train_ring_cd <= 0.0:
					_train_ring_cd = 0.28
					_effects.spawn_ring(hx, hz, 2.0)
				_audio.train_weak_hit(0.38 + strength * 0.3, hurt_frac, maxf(0.4, loud))
				_shake = maxf(_shake, 0.06 * maxf(0.35, near))
				_haptic_train(0.54, 0.78, 0.0, 14, 0.6, 1, 0.095)
			else:
				_gibs.sparks(hx, hy, hz, 3, 11.0, svx, svz)
				_audio.train_hull_hit(0.25, loud * 0.7)
				if near > 0.3:
					_haptic_train(0.30, 0.52, 0.0, 10, 0.35, 1, 0.11)


# A car's weak point gave out: it blows, its crew are thrown clear, and the
# blast catches any raiders beside it.
func _on_train_car_destroyed(car: TrainSystem.TrainCar, is_loco: bool, train_speed: float) -> void:
	_kills += 1
	var fx := sin(car.heading)
	var fz := cos(car.heading)
	var carry := train_speed * RIDER_THROW_CARRY
	for member in car.crew:
		if member.state == TrainSystem.CREW_DOWN:
			continue
		var side := 1.0 if randf() < 0.5 else -1.0
		_gibs.throw_rider(
			member.x, member.z, member.aim,
			fx * carry + fz * side * RIDER_THROW_SIDE,
			randf_range(7.0, 11.0),
			fz * carry - fx * side * RIDER_THROW_SIDE,
			member.y,
		)
	_gibs.burst("truck", car.x, car.z, car.heading, fx * train_speed, fz * train_speed, 0.0, 0.0, 1.4, true)
	_fireball(car.x, car.z, BOSS_BLAST_RADIUS if is_loco else TRAIN_CAR_BLAST_RADIUS)
	_enemies.hurt_area(car.x, car.z, TRAIN_CAR_BLAST_RADIUS + 2.0, TRAIN_CAR_BLAST_DAMAGE)
	_drop_scrap(car.x, car.z, TRAIN_CAR_SCRAP_PIECES, DevTuning.train_car_scrap)
	var amp := maxf(0.5, _nearness_at(car.x, car.z))
	_haptic_train(1.0 * amp, 0.55, 0.0, 160, amp, 4, 0.16, 0.92 * amp, 0.08, 0.15)


func _on_train_destroyed(x: float, z: float) -> void:
	_fireball(x, z, BOSS_BLAST_RADIUS)
	_drop_scrap(x, z, TRAIN_KILL_SCRAP_PIECES, DevTuning.train_kill_scrap)
	_combat.drop_pickup("repair", x, z, int(DevTuning.train_kill_repairs), DevTuning.repair_drop_value)
	_haptic_train(1.0, 0.45, 0.0, 300, 1.0, 5, 0.25, 1.0, 0.05, 0.24)


func _plough_through_plants() -> void:
	var spd := sqrt(_car.vx * _car.vx + _car.vz * _car.vz)
	var dir_x := _car.vx / spd if spd > 0.01 else 0.0
	var dir_z := _car.vz / spd if spd > 0.01 else 0.0
	var has_plow := _stats.ram_plow_mass > 1.0
	var plow_extend := PLOW_SHOVE_EXTEND if has_plow else 0.0
	var imp := _world.shove(
		_car,
		CAR_RADIUS,
		1.0,
		_shove,
		_stats.ram_plow_mass if has_plow else 0.0,
		_stats.ram_plow_wedge,
		_stats.ram_plow_lift,
		plow_extend,
		_car.heading,
	).impulse
	if imp <= 0.0:
		return
	var recoil := _shove.recoil
	if _shove.torn > 0:
		_burst_soil(_shove.x, _shove.z, dir_x * spd, dir_z * spd)
	if has_plow and _shove.metal_impulse > 4.0:
		var strength := SimMath.saturate(_shove.metal_impulse / 22.0)
		var gnd := DesertTerrain.ground_height(_shove.x, _shove.z)
		_gibs.sparks(_shove.x, gnd + 0.65, _shove.z, 4 + int(round(strength * 6.0)), 14.0, _car.vx * 0.45, _car.vz * 0.45)
		_audio.crunch(0.3 + strength * 0.5, 0.9)
	var off_x := _shove.x - _car.x
	var off_z := _shove.z - _car.z
	var twist := (off_x * dir_z - off_z * dir_x) * recoil * PLANT_TWIST
	_car.yaw_rate += clampf(twist, -PLANT_TWIST_LIMIT, PLANT_TWIST_LIMIT)
	if recoil > PLANT_THUD_IMPULSE:
		_shake = maxf(_shake, SimMath.saturate(recoil / 14.0))
		_audio.thud(recoil / 10.0)
		_haptic(80)


func _process_wreck_events() -> void:
	var events := _world.drain_wreck_events()
	if events.is_empty():
		return
	for ev in events:
		var gnd := DesertTerrain.ground_height(ev.x, ev.z)
		var hy := maxf(ev.y, gnd + 0.65)
		var strength := SimMath.saturate(ev.damage / 35.0)
		var loud := _loudness_at(ev.x, ev.z)
		var near := _nearness_at(ev.x, ev.z)
		if ev.drops > 0:
			_drop_scrap(ev.x, ev.z, ev.drops, float(ev.drops) * DevTuning.wreck_scrap_value)
		if ev.destroyed:
			_effects.spawn_blast(ev.x, hy, ev.z, 2.6)
			_gibs.burst("wreck", ev.x, ev.z, ev.yaw, ev.vx, ev.vz, ev.vx, ev.vz, 1.15, false)
			_gibs.sparks(ev.x, hy, ev.z, 12, 18.0, ev.vx * 0.4, ev.vz * 0.4)
			for i in 4:
				_smoke.emit(
					SmokeSystem.PUFF_DUST if i % 2 == 0 else SmokeSystem.PUFF_SOOT,
					ev.x + SimMath.rand_signed(1.4), hy, ev.z + SimMath.rand_signed(1.4),
					ev.vx * 0.3 + SimMath.rand_signed(3.5), randf_range(1.8, 4.5), ev.vz * 0.3 + SimMath.rand_signed(3.5),
					randf_range(0.7, 1.2), 1.4, randf_range(0.9, 1.6), 0.75, 1.6,
				)
			_audio.wreck(0.6, loud)
			_shake = maxf(_shake, 0.28 * near)
			if near > 0.75:
				_haptic(120)
		else:
			var spark_count := 3 + ev.drops * 3 + int(round(strength * 4.0))
			_gibs.sparks(ev.x, hy, ev.z, spark_count, 12.0 + strength * 6.0, ev.vx * 0.4, ev.vz * 0.4)
			_audio.crunch(0.28 + strength * 0.45 + (0.15 if ev.drops > 0 else 0.0), loud)
			if ev.drops > 0:
				_shake = maxf(_shake, (0.10 + 0.08 * minf(float(ev.drops), 3.0)) * near)


func _burst_soil(x: float, z: float, vx: float, vz: float) -> void:
	var gnd := DesertTerrain.ground_height(x, z)
	for _i in ROOT_SOIL_PUFFS:
		_smoke.emit(
			SmokeSystem.PUFF_DUST,
			x + SimMath.rand_signed(0.6), gnd + randf_range(0.1, 0.5), z + SimMath.rand_signed(0.6),
			vx * 0.3 + SimMath.rand_signed(3.0), randf_range(1.5, 4.5), vz * 0.3 + SimMath.rand_signed(3.0),
			randf_range(0.5, 0.9), 1.1, randf_range(0.9, 1.6), 0.6, 0.2,
		)
	_audio.crunch(0.7, 0.8)


func _wheel_pos(index: int) -> Vector2:
	var fx := sin(_car.heading)
	var fz := cos(_car.heading)
	var along := CarBody.AXLE_FRONT if index < 2 else -CarBody.AXLE_REAR
	var across := -CarBody.HALF_TRACK if index % 2 == 0 else CarBody.HALF_TRACK
	return Vector2(_car.x + fx * along + fz * across, _car.z + fz * along - fx * across)


func _remember_wheels() -> void:
	for w in 4:
		var p := _wheel_pos(w)
		_prev_wheel[w * 2] = p.x
		_prev_wheel[w * 2 + 1] = p.y


func _active_smoke_mix() -> SmokeMixtures.MixDef:
	return SmokeMixtures.active_mix(_levels)


func _emit_tyre_smoke(dt: float) -> void:
	# Tyre heat model (CarBody._update_tyre_heat).
	var rear_int := 0.0 if _biomes.car_mods.smoke_blocked else _car.smoke_intensity()
	var cover := _biomes.smoke_cover(_car.x, _car.z)
	var laid := 0
	_smoke_output = SimMath.damp(_smoke_output, minf(1.5, _car.slide_intensity() + 0.7 * _car.burnout * _car.burnout) / 1.2, 8.0, dt)
	var fx := sin(_car.heading)
	var fz := cos(_car.heading)
	var mix := _active_smoke_mix()
	var smoke_kind := mix.puff_kind if mix != null else SmokeSystem.PUFF_WHITE
	var mix_spread := (mix.spread_mult if mix != null else 1.0) * cover.growth
	var mix_life := (mix.life_mult if mix != null else 1.0) * cover.life
	var mix_heat := mix.heat_mult if mix != null else 1.0
	var mix_scale := mix.scale_mult if mix != null else 1.0
	var mix_density := mix.density_mult if mix != null else 1.0

	for w in 4:
		var spot := _wheel_pos(w)
		var from_x := _prev_wheel[w * 2]
		var from_z := _prev_wheel[w * 2 + 1]
		# Only the driven rear tyres smoke; fronts just leave tracks.
		var intensity := 0.0 if w < 2 else rear_int
		var slip_spd := _car.front_slip_speed if w < 2 else _car.rear_slip_speed
		_tracks.mark(w, spot.x, spot.y, slip_spd > TRACK_SLIP_SPEED or (w >= 2 and _car.burnout > TRACK_BURNOUT_MIN))

		if intensity > 0.04:
			_smoke_acc[w] += DevTuning.smoke_puffs_per_second * intensity * _stats.smoke_rate * dt
			var n := int(floor(_smoke_acc[w]))
			_smoke_acc[w] -= float(n)
			# Weak smoke makes tiny, thin, short-lived wisps; size, density, and
			# lifetime scale smoothly all the way to full heat-soaked intensity
			# so a sustained drift visibly ramps from small puffs to max volume.
			var ramp := SimMath.saturate(intensity / DevTuning.smoke_max_intensity())
			var size_scale := lerpf(DevTuning.smoke_min_size_scale, DevTuning.smoke_max_size_scale(), ramp * sqrt(ramp))
			var puff_density := lerpf(DevTuning.smoke_min_density_scale, 1.0, ramp)
			var life_scale := lerpf(DevTuning.smoke_min_life_scale, 1.0, ramp)
			laid += n
			for i in n:
				var t := (float(i) + randf()) / float(n)
				var sx := lerpf(from_x, spot.x, t)
				var sz := lerpf(from_z, spot.y, t)
				var fling := (DevTuning.smoke_fling + _car.burnout * 5.0 + minf(4.0, slip_spd * 0.3)) * cover.launch
				var spill := (-1.0 if w % 2 == 0 else 1.0) * randf_range(0.2, 1.4)
				_smoke.emit(
					smoke_kind,
					sx, DesertTerrain.ground_height(sx, sz) + 0.35, sz,
					_car.vx * DevTuning.smoke_carry - fx * fling + fz * spill + SimMath.rand_signed(0.6),
					randf_range(1.0, 2.6) * cover.launch,
					_car.vz * DevTuning.smoke_carry - fz * fling - fx * spill + SimMath.rand_signed(0.6),
					randf_range(0.7, 1.0) * size_scale * mix_scale,
					DevTuning.smoke_growth * _stats.smoke_spread * mix_spread * size_scale * randf_range(0.85, 1.15),
					DevTuning.smoke_life_seconds * _stats.smoke_life * mix_life * life_scale * randf_range(0.8, 1.2),
					0.9 * puff_density * mix_density, mix_heat,
				)
		_prev_wheel[w * 2] = spot.x
		_prev_wheel[w * 2 + 1] = spot.y

	if laid > 0:
		_biomes.on_smoke(_car.x - fx * CarBody.AXLE_REAR, _car.z - fz * CarBody.AXLE_REAR, smoke_kind, laid)

	_dust_acc += _car.speed * DUST_PER_METRE * dt
	while _dust_acc >= 1.0:
		_dust_acc -= 1.0
		var side := -CarBody.HALF_TRACK if randf() < 0.5 else CarBody.HALF_TRACK
		var dx := _car.x - fx * CarBody.AXLE_REAR + fz * side
		var dz := _car.z - fz * CarBody.AXLE_REAR - fx * side
		_smoke.emit(
			SmokeSystem.PUFF_DUST,
			dx, DesertTerrain.ground_height(dx, dz) + 0.25, dz,
			_car.vx * 0.25 + SimMath.rand_signed(0.8), randf_range(0.5, 1.4), _car.vz * 0.25 + SimMath.rand_signed(0.8),
			0.45, 0.95, randf_range(1.0, 1.6), 0.4, 0.2,
		)


func _emit_oil_leak(_dt: float) -> void:
	if _stats.oil_life <= 0.0:
		_oil_leak_acc = 0.0
		_has_prev_oil_pos = false
		return
	var fx := sin(_car.heading)
	var fz := cos(_car.heading)
	var ox := _car.x - fx * OIL_LEAK_REAR
	var oz := _car.z - fz * OIL_LEAK_REAR
	if not _has_prev_oil_pos:
		_prev_oil_pos = Vector2(ox, oz)
		_has_prev_oil_pos = true
		_oil_leak_acc = 1.0
	var dx := ox - _prev_oil_pos.x
	var dz := oz - _prev_oil_pos.y
	var moved := sqrt(dx * dx + dz * dz)
	_oil_leak_acc += moved / OIL_LEAK_STEP
	var n := mini(12, int(floor(_oil_leak_acc)))
	if n > 0:
		_oil_leak_acc -= float(n)
		var width := _stats.oil_width
		var oil_life := _stats.oil_life
		for i in n:
			var t := (float(i) + randf()) / float(n)
			var sx := lerpf(_prev_oil_pos.x, ox, t) + SimMath.rand_signed(0.14)
			var sz := lerpf(_prev_oil_pos.y, oz, t) + SimMath.rand_signed(0.14)
			_smoke.emit(
				SmokeSystem.PUFF_OIL,
				sx,
				DesertTerrain.ground_height(sx, sz) + 0.28,
				sz,
				_car.vx * 0.10 + SimMath.rand_signed(0.25),
				randf_range(-1.2, -0.3),
				_car.vz * 0.10 + SimMath.rand_signed(0.25),
				width * randf_range(0.62, 0.76),
				width * randf_range(0.42, 0.54),
				oil_life * randf_range(0.92, 1.08),
				0.96,
				0.0,
			)
	_prev_oil_pos = Vector2(ox, oz)


func _on_threat(threat: EnemySystem.Threat) -> void:
	if threat.kind == "hoarder":
		_audio.hoarder_alert()
		return
	_audio.warning(threat.big or threat.kind == "worm")


func _on_special_player_hit(damage: float, _kind: String, x: float, z: float) -> void:
	if not _damage_player(damage):
		return
	_shake = maxf(_shake, 0.72)
	_gibs.sparks(x, DesertTerrain.ground_height(x, z) + 0.9, z, 12, 18.0, _car.vx * 0.4, _car.vz * 0.4)
	_audio.crunch(0.85, 1.0)
	_haptic(220)


func _on_special_blast(x: float, z: float, radius: float, enemy_damage: float, burn_seconds: float, delayed: bool) -> void:
	if delayed:
		_enqueue_blast(PendingBlast.new(x, z, enemy_damage, radius, burn_seconds, true), BLAST_CHAIN_DELAY * 0.75)
		return
	if burn_seconds > 0.0:
		_enemies.ignite_area(x, z, radius, burn_seconds)
		_smoke.trigger_heat_at(x, z, radius, _stats.steam_damage > 0.0)
	_detonate(x, z, radius, enemy_damage)
	_gibs.burst("bomber", x, z, randf() * TAU, 0.0, 0.0, 0.0, 0.0, 1.5, true)


func _on_special_scrap_spill(x: float, z: float, pieces: int, total_scrap: float) -> void:
	_drop_scrap(x, z, pieces, total_scrap * DevTuning.enemy_scrap_scale)
	_gibs.sparks(x, DesertTerrain.ground_height(x, z) + 1.0, z, 6, 12.0, 0.0, 0.0)
	_audio.hoarder_spill(_loudness_at(x, z))


func _on_hoarder_jackpot(x: float, z: float) -> void:
	var repair_count := int(round(DevTuning.hoarder_jackpot_repairs))
	if repair_count > 0:
		_combat.drop_pickup("repair", x, z, repair_count, DevTuning.repair_drop_value)
	_gibs.sparks(x, DesertTerrain.ground_height(x, z) + 1.2, z, 18, 22.0, 0.0, 0.0)
	_effects.spawn_ring(x, z, 6.5)
	_audio.hoarder_alert()
	_haptic(140)


func _on_special_fx(fx: String, x: float, z: float, size: float) -> void:
	match fx:
		"prime":
			_audio.bomber_prime(maxf(0.35, sqrt(_loudness_at(x, z))))
		"hoarder_spook":
			_audio.hoarder_alert()
		"drum_beat":
			_effects.spawn_ring(x, z, size * 0.55)
			_audio.drummer_beat(_loudness_at(x, z))
		"drum_jam":
			_gibs.sparks(x, DesertTerrain.ground_height(x, z) + 2.4, z, 8, 12.0, 0.0, 0.0)
			_audio.zap(_loudness_at(x, z) * 0.55)
		"carrier_drop":
			_audio.carrier_drop(_loudness_at(x, z))
		"pod_hatch":
			_effects.spawn_ring(x, z, 3.4)
			_audio.pod_hatch(_loudness_at(x, z))


# A sandworm came up under the car, or a dromedary's spit landed on it.
func _on_monster_player_hit(damage: float, kind: String, x: float, z: float) -> void:
	if not _damage_player(damage):
		return
	if kind == "breach":
		_shake = maxf(_shake, 0.8)
		_gibs.sparks(_car.x, DesertTerrain.ground_height(_car.x, _car.z) + 0.8, _car.z, 10, 16.0, _car.vx * 0.4, _car.vz * 0.4)
		_audio.crunch(0.9, 1.0)
		_haptic(240)
		return
	_shake = maxf(_shake, 0.3)
	_gibs.sparks(x, DesertTerrain.ground_height(x, z) + 0.6, z, 5, 10.0, _car.vx * 0.3, _car.vz * 0.3)
	_haptic(110)


func _on_monster_fx(fx: String, x: float, z: float, size: float) -> void:
	match fx:
		"rumble":
			_audio.monster_rumble(sqrt(_loudness_at(x, z)))
			_shake = maxf(_shake, 0.16 * _nearness_at(x, z))
		"breach":
			_effects.spawn_ring(x, z, size * 1.8)
			_smoke.shockwave(x, z, size * 2.6, 15.0)
			_gibs.sparks(x, DesertTerrain.ground_height(x, z) + 1.0, z, 14, 22.0, 0.0, 0.0)
			_audio.monster_breach(SimMath.saturate(size / 6.0), sqrt(_loudness_at(x, z)))
			var near := _nearness_at(x, z)
			_shake = maxf(_shake, 0.7 * near)
			if near > 0.3:
				_haptic(160)
		"dive":
			_audio.monster_rumble(_loudness_at(x, z) * 0.6)
		"spit":
			_audio.monster_spit(_loudness_at(x, z))
		"splat":
			_effects.spawn_ring(x, z, size * 1.3)
			_audio.monster_splat(_loudness_at(x, z))


# The one place the player loses health. A hit that lands opens a short
# window (_invulnerable, also set on picking an upgrade) in which further hits
# are ignored. Returns whether the hit landed.
func _damage_player(damage: float) -> bool:
	if damage <= 0.0 or _invulnerable > 0.0:
		return false
	_invulnerable = HIT_INVULNERABILITY
	_hp -= damage
	_hud.flash_damage()
	return true


func _hurt_player(enemy: EnemySystem.Enemy, damage: float, closing_speed: float, plow_hit: bool = false) -> void:
	damage = _biomes.scale_hit(enemy, damage * (enemy.spec as EnemySystem.EnemySpec).ram_scale, closing_speed)
	if plow_hit:
		var strength := SimMath.saturate((closing_speed - EnemySystem.COLLISION_MIN_SPEED) / 25.0)
		var fx := sin(_car.heading)
		var fz := cos(_car.heading)
		var hx := lerpf(_car.x + fx * 2.4, enemy.x, 0.35)
		var hz := lerpf(_car.z + fz * 2.4, enemy.z, 0.35)
		var hy := DesertTerrain.ground_height(hx, hz) + 0.85
		_gibs.sparks(
			hx, hy, hz,
			9 + int(round(strength * 9.0)),
			lerpf(16.0, 24.0, strength),
			enemy.vx * 0.6 + _car.vx * 0.4,
			enemy.vz * 0.6 + _car.vz * 0.4,
		)
		_effects.spawn_ring(hx, hz, lerpf(2.2, 4.0, strength))
		_shake = maxf(_shake, 0.18 + strength * 0.28)
		_audio.ram_smash(strength, _loudness_at(hx, hz))
		_damage_player(damage)
		if _stats.ram_shock_damage > 0.0 and _ram_shock_cooldown <= 0.0:
			_ram_shock_cooldown = RAM_SHOCK_COOLDOWN
			_ram_shocks.append(Vector2(hx, hz))
		var hit_ms := int(round(lerpf(float(PLOW_HAPTIC_MIN_MS), float(PLOW_HAPTIC_MAX_MS), strength)))
		var hit_amp := lerpf(PLOW_HAPTIC_MIN_AMP, PLOW_HAPTIC_MAX_AMP, strength)
		_haptic(hit_ms, hit_amp)
		_haptic_echo_timer = PLOW_HAPTIC_ECHO_DELAY
		_haptic_echo_ms = PLOW_HAPTIC_ECHO_MS
		_haptic_echo_amp = PLOW_HAPTIC_ECHO_AMP
		return
	_shake = maxf(_shake, 0.22 + SimMath.saturate(closing_speed / 30.0) * 0.45)
	_audio.thud(0.35 + SimMath.saturate(closing_speed / 30.0) * 0.35 + enemy.spec.mass * 0.15)
	if _damage_player(damage):
		_haptic(180)


# Juggernaut: each plow hit sends a shockwave through the raiders around it.
# Plow hits are reported from inside the enemy update, so they are queued in
# _ram_shocks and land here, once that update has finished.
func _resolve_ram_shocks(dt: float) -> void:
	_ram_shock_cooldown -= dt
	for spot in _ram_shocks:
		_enemies.hurt_area(spot.x, spot.y, _stats.ram_shock_radius, _stats.ram_shock_damage)
		_train.hurt_area(spot.x, spot.y, _stats.ram_shock_radius, _stats.ram_shock_damage, TrainSystem.DMG_BLAST)
		_effects.spawn_ring(spot.x, spot.y, _stats.ram_shock_radius * 1.5)
		_smoke.shockwave(spot.x, spot.y, _stats.ram_shock_radius * 2.0, 12.0)
	_ram_shocks.clear()


# What the smoke did to itself and to the raiders in it this frame.
func _resolve_smoke_reactions() -> void:
	var any_damage := false
	# Frost smoke touched by fire: a burst of scalding steam. One fire flashes a
	# whole bank of puffs at once, so a raider is scalded once, not once a puff.
	if not _smoke.steam_flashes.is_empty():
		var steam := _stats.steam_damage * _biomes.steam_scale()
		for spot in _smoke.steam_flashes:
			_effects.spawn_ring(spot.x, spot.y, Upgrades.STEAM_RADIUS * 1.3)
			_gibs.sparks(spot.x, DesertTerrain.ground_height(spot.x, spot.y) + 0.9, spot.y, 4, 12.0, 0.0, 0.0)
			_train.hurt_area(spot.x, spot.y, Upgrades.STEAM_RADIUS, steam, TrainSystem.DMG_FIRE)
		any_damage = true
		_enemies.hurt_once_near(_smoke.steam_flashes, Upgrades.STEAM_RADIUS, steam)
		var first := _smoke.steam_flashes[0]
		_audio.oil_ignite(_loudness_at(first.x, first.y) * 0.75)
		_smoke.steam_flashes.clear()

	# A coil arc surging on through connected shock smoke.
	if not _smoke.static_surges.is_empty():
		var surge_dmg := maxf(_stats.coil_damage * 0.65, _stats.static_jolt_damage)
		for spot in _smoke.static_surges:
			# Same active order and body-circle test, one hit per surge.
			_enemies.all_within(spot.x, spot.y, 4.5, _surge_hits)
			if _surge_hits.is_empty():
				continue
			var sy := DesertTerrain.ground_height(spot.x, spot.y) + 1.1
			var from := Vector3(spot.x, sy, spot.y)
			for enemy in _surge_hits:
				var to := Vector3(enemy.x, DesertTerrain.ground_height(enemy.x, enemy.z) + enemy.spec.height * 0.6, enemy.z)
				_combat.spawn_bolt(from, to)
				_enemies.hurt(enemy, surge_dmg)
				enemy.flinch = 1.0
			any_damage = true
			_gibs.sparks(spot.x, sy, spot.y, 5, 16.0, 0.0, 0.0)
			_audio.zap(_loudness_at(spot.x, spot.y) * 0.7)
		_surge_hits.clear()
		_smoke.static_surges.clear()

	# Bolts the cloud fires by itself (a mixture with a spark_interval).
	var active_mix := _active_smoke_mix()
	var bolt_dmg := active_mix.spark_damage if active_mix != null else 0.0
	for spot in _smoke.cloud_bolts:
		var gy := DesertTerrain.ground_height(spot.x, spot.y)
		var sky := Vector3(spot.x + SimMath.rand_signed(2.0), gy + 11.0, spot.y + SimMath.rand_signed(2.0))
		var ground := Vector3(spot.x, gy + 0.8, spot.y)
		_combat.spawn_bolt(sky, ground)
		_effects.spawn_ring(spot.x, spot.y, Upgrades.CLOUD_BOLT_RADIUS)
		_gibs.sparks(spot.x, gy + 0.8, spot.y, 6, 18.0, 0.0, 0.0)
		_audio.zap(_loudness_at(spot.x, spot.y) * 0.8)
		if bolt_dmg > 0.0:
			_enemies.hurt_area(spot.x, spot.y, Upgrades.CLOUD_BOLT_RADIUS, bolt_dmg)
			_train.hurt_area(spot.x, spot.y, Upgrades.CLOUD_BOLT_RADIUS, bolt_dmg, TrainSystem.DMG_SHOCK)
			any_damage = true
		_smoke.ignite_oil_at(spot.x, spot.y, 2.2)
	_smoke.cloud_bolts.clear()

	# Shock smoke: a raider charged to the brim jolts, and it arcs to a neighbour.
	for spot in _enemies.static_jolts:
		var sy := DesertTerrain.ground_height(spot.x, spot.y) + 1.0
		_gibs.sparks(spot.x, sy, spot.y, 5, 15.0, 0.0, 0.0)
		_audio.zap(_loudness_at(spot.x, spot.y) * 0.6)
		var best: EnemySystem.Enemy = null
		var best_sq := 42.25 # 6.5m
		for enemy in _enemies.active:
			var dx := enemy.x - spot.x
			var dz := enemy.z - spot.y
			var d_sq := dx * dx + dz * dz
			if d_sq > 0.25 and d_sq < best_sq:
				best_sq = d_sq
				best = enemy
		if best != null:
			var to := Vector3(best.x, DesertTerrain.ground_height(best.x, best.z) + best.spec.height * 0.6, best.z)
			_combat.spawn_bolt(Vector3(spot.x, sy, spot.y), to)
			_enemies.hurt(best, _stats.static_jolt_damage * 0.75)
			best.flinch = 1.0
			any_damage = true
		_biomes.on_jolt(spot.x, spot.y, _stats.static_jolt_damage)
	_enemies.static_jolts.clear()

	# Frost smoke: a frozen raider hit hard bursts into shrapnel.
	for spot in _enemies.shatters:
		var sy := DesertTerrain.ground_height(spot.x, spot.y) + 0.9
		_effects.spawn_ring(spot.x, spot.y, Upgrades.SHATTER_RADIUS)
		_gibs.sparks(spot.x, sy, spot.y, 10, 22.0, 0.0, 0.0)
		_audio.crunch(0.65, _loudness_at(spot.x, spot.y))
		_enemies.hurt_area(spot.x, spot.y, Upgrades.SHATTER_RADIUS, _stats.shatter_damage)
		_train.hurt_area(spot.x, spot.y, Upgrades.SHATTER_RADIUS, _stats.shatter_damage, TrainSystem.DMG_BLAST)
		any_damage = true
	_enemies.shatters.clear()

	if any_damage:
		_enemies.sweep_dead(_cb_wreck, _cb_kill)


# Afterburner: while nitrous burns, the exhaust plume burns the raiders behind the car.
func _torch_with_exhaust(dt: float) -> void:
	if _stats.afterburner_dps <= 0.0 or _nitro_level <= 0.0:
		return
	var fx := sin(_car.heading)
	var fz := cos(_car.heading)
	for enemy in _enemies.active:
		var dx := enemy.x - _car.x
		var dz := enemy.z - _car.z
		var behind := -(dx * fx + dz * fz) - CarModel.EXHAUST_REAR
		if behind < -1.0 or behind > AFTERBURNER_REACH + enemy.spec.radius:
			continue
		var aside := absf(dx * fz - dz * fx)
		if aside > AFTERBURNER_HALF_WIDTH + behind * AFTERBURNER_SPREAD + enemy.spec.radius:
			continue
		_enemies.hurt(enemy, _stats.afterburner_dps * _nitro_level * dt)
		_enemies.ignite_enemy(enemy, AFTERBURNER_BURN_SECONDS)
	_train.hurt_cone(
		_car.x - fx * CarModel.EXHAUST_REAR,
		_car.z - fz * CarModel.EXHAUST_REAR,
		_car.heading + PI,
		0.35,
		AFTERBURNER_REACH,
		_stats.afterburner_dps * _nitro_level * dt,
		TrainSystem.DMG_FIRE,
	)


# Napalm Trail: the slick lights itself a little way behind the car.
func _light_napalm_trail(dt: float) -> void:
	if not _stats.oil_self_ignite:
		return
	_napalm_timer -= dt
	if _napalm_timer > 0.0:
		return
	_napalm_timer = Upgrades.NAPALM_IGNITE_SECONDS
	var back := OIL_LEAK_REAR + NAPALM_LIGHT_BEHIND
	_smoke.trigger_heat_at(_car.x - sin(_car.heading) * back, _car.z - cos(_car.heading) * back, 0.6, _stats.steam_damage > 0.0)


# A mine, grenade, bomblet or rocket going off.
func _weapon_blast(x: float, z: float, radius: float, damage: float) -> void:
	_detonate(x, z, radius, damage)
	if _stats.oil_life > 0.0 or _stats.steam_damage > 0.0:
		if _smoke.trigger_heat_at(x, z, radius, _stats.steam_damage > 0.0) > 0:
			_on_oil_ignite(x, z)


func _on_saw_hit(enemy: EnemySystem.Enemy, bx: float, bz: float) -> void:
	var y := DesertTerrain.ground_height(bx, bz) + 0.95
	_gibs.sparks(bx, y, bz, 5, 15.0, enemy.vx * 0.5, enemy.vz * 0.5)
	_audio.saw_bite(_loudness_at(bx, bz))


func _on_coil_arc(x: float, y: float, z: float) -> void:
	_gibs.sparks(x, y, z, 6, 17.0, 0.0, 0.0)
	_effects.spawn_ring(x, z, 2.2)
	_audio.zap(_loudness_at(x, z))
	_arc_through_ground(x, z, 1.8)


# What an arc does where it lands: it runs on through shock smoke and lights oil.
func _arc_through_ground(x: float, z: float, reach: float) -> void:
	var conducts := _stats.static_jolt_damage > 0.0
	var has_oil := _stats.oil_life > 0.0
	if (conducts or has_oil) and _smoke.trigger_arc_at(x, z, reach, conducts, has_oil) > 0:
		_on_oil_ignite(x, z)


func _on_pipe_hit(_enemy: Variant, damage: float, impact_speed: float, hx: float, _hy: float, hz: float) -> void:
	_shake = maxf(_shake, 0.18 + SimMath.saturate(impact_speed / 35.0) * 0.22)
	_audio.crunch(0.45, _loudness_at(hx, hz))
	if _damage_player(damage):
		_haptic(120)


func _on_enemy_wrecked(enemy: EnemySystem.Enemy) -> void:
	_biomes.on_enemy_wrecked(enemy)
	_audio.screech(enemy.wreck, SimMath.saturate(enemy.spec.radius / 3.6), _loudness_at(enemy.x, enemy.z))
	if enemy.spec.kind != "bike":
		return
	var away := -enemy.wreck_side * RIDER_THROW_SIDE
	var fx := sin(enemy.heading)
	var fz := cos(enemy.heading)
	_gibs.throw_rider(
		enemy.x, enemy.z, enemy.heading,
		enemy.vx * RIDER_THROW_CARRY + fz * away + enemy.knock_x,
		randf_range(5.0, 8.0),
		enemy.vz * RIDER_THROW_CARRY - fx * away + enemy.knock_z,
	)


func _on_enemy_bumped(enemy: EnemySystem.Enemy, strength: float) -> void:
	var y := DesertTerrain.ground_height(enemy.x, enemy.z) + 0.8
	_gibs.sparks(enemy.x, y, enemy.z, 3 + int(round(strength * 4.0)), 12.0, enemy.vx, enemy.vz)
	_audio.crunch(strength, _loudness_at(enemy.x, enemy.z))


func _on_enemy_scrape(enemy: EnemySystem.Enemy) -> void:
	var sx := enemy.x
	var sz := enemy.z
	if enemy.akira_state == EnemySystem.AKIRA_SLIDING:
		var fx := sin(enemy.heading)
		var fz := cos(enemy.heading)
		var side := enemy.akira_dir * 0.55
		sx = enemy.x - fx * 0.35 + fz * side
		sz = enemy.z - fz * 0.35 - fx * side
	_gibs.sparks(sx, DesertTerrain.ground_height(sx, sz) + 0.2, sz, 2, 7.0, enemy.vx, enemy.vz)


func _on_grenade_kick(gx: float, gy: float, gz: float, gvx: float, gvz: float) -> void:
	_gibs.sparks(gx, gy, gz, 3, 9.0, gvx * 0.4, gvz * 0.4)
	_audio.crunch(0.28, _loudness_at(gx, gz))


func _on_net_launch(_nx: float, _nz: float) -> void:
	_audio.net_launch()


func _on_oil_ignite(ix: float, iz: float) -> void:
	var gnd := DesertTerrain.ground_height(ix, iz)
	_gibs.sparks(ix, gnd + 0.45, iz, 6, 13.0, 0.0, 0.0)
	_audio.oil_ignite(_loudness_at(ix, iz))


func _on_net_pop(px: float, py: float, pz: float) -> void:
	_gibs.sparks(px, py, pz, 5, 14.0, 0.0, 0.0)
	_smoke.emit(
		SmokeSystem.PUFF_DUST,
		px, py, pz,
		0.0, 0.6, 0.0,
		0.45, 1.35, 0.42, 0.5, 0.15,
	)


func _on_net_land(nx: float, nz: float, radius: float, caught: int) -> void:
	for i in 8:
		var a := (float(i) / 8.0) * TAU
		var px := nx + sin(a) * radius
		var pz := nz + cos(a) * radius
		_smoke.emit(
			SmokeSystem.PUFF_DUST,
			px,
			DesertTerrain.ground_height(px, pz) + 0.25,
			pz,
			sin(a) * 2.2,
			randf_range(0.9, 1.8),
			cos(a) * 2.2,
			0.55,
			1.1,
			randf_range(0.55, 0.95),
			0.6,
			0.2,
		)
	if caught > 0:
		var gnd := DesertTerrain.ground_height(nx, nz)
		_gibs.sparks(nx, gnd + 0.9, nz, mini(14, 4 + caught * 2), 11.0, 0.0, 0.0)
	_audio.net_snare(_loudness_at(nx, nz))


func _on_enemy_akira(enemy: EnemySystem.Enemy) -> void:
	_audio.screech(enemy.akira_duration, 0.14, _loudness_at(enemy.x, enemy.z) * 0.45)


func _on_enemy_killed(enemy: EnemySystem.Enemy) -> void:
	_kills += 1
	var spec := enemy.spec as EnemySystem.EnemySpec
	var sheet := EnemySystem.Spawner.current
	var pace := 1.0 if sheet != null and spec.kind in sheet.full_scrap_kinds else EnemySystem.Spawner.base_scrap
	var scrap := 0.0 if enemy.no_scrap else spec.scrap * DevTuning.enemy_scrap_scale * pace
	var pieces := mini(10, int(ceil(scrap / 3.0)))
	_drop_scrap(enemy.x, enemy.z, pieces, scrap)
	if randf() < DevTuning.repair_drop_chance / 100.0 * (1.0 + spec.mass * 2.0):
		_combat.drop_pickup("repair", enemy.x, enemy.z, 1, DevTuning.repair_drop_value)

	var y := DesertTerrain.ground_height(enemy.x, enemy.z) + 1.0
	var ember := enemy.ember_timer > 0.0 and _stats.ember_damage > 0.0
	var boss := spec.kind == "rig"
	var sz := SimMath.saturate(spec.radius / 3.6)
	_gibs.burst(
		spec.kind, enemy.x, enemy.z, enemy.heading, enemy.vx, enemy.vz,
		enemy.knock_x, enemy.knock_z, EMBER_GIB_POWER if ember else 1.0, ember,
	)
	var bio_monster := spec.monster and not spec.custom_raider
	if bio_monster:
		# Flesh, not fuel: it comes apart in dust and bile, with no fireball.
		_monsters.burst(enemy, _smoke)
		if spec.radius > 3.0:
			# The Elder Worm leaves twice the mess and a ring to mark it.
			_gibs.burst(spec.kind, enemy.x, enemy.z, enemy.heading + PI, 0.0, 0.0, 0.0, 0.0, 1.6, false)
			_effects.spawn_ring(enemy.x, enemy.z, spec.radius * 3.0)
			_haptic(300)
	else:
		_effects.spawn_blast(enemy.x, y, enemy.z, spec.radius * 1.6)
		_gibs.sparks(enemy.x, y, enemy.z, (14 if ember else 5) + int(round(spec.radius * 2.0)), 24.0 if ember else 15.0, enemy.vx, enemy.vz)
		var puff_count := 3 + int(round(spec.radius * 2.0))
		_smoke.emit_kill_puffs(enemy.x, y, enemy.z, enemy.vx, enemy.vz, spec.radius, puff_count)
	if spec.custom_raider:
		_specials.on_killed(enemy, _car, _smoke, EnemySystem.Spawner.damage_scale_at(_time))
	if ember:
		_enqueue_blast(PendingBlast.new(enemy.x, enemy.z, _stats.ember_damage, _stats.ember_radius, EMBER_BLAST_BURN_SECONDS), BLAST_CHAIN_DELAY)
	elif enemy.burn_timer > 0.0 and _stats.burn_blast_damage > 0.0:
		# Hellmouth: what dies burning goes up in a fireball that lights its neighbours.
		_enqueue_blast(PendingBlast.new(enemy.x, enemy.z, _stats.burn_blast_damage, _stats.burn_blast_radius, HELLMOUTH_BURN_SECONDS), BLAST_CHAIN_DELAY)
	elif boss:
		_fireball(enemy.x, enemy.z, BOSS_BLAST_RADIUS)
	elif bio_monster:
		_audio.monster_splat(_loudness_at(enemy.x, enemy.z) * (0.6 + 0.4 * sz))
		_shake = maxf(_shake, (0.1 + 0.3 * sz) * _nearness_at(enemy.x, enemy.z))
	else:
		_audio.wreck(sz, _loudness_at(enemy.x, enemy.z))
		_shake = maxf(_shake, (0.12 + 0.3 * sz) * _nearness_at(enemy.x, enemy.z))
	_biomes.on_enemy_killed(enemy)


func _drop_scrap(x: float, z: float, pieces: int, total: float) -> void:
	if total > 0.0:
		_combat.drop_pickup("scrap", x, z, pieces, total / float(pieces))


func _nearness_at(x: float, z: float) -> float:
	return SimMath.saturate(1.0 - sqrt((x - _car.x) * (x - _car.x) + (z - _car.z) * (z - _car.z)) / 60.0)


func _loudness_at(x: float, z: float) -> float:
	var dx := x - _cam_target.x
	var dz := z - (-_cam_target.z)
	var fade := SimMath.saturate(1.0 - sqrt(dx * dx + dz * dz) / HEARING_RANGE)
	return fade * fade


func _enqueue_blast(b: PendingBlast, delay: float) -> void:
	b.ready_at = _blast_clock + delay
	b.seq = _blast_seq
	_blast_seq += 1
	_immature_blasts.append(b)


# A capped stack backed by a ring. At capacity the next push replaces the
# oldest entry without copying the backlog.
func _push_ready(b: PendingBlast) -> void:
	var slot := (_ready_start + _ready_count) % MAX_READY_BLASTS
	if slot == _ready_blasts.size():
		_ready_blasts.append(b)
	else:
		_ready_blasts[slot] = b
	if _ready_count == MAX_READY_BLASTS:
		_ready_start = (_ready_start + 1) % MAX_READY_BLASTS
	else:
		_ready_count += 1


func _update_blasts(dt: float) -> void:
	_blast_clock += dt
	if _immature_blasts.is_empty() and _ready_count == 0:
		return
	# Promote only the mature prefix in enqueue order. A shorter bomber fuse
	# can overtake a neighbour, but never needs inserting into the backlog.
	var now := _blast_clock + 1e-9
	var waiting := 0
	for b in _immature_blasts:
		if waiting == 0 and b.ready_at <= now:
			_push_ready(b)
		else:
			_immature_blasts[waiting] = b
			waiting += 1
	_immature_blasts.resize(waiting)
	# The short fuses left in the window are newer than every ready entry.
	# Snapshot before callbacks so even an immediate chain waits a tick.
	var boundary := _blast_seq
	var budget := MAX_BLASTS_PER_FRAME
	for i in range(waiting - 1, 0, -1):
		var b := _immature_blasts[i]
		if b.ready_at > now or b.seq >= boundary:
			continue
		_immature_blasts.remove_at(i)
		_fire_pending_blast(b)
		budget -= 1
		if budget == 0:
			break
	while budget > 0 and _ready_count > 0:
		_ready_count -= 1
		var slot := (_ready_start + _ready_count) % MAX_READY_BLASTS
		var b := _ready_blasts[slot]
		_ready_blasts[slot] = null
		_fire_pending_blast(b)
		budget -= 1
	if budget < MAX_BLASTS_PER_FRAME:
		_enemies.sweep_dead(_cb_wreck, _cb_kill)


func _fire_pending_blast(b: PendingBlast) -> void:
	if b.burn > 0.0:
		_enemies.ignite_area(b.x, b.z, b.radius, b.burn)
		_smoke.trigger_heat_at(b.x, b.z, b.radius, _stats.steam_damage > 0.0)
	_detonate(b.x, b.z, b.radius, b.damage)
	if b.chain_bombers:
		_specials.chain_prime_near(b.x, b.z, b.radius + DevTuning.bomber_chain_pad)


func _detonate(x: float, z: float, radius: float, damage: float) -> void:
	_fireball(x, z, radius)
	_biomes.on_blast(x, z, radius, damage)
	if damage > 0.0:
		_enemies.hurt_area(x, z, radius, damage)
		_train.hurt_area(x, z, radius, damage)


func _fireball(x: float, z: float, radius: float) -> void:
	var y := DesertTerrain.ground_height(x, z) + 1.2
	var near := _nearness_at(x, z)
	_effects.spawn_blast(x, y, z, radius)
	_effects.spawn_blast(x, y + 0.6, z, radius * 0.55)
	_effects.spawn_ring(x, z, radius * 1.7)
	_gibs.sparks(x, y, z, 16, 30.0, 0.0, 0.0)
	_smoke.shockwave(x, z, radius * 2.4, 16.0)
	_smoke.emit_fireball_puffs(x, y, z, radius)
	_audio.explosion(SimMath.saturate(radius / 10.0), _loudness_at(x, z))
	_shake = maxf(_shake, 0.75 * near)
	if near > 0.25:
		_haptic(180)


func _roll_crate_interval() -> float:
	return randf_range(CRATE_INTERVAL_MIN, CRATE_INTERVAL_MAX) * DevTuning.repair_crate_interval / CRATE_INTERVAL_MEAN


func _update_crates(dt: float) -> void:
	var longest_wait := CRATE_INTERVAL_MAX * DevTuning.repair_crate_interval / CRATE_INTERVAL_MEAN
	_next_crate = minf(_next_crate, longest_wait) - dt
	if _next_crate > 0.0:
		return
	_next_crate = _roll_crate_interval()
	var moving := sqrt(_car.vx * _car.vx + _car.vz * _car.vz) > 1.0
	var heading := atan2(_car.vx, _car.vz) + SimMath.rand_signed(CRATE_HEADING_SPREAD) if moving else randf() * TAU
	var dist := randf_range(CRATE_DISTANCE_MIN, CRATE_DISTANCE_MAX)
	while dist < CRATE_DISTANCE_LIMIT and SimMath.in_view(
		_car.x + sin(heading) * dist, _car.z + cos(heading) * dist, Combat.PICKUP_VIEW_PAD + CRATE_CLEARANCE
	):
		dist += CRATE_OFFSCREEN_STEP
	var spot := { "x": _car.x + sin(heading) * dist, "z": _car.z + cos(heading) * dist }
	_world.resolve(spot, CRATE_CLEARANCE, _contact)
	_combat.place_pickup("repair", spot["x"], spot["z"], DevTuning.repair_crate_value)


func _check_drift_gates(_dt: float, prev_x: float, prev_z: float) -> void:
	if _car.forward_speed <= 0.0 or _car.has_dash_momentum():
		return
	if _car.rear_tyre_heat <= GATE_HEAT_MIN or _car.speed <= GATE_SPEED_MIN:
		return
	var gate := _world.find_gate_crossing(prev_x, prev_z, _car.x, _car.z)
	if gate != null and pay_drift_gate(gate.width) > 0:
		_world.clear_gate(gate)


# Pays for a gap `width` metres wide taken sliding now, and returns the XP: 0
# when the car is too slow or its tyres too cool for it to count. A biome with
# a gate of its own (RoadCheckpoint) calls this as the car goes through.
func pay_drift_gate(width: float) -> int:
	if _car.forward_speed <= 0.0 or _car.has_dash_momentum():
		return 0
	var heat_f := SimMath.saturate((_car.rear_tyre_heat - GATE_HEAT_MIN) / maxf(0.1, DevTuning.tyre_max_heat - GATE_HEAT_MIN))
	var speed_f := SimMath.saturate((_car.speed - GATE_SPEED_MIN) / (GATE_SPEED_FULL - GATE_SPEED_MIN))
	if heat_f <= 0.0 or speed_f <= 0.0:
		return 0
	var gap_f := SimMath.saturate((GATE_GAP_ZERO - width) / (GATE_GAP_ZERO - World.GATE_GAP_MIN))
	var max_xp := maxf(GATE_XP_MAX_MIN, Upgrades.scrap_needed(_level)) * DevTuning.gate_xp_reward
	var xp := maxf(1.0, roundf(max_xp * heat_f * gap_f * speed_f))
	_scrap += xp
	_hud.show_xp_popup(int(xp))
	var quality := heat_f * gap_f * speed_f
	_audio.pickup(6.0 + quality * 4.0)
	_haptic(40)
	return int(xp)


func _on_spawn_cache(positions: PackedVector2Array) -> void:
	if DevTuning.scrap_cache_value <= 0.0:
		return
	for pos in positions:
		for copy in _whole_copies(DevTuning.scrap_cache_rate):
			var offset := Vector2.ZERO if copy == 0 else Vector2(SimMath.rand_signed(CACHE_EXTRA_SPREAD), SimMath.rand_signed(CACHE_EXTRA_SPREAD))
			_combat.place_pickup("scrap", pos.x + offset.x, pos.y + offset.y, DevTuning.scrap_cache_value, true)


func _whole_copies(rate: float) -> int:
	var whole := int(floor(rate))
	var leftover := rate - float(whole)
	return whole + int(leftover > 0.0 and randf() < leftover)


# A train depot streamed in for the first time this run: lay out its scrap
# hoard. The HUD does not point at it; depots are found by following the line.
func _on_spawn_depot(depot: Vector3) -> void:
	var rows: Array = Rails.HOARD_ROWS if _depots_met == 0 else Rails.HOARD_ROWS + [Rails.HOARD_EXTRA_ROW]
	var levels := Biomes.at(depot.x, depot.y).depot_hoard_levels(_depots_met)
	_depots_met += 1
	var spots := PackedVector2Array()
	for n: float in rows:
		var t := Rails.HOARD_T_MIN
		while t <= Rails.HOARD_T_MAX + 0.01:
			spots.append(Rails.depot_point(depot, n, t))
			t += Rails.HOARD_T_STEP
	var hoard_xp := maxf(DEPOT_HOARD_MIN_XP, Upgrades.scrap_needed(_level) * DEPOT_HOARD_LEVELS) * levels / DEPOT_HOARD_LEVELS * DevTuning.depot_hoard_reward
	var each := hoard_xp / Combat.SCRAP_XP_STANDARD / float(spots.size())
	for spot in spots:
		_combat.place_pickup("scrap", spot.x, spot.y, each, false)
	var crate := Rails.depot_point(depot, Rails.HOARD_REPAIR.x, Rails.HOARD_REPAIR.y)
	_combat.place_pickup("repair", crate.x, crate.y, DevTuning.repair_crate_value, false)


func _collect(kind: String, value: float) -> void:
	if kind == "scrap":
		_scrap += value * DevTuning.scrap_xp * _stats.xp_scale
		_audio.pickup(minf(8.0, value))
	else:
		_hp = minf(_stats.max_hp, _hp + value)
		_audio.level_up()


# Every way of picking (card tap or click, Enter or Space, gamepad A) lands
# here. _pick_guard ignores picks for a moment after the screen opens, so a
# tap, handbrake Space or A press meant for driving does not choose a card.
func _apply_upgrade(upgrade: Upgrades.UpgradeDef) -> void:
	if _phase != GamePhase.LEVELUP or _pick_guard > 0.0:
		return
	_levels[upgrade.id] = int(_levels[upgrade.id]) + 1
	_derive_stats()
	if Upgrades.HEAL_ON_PICK.has(upgrade.id):
		_hp = minf(_stats.max_hp, _hp + float(Upgrades.HEAL_ON_PICK[upgrade.id]))
	_invulnerable = LEVEL_UP_GRACE
	_sync_car_attachments()
	_hud.set_loadout(_levels)
	_set_phase(GamePhase.PLAYING)


func _sync_car_attachments() -> void:
	_car_model.sync_attachments(
		int(_levels.get("gun", 0)) > 0,
		int(_levels.get("fan", 0)) > 0,
		int(_levels.get("ram", 0)) > 0,
		int(_levels.get("mines", 0)) > 0,
		int(_levels.get("grenades", 0)) > 0,
		int(_levels.get("net", 0)) > 0,
		int(_levels.get("flamethrower", 0)) > 0,
		int(_levels.get("oil", 0)) > 0,
		int(_levels.get("coil", 0)) > 0,
		int(_levels.get("rockets", 0)) > 0,
	)


func _sync_debug_hud() -> void:
	_sync_car_attachments()
	_hud.set_loadout(_levels)
	_hud.refresh_debug_upgrades(_levels)
	_hud.refresh_debug_time(_time)
	var needed := Upgrades.scrap_needed(_level)
	_hud.set_frame(
		_hp,
		_stats.max_hp,
		_scrap / needed,
		_level,
		_time,
		_kills,
		_car.speed * 3.6,
		_smoke_output,
		Engine.get_frames_per_second(),
	)
	var nitro_burning := _nitro_state == NITRO_BURNING
	var nitro_fill := _nitro_burn / maxf(0.1, _stats.nitro_seconds) if nitro_burning else (1.0 if _nitro_tanks >= _stats.nitro_max_tanks else _nitro_charge)
	_hud.set_nitro(_nitro_tanks, _stats.nitro_max_tanks, nitro_fill, nitro_burning)


func _advance_debug_time(delta_seconds: float) -> void:
	if delta_seconds <= 0.0:
		return
	_time += delta_seconds
	_spawner.sync_to_time(_time)
	_audio.pickup(4.0)
	_sync_debug_hud()


func _dress_world_for_biome(biome_id: String) -> void:
	_world.dress_props(BiomeProps.meshes_for(biome_id))


func _debug_send_train() -> void:
	_train.send_now()
	_audio.pickup(4.0)


func _debug_spawn_special(kind: String) -> void:
	if not _enemies.specs.has(kind):
		return
	var forward := atan2(_car.vx, _car.vz) if _car.speed > 4.0 else _car.heading
	var angle := forward + SimMath.rand_signed(0.55)
	var dist := 52.0 if kind == "hoarder" else 36.0
	var x := _car.x + sin(angle) * dist
	var z := _car.z + cos(angle) * dist
	var hp_scale := EnemySystem.Spawner.hp_scale_at(_time)
	_enemies.spawn(kind, x, z, hp_scale, angle + PI)
	_audio.pickup(4.0)


func _apply_debug_upgrade(upgrade: Upgrades.UpgradeDef, target_level: int) -> void:
	if upgrade.id == "patch":
		_hp = minf(_stats.max_hp, _hp + Upgrades.PATCH_HEAL)
		_audio.pickup(4.0)
		_sync_debug_hud()
		return
	var old_lv: int = int(_levels.get(upgrade.id, 0))
	var clamped := clampi(target_level, 0, upgrade.max_level)
	_levels[upgrade.id] = clamped
	# An evolution does nothing without its weapon, so switching one on fits the weapon too.
	if upgrade.is_evolution() and clamped > 0 and int(_levels.get(upgrade.evolves, 0)) <= 0:
		_levels[upgrade.evolves] = Upgrades.WEAPON_TIERS
	_derive_stats()
	if upgrade.id == "armor":
		if clamped > old_lv:
			_hp = minf(_stats.max_hp, _hp + Upgrades.ARMOR_HP * float(clamped - old_lv))
		else:
			_hp = minf(_hp, _stats.max_hp)
	_nitro_tanks = mini(_nitro_tanks, _stats.nitro_max_tanks)
	_audio.pickup(4.0)
	_sync_debug_hud()


func _reset_debug_upgrades() -> void:
	_levels = Upgrades.empty_levels()
	_derive_stats()
	_hp = minf(_hp, _stats.max_hp)
	_nitro_tanks = mini(_nitro_tanks, _stats.nitro_max_tanks)
	_audio.pickup(1.0)
	_sync_debug_hud()


func _die() -> void:
	_death_timer = DEATH_SECONDS
	_detonate(_car.x, _car.z, 9.0, 0.0)
	_car_model.visible = false
	_car.vx = 0.0
	_car.vz = 0.0
	_car.yaw_rate = 0.0
	_shake = 1.0
	_cancel_nitrous()
	_dash_state = DASH_READY
	_reverse_dash_cooldown = 0.0
	_car.stop_reverse_dash()
	_smoke_output = 0.0
	_audio.defeat()
	_haptic(350)
	_finish_run(RunState.END_DIED)
	_set_phase(GamePhase.DYING)


func _update_smoke(dt: float) -> void:
	_smoke.update_smoke(
		dt,
		_clock,
		_car.x,
		_car.z,
		_car.vx,
		_car.vz,
		sin(_car.heading),
		cos(_car.heading),
		_stats.fan_power,
		_stats.fan_range,
	)


func _update_car_visuals(dt: float) -> void:
	var slope := DesertTerrain.sample_slope(_car.x, _car.z, _car.heading, CarBody.AXLE_FRONT, CarBody.HALF_TRACK)
	_car_model.update_visuals(
		_car,
		slope.x,
		slope.y,
		slope.z,
		_last_handbrake or _last_tail_drifting,
		_nitro_level,
		_combat.turret_angle,
		_clock,
		dt,
		_combat.net_aim_angle,
		_combat.flame_aim_angle,
		_combat.flame_firing,
		_stats.flame_range,
	)


func _snap_camera() -> void:
	_sync_orientation_camera()
	var h := DesertTerrain.ground_height(_car.x, _car.z)
	_cam_target = Vector3(_car.x, h, -_car.z)
	_cam_distance = DevTuning.camera_distance_slow
	_cam_pitch = deg_to_rad(DevTuning.camera_pitch_slow_deg)
	_cam_fov = DevTuning.camera_fov_slow_deg
	_cam_drift_zoom = 0.0
	_cam_yaw = 0.0
	_nitro_view = 0.0
	_nitro_view_vel = 0.0
	_nitro_pull = 0.0
	_nitro_pull_vel = 0.0
	_nitro_kick = 0.0
	_update_camera(0.0)


func _update_camera(dt: float) -> void:
	var speed_fraction := SimMath.saturate(_car.speed / _stats.top_speed)
	var forward_fraction := SimMath.saturate(maxf(0.0, _car.forward_speed) / _stats.top_speed)
	var nitro_view_step := SimMath.smooth_damp(
		_nitro_view,
		_nitro_level,
		_nitro_view_vel,
		NITROUS_VIEW_SMOOTH_IN if _nitro_level > _nitro_view else NITROUS_VIEW_SMOOTH_OUT,
		dt,
	)
	_nitro_view = nitro_view_step.x
	_nitro_view_vel = nitro_view_step.y
	var nitro_pull_step := SimMath.smooth_damp(
		_nitro_pull,
		_nitro_level,
		_nitro_pull_vel,
		NITROUS_PULLBACK_SMOOTH_IN if _nitro_level > _nitro_pull else NITROUS_PULLBACK_SMOOTH_OUT,
		dt,
	)
	_nitro_pull = nitro_pull_step.x
	_nitro_pull_vel = nitro_pull_step.y
	_nitro_kick = maxf(0.0, _nitro_kick - dt * 3.2)

	var look_ahead := DevTuning.camera_look_ahead + NITROUS_LOOK_AHEAD * _nitro_view
	var aim_x := _car.x + _car.vx * look_ahead + _biomes.ctx.camera_lean.x
	var aim_z := _car.z + _car.vz * look_ahead + _biomes.ctx.camera_lean.y
	var aim_y := DesertTerrain.ground_height(_car.x, _car.z)
	var abs_slip := absf(_car.get_drift_angle()) if _car.speed > CAMERA_DRIFT_MIN_SPEED else 0.0
	var drift_factor := SimMath.smoothstep_f(CAMERA_DRIFT_ANGLE_MIN, CAMERA_DRIFT_ANGLE_FULL, abs_slip)
	var pitch_slow := deg_to_rad(DevTuning.camera_pitch_slow_deg)
	var pitch_fast := deg_to_rad(DevTuning.camera_pitch_fast_deg)

	_cam_yaw = 0.0
	if dt > 0.0:
		_cam_target.x = SimMath.damp(_cam_target.x, aim_x, DevTuning.camera_target_follow_rate, dt)
		_cam_target.z = SimMath.damp(_cam_target.z, -aim_z, DevTuning.camera_target_follow_rate, dt)
		_cam_target.y = SimMath.damp(_cam_target.y, aim_y, 3.0, dt)
		var drift_zoom_target := drift_factor * speed_fraction
		_cam_drift_zoom = SimMath.damp(_cam_drift_zoom, drift_zoom_target, 1.8 if drift_zoom_target > _cam_drift_zoom else 1.1, dt)
		_cam_distance = SimMath.damp(
			_cam_distance,
			(lerpf(DevTuning.camera_distance_slow, DevTuning.camera_distance_fast, speed_fraction) + DevTuning.camera_drift_zoom_extra * _cam_drift_zoom) * _biomes.ctx.camera_back,
			2.0,
			dt,
		)
		_cam_pitch = SimMath.damp(_cam_pitch, lerpf(pitch_slow, pitch_fast, forward_fraction), 2.2, dt)
		_cam_fov = SimMath.damp(_cam_fov, lerpf(DevTuning.camera_fov_slow_deg, DevTuning.camera_fov_fast_deg, forward_fraction), 2.2, dt)
	else:
		_cam_target = Vector3(aim_x, aim_y, -aim_z)
		_cam_drift_zoom = 0.0
		_cam_distance = DevTuning.camera_distance_slow
		_cam_pitch = pitch_slow
		_cam_fov = DevTuning.camera_fov_slow_deg

	var sustain_shake := maxf(
		NITROUS_SHAKE * _nitro_level,
		REVERSE_DASH_SHAKE if _dashing() else 0.0,
	)
	_shake = maxf(sustain_shake, _shake - dt * 2.2)
	var jolt := _shake * _shake * 1.4
	var shake_vec := Vector3(
		SimMath.rand_signed(jolt),
		SimMath.rand_signed(jolt),
		SimMath.rand_signed(jolt),
	) if jolt > 0.001 else Vector3.ZERO

	var sin_p := sin(_cam_pitch)
	var cos_p := cos(_cam_pitch)
	var cam_dir := Vector3(0.0, sin_p, cos_p)
	var dist := _cam_distance + DevTuning.nitrous_pullback * _nitro_pull

	_cam_foreshortening = sin_p
	var base_fov := _cam_fov + NITROUS_FOV_DEG * _nitro_view + NITROUS_FOV_KICK_DEG * _nitro_kick * _nitro_kick
	_camera.fov = _aspect_matched_fov(base_fov)
	_camera.position = _cam_target + cam_dir * dist + shake_vec
	_camera.look_at(_cam_target + shake_vec, Vector3.UP)
	# Counter-rotate around the view axis so the desert stays level with gravity.
	if absf(_view_roll) > 0.0001:
		_camera.rotate_object_local(Vector3.BACK, -_view_roll)
	SimMath.update_view(_camera)
	if _hud != null:
		_hud.set_view_roll(_view_roll)


func _aspect_matched_fov(ref_fov_deg: float) -> float:
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return ref_fov_deg
	var aspect := clampf(vp.x / vp.y, 1.2, 3.6)
	var half_tan := tan(deg_to_rad(ref_fov_deg) * 0.5) * sqrt(MOBILE_REF_ASPECT / aspect)
	return rad_to_deg(2.0 * atan(half_tan))


# A single tap with a chosen feel: Core Haptics when available, else a plain vibration.
func _haptic_detent(spec: Array) -> void:
	if _haptics != null:
		_haptics.call("play", spec[0], spec[1], 0.0)
	else:
		_haptic(spec[2], spec[3])


# Priority-throttled tactile pulse for train damage: uses Core Haptics
# intensity + sharpness (with optional layered sub-rumble body) on iPhone so
# sharp weapons like saw blades and coils feel crisp while heavy rams and blasts
# punch right through with weight.
func _haptic_train(
	intensity: float,
	sharpness: float,
	duration: float,
	fallback_ms: int,
	fallback_amp: float,
	priority: int,
	cooldown: float,
	body_intensity: float = 0.0,
	body_sharpness: float = 0.0,
	body_duration: float = 0.0,
) -> void:
	if _train_haptic_cd > 0.0 and priority <= _train_haptic_prio:
		return
	_train_haptic_cd = cooldown
	_train_haptic_prio = priority
	if _haptics != null:
		_haptics.call("play", clampf(intensity, 0.0, 1.0), clampf(sharpness, 0.0, 1.0), duration)
		if body_intensity > 0.0 and body_duration > 0.0:
			_haptics.call("play", clampf(body_intensity, 0.0, 1.0), clampf(body_sharpness, 0.0, 1.0), body_duration)
	else:
		_haptic(fallback_ms, clampf(fallback_amp, 0.0, 1.0))


func _haptic(ms: int, amplitude: float = -1.0) -> void:
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(ms, amplitude)
	else:
		var pad := _active_joypad()
		if pad >= 0 and ms > 0:
			var amp := clampf(amplitude if amplitude >= 0.0 else 0.65, 0.0, 1.0)
			var dur := clampf(float(ms) / 1000.0, 0.015, 0.25)
			Input.start_joy_vibration(pad, amp * 0.7, amp, dur)


func _setup_environment() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Palette.HAZE
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.8, 0.78, 1.0)
	_env.ambient_light_energy = 0.62
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_light_color = Palette.HAZE
	_env.fog_light_energy = 1.0
	_env.fog_depth_begin = FOG_START_LANDSCAPE
	_env.fog_depth_end = FOG_END_LANDSCAPE
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.glow_enabled = true
	_env.glow_intensity = 0.35
	_env.glow_bloom = 0.06

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = _env
	add_child(world_env)

	_sun = DirectionalLight3D.new()
	_sun.name = "Sun"
	_sun.light_color = Color(1.0, 0.88, 0.7)
	_sun.light_energy = 1.0
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 220.0
	_sun.shadow_bias = 0.05
	_sun.shadow_normal_bias = 1.2
	add_child(_sun)
	_sun.look_at_from_position(-SUN_DIR_GODOT.normalized() * 60.0, Vector3.ZERO, Vector3.UP)


func _setup_camera() -> void:
	_camera = Camera3D.new()
	_camera.name = "Camera3D"
	_camera.fov = CAMERA_FOV_LANDSCAPE_SLOW_DEG
	_camera.near = 2.0
	_camera.far = 700.0
	_camera.current = true
	add_child(_camera)
