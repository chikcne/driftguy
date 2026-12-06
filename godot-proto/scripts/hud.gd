class_name GameHud
extends CanvasLayer

# Responsive Portrait + Landscape Driftguy HUD with True Twin-Stick Touch Controls:
# - Left half of screen: Floating 360° Drive Joystick (direction = steer, distance = analog gas, lift = coast)
# - Right half of screen: Floating 360° Rear-Drift Joystick (moves the rear wheels in the joystick's direction)
# - Only 3 action buttons: NITRO, BACK DASH, and BRAKE — all moveable via Settings ("Move Buttons"),
#   persisted separately for Portrait and Landscape orientations.

signal start_pressed
signal retry_pressed
signal pause_pressed
signal resume_pressed
signal mute_pressed
signal upgrade_picked(upgrade: Upgrades.UpgradeDef)

const LAYOUT_SAVE_PATH := "user://button_layout_v2.cfg"
const DRIFT_STYLE_THUMB_1D := "thumb_1d"
const DRIFT_STYLE_STICK_2D := "stick_2d"
const DRIFT_PAD_GRIP_ZONE := 0.35
const LEFT_PEDAL_BRAKE_THRESHOLD := 0.18
const RIGHT_PAD_COAST_THRESHOLD := 0.36
const RIGHT_PAD_BRAKE_THRESHOLD := 0.62

# What the reverse-dash widgets show, worked out once in set_reverse_dash().
const DASH_SHOW_READY := 0
const DASH_SHOW_ACTIVE := 1
const DASH_SHOW_COOLING := 2
const INDICATOR_MAX_RANGE := 185.0
const INDICATOR_CLOSE_RANGE := 30.0
const INDICATOR_CLUSTER_ANGLE := 0.22
const INDICATOR_MAX_COUNT := 16
const INDICATOR_ONSCREEN_PAD := 14.0
const GROUND_FORESHORTENING := 0.8
const NITRO_BURN_COLOR := Color("#e0f7ff")
const RUSH_SPEED_COLOR := Color("#c9efff")

var touch_nitro_queued := false
var touch_reverse_dash_queued := false

var _root: Control
var _current_phase := GamePhase.TITLE # Mirror of main.gd's phase; picks the screen
var _is_landscape := false
# Modal layout editor over the phase's screen. While it is up show_phase() only
# records the phase; closing it shows whichever phase is current by then.
var _editing_layout := false

# Overlays
var _hit_rect: ColorRect
var _hit_mat: ShaderMaterial
var _hit_flash := 0.0
var _rush_rect: ColorRect
var _rush_mat: ShaderMaterial
var _rush_kick := 0.0

# Gameplay HUD container
var _hud_layer: Control
var _touch_layer: TwinStickTouchLayer
var _car_arcs: CarHugArcsLayer
var _xp_popups: XpPopupLayer
var _xp_bg: ColorRect
var _xp_fill: ColorRect
var _top_bar: HBoxContainer
var _level_label: Label
var _timer_label: Label
var _kills_label: Label
var _pause_btn: Button
var _pause_icon: Control
var _pause_btn_resume := false
var _loadout_flow: HFlowContainer
var _pause_loadout_card: PanelContainer
var _enemy_health_bars: EnemyHealthBarsLayer
var _enemy_arrows: Control
var _arrow_pool: Array[IndicatorArrow] = []
var _arrows_used := 0
var _arrows_shown := 0

# Layout edit overlay banner
var _layout_edit_bar: PanelContainer
var _stick_size_label: Label
var _stick_size_slider: HSlider
var _drift_size_label: Label
var _drift_size_slider: HSlider
var _edit_buttons_btn: Button

# Scratch buffers for set_enemy_indicators(), reused every frame.
var _pts_scrap := PackedFloat64Array()
var _pts_repair := PackedFloat64Array()
var _pts_enemy := PackedFloat64Array()
var _cand_key := PackedFloat64Array()
var _cand_dist := PackedFloat64Array()
var _cand_ux := PackedFloat64Array()
var _cand_uy := PackedFloat64Array()
var _cand_angle := PackedFloat64Array()
var _cl_x := PackedFloat64Array()
var _cl_y := PackedFloat64Array()
var _cl_angle := PackedFloat64Array()
var _cl_dist := PackedFloat64Array()
var _cl_count := PackedInt32Array()

# Cached HUD label values
var _shown_seconds := -1
var _shown_kills := -1
var _shown_level := -1
var _shown_kmh := -1
var _shown_hp := -1
var _shown_max_hp := -1
var _shown_nitro_state := -1
var _shown_dash_state := -999
var _rush_tinted := false
var _prewarm_shaders := false
var _threats_layer: Control
var _threat_markers: Array[ThreatMarker] = []

# Screens
var _title_screen: Control
var _title_margin: MarginContainer
var _title_lbl: Label
var _title_btn: Button
var _title_drift_btn: Button
var _title_invert_btn: Button
var _title_drift_key_lbl: Label
var _title_drift_desc_lbl: Label
var _levelup_screen: Control
var _levelup_margin: MarginContainer
var _levelup_heading: Label
var _cards_container: BoxContainer
var _pause_screen: Control
var _pause_drift_btn: Button
var _pause_invert_btn: Button
var _pause_stick_btn: Button
var _pause_drift_size_btn: Button
var _pause_buttons_btn: Button
var _pause_mute_btn: Button
var _gameover_screen: Control
var _gameover_survived: Label
var _gameover_kills: Label
var _gameover_level: Label
var _retry_btn: Button
var _gameover_drift_grid: GridContainer
var _stats_screen: Control
var _stats_body: VBoxContainer
var _player_stats: PlayerStats

var _choices: Array[Upgrades.UpgradeDef] = []
var _levels_snapshot: Dictionary = {}
var _card_buttons: Array[Button] = []
var _selected_card := 0
var _pulse_clock := 0.0


class EnemyHealthBarsLayer:
	extends Control

	const BG_COLOR := Color(0.168, 0.114, 0.102, 0.82)
	const FILL_COLOR := Palette.CAR_STRIPE
	const BORDER_COLOR := Color(Palette.INK.r, Palette.INK.g, Palette.INK.b, 0.94)
	const BOSS_BORDER_COLOR := Palette.SCRAP
	const FLASH_COLOR := Palette.PAPER
	const SCREEN_LIFT := 8.0
	const OFFSCREEN_PAD := 40.0

	var _xs := PackedFloat32Array()
	var _ys := PackedFloat32Array()
	var _ws := PackedFloat32Array()
	var _hs := PackedFloat32Array()
	var _fracs := PackedFloat32Array()
	var _flinches := PackedFloat32Array()
	var _bosses := PackedByteArray()
	var _count := 0
	var _had_bars := false

	func clear_bars() -> void:
		_count = 0
		if _had_bars:
			_had_bars = false
			queue_redraw()

	func update_bars(enemies: Array, camera: Camera3D, vp_size: Vector2) -> void:
		_count = 0
		if camera != null and not enemies.is_empty():
			var inv_cam := camera.global_transform.affine_inverse()
			for enemy: EnemySystem.Enemy in enemies:
				if enemy.hp <= 0.0 or enemy.max_hp <= 0.0 or enemy.hp >= enemy.max_hp:
					continue
				var height_offset := 2.5
				var bar_w := 30.0
				var bar_h := 4.5
				var is_boss := 0
				match enemy.spec.kind:
					"bike":
						height_offset = 2.4
						bar_w = 24.0
						bar_h = 4.0
					"buggy":
						height_offset = 2.5
						bar_w = 30.0
						bar_h = 4.5
					"interceptor":
						height_offset = 2.2
						bar_w = 32.0
						bar_h = 4.5
					"truck":
						height_offset = 3.7
						bar_w = 38.0
						bar_h = 5.0
					"rig":
						height_offset = 5.3
						bar_w = 56.0
						bar_h = 7.0
						is_boss = 1

				var world_pos := Vector3(enemy.x, DesertTerrain.ground_height(enemy.x, enemy.z) + height_offset, -enemy.z)
				var cam_local := inv_cam * world_pos
				if cam_local.z >= -0.5:
					continue
				var proj := camera.unproject_position(world_pos)
				if (
					proj.x < -OFFSCREEN_PAD
					or proj.x > vp_size.x + OFFSCREEN_PAD
					or proj.y < -OFFSCREEN_PAD
					or proj.y > vp_size.y + OFFSCREEN_PAD
				):
					continue

				if _count >= _xs.size():
					var next_cap := maxi(32, _xs.size() * 2)
					_xs.resize(next_cap)
					_ys.resize(next_cap)
					_ws.resize(next_cap)
					_hs.resize(next_cap)
					_fracs.resize(next_cap)
					_flinches.resize(next_cap)
					_bosses.resize(next_cap)

				_xs[_count] = proj.x
				_ys[_count] = proj.y
				_ws[_count] = bar_w
				_hs[_count] = bar_h
				_fracs[_count] = clampf(enemy.hp / enemy.max_hp, 0.0, 1.0)
				_flinches[_count] = clampf(enemy.flinch, 0.0, 1.0)
				_bosses[_count] = is_boss
				_count += 1

		if _count > 0 or _had_bars:
			_had_bars = _count > 0
			queue_redraw()

	func _draw() -> void:
		if _count <= 0:
			return
		var has_boss := false
		for i in _count:
			if _bosses[i] != 0:
				has_boss = true
				continue
			_draw_bar(i, false)
		if has_boss:
			for i in _count:
				if _bosses[i] != 0:
					_draw_bar(i, true)

	func _draw_bar(i: int, is_boss: bool) -> void:
		var w := _ws[i]
		var h := _hs[i]
		var x := _xs[i] - w * 0.5
		var y := _ys[i] - SCREEN_LIFT - h
		var rect := Rect2(x, y, w, h)
		draw_rect(rect, BG_COLOR, true)
		var fill_w := clampf(w * _fracs[i], 1.5, w)
		var fill_col := FILL_COLOR.lerp(FLASH_COLOR, _flinches[i] * 0.45)
		draw_rect(Rect2(x, y, fill_w, h), fill_col, true)
		if is_boss:
			draw_rect(rect.grow(1.5), BORDER_COLOR, false, 1.5)
			draw_rect(rect, BOSS_BORDER_COLOR, false, 1.2)
		else:
			draw_rect(rect, BORDER_COLOR, false, 1.2)


class IndicatorArrow:
	extends Node2D
	var fill_color: Color = Palette.CAR_STRIPE
	var pack: bool = false

	func _draw() -> void:
		var ink := Color(Palette.INK.r, Palette.INK.g, Palette.INK.b, 1.0)
		if pack:
			var pw := 12.0
			var ph := 15.0
			var ox := -8.5
			var ppts := PackedVector2Array([
				Vector2(ox - pw * 0.5, -ph * 0.5),
				Vector2(ox + pw * 0.5, 0.0),
				Vector2(ox - pw * 0.5, ph * 0.5),
				Vector2(ox - pw * 0.16, 0.0),
			])
			var amber := Color(Palette.CAR_STRIPE_ALT.r, Palette.CAR_STRIPE_ALT.g, Palette.CAR_STRIPE_ALT.b, 1.0)
			draw_colored_polygon(ppts, amber)
			draw_polyline(PackedVector2Array([ppts[0], ppts[1], ppts[2], ppts[3], ppts[0]]), ink, 2.0, true)
		var w := 16.0
		var h := 19.0
		var pts := PackedVector2Array([
			Vector2(-w * 0.5, -h * 0.5),
			Vector2(w * 0.5, 0.0),
			Vector2(-w * 0.5, h * 0.5),
			Vector2(-w * 0.16, 0.0),
		])
		draw_colored_polygon(pts, Color(fill_color.r, fill_color.g, fill_color.b, 1.0))
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), ink, 2.2, true)


class ThreatArrow:
	extends Control
	var arrow_color: Color = Palette.SCRAP
	var is_boss: bool = false

	func _draw() -> void:
		var w := 26.0 if is_boss else 20.0
		var h := 30.0 if is_boss else 22.0
		var pts := PackedVector2Array([
			Vector2(-w * 0.5, -h * 0.5),
			Vector2(w * 0.5, 0.0),
			Vector2(-w * 0.5, h * 0.5),
			Vector2(-w * 0.16, 0.0),
		])
		draw_colored_polygon(pts, arrow_color)
		var outline := PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]])
		draw_polyline(outline, Palette.INK, 2.5, true)


class TwinStickTouchLayer:
	extends Control
	# True Twin-Stick Multi-Touch Layer:
	# - Left half of screen: Floating Cartesian Drive Pad (X steer + Y gas/brake), double-tap to nitro
	# - Right half of screen: Floating Rear-Drift Control (1D slider or 2D stick), double-tap to reverse dash
	# - Moveable action buttons: NITRO, BACK DASH (saved separately per orientation)

	signal nitro_triggered
	signal dash_triggered

	const NO_FINGER := -1
	const MM_PER_INCH := 25.4
	const FALLBACK_SHORT_MM := 68.0
	const BTN_RADIUS := 42.0
	const HIT_PAD := 8.0
	const EDIT_GRID_STEP := 20.0
	const BTN_GREY := Color(0.42, 0.42, 0.44, 0.78)
	const BTN_BROWN := Color(0.55, 0.28, 0.14, 0.96)
	const BTN_BLUE := Color(0.11, 0.68, 0.98, 0.96)
	const BTN_BLUE_BURN := Color(0.56, 0.90, 1.0, 1.0)
	const DRIVE_STICK_RADIUS_MM := 14.45
	const STICK_SCALE_MIN := 0.70
	const STICK_SCALE_MAX := 1.60
	const STICK_SCALE_DEFAULT := 1.0
	const DRIFT_STICK_RADIUS_MM := 13.175
	const THUMB_DRIFT_HALF_WIDTH_MM := 15.3
	const DRIFT_SCALE_MIN := 0.65
	const DRIFT_SCALE_MAX := 1.65
	const DRIFT_SCALE_DEFAULT := 1.0
	const STICK_DEADZONE_MM := 1.7
	const TAP_MAX_DRAG_MM := 5.0
	const DOUBLE_TAP_MAX_DIST_MM := 22.0

	const DEFAULT_PORTRAIT := {
		"nitro": Vector2(0.24, 0.925),
		"dash": Vector2(0.76, 0.925),
	}
	const DEFAULT_LANDSCAPE := {
		"nitro": Vector2(0.72, 0.855),
		"dash": Vector2(0.84, 0.855),
	}

	var edit_mode := false
	var show_action_buttons := false
	var drift_style := "thumb_1d"
	var drift_inverted := false
	var stick_scale := STICK_SCALE_DEFAULT
	var drift_scale := DRIFT_SCALE_DEFAULT

	# Live outputs
	var left_active := false
	var left_dir := Vector2.ZERO
	var left_magnitude := 0.0
	var left_axis := Vector2.ZERO # y: 0 coast .. -1 full brake

	var right_active := false
	var right_dir := Vector2.ZERO
	var right_magnitude := 0.0
	var right_axis_x := 0.0
	var right_axis_y := 0.0 # +1 up, 0 center, -1 full pull-down (coast -> brake)

	var dash_held := false
	var nitro_held := false

	# Visual feedback
	var _shown_throttle := 0.0
	var _shown_brake := 0.0
	var _nitro_tanks := 2
	var _nitro_max_tanks := 2
	var _nitro_fill_frac := 0.0
	var _nitro_burning := false
	var _dash_cd_frac := 0.0
	var _dash_cooling := false
	var _dash_active := false

	# Separate persisted normalized layouts for portrait and landscape
	var _layout_portrait: Dictionary = {}
	var _layout_landscape: Dictionary = {}

	# What each finger on the glass is doing (_finger_owner: finger index -> OWNER_*).
	#
	#   NONE --pressed on a button--> NITRO / DASH --lifted--> NONE
	#   NONE --pressed, or dragged, onto a free half of the screen--> LEFT_STICK / RIGHT_STICK --lifted--> NONE
	#
	# A finger keeps its job until it lifts. One that lands on the top HUD strip,
	# or on a half whose stick is already taken, stays NONE (it has no entry) and
	# can still pick up a free stick by dragging onto it.
	const OWNER_NONE := 0
	const OWNER_LEFT_STICK := 1
	const OWNER_RIGHT_STICK := 2
	const OWNER_NITRO := 3
	const OWNER_DASH := 4
	var _finger_owner: Dictionary = {}
	var _finger_tap_side: Dictionary = {} # finger index -> 0 (left half = nitro) or 1 (right half = dash)

	# Double-tap recogniser, one per half of the screen (left fires nitro,
	# right fires reverse dash). The taps are the same presses that grab the stick.
	#
	#   IDLE --press--> DOWN --lifted within MAX_HOLD_MS--> ARMED --press in time and nearby--> IDLE (fires)
	#   DOWN --dragged too far, or held too long--> IDLE
	#   ARMED --press too late or too far away--> DOWN (it counts as a new first tap)
	#   ARMED --a button pressed on this half--> IDLE
	#
	# ARMED does not time out on its own; the gap is measured at the next press.
	class DoubleTap:
		extends RefCounted
		const MAX_HOLD_MS := 240
		const GAP_MS := 280
		const IDLE := 0
		const DOWN := 1
		const ARMED := 2
		var state := IDLE
		var at := Vector2.ZERO # Where the tap went down
		var since_ms := 0 # DOWN: when it was pressed. ARMED: when it was lifted

		# A finger took this half's stick. Returns true when that completes a double tap.
		func press(pos: Vector2, max_dist: float) -> bool:
			var now_ms := Time.get_ticks_msec()
			if state == ARMED and (now_ms - since_ms) <= GAP_MS and pos.distance_to(at) <= max_dist:
				state = IDLE
				return true
			state = DOWN
			since_ms = now_ms
			at = pos
			return false

		# The pressed finger moved or was replaced: this press is a stick grab, not a tap.
		func drop_press() -> void:
			if state == DOWN:
				state = IDLE

		func lift() -> void:
			if state != DOWN:
				return
			var now_ms := Time.get_ticks_msec()
			if (now_ms - since_ms) <= MAX_HOLD_MS:
				state = ARMED
				since_ms = now_ms
			else:
				state = IDLE

		# Forget a first tap that is waiting for its second.
		func disarm() -> void:
			if state == ARMED:
				state = IDLE

		func reset() -> void:
			state = IDLE

	# Left drive joystick state
	var _left_finger := NO_FINGER
	var _left_origin := Vector2.ZERO
	var _left_knob := Vector2.ZERO
	var _left_radius := 96.0
	var _left_deadzone := 11.0

	# Right rear-drift joystick state
	var _right_finger := NO_FINGER
	var _right_origin := Vector2.ZERO
	var _right_knob := Vector2.ZERO
	var _right_radius := 88.0
	var _right_deadzone := 10.0

	var _left_tap := DoubleTap.new() # -> nitro
	var _right_tap := DoubleTap.new() # -> reverse dash

	# Layout editor drag state
	var _edit_finger := NO_FINGER
	var _edit_key := ""
	var _edit_grab_offset := Vector2.ZERO

	func _init() -> void:
		reset_all_layouts(false)
		load_layout()

	func _is_landscape() -> bool:
		return size.x > size.y

	func _active_layout() -> Dictionary:
		return _layout_landscape if _is_landscape() else _layout_portrait

	func _top_ignore_y() -> float:
		return 82.0 if _is_landscape() else 136.0

	func _bottom_safe() -> float:
		return 18.0 if _is_landscape() else 28.0

	func _side_safe() -> float:
		return 36.0 if _is_landscape() else 14.0

	func set_edit_mode(enabled: bool) -> void:
		edit_mode = enabled
		release_all()
		queue_redraw()

	func reset_current_layout(save_now: bool = true) -> void:
		if _is_landscape():
			_layout_landscape = DEFAULT_LANDSCAPE.duplicate()
		else:
			_layout_portrait = DEFAULT_PORTRAIT.duplicate()
		stick_scale = STICK_SCALE_DEFAULT
		drift_scale = DRIFT_SCALE_DEFAULT
		if save_now:
			save_layout()
		queue_redraw()

	func reset_all_layouts(save_now: bool = true) -> void:
		_layout_portrait = DEFAULT_PORTRAIT.duplicate()
		_layout_landscape = DEFAULT_LANDSCAPE.duplicate()
		stick_scale = STICK_SCALE_DEFAULT
		drift_scale = DRIFT_SCALE_DEFAULT
		if save_now:
			save_layout()
		queue_redraw()

	func save_layout() -> void:
		var cfg := ConfigFile.new()
		for k: String in ["nitro", "dash"]:
			cfg.set_value("portrait", k, _layout_portrait[k])
			cfg.set_value("landscape", k, _layout_landscape[k])
		cfg.set_value("settings", "drift_style", drift_style)
		cfg.set_value("settings", "drift_inverted", drift_inverted)
		cfg.set_value("settings", "stick_scale", stick_scale)
		cfg.set_value("settings", "drift_scale", drift_scale)
		cfg.set_value("settings", "show_action_buttons", show_action_buttons)
		cfg.save(LAYOUT_SAVE_PATH)

	func load_layout() -> void:
		var cfg := ConfigFile.new()
		if cfg.load(LAYOUT_SAVE_PATH) != OK:
			return
		for k: String in ["nitro", "dash"]:
			var vp_pos: Variant = cfg.get_value("portrait", k, DEFAULT_PORTRAIT[k])
			if vp_pos is Vector2:
				_layout_portrait[k] = Vector2(clampf(vp_pos.x, 0.06, 0.94), clampf(vp_pos.y, 0.14, 0.96))
			var vl_pos: Variant = cfg.get_value("landscape", k, DEFAULT_LANDSCAPE[k])
			if vl_pos is Vector2:
				_layout_landscape[k] = Vector2(clampf(vl_pos.x, 0.06, 0.94), clampf(vl_pos.y, 0.16, 0.94))
		var saved_style: String = str(cfg.get_value("settings", "drift_style", "thumb_1d"))
		if saved_style == "thumb_1d" or saved_style == "stick_2d":
			drift_style = saved_style
		var saved_inv: Variant = cfg.get_value("settings", "drift_inverted", false)
		if saved_inv is bool:
			drift_inverted = saved_inv
		var saved_scale: Variant = cfg.get_value("settings", "stick_scale", STICK_SCALE_DEFAULT)
		if saved_scale is float or saved_scale is int:
			stick_scale = clampf(float(saved_scale), STICK_SCALE_MIN, STICK_SCALE_MAX)
		var saved_drift_scale: Variant = cfg.get_value("settings", "drift_scale", DRIFT_SCALE_DEFAULT)
		if saved_drift_scale is float or saved_drift_scale is int:
			drift_scale = clampf(float(saved_drift_scale), DRIFT_SCALE_MIN, DRIFT_SCALE_MAX)
		var saved_btns: Variant = cfg.get_value("settings", "show_action_buttons", false)
		if saved_btns is bool:
			show_action_buttons = saved_btns

	func set_stick_scale(scale_val: float, save_now: bool = true) -> void:
		var next_scale := clampf(scale_val, STICK_SCALE_MIN, STICK_SCALE_MAX)
		if absf(stick_scale - next_scale) < 0.001:
			return
		stick_scale = next_scale
		_left_radius = _calc_left_radius()
		_left_deadzone = minf(STICK_DEADZONE_MM * _units_per_mm(), _left_radius * 0.18)
		if save_now:
			save_layout()
		queue_redraw()

	func set_drift_scale(scale_val: float, save_now: bool = true) -> void:
		var next_scale := clampf(scale_val, DRIFT_SCALE_MIN, DRIFT_SCALE_MAX)
		if absf(drift_scale - next_scale) < 0.001:
			return
		drift_scale = next_scale
		_right_radius = _calc_right_radius()
		var dz_frac := 0.14 if drift_style == "thumb_1d" else 0.18
		_right_deadzone = minf(STICK_DEADZONE_MM * _units_per_mm(), _right_radius * dz_frac)
		if save_now:
			save_layout()
		queue_redraw()

	func set_drift_inverted(inverted: bool, save_now: bool = true) -> void:
		if drift_inverted == inverted:
			return
		drift_inverted = inverted
		if save_now:
			save_layout()
		queue_redraw()

	func set_show_action_buttons(enabled: bool, save_now: bool = true) -> void:
		if show_action_buttons == enabled:
			return
		show_action_buttons = enabled
		if not show_action_buttons:
			dash_held = false
			nitro_held = false
			if _edit_key == "nitro" or _edit_key == "dash":
				_edit_finger = NO_FINGER
				_edit_key = ""
		if save_now:
			save_layout()
		queue_redraw()

	func set_drift_style(style: String, save_now: bool = true) -> void:
		var next_style := "stick_2d" if style == "stick_2d" else "thumb_1d"
		if drift_style == next_style:
			return
		drift_style = next_style
		if _right_finger != NO_FINGER:
			_finger_owner.erase(_right_finger)
			_right_finger = NO_FINGER
		right_active = false
		right_dir = Vector2.ZERO
		right_magnitude = 0.0
		right_axis_x = 0.0
		right_axis_y = 0.0
		_right_knob = Vector2.ZERO
		_right_tap.reset()
		if save_now:
			save_layout()
		queue_redraw()

	func set_feedback(throttle_level: float, brake_level: float) -> void:
		var t := clampf(throttle_level, 0.0, 1.0)
		var b := clampf(brake_level, 0.0, 1.0)
		if absf(t - _shown_throttle) > 0.02 or absf(b - _shown_brake) > 0.02:
			_shown_throttle = t
			_shown_brake = b
			if _left_finger != NO_FINGER:
				queue_redraw()

	func set_nitro_visual(tanks: int, max_tanks: int, fill: float, burning: bool) -> void:
		var clamped_max := maxi(1, max_tanks)
		var clamped_fill := clampf(fill, 0.0, 1.0)
		if tanks != _nitro_tanks or clamped_max != _nitro_max_tanks or burning != _nitro_burning or absf(clamped_fill - _nitro_fill_frac) > 0.01:
			_nitro_tanks = tanks
			_nitro_max_tanks = clamped_max
			_nitro_fill_frac = clamped_fill
			_nitro_burning = burning
			queue_redraw()

	func set_dash_visual(dash_show: int, cooldown: float, max_cooldown: float) -> void:
		var cooling := dash_show == DASH_SHOW_COOLING
		var dashing := dash_show == DASH_SHOW_ACTIVE
		var frac := 1.0 - clampf(cooldown / maxf(0.01, max_cooldown), 0.0, 1.0) if cooling else 0.0
		if cooling != _dash_cooling or dashing != _dash_active or absf(frac - _dash_cd_frac) > 0.005:
			_dash_cooling = cooling
			_dash_active = dashing
			_dash_cd_frac = frac
			queue_redraw()

	func get_button_center(key: String) -> Vector2:
		var vp := size
		if vp.x < 10.0 or vp.y < 10.0:
			vp = Vector2(590.0, 1278.0)
		var lay := _active_layout()
		var n: Vector2 = lay.get(key, DEFAULT_LANDSCAPE[key] if _is_landscape() else DEFAULT_PORTRAIT[key])
		var side := _side_safe()
		return Vector2(
			clampf(n.x * vp.x, BTN_RADIUS + side, vp.x - BTN_RADIUS - side),
			clampf(n.y * vp.y, _top_ignore_y() + BTN_RADIUS, vp.y - _bottom_safe() - BTN_RADIUS),
		)

	func _snap_to_edit_grid(px: Vector2, vp: Vector2) -> Vector2:
		var side := _side_safe()
		var min_x := BTN_RADIUS + side
		var max_x := vp.x - BTN_RADIUS - side
		var min_y := _top_ignore_y() + BTN_RADIUS
		var max_y := vp.y - _bottom_safe() - BTN_RADIUS

		var mid_x := vp.x * 0.5
		var sx := mid_x + roundf((px.x - mid_x) / EDIT_GRID_STEP) * EDIT_GRID_STEP
		var sy := roundf(px.y / EDIT_GRID_STEP) * EDIT_GRID_STEP
		if sx < min_x:
			sx = mid_x + ceilf((min_x - mid_x) / EDIT_GRID_STEP) * EDIT_GRID_STEP
		elif sx > max_x:
			sx = mid_x + floorf((max_x - mid_x) / EDIT_GRID_STEP) * EDIT_GRID_STEP
		if sy < min_y:
			sy = ceilf(min_y / EDIT_GRID_STEP) * EDIT_GRID_STEP
		elif sy > max_y:
			sy = floorf(max_y / EDIT_GRID_STEP) * EDIT_GRID_STEP
		return Vector2(clampf(sx, min_x, max_x), clampf(sy, min_y, max_y))

	func set_button_center(key: String, px: Vector2) -> void:
		var vp := size
		if vp.x < 10.0 or vp.y < 10.0:
			vp = Vector2(590.0, 1278.0)
		var snapped := _snap_to_edit_grid(px, vp)
		var norm := Vector2(snapped.x / vp.x, snapped.y / vp.y)
		if _is_landscape():
			_layout_landscape[key] = norm
		else:
			_layout_portrait[key] = norm
		queue_redraw()

	func release_all() -> void:
		_finger_owner.clear()
		_finger_tap_side.clear()
		_left_finger = NO_FINGER
		left_active = false
		left_dir = Vector2.ZERO
		left_magnitude = 0.0
		left_axis = Vector2.ZERO
		_left_knob = Vector2.ZERO
		_right_finger = NO_FINGER
		right_active = false
		right_dir = Vector2.ZERO
		right_magnitude = 0.0
		right_axis_x = 0.0
		right_axis_y = 0.0
		_right_knob = Vector2.ZERO
		_edit_finger = NO_FINGER
		_edit_key = ""
		dash_held = false
		nitro_held = false
		_left_tap.reset()
		_right_tap.reset()
		queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
			release_all()

	func _hit_button(pos: Vector2, extra_pad: float = HIT_PAD) -> String:
		if not show_action_buttons:
			return ""
		var best := ""
		var best_dist := INF
		for k: String in ["nitro", "dash"]:
			var d := pos.distance_to(get_button_center(k))
			if d <= BTN_RADIUS + extra_pad and d < best_dist:
				best = k
				best_dist = d
		return best

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			var touch := event as InputEventScreenTouch
			if edit_mode:
				_handle_edit_touch(touch)
				return
			if touch.pressed:
				_handle_play_press(touch.index, touch.position)
			else:
				_handle_play_release(touch.index)
		elif event is InputEventScreenDrag:
			var drag := event as InputEventScreenDrag
			if edit_mode:
				_handle_edit_drag(drag)
				return
			_handle_play_drag(drag.index, drag.position)

	func _handle_edit_touch(touch: InputEventScreenTouch) -> void:
		if touch.pressed and _edit_finger == NO_FINGER:
			var hit := _hit_button(touch.position, 14.0)
			if hit != "":
				_edit_finger = touch.index
				_edit_key = hit
				_edit_grab_offset = get_button_center(hit) - touch.position
				queue_redraw()
		elif not touch.pressed and touch.index == _edit_finger:
			_edit_finger = NO_FINGER
			_edit_key = ""
			save_layout()
			queue_redraw()

	func _handle_edit_drag(drag: InputEventScreenDrag) -> void:
		if drag.index == _edit_finger and _edit_key != "":
			set_button_center(_edit_key, drag.position + _edit_grab_offset)

	func _handle_play_press(idx: int, pos: Vector2) -> void:
		# 1. Check the moveable action buttons first
		var hit := _hit_button(pos)
		if hit != "":
			_finger_owner[idx] = OWNER_NITRO if hit == "nitro" else OWNER_DASH
			if pos.x < size.x * 0.5:
				_left_tap.disarm()
			else:
				_right_tap.disarm()
			if hit == "nitro":
				_left_tap.disarm()
				nitro_triggered.emit()
			elif hit == "dash":
				_right_tap.disarm()
				dash_triggered.emit()
			_recompute_buttons()
			return

		# 2. Ignore top HUD strip
		if pos.y < _top_ignore_y():
			return

		# 3. No left/right split for pads:
		#    - 1st thumb anywhere -> Drift Pad (hybrid pull-down coast/brake while solo)
		#    - 2nd thumb anywhere -> Dedicated Coast & Brake Pedal (1st thumb becomes pure drift pad)
		#    Double-tap side still maps by screen half: left = nitro, right = reverse dash.
		var max_double_dist := _double_tap_max_dist()
		var tap_side := 0 if pos.x < size.x * 0.5 else 1
		if _right_finger == NO_FINGER:
			_finger_owner[idx] = OWNER_RIGHT_STICK
			_finger_tap_side[idx] = tap_side
			_grab_right(idx, pos)
			if tap_side == 0:
				if _left_tap.press(pos, max_double_dist):
					nitro_triggered.emit()
			else:
				if _right_tap.press(pos, max_double_dist):
					dash_triggered.emit()
		elif _left_finger == NO_FINGER:
			_finger_owner[idx] = OWNER_LEFT_STICK
			_finger_tap_side[idx] = tap_side
			_grab_left(idx, pos)
			if tap_side == 0:
				if _left_tap.press(pos, max_double_dist):
					nitro_triggered.emit()
			else:
				if _right_tap.press(pos, max_double_dist):
					dash_triggered.emit()

	func _handle_play_drag(idx: int, pos: Vector2) -> void:
		var tap_side: int = _finger_tap_side.get(idx, -1)
		if tap_side == 0 and _left_tap.state == DoubleTap.DOWN and pos.distance_to(_left_tap.at) > _tap_max_drag():
			_left_tap.drop_press()
		elif tap_side == 1 and _right_tap.state == DoubleTap.DOWN and pos.distance_to(_right_tap.at) > _tap_max_drag():
			_right_tap.drop_press()

		var owner: int = _finger_owner.get(idx, OWNER_NONE)
		match owner:
			OWNER_LEFT_STICK:
				_follow_left(pos)
			OWNER_RIGHT_STICK:
				_follow_right(pos)
			OWNER_NONE:
				if pos.y >= _top_ignore_y() and _hit_button(pos) == "":
					if _right_finger == NO_FINGER:
						_finger_owner[idx] = OWNER_RIGHT_STICK
						_grab_right(idx, pos)
					elif _left_finger == NO_FINGER:
						_finger_owner[idx] = OWNER_LEFT_STICK
						_grab_left(idx, pos)

	func _handle_play_release(idx: int) -> void:
		var owner: int = _finger_owner.get(idx, OWNER_NONE)
		_finger_owner.erase(idx)
		var tap_side: int = _finger_tap_side.get(idx, -1)
		_finger_tap_side.erase(idx)
		if tap_side == 0:
			_left_tap.lift()
		elif tap_side == 1:
			_right_tap.lift()
		match owner:
			OWNER_NITRO, OWNER_DASH:
				_recompute_buttons()
			OWNER_LEFT_STICK:
				if idx == _left_finger:
					_left_finger = NO_FINGER
					left_active = false
					left_dir = Vector2.ZERO
					left_magnitude = 0.0
					left_axis = Vector2.ZERO
					_left_knob = Vector2.ZERO
					queue_redraw()
			OWNER_RIGHT_STICK:
				if idx == _right_finger:
					_right_finger = NO_FINGER
					right_active = false
					right_dir = Vector2.ZERO
					right_magnitude = 0.0
					right_axis_x = 0.0
					right_axis_y = 0.0
					_right_knob = Vector2.ZERO
					queue_redraw()

	func _recompute_buttons() -> void:
		var dsh := false
		var ni := false
		for owner: int in _finger_owner.values():
			if owner == OWNER_DASH:
				dsh = true
			elif owner == OWNER_NITRO:
				ni = true
		dash_held = dsh
		nitro_held = ni
		queue_redraw()

	func _units_per_mm() -> float:
		var short_side := minf(size.x, size.y)
		var ppu := get_viewport().get_final_transform().get_scale().x
		var dpi := DisplayServer.screen_get_dpi(DisplayServer.window_get_current_screen())
		if ppu <= 0.0 or dpi <= 0:
			return maxf(1.0, short_side) / FALLBACK_SHORT_MM
		return float(dpi) / MM_PER_INCH / ppu

	func _tap_max_drag() -> float:
		var short_side := minf(size.x, size.y)
		if short_side < 10.0:
			short_side = 590.0
		return clampf(TAP_MAX_DRAG_MM * _units_per_mm(), short_side * 0.035, short_side * 0.085)

	func _double_tap_max_dist() -> float:
		var short_side := minf(size.x, size.y)
		if short_side < 10.0:
			short_side = 590.0
		return clampf(DOUBLE_TAP_MAX_DIST_MM * _units_per_mm(), short_side * 0.18, short_side * 0.42)

	func _calc_left_radius() -> float:
		var short_side := minf(size.x, size.y)
		if short_side < 10.0:
			short_side = 590.0
		var upm := _units_per_mm()
		var base_r := clampf(DRIVE_STICK_RADIUS_MM * upm, short_side * 0.1105, short_side * 0.187)
		return clampf(base_r * stick_scale, short_side * 0.08, short_side * 0.32)

	func _calc_left_knob_radius() -> float:
		return clampf(20.4 * lerpf(1.0, stick_scale, 0.45), 16.0, 28.0)

	func _grab_left(finger: int, at: Vector2) -> void:
		var upm := _units_per_mm()
		_left_radius = _calc_left_radius()
		_left_deadzone = minf(STICK_DEADZONE_MM * upm, _left_radius * 0.18)
		_left_finger = finger
		left_active = true
		_left_origin = at
		_left_knob = Vector2.ZERO
		left_dir = Vector2.ZERO
		left_magnitude = 0.0
		left_axis = Vector2.ZERO
		if right_active and drift_style == "thumb_1d":
			# Dedicated brake thumb is down: keep drift pad anchored in place and convert to pure 1D drift.
			_right_knob.y = 0.0
			right_axis_y = 0.0
		queue_redraw()

	func _follow_left(pos: Vector2) -> void:
		# Dedicated Left Coast & Brake Pedal:
		# - Touch & hold (neutral/up): 0.0 (lift-off / coast)
		# - Drag down: 0.0 -> -1.0 (analog brake)
		var dy := clampf(pos.y - _left_origin.y, 0.0, _left_radius)
		_left_knob = Vector2(0.0, dy)
		var inv_r := 1.0 / maxf(1.0, _left_radius)
		var pull := dy * inv_r
		left_magnitude = pull
		left_dir = Vector2(0.0, 1.0) if dy > 0.5 else Vector2.ZERO
		left_axis = Vector2(0.0, -pull)
		queue_redraw()

	func _calc_right_radius() -> float:
		var short_side := minf(size.x, size.y)
		if short_side < 10.0:
			short_side = 590.0
		var upm := _units_per_mm()
		if drift_style == "thumb_1d":
			var base_r := clampf(THUMB_DRIFT_HALF_WIDTH_MM * upm, short_side * 0.119, short_side * 0.204)
			return clampf(base_r * drift_scale, short_side * 0.075, short_side * 0.34)
		var base_2d := clampf(DRIFT_STICK_RADIUS_MM * upm, short_side * 0.102, short_side * 0.17)
		return clampf(base_2d * drift_scale, short_side * 0.075, short_side * 0.30)

	func _grab_right(finger: int, at: Vector2) -> void:
		var upm := _units_per_mm()
		_left_radius = _calc_left_radius()
		_right_radius = _calc_right_radius()
		var dz_frac := 0.14 if drift_style == "thumb_1d" else 0.18
		_right_deadzone = minf(STICK_DEADZONE_MM * upm, _right_radius * dz_frac)
		_right_finger = finger
		right_active = true
		_right_origin = at
		_right_knob = Vector2.ZERO
		right_dir = Vector2.ZERO
		right_magnitude = 0.0
		right_axis_x = 0.0
		right_axis_y = 0.0
		queue_redraw()

	func _follow_right(pos: Vector2) -> void:
		var brake_r := maxf(1.0, _left_radius)
		if drift_style == "thumb_1d":
			var dx := clampf(pos.x - _right_origin.x, -_right_radius, _right_radius)
			if left_active:
				# Second thumb owns brake/coast: keep drift pad anchored in place as a pure 1D drift rail.
				_right_knob = Vector2(dx, 0.0)
				right_axis_y = 0.0
			else:
				var raw_dy := pos.y - _right_origin.y
				var coast_px := brake_r * RIGHT_PAD_COAST_THRESHOLD
				var vis_dy := clampf(raw_dy, 0.0, brake_r) if raw_dy > coast_px else 0.0
				_right_knob = Vector2(dx, vis_dy)
				right_axis_y = clampf(-raw_dy / brake_r, -1.0, 1.0)
			var adx := absf(dx)
			if adx <= _right_deadzone:
				right_magnitude = 0.0
				right_axis_x = 0.0
				right_dir = Vector2.ZERO
			else:
				var mag := clampf((adx - _right_deadzone) / maxf(1.0, _right_radius - _right_deadzone), 0.0, 1.0)
				right_magnitude = mag
				right_axis_x = signf(dx) * mag
				right_dir = Vector2(signf(dx), 0.0)
			queue_redraw()
			return

		var delta := pos - _right_origin
		var dist := delta.length()
		if dist > _right_radius:
			delta = (delta / dist) * _right_radius
			dist = _right_radius
		_right_knob = delta
		right_magnitude = clampf((dist - _right_deadzone) / maxf(1.0, _right_radius - _right_deadzone), 0.0, 1.0)
		right_dir = delta / dist if dist > 0.5 else Vector2.ZERO
		right_axis_x = 0.0
		right_axis_y = clampf(-(pos.y - _right_origin.y) / brake_r, -1.0, 1.0)
		queue_redraw()

	func _draw() -> void:
		var font := ThemeDB.fallback_font

		# 1. Floating Left Drive Stick + Floating Right Drift Control (1D Thumb Slider or 2D Stick)
		if edit_mode:
			_draw_edit_grid()
			_draw_left_stick_preview(font)
			_draw_right_drift_preview(font)
		else:
			if _left_finger != NO_FINGER:
				_draw_left_stick()
			if _right_finger != NO_FINGER:
				if drift_style == "thumb_1d":
					_draw_right_thumb_slider()
				else:
					_draw_right_drift_stick()

		# 2. Optional Minimal Transparent Action Buttons (NITRO, BACK DASH)
		if show_action_buttons:
			_draw_nitro_button(get_button_center("nitro"), edit_mode and _edit_key == "nitro")
			_draw_dash_button(get_button_center("dash"), edit_mode and _edit_key == "dash")

	func _draw_left_stick() -> void:
		# Dedicated Left Coast & Brake Pedal rail
		var r := _left_radius
		var o := _left_origin
		var braking := _shown_brake > 0.02
		var brake_col := Color(0.92, 0.32, 0.24, 0.95)
		var coast_col := Palette.SCRAP
		var accent := brake_col if braking else coast_col

		var rail_w := 32.0
		var half_rw := rail_w * 0.5
		var top_y := o.y
		var bot_y := o.y + r
		var brake_y := o.y + r * LEFT_PEDAL_BRAKE_THRESHOLD

		# Pill rail backing (top = coast cap, downward = analog brake)
		draw_rect(Rect2(o.x - half_rw, top_y, rail_w, r), Color(0.168, 0.114, 0.102, 0.28), true)
		draw_circle(Vector2(o.x, top_y), half_rw, Color(0.168, 0.114, 0.102, 0.28))
		draw_circle(Vector2(o.x, bot_y), half_rw, Color(0.168, 0.114, 0.102, 0.28))

		# Crimson brake zone tint below the brake notch
		draw_rect(Rect2(o.x - half_rw, brake_y, rail_w, bot_y - brake_y), Color(0.92, 0.32, 0.24, 0.18 if braking else 0.09), true)
		draw_arc(Vector2(o.x, bot_y), half_rw, 0.0, PI, 16, Color(0.92, 0.32, 0.24, 0.55 if braking else 0.32), 2.5, true)

		# Rail outline
		var outline_col := Color(accent.r, accent.g, accent.b, 0.65 if braking else 0.45)
		draw_line(Vector2(o.x - half_rw, top_y), Vector2(o.x - half_rw, bot_y), outline_col, 2.4, true)
		draw_line(Vector2(o.x + half_rw, top_y), Vector2(o.x + half_rw, bot_y), outline_col, 2.4, true)
		draw_arc(Vector2(o.x, top_y), half_rw, PI, TAU, 16, outline_col, 2.4, true)

		# Brake notch tick
		draw_line(Vector2(o.x - half_rw - 5.0, brake_y), Vector2(o.x + half_rw + 5.0, brake_y), Color(0.92, 0.32, 0.24, 0.80 if braking else 0.50), 2.2, true)

		# Active crimson brake fill from notch to knob
		var knob := o + _left_knob
		if braking:
			var fill_h := maxf(0.0, knob.y - brake_y)
			draw_rect(Rect2(o.x - half_rw + 4.0, brake_y, rail_w - 8.0, fill_h), Color(brake_col.r, brake_col.g, brake_col.b, 0.82), true)

		# Subtle downward chevron at bottom of pedal rail
		var chev_col := Palette.PAPER if braking else Color(0.984, 0.945, 0.875, 0.34)
		draw_line(Vector2(o.x - 6.0, bot_y - 3.0), Vector2(o.x, bot_y + 4.0), chev_col, 2.2, true)
		draw_line(Vector2(o.x + 6.0, bot_y - 3.0), Vector2(o.x, bot_y + 4.0), chev_col, 2.2, true)

		# Pedal knob
		var knob_r := _calc_left_knob_radius()
		draw_circle(knob, knob_r, accent)
		draw_arc(knob, knob_r, 0.0, TAU, 32, Palette.INK, 2.5, true)

	func _draw_edit_grid() -> void:
		var side := _side_safe()
		var min_x := BTN_RADIUS + side
		var max_x := size.x - BTN_RADIUS - side
		var min_y := _top_ignore_y() + BTN_RADIUS
		var max_y := size.y - _bottom_safe() - BTN_RADIUS
		if max_x <= min_x or max_y <= min_y:
			return

		var mid_x := size.x * 0.5
		var k_min := int(ceilf((min_x - mid_x) / EDIT_GRID_STEP))
		var k_max := int(floorf((max_x - mid_x) / EDIT_GRID_STEP))
		var j_min := int(ceilf(min_y / EDIT_GRID_STEP))
		var j_max := int(floorf(max_y / EDIT_GRID_STEP))

		var dot_col := Color(0.984, 0.945, 0.875, 0.16)
		var major_col := Color(0.984, 0.945, 0.875, 0.28)
		for k in range(k_min, k_max + 1):
			var gx := mid_x + float(k) * EDIT_GRID_STEP
			for j in range(j_min, j_max + 1):
				var gy := float(j) * EDIT_GRID_STEP
				var is_major := (k == 0) or (k % 4 == 0 and j % 4 == 0)
				draw_circle(Vector2(gx, gy), 1.9 if is_major else 1.2, major_col if is_major else dot_col)

		if _edit_key != "":
			var c := get_button_center(_edit_key)
			var guide_col := Color(Palette.SCRAP.r, Palette.SCRAP.g, Palette.SCRAP.b, 0.36)
			draw_line(Vector2(c.x, min_y), Vector2(c.x, max_y), guide_col, 1.5, true)
			draw_line(Vector2(min_x, c.y), Vector2(max_x, c.y), guide_col, 1.5, true)

	func _draw_left_stick_preview(font: Font) -> void:
		var r := _calc_left_radius()
		var knob_r := _calc_left_knob_radius()
		var center := Vector2(size.x * (0.20 if _is_landscape() else 0.28), size.y * (0.56 if _is_landscape() else 0.52))
		var rail_w := 32.0
		var half_rw := rail_w * 0.5
		draw_rect(Rect2(center.x - half_rw, center.y, rail_w, r), Color(0.168, 0.114, 0.102, 0.26), true)
		draw_circle(center, half_rw, Color(0.168, 0.114, 0.102, 0.26))
		draw_circle(Vector2(center.x, center.y + r), half_rw, Color(0.168, 0.114, 0.102, 0.26))
		draw_rect(Rect2(center.x - half_rw, center.y + r * LEFT_PEDAL_BRAKE_THRESHOLD, rail_w, r * (1.0 - LEFT_PEDAL_BRAKE_THRESHOLD)), Color(0.92, 0.32, 0.24, 0.16), true)
		draw_line(Vector2(center.x - half_rw, center.y), Vector2(center.x - half_rw, center.y + r), Palette.SCRAP, 2.4, true)
		draw_line(Vector2(center.x + half_rw, center.y), Vector2(center.x + half_rw, center.y + r), Palette.SCRAP, 2.4, true)
		draw_arc(center, half_rw, PI, TAU, 16, Palette.SCRAP, 2.4, true)
		draw_arc(Vector2(center.x, center.y + r), half_rw, 0.0, PI, 16, Color(0.92, 0.32, 0.24, 0.65), 2.4, true)
		draw_circle(center, knob_r, Color(Palette.SCRAP.r, Palette.SCRAP.g, Palette.SCRAP.b, 0.80))
		draw_arc(center, knob_r, 0.0, TAU, 32, Palette.INK, 2.0, true)
		var lbl := "BRAKE PAD %d%%" % int(round(stick_scale * 100.0))
		var ts := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
		draw_string(font, Vector2(center.x - ts.x * 0.5, center.y - half_rw - 12.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.SCRAP)

	func _draw_right_drift_preview(font: Font) -> void:
		var r := _calc_right_radius()
		var brake_r := _calc_left_radius()
		var center := Vector2(size.x * (0.80 if _is_landscape() else 0.72), size.y * (0.62 if _is_landscape() else 0.58))
		var pct := int(round(drift_scale * 100.0))
		if drift_style == "thumb_1d":
			var track_h := 29.0
			var half_h := track_h * 0.5
			var max_half_w := maxf(24.0, minf(center.x - 16.0, size.x - 16.0 - center.x))
			var draw_r := minf(r, max_half_w)
			var left_pt := Vector2(center.x - draw_r, center.y)
			var right_pt := Vector2(center.x + draw_r, center.y)
			# Hybrid downward Coast -> Brake rail preview (obeys Brake Pad size)
			var v_rail_w := 16.0
			var v_half_w := v_rail_w * 0.5
			var v_top := center.y + half_h
			var v_bot := center.y + brake_r
			var coast_y := center.y + brake_r * RIGHT_PAD_COAST_THRESHOLD
			var brake_y := center.y + brake_r * RIGHT_PAD_BRAKE_THRESHOLD
			if v_bot > v_top + 4.0:
				draw_rect(Rect2(center.x - v_half_w, v_top, v_rail_w, v_bot - v_top), Color(0.168, 0.114, 0.102, 0.26), true)
				if v_bot > brake_y:
					draw_rect(Rect2(center.x - v_half_w, maxf(v_top, brake_y), v_rail_w, v_bot - maxf(v_top, brake_y)), Color(0.92, 0.32, 0.24, 0.14), true)
				draw_rect(Rect2(center.x - v_half_w, v_top, v_rail_w, v_bot - v_top), Color(0.984, 0.945, 0.875, 0.26), false, 1.5)
				if coast_y > v_top:
					draw_line(Vector2(center.x - v_half_w - 3.0, coast_y), Vector2(center.x + v_half_w + 3.0, coast_y), Color(Palette.SCRAP.r, Palette.SCRAP.g, Palette.SCRAP.b, 0.50), 1.8, true)
				draw_line(Vector2(center.x - v_half_w - 4.0, brake_y), Vector2(center.x + v_half_w + 4.0, brake_y), Color(0.92, 0.32, 0.24, 0.55), 2.0, true)
			draw_rect(Rect2(left_pt.x, center.y - half_h, draw_r * 2.0, track_h), Color(0.28, 0.10, 0.09, 0.30))
			draw_circle(left_pt, half_h, Color(0.28, 0.10, 0.09, 0.30))
			draw_circle(right_pt, half_h, Color(0.28, 0.10, 0.09, 0.30))
			draw_line(Vector2(left_pt.x, center.y - half_h), Vector2(right_pt.x, center.y - half_h), Palette.CAR_STRIPE, 2.8, true)
			draw_line(Vector2(left_pt.x, center.y + half_h), Vector2(right_pt.x, center.y + half_h), Palette.CAR_STRIPE, 2.8, true)
			draw_arc(left_pt, half_h, PI * 0.5, PI * 1.5, 16, Palette.CAR_STRIPE, 2.8, true)
			draw_arc(right_pt, half_h, -PI * 0.5, PI * 0.5, 16, Palette.CAR_STRIPE, 2.8, true)
			draw_line(Vector2(center.x, center.y - half_h + 5.0), Vector2(center.x, center.y + half_h - 5.0), Color(0.984, 0.945, 0.875, 0.45), 2.0, true)
			draw_circle(center, 19.0, Color(Palette.CAR_STRIPE.r, Palette.CAR_STRIPE.g, Palette.CAR_STRIPE.b, 0.82))
			draw_arc(center, 19.0, 0.0, TAU, 32, Palette.INK, 2.2, true)
			var lbl := "HYBRID DRIFT %d%%" % pct
			var ts := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
			draw_string(font, Vector2(center.x - ts.x * 0.5, center.y - half_h - 14.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.CAR_STRIPE)
		else:
			draw_circle(center, r, Color(0.28, 0.10, 0.09, 0.26))
			draw_arc(center, r, 0.0, TAU, 48, Palette.CAR_STRIPE, 3.0, true)
			draw_circle(center, 20.4, Color(Palette.CAR_STRIPE.r, Palette.CAR_STRIPE.g, Palette.CAR_STRIPE.b, 0.78))
			draw_arc(center, 20.4, 0.0, TAU, 32, Palette.INK, 2.2, true)
			var lbl := "DRIFT STICK %d%%" % pct
			var ts := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
			draw_string(font, Vector2(center.x - ts.x * 0.5, center.y - r - 10.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.CAR_STRIPE)

	func _draw_right_thumb_slider() -> void:
		var hybrid_active := not left_active
		var abs_x := absf(right_axis_x)
		var pull_down := maxf(0.0, -right_axis_y) if hybrid_active else 0.0
		var active_tail := abs_x > DRIFT_PAD_GRIP_ZONE
		var active_steer := abs_x > 0.05 and not active_tail
		var pad_braking := hybrid_active and pull_down > RIGHT_PAD_BRAKE_THRESHOLD
		var pad_coasting := hybrid_active and pull_down > RIGHT_PAD_COAST_THRESHOLD and not pad_braking
		var brake_col := Color(0.92, 0.32, 0.24, 0.95)
		var accent := brake_col if pad_braking else (Palette.CAR_STRIPE if active_tail else (Palette.SCRAP if (active_steer or pad_coasting) else Color(0.984, 0.945, 0.875, 0.76)))
		var half_w := _right_radius
		var brake_len := _left_radius
		var track_h := 29.0
		var half_h := track_h * 0.5
		var left_pt := Vector2(_right_origin.x - half_w, _right_origin.y)
		var right_pt := Vector2(_right_origin.x + half_w, _right_origin.y)

		# Subtle downward Coast -> Brake rail below center (obeys Brake Pad size; hidden when 2nd thumb is braking)
		if hybrid_active:
			var v_rail_w := 16.0
			var v_half_w := v_rail_w * 0.5
			var v_top := _right_origin.y + half_h
			var v_bot := _right_origin.y + brake_len
			var coast_y := _right_origin.y + brake_len * RIGHT_PAD_COAST_THRESHOLD
			var brake_y := _right_origin.y + brake_len * RIGHT_PAD_BRAKE_THRESHOLD
			if v_bot > v_top + 4.0:
				draw_rect(Rect2(_right_origin.x - v_half_w, v_top, v_rail_w, v_bot - v_top), Color(0.168, 0.114, 0.102, 0.26), true)
				if v_bot > brake_y:
					draw_rect(Rect2(_right_origin.x - v_half_w, maxf(v_top, brake_y), v_rail_w, v_bot - maxf(v_top, brake_y)), Color(0.92, 0.32, 0.24, 0.22 if pad_braking else 0.10), true)
				draw_rect(Rect2(_right_origin.x - v_half_w, v_top, v_rail_w, v_bot - v_top), Color(0.984, 0.945, 0.875, 0.24), false, 1.5)
				if coast_y > v_top:
					draw_line(Vector2(_right_origin.x - v_half_w - 3.0, coast_y), Vector2(_right_origin.x + v_half_w + 3.0, coast_y), Color(Palette.SCRAP.r, Palette.SCRAP.g, Palette.SCRAP.b, 0.68 if pad_coasting else 0.45), 1.8, true)
				draw_line(Vector2(_right_origin.x - v_half_w - 4.0, brake_y), Vector2(_right_origin.x + v_half_w + 4.0, brake_y), Color(0.92, 0.32, 0.24, 0.78 if pad_braking else 0.45), 2.0, true)
				if pull_down > RIGHT_PAD_COAST_THRESHOLD:
					var fill_bot := clampf(_right_origin.y + _right_knob.y, coast_y, v_bot)
					var v_col := brake_col if pad_braking else Palette.SCRAP
					draw_rect(Rect2(_right_origin.x - v_half_w + 3.0, maxf(v_top, coast_y), v_rail_w - 6.0, maxf(0.0, fill_bot - maxf(v_top, coast_y))), Color(v_col.r, v_col.g, v_col.b, 0.80), true)

		# Pill rail backing + end caps
		draw_rect(Rect2(left_pt.x, _right_origin.y - half_h, half_w * 2.0, track_h), Color(0.28, 0.10, 0.09, 0.30))
		draw_circle(left_pt, half_h, Color(0.28, 0.10, 0.09, 0.30))
		draw_circle(right_pt, half_h, Color(0.28, 0.10, 0.09, 0.30))

		# Rail outline
		var rail_col := Color(Palette.CAR_STRIPE.r, Palette.CAR_STRIPE.g, Palette.CAR_STRIPE.b, 0.68 if active_tail else 0.36)
		if active_steer:
			rail_col = Color(Palette.SCRAP.r, Palette.SCRAP.g, Palette.SCRAP.b, 0.62)
		var rail_w := 3.0 if (active_tail or active_steer) else 2.2
		draw_line(Vector2(left_pt.x, _right_origin.y - half_h), Vector2(right_pt.x, _right_origin.y - half_h), rail_col, rail_w, true)
		draw_line(Vector2(left_pt.x, _right_origin.y + half_h), Vector2(right_pt.x, _right_origin.y + half_h), rail_col, rail_w, true)
		draw_arc(left_pt, half_h, PI * 0.5, PI * 1.5, 16, rail_col, rail_w, true)
		draw_arc(right_pt, half_h, -PI * 0.5, PI * 0.5, 16, rail_col, rail_w, true)

		# Center tick mark
		draw_line(
			Vector2(_right_origin.x, _right_origin.y - half_h + 5.0),
			Vector2(_right_origin.x, _right_origin.y + half_h - 5.0),
			Color(0.984, 0.945, 0.875, 0.42),
			2.0,
			true,
		)

		# Dual-zone grip-steer / drift divider ticks
		var split_dx := half_w * DRIFT_PAD_GRIP_ZONE
		var split_col := Color(Palette.SCRAP.r, Palette.SCRAP.g, Palette.SCRAP.b, 0.55)
		draw_line(Vector2(_right_origin.x - split_dx, _right_origin.y - half_h + 3.0), Vector2(_right_origin.x - split_dx, _right_origin.y + half_h - 3.0), split_col, 1.8, true)
		draw_line(Vector2(_right_origin.x + split_dx, _right_origin.y - half_h + 3.0), Vector2(_right_origin.x + split_dx, _right_origin.y + half_h - 3.0), split_col, 1.8, true)

		# Left / right directional chevrons inside rail ends
		var l_col := Palette.PAPER if right_axis_x < -0.05 else Color(0.984, 0.945, 0.875, 0.32)
		var r_col := Palette.PAPER if right_axis_x > 0.05 else Color(0.984, 0.945, 0.875, 0.32)
		var lx := left_pt.x + 2.0
		draw_line(Vector2(lx + 6.0, _right_origin.y - 6.0), Vector2(lx - 2.0, _right_origin.y), l_col, 2.2, true)
		draw_line(Vector2(lx + 6.0, _right_origin.y + 6.0), Vector2(lx - 2.0, _right_origin.y), l_col, 2.2, true)
		var rx_end := right_pt.x - 2.0
		draw_line(Vector2(rx_end - 6.0, _right_origin.y - 6.0), Vector2(rx_end + 2.0, _right_origin.y), r_col, 2.2, true)
		draw_line(Vector2(rx_end - 6.0, _right_origin.y + 6.0), Vector2(rx_end + 2.0, _right_origin.y), r_col, 2.2, true)

		# Active horizontal fill from center to knob.x
		var knob := _right_origin + _right_knob
		if active_tail or active_steer:
			var fill_x := minf(_right_origin.x, knob.x)
			var fill_w := absf(knob.x - _right_origin.x)
			var fill_col := Color(Palette.CAR_STRIPE.r, Palette.CAR_STRIPE.g, Palette.CAR_STRIPE.b, 0.78) if active_tail else Color(Palette.SCRAP.r, Palette.SCRAP.g, Palette.SCRAP.b, 0.72)
			draw_rect(Rect2(fill_x, _right_origin.y - 7.0, fill_w, 14.0), fill_col)

		# Sliding thumb knob
		draw_circle(knob, 19.0, accent)
		draw_arc(knob, 19.0, 0.0, TAU, 32, Palette.INK, 2.3, true)
		draw_line(Vector2(knob.x - 4.2, knob.y - 5.0), Vector2(knob.x - 4.2, knob.y + 5.0), Palette.INK, 1.8, true)
		draw_line(Vector2(knob.x + 4.2, knob.y - 5.0), Vector2(knob.x + 4.2, knob.y + 5.0), Palette.INK, 1.8, true)

	func _draw_right_drift_stick() -> void:
		var hybrid_active := not left_active
		var pull_down := maxf(0.0, -right_axis_y) if hybrid_active else 0.0
		var active_tail := right_magnitude > DRIFT_PAD_GRIP_ZONE
		var active_steer := right_magnitude > 0.05 and not active_tail
		var pad_braking := hybrid_active and pull_down > RIGHT_PAD_BRAKE_THRESHOLD
		var brake_col := Color(0.92, 0.32, 0.24, 0.95)
		var accent := brake_col if pad_braking else (Palette.CAR_STRIPE if active_tail else (Palette.SCRAP if active_steer else Color(0.984, 0.945, 0.875, 0.72)))
		draw_circle(_right_origin, _right_radius, Color(0.28, 0.10, 0.09, 0.26))
		draw_arc(_right_origin, _right_radius * DRIFT_PAD_GRIP_ZONE, 0.0, TAU, 36, Color(Palette.SCRAP.r, Palette.SCRAP.g, Palette.SCRAP.b, 0.45), 1.8, true)
		if hybrid_active:
			draw_arc(_right_origin, _right_radius, deg_to_rad(32.0), deg_to_rad(148.0), 24, Color(0.92, 0.32, 0.24, 0.65 if pad_braking else 0.30), 3.0, true)
		draw_arc(_right_origin, _right_radius, 0.0, TAU, 48, Color(Palette.CAR_STRIPE.r, Palette.CAR_STRIPE.g, Palette.CAR_STRIPE.b, 0.65 if active_tail else 0.34), 3.5 if active_tail else 2.5, true)
		draw_circle(_right_origin, 5.0, Color(Palette.CAR_STRIPE.r, Palette.CAR_STRIPE.g, Palette.CAR_STRIPE.b, 0.55))
		var knob := _right_origin + _right_knob
		if active_tail or active_steer:
			draw_line(_right_origin, knob, accent, 5.5, true)
			# Directional tail chevron at knob edge
			var perp := Vector2(-right_dir.y, right_dir.x)
			var tip := knob + right_dir * 10.5
			draw_line(knob + perp * 7.0, tip, Palette.PAPER, 2.3, true)
			draw_line(knob - perp * 7.0, tip, Palette.PAPER, 2.3, true)
		draw_circle(knob, 20.4, accent)
		draw_arc(knob, 20.4, 0.0, TAU, 32, Palette.INK, 2.3, true)

	func _draw_nitro_button(center: Vector2, selected_edit: bool) -> void:
		var slots := maxi(1, _nitro_max_tanks)
		var filled := clampi(_nitro_tanks, 0, slots)
		var has_charge := filled > 0 or _nitro_burning
		var blue_col := BTN_BLUE_BURN if _nitro_burning else BTN_BLUE
		var icon_col := blue_col if has_charge else BTN_GREY

		# Transparent interior; whisper-light feedback tint only while pressed or burning
		if nitro_held or _nitro_burning:
			var tint_a := 0.16 if _nitro_burning else 0.12
			draw_circle(center, BTN_RADIUS, Color(icon_col.r, icon_col.g, icon_col.b, tint_a))

		# Circular outline: always dynamically segmented by max_tanks, with partial fill progress on the next segment
		var seg_step := TAU / float(slots)
		var gap := 0.14 if slots == 1 else clampf(0.22 - float(slots) * 0.012, 0.08, 0.18)
		var arc_span := maxf(0.08, seg_step - gap)
		var pts_per_seg := maxi(10, int(round(56.0 / float(slots))))
		for i in slots:
			var a0 := -PI * 0.5 + float(i) * seg_step + gap * 0.5
			var a1 := a0 + arc_span
			if i < filled:
				draw_arc(center, BTN_RADIUS, a0, a1, pts_per_seg, blue_col, 4.2 if (nitro_held or _nitro_burning) else 4.0, true)
			else:
				draw_arc(center, BTN_RADIUS, a0, a1, pts_per_seg, BTN_GREY, 3.2, true)
				if i == filled and not _nitro_burning and _nitro_fill_frac > 0.01:
					var fill_a1 := a0 + arc_span * _nitro_fill_frac
					var fill_pts := maxi(4, int(ceil(float(pts_per_seg) * _nitro_fill_frac)))
					draw_arc(center, BTN_RADIUS, a0, fill_a1, fill_pts, blue_col, 4.0, true)

		# Minimal geometric lightning bolt vector icon
		var bolt := PackedVector2Array([
			center + Vector2(3.5, -18.5),
			center + Vector2(-11.5, 2.0),
			center + Vector2(-1.5, 2.0),
			center + Vector2(-4.5, 18.5),
			center + Vector2(11.5, -2.5),
			center + Vector2(1.5, -2.5),
		])
		draw_colored_polygon(bolt, icon_col)

		if edit_mode:
			draw_arc(center, BTN_RADIUS + 6.0, 0.0, TAU, 36, Palette.SCRAP if selected_edit else Color(0.984, 0.945, 0.875, 0.58), 2.0, true)

	func _draw_dash_button(center: Vector2, selected_edit: bool) -> void:
		var ready := not _dash_cooling and not _dash_active
		var icon_col := BTN_BROWN if ready else BTN_GREY

		# Transparent interior; whisper-light tint only while actively held
		if dash_held:
			draw_circle(center, BTN_RADIUS, Color(icon_col.r, icon_col.g, icon_col.b, 0.12))

		# Circular outline: fully brown when ready; grey base + brown recharging arc while on cooldown
		if ready:
			draw_arc(center, BTN_RADIUS, 0.0, TAU, 56, BTN_BROWN, 4.4 if dash_held else 3.8, true)
		else:
			draw_arc(center, BTN_RADIUS, 0.0, TAU, 56, BTN_GREY, 3.4, true)
			if _dash_cooling and _dash_cd_frac > 0.005:
				draw_arc(center, BTN_RADIUS, -PI * 0.5, -PI * 0.5 + TAU * _dash_cd_frac, 48, BTN_BROWN, 4.0, true)

		# Minimal geometric Back Dash icon: double downward chevrons + top launch bar
		var stroke := 3.8
		draw_line(center + Vector2(-10.0, -13.5), center + Vector2(10.0, -13.5), icon_col, 3.0, true)
		var c1 := PackedVector2Array([
			center + Vector2(-13.0, -5.0),
			center + Vector2(0.0, 5.5),
			center + Vector2(13.0, -5.0),
		])
		var c2 := PackedVector2Array([
			center + Vector2(-13.0, 6.5),
			center + Vector2(0.0, 17.0),
			center + Vector2(13.0, 6.5),
		])
		draw_polyline(c1, icon_col, stroke, true)
		draw_polyline(c2, icon_col, stroke, true)

		if edit_mode:
			draw_arc(center, BTN_RADIUS + 6.0, 0.0, TAU, 36, Palette.SCRAP if selected_edit else Color(0.984, 0.945, 0.875, 0.58), 2.0, true)


class CarHugArcsLayer:
	extends Control
	# Sleek modern automotive visor HUD projected closely around the car:
	# - Compact, lightweight translucent left/right visor arcs (Reverse Dash / Nitro)
	# - Top-right superscript speedometer (e.g. 30^KM/H) moving as one with the arcs
	# - Sway: zero during normal driving, subtle during drifts, stronger during screen shake

	const TRACK_COL := Color(0.984, 0.945, 0.875, 0.22)
	const TICK_COL := Color(0.984, 0.945, 0.875, 0.34)
	const HALO_COL := Color(0.14, 0.09, 0.08, 0.26)
	const DASH_READY_COL := Color("#e84a36")
	const DASH_CHARGE_COL := Color("#c73828")
	const NITRO_CHARGE_COL := Color("#38c4ff")

	const DRIFT_SWAY_MAX := 7.0
	const SHAKE_SWAY_MAX := 16.0
	const SWAY_SPRING_K := 58.0
	const SWAY_SPRING_D := 11.5
	const HP_BAR_W := 44.0
	const HP_BAR_H := 5.0
	const HP_BAR_LIFT := 26.0
	const HP_BG_COL := Color(0.168, 0.114, 0.102, 0.82)
	const HP_BORDER_COL := Color(Palette.INK.r, Palette.INK.g, Palette.INK.b, 0.94)

	var _car_screen := Vector2.ZERO
	var _sway := Vector2.ZERO
	var _sway_vel := Vector2.ZERO
	var _shake_offset := Vector2.ZERO
	var _shake_clock := 0.0
	var _on_screen := false

	var _hp := 100.0
	var _max_hp := 100.0
	var _hp_flash := 0.0

	var _kmh := 0
	var _rush_tinted := false

	var _nitro_tanks := 2
	var _nitro_max_tanks := 2
	var _nitro_fill := 0.0
	var _nitro_burning := false
	var _nitro_pop := 0.0

	var _dash_cd_frac := 1.0
	var _dash_cooling := false
	var _dash_active := false
	var _dash_pop := 0.0
	var _anim_clock := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func reset_anchor(car_world: Vector3, camera: Camera3D) -> void:
		_sway = Vector2.ZERO
		_sway_vel = Vector2.ZERO
		_shake_offset = Vector2.ZERO
		_project(car_world, camera)
		queue_redraw()

	func clear_anchor() -> void:
		_on_screen = false
		_sway = Vector2.ZERO
		_sway_vel = Vector2.ZERO
		_shake_offset = Vector2.ZERO
		queue_redraw()

	func update_follow(dt: float, car_world: Vector3, camera: Camera3D, drifting: bool = false, lateral_slip: float = 0.0, shake: float = 0.0) -> void:
		if camera == null:
			_on_screen = false
			return
		var step_dt := clampf(dt, 0.001, 0.05)
		_project(car_world, camera)
		if not _on_screen:
			return

		var target_sway := Vector2.ZERO
		if drifting:
			# Subtle horizontal drift sway only while actively drifting
			var drift_x := clampf(-lateral_slip * 0.55, -DRIFT_SWAY_MAX, DRIFT_SWAY_MAX)
			target_sway = Vector2(drift_x, absf(drift_x) * 0.18)

		# Smooth spring for drift sway (settles cleanly to zero when not drifting)
		var accel := (target_sway - _sway) * SWAY_SPRING_K - _sway_vel * SWAY_SPRING_D
		_sway_vel += accel * step_dt
		_sway += _sway_vel * step_dt
		if not drifting and _sway.length_squared() < 0.02 and _sway_vel.length_squared() < 0.5:
			_sway = Vector2.ZERO
			_sway_vel = Vector2.ZERO

		if shake > 0.01:
			# More noticeable, snappy visor rattle/sway during screen shake (nitro, damage, blasts)
			_shake_clock += step_dt * 34.0
			var mag := minf(SHAKE_SWAY_MAX, (shake * 6.5) + (shake * shake * 12.0))
			var target_shake := Vector2(
				sin(_shake_clock * 1.13 + 0.4) * mag,
				cos(_shake_clock * 1.47 + 1.2) * mag * 0.78,
			)
			_shake_offset = _shake_offset.lerp(target_shake, 1.0 - exp(-28.0 * step_dt))
		else:
			_shake_offset = _shake_offset.lerp(Vector2.ZERO, 1.0 - exp(-18.0 * step_dt))
			if _shake_offset.length_squared() < 0.02:
				_shake_offset = Vector2.ZERO

		queue_redraw()

	func _project(world_pos: Vector3, camera: Camera3D) -> void:
		if camera == null or camera.is_position_behind(world_pos):
			_on_screen = false
			return
		_car_screen = camera.unproject_position(world_pos)
		_on_screen = true

	func set_speed(kmh: int) -> void:
		if kmh != _kmh:
			_kmh = kmh
			if _on_screen:
				queue_redraw()

	func set_rush_tinted(tinted: bool) -> void:
		if tinted != _rush_tinted:
			_rush_tinted = tinted
			if _on_screen:
				queue_redraw()

	func set_nitro(tanks: int, max_tanks: int, fill: float, burning: bool) -> void:
		var clamped_max := maxi(1, max_tanks)
		var clamped_fill := clampf(fill, 0.0, 1.0)
		var changed := (
			tanks != _nitro_tanks
			or clamped_max != _nitro_max_tanks
			or burning != _nitro_burning
			or absf(clamped_fill - _nitro_fill) > 0.01
		)
		if tanks > _nitro_tanks or (burning and not _nitro_burning):
			_nitro_pop = 1.0
		_nitro_tanks = tanks
		_nitro_max_tanks = clamped_max
		_nitro_fill = clamped_fill
		_nitro_burning = burning
		if changed and _on_screen:
			queue_redraw()

	func set_dash(dash_show: int, cooldown: float, max_cooldown: float) -> void:
		var cooling := dash_show == DASH_SHOW_COOLING
		var dashing := dash_show == DASH_SHOW_ACTIVE
		var frac := 1.0 - clampf(cooldown / maxf(0.01, max_cooldown), 0.0, 1.0) if cooling else 1.0
		var changed := (
			cooling != _dash_cooling
			or dashing != _dash_active
			or absf(frac - _dash_cd_frac) > 0.005
		)
		if (_dash_cooling and not cooling and not dashing) or (dashing and not _dash_active):
			_dash_pop = 1.0
		_dash_cooling = cooling
		_dash_active = dashing
		_dash_cd_frac = frac
		if changed and _on_screen:
			queue_redraw()

	func set_hp(hp: float, max_hp: float) -> void:
		var clamped_max := maxf(1.0, max_hp)
		var clamped_hp := clampf(hp, 0.0, clamped_max)
		if absf(clamped_hp - _hp) > 0.05 or absf(clamped_max - _max_hp) > 0.05:
			_hp = clamped_hp
			_max_hp = clamped_max
			if _on_screen:
				queue_redraw()

	func flash_damage() -> void:
		_hp_flash = 1.0
		if _on_screen:
			queue_redraw()

	func _process(delta: float) -> void:
		var dirty := false
		if _hp_flash > 0.0:
			_hp_flash = maxf(0.0, _hp_flash - delta * 3.2)
			dirty = true
		if _nitro_pop > 0.0:
			_nitro_pop = maxf(0.0, _nitro_pop - delta * 2.6)
			dirty = true
		if _dash_pop > 0.0:
			_dash_pop = maxf(0.0, _dash_pop - delta * 2.6)
			dirty = true
		if _nitro_burning or _dash_active:
			_anim_clock += delta
			dirty = true
		if dirty and _on_screen:
			queue_redraw()

	func _draw_visor_tick(c: Vector2, r: float, angle: float, length: float, alpha: float) -> void:
		var dir := Vector2(cos(angle), sin(angle))
		var p0 := c + dir * (r - length * 0.5)
		var p1 := c + dir * (r + length * 0.5)
		draw_line(p0, p1, Color(TICK_COL.r, TICK_COL.g, TICK_COL.b, TICK_COL.a * alpha), 1.3, true)

	func _draw_chevron_glyph(center: Vector2, alpha: float, col: Color) -> void:
		var shadow := Color(HALO_COL.r, HALO_COL.g, HALO_COL.b, HALO_COL.a * alpha)
		var fg := Color(col.r, col.g, col.b, alpha)
		for dy: float in [-2.0, 2.0]:
			var pts := PackedVector2Array([
				center + Vector2(-3.6, dy - 1.4),
				center + Vector2(0.0, dy + 1.8),
				center + Vector2(3.6, dy - 1.4),
			])
			draw_polyline(pts, shadow, 2.6, true)
			draw_polyline(pts, fg, 1.4, true)

	func _draw_bolt_glyph(center: Vector2, alpha: float, col: Color) -> void:
		var bolt := PackedVector2Array([
			center + Vector2(1.2, -5.2),
			center + Vector2(-3.4, 0.4),
			center + Vector2(-0.3, 0.4),
			center + Vector2(-1.4, 5.2),
			center + Vector2(3.4, -0.6),
			center + Vector2(0.3, -0.6),
		])
		draw_colored_polygon(bolt, Color(col.r, col.g, col.b, alpha))

	func _draw() -> void:
		if not _on_screen:
			return
		var short_side := minf(size.x, size.y)
		if short_side < 10.0:
			short_side = 590.0

		# Compact, sleek visor arcs closely framing the car
		var radius := clampf(short_side * 0.115, 58.0, 74.0)
		var c := _car_screen + _sway + _shake_offset

		var arc_span := 1.02 # ~58 deg clean visor bracket
		var halo_w := 4.8
		var track_w := 2.0
		var fill_w := 3.0

		# === LEFT VISOR ARC: SEGMENTED NITRO ===
		var left_bot := PI - arc_span * 0.5
		var left_top := PI + arc_span * 0.5
		var slots := maxi(1, _nitro_max_tanks)
		var filled := clampi(_nitro_tanks, 0, slots)
		var nitro_full_idle := filled >= slots and not _nitro_burning
		var left_alpha := (0.50 + _nitro_pop * 0.46) if nitro_full_idle else 0.92

		var gap := 0.075 if slots <= 4 else 0.055
		var seg_span := maxf(0.06, (arc_span - gap * float(slots - 1)) / float(slots))
		var burn_pulse := 0.78 + 0.22 * sin(_anim_clock * 22.0)

		_draw_visor_tick(c, radius, left_bot, 5.5, left_alpha)
		_draw_visor_tick(c, radius, left_top, 5.5, left_alpha)

		for i in slots:
			var seg_bot := left_bot + float(i) * (seg_span + gap)
			var seg_top := seg_bot + seg_span
			var seg_pts := maxi(5, int(ceil(24.0 / float(slots))))

			draw_arc(c, radius, seg_bot, seg_top, seg_pts, Color(HALO_COL.r, HALO_COL.g, HALO_COL.b, HALO_COL.a * left_alpha), halo_w, true)
			draw_arc(c, radius, seg_bot, seg_top, seg_pts, Color(TRACK_COL.r, TRACK_COL.g, TRACK_COL.b, TRACK_COL.a * left_alpha), track_w, true)

			if i < filled:
				var n_col := Palette.NITRO_CORE if _nitro_burning else Palette.NITRO_CYAN
				var w_arc := fill_w + 0.8 if _nitro_burning else fill_w
				if _nitro_burning:
					draw_arc(c, radius, seg_bot, seg_top, seg_pts, Color(Palette.NITRO_CYAN.r, Palette.NITRO_CYAN.g, Palette.NITRO_CYAN.b, 0.30 * burn_pulse), fill_w + 3.8, true)
				draw_arc(c, radius, seg_bot, seg_top, seg_pts, Color(n_col.r, n_col.g, n_col.b, left_alpha), w_arc, true)
			elif i == filled and _nitro_burning:
				draw_arc(c, radius, seg_bot, seg_top, seg_pts, Color(Palette.NITRO_CYAN.r, Palette.NITRO_CYAN.g, Palette.NITRO_CYAN.b, 0.30 * burn_pulse), fill_w + 3.8, true)
				draw_arc(c, radius, seg_bot, seg_top, seg_pts, Color(Palette.NITRO_CORE.r, Palette.NITRO_CORE.g, Palette.NITRO_CORE.b, burn_pulse), fill_w + 0.8, true)
			elif i == filled and not _nitro_burning and _nitro_fill > 0.01:
				var fill_top := seg_bot + seg_span * _nitro_fill
				var p_pts := maxi(3, int(ceil(float(seg_pts) * _nitro_fill)))
				draw_arc(c, radius, seg_bot, fill_top, p_pts, Color(NITRO_CHARGE_COL.r, NITRO_CHARGE_COL.g, NITRO_CHARGE_COL.b, left_alpha), fill_w, true)

			if _nitro_pop > 0.02 and i <= filled:
				draw_arc(c, radius, seg_bot, seg_top, seg_pts, Color(Palette.NITRO_CORE.r, Palette.NITRO_CORE.g, Palette.NITRO_CORE.b, _nitro_pop * 0.65), fill_w + 2.0, true)

		var l_glyph_a := left_bot - 0.16
		var has_nitro := filled > 0 or _nitro_burning
		_draw_bolt_glyph(c + Vector2(cos(l_glyph_a), sin(l_glyph_a)) * radius, left_alpha, Palette.NITRO_CYAN if has_nitro else Palette.PAPER)

		# === RIGHT VISOR ARC: REVERSE DASH ===
		var right_bot := arc_span * 0.5
		var right_top := -arc_span * 0.5
		var dash_ready := not _dash_cooling and not _dash_active
		var right_alpha := (0.46 + _dash_pop * 0.50) if dash_ready else 0.90

		draw_arc(c, radius, right_top, right_bot, 24, Color(HALO_COL.r, HALO_COL.g, HALO_COL.b, HALO_COL.a * right_alpha), halo_w, true)
		draw_arc(c, radius, right_top, right_bot, 24, Color(TRACK_COL.r, TRACK_COL.g, TRACK_COL.b, TRACK_COL.a * right_alpha), track_w, true)
		_draw_visor_tick(c, radius, right_bot, 5.5, right_alpha)
		_draw_visor_tick(c, radius, right_top, 5.5, right_alpha)

		if _dash_active:
			var pulse := 0.72 + 0.28 * sin(_anim_clock * 24.0)
			draw_arc(c, radius, right_top, right_bot, 24, Color(Palette.PAPER.r, Palette.PAPER.g, Palette.PAPER.b, pulse * 0.92), fill_w + 0.8, true)
		elif _dash_cd_frac > 0.01:
			var fill_top := right_bot - arc_span * _dash_cd_frac
			var d_col := DASH_READY_COL if dash_ready else DASH_CHARGE_COL
			var pts_d := maxi(4, int(ceil(24.0 * _dash_cd_frac)))
			draw_arc(c, radius, fill_top, right_bot, pts_d, Color(d_col.r, d_col.g, d_col.b, right_alpha), fill_w, true)
			if _dash_pop > 0.02:
				draw_arc(c, radius, right_top, right_bot, 24, Color(Palette.PAPER.r, Palette.PAPER.g, Palette.PAPER.b, _dash_pop * 0.72), fill_w + 2.0, true)

		var r_glyph_a := right_bot + 0.16
		_draw_chevron_glyph(c + Vector2(cos(r_glyph_a), sin(r_glyph_a)) * radius, right_alpha, DASH_READY_COL if dash_ready else Palette.PAPER)

		# === TOP-RIGHT PROJECTED SPEEDOMETER: 30^KM/H (moves as one with visor arcs) ===
		var font := ThemeDB.fallback_font
		var spd_txt := str(_kmh)
		var font_sz := 19
		var unit_sz := 8
		var spd_pos := c + Vector2(radius * 0.72, -radius * 0.64)
		var spd_alpha := 0.88 if (_nitro_burning or _rush_tinted) else 0.76
		var base_col := Palette.NITRO_CYAN if _nitro_burning else (RUSH_SPEED_COLOR if _rush_tinted else Palette.PAPER)
		var spd_col := Color(base_col.r, base_col.g, base_col.b, spd_alpha)
		var unit_col := Color(base_col.r, base_col.g, base_col.b, spd_alpha * 0.78)
		var spd_shadow := Color(0.14, 0.09, 0.08, 0.42)

		draw_string(font, spd_pos + Vector2(0.0, 1.3), spd_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, spd_shadow)
		draw_string(font, spd_pos, spd_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, spd_col)

		var num_w := font.get_string_size(spd_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz).x
		var unit_pos := spd_pos + Vector2(num_w + 1.5, -float(font_sz) * 0.44)
		draw_string(font, unit_pos + Vector2(0.0, 1.0), "KM/H", HORIZONTAL_ALIGNMENT_LEFT, -1, unit_sz, spd_shadow)
		draw_string(font, unit_pos, "KM/H", HORIZONTAL_ALIGNMENT_LEFT, -1, unit_sz, unit_col)

		# === FLOATING PLAYER HEALTH BAR (shown only when damaged, matching enemy bars) ===
		if _hp > 0.0 and _hp < _max_hp - 0.01:
			var frac := clampf(_hp / maxf(1.0, _max_hp), 0.0, 1.0)
			var bx := _car_screen.x - HP_BAR_W * 0.5
			var by := _car_screen.y - HP_BAR_LIFT - HP_BAR_H
			var rect := Rect2(bx, by, HP_BAR_W, HP_BAR_H)
			draw_rect(rect, HP_BG_COL, true)
			var hp_fill_w := clampf(HP_BAR_W * frac, 1.5, HP_BAR_W)
			var hp_base := Palette.REPAIR if frac > 0.30 else Palette.CAR_STRIPE
			var fill_col := hp_base.lerp(Palette.PAPER, _hp_flash * 0.45)
			draw_rect(Rect2(bx, by, hp_fill_w, HP_BAR_H), fill_col, true)
			draw_rect(rect, HP_BORDER_COL, false, 1.2)

class XpPopupLayer:
	extends Control
	# "+N XP" numbers that pop in above the player's car, hang there briefly,
	# then rise away and fade out. They track the car while visible.

	const LIFT := 58.0 # px above the car's screen position
	const STACK_GAP := 30.0
	const IN_SECONDS := 0.22
	const HOLD_SECONDS := 0.75
	const OUT_SECONDS := 0.5
	const RISE_IN := 18.0
	const RISE_OUT := 44.0
	const NUM_SIZE := 30
	const UNIT_SIZE := 15
	const FILL_COL := Color("#e8f8ff")
	const GLOW_COL := Color("#1f8fff")
	const OUTLINE_COL := Color(0.03, 0.13, 0.32, 0.92)

	var _anchor := Vector2.ZERO
	var _on_screen := false
	var _items: Array[Dictionary] = [] # { text, age, stack }

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func add(amount: int) -> void:
		for item in _items:
			item["stack"] = float(item["stack"]) + 1.0
		_items.append({ "text": "+%d" % amount, "age": 0.0, "stack": 0.0, "shown_stack": 0.0 })
		queue_redraw()

	func clear() -> void:
		_items.clear()
		queue_redraw()

	func update_follow(dt: float, car_world: Vector3, camera: Camera3D) -> void:
		if _items.is_empty():
			return
		_on_screen = camera != null and not camera.is_position_behind(car_world)
		if _on_screen:
			_anchor = camera.unproject_position(car_world)
		var total := IN_SECONDS + HOLD_SECONDS + OUT_SECONDS
		for i in range(_items.size() - 1, -1, -1):
			var item := _items[i]
			item["age"] = float(item["age"]) + dt
			# Ease older popups up out of the way of a fresh one.
			var target := float(item["stack"])
			item["shown_stack"] = lerpf(float(item["shown_stack"]), target, 1.0 - exp(-dt * 14.0))
			if float(item["age"]) >= total:
				_items.remove_at(i)
		queue_redraw()

	func _draw() -> void:
		if not _on_screen or _items.is_empty():
			return
		var font := ThemeDB.fallback_font
		for item in _items:
			var age: float = item["age"]
			var alpha := 1.0
			var rise := 0.0
			var pop := 1.0
			if age < IN_SECONDS:
				var t := age / IN_SECONDS
				var e := 1.0 - pow(1.0 - t, 3.0)
				alpha = t
				rise = -RISE_IN * (1.0 - e)
				pop = lerpf(1.3, 1.0, e)
			elif age < IN_SECONDS + HOLD_SECONDS:
				var t := (age - IN_SECONDS) / HOLD_SECONDS
				rise = 5.0 * t
			else:
				var t := clampf((age - IN_SECONDS - HOLD_SECONDS) / OUT_SECONDS, 0.0, 1.0)
				alpha = 1.0 - t * t
				rise = 5.0 + RISE_OUT * t * t * 0.6 + RISE_OUT * t * 0.4
			var num_size := int(round(float(NUM_SIZE) * pop))
			var unit_size := int(round(float(UNIT_SIZE) * pop))
			var text: String = item["text"]
			var num_w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, num_size).x
			var unit_w := font.get_string_size("XP", HORIZONTAL_ALIGNMENT_LEFT, -1, unit_size).x
			var total_w := num_w + 3.0 + unit_w
			var y := _anchor.y - LIFT - rise - float(item["shown_stack"]) * STACK_GAP
			var pos := Vector2(_anchor.x - total_w * 0.5, y)
			var unit_pos := pos + Vector2(num_w + 3.0, 0.0)

			var glow := Color(GLOW_COL.r, GLOW_COL.g, GLOW_COL.b, 0.45 * alpha)
			var outline := Color(OUTLINE_COL.r, OUTLINE_COL.g, OUTLINE_COL.b, OUTLINE_COL.a * alpha)
			var fill := Color(FILL_COL.r, FILL_COL.g, FILL_COL.b, alpha)
			var unit_fill := Color(Palette.NITRO_CYAN.r, Palette.NITRO_CYAN.g, Palette.NITRO_CYAN.b, alpha)
			draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, num_size, 10, glow)
			draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, num_size, 5, outline)
			draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, num_size, fill)
			draw_string_outline(font, unit_pos, "XP", HORIZONTAL_ALIGNMENT_LEFT, -1, unit_size, 4, outline)
			draw_string(font, unit_pos, "XP", HORIZONTAL_ALIGNMENT_LEFT, -1, unit_size, unit_fill)


class ThreatMarker:
	extends RefCounted
	var root: Control
	var arrow: ThreatArrow
	var tag: PanelContainer
	var name_label: Label
	var detail_label: Label
	var tag_style: StyleBoxFlat
	var shown_kind: String = ""


func setup() -> void:
	layer = 10

	_root = Control.new()
	_root.name = "HudRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_build_vignettes()
	_build_playing_hud()
	_build_layout_edit_bar()
	_build_title_screen()
	_build_levelup_screen()
	_build_pause_screen()
	_build_gameover_screen()
	_build_stats_screen()
	_root.add_child(_pause_btn)

	get_viewport().size_changed.connect(_apply_responsive_layout)
	_apply_responsive_layout()
	_sync_drift_style_ui()
	_sync_drift_inverted_ui()
	_sync_stick_scale_ui()
	_sync_drift_scale_ui()
	_sync_action_buttons_ui()


func _process(delta: float) -> void:
	_pulse_clock += delta
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta * 2.8)
		_hit_mat.set_shader_parameter("intensity", _hit_flash)
		_hit_rect.visible = _hit_flash > 0.005
	if _rush_kick > 0.0:
		_rush_kick = maxf(0.0, _rush_kick - delta * 2.5)
		_rush_mat.set_shader_parameter("flash", _rush_kick)

	var pulse := 1.0 + 0.025 * sin(_pulse_clock * 4.0)
	if _title_screen.visible and _title_btn != null:
		_title_btn.pivot_offset = _title_btn.size * 0.5
		_title_btn.scale = Vector2(pulse, pulse)
	if _gameover_screen.visible and _retry_btn != null:
		_retry_btn.pivot_offset = _retry_btn.size * 0.5
		_retry_btn.scale = Vector2(pulse, pulse)


func _apply_responsive_layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.x < 10.0 or vp.y < 10.0:
		return
	var landscape := vp.x > vp.y
	var changed := landscape != _is_landscape
	_is_landscape = landscape

	var top_safe := 10.0 if landscape else 80.0
	var side_safe := 44.0 if landscape else 16.0
	var bottom_safe := 18.0 if landscape else 28.0

	if _pause_btn != null:
		var p_w := 54.0
		var p_h := 44.0
		# Clear left and bottom indicator arrows (arrows sit at x~20..34, bottom~48..62 in portrait)
		var p_left := 54.0 if landscape else 44.0
		var p_bottom := 50.0 if landscape else 74.0
		_pause_btn.offset_left = p_left
		_pause_btn.offset_right = p_left + p_w
		_pause_btn.offset_bottom = -p_bottom
		_pause_btn.offset_top = -p_bottom - p_h

	_xp_bg.offset_top = top_safe if not landscape else 0.0
	_xp_bg.offset_bottom = _xp_bg.offset_top + 7.0

	# LVL (left) & WRECKED (right) sit closer to center in both orientations;
	# in landscape, shifted moderately below the top edge
	var top_bar_inset := maxf(side_safe + 40.0, vp.x * 0.18) if landscape else 92.0
	_top_bar.offset_left = top_bar_inset
	_top_bar.offset_right = -top_bar_inset
	_top_bar.offset_top = 26.0 if landscape else 18.0
	_top_bar.offset_bottom = 74.0 if landscape else 72.0

	# Timer sits cleanly below the EXP bar in portrait (clearing Dynamic Island), or inline with counters in landscape
	_timer_label.offset_left = side_safe
	_timer_label.offset_right = -side_safe
	_timer_label.offset_top = 28.0 if landscape else (top_safe + 10.0)
	_timer_label.offset_bottom = 70.0 if landscape else (top_safe + 50.0)

	_layout_edit_bar.offset_left = side_safe
	_layout_edit_bar.offset_right = -side_safe
	_layout_edit_bar.offset_top = top_safe + 10.0
	_layout_edit_bar.offset_bottom = top_safe + 194.0

	if _car_arcs != null:
		_car_arcs.queue_redraw()

	# Title screen spacing
	_title_margin.add_theme_constant_override("margin_left", int(side_safe + 16.0))
	_title_margin.add_theme_constant_override("margin_right", int(side_safe + 16.0))
	_title_margin.add_theme_constant_override("margin_top", 24 if landscape else 76)
	_title_margin.add_theme_constant_override("margin_bottom", 24 if landscape else 56)
	_title_lbl.add_theme_font_size_override("font_size", 58 if landscape else 68)

	# Level-up screen orientation
	_levelup_margin.add_theme_constant_override("margin_left", int(side_safe + 8.0))
	_levelup_margin.add_theme_constant_override("margin_right", int(side_safe + 8.0))
	_levelup_margin.add_theme_constant_override("margin_top", 20 if landscape else 70)
	_levelup_margin.add_theme_constant_override("margin_bottom", 20 if landscape else 44)
	_levelup_heading.add_theme_font_size_override("font_size", 36 if landscape else 30)

	if changed and _touch_layer != null:
		_touch_layer.release_all()
	if changed and _levelup_screen.visible and not _choices.is_empty():
		open_level_up(_choices, _levels_snapshot)
	_touch_layer.queue_redraw()


func get_touch_layer() -> TwinStickTouchLayer:
	return _touch_layer


func get_drift_style() -> String:
	return _touch_layer.drift_style if _touch_layer != null else DRIFT_STYLE_THUMB_1D


func set_drift_style(style: String) -> void:
	if _touch_layer != null:
		_touch_layer.set_drift_style(style, true)
	_sync_drift_style_ui()
	_sync_drift_scale_ui()


func toggle_drift_style() -> void:
	var next_style := DRIFT_STYLE_STICK_2D if get_drift_style() == DRIFT_STYLE_THUMB_1D else DRIFT_STYLE_THUMB_1D
	set_drift_style(next_style)


func is_drift_inverted() -> bool:
	return _touch_layer.drift_inverted if _touch_layer != null else false


func set_drift_inverted(inverted: bool) -> void:
	if _touch_layer != null:
		_touch_layer.set_drift_inverted(inverted, true)
	_sync_drift_inverted_ui()


func toggle_drift_inverted() -> void:
	set_drift_inverted(not is_drift_inverted())


func _sync_drift_inverted_ui() -> void:
	var inv := is_drift_inverted()
	if _title_invert_btn != null:
		_title_invert_btn.text = "INVERT DRIFT: ON" if inv else "INVERT DRIFT: OFF"
	if _pause_invert_btn != null:
		_pause_invert_btn.text = "Invert Drift: ON" if inv else "Invert Drift: OFF"


func are_action_buttons_shown() -> bool:
	return _touch_layer.show_action_buttons if _touch_layer != null else false


func set_show_action_buttons(enabled: bool) -> void:
	if _touch_layer != null:
		_touch_layer.set_show_action_buttons(enabled, true)
	_sync_action_buttons_ui()


func toggle_action_buttons() -> void:
	set_show_action_buttons(not are_action_buttons_shown())


func _sync_action_buttons_ui() -> void:
	var shown := are_action_buttons_shown()
	if _pause_buttons_btn != null:
		_pause_buttons_btn.text = "Action Buttons: ON" if shown else "Action Buttons: OFF"
	if _edit_buttons_btn != null:
		_edit_buttons_btn.text = "BUTTONS: ON" if shown else "BUTTONS: OFF"


func get_stick_scale() -> float:
	return _touch_layer.stick_scale if _touch_layer != null else TwinStickTouchLayer.STICK_SCALE_DEFAULT


func set_stick_scale(scale_val: float) -> void:
	if _touch_layer != null:
		_touch_layer.set_stick_scale(scale_val, true)
	_sync_stick_scale_ui()


func cycle_stick_scale() -> void:
	var cur := get_stick_scale()
	var steps: Array[float] = [0.80, 1.00, 1.20, 1.40, 1.60]
	for s in steps:
		if s > cur + 0.04:
			set_stick_scale(s)
			return
	set_stick_scale(steps[0])


func _sync_stick_scale_ui() -> void:
	var pct := int(round(get_stick_scale() * 100.0))
	if _stick_size_label != null:
		_stick_size_label.text = "BRAKE PAD: %d%%" % pct
	if _stick_size_slider != null and absf(_stick_size_slider.value - get_stick_scale()) > 0.005:
		_stick_size_slider.set_value_no_signal(get_stick_scale())
	if _pause_stick_btn != null:
		_pause_stick_btn.text = "Brake Pad: %d%%" % pct


func get_drift_scale() -> float:
	return _touch_layer.drift_scale if _touch_layer != null else TwinStickTouchLayer.DRIFT_SCALE_DEFAULT


func set_drift_scale(scale_val: float) -> void:
	if _touch_layer != null:
		_touch_layer.set_drift_scale(scale_val, true)
	_sync_drift_scale_ui()


func cycle_drift_scale() -> void:
	var cur := get_drift_scale()
	var steps: Array[float] = [0.75, 1.00, 1.25, 1.50]
	for s in steps:
		if s > cur + 0.04:
			set_drift_scale(s)
			return
	set_drift_scale(steps[0])


func _sync_drift_scale_ui() -> void:
	var pct := int(round(get_drift_scale() * 100.0))
	var is_1d := get_drift_style() == DRIFT_STYLE_THUMB_1D
	if _drift_size_label != null:
		_drift_size_label.text = ("DRIFT BAR: %d%%" if is_1d else "DRIFT STICK: %d%%") % pct
	if _drift_size_slider != null and absf(_drift_size_slider.value - get_drift_scale()) > 0.005:
		_drift_size_slider.set_value_no_signal(get_drift_scale())
	if _pause_drift_size_btn != null:
		_pause_drift_size_btn.text = ("Drift Bar: %d%%" if is_1d else "Drift Stick: %d%%") % pct


func _sync_drift_style_ui() -> void:
	var is_1d := get_drift_style() == DRIFT_STYLE_THUMB_1D
	if _title_drift_btn != null:
		_title_drift_btn.text = "DRIFT: 1D THUMB (CAR)" if is_1d else "DRIFT: 2D STICK (SCREEN)"
	if _pause_drift_btn != null:
		_pause_drift_btn.text = "Drift: 1D Thumb (Car)" if is_1d else "Drift: 2D Stick (Screen)"
	if _title_drift_key_lbl != null:
		_title_drift_key_lbl.text = "1ST THUMB (DRIFT PAD)" if is_1d else "1ST THUMB (DRIFT STICK)"
	if _title_drift_desc_lbl != null:
		_title_drift_desc_lbl.text = "Slide = steer & drift · pull down = coast / brake" if is_1d else "Aim = steer & drift · pull down = coast / brake"


func touch_reverse_dash() -> bool:
	return _touch_layer.dash_held if _touch_layer != null else false


func is_editing_layout() -> bool:
	return _editing_layout


func set_drive_feedback(throttle_level: float, brake_level: float) -> void:
	if _touch_layer != null:
		_touch_layer.set_feedback(throttle_level, brake_level)


func consume_touch_nitro() -> bool:
	if touch_nitro_queued:
		touch_nitro_queued = false
		return true
	return false


func consume_touch_reverse_dash() -> bool:
	if touch_reverse_dash_queued:
		touch_reverse_dash_queued = false
		return true
	return false


func show_phase(phase: int) -> void:
	_current_phase = phase
	if _editing_layout:
		return
	_title_screen.visible = phase == GamePhase.TITLE
	_hud_layer.visible = phase != GamePhase.TITLE
	_levelup_screen.visible = phase == GamePhase.LEVELUP
	_pause_screen.visible = phase == GamePhase.PAUSED
	_gameover_screen.visible = phase == GamePhase.GAMEOVER
	if _stats_screen != null:
		_stats_screen.visible = false
	if _pause_btn != null:
		_pause_btn.visible = phase == GamePhase.PLAYING or phase == GamePhase.PAUSED or phase == GamePhase.DYING
		_set_pause_btn_resume(phase == GamePhase.PAUSED)
	if phase != GamePhase.PLAYING:
		touch_nitro_queued = false
		touch_reverse_dash_queued = false
		_touch_layer.release_all()
	if phase == GamePhase.DYING or phase == GamePhase.GAMEOVER or phase == GamePhase.TITLE:
		set_threats([])
		clear_enemy_indicators()
		clear_enemy_health_bars()
		if _car_arcs != null:
			_car_arcs.clear_anchor()


func _set_pause_btn_resume(resume: bool) -> void:
	_pause_btn_resume = resume
	# Dark outline over the bright arena; paper outline over the dark pause backdrop.
	var base := Palette.PAPER if resume else Color(0.168, 0.114, 0.102, 1.0)
	var col := Color(base, 0.80 if resume else 0.55)
	var col_pressed := Color(base, 1.0 if resume else 0.80)
	_pause_btn.text = "" if resume else "II"
	_pause_btn.add_theme_color_override("font_color", col)
	_pause_btn.add_theme_color_override("font_hover_color", col_pressed)
	_pause_btn.add_theme_color_override("font_pressed_color", col_pressed)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	style.border_color = col
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	_pause_btn.add_theme_stylebox_override("normal", style)
	var pressed_style: StyleBoxFlat = style.duplicate()
	pressed_style.bg_color = Color(base, 0.14)
	pressed_style.border_color = col_pressed
	_pause_btn.add_theme_stylebox_override("hover", pressed_style)
	_pause_btn.add_theme_stylebox_override("pressed", pressed_style)
	_pause_icon.queue_redraw()


func _draw_pause_icon() -> void:
	if not _pause_btn_resume:
		return
	var sz := _pause_icon.size
	var c := sz * 0.5
	var h := 16.0
	var w := h * 0.87
	var col := _pause_btn.get_theme_color("font_pressed_color" if _pause_btn.is_pressed() else "font_color")
	# Nudge right so the triangle looks optically centred.
	var x0 := c.x - w * 0.5 + 1.5
	_pause_icon.draw_colored_polygon(PackedVector2Array([
		Vector2(x0, c.y - h * 0.5),
		Vector2(x0 + w, c.y),
		Vector2(x0, c.y + h * 0.5),
	]), col)


func begin_layout_edit() -> void:
	if _editing_layout:
		return
	_editing_layout = true
	_title_screen.visible = false
	_pause_screen.visible = false
	_levelup_screen.visible = false
	_gameover_screen.visible = false
	_hud_layer.visible = true
	_enemy_health_bars.visible = false
	if _car_arcs != null:
		_car_arcs.visible = false
	if _pause_btn != null:
		_pause_btn.visible = false
	_layout_edit_bar.visible = true
	_touch_layer.set_edit_mode(true)


func end_layout_edit() -> void:
	if not _editing_layout:
		return
	_editing_layout = false
	_touch_layer.save_layout()
	_touch_layer.set_edit_mode(false)
	_enemy_health_bars.visible = true
	if _car_arcs != null:
		_car_arcs.visible = true
	if _pause_btn != null:
		_pause_btn.visible = true
	_layout_edit_bar.visible = false
	show_phase(_current_phase)


func show_xp_popup(amount: int) -> void:
	if _xp_popups != null:
		_xp_popups.add(amount)


func clear_xp_popups() -> void:
	if _xp_popups != null:
		_xp_popups.clear()


func update_xp_popups(dt: float, car_world: Vector3, camera: Camera3D) -> void:
	if _xp_popups != null:
		_xp_popups.update_follow(dt, car_world, camera)


func reset_car_arcs(car_world: Vector3, camera: Camera3D) -> void:
	if _car_arcs != null:
		_car_arcs.reset_anchor(car_world, camera)


func update_car_arcs(dt: float, car_world: Vector3, camera: Camera3D, drifting: bool = false, lateral_slip: float = 0.0, shake: float = 0.0) -> void:
	if _car_arcs != null:
		_car_arcs.update_follow(dt, car_world, camera, drifting, lateral_slip, shake)


func show_game_over_stats(seconds: float, kills: int, level: int) -> void:
	_gameover_survived.text = _format_time(seconds)
	_gameover_kills.text = str(kills)
	_gameover_level.text = str(level)
	if _player_stats == null or _gameover_drift_grid == null:
		return
	var news := _player_stats.new_records
	if news.has("best_time_s"):
		_gameover_survived.text += " ★"
	if news.has("best_kills"):
		_gameover_kills.text += " ★"
	if news.has("best_level"):
		_gameover_level.text += " ★"
	for child in _gameover_drift_grid.get_children():
		child.queue_free()
	var rows: Array = PlayerStats.DRIFT_RECORDS + [PlayerStats.DRIFT_TOTALS[0], PlayerStats.DRIFT_TOTALS[2]]
	for def in rows:
		var key: String = def[0]
		_add_stats_row(_gameover_drift_grid, def[1], _stat_text(_player_stats.run[key], def[3]), news.has(key))


func set_frame(
	hp: float,
	max_hp: float,
	xp_fraction: float,
	level: int,
	seconds: float,
	kills: int,
	kmh: float,
	smoke: float,
	_fps: float,
) -> void:
	var whole_seconds := int(floor(seconds))
	if whole_seconds != _shown_seconds:
		_shown_seconds = whole_seconds
		_timer_label.text = _format_time(seconds)
	if kills != _shown_kills:
		_shown_kills = kills
		_kills_label.text = str(kills)
	if level != _shown_level:
		_shown_level = level
		_level_label.text = str(level)
	var whole_kmh := int(round(kmh))
	if whole_kmh != _shown_kmh:
		_shown_kmh = whole_kmh
		if _car_arcs != null:
			_car_arcs.set_speed(whole_kmh)
	if _car_arcs != null:
		_car_arcs.set_hp(hp, max_hp)
	_xp_fill.anchor_right = clampf(xp_fraction, 0.0, 1.0)


func set_nitro(tanks: int, max_tanks: int, fill: float, burning: bool) -> void:
	_touch_layer.set_nitro_visual(tanks, max_tanks, fill, burning)
	if _car_arcs != null:
		_car_arcs.set_nitro(tanks, max_tanks, fill, burning)


func set_reverse_dash(cooldown: float, max_cooldown: float, dashing: bool) -> void:
	# The one place the dash widgets' state is worked out; both widgets take it from here.
	var dash_show := DASH_SHOW_ACTIVE if dashing else (DASH_SHOW_COOLING if cooldown > 0.0 else DASH_SHOW_READY)
	var cooling := dash_show == DASH_SHOW_COOLING
	# Redraw key: the state, refined to the cooldown's frame count while cooling.
	var state := -2 if dashing else (-1 if not cooling else int(ceil(cooldown * 60.0)))
	if state == _shown_dash_state and not cooling:
		return
	_shown_dash_state = state
	_touch_layer.set_dash_visual(dash_show, cooldown, max_cooldown)
	if _car_arcs != null:
		_car_arcs.set_dash(dash_show, cooldown, max_cooldown)


func set_prewarm_shaders(active: bool) -> void:
	_prewarm_shaders = active
	if active:
		_rush_rect.visible = true
	else:
		_rush_rect.visible = _rush_kick > 0.005


func set_rush(amount: float) -> void:
	var clamped := clampf(amount, 0.0, 1.0)
	_rush_mat.set_shader_parameter("intensity", clamped)
	_rush_rect.visible = _prewarm_shaders or clamped > 0.005 or _rush_kick > 0.005
	var tinted := clamped > 0.3
	if tinted != _rush_tinted:
		_rush_tinted = tinted
		if _car_arcs != null:
			_car_arcs.set_rush_tinted(tinted)


func kick_rush() -> void:
	_rush_kick = 1.0
	_rush_rect.visible = true
	_rush_mat.set_shader_parameter("flash", 1.0)


func flash_damage() -> void:
	_hit_flash = 1.0
	_hit_rect.visible = true
	_hit_mat.set_shader_parameter("intensity", 1.0)
	if _car_arcs != null:
		_car_arcs.flash_damage()


func set_muted(is_muted: bool) -> void:
	_pause_mute_btn.text = "Audio: " + ("MUTED" if is_muted else "ON")


func set_loadout(levels: Dictionary) -> void:
	if _loadout_flow == null:
		return
	for child in _loadout_flow.get_children():
		child.queue_free()
	var shown_count := 0
	for u in Upgrades.all_upgrades():
		var lv: int = int(levels.get(u.id, 0))
		if lv <= 0:
			continue
		shown_count += 1
		var accent: Color = Upgrades.CATEGORY_COLORS[u.category]
		var panel := PanelContainer.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.22, 0.15, 0.13, 0.92)
		st.border_width_left = 3
		st.border_color = accent
		st.set_corner_radius_all(5)
		st.content_margin_left = 8
		st.content_margin_right = 8
		st.content_margin_top = 4
		st.content_margin_bottom = 4
		panel.add_theme_stylebox_override("panel", st)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 5)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(row)

		var nm := Label.new()
		nm.text = u.name.to_upper()
		nm.add_theme_font_size_override("font_size", 12)
		nm.add_theme_color_override("font_color", Palette.PAPER)
		row.add_child(nm)

		var pips := Label.new()
		pips.text = "●".repeat(lv) + "○".repeat(maxi(0, u.max_level - lv))
		pips.add_theme_font_size_override("font_size", 12)
		pips.add_theme_color_override("font_color", accent)
		row.add_child(pips)

		_loadout_flow.add_child(panel)
	if _pause_loadout_card != null:
		_pause_loadout_card.visible = shown_count > 0


func clear_enemy_health_bars() -> void:
	if _enemy_health_bars != null:
		_enemy_health_bars.clear_bars()


func set_enemy_health_bars(enemies: Array, camera: Camera3D) -> void:
	if _enemy_health_bars == null:
		return
	var vp_size := _root.get_viewport_rect().size
	if vp_size.x < 10.0 or vp_size.y < 10.0:
		return
	_enemy_health_bars.update_bars(enemies, camera, vp_size)


func clear_enemy_indicators() -> void:
	for i in _arrows_shown:
		_arrow_pool[i].visible = false
	_arrows_shown = 0


func set_enemy_indicators(enemies: Array, threats: Array, pickups: Array, car: CarBody, camera: Camera3D) -> void:
	if _enemy_arrows == null or camera == null:
		return
	var vp_size := _root.get_viewport_rect().size
	if vp_size.x < 10.0 or vp_size.y < 10.0:
		return

	var tracked := {}
	for threat: EnemySystem.Threat in threats:
		for member in threat.members:
			tracked[member] = true

	var min_x := 30.0 if _is_landscape else 20.0
	var max_x := vp_size.x - min_x
	var min_y := 24.0 if _is_landscape else 66.0
	var max_y := vp_size.y - (26.0 if _is_landscape else 48.0)
	var cx := (min_x + max_x) * 0.5
	var cy := (min_y + max_y) * 0.5
	var reach_x := maxf(1.0, (max_x - min_x) * 0.5)
	var reach_y := maxf(1.0, (max_y - min_y) * 0.5)
	var inv_cam := camera.global_transform.affine_inverse()

	_pts_scrap.clear()
	_pts_repair.clear()
	for item: Combat.Pickup in pickups:
		if not item.spawned:
			continue
		if item.kind == "scrap":
			_pts_scrap.append(item.x)
			_pts_scrap.append(item.z)
		else:
			_pts_repair.append(item.x)
			_pts_repair.append(item.z)

	_pts_enemy.clear()
	var skip_tracked := not tracked.is_empty()
	for enemy: EnemySystem.Enemy in enemies:
		if skip_tracked and tracked.has(enemy):
			continue
		_pts_enemy.append(enemy.x)
		_pts_enemy.append(enemy.z)

	_arrows_used = 0
	_append_indicator_arrows(_pts_scrap, false, Palette.SCRAP_PICKUP, car, camera, inv_cam, vp_size, cx, cy, reach_x, reach_y, 0.80)
	_append_indicator_arrows(_pts_repair, false, Palette.REPAIR, car, camera, inv_cam, vp_size, cx, cy, reach_x, reach_y, 0.72)
	_append_indicator_arrows(_pts_enemy, true, Palette.CAR_STRIPE, car, camera, inv_cam, vp_size, cx, cy, reach_x, reach_y)
	for i in range(_arrows_used, _arrows_shown):
		_arrow_pool[i].visible = false
	_arrows_shown = _arrows_used


func _append_indicator_arrows(
	points: PackedFloat64Array,
	allow_pack: bool,
	color: Color,
	car: CarBody,
	camera: Camera3D,
	inv_cam: Transform3D,
	vp_size: Vector2,
	cx: float,
	cy: float,
	reach_x: float,
	reach_y: float,
	min_scale: float = 0.48,
) -> void:
	if points.is_empty():
		return
	_cand_key.clear()
	_cand_dist.clear()
	_cand_ux.clear()
	_cand_uy.clear()
	_cand_angle.clear()
	var car_x := car.x
	var car_z := car.z
	var p := 0
	var point_count := points.size()
	while p < point_count:
		var px := points[p]
		var pz := points[p + 1]
		p += 2
		var ddx := px - car_x
		var ddz := pz - car_z
		var dist := sqrt(ddx * ddx + ddz * ddz)
		if dist > INDICATOR_MAX_RANGE:
			continue

		var world_pos := Vector3(px, DesertTerrain.ground_height(px, pz) + 1.0, -pz)
		var cam_local := inv_cam * world_pos
		var sx := 0.0
		var sy := 0.0
		if cam_local.z >= -0.5:
			sx = cam_local.x
			sy = -cam_local.y
		else:
			var proj := camera.unproject_position(world_pos)
			if (
				proj.x >= -INDICATOR_ONSCREEN_PAD
				and proj.x <= vp_size.x + INDICATOR_ONSCREEN_PAD
				and proj.y >= -INDICATOR_ONSCREEN_PAD
				and proj.y <= vp_size.y + INDICATOR_ONSCREEN_PAD
			):
				continue
			sx = proj.x - cx
			sy = proj.y - cy

		var slen := sqrt(sx * sx + sy * sy)
		if slen < 0.0001:
			continue
		var ux := sx / slen
		var uy := sy / slen
		_cand_key.append(roundf(dist * 1024.0) * 4096.0 + float(_cand_dist.size()))
		_cand_dist.append(dist)
		_cand_ux.append(ux)
		_cand_uy.append(uy)
		_cand_angle.append(atan2(uy, ux))

	if _cand_key.is_empty():
		return
	_cand_key.sort()

	_cl_x.clear()
	_cl_y.clear()
	_cl_angle.clear()
	_cl_dist.clear()
	_cl_count.clear()
	for key in _cand_key:
		var c := int(fmod(key, 4096.0))
		var dist := _cand_dist[c]
		var ux := _cand_ux[c]
		var uy := _cand_uy[c]
		var angle := _cand_angle[c]
		var weight := 1.0 / maxf(20.0, dist)
		var best_idx := -1
		var best_diff := INDICATOR_CLUSTER_ANGLE
		for i in _cl_angle.size():
			var diff := absf(SimMath.wrap_angle(angle - _cl_angle[i]))
			if diff < best_diff:
				best_diff = diff
				best_idx = i
		if best_idx >= 0:
			_cl_x[best_idx] += ux * weight
			_cl_y[best_idx] += uy * weight
			_cl_angle[best_idx] = atan2(_cl_y[best_idx], _cl_x[best_idx])
			_cl_dist[best_idx] = minf(_cl_dist[best_idx], dist)
			_cl_count[best_idx] += 1
		elif _cl_angle.size() < INDICATOR_MAX_COUNT:
			_cl_x.append(ux * weight)
			_cl_y.append(uy * weight)
			_cl_angle.append(angle)
			_cl_dist.append(dist)
			_cl_count.append(1)

	for i in _cl_angle.size():
		var angle := _cl_angle[i]
		var dir_x := cos(angle)
		var dir_y := sin(angle)
		var reach := minf(reach_x / maxf(absf(dir_x), 0.0001), reach_y / maxf(absf(dir_y), 0.0001))
		var closeness := SimMath.saturate((INDICATOR_MAX_RANGE - _cl_dist[i]) / (INDICATOR_MAX_RANGE - INDICATOR_CLOSE_RANGE))
		var pack := allow_pack and _cl_count[i] >= 3
		var sc := lerpf(min_scale, 1.45, closeness) * (1.12 if pack else 1.0)
		var min_alpha := 0.78 if min_scale > 0.6 else 0.62
		_place_arrow(Vector2(cx + dir_x * reach, cy + dir_y * reach), angle, sc, lerpf(min_alpha, 0.98, closeness), pack, color)


func _place_arrow(pos: Vector2, angle: float, sc: float, alpha: float, pack: bool, color: Color) -> void:
	var arrow: IndicatorArrow
	if _arrows_used < _arrow_pool.size():
		arrow = _arrow_pool[_arrows_used]
	else:
		arrow = IndicatorArrow.new()
		_enemy_arrows.add_child(arrow)
		_arrow_pool.append(arrow)
	_arrows_used += 1
	if arrow.pack != pack or arrow.fill_color != color:
		arrow.pack = pack
		arrow.fill_color = color
		arrow.queue_redraw()
	arrow.transform = Transform2D(angle, Vector2(sc, sc), 0.0, pos)
	arrow.modulate = Color(1.0, 1.0, 1.0, alpha)
	arrow.visible = true


func set_threats(threats: Array, foreshortening: float = GROUND_FORESHORTENING, cam_yaw: float = 0.0) -> void:
	var vp_size := _root.get_viewport_rect().size
	if vp_size.x < 10.0 or vp_size.y < 10.0:
		return
	var side_m := 76.0 if _is_landscape else 52.0
	var top_m := 92.0 if _is_landscape else 126.0
	var bot_m := 102.0 if _is_landscape else 142.0
	var tag_off := 52.0 if _is_landscape else 46.0
	var cx := vp_size.x * 0.5
	var cy := (top_m + (vp_size.y - bot_m)) * 0.5
	var reach_x := maxf(1.0, vp_size.x * 0.5 - side_m)
	var reach_y := maxf(1.0, (vp_size.y - top_m - bot_m) * 0.5)

	for i in threats.size():
		var threat: EnemySystem.Threat = threats[i]
		while _threat_markers.size() <= i:
			_threat_markers.append(_add_threat_marker())
		var m := _threat_markers[i]
		var incoming := threat.stage == EnemySystem.THREAT_WARNING
		var rel_bearing := threat.bearing - cam_yaw
		var raw_x := sin(rel_bearing)
		var raw_y := -cos(rel_bearing) * foreshortening
		var length := sqrt(raw_x * raw_x + raw_y * raw_y)
		if length < 0.001:
			length = 1.0
		var dir_x := raw_x / length
		var dir_y := raw_y / length
		var reach := minf(reach_x / maxf(absf(dir_x), 0.0001), reach_y / maxf(absf(dir_y), 0.0001))

		m.root.visible = true
		m.root.position = Vector2(cx + dir_x * reach, cy + dir_y * reach)
		m.arrow.rotation = atan2(dir_y, dir_x)
		m.tag.position = Vector2(-dir_x * tag_off, -dir_y * tag_off) - m.tag.size * 0.5
		m.arrow.modulate.a = (1.0 if fmod(_pulse_clock, 0.45) < 0.225 else 0.45) if incoming else 1.0

		if threat.kind != m.shown_kind:
			m.shown_kind = threat.kind
			var is_boss := threat.kind == "boss"
			var col := Palette.CAR_STRIPE if is_boss else Palette.SCRAP
			m.arrow.is_boss = is_boss
			m.arrow.arrow_color = col
			m.arrow.queue_redraw()
			m.name_label.text = "WAR RIG" if is_boss else "WAR PARTY"
			m.name_label.add_theme_color_override("font_color", col)
			m.tag_style.border_color = col

		m.detail_label.text = ("%.1f s" % threat.countdown) if incoming else ("%d m" % int(round(threat.distance)))

	for i in range(threats.size(), _threat_markers.size()):
		_threat_markers[i].root.visible = false


func open_level_up(choices: Array[Upgrades.UpgradeDef], levels: Dictionary) -> void:
	_choices = choices
	_levels_snapshot = levels
	_selected_card = mini(1, choices.size() - 1)
	_card_buttons.clear()

	# Switch cards container between HBox (landscape) and VBox (portrait)
	var parent := _cards_container.get_parent()
	var idx_in_parent := _cards_container.get_index()
	parent.remove_child(_cards_container)
	_cards_container.queue_free()
	if _is_landscape:
		var hbox := HBoxContainer.new()
		hbox.alignment = BoxContainer.ALIGNMENT_CENTER
		hbox.add_theme_constant_override("separation", 16)
		_cards_container = hbox
	else:
		var vbox := VBoxContainer.new()
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.add_theme_constant_override("separation", 12)
		_cards_container = vbox
	parent.add_child(_cards_container)
	parent.move_child(_cards_container, idx_in_parent)

	for i in choices.size():
		var u := choices[i]
		var next_lv: int = int(levels.get(u.id, 0)) + 1
		var is_rare := u.rarity == Upgrades.RARITY_RARE
		var accent: Color = Upgrades.CATEGORY_COLORS[u.category]
		var card := Button.new()
		card.focus_mode = Control.FOCUS_NONE

		var margin := MarginContainer.new()
		margin.set_anchors_preset(Control.PRESET_FULL_RECT)
		margin.add_theme_constant_override("margin_left", 14)
		margin.add_theme_constant_override("margin_right", 14)
		margin.add_theme_constant_override("margin_top", 12)
		margin.add_theme_constant_override("margin_bottom", 12)
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(margin)

		var base_cat: String = Upgrades.CATEGORY_LABELS[u.category]
		var cat_txt := ("★ RARE · %s" % base_cat) if is_rare else base_cat
		var tier_txt := "INSTANT" if u.max_level >= 999 else ("NEW" if next_lv == 1 else "TIER %d / %d" % [next_lv, u.max_level])

		if _is_landscape:
			card.custom_minimum_size = Vector2(236.0, 224.0)
			var col := VBoxContainer.new()
			col.alignment = BoxContainer.ALIGNMENT_CENTER
			col.add_theme_constant_override("separation", 7)
			col.mouse_filter = Control.MOUSE_FILTER_IGNORE
			margin.add_child(col)

			var g := Label.new()
			g.text = u.glyph
			g.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			g.add_theme_font_size_override("font_size", 40)
			g.add_theme_color_override("font_color", accent)
			col.add_child(g)

			var c := Label.new()
			c.text = cat_txt
			c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			c.add_theme_font_size_override("font_size", 11)
			c.add_theme_color_override("font_color", Palette.SCRAP if is_rare else accent)
			col.add_child(c)

			var nm := Label.new()
			nm.text = u.name.to_upper()
			nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nm.add_theme_font_size_override("font_size", 17)
			nm.add_theme_color_override("font_color", Palette.PAPER)
			col.add_child(nm)

			var desc := Label.new()
			desc.text = u.describe(next_lv)
			desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			desc.add_theme_font_size_override("font_size", 12)
			desc.add_theme_color_override("font_color", Color(0.98, 0.94, 0.87, 0.9))
			col.add_child(desc)

			var tr := Label.new()
			tr.text = tier_txt
			tr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
			tr.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			tr.add_theme_font_size_override("font_size", 11)
			tr.add_theme_color_override("font_color", Color(0.98, 0.94, 0.87, 0.72))
			col.add_child(tr)
		else:
			card.custom_minimum_size = Vector2(0.0, 134.0)
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var row := HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_BEGIN
			row.add_theme_constant_override("separation", 14)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			margin.add_child(row)

			var g := Label.new()
			g.text = u.glyph
			g.custom_minimum_size = Vector2(52.0, 0.0)
			g.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			g.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			g.add_theme_font_size_override("font_size", 40)
			g.add_theme_color_override("font_color", accent)
			row.add_child(g)

			var info := VBoxContainer.new()
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info.alignment = BoxContainer.ALIGNMENT_CENTER
			info.add_theme_constant_override("separation", 4)
			info.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(info)

			var top_line := HBoxContainer.new()
			top_line.add_theme_constant_override("separation", 8)
			top_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			info.add_child(top_line)

			var c := Label.new()
			c.text = cat_txt
			c.add_theme_font_size_override("font_size", 11)
			c.add_theme_color_override("font_color", Palette.SCRAP if is_rare else accent)
			top_line.add_child(c)

			var tr := Label.new()
			tr.text = tier_txt
			tr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tr.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			tr.add_theme_font_size_override("font_size", 11)
			tr.add_theme_color_override("font_color", Color(0.98, 0.94, 0.87, 0.72))
			top_line.add_child(tr)

			var nm := Label.new()
			nm.text = u.name.to_upper()
			nm.add_theme_font_size_override("font_size", 19)
			nm.add_theme_color_override("font_color", Palette.PAPER)
			info.add_child(nm)

			var desc := Label.new()
			desc.text = u.describe(next_lv)
			desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			desc.add_theme_font_size_override("font_size", 13)
			desc.add_theme_color_override("font_color", Color(0.98, 0.94, 0.87, 0.9))
			info.add_child(desc)

		var idx := i
		card.mouse_entered.connect(func() -> void: _select_card(idx))
		card.pressed.connect(func() -> void: upgrade_picked.emit(_choices[idx]))
		_cards_container.add_child(card)
		_card_buttons.append(card)

	_select_card(_selected_card)


func move_selection(direction: int) -> void:
	if _choices.is_empty():
		return
	_select_card((_selected_card + direction + _choices.size()) % _choices.size())


func confirm_selection() -> void:
	if _selected_card >= 0 and _selected_card < _choices.size():
		upgrade_picked.emit(_choices[_selected_card])


func _select_card(index: int) -> void:
	_selected_card = index
	for i in _card_buttons.size():
		var card := _card_buttons[i]
		var accent: Color = Upgrades.CATEGORY_COLORS[_choices[i].category]
		var selected := i == index
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.22, 0.145, 0.125, 0.96) if selected else Color(0.168, 0.114, 0.102, 0.9)
		st.set_corner_radius_all(10)
		if _is_landscape:
			st.border_width_top = 4
			st.border_width_left = 3 if selected else 1
			st.border_width_right = 3 if selected else 1
			st.border_width_bottom = 3 if selected else 1
		else:
			st.border_width_left = 5
			st.border_width_top = 2 if selected else 1
			st.border_width_right = 2 if selected else 1
			st.border_width_bottom = 2 if selected else 1
		st.border_color = accent if selected else Color(accent.r, accent.g, accent.b, 0.45)
		card.add_theme_stylebox_override("normal", st)
		card.add_theme_stylebox_override("hover", st)
		card.add_theme_stylebox_override("pressed", st)


func _build_vignettes() -> void:
	var vig_shader: Shader = load("res://shaders/vignette.gdshader")

	_hit_mat = ShaderMaterial.new()
	_hit_mat.shader = vig_shader
	_hit_mat.set_shader_parameter("tint", Color(0.886, 0.271, 0.184, 0.78))
	_hit_mat.set_shader_parameter("inner_radius", 0.45)
	_hit_mat.set_shader_parameter("outer_radius", 1.1)
	_hit_mat.set_shader_parameter("intensity", 0.0)
	_hit_mat.set_shader_parameter("flash", 0.0)

	_hit_rect = ColorRect.new()
	_hit_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hit_rect.material = _hit_mat
	_hit_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hit_rect.visible = false
	_root.add_child(_hit_rect)

	_rush_mat = ShaderMaterial.new()
	_rush_mat.shader = vig_shader
	_rush_mat.set_shader_parameter("tint", Color(0.47, 0.84, 1.0, 0.34))
	_rush_mat.set_shader_parameter("inner_radius", 0.58)
	_rush_mat.set_shader_parameter("outer_radius", 1.15)
	_rush_mat.set_shader_parameter("intensity", 0.0)
	_rush_mat.set_shader_parameter("flash", 0.0)

	_rush_rect = ColorRect.new()
	_rush_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rush_rect.material = _rush_mat
	_rush_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rush_rect.visible = false
	_root.add_child(_rush_rect)


func _build_playing_hud() -> void:
	_hud_layer = Control.new()
	_hud_layer.name = "PlayingHud"
	_hud_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hud_layer)

	_enemy_health_bars = EnemyHealthBarsLayer.new()
	_enemy_health_bars.name = "EnemyHealthBars"
	_enemy_health_bars.set_anchors_preset(Control.PRESET_FULL_RECT)
	_enemy_health_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_enemy_health_bars)

	_car_arcs = CarHugArcsLayer.new()
	_car_arcs.name = "CarHugArcs"
	_car_arcs.set_anchors_preset(Control.PRESET_FULL_RECT)
	_car_arcs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_car_arcs)

	_xp_popups = XpPopupLayer.new()
	_xp_popups.name = "XpPopups"
	_xp_popups.set_anchors_preset(Control.PRESET_FULL_RECT)
	_xp_popups.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_xp_popups)

	_touch_layer = TwinStickTouchLayer.new()
	_touch_layer.name = "TwinStickTouchLayer"
	_touch_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_touch_layer.nitro_triggered.connect(func() -> void: touch_nitro_queued = true)
	_touch_layer.dash_triggered.connect(func() -> void: touch_reverse_dash_queued = true)
	_hud_layer.add_child(_touch_layer)

	_enemy_arrows = Control.new()
	_enemy_arrows.set_anchors_preset(Control.PRESET_FULL_RECT)
	_enemy_arrows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_enemy_arrows)

	_threats_layer = Control.new()
	_threats_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_threats_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_threats_layer)

	_xp_bg = ColorRect.new()
	_xp_bg.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_xp_bg.color = Color(0.168, 0.114, 0.102, 0.55)
	_xp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_xp_bg)

	_xp_fill = ColorRect.new()
	_xp_fill.anchor_left = 0.0
	_xp_fill.anchor_top = 0.0
	_xp_fill.anchor_bottom = 1.0
	_xp_fill.anchor_right = 0.0
	_xp_fill.color = Palette.SCRAP
	_xp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp_bg.add_child(_xp_fill)

	_top_bar = HBoxContainer.new()
	_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_top_bar)

	var left_cluster := HBoxContainer.new()
	left_cluster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_cluster.add_theme_constant_override("separation", 8)
	left_cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_child(left_cluster)

	var lv_row := HBoxContainer.new()
	lv_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lv_row.add_theme_constant_override("separation", 3)
	lv_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_cluster.add_child(lv_row)
	var lv_cap_pad := MarginContainer.new()
	lv_cap_pad.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	lv_cap_pad.add_theme_constant_override("margin_top", 6)
	lv_cap_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lv_row.add_child(lv_cap_pad)
	var lv_cap := _make_caption("LVL")
	lv_cap_pad.add_child(lv_cap)
	_level_label = _make_big_stat("1", 28)
	lv_row.add_child(_level_label)

	var right_cluster := HBoxContainer.new()
	right_cluster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_cluster.alignment = BoxContainer.ALIGNMENT_END
	right_cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_child(right_cluster)

	var kills_row := HBoxContainer.new()
	kills_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kills_row.add_theme_constant_override("separation", 3)
	kills_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_cluster.add_child(kills_row)
	_kills_label = _make_big_stat("0", 28)
	_kills_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	kills_row.add_child(_kills_label)
	var k_cap_pad := MarginContainer.new()
	k_cap_pad.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	k_cap_pad.add_theme_constant_override("margin_top", 6)
	k_cap_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kills_row.add_child(k_cap_pad)
	var k_cap := _make_caption("WRECKED")
	k_cap_pad.add_child(k_cap)

	_timer_label = _make_big_stat("00:00", 30)
	_timer_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_timer_label)

	_pause_btn = Button.new()
	_pause_btn.text = "II"
	_pause_btn.focus_mode = Control.FOCUS_NONE
	_pause_btn.anchor_left = 0.0
	_pause_btn.anchor_right = 0.0
	_pause_btn.anchor_top = 1.0
	_pause_btn.anchor_bottom = 1.0
	_pause_btn.add_theme_font_size_override("font_size", 18)
	_pause_btn.pressed.connect(func() -> void: pause_pressed.emit())
	# Draws the play triangle while paused (the default font has no reliable ▶ glyph).
	_pause_icon = Control.new()
	_pause_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_icon.draw.connect(_draw_pause_icon)
	_pause_btn.add_child(_pause_icon)
	_pause_btn.button_down.connect(_pause_icon.queue_redraw)
	_pause_btn.button_up.connect(_pause_icon.queue_redraw)
	# Added to _root after the menu screens (see setup) so it stays tappable above the pause overlay.
	_set_pause_btn_resume(false)


func _build_layout_edit_bar() -> void:
	_layout_edit_bar = PanelContainer.new()
	_layout_edit_bar.visible = false
	_layout_edit_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.168, 0.114, 0.102, 0.94)
	st.border_width_bottom = 3
	st.border_color = Palette.SCRAP
	st.set_corner_radius_all(10)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 10
	st.content_margin_bottom = 10
	_layout_edit_bar.add_theme_stylebox_override("panel", st)
	_root.add_child(_layout_edit_bar)

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 8)
	_layout_edit_bar.add_child(col)

	var info := Label.new()
	info.text = "DRAG BUTTONS (SNAP TO GRID) · RESIZE CONTROLS"
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 11)
	info.add_theme_color_override("font_color", Palette.PAPER)
	col.add_child(info)

	var stick_row := HBoxContainer.new()
	stick_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stick_row.add_theme_constant_override("separation", 8)
	col.add_child(stick_row)

	_stick_size_label = Label.new()
	_stick_size_label.text = "BRAKE PAD: 100%"
	_stick_size_label.custom_minimum_size = Vector2(118.0, 0.0)
	_stick_size_label.add_theme_font_size_override("font_size", 11)
	_stick_size_label.add_theme_color_override("font_color", Palette.SCRAP)
	stick_row.add_child(_stick_size_label)

	var minus_btn := _make_pill_button("-", Color("#3c2823"), Palette.PAPER)
	minus_btn.pressed.connect(func() -> void: set_stick_scale(get_stick_scale() - 0.10))
	stick_row.add_child(minus_btn)

	_stick_size_slider = HSlider.new()
	_stick_size_slider.min_value = TwinStickTouchLayer.STICK_SCALE_MIN
	_stick_size_slider.max_value = TwinStickTouchLayer.STICK_SCALE_MAX
	_stick_size_slider.step = 0.05
	_stick_size_slider.value = get_stick_scale()
	_stick_size_slider.custom_minimum_size = Vector2(150.0, 22.0)
	_stick_size_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_stick_size_slider.value_changed.connect(func(v: float) -> void: set_stick_scale(v))
	stick_row.add_child(_stick_size_slider)

	var plus_btn := _make_pill_button("+", Color("#3c2823"), Palette.PAPER)
	plus_btn.pressed.connect(func() -> void: set_stick_scale(get_stick_scale() + 0.10))
	stick_row.add_child(plus_btn)

	var drift_row := HBoxContainer.new()
	drift_row.alignment = BoxContainer.ALIGNMENT_CENTER
	drift_row.add_theme_constant_override("separation", 8)
	col.add_child(drift_row)

	_drift_size_label = Label.new()
	_drift_size_label.text = "DRIFT BAR: 100%"
	_drift_size_label.custom_minimum_size = Vector2(118.0, 0.0)
	_drift_size_label.add_theme_font_size_override("font_size", 11)
	_drift_size_label.add_theme_color_override("font_color", Palette.CAR_STRIPE)
	drift_row.add_child(_drift_size_label)

	var d_minus_btn := _make_pill_button("-", Color("#3c2823"), Palette.PAPER)
	d_minus_btn.pressed.connect(func() -> void: set_drift_scale(get_drift_scale() - 0.10))
	drift_row.add_child(d_minus_btn)

	_drift_size_slider = HSlider.new()
	_drift_size_slider.min_value = TwinStickTouchLayer.DRIFT_SCALE_MIN
	_drift_size_slider.max_value = TwinStickTouchLayer.DRIFT_SCALE_MAX
	_drift_size_slider.step = 0.05
	_drift_size_slider.value = get_drift_scale()
	_drift_size_slider.custom_minimum_size = Vector2(150.0, 22.0)
	_drift_size_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_drift_size_slider.value_changed.connect(func(v: float) -> void: set_drift_scale(v))
	drift_row.add_child(_drift_size_slider)

	var d_plus_btn := _make_pill_button("+", Color("#3c2823"), Palette.PAPER)
	d_plus_btn.pressed.connect(func() -> void: set_drift_scale(get_drift_scale() + 0.10))
	drift_row.add_child(d_plus_btn)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)

	_edit_buttons_btn = _make_pill_button("BUTTONS: OFF", Color("#3c2823"), Palette.PAPER)
	_edit_buttons_btn.pressed.connect(toggle_action_buttons)
	row.add_child(_edit_buttons_btn)

	var reset_btn := _make_pill_button("RESET DEFAULT", Color("#5a241d"), Palette.PAPER)
	reset_btn.pressed.connect(func() -> void:
		_touch_layer.reset_current_layout(true)
		_sync_stick_scale_ui()
		_sync_drift_scale_ui()
	)
	row.add_child(reset_btn)

	var done_btn := _make_pill_button("DONE", Palette.SCRAP, Palette.INK)
	done_btn.pressed.connect(end_layout_edit)
	row.add_child(done_btn)


func _build_title_screen() -> void:
	_title_screen = _make_screen_backdrop()
	_root.add_child(_title_screen)

	_title_margin = MarginContainer.new()
	_title_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_screen.add_child(_title_margin)

	var center := VBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 14)
	_title_margin.add_child(center)

	var eyebrow := Label.new()
	eyebrow.text = "A WASTELAND DRIFT SURVIVAL"
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eyebrow.add_theme_font_size_override("font_size", 13)
	eyebrow.add_theme_color_override("font_color", Palette.CAR_STRIPE_ALT)
	center.add_child(eyebrow)

	_title_lbl = Label.new()
	_title_lbl.text = "DRIFTGUY"
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 68)
	_title_lbl.add_theme_color_override("font_color", Palette.PAPER)
	_title_lbl.add_theme_color_override("font_shadow_color", Palette.CAR_STRIPE)
	_title_lbl.add_theme_constant_override("shadow_offset_x", 4)
	_title_lbl.add_theme_constant_override("shadow_offset_y", 4)
	center.add_child(_title_lbl)

	var tagline := Label.new()
	tagline.text = "Your smoke is your weapon. Whip the tail wide, choke the raiders, grab their scrap."
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tagline.add_theme_font_size_override("font_size", 14)
	tagline.add_theme_color_override("font_color", Color(0.98, 0.94, 0.87, 0.92))
	center.add_child(tagline)

	var card_wrap := HBoxContainer.new()
	card_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(card_wrap)

	var card := _make_control_card("AUTO-GAS DRIFT CONTROLS", [
		["1ST THUMB (DRIFT PAD)", "Slide = steer & drift · pull down = coast / brake"],
		["2ND THUMB (BRAKE PAD)", "Hold = coast · drag down = brake (1st = pure drift)"],
		["DOUBLE-TAP SIDES", "Left = nitro · right = back dash (buttons optional)"],
	])
	card.custom_minimum_size = Vector2(440.0, 0.0)
	card_wrap.add_child(card)
	var card_grid := card.get_node("VBox/Grid") as GridContainer
	if card_grid != null and card_grid.get_child_count() >= 2:
		_title_drift_key_lbl = card_grid.get_child(0) as Label
		_title_drift_desc_lbl = card_grid.get_child(1) as Label

	var btn_wrap := HBoxContainer.new()
	btn_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_wrap.add_theme_constant_override("separation", 12)
	center.add_child(btn_wrap)

	_title_btn = _make_cta_button("TAP TO DRIVE")
	_title_btn.pressed.connect(func() -> void: start_pressed.emit())
	btn_wrap.add_child(_title_btn)

	var move_row := HBoxContainer.new()
	move_row.alignment = BoxContainer.ALIGNMENT_CENTER
	move_row.add_theme_constant_override("separation", 8)
	center.add_child(move_row)

	_title_drift_btn = _make_pill_button("DRIFT: 1D THUMB (CAR)", Color("#4e2d20"), Palette.SCRAP)
	_title_drift_btn.pressed.connect(toggle_drift_style)
	move_row.add_child(_title_drift_btn)

	_title_invert_btn = _make_pill_button("INVERT DRIFT: OFF", Color("#3c2823"), Palette.PAPER)
	_title_invert_btn.pressed.connect(toggle_drift_inverted)
	move_row.add_child(_title_invert_btn)

	var move_btn := _make_pill_button("LAYOUT & STICK", Color("#3c2823"), Palette.PAPER)
	move_btn.pressed.connect(begin_layout_edit)
	move_row.add_child(move_btn)

	var stats_btn := _make_pill_button("STATS", Color("#4e2d20"), Palette.SCRAP)
	stats_btn.pressed.connect(open_stats_screen)
	move_row.add_child(stats_btn)


func _build_levelup_screen() -> void:
	_levelup_screen = _make_screen_backdrop()
	_levelup_screen.visible = false
	_root.add_child(_levelup_screen)

	_levelup_margin = MarginContainer.new()
	_levelup_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_levelup_screen.add_child(_levelup_margin)

	var center := VBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 14)
	_levelup_margin.add_child(center)

	var eyebrow := Label.new()
	eyebrow.text = "SCRAP WELDED"
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eyebrow.add_theme_font_size_override("font_size", 13)
	eyebrow.add_theme_color_override("font_color", Palette.CAR_STRIPE_ALT)
	center.add_child(eyebrow)

	_levelup_heading = Label.new()
	_levelup_heading.text = "CHOOSE AN UPGRADE"
	_levelup_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_levelup_heading.add_theme_font_size_override("font_size", 32)
	_levelup_heading.add_theme_color_override("font_color", Palette.PAPER)
	center.add_child(_levelup_heading)

	_cards_container = VBoxContainer.new()
	center.add_child(_cards_container)

	var hint := Label.new()
	hint.text = "TAP A CARD TO BOLT IT ON"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.98, 0.94, 0.87, 0.78))
	center.add_child(hint)


func _build_pause_screen() -> void:
	_pause_screen = _make_screen_backdrop()
	_pause_screen.visible = false
	_root.add_child(_pause_screen)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_pause_screen.add_child(scroll)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 56)
	margin.add_theme_constant_override("margin_bottom", 40)
	scroll.add_child(margin)

	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 14)
	margin.add_child(center)

	var h2 := Label.new()
	h2.text = "PAUSED"
	h2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h2.add_theme_font_size_override("font_size", 46)
	h2.add_theme_color_override("font_color", Palette.PAPER)
	center.add_child(h2)


	# Obtained Upgrades card (hidden when no upgrades obtained yet)
	_pause_loadout_card = PanelContainer.new()
	_pause_loadout_card.visible = false
	_pause_loadout_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lc_st := StyleBoxFlat.new()
	lc_st.bg_color = Color(0.14, 0.095, 0.085, 0.88)
	lc_st.border_width_top = 3
	lc_st.border_color = Palette.SCRAP
	lc_st.set_corner_radius_all(8)
	lc_st.content_margin_left = 14
	lc_st.content_margin_right = 14
	lc_st.content_margin_top = 10
	lc_st.content_margin_bottom = 12
	_pause_loadout_card.add_theme_stylebox_override("panel", lc_st)
	center.add_child(_pause_loadout_card)

	var lc_col := VBoxContainer.new()
	lc_col.add_theme_constant_override("separation", 8)
	_pause_loadout_card.add_child(lc_col)

	var lc_head := Label.new()
	lc_head.text = "UPGRADES"
	lc_head.add_theme_font_size_override("font_size", 12)
	lc_head.add_theme_color_override("font_color", Palette.SCRAP)
	lc_col.add_child(lc_head)

	_loadout_flow = HFlowContainer.new()
	_loadout_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_loadout_flow.add_theme_constant_override("h_separation", 8)
	_loadout_flow.add_theme_constant_override("v_separation", 6)
	lc_col.add_child(_loadout_flow)

	var drift_opt_row := HBoxContainer.new()
	drift_opt_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drift_opt_row.add_theme_constant_override("separation", 10)
	center.add_child(drift_opt_row)

	_pause_drift_btn = _make_pause_button("Drift: 1D Thumb (Car)", Color("#4e2d20"), Palette.SCRAP)
	_pause_drift_btn.pressed.connect(toggle_drift_style)
	drift_opt_row.add_child(_pause_drift_btn)

	_pause_invert_btn = _make_pause_button("Invert Drift: OFF", Color("#3c2823"), Palette.PAPER)
	_pause_invert_btn.pressed.connect(toggle_drift_inverted)
	drift_opt_row.add_child(_pause_invert_btn)

	var tune_row := HBoxContainer.new()
	tune_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tune_row.add_theme_constant_override("separation", 10)
	center.add_child(tune_row)

	_pause_stick_btn = _make_pause_button("Brake Pad: 100%", Color("#3c2823"), Palette.PAPER)
	_pause_stick_btn.pressed.connect(cycle_stick_scale)
	tune_row.add_child(_pause_stick_btn)

	_pause_drift_size_btn = _make_pause_button("Drift Bar: 100%", Color("#3c2823"), Palette.PAPER)
	_pause_drift_size_btn.pressed.connect(cycle_drift_scale)
	tune_row.add_child(_pause_drift_size_btn)

	var layout_row := HBoxContainer.new()
	layout_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout_row.add_theme_constant_override("separation", 10)
	center.add_child(layout_row)

	_pause_buttons_btn = _make_pause_button("Action Buttons: OFF", Color("#3c2823"), Palette.PAPER)
	_pause_buttons_btn.pressed.connect(toggle_action_buttons)
	layout_row.add_child(_pause_buttons_btn)

	var move_btn := _make_pause_button("Layout & Controls", Color("#4e2d20"), Palette.SCRAP)
	move_btn.pressed.connect(begin_layout_edit)
	layout_row.add_child(move_btn)

	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 10)
	center.add_child(row)

	_pause_mute_btn = _make_pause_button("Audio: ON", Color("#3c2823"), Palette.PAPER)
	_pause_mute_btn.pressed.connect(func() -> void: mute_pressed.emit())
	row.add_child(_pause_mute_btn)

	var restart_btn := _make_pause_button("Restart Run", Color("#5a241d"), Palette.PAPER)
	restart_btn.pressed.connect(func() -> void: retry_pressed.emit())
	row.add_child(restart_btn)


func _build_gameover_screen() -> void:
	_gameover_screen = _make_screen_backdrop()
	_gameover_screen.visible = false
	_root.add_child(_gameover_screen)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	_gameover_screen.add_child(margin)

	var center := VBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 18)
	margin.add_child(center)

	var eyebrow := Label.new()
	eyebrow.text = "THE WASTELAND TAKES ITS DUE"
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eyebrow.add_theme_font_size_override("font_size", 13)
	eyebrow.add_theme_color_override("font_color", Palette.CAR_STRIPE_ALT)
	center.add_child(eyebrow)

	var h2 := Label.new()
	h2.text = "WRECKED"
	h2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h2.add_theme_font_size_override("font_size", 54)
	h2.add_theme_color_override("font_color", Palette.PAPER)
	h2.add_theme_color_override("font_shadow_color", Palette.CAR_STRIPE)
	h2.add_theme_constant_override("shadow_offset_x", 3)
	h2.add_theme_constant_override("shadow_offset_y", 3)
	center.add_child(h2)

	var stats_row := HBoxContainer.new()
	stats_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stats_row.add_theme_constant_override("separation", 34)
	center.add_child(stats_row)

	var c1 := _make_result_cell("SURVIVED")
	_gameover_survived = c1["val"]
	stats_row.add_child(c1["root"])

	var c2 := _make_result_cell("WRECKED")
	_gameover_kills = c2["val"]
	stats_row.add_child(c2["root"])

	var c3 := _make_result_cell("LEVEL")
	_gameover_level = c3["val"]
	stats_row.add_child(c3["root"])

	var drift_card := _make_stats_card("THIS RUN · DRIFTS")
	_gameover_drift_grid = drift_card.get_node("VBox/Grid") as GridContainer
	var card_wrap := HBoxContainer.new()
	card_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	card_wrap.add_child(drift_card)
	center.add_child(card_wrap)

	var btn_wrap := HBoxContainer.new()
	btn_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_wrap.add_theme_constant_override("separation", 12)
	center.add_child(btn_wrap)

	_retry_btn = _make_cta_button("ROLL OUT AGAIN")
	_retry_btn.pressed.connect(func() -> void: retry_pressed.emit())
	btn_wrap.add_child(_retry_btn)

	var all_time_btn := _make_pill_button("ALL-TIME STATS", Color("#4e2d20"), Palette.SCRAP)
	all_time_btn.pressed.connect(open_stats_screen)
	btn_wrap.add_child(all_time_btn)


func _build_stats_screen() -> void:
	_stats_screen = _make_screen_backdrop()
	_stats_screen.color = Color(0.168, 0.114, 0.102, 0.94)
	_stats_screen.visible = false
	_root.add_child(_stats_screen)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, 16)
	for side in ["margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 28)
	_stats_screen.add_child(margin)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	margin.add_child(outer)

	var h := Label.new()
	h.text = "ALL-TIME STATS"
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_size_override("font_size", 30)
	h.add_theme_color_override("font_color", Palette.PAPER)
	h.add_theme_color_override("font_shadow_color", Palette.CAR_STRIPE)
	h.add_theme_constant_override("shadow_offset_x", 3)
	h.add_theme_constant_override("shadow_offset_y", 3)
	outer.add_child(h)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)

	var scroll_center := HBoxContainer.new()
	scroll_center.alignment = BoxContainer.ALIGNMENT_CENTER
	scroll_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(scroll_center)

	_stats_body = VBoxContainer.new()
	_stats_body.add_theme_constant_override("separation", 12)
	scroll_center.add_child(_stats_body)

	var btn_wrap := HBoxContainer.new()
	btn_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	outer.add_child(btn_wrap)
	var back := _make_cta_button("BACK")
	back.pressed.connect(func() -> void: _stats_screen.visible = false)
	btn_wrap.add_child(back)


func set_player_stats(stats: PlayerStats) -> void:
	_player_stats = stats


func open_stats_screen() -> void:
	if _player_stats == null or _stats_screen == null:
		return
	for child in _stats_body.get_children():
		child.queue_free()
	var sections := [
		["CAREER", PlayerStats.CAREER],
		["DRIFT RECORDS", PlayerStats.DRIFT_RECORDS],
		["DRIFT TOTALS", PlayerStats.DRIFT_TOTALS],
	]
	for section in sections:
		var card := _make_stats_card(section[0])
		var grid := card.get_node("VBox/Grid") as GridContainer
		for def in section[1]:
			_add_stats_row(grid, def[1], _stat_text(_player_stats.all_time[def[0]], def[3]), false)
		_stats_body.add_child(card)
	_stats_screen.visible = true


func _stat_text(v: float, fmt: String) -> String:
	return "—" if v <= 0.0 else PlayerStats.format_value(v, fmt)


static func _make_stats_card(heading: String) -> PanelContainer:
	var card := _make_control_card(heading, [])
	card.custom_minimum_size = Vector2(320.0, 0.0)
	var grid := card.get_node("VBox/Grid") as GridContainer
	grid.columns = 3
	return card


static func _add_stats_row(grid: GridContainer, label: String, value: String, is_new: bool) -> void:
	var k := Label.new()
	k.text = label
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	k.add_theme_font_size_override("font_size", 12)
	k.add_theme_color_override("font_color", Palette.PAPER)
	grid.add_child(k)

	var v := Label.new()
	v.text = value
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_theme_font_size_override("font_size", 12)
	v.add_theme_color_override("font_color", Palette.SCRAP if is_new else Color(0.98, 0.94, 0.87, 0.86))
	grid.add_child(v)

	var tag := Label.new()
	tag.text = "NEW BEST" if is_new else ""
	tag.custom_minimum_size = Vector2(58.0, 0.0)
	tag.add_theme_font_size_override("font_size", 9)
	tag.add_theme_color_override("font_color", Palette.CAR_STRIPE_ALT)
	grid.add_child(tag)


func _add_threat_marker() -> ThreatMarker:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.visible = false
	_threats_layer.add_child(root)

	var arrow := ThreatArrow.new()
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(arrow)

	var tag := PanelContainer.new()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.168, 0.114, 0.102, 0.84)
	st.border_width_bottom = 3
	st.border_color = Palette.SCRAP
	st.set_corner_radius_all(3)
	st.content_margin_left = 7
	st.content_margin_right = 7
	st.content_margin_top = 3
	st.content_margin_bottom = 3
	tag.add_theme_stylebox_override("panel", st)
	root.add_child(tag)

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 1)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_child(col)

	var name_lbl := Label.new()
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.add_theme_font_size_override("font_size", 10)
	name_lbl.add_theme_color_override("font_color", Palette.SCRAP)
	col.add_child(name_lbl)

	var det_lbl := Label.new()
	det_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	det_lbl.add_theme_font_size_override("font_size", 13)
	det_lbl.add_theme_color_override("font_color", Palette.PAPER)
	col.add_child(det_lbl)

	var m := ThreatMarker.new()
	m.root = root
	m.arrow = arrow
	m.tag = tag
	m.name_label = name_lbl
	m.detail_label = det_lbl
	m.tag_style = st
	return m


static func _format_time(seconds: float) -> String:
	var whole := int(floor(seconds))
	return "%02d:%02d" % [whole / 60, whole % 60]


static func _make_screen_backdrop() -> Control:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.168, 0.114, 0.102, 0.80)
	return bg


static func _make_caption(txt: String) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 10)
	l.add_theme_color_override("font_color", Color(0.98, 0.94, 0.87, 0.84))
	l.add_theme_color_override("font_shadow_color", Color(0.17, 0.11, 0.1, 0.55))
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l


static func _make_big_stat(txt: String, sz: int) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", Palette.PAPER)
	l.add_theme_color_override("font_shadow_color", Color(0.17, 0.11, 0.1, 0.6))
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l


static func _make_bar(height: float, fill_col: Color) -> Dictionary:
	var root := ColorRect.new()
	root.custom_minimum_size = Vector2(0.0, height)
	root.color = Color(0.168, 0.114, 0.102, 0.74)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var fill := ColorRect.new()
	fill.anchor_left = 0.0
	fill.anchor_top = 0.0
	fill.anchor_bottom = 1.0
	fill.anchor_right = 1.0
	fill.color = fill_col
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fill)

	var lbl := Label.new()
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.offset_left = 6.0
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_color_override("font_color", Palette.PAPER)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(lbl)

	return { "root": root, "fill": fill, "label": lbl }


static func _make_control_card(heading: String, rows: Array) -> PanelContainer:
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.168, 0.114, 0.102, 0.84)
	st.border_width_top = 3
	st.border_color = Palette.SCRAP
	st.set_corner_radius_all(6)
	st.content_margin_left = 18
	st.content_margin_right = 18
	st.content_margin_top = 12
	st.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", st)

	var vbox := VBoxContainer.new()
	vbox.name = "VBox"
	vbox.add_theme_constant_override("separation", 7)
	panel.add_child(vbox)

	var h := Label.new()
	h.text = heading
	h.add_theme_font_size_override("font_size", 12)
	h.add_theme_color_override("font_color", Palette.SCRAP)
	vbox.add_child(h)

	var grid := GridContainer.new()
	grid.name = "Grid"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 5)
	vbox.add_child(grid)

	for pair in rows:
		var k := Label.new()
		k.text = pair[0]
		k.add_theme_font_size_override("font_size", 11)
		k.add_theme_color_override("font_color", Palette.PAPER)
		grid.add_child(k)

		var v := Label.new()
		v.text = pair[1]
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_theme_font_size_override("font_size", 11)
		v.add_theme_color_override("font_color", Color(0.98, 0.94, 0.87, 0.82))
		grid.add_child(v)

	return panel


static func _make_result_cell(caption: String) -> Dictionary:
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 2)

	var cap := Label.new()
	cap.text = caption
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_theme_font_size_override("font_size", 12)
	cap.add_theme_color_override("font_color", Palette.CAR_STRIPE_ALT)
	col.add_child(cap)

	var val := Label.new()
	val.text = "0"
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val.add_theme_font_size_override("font_size", 34)
	val.add_theme_color_override("font_color", Palette.PAPER)
	col.add_child(val)
	return { "root": col, "val": val }


static func _make_cta_button(label: String) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 17)
	btn.add_theme_color_override("font_color", Palette.INK)
	btn.add_theme_color_override("font_hover_color", Palette.INK)
	btn.add_theme_color_override("font_pressed_color", Palette.INK)
	var st := StyleBoxFlat.new()
	st.bg_color = Palette.SCRAP
	st.set_corner_radius_all(8)
	st.content_margin_left = 34
	st.content_margin_right = 34
	st.content_margin_top = 15
	st.content_margin_bottom = 15
	btn.add_theme_stylebox_override("normal", st)
	var hov: StyleBoxFlat = st.duplicate()
	hov.bg_color = Palette.PAPER
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", hov)
	return btn


static func _make_pill_button(label: String, bg: Color, fg: Color) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 11)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.bg_color.a = 0.86
	style.set_corner_radius_all(6)
	style.content_margin_left = 9
	style.content_margin_right = 9
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	btn.add_theme_stylebox_override("normal", style)
	var pressed: StyleBoxFlat = style.duplicate()
	pressed.bg_color = bg.lightened(0.18)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("hover", pressed)
	return btn


static func _make_pause_button(label: String, bg: Color, fg: Color) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(0.0, 50.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 15)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.bg_color.a = 0.92
	style.set_corner_radius_all(10)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	btn.add_theme_stylebox_override("normal", style)
	var pressed: StyleBoxFlat = style.duplicate()
	pressed.bg_color = bg.lightened(0.18)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("hover", pressed)
	return btn
