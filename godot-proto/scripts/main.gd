extends Node3D

# Complete Driftguy game loop with True Twin-Stick touch + gamepad controls
# and responsive Portrait / Landscape framing (locked mid-round).

const MAX_FRAME_SECONDS := 1.0 / 20.0
const FOG_START_PORTRAIT := 145.0
const FOG_END_PORTRAIT := 360.0
const FOG_START_LANDSCAPE := 125.0
const FOG_END_LANDSCAPE := 320.0
const SUN_DIR_GODOT := Vector3(-0.5, -0.7, -0.42) # Matches sim (-0.5, -0.7, +0.42)
# Hefty Car-Following Drift Camera (Portrait & Landscape):
# Tracks blended travel velocity + car heading through a critically-damped angular spring
# with asymmetric drift lag, soft micro-steer deadzone, centered swivel pivot, and drift zoom.
const CAMERA_PITCH_PORTRAIT_SLOW_RAD := deg_to_rad(59.5)
const CAMERA_PITCH_PORTRAIT_FAST_RAD := deg_to_rad(56.5)
const CAMERA_DISTANCE_PORTRAIT_SLOW := 96.0
const CAMERA_DISTANCE_PORTRAIT_FAST := 112.0
const CAMERA_FOV_PORTRAIT_SLOW_DEG := 56.0
const CAMERA_FOV_PORTRAIT_FAST_DEG := 58.5
const CAMERA_LEAD_PORTRAIT_SLOW := -3.5
const CAMERA_LEAD_PORTRAIT_FAST := -0.5

const CAMERA_PITCH_LANDSCAPE_SLOW_RAD := deg_to_rad(53.5)
const CAMERA_PITCH_LANDSCAPE_FAST_RAD := deg_to_rad(50.5)
const CAMERA_DISTANCE_LANDSCAPE_SLOW := 78.0
const CAMERA_DISTANCE_LANDSCAPE_FAST := 102.0
const CAMERA_FOV_LANDSCAPE_SLOW_DEG := 33.5
const CAMERA_FOV_LANDSCAPE_FAST_DEG := 35.5
const CAMERA_LEAD_LANDSCAPE_SLOW := 1.5
const CAMERA_LEAD_LANDSCAPE_FAST := 6.0

const CAMERA_VELOCITY_BLEND := 0.72
const CAMERA_YAW_SMOOTH_GRIP := 0.30
const CAMERA_YAW_SMOOTH_DRIFT := 0.48
const CAMERA_YAW_SMOOTH_LOW_SPEED := 0.42
const CAMERA_YAW_SMOOTH_DASH := 0.55
const CAMERA_MAX_YAW_SPEED := 2.05
const CAMERA_YAW_DEADZONE_RAD := deg_to_rad(5.5)
const CAMERA_PIVOT_FOLLOW_RATE := 11.0
const CAMERA_DRIFT_ZOOM_EXTRA := 7.0
const CAMERA_NITRO_LEAD_EXTRA := 2.0
const CAMERA_DASH_LEAD_EXTRA := -5.0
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
const DUST_PER_METRE := 0.3
const HIT_INVULNERABILITY := 0.5
const LEVEL_UP_GRACE := 0.6
const DEATH_SECONDS := 1.3
const REPAIR_DROP_CHANCE := 0.025
const CRATE_INTERVAL_MIN := 50.0
const CRATE_INTERVAL_MAX := 80.0
const CRATE_DISTANCE_MIN := 45.0
const CRATE_DISTANCE_MAX := 80.0
const CRATE_HEADING_SPREAD := 1.2
const CRATE_CLEARANCE := 2.5
# A crate whose spot would be on screen is pushed further out along its
# heading, in steps of this many metres, so it never appears in plain view.
const CRATE_OFFSCREEN_STEP := 5.0
const CRATE_DISTANCE_LIMIT := 260.0
const BLAST_CHAIN_DELAY := 0.09
const BOSS_BLAST_RADIUS := 11.0
const EMBER_GIB_POWER := 1.9
const RIDER_THROW_CARRY := 0.7
const RIDER_THROW_SIDE := 4.0
const HEARING_RANGE := 110.0
const TRACK_SLIP_SPEED := 2.5
const COMPOUND_BAND_SECONDS := 0.7
const NITROUS_MAX_TANKS := 6
const NITROUS_STARTING_TANKS := 2
const NITROUS_HARM_PER_TANK := 40.0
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
const REVERSE_DASH_CANCEL_THROTTLE := 0.20
const REVERSE_DASH_CANCEL_REARM_THROTTLE := 0.12
const REVERSE_DASH_SHAKE_KICK := 1.15
const REVERSE_DASH_SHAKE := 0.68
const LEVEL_UP_PICK_GUARD := 0.55
const STICK_DEADZONE := 0.06
const DRIFT_PAD_STEER_EXPO := 1.35
const SECOND_THUMB_BRAKE_MIN := 0.38
const SECOND_THUMB_BRAKE_RAMP := 0.28
const RIGHT_PAD_BRAKE_FULL := 0.94
const COAST_HAPTIC_MS := 8
const COAST_HAPTIC_AMP := 0.35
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
const GATE_GAP_ZERO := 14.0 # Gaps this wide or wider pay nothing
const GATE_SPEED_MIN := 40.0 / 3.6
const GATE_SPEED_FULL := 130.0 / 3.6
const GATE_XP_MAX_LEVEL_FRACTION := 1.0 # A perfect gate pays a whole level's worth
const GATE_XP_MAX_MIN := 30.0

# Reverse dash ability. This is when a dash may start and what ends it;
# CarBody.dash_state is what the wheels do with it, including the arrest skid
# that runs on into the cooldown.
#
#   READY --trigger--> LOCKED or ARMED --exit--> COOLDOWN --REVERSE_DASH_COOLDOWN--> READY
#
# LOCKED: launched with the throttle down, so the throttle cannot cancel yet.
# ARMED: the throttle has been lifted since launch; pressing it again cancels.
# Exits: throttle cancel (ARMED only), REVERSE_DASH_POWERED_DISTANCE covered,
# REVERSE_DASH_MAX_SECONDS elapsed, backing hard into a wall, or leaving
# GamePhase.PLAYING. Dying drops straight to READY with no cooldown.
const DASH_READY := 0
const DASH_LOCKED := 1
const DASH_ARMED := 2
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
	var delay: float
	var damage: float
	var radius: float

	func _init(px: float, pz: float, p_delay: float, p_damage: float, p_radius: float) -> void:
		x = px
		z = pz
		delay = p_delay
		damage = p_damage
		radius = p_radius


var _car := CarBody.new()
var _spawner := EnemySystem.Spawner.new()
var _world: World
var _smoke: SmokeSystem
var _enemies: EnemySystem
var _combat: Combat
var _effects: Effects
var _gibs: GibSystem
var _tracks: SkidTracks
var _enemy_tracks: SkidTracks
var _audio: GameAudio
var _car_model: CarModel
var _camera: Camera3D
var _sun: DirectionalLight3D
var _env: Environment
var _hud: GameHud
var _player_stats := PlayerStats.new()

var _contact := World.Contact.new()
var _shove := LooseSystem.ShoveResult.new()
var _pending_blasts: Array[PendingBlast] = []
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
var _cam_pivot := Vector3.ZERO
var _cam_target := Vector3.ZERO
var _cam_distance := CAMERA_DISTANCE_PORTRAIT_SLOW
var _cam_pitch := CAMERA_PITCH_PORTRAIT_SLOW_RAD
var _cam_fov := CAMERA_FOV_PORTRAIT_SLOW_DEG
var _cam_fwd_lead := CAMERA_LEAD_PORTRAIT_SLOW
var _cam_drift_zoom := 0.0
var _cam_yaw := 0.0
var _cam_yaw_vel := 0.0
var _cam_vel_blend := 0.0
var _cam_foreshortening := 0.8
var _is_landscape := false
var _dust_acc := 0.0
var _death_timer := 0.0
var _smoke_output := 0.0
var _next_crate := 65.0
var _nitro_state := NITRO_IDLE
var _nitro_tanks := NITROUS_STARTING_TANKS
var _nitro_harm := 0.0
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
var _in_coast_zone := false
var _coast_haptic_cd := 0.0
var _left_in_brake_zone := false
var _brake_haptic_cd := 0.0
var _second_thumb_hold := 0.0
var _haptic_echo_timer := 0.0
var _haptic_echo_ms := 0
var _haptic_echo_amp := -1.0
var _prewarm_frames := 0

# Edge-triggered keyboard/gamepad state
var _prev_nitro_key := false
var _prev_reverse_dash_input := false
var _prev_confirm_pad := false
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
var _cb_mine_drop: Callable
var _cb_grenade_toss: Callable
var _cb_grenade_kick: Callable
var _cb_throw_pipe: Callable
var _cb_pipe_hit: Callable
var _cb_akira: Callable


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

	_audio = GameAudio.new()
	_audio.name = "GameAudio"
	add_child(_audio)
	_audio.setup()

	_world = World.new()
	_world.name = "World"
	add_child(_world)
	_world.setup(shared_mat)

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
	_smoke.setup(Palette.HAZE, FOG_START_PORTRAIT, FOG_END_PORTRAIT, SUN_DIR_GODOT.normalized())

	_enemies = EnemySystem.new()
	_enemies.name = "EnemySystem"
	add_child(_enemies)
	_enemies.setup(shared_mat)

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
	_car_model.build(shared_mat)

	_car.arcade_drift = true

	_hud = GameHud.new()
	_hud.name = "GameHud"
	add_child(_hud)
	_hud.setup()
	_hud.set_player_stats(_player_stats)
	_hud.start_pressed.connect(_start_run)
	_hud.retry_pressed.connect(_start_run)
	_hud.pause_pressed.connect(_toggle_pause)
	_hud.resume_pressed.connect(func() -> void: _set_phase(GamePhase.PLAYING))
	_hud.mute_pressed.connect(_toggle_mute)
	_hud.upgrade_picked.connect(_apply_upgrade)
	get_viewport().size_changed.connect(_on_viewport_resized)
	_sync_orientation_camera()

	_cb_player_hit = Callable(self, "_hurt_player")
	_cb_wreck = Callable(self, "_on_enemy_wrecked")
	_cb_bump = Callable(self, "_on_enemy_bumped")
	_cb_scrape = Callable(self, "_on_enemy_scrape")
	_cb_kill = Callable(self, "_on_enemy_killed")
	_cb_collect = Callable(self, "_collect")
	_cb_shot = Callable(_audio, "shot")
	_cb_explode = Callable(self, "_detonate")
	_cb_mine_drop = Callable(_audio, "mine_drop")
	_cb_grenade_toss = Callable(_audio, "grenade_toss")
	_cb_grenade_kick = Callable(self, "_on_grenade_kick")
	_cb_throw_pipe = Callable(_gibs, "throw_pipe")
	_cb_pipe_hit = Callable(self, "_on_pipe_hit")
	_cb_akira = Callable(self, "_on_enemy_akira")
	_world.on_spawn_cache = Callable(self, "_on_spawn_cache")
	_spawner.on_threat = Callable(self, "_on_threat")

	_reset_run()
	_snap_camera()
	_set_phase(GamePhase.TITLE)
	_begin_prewarm()


func _begin_prewarm() -> void:
	# Render hidden nitro/blast/smoke/vignette shaders for a couple of startup frames
	# so Metal/Vulkan compiles their pipelines on the title screen instead of stalling on first nitro.
	var y := DesertTerrain.ground_height(_car.x, _car.z) + 0.5
	_hud.set_prewarm_shaders(true)
	_effects.prewarm(_car.x, y, _car.z)
	_gibs.prewarm(_car.x, y, _car.z)
	_car_model.set_prewarm_flames(true)
	_smoke.set_prewarm(true, _car.x, y, _car.z)
	_prewarm_frames = 3


func _end_prewarm() -> void:
	_hud.set_prewarm_shaders(false)
	_effects.end_prewarm()
	_gibs.end_prewarm()
	_car_model.set_prewarm_flames(false)
	_smoke.set_prewarm(false)


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if _hud.is_editing_layout():
		if event.keycode == KEY_ESCAPE:
			_hud.end_layout_edit()
		return
	var code: Key = event.keycode
	if code == KEY_M:
		_toggle_mute()
		return
	match _phase:
		GamePhase.TITLE:
			if code == KEY_ENTER or code == KEY_KP_ENTER or code == KEY_SPACE:
				_start_run()
		GamePhase.PLAYING:
			if code == KEY_ESCAPE or code == KEY_P:
				_set_phase(GamePhase.PAUSED)
		GamePhase.PAUSED:
			if code == KEY_ESCAPE or code == KEY_P or code == KEY_ENTER or code == KEY_KP_ENTER:
				_set_phase(GamePhase.PLAYING)
		GamePhase.LEVELUP:
			if code == KEY_A or code == KEY_LEFT or code == KEY_W or code == KEY_UP:
				_hud.move_selection(-1)
			elif code == KEY_D or code == KEY_RIGHT or code == KEY_S or code == KEY_DOWN:
				_hud.move_selection(1)
			elif code == KEY_ENTER or code == KEY_KP_ENTER or code == KEY_SPACE:
				_hud.confirm_selection()
		GamePhase.GAMEOVER:
			if code == KEY_ENTER or code == KEY_KP_ENTER or code == KEY_SPACE:
				_start_run()


func _process(delta: float) -> void:
	var dt := minf(delta, MAX_FRAME_SECONDS)
	_clock += dt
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
		GamePhase.GAMEOVER:
			_idle(dt)

	var driving := _phase == GamePhase.PLAYING
	_audio.drive(
		dt,
		SimMath.saturate(_car.speed / _stats.top_speed),
		_last_throttle if driving else 0.0,
		_smoke_output,
		_nitro_level,
		driving,
	)
	_hud.set_rush(_nitro_view if driving else 0.0)
	if _prewarm_frames > 0:
		_prewarm_frames -= 1
		if _prewarm_frames == 0:
			_end_prewarm()


func _controller_connected() -> bool:
	return not Input.get_connected_joypads().is_empty()


func _on_viewport_resized() -> void:
	_sync_orientation_camera()


func _sync_orientation_camera() -> void:
	var vp := get_viewport().get_visible_rect().size
	_is_landscape = vp.x > vp.y
	if _env != null:
		_env.fog_depth_begin = FOG_START_LANDSCAPE if _is_landscape else FOG_START_PORTRAIT
		_env.fog_depth_end = FOG_END_LANDSCAPE if _is_landscape else FOG_END_PORTRAIT
	if _sun != null:
		_sun.directional_shadow_max_distance = 190.0 if _is_landscape else 220.0


func _poll_gamepad_menus() -> void:
	if not _controller_connected():
		return
	var pad_confirm := Input.is_joy_button_pressed(0, JOY_BUTTON_A)
	var pad_pause := Input.is_joy_button_pressed(0, JOY_BUTTON_START)
	var stick_x := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	var dir := 0
	if stick_x < -0.5 or Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_LEFT):
		dir = -1
	elif stick_x > 0.5 or Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_RIGHT):
		dir = 1

	var confirm_edge := pad_confirm and not _prev_confirm_pad
	var pause_edge := pad_pause and not _prev_pause_pad
	var dir_edge := dir if dir != _prev_menu_dir else 0
	_prev_confirm_pad = pad_confirm
	_prev_pause_pad = pad_pause
	_prev_menu_dir = dir

	if _hud.is_editing_layout():
		# The menus are hidden behind the editor. Start closes it, as Escape does.
		if pause_edge:
			_hud.end_layout_edit()
		return

	match _phase:
		GamePhase.TITLE, GamePhase.GAMEOVER:
			if confirm_edge:
				_start_run()
		GamePhase.PLAYING:
			if pause_edge:
				_set_phase(GamePhase.PAUSED)
		GamePhase.PAUSED:
			if pause_edge or confirm_edge:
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
	_phase = new_phase
	if new_phase == GamePhase.PLAYING:
		# Nitro and dash fire on a press seen during play. A button already down
		# when play starts or resumes (gamepad A confirms menus and is also
		# nitro) has to be let go and pressed again.
		_prev_nitro_key = true
		_prev_reverse_dash_input = true
	if new_phase != GamePhase.PLAYING and _dashing():
		_end_reverse_dash()
	if new_phase == GamePhase.DYING:
		_player_stats.end_run(_time, _kills, _level)
	_hud.show_phase(new_phase)
	if new_phase == GamePhase.GAMEOVER:
		_hud.show_game_over_stats(_time, _kills, _level)


func _start_run() -> void:
	# Restarting mid-run still banks that run's stats.
	_player_stats.end_run(_time, _kills, _level)
	_sync_orientation_camera()
	_reset_run()
	_player_stats.begin_run()
	_snap_camera()
	_set_phase(GamePhase.PLAYING)


func _reset_run() -> void:
	_levels = Upgrades.empty_levels()
	_stats = Upgrades.derive_stats(_levels)
	Upgrades.apply_to_car(_car, _stats)
	_hp = _stats.max_hp
	_scrap = 0.0
	_level = 1
	_kills = 0
	_time = 0.0
	_invulnerable = 0.0
	_shake = 0.0
	_haptic_echo_timer = 0.0
	_pending_blasts.clear()
	_next_crate = randf_range(CRATE_INTERVAL_MIN, CRATE_INTERVAL_MAX)
	_nitro_state = NITRO_IDLE
	_nitro_tanks = NITROUS_STARTING_TANKS
	_nitro_harm = 0.0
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
	_smoke_output = 0.0
	_smoke_acc.fill(0.0)

	_car.reset()
	_enemies.clear()
	_spawner.reset()
	_combat.clear()
	_effects.clear()
	_gibs.clear()
	_track_time = 0.0
	_tracks.set_time(0.0)
	_tracks.clear_tracks()
	_enemy_tracks.set_time(0.0)
	_enemy_tracks.clear_tracks()
	_smoke.clear()
	_world.reset_world()
	_world.update_around(0.0, 0.0)
	_remember_wheels()

	_car_model.visible = true
	_car_model.sync_attachments(false, false, false, false, false)
	_hud.set_loadout(_levels)
	_hud.set_nitro(_nitro_tanks, _stats.nitro_max_tanks, 0.0, false)
	_hud.set_reverse_dash(0.0, REVERSE_DASH_COOLDOWN, false)
	_hud.clear_enemy_health_bars()
	_hud.clear_xp_popups()
	_hud.reset_car_arcs(Vector3(_car.x, DesertTerrain.ground_height(_car.x, _car.z) + 0.85, -_car.z), _camera)
	_hud.set_frame(_hp, _stats.max_hp, 0.0, _level, 0.0, 0, 0.0, 0.0, Engine.get_frames_per_second())


func _idle(dt: float) -> void:
	_track_time += dt
	_tracks.set_time(_track_time)
	_enemy_tracks.set_time(_track_time)
	_world.step_world(dt, _car.x, _car.z)
	_effects.update_effects(dt)
	_gibs.update_gibs(dt, _smoke)
	_update_smoke(dt)
	_update_car_visuals(dt)
	_update_camera(dt)
	_enemies.render_all(_clock)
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

	var drift_is_1d := _hud.get_drift_style() == GameHud.DRIFT_STYLE_THUMB_1D
	_coast_haptic_cd = maxf(0.0, _coast_haptic_cd - dt)
	_brake_haptic_cd = maxf(0.0, _brake_haptic_cd - dt)
	if _haptic_echo_timer > 0.0:
		_haptic_echo_timer -= dt
		if _haptic_echo_timer <= 0.0:
			_haptic(_haptic_echo_ms, _haptic_echo_amp)
	var pad_connected := _controller_connected()
	var pad_steer := 0.0
	var pad_throttle := 0.0
	var pad_brake := 0.0
	var pad_handbrake := false
	var pad_nitro := false
	var pad_dash := false
	var pad_tail_drift := Vector2.ZERO
	var pad_tail_drift_1d := 0.0
	if pad_connected:
		var sx := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
		if absf(sx) > 0.12:
			pad_steer = clampf((absf(sx) - 0.12) / 0.88, 0.0, 1.0) * signf(sx)
		var rx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
		var ry := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
		if drift_is_1d:
			if absf(rx) > 0.14:
				pad_tail_drift_1d = clampf((absf(rx) - 0.14) / 0.86, 0.0, 1.0) * signf(rx)
		else:
			var r_vec := Vector2(rx, -ry) # Screen right = +X, screen up = +Y
			var r_len := r_vec.length()
			if r_len > 0.14:
				var r_mag := clampf((r_len - 0.14) / 0.86, 0.0, 1.0)
				var r_world := _cam_yaw + atan2(rx, -ry)
				pad_tail_drift = Vector2(sin(r_world), cos(r_world)) * r_mag
		pad_throttle = maxf(0.0, Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT))
		pad_brake = maxf(0.0, Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT))
		pad_handbrake = Input.is_joy_button_pressed(0, JOY_BUTTON_B) or Input.is_joy_button_pressed(0, JOY_BUTTON_X) or Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_SHOULDER)
		pad_nitro = Input.is_joy_button_pressed(0, JOY_BUTTON_A)
		pad_dash = Input.is_joy_button_pressed(0, JOY_BUTTON_Y) or Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_SHOULDER)

	var brake := maxf(pad_brake, 1.0 if key_brake else 0.0)
	var handbrake := key_handbrake or pad_handbrake
	var steer := 0.0
	var throttle := 0.0

	var manual_drive := pad_connected or key_left or key_right or key_throttle or key_brake
	if manual_drive:
		_in_coast_zone = false
		_left_in_brake_zone = false
		_second_thumb_hold = 0.0
		var key_steer := (1.0 if key_right else 0.0) - (1.0 if key_left else 0.0)
		steer = pad_steer if absf(pad_steer) > 0.01 else key_steer
		if brake <= 0.0:
			throttle = 1.0 if key_throttle else pad_throttle
	else:
		var touch_in := _sample_hybrid_touch_drive(dt, drift_is_1d)
		steer = touch_in.x
		throttle = touch_in.y
		brake = maxf(brake, touch_in.z)
	_hud.set_drive_feedback(throttle, brake)

	var drift_sign := -1.0 if _hud.is_drift_inverted() else 1.0
	var tail_drift := Vector2.ZERO
	var tail_drift_1d := 0.0
	if drift_is_1d:
		tail_drift_1d = (pad_tail_drift_1d if absf(pad_tail_drift_1d) > 0.01 else _sample_right_drift_1d()) * drift_sign
	else:
		tail_drift = (pad_tail_drift if pad_tail_drift.length_squared() > 0.001 else _sample_right_drift_stick()) * drift_sign

	var dash_pressed_now := key_dash or pad_dash
	var dash_trigger := (dash_pressed_now and not _prev_reverse_dash_input) or _hud.consume_touch_reverse_dash()
	_prev_reverse_dash_input = dash_pressed_now
	var reverse_dashing := _update_reverse_dash(dt, dash_trigger, throttle)

	var nitro_pressed_now := key_nitro or pad_nitro
	var nitro_trigger := (nitro_pressed_now and not _prev_nitro_key) or _hud.consume_touch_nitro()
	_prev_nitro_key = nitro_pressed_now
	var boost := 0.0 if reverse_dashing else _update_nitrous(dt, nitro_trigger)

	_last_handbrake = handbrake
	_last_tail_drifting = absf(tail_drift_1d) > DRIFT_STICK_DEADZONE or tail_drift.length() > DRIFT_STICK_DEADZONE
	_last_throttle = 0.0 if reverse_dashing else throttle

	var prev_x := _car.x
	var prev_z := _car.z
	_car.step(dt, throttle, brake, steer, handbrake, boost, tail_drift, tail_drift_1d)
	Perf.mark("input+car")
	_collide_car_with_world()
	if _dashing():
		var moved_x := _car.x - prev_x
		var moved_z := _car.z - prev_z
		_reverse_dash_distance += sqrt(moved_x * moved_x + moved_z * moved_z)
		if _reverse_dash_distance >= REVERSE_DASH_POWERED_DISTANCE:
			_end_reverse_dash()
	_check_drift_gates(dt, prev_x, prev_z)
	_player_stats.tick(dt, _car, Vector2(_car.x - prev_x, _car.z - prev_z).length(), _last_tail_drifting, boost > 0.01)
	_world.update_around(_car.x, _car.z)
	Perf.mark("world.collide+chunks")

	_emit_tyre_smoke(dt)
	_emit_exhaust_flames(dt)
	Perf.mark("emit_smoke")
	_spawner.update(dt, _time, _car, _enemies)
	Perf.mark("spawner")
	_enemies.update_enemies(
		dt,
		_car,
		_stats,
		_world,
		_smoke,
		_spawner.damage_scale(_time),
		_cb_player_hit,
		_cb_wreck,
		_cb_bump,
		_cb_scrape,
		_cb_kill,
		_cb_throw_pipe,
		_enemy_tracks,
		_track_time,
		_cb_akira,
	)
	Perf.mark("enemies.update")
	_world.step_world(dt, _car.x, _car.z)
	Perf.mark("world.step")
	_combat.update_gun(dt, _car, _stats, _enemies, _cb_shot)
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
	_enemies.sweep_dead(_cb_wreck, _cb_kill)
	_update_blasts(dt)
	_gather_nitrous()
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
	_hud.set_enemy_indicators(_enemies.active, _spawner.threats, _combat.get_pickups(), _car, _camera)
	_hud.set_enemy_health_bars(_enemies.active, _camera)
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
	_hud.set_threats(_spawner.threats, _cam_foreshortening, _cam_yaw)
	# The gauge shows the burn draining, else a full bank, else the next tank charging.
	var nitro_burning := _nitro_state == NITRO_BURNING
	var nitro_fill := 0.0
	if nitro_burning:
		nitro_fill = _nitro_burn / NITROUS_SECONDS
	elif _nitro_tanks >= _stats.nitro_max_tanks:
		nitro_fill = 1.0
	else:
		nitro_fill = _nitro_harm / NITROUS_HARM_PER_TANK
	_hud.set_nitro(_nitro_tanks, _stats.nitro_max_tanks, nitro_fill, nitro_burning)
	_hud.set_reverse_dash(_reverse_dash_cooldown, REVERSE_DASH_COOLDOWN, _dashing())
	Perf.mark("hud.threats+nitro")

	if _hp <= 0.0:
		_die()
	elif _scrap >= needed:
		_scrap -= needed
		_level += 1
		_audio.level_up()
		_hud.open_level_up(Upgrades.roll_choices(_levels, 3, _level), _levels)
		_pick_guard = LEVEL_UP_PICK_GUARD
		_set_phase(GamePhase.LEVELUP)


func _sample_hybrid_touch_drive(dt: float, drift_is_1d: bool) -> Vector3:
	# Hybrid Auto-Gas + Single Drift Pad:
	# - Car auto-accelerates at 100% throttle by default.
	# - 1st thumb (Drift Pad): X = steer & drift; Y pull-down = coast -> brake when solo.
	# - 2nd thumb (Tap/Hold Brake): touching anywhere immediately applies progressive
	#   trail-brake (38% on tap -> 100% held over 0.28s) and converts 1st thumb to pure drift.
	var pad := _hud.get_touch_layer()

	# 1. Second thumb: simple Tap/Hold progressive trail-brake (no vertical drag needed)
	var left_throttle := 1.0
	var left_brake := 0.0
	if pad.left_active:
		_second_thumb_hold += dt
		var ramp := clampf(_second_thumb_hold / SECOND_THUMB_BRAKE_RAMP, 0.0, 1.0)
		left_throttle = 0.0
		left_brake = lerpf(SECOND_THUMB_BRAKE_MIN, 1.0, ramp * ramp * (3.0 - 2.0 * ramp))
	else:
		_second_thumb_hold = 0.0

	# 2. First thumb (Drift Pad): steering (X) + hybrid pull-down coast/brake ONLY when solo.
	#    When a second thumb is down (pad.left_active), this pad becomes a pure drift pad.
	var steer := 0.0
	var right_throttle := 1.0
	var right_brake := 0.0
	if pad.right_active:
		var sx := pad.right_axis_x if drift_is_1d else (pad.right_dir.x * pad.right_magnitude)
		var abs_x := absf(sx)
		if abs_x > DRIFT_STICK_DEADZONE:
			var sx_norm := clampf((abs_x - DRIFT_STICK_DEADZONE) / (1.0 - DRIFT_STICK_DEADZONE), 0.0, 1.0)
			steer = pow(sx_norm, DRIFT_PAD_STEER_EXPO) * signf(sx)

		if not pad.left_active:
			var right_pull := maxf(0.0, -pad.right_axis_y)
			if right_pull > GameHud.RIGHT_PAD_BRAKE_THRESHOLD:
				right_throttle = 0.0
				var rb_norm := clampf(
					(right_pull - GameHud.RIGHT_PAD_BRAKE_THRESHOLD) / (RIGHT_PAD_BRAKE_FULL - GameHud.RIGHT_PAD_BRAKE_THRESHOLD),
					0.0,
					1.0,
				)
				right_brake = pow(rb_norm, 1.15)
			elif right_pull > GameHud.RIGHT_PAD_COAST_THRESHOLD:
				var coast_t := clampf(
					(right_pull - GameHud.RIGHT_PAD_COAST_THRESHOLD) / (GameHud.RIGHT_PAD_BRAKE_THRESHOLD - GameHud.RIGHT_PAD_COAST_THRESHOLD),
					0.0,
					1.0,
				)
				right_throttle = 1.0 - coast_t

	# 3. Combine both pedals: either hand can coast or brake cleanly
	var brake := maxf(left_brake, right_brake)
	var throttle := 0.0 if brake > 0.0 else minf(left_throttle, right_throttle)

	var in_brake := brake > 0.0
	var in_coast := throttle < 0.99 and not in_brake
	if in_brake and not _left_in_brake_zone and _brake_haptic_cd <= 0.0:
		_haptic(BRAKE_HAPTIC_MS, BRAKE_HAPTIC_AMP)
		_brake_haptic_cd = BRAKE_HAPTIC_COOLDOWN
	elif in_coast and not _in_coast_zone and not _left_in_brake_zone and _coast_haptic_cd <= 0.0:
		_haptic(COAST_HAPTIC_MS, COAST_HAPTIC_AMP)
		_coast_haptic_cd = BRAKE_HAPTIC_COOLDOWN
	_in_coast_zone = in_coast
	_left_in_brake_zone = in_brake

	return Vector3(steer, throttle, brake)


func _sample_right_drift_stick() -> Vector2:
	# Right floating 2D Drift Pad: inner 0..35% = grip steer only, outer 35..94% = rear-slip drift.
	var pad := _hud.get_touch_layer()
	var start_thr := GameHud.DRIFT_PAD_GRIP_ZONE
	if not pad.right_active or pad.right_magnitude < start_thr:
		return Vector2.ZERO
	var mag := SimMath.smoothstep_f(start_thr, 0.94, pad.right_magnitude)
	var world_ang := _cam_yaw + atan2(pad.right_dir.x, -pad.right_dir.y)
	return Vector2(sin(world_ang), cos(world_ang)) * mag


func _sample_right_drift_1d() -> float:
	# Right floating Drift Pad (1D car-relative): inner 0..35% = grip steer only,
	# outer 35..94% kicks tail opposite the turn direction so sliding right drifts right.
	var pad := _hud.get_touch_layer()
	var start_thr := GameHud.DRIFT_PAD_GRIP_ZONE
	if not pad.right_active or absf(pad.right_axis_x) < start_thr:
		return 0.0
	var mag := SimMath.smoothstep_f(start_thr, 0.94, absf(pad.right_axis_x))
	return -signf(pad.right_axis_x) * mag


func _dashing() -> bool:
	return _dash_state == DASH_LOCKED or _dash_state == DASH_ARMED


# Ticks the dash ability once per simulated frame, before the car steps.
# Returns whether the car is dashing this frame. The distance and wall exits
# are taken after the car has moved (_simulate, _collide_car_with_world).
func _update_reverse_dash(dt: float, trigger: bool, throttle: float) -> bool:
	if _dash_state == DASH_LOCKED or _dash_state == DASH_ARMED:
		if _dash_state == DASH_LOCKED and throttle < REVERSE_DASH_CANCEL_REARM_THROTTLE:
			_dash_state = DASH_ARMED
		var throttle_cancel := _dash_state == DASH_ARMED and throttle >= REVERSE_DASH_CANCEL_THROTTLE
		if throttle_cancel or _reverse_dash_time >= REVERSE_DASH_MAX_SECONDS:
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
		_begin_reverse_dash(throttle)
		return true
	return false


func _begin_reverse_dash(throttle: float) -> void:
	_dash_state = DASH_ARMED if throttle < REVERSE_DASH_CANCEL_REARM_THROTTLE else DASH_LOCKED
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
	_reverse_dash_cooldown = REVERSE_DASH_COOLDOWN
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
	var burned := NITROUS_SECONDS - _nitro_burn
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
	_nitro_burn = NITROUS_SECONDS
	_nitro_kick = 1.0
	_shake = maxf(_shake, 0.35)
	_effects.spawn_ring(ex, ez, 8.0)
	_gibs.sparks(ex, DesertTerrain.ground_height(ex, ez) + CarModel.EXHAUST_HEIGHT, ez, 14, 13.0, _car.vx - fx * 14.0, _car.vz - fz * 14.0)
	_smoke.shockwave(ex, ez, 9.0, 7.0)
	_audio.nitro_ignite()
	_hud.kick_rush()
	_haptic(220)


func _gather_nitrous() -> void:
	var harm := _enemies.take_harm_dealt() * _stats.nitro_charge_scale
	if _nitro_tanks >= _stats.nitro_max_tanks:
		_nitro_harm = 0.0
		return
	_nitro_harm += harm
	while _nitro_harm >= NITROUS_HARM_PER_TANK and _nitro_tanks < _stats.nitro_max_tanks:
		_nitro_harm -= NITROUS_HARM_PER_TANK
		_nitro_tanks += 1
		_audio.nitro_ready()
	if _nitro_tanks >= _stats.nitro_max_tanks:
		_nitro_harm = 0.0


func _emit_exhaust_flames(dt: float) -> void:
	if _nitro_level <= 0.0:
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
	_car.vx -= (1.0 + WALL_BOUNCE) * into * _contact.nx
	_car.vz -= (1.0 + WALL_BOUNCE) * into * _contact.nz
	_car.yaw_rate *= 0.6
	if _dashing() and impact > 8.0:
		var back_into := (-sin(_car.heading)) * _contact.nx + (-cos(_car.heading)) * _contact.nz
		if back_into < -0.5:
			_end_reverse_dash()
	if impact > 5.0:
		_shake = maxf(_shake, SimMath.saturate(impact / 25.0))
		_audio.thud(impact / 25.0)
		_haptic(100)
	if _contact.hard and not dash_hit and impact > SOLID_DAMAGE_MIN_SPEED:
		var pfx := sin(_car.heading)
		var pfz := cos(_car.heading)
		var prx := pfz
		var prz := -pfx
		var hit_face := EnemySystem.classify_face(-_contact.nx, -_contact.nz, pfx, pfz, prx, prz)
		var momentum := impact * EnemySystem.PLAYER_MASS
		var min_momentum := SOLID_DAMAGE_MIN_SPEED * EnemySystem.PLAYER_MASS
		var damage := minf((momentum - min_momentum) * SOLID_DAMAGE_PER_SPEED * EnemySystem.face_vuln(hit_face), SOLID_DAMAGE_MAX)
		if damage >= SOLID_DAMAGE_FLOOR and _damage_player(damage):
			_shake = maxf(_shake, 0.25 + SimMath.saturate(impact / 35.0) * 0.45)
			var hx := _car.x - _contact.nx * CAR_RADIUS
			var hz := _car.z - _contact.nz * CAR_RADIUS
			var hy := DesertTerrain.ground_height(hx, hz) + 0.75
			var strength := SimMath.saturate(damage / 20.0)
			_gibs.sparks(hx, hy, hz, 4 + int(round(strength * 8.0)), 14.0, _car.vx * 0.35, _car.vz * 0.35)
			_audio.crunch(0.35 + strength * 0.5, 0.95)
			_haptic(180)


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


func _pick_smoke_kind() -> int:
	var owned: Array[int] = []
	if _levels["ash"] > 0:
		owned.append(SmokeSystem.PUFF_ASH)
	if _levels["ember"] > 0:
		owned.append(SmokeSystem.PUFF_EMBER)
	if _levels["toxic"] > 0:
		owned.append(SmokeSystem.PUFF_TOXIC)
	if owned.is_empty():
		return SmokeSystem.PUFF_WHITE
	return owned[int(floor(_time / COMPOUND_BAND_SECONDS)) % owned.size()]


func _emit_tyre_smoke(dt: float) -> void:
	# Tyre heat model (CarBody._update_tyre_heat).
	var rear_int := _car.smoke_intensity()
	_smoke_output = SimMath.damp(_smoke_output, minf(1.5, _car.slide_intensity() + 0.7 * _car.burnout * _car.burnout) / 1.2, 8.0, dt)
	var fx := sin(_car.heading)
	var fz := cos(_car.heading)

	for w in 4:
		var spot := _wheel_pos(w)
		var from_x := _prev_wheel[w * 2]
		var from_z := _prev_wheel[w * 2 + 1]
		# Only the driven rear tyres smoke; fronts just leave tracks.
		var intensity := 0.0 if w < 2 else rear_int
		var slip_spd := _car.front_slip_speed if w < 2 else _car.rear_slip_speed
		_tracks.mark(w, spot.x, spot.y, slip_spd > TRACK_SLIP_SPEED or (w >= 2 and _car.burnout > TRACK_BURNOUT_MIN))

		if intensity > 0.04:
			_smoke_acc[w] += SMOKE_PUFFS_PER_SECOND * intensity * _stats.smoke_rate * dt
			var n := int(floor(_smoke_acc[w]))
			_smoke_acc[w] -= float(n)
			# Weak smoke makes tiny, thin, short-lived wisps; only near-max
			# intensity builds full-size clouds. Size follows intensity^1.5 for a
			# spread of intermediate puff sizes.
			# Above 1.0 (heat-soaked tyres) puffs keep growing a little and the
			# emission rate keeps rising.
			var size_t := SimMath.saturate(intensity)
			var size_scale := lerpf(SMOKE_MIN_SIZE_SCALE, 1.0, size_t * sqrt(size_t)) + maxf(0.0, intensity - 1.0) * SMOKE_OVERHEAT_GROWTH
			var puff_density := lerpf(SMOKE_MIN_DENSITY_SCALE, 1.0, size_t)
			var life_scale := lerpf(SMOKE_MIN_LIFE_SCALE, 1.0, size_t)
			for i in n:
				var t := (float(i) + randf()) / float(n)
				var sx := lerpf(from_x, spot.x, t)
				var sz := lerpf(from_z, spot.y, t)
				var fling := SMOKE_FLING + _car.burnout * 5.0 + minf(4.0, slip_spd * 0.3)
				var spill := (-1.0 if w % 2 == 0 else 1.0) * randf_range(0.2, 1.4)
				_smoke.emit(
					_pick_smoke_kind(),
					sx, DesertTerrain.ground_height(sx, sz) + 0.35, sz,
					_car.vx * SMOKE_CARRY - fx * fling + fz * spill + SimMath.rand_signed(0.6),
					randf_range(1.0, 2.6),
					_car.vz * SMOKE_CARRY - fz * fling - fx * spill + SimMath.rand_signed(0.6),
					randf_range(0.7, 1.0) * size_scale,
					SMOKE_GROWTH * _stats.smoke_spread * size_scale * randf_range(0.85, 1.15),
					SMOKE_LIFE_SECONDS * _stats.smoke_life * life_scale * randf_range(0.8, 1.2),
					0.9 * puff_density, 1.0,
				)
		_prev_wheel[w * 2] = spot.x
		_prev_wheel[w * 2 + 1] = spot.y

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


func _on_threat(threat: EnemySystem.Threat) -> void:
	_audio.warning(threat.kind == "boss")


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


func _on_pipe_hit(_enemy: Variant, damage: float, impact_speed: float, hx: float, _hy: float, hz: float) -> void:
	_shake = maxf(_shake, 0.18 + SimMath.saturate(impact_speed / 35.0) * 0.22)
	_audio.crunch(0.45, _loudness_at(hx, hz))
	if _damage_player(damage):
		_haptic(120)


func _on_enemy_wrecked(enemy: EnemySystem.Enemy) -> void:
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


func _on_enemy_akira(enemy: EnemySystem.Enemy) -> void:
	_audio.screech(enemy.akira_duration, 0.14, _loudness_at(enemy.x, enemy.z) * 0.45)


func _on_enemy_killed(enemy: EnemySystem.Enemy) -> void:
	_kills += 1
	var spec := enemy.spec
	var pieces := mini(10, int(ceil(spec.scrap / 3.0)))
	_combat.drop_pickup("scrap", enemy.x, enemy.z, pieces, spec.scrap / float(pieces))
	if randf() < REPAIR_DROP_CHANCE * (1.0 + spec.mass * 2.0):
		_combat.drop_pickup("repair", enemy.x, enemy.z, 1, Combat.REPAIR_DROP_VALUE)

	var y := DesertTerrain.ground_height(enemy.x, enemy.z) + 1.0
	var ember := enemy.ember_timer > 0.0 and _stats.ember_damage > 0.0
	var boss := spec.kind == "rig"
	var sz := SimMath.saturate(spec.radius / 3.6)
	_effects.spawn_blast(enemy.x, y, enemy.z, spec.radius * 1.6)
	_gibs.burst(
		spec.kind, enemy.x, enemy.z, enemy.heading, enemy.vx, enemy.vz,
		enemy.knock_x, enemy.knock_z, EMBER_GIB_POWER if ember else 1.0, ember,
	)
	_gibs.sparks(enemy.x, y, enemy.z, (14 if ember else 5) + int(round(spec.radius * 2.0)), 24.0 if ember else 15.0, enemy.vx, enemy.vz)
	var puff_count := 3 + int(round(spec.radius * 2.0))
	for i in puff_count:
		_smoke.emit(
			SmokeSystem.PUFF_FIRE if i % 3 == 0 else SmokeSystem.PUFF_SOOT,
			enemy.x + SimMath.rand_signed(spec.radius), y, enemy.z + SimMath.rand_signed(spec.radius),
			enemy.vx * 0.3 + SimMath.rand_signed(3.0), randf_range(2.0, 5.0), enemy.vz * 0.3 + SimMath.rand_signed(3.0),
			randf_range(0.6, 1.1) * (0.7 + spec.radius * 0.3), 1.6, randf_range(0.9, 1.8), 0.85, 2.0,
		)
	if ember:
		_pending_blasts.append(PendingBlast.new(enemy.x, enemy.z, BLAST_CHAIN_DELAY, _stats.ember_damage, _stats.ember_radius))
	elif boss:
		_fireball(enemy.x, enemy.z, BOSS_BLAST_RADIUS)
	else:
		_audio.wreck(sz, _loudness_at(enemy.x, enemy.z))
		_shake = maxf(_shake, (0.12 + 0.3 * sz) * _nearness_at(enemy.x, enemy.z))


func _nearness_at(x: float, z: float) -> float:
	return SimMath.saturate(1.0 - sqrt((x - _car.x) * (x - _car.x) + (z - _car.z) * (z - _car.z)) / 60.0)


func _loudness_at(x: float, z: float) -> float:
	var dx := x - _cam_target.x
	var dz := z - (-_cam_target.z)
	var fade := SimMath.saturate(1.0 - sqrt(dx * dx + dz * dz) / HEARING_RANGE)
	return fade * fade


func _update_blasts(dt: float) -> void:
	var detonated := false
	for i in range(_pending_blasts.size() - 1, -1, -1):
		var b := _pending_blasts[i]
		b.delay -= dt
		if b.delay > 0.0:
			continue
		_pending_blasts.remove_at(i)
		_detonate(b.x, b.z, b.radius, b.damage)
		detonated = true
	if detonated:
		_enemies.sweep_dead(_cb_wreck, _cb_kill)


func _detonate(x: float, z: float, radius: float, damage: float) -> void:
	_fireball(x, z, radius)
	if damage > 0.0:
		_enemies.hurt_area(x, z, radius, damage)


func _fireball(x: float, z: float, radius: float) -> void:
	var y := DesertTerrain.ground_height(x, z) + 1.2
	var near := _nearness_at(x, z)
	_effects.spawn_blast(x, y, z, radius)
	_effects.spawn_blast(x, y + 0.6, z, radius * 0.55)
	_effects.spawn_ring(x, z, radius * 1.7)
	_gibs.sparks(x, y, z, 16, 30.0, 0.0, 0.0)
	_smoke.shockwave(x, z, radius * 2.4, 16.0)
	for _i in 9:
		_smoke.emit(
			SmokeSystem.PUFF_FIRE,
			x + SimMath.rand_signed(radius * 0.5), y, z + SimMath.rand_signed(radius * 0.5),
			SimMath.rand_signed(7.0), randf_range(2.0, 7.0), SimMath.rand_signed(7.0),
			randf_range(1.0, 1.8), 3.0, randf_range(0.4, 0.8), 0.9, 2.5,
		)
	for _i in 4:
		_smoke.emit(
			SmokeSystem.PUFF_SOOT,
			x + SimMath.rand_signed(radius * 0.3), y + 1.0, z + SimMath.rand_signed(radius * 0.3),
			SimMath.rand_signed(2.0), randf_range(5.0, 9.0), SimMath.rand_signed(2.0),
			randf_range(1.0, 1.5), 2.2, randf_range(1.4, 2.2), 0.85, 2.5,
		)
	_audio.explosion(SimMath.saturate(radius / 10.0), _loudness_at(x, z))
	_shake = maxf(_shake, 0.75 * near)
	if near > 0.25:
		_haptic(180)


func _update_crates(dt: float) -> void:
	_next_crate -= dt
	if _next_crate > 0.0:
		return
	_next_crate = randf_range(CRATE_INTERVAL_MIN, CRATE_INTERVAL_MAX)
	var moving := sqrt(_car.vx * _car.vx + _car.vz * _car.vz) > 1.0
	var heading := atan2(_car.vx, _car.vz) + SimMath.rand_signed(CRATE_HEADING_SPREAD) if moving else randf() * TAU
	var dist := randf_range(CRATE_DISTANCE_MIN, CRATE_DISTANCE_MAX)
	while dist < CRATE_DISTANCE_LIMIT and SimMath.in_view(
		_car.x + sin(heading) * dist, _car.z + cos(heading) * dist, Combat.PICKUP_VIEW_PAD + CRATE_CLEARANCE
	):
		dist += CRATE_OFFSCREEN_STEP
	var spot := { "x": _car.x + sin(heading) * dist, "z": _car.z + cos(heading) * dist }
	_world.resolve(spot, CRATE_CLEARANCE, _contact)
	_combat.place_pickup("repair", spot["x"], spot["z"], Combat.REPAIR_CRATE_VALUE)


func _check_drift_gates(_dt: float, prev_x: float, prev_z: float) -> void:
	if _car.forward_speed <= 0.0 or _car.has_dash_momentum():
		return
	var heat_f := SimMath.saturate((_car.rear_tyre_heat - GATE_HEAT_MIN) / (CarBody.TYRE_MAX_HEAT - GATE_HEAT_MIN))
	var speed_f := SimMath.saturate((_car.speed - GATE_SPEED_MIN) / (GATE_SPEED_FULL - GATE_SPEED_MIN))
	if heat_f <= 0.0 or speed_f <= 0.0:
		return
	var gate := _world.find_gate_crossing(prev_x, prev_z, _car.x, _car.z)
	if gate == null:
		return
	var gap_f := SimMath.saturate((GATE_GAP_ZERO - gate.width) / (GATE_GAP_ZERO - World.GATE_GAP_MIN))
	var max_xp := maxf(GATE_XP_MAX_MIN, Upgrades.scrap_needed(_level) * GATE_XP_MAX_LEVEL_FRACTION)
	var xp := roundf(max_xp * heat_f * gap_f * speed_f)
	if xp < 1.0:
		return # Below threshold: no reward, and the gate stays up for another go.
	_world.clear_gate(gate)
	_scrap += xp
	_hud.show_xp_popup(int(xp))
	var quality := heat_f * gap_f * speed_f
	_audio.pickup(6.0 + quality * 4.0)
	_haptic(40)


func _on_spawn_cache(positions: PackedVector2Array) -> void:
	for pos in positions:
		_combat.place_pickup("scrap", pos.x, pos.y, 1.0, true)


func _collect(kind: String, value: float) -> void:
	if kind == "scrap":
		_scrap += value * Combat.SCRAP_XP_MULTIPLIER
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
	_stats = Upgrades.derive_stats(_levels)
	Upgrades.apply_to_car(_car, _stats)
	if Upgrades.HEAL_ON_PICK.has(upgrade.id):
		_hp = minf(_stats.max_hp, _hp + float(Upgrades.HEAL_ON_PICK[upgrade.id]))
	_invulnerable = LEVEL_UP_GRACE
	_car_model.sync_attachments(
		int(_levels.get("gun", 0)) > 0,
		int(_levels.get("fan", 0)) > 0,
		int(_levels.get("ram", 0)) > 0,
		int(_levels.get("mines", 0)) > 0,
		int(_levels.get("grenades", 0)) > 0,
	)
	_hud.set_loadout(_levels)
	_set_phase(GamePhase.PLAYING)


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
	)


func _snap_camera() -> void:
	_sync_orientation_camera()
	var h := DesertTerrain.ground_height(_car.x, _car.z)
	_cam_pivot = Vector3(_car.x, h, -_car.z)
	_cam_target = _cam_pivot
	_cam_distance = CAMERA_DISTANCE_LANDSCAPE_SLOW if _is_landscape else CAMERA_DISTANCE_PORTRAIT_SLOW
	_cam_pitch = CAMERA_PITCH_LANDSCAPE_SLOW_RAD if _is_landscape else CAMERA_PITCH_PORTRAIT_SLOW_RAD
	_cam_fov = CAMERA_FOV_LANDSCAPE_SLOW_DEG if _is_landscape else CAMERA_FOV_PORTRAIT_SLOW_DEG
	_cam_fwd_lead = CAMERA_LEAD_LANDSCAPE_SLOW if _is_landscape else CAMERA_LEAD_PORTRAIT_SLOW
	_cam_drift_zoom = 0.0
	_cam_yaw = SimMath.wrap_angle(_car.heading)
	_cam_yaw_vel = 0.0
	_cam_vel_blend = 0.0
	_nitro_view = 0.0
	_nitro_view_vel = 0.0
	_nitro_pull = 0.0
	_nitro_pull_vel = 0.0
	_nitro_kick = 0.0
	_update_camera(0.0)


func _world_target_yaw(dt: float) -> float:
	if _car.has_dash_momentum():
		return _cam_yaw
	var speed_gate := SimMath.smoothstep_f(1.5, 5.0, _car.speed)
	var fwd_gate := SimMath.smoothstep_f(-1.5, 0.5, _car.forward_speed)
	var target_blend := speed_gate * fwd_gate * CAMERA_VELOCITY_BLEND
	if dt > 0.0:
		# Smoothly damp velocity-vs-heading blend so braking into a deep drift
		# never swings the camera to car heading and then snaps it back on release.
		var blend_rate := 1.6 if target_blend < _cam_vel_blend else 2.2
		_cam_vel_blend = SimMath.damp(_cam_vel_blend, target_blend, blend_rate, dt)
	else:
		_cam_vel_blend = target_blend
	if _cam_vel_blend <= 0.001 or _car.speed <= 0.5:
		return _car.heading
	var vel_angle := atan2(_car.vx, _car.vz)
	return SimMath.wrap_angle(_car.heading + SimMath.wrap_angle(vel_angle - _car.heading) * _cam_vel_blend)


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

	var dist_slow := CAMERA_DISTANCE_LANDSCAPE_SLOW if _is_landscape else CAMERA_DISTANCE_PORTRAIT_SLOW
	var dist_fast := CAMERA_DISTANCE_LANDSCAPE_FAST if _is_landscape else CAMERA_DISTANCE_PORTRAIT_FAST
	var pitch_slow := CAMERA_PITCH_LANDSCAPE_SLOW_RAD if _is_landscape else CAMERA_PITCH_PORTRAIT_SLOW_RAD
	var pitch_fast := CAMERA_PITCH_LANDSCAPE_FAST_RAD if _is_landscape else CAMERA_PITCH_PORTRAIT_FAST_RAD
	var fov_slow := CAMERA_FOV_LANDSCAPE_SLOW_DEG if _is_landscape else CAMERA_FOV_PORTRAIT_SLOW_DEG
	var fov_fast := CAMERA_FOV_LANDSCAPE_FAST_DEG if _is_landscape else CAMERA_FOV_PORTRAIT_FAST_DEG
	var lead_slow := CAMERA_LEAD_LANDSCAPE_SLOW if _is_landscape else CAMERA_LEAD_PORTRAIT_SLOW
	var lead_fast := CAMERA_LEAD_LANDSCAPE_FAST if _is_landscape else CAMERA_LEAD_PORTRAIT_FAST

	var aim_y := DesertTerrain.ground_height(_car.x, _car.z)
	var raw_target_yaw := _world_target_yaw(dt)
	var abs_slip := absf(_car.get_drift_angle()) if _car.speed > CAMERA_DRIFT_MIN_SPEED else 0.0
	var drift_factor := SimMath.smoothstep_f(CAMERA_DRIFT_ANGLE_MIN, CAMERA_DRIFT_ANGLE_FULL, abs_slip)
	# Dash framing holds from launch until the arrest skid has shed its speed.
	var dash_cam := _car.has_dash_momentum()
	var target_fwd_lead := (
		lead_slow + CAMERA_DASH_LEAD_EXTRA
		if dash_cam
		else lerpf(lead_slow, lead_fast, forward_fraction) + CAMERA_NITRO_LEAD_EXTRA * _nitro_view
	)

	if dt > 0.0:
		# Soft deadzone suppresses micro-steer wobble down straights without any hard kink
		var yaw_err := SimMath.wrap_angle(raw_target_yaw - _cam_yaw)
		var dead_blend := SimMath.smoothstep_f(0.0, CAMERA_YAW_DEADZONE_RAD * 2.4, absf(yaw_err))
		var eff_target_yaw := SimMath.wrap_angle(_cam_yaw + yaw_err * lerpf(0.22, 1.0, dead_blend))

		var low_speed_factor := 1.0 - SimMath.smoothstep_f(2.0, 9.0, _car.speed)
		var yaw_smooth := CAMERA_YAW_SMOOTH_GRIP
		if dash_cam:
			yaw_smooth = CAMERA_YAW_SMOOTH_DASH
		else:
			yaw_smooth = lerpf(CAMERA_YAW_SMOOTH_GRIP, CAMERA_YAW_SMOOTH_DRIFT, drift_factor)
			yaw_smooth = maxf(yaw_smooth, lerpf(CAMERA_YAW_SMOOTH_GRIP, CAMERA_YAW_SMOOTH_LOW_SPEED, low_speed_factor))

		var yaw_step := SimMath.smooth_damp_angle(
			_cam_yaw,
			eff_target_yaw,
			_cam_yaw_vel,
			yaw_smooth,
			CAMERA_MAX_YAW_SPEED,
			dt,
		)
		_cam_yaw = yaw_step.x
		_cam_yaw_vel = yaw_step.y

		_cam_pivot.x = SimMath.damp(_cam_pivot.x, _car.x, CAMERA_PIVOT_FOLLOW_RATE, dt)
		_cam_pivot.z = SimMath.damp(_cam_pivot.z, -_car.z, CAMERA_PIVOT_FOLLOW_RATE, dt)
		_cam_pivot.y = SimMath.damp(_cam_pivot.y, aim_y, 3.5, dt)
		var drift_zoom_target := drift_factor * speed_fraction
		_cam_drift_zoom = SimMath.damp(_cam_drift_zoom, drift_zoom_target, 1.8 if drift_zoom_target > _cam_drift_zoom else 1.1, dt)
		_cam_distance = SimMath.damp(_cam_distance, lerpf(dist_slow, dist_fast, speed_fraction) + CAMERA_DRIFT_ZOOM_EXTRA * _cam_drift_zoom, 2.0, dt)
		_cam_pitch = SimMath.damp(_cam_pitch, lerpf(pitch_slow, pitch_fast, forward_fraction), 2.2, dt)
		_cam_fov = SimMath.damp(_cam_fov, lerpf(fov_slow, fov_fast, forward_fraction), 2.2, dt)
		_cam_fwd_lead = SimMath.damp(_cam_fwd_lead, target_fwd_lead, 3.5, dt)
	else:
		_cam_yaw = SimMath.wrap_angle(raw_target_yaw)
		_cam_yaw_vel = 0.0
		_cam_pivot = Vector3(_car.x, aim_y, -_car.z)
		_cam_drift_zoom = 0.0
		_cam_distance = dist_slow
		_cam_pitch = pitch_slow
		_cam_fov = fov_slow
		_cam_fwd_lead = lead_slow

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

	var sy := sin(_cam_yaw)
	var cy := cos(_cam_yaw)
	var cam_fwd := Vector3(sy, 0.0, -cy)
	var sin_p := sin(_cam_pitch)
	var cos_p := cos(_cam_pitch)
	var cam_dir := -cam_fwd * cos_p + Vector3.UP * sin_p
	_cam_target = _cam_pivot + cam_fwd * _cam_fwd_lead
	var dist := _cam_distance + NITROUS_PULLBACK * _nitro_pull

	_cam_foreshortening = sin_p
	_camera.fov = _cam_fov + NITROUS_FOV_DEG * _nitro_view + NITROUS_FOV_KICK_DEG * _nitro_kick * _nitro_kick
	_camera.position = _cam_target + cam_dir * dist + shake_vec
	_camera.look_at(_cam_target + shake_vec, Vector3.UP)
	SimMath.update_view(_camera)


func _haptic(ms: int, amplitude: float = -1.0) -> void:
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(ms, amplitude)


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
	_env.fog_depth_begin = FOG_START_PORTRAIT
	_env.fog_depth_end = FOG_END_PORTRAIT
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
	_camera.fov = CAMERA_FOV_PORTRAIT_SLOW_DEG
	_camera.near = 2.0
	_camera.far = 700.0
	_camera.current = true
	add_child(_camera)
