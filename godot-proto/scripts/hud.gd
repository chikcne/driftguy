class_name GameHud
extends CanvasLayer

# Portrait Driftguy HUD & screens with TWO control schemes and moveable bridged buttons:
# 1) SCHEME_STICK ("stick"): Twin-stick style portrait — Floating 360° Analog Joystick
#    (direction = aim-to-drift, pull distance = analog gas, lift = coast) + right-thumb buttons.
#    Handbrake is purely a button (no auto-handbrake on sharp turns).
# 2) SCHEME_GYRO ("gyro"): Exact original Gyro mode (pre-world-rotate, 75% counter-rotation,
#    swipe-up ThrottlePad, tilt zoom comp, Gyro tuning drawer, horizon bar, counter-rotated level-up).
#
# Action buttons (shared across both schemes, all moveable via "Move Buttons" setting):
# - DRIFT (Handbrake) & NITRO are linked by a live automatic Connecting Bridge so tapping
#   the bridge presses BOTH at once, and sliding your thumb seamlessly glides DRIFT <-> BOTH <-> NITRO.
# - BACK DASH and BRAKE are separate moveable buttons.

signal start_pressed
signal retry_pressed
signal pause_pressed
signal resume_pressed
signal mute_pressed
signal recenter_pressed
signal control_scheme_changed(scheme: String)
signal upgrade_picked(upgrade: Upgrades.UpgradeDef)
signal throttle_stop_reached

const SCHEME_STICK := "stick"
const SCHEME_GYRO := "gyro"

const LAYOUT_SAVE_PATH := "user://button_layout.cfg"
const TOP_SAFE_INSET := 52.0
const BOTTOM_SAFE_INSET := 30.0
const THREAT_SIDE_MARGIN := 52.0
const THREAT_TOP_MARGIN := 126.0
const THREAT_BOTTOM_MARGIN := 142.0
const THREAT_TAG_OFFSET := 46.0
const ENEMY_EDGE_SIDE_MARGIN := 20.0
const ENEMY_EDGE_TOP_MARGIN := 66.0
const ENEMY_EDGE_BOTTOM_MARGIN := 52.0
const INDICATOR_MAX_RANGE := 185.0
const INDICATOR_CLOSE_RANGE := 30.0
const INDICATOR_CLUSTER_ANGLE := 0.22
const INDICATOR_MAX_COUNT := 16
const INDICATOR_ONSCREEN_PAD := 14.0
const GROUND_FORESHORTENING := 0.8
const NITRO_BURN_COLOR := Color("#e0f7ff")
const RUSH_SPEED_COLOR := Color("#c9efff")

const LOCK_MODES := [1.0, 0.75, 0.5, 0.0]
const LOCK_LABELS := ["LOCK 100%", "LOCK 75%", "HALF 50%", "OFF 0%"]
const LEVELUP_SCREEN_MARGIN := 16.0
const TILT_ANGLES := [25.0, 38.0, 50.0, 65.0]
const FUSION_VALUES := [0.015, 0.035, 0.08, 0.0]
const FUSION_LABELS := ["SNAPPY", "BALANCED", "FIRM", "PURE GYRO"]

var control_scheme := SCHEME_STICK
var zoom_compensation := true
var show_horizon := false
var touch_nitro_queued := false

var _stabilizer: GyroStabilizer
var _root: Control
var _current_phase := "title"
var _editing_layout := false
var _edit_return_phase := "paused"

# Overlays
var _hit_rect: ColorRect
var _hit_mat: ShaderMaterial
var _hit_flash := 0.0
var _rush_rect: ColorRect
var _rush_mat: ShaderMaterial
var _rush_kick := 0.0

# Gameplay HUD container
var _hud_layer: Control
var _touch_layer: TouchControlsLayer
var _xp_fill: ColorRect
var _level_label: Label
var _timer_label: Label
var _kills_label: Label
var _speed_label: Label
var _hull_fill: ColorRect
var _hull_label: Label
var _smoke_fill: ColorRect
var _nitro_fill: ColorRect
var _nitro_tanks_box: HBoxContainer
var _nitro_pips: Array[ColorRect] = []
var _mute_btn: Button
var _scheme_btn: Button
var _gyro_drawer_btn: Button
var _hint_label: Label
var _hint_timer := 0.0
var _loadout_flow: HFlowContainer
var _enemy_arrows: Control
var _arrow_pool: Array[IndicatorArrow] = []
var _arrows_used := 0
var _arrows_shown := 0

# Layout edit overlay banner
var _layout_edit_bar: PanelContainer

# Horizon bar (Gyro verification tool)
var _horizon_anchor: Control
var _horizon_pivot: Control
var _horizon_angle_label: Label

# Original Gyro tuning drawer
var _tuning_panel: PanelContainer
var _telemetry_label: Label
var _lock_btn: Button
var _tilt_btn: Button
var _fusion_btn: Button
var _zoom_btn: Button
var _horizon_btn: Button
var _invert_btn: Button
var _lock_idx := 1 # 0.75 default
var _tilt_idx := 1 # 38 deg default
var _fusion_idx := 1 # 0.035 default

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
var _threats_layer: Control
var _threat_markers: Array[ThreatMarker] = []

# Screens
var _title_screen: Control
var _title_btn: Button
var _title_stick_btn: Button
var _title_gyro_btn: Button
var _title_guide_heading: Label
var _title_guide_rows: GridContainer
var _levelup_screen: Control
var _levelup_box: VBoxContainer
var _cards_col: VBoxContainer
var _pause_screen: Control
var _pause_mute_btn: Button
var _pause_scheme_btn: Button
var _pause_zero_btn: Button
var _gameover_screen: Control
var _gameover_survived: Label
var _gameover_kills: Label
var _gameover_level: Label
var _retry_btn: Button

var _choices: Array[Upgrades.UpgradeDef] = []
var _card_buttons: Array[Button] = []
var _selected_card := 0
var _pulse_clock := 0.0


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


class TouchControlsLayer:
	extends Control
	# Unified multi-touch router so left-thumb steering/throttle and right-thumb
	# bridged DRIFT <-> NITRO / BACK DASH / BRAKE never steal each other's fingers.
	# Also implements live drag-to-reposition Layout Edit mode where DRIFT and NITRO
	# stay automatically connected by a dynamic dual-press connecting bridge.

	signal nitro_triggered
	signal throttle_end_stop_reached

	const NO_FINGER := -1
	const MM_PER_INCH := 25.4
	const FALLBACK_SCREEN_WIDTH_MM := 68.0
	const FALLBACK_SCREEN_HEIGHT_MM := 147.0
	const TOP_IGNORE_Y := 142.0

	# Moveable button radii & connecting bridge geometry
	const COMBO_RADIUS := 46.0
	const AUX_RADIUS := 39.0
	const BRIDGE_HALF_WIDTH := 25.0
	const HIT_PAD := 8.0

	# Floating 360° stick constants (Twin-Stick mode)
	const STICK_RADIUS_MM := 17.5
	const STICK_DEADZONE_MM := 2.2

	# Original swipe-up ThrottlePad constants (Gyro mode)
	const THROTTLE_FORWARD_MM := 18.0
	const THROTTLE_DEAD_MM := 2.0
	const THROTTLE_MAX_AXIS_RAD := PI * 0.25
	const THROTTLE_MIN_FRAC := 0.08
	const THROTTLE_MAX_FRAC := 0.24
	const END_STOP_REARM := 0.9

	const DEFAULT_NORM := {
		"drift": Vector2(0.72, 0.895),
		"nitro": Vector2(0.875, 0.840),
		"dash": Vector2(0.72, 0.805),
		"brake": Vector2(0.875, 0.935),
	}

	var scheme := SCHEME_STICK
	var edit_mode := false

	# Live outputs read by main.gd
	var stick_active := false
	var stick_dir := Vector2.ZERO
	var stick_magnitude := 0.0
	var gyro_throttle := 0.0
	var handbrake_held := false
	var brake_held := false
	var dash_held := false
	var bridge_active := false
	var nitro_held := false

	# Visual state updated from HUD
	var _nitro_tanks := 2
	var _nitro_burning := false
	var _dash_cd_frac := 0.0
	var _dash_cooling := false
	var _dash_active := false
	var _dash_text_sub := ""
	var _shown_throttle := 0.0
	var _shown_braking := false

	# Persisted normalized positions (0..1 of viewport size)
	var _layout_norm: Dictionary = {}

	# Per-finger ownership: finger_idx -> "stick" | "throttle" | "combo" | "dash" | "brake" | "edit"
	var _finger_owner: Dictionary = {}
	# Per-combo-finger zone: finger_idx -> "drift" | "nitro" | "both"
	var _combo_zone: Dictionary = {}

	# Stick state
	var _stick_finger := NO_FINGER
	var _stick_origin := Vector2.ZERO
	var _stick_knob := Vector2.ZERO
	var _stick_radius := 96.0
	var _stick_deadzone := 12.0

	# Gyro swipe-up ThrottlePad state (exact original behavior)
	var _throttle_finger := NO_FINGER
	var _throttle_origin := Vector2.ZERO
	var _throttle_axis := Vector2.UP
	var _throttle_axis_locked := false
	var _throttle_pull := 0.0
	var _throttle_travel := 120.0
	var _throttle_dead := 12.0
	var _throttle_end_armed := true

	# Layout editor drag state
	var _edit_finger := NO_FINGER
	var _edit_key := ""
	var _edit_grab_offset := Vector2.ZERO

	func _init() -> void:
		reset_layout(false)
		load_layout()

	func set_scheme(new_scheme: String) -> void:
		if scheme == new_scheme:
			return
		scheme = new_scheme
		release_all()

	func set_edit_mode(enabled: bool) -> void:
		edit_mode = enabled
		release_all()
		queue_redraw()

	func reset_layout(save_now: bool = true) -> void:
		_layout_norm = {
			"drift": DEFAULT_NORM["drift"],
			"nitro": DEFAULT_NORM["nitro"],
			"dash": DEFAULT_NORM["dash"],
			"brake": DEFAULT_NORM["brake"],
		}
		if save_now:
			save_layout()
		queue_redraw()

	func save_layout() -> void:
		var cfg := ConfigFile.new()
		for k: String in ["drift", "nitro", "dash", "brake"]:
			cfg.set_value("buttons", k, _layout_norm[k])
		cfg.save(LAYOUT_SAVE_PATH)

	func load_layout() -> void:
		var cfg := ConfigFile.new()
		if cfg.load(LAYOUT_SAVE_PATH) != OK:
			return
		for k: String in ["drift", "nitro", "dash", "brake"]:
			var v: Variant = cfg.get_value("buttons", k, DEFAULT_NORM[k])
			if v is Vector2:
				_layout_norm[k] = Vector2(clampf(v.x, 0.08, 0.92), clampf(v.y, 0.16, 0.96))

	func set_stick_feedback(throttle_level: float, braking: bool) -> void:
		var t := clampf(throttle_level, 0.0, 1.0)
		if absf(t - _shown_throttle) > 0.02 or _shown_braking != braking:
			_shown_throttle = t
			_shown_braking = braking
			if _stick_finger != NO_FINGER:
				queue_redraw()

	func set_nitro_visual(tanks: int, burning: bool) -> void:
		if tanks != _nitro_tanks or burning != _nitro_burning:
			_nitro_tanks = tanks
			_nitro_burning = burning
			queue_redraw()

	func set_dash_visual(cooldown: float, max_cooldown: float, dashing: bool) -> void:
		var cooling := not dashing and cooldown > 0.0
		var frac := 1.0 - clampf(cooldown / maxf(0.01, max_cooldown), 0.0, 1.0) if cooling else 0.0
		var sub := "%.1fs" % (float(int(ceil(cooldown * 10.0))) * 0.1) if cooling else ""
		if cooling != _dash_cooling or dashing != _dash_active or absf(frac - _dash_cd_frac) > 0.02 or sub != _dash_text_sub:
			_dash_cooling = cooling
			_dash_active = dashing
			_dash_cd_frac = frac
			_dash_text_sub = sub
			queue_redraw()

	func _btn_radius(key: String) -> float:
		return COMBO_RADIUS if (key == "drift" or key == "nitro") else AUX_RADIUS

	func get_button_center(key: String) -> Vector2:
		var vp := size
		if vp.x < 10.0 or vp.y < 10.0:
			vp = Vector2(590.0, 1278.0)
		var n: Vector2 = _layout_norm.get(key, DEFAULT_NORM[key])
		var r := _btn_radius(key)
		return Vector2(
			clampf(n.x * vp.x, r + 12.0, vp.x - r - 12.0),
			clampf(n.y * vp.y, TOP_IGNORE_Y + r, vp.y - BOTTOM_SAFE_INSET - r),
		)

	func set_button_center(key: String, px: Vector2) -> void:
		var vp := size
		if vp.x < 10.0 or vp.y < 10.0:
			vp = Vector2(590.0, 1278.0)
		var r := _btn_radius(key)
		var clamped := Vector2(
			clampf(px.x, r + 12.0, vp.x - r - 12.0),
			clampf(px.y, TOP_IGNORE_Y + r, vp.y - BOTTOM_SAFE_INSET - r),
		)
		_layout_norm[key] = Vector2(clamped.x / vp.x, clamped.y / vp.y)
		queue_redraw()

	func release_all() -> void:
		_finger_owner.clear()
		_combo_zone.clear()
		_stick_finger = NO_FINGER
		stick_active = false
		stick_dir = Vector2.ZERO
		stick_magnitude = 0.0
		_stick_knob = Vector2.ZERO
		_throttle_finger = NO_FINGER
		_throttle_axis = Vector2.UP
		_throttle_axis_locked = false
		_throttle_pull = 0.0
		gyro_throttle = 0.0
		_edit_finger = NO_FINGER
		_edit_key = ""
		handbrake_held = false
		brake_held = false
		dash_held = false
		bridge_active = false
		nitro_held = false
		queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
			release_all()

	func _hits_combo(pos: Vector2) -> bool:
		var a := get_button_center("drift")
		var b := get_button_center("nitro")
		if pos.distance_to(a) <= COMBO_RADIUS + HIT_PAD or pos.distance_to(b) <= COMBO_RADIUS + HIT_PAD:
			return true
		var ab := b - a
		var len_sq := ab.length_squared()
		if len_sq < 4.0:
			return false
		var t := clampf((pos - a).dot(ab) / len_sq, 0.0, 1.0)
		var closest := a + ab * t
		return pos.distance_to(closest) <= BRIDGE_HALF_WIDTH + HIT_PAD

	func _classify_combo_zone(pos: Vector2) -> String:
		var a := get_button_center("drift")
		var b := get_button_center("nitro")
		var ab := b - a
		var dist := ab.length()
		var da := pos.distance_to(a)
		var db := pos.distance_to(b)
		if dist <= COMBO_RADIUS * 1.35:
			if da <= COMBO_RADIUS and db <= COMBO_RADIUS:
				return "both"
			return "drift" if da <= db else "nitro"
		var inner_r := minf(COMBO_RADIUS * 0.78, dist * 0.34)
		if da <= inner_r:
			return "drift"
		if db <= inner_r:
			return "nitro"
		return "both"

	func _hit_edit_button(pos: Vector2) -> String:
		var best := ""
		var best_dist := INF
		for k: String in ["drift", "nitro", "dash", "brake"]:
			var c := get_button_center(k)
			var r := _btn_radius(k) + 12.0
			var d := pos.distance_to(c)
			if d <= r and d < best_dist:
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
			var hit := _hit_edit_button(touch.position)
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
		# 1. Connected DRIFT <-> BRIDGE <-> NITRO combo region
		if _hits_combo(pos):
			_finger_owner[idx] = "combo"
			var zone := _classify_combo_zone(pos)
			_combo_zone[idx] = zone
			if zone == "nitro" or zone == "both":
				nitro_triggered.emit()
			_recompute_buttons()
			return

		# 2. Separate BACK DASH button
		if pos.distance_to(get_button_center("dash")) <= AUX_RADIUS + HIT_PAD:
			_finger_owner[idx] = "dash"
			_recompute_buttons()
			return

		# 3. Separate BRAKE button
		if pos.distance_to(get_button_center("brake")) <= AUX_RADIUS + HIT_PAD:
			_finger_owner[idx] = "brake"
			_recompute_buttons()
			return

		# 4. Open playfield: Floating 360° Stick (Twin-Stick) OR Swipe-Up ThrottlePad (Gyro)
		if pos.y < TOP_IGNORE_Y:
			return
		if scheme == SCHEME_STICK:
			if _stick_finger == NO_FINGER:
				_finger_owner[idx] = "stick"
				_grab_stick(idx, pos)
		else:
			if _throttle_finger == NO_FINGER:
				_finger_owner[idx] = "throttle"
				_grab_throttle(idx, pos)

	func _handle_play_drag(idx: int, pos: Vector2) -> void:
		var owner: String = str(_finger_owner.get(idx, ""))
		match owner:
			"combo":
				var prev_zone: String = str(_combo_zone.get(idx, ""))
				var next_zone := _classify_combo_zone(pos)
				if next_zone != prev_zone:
					_combo_zone[idx] = next_zone
					var was_nitro := prev_zone == "nitro" or prev_zone == "both"
					var is_nitro := next_zone == "nitro" or next_zone == "both"
					if is_nitro and not was_nitro:
						nitro_triggered.emit()
					_recompute_buttons()
			"stick":
				_follow_stick(pos)
			"throttle":
				_follow_throttle(pos)
			"":
				if pos.y >= TOP_IGNORE_Y:
					if scheme == SCHEME_STICK and _stick_finger == NO_FINGER:
						_finger_owner[idx] = "stick"
						_grab_stick(idx, pos)
					elif scheme == SCHEME_GYRO and _throttle_finger == NO_FINGER:
						_finger_owner[idx] = "throttle"
						_grab_throttle(idx, pos)

	func _handle_play_release(idx: int) -> void:
		var owner: String = str(_finger_owner.get(idx, ""))
		_finger_owner.erase(idx)
		match owner:
			"combo":
				_combo_zone.erase(idx)
				_recompute_buttons()
			"dash", "brake":
				_recompute_buttons()
			"stick":
				if idx == _stick_finger:
					_stick_finger = NO_FINGER
					stick_active = false
					stick_dir = Vector2.ZERO
					stick_magnitude = 0.0
					_stick_knob = Vector2.ZERO
					queue_redraw()
			"throttle":
				if idx == _throttle_finger:
					_throttle_finger = NO_FINGER
					_throttle_axis = Vector2.UP
					_throttle_axis_locked = false
					_throttle_pull = 0.0
					_set_gyro_throttle(0.0)

	func _recompute_buttons() -> void:
		var hb := false
		var ni := false
		var br := false
		var dsh := false
		var bdg := false
		for zone in _combo_zone.values():
			match str(zone):
				"drift":
					hb = true
				"nitro":
					ni = true
				"both":
					hb = true
					ni = true
					bdg = true
		for owner in _finger_owner.values():
			match str(owner):
				"brake":
					br = true
				"dash":
					dsh = true
		handbrake_held = hb
		nitro_held = ni
		bridge_active = bdg
		brake_held = br
		dash_held = dsh
		queue_redraw()

	func _grab_stick(finger: int, at: Vector2) -> void:
		var upm := _units_per_mm_x()
		_stick_radius = clampf(STICK_RADIUS_MM * upm, size.x * 0.13, size.x * 0.24)
		_stick_deadzone = minf(STICK_DEADZONE_MM * upm, _stick_radius * 0.20)
		_stick_finger = finger
		stick_active = true
		_stick_origin = at
		_stick_knob = Vector2.ZERO
		stick_dir = Vector2.ZERO
		stick_magnitude = 0.0
		queue_redraw()

	func _follow_stick(pos: Vector2) -> void:
		var delta := pos - _stick_origin
		var dist := delta.length()
		if dist > _stick_radius:
			var dir := delta / dist
			_stick_origin = pos - dir * _stick_radius
			delta = dir * _stick_radius
			dist = _stick_radius
		_stick_knob = delta
		stick_magnitude = clampf((dist - _stick_deadzone) / maxf(1.0, _stick_radius - _stick_deadzone), 0.0, 1.0)
		stick_dir = delta / dist if dist > 0.5 else Vector2.ZERO
		queue_redraw()

	func _grab_throttle(finger: int, at: Vector2) -> void:
		var upm := _units_per_mm_y()
		var shortest := size.y * THROTTLE_MIN_FRAC
		var longest := size.y * THROTTLE_MAX_FRAC
		_throttle_finger = finger
		_throttle_origin = at
		_throttle_axis = Vector2.UP
		_throttle_axis_locked = false
		_throttle_pull = 0.0
		_throttle_travel = clampf(THROTTLE_FORWARD_MM * upm, shortest, longest)
		_throttle_dead = minf(THROTTLE_DEAD_MM * upm, shortest * 0.5)
		_set_gyro_throttle(0.0)

	func _follow_throttle(pos: Vector2) -> void:
		var delta := pos - _throttle_origin
		if not _throttle_axis_locked and delta.y < -_throttle_dead * 0.25:
			var angle := clampf(atan2(delta.x, -delta.y), -THROTTLE_MAX_AXIS_RAD, THROTTLE_MAX_AXIS_RAD)
			var candidate := Vector2(sin(angle), -cos(angle))
			if delta.dot(candidate) > _throttle_dead:
				_throttle_axis = candidate
				_throttle_axis_locked = true
		var pull := delta.dot(_throttle_axis)
		if pull > _throttle_travel:
			_throttle_origin += _throttle_axis * (pull - _throttle_travel)
			pull = _throttle_travel
		elif pull < 0.0:
			_throttle_origin += _throttle_axis * pull
			pull = 0.0
		_throttle_pull = pull
		var level := clampf((pull - _throttle_dead) / maxf(1.0, _throttle_travel - _throttle_dead), 0.0, 1.0)
		_set_gyro_throttle(level)

	func _set_gyro_throttle(value: float) -> void:
		gyro_throttle = value
		if value < END_STOP_REARM:
			_throttle_end_armed = true
		elif value >= 1.0 and _throttle_end_armed:
			_throttle_end_armed = false
			throttle_end_stop_reached.emit()
		queue_redraw()

	func _units_per_mm_x() -> float:
		var ppu := get_viewport().get_final_transform().get_scale().x
		var dpi := DisplayServer.screen_get_dpi(DisplayServer.window_get_current_screen())
		if ppu <= 0.0 or dpi <= 0:
			return maxf(1.0, size.x) / FALLBACK_SCREEN_WIDTH_MM
		return float(dpi) / MM_PER_INCH / ppu

	func _units_per_mm_y() -> float:
		var ppu := get_viewport().get_final_transform().get_scale().y
		var dpi := DisplayServer.screen_get_dpi(DisplayServer.window_get_current_screen())
		if ppu <= 0.0 or dpi <= 0:
			return maxf(1.0, size.y) / FALLBACK_SCREEN_HEIGHT_MM
		return float(dpi) / MM_PER_INCH / ppu

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		# 1. Floating 360° stick (Twin-Stick mode) or Swipe-Up ThrottlePad (Gyro mode)
		if not edit_mode:
			if scheme == SCHEME_STICK and _stick_finger != NO_FINGER:
				_draw_stick()
			elif scheme == SCHEME_GYRO and _throttle_finger != NO_FINGER:
				_draw_throttle_pad()

		# 2. Connecting Bridge between DRIFT and NITRO (auto-updates whenever either moves!)
		var drift_c := get_button_center("drift")
		var nitro_c := get_button_center("nitro")
		_draw_combo_bridge(font, drift_c, nitro_c)

		# 3. DRIFT (Handbrake) button
		var drift_bg := Color(0.95, 0.34, 0.22, 0.96) if handbrake_held else Color(0.76, 0.23, 0.16, 0.84)
		var drift_fg := Palette.INK if handbrake_held else Palette.PAPER
		_draw_round_button(font, drift_c, COMBO_RADIUS, drift_bg, drift_fg, "DRIFT", "HB", handbrake_held, edit_mode and _edit_key == "drift")

		# 4. NITRO button
		var nitro_lit := nitro_held or _nitro_burning
		var nitro_bg := Color(0.35, 0.80, 0.98, 0.96) if nitro_lit else (Color(0.12, 0.35, 0.52, 0.86) if _nitro_tanks > 0 else Color(0.14, 0.19, 0.23, 0.62))
		var nitro_fg := Palette.INK if nitro_lit else (Color("#d6f3ff") if _nitro_tanks > 0 else Color(0.76, 0.82, 0.86, 0.68))
		var nitro_sub := "BURN!" if _nitro_burning else ("[%d]" % _nitro_tanks)
		_draw_round_button(font, nitro_c, COMBO_RADIUS, nitro_bg, nitro_fg, "NITRO", nitro_sub, nitro_lit, edit_mode and _edit_key == "nitro")

		# 5. Separate BACK DASH button (with cooldown fill ring)
		var dash_c := get_button_center("dash")
		var dash_bg := Color(0.86, 0.54, 0.20, 0.95) if (dash_held or _dash_active) else (Color(0.32, 0.24, 0.18, 0.68) if _dash_cooling else Color(0.62, 0.36, 0.12, 0.86))
		var dash_fg := Palette.INK if (dash_held or _dash_active) else Color("#ffecd0")
		var dash_sub := _dash_text_sub if _dash_cooling else ("GO!" if _dash_active else "DASH")
		_draw_round_button(font, dash_c, AUX_RADIUS, dash_bg, dash_fg, "BACK", dash_sub, dash_held or _dash_active, edit_mode and _edit_key == "dash")
		if _dash_cooling:
			draw_arc(dash_c, AUX_RADIUS - 3.0, -PI * 0.5, -PI * 0.5 + TAU * _dash_cd_frac, 36, Palette.SCRAP, 4.0, true)

		# 6. Separate BRAKE button
		var brake_c := get_button_center("brake")
		var brake_bg := Color(0.56, 0.28, 0.24, 0.94) if brake_held else Color(0.22, 0.15, 0.14, 0.84)
		_draw_round_button(font, brake_c, AUX_RADIUS, brake_bg, Palette.PAPER, "BRAKE", "", brake_held, edit_mode and _edit_key == "brake")

	func _draw_stick() -> void:
		var gas_col := Palette.REPAIR if _shown_throttle >= 0.92 else Palette.SCRAP
		var accent := Color(0.55, 0.72, 0.84, 0.94) if _shown_braking else gas_col
		draw_circle(_stick_origin, _stick_radius, Color(0.168, 0.114, 0.102, 0.26))
		draw_arc(_stick_origin, _stick_radius * 0.55, 0.0, TAU, 36, Color(0.984, 0.945, 0.875, 0.14), 1.5, true)
		draw_arc(_stick_origin, _stick_radius, 0.0, TAU, 48, Color(0.984, 0.945, 0.875, 0.28), 3.0, true)
		if _shown_throttle > 0.02:
			draw_arc(_stick_origin, _stick_radius, -PI * 0.5, -PI * 0.5 + TAU * _shown_throttle, 48, accent, 4.5, true)
		draw_circle(_stick_origin, 5.0, Color(0.984, 0.945, 0.875, 0.30))
		var knob := _stick_origin + _stick_knob
		if stick_magnitude > 0.02:
			draw_line(_stick_origin, knob, accent, 5.5, true)
		var knob_col := accent if (_shown_braking or _shown_throttle > 0.05) else Color(0.984, 0.945, 0.875, 0.92)
		draw_circle(knob, 25.0, knob_col)
		draw_arc(knob, 25.0, 0.0, TAU, 32, Palette.INK, 2.5, true)

	func _draw_throttle_pad() -> void:
		var top := _throttle_origin + _throttle_axis * _throttle_travel
		var knob := _throttle_origin + _throttle_axis * _throttle_pull
		var ends := Vector2(-_throttle_axis.y, _throttle_axis.x) * 14.0
		var track := Color(0.984, 0.945, 0.875, 0.34)
		draw_line(top, _throttle_origin, track, 6.0, true)
		draw_line(top - ends, top + ends, track, 6.0, true)
		draw_line(_throttle_origin - ends, _throttle_origin + ends, track, 6.0, true)
		if gyro_throttle > 0.0:
			draw_line(_throttle_origin, knob, Palette.REPAIR, 6.0, true)
		draw_circle(knob, 22.0, Color(0.984, 0.945, 0.875, 0.9) if gyro_throttle <= 0.0 else Palette.REPAIR)
		draw_arc(knob, 22.0, 0.0, TAU, 32, Palette.INK, 2.0, true)

	func _draw_combo_bridge(font: Font, a: Vector2, b: Vector2) -> void:
		var ab := b - a
		var dist := ab.length()
		if dist < 4.0:
			return
		var u := ab / dist
		var n := Vector2(-u.y, u.x)
		var hw := BRIDGE_HALF_WIDTH
		var poly := PackedVector2Array([
			a + n * hw,
			b + n * hw,
			b - n * hw,
			a - n * hw,
		])
		var fill_col := Color(0.98, 0.80, 0.34, 0.92) if bridge_active else (Color(0.88, 0.66, 0.28, 0.56) if edit_mode else Color(0.34, 0.24, 0.24, 0.72))
		var edge_col := Color(1.0, 0.96, 0.84, 0.96) if bridge_active else Color(0.984, 0.945, 0.875, 0.45)
		draw_colored_polygon(poly, fill_col)
		draw_line(a + n * hw, b + n * hw, edge_col, 2.5, true)
		draw_line(a - n * hw, b - n * hw, edge_col, 2.5, true)
		var mid := (a + b) * 0.5
		var badge_r := 14.0 if bridge_active else 12.0
		draw_circle(mid, badge_r, Palette.SCRAP if bridge_active else Color(0.18, 0.13, 0.12, 0.88))
		draw_arc(mid, badge_r, 0.0, TAU, 24, edge_col, 2.0, true)
		var plus_col := Palette.INK if bridge_active else Palette.SCRAP
		var sz := font.get_string_size("+", HORIZONTAL_ALIGNMENT_CENTER, -1, 16)
		draw_string(font, Vector2(mid.x - sz.x * 0.5, mid.y + 5.5), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, plus_col)

	func _draw_round_button(font: Font, center: Vector2, radius: float, bg: Color, fg: Color, title_txt: String, sub_txt: String, lit: bool, selected_edit: bool) -> void:
		draw_circle(center, radius, bg)
		var border_col := Palette.SCRAP if selected_edit else (Color(1.0, 0.98, 0.92, 0.95) if lit else Color(fg.r, fg.g, fg.b, 0.42))
		draw_arc(center, radius, 0.0, TAU, 40, border_col, 3.5 if (lit or selected_edit) else 2.0, true)
		if edit_mode:
			draw_arc(center, radius + 6.0, 0.0, TAU, 32, Palette.SCRAP if selected_edit else Color(0.984, 0.945, 0.875, 0.55), 2.0, true)
		var top_sz := 14 if radius >= 44.0 else 13
		if sub_txt == "":
			var ts := font.get_string_size(title_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, top_sz)
			draw_string(font, Vector2(center.x - ts.x * 0.5, center.y + 5.0), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, top_sz, fg)
		else:
			var ts := font.get_string_size(title_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, top_sz)
			draw_string(font, Vector2(center.x - ts.x * 0.5, center.y - 1.0), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, top_sz, fg)
			var sub_sz := 11
			var ss := font.get_string_size(sub_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, sub_sz)
			draw_string(font, Vector2(center.x - ss.x * 0.5, center.y + 15.0), sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_sz, Color(fg.r, fg.g, fg.b, 0.86))


class ThreatMarker:
	extends RefCounted
	var root: Control
	var arrow: ThreatArrow
	var tag: PanelContainer
	var name_label: Label
	var detail_label: Label
	var tag_style: StyleBoxFlat
	var shown_kind: String = ""


func setup(stabilizer: GyroStabilizer) -> void:
	_stabilizer = stabilizer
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
	set_control_scheme(control_scheme)
	sync_gyro_settings()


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

	if _levelup_screen.visible:
		_counter_rotate_upgrade_picker()

	if _hint_label != null and _hint_label.visible and not _editing_layout:
		var interacting := _touch_layer.stick_active or _touch_layer.gyro_throttle > 0.05
		if interacting and _hint_timer > 0.0:
			_hint_timer = maxf(0.0, _hint_timer - delta * 2.2)
		elif _hint_timer > 0.0:
			_hint_timer = maxf(0.0, _hint_timer - delta * 0.45)
		_hint_label.modulate.a = clampf(_hint_timer * 1.4, 0.0, 0.88)
		if _hint_timer <= 0.0:
			_hint_label.visible = false


func get_touch_layer() -> TouchControlsLayer:
	return _touch_layer


func touch_drive() -> float:
	return _touch_layer.gyro_throttle if _touch_layer != null else 0.0


func touch_handbrake() -> bool:
	return _touch_layer.handbrake_held if _touch_layer != null else false


func touch_brake() -> bool:
	return _touch_layer.brake_held if _touch_layer != null else false


func touch_reverse_dash() -> bool:
	return _touch_layer.dash_held if _touch_layer != null else false


func is_editing_layout() -> bool:
	return _editing_layout


func set_stick_feedback(throttle_level: float, braking: bool) -> void:
	if _touch_layer != null:
		_touch_layer.set_stick_feedback(throttle_level, braking)


func set_control_scheme(scheme: String) -> void:
	control_scheme = SCHEME_GYRO if scheme == SCHEME_GYRO else SCHEME_STICK
	var is_gyro := control_scheme == SCHEME_GYRO
	if _touch_layer != null:
		_touch_layer.set_scheme(control_scheme)
	if _scheme_btn != null:
		_scheme_btn.text = "GYRO 75%" if is_gyro else "TWIN STICK"
	if _gyro_drawer_btn != null:
		_gyro_drawer_btn.visible = is_gyro
	if _tuning_panel != null and not is_gyro:
		_tuning_panel.visible = false
	if _horizon_anchor != null:
		_horizon_anchor.visible = is_gyro and show_horizon
	if _pause_scheme_btn != null:
		_pause_scheme_btn.text = "Controls: " + ("GYRO 75%" if is_gyro else "TWIN STICK")
	if _pause_zero_btn != null:
		_pause_zero_btn.visible = is_gyro
	if _hint_label != null:
		_hint_label.text = (
			"TILT PHONE TO STEER · SWIPE ↑ FOR GAS · BRIDGE = DRIFT+NITRO"
			if is_gyro
			else "DRAG LEFT THUMB FOR GAS & AIM · BRIDGE = DRIFT+NITRO"
		)
		_hint_timer = 4.5
		_hint_label.visible = true
		_hint_label.modulate.a = 0.88
	_refresh_title_scheme_ui()


func sync_gyro_settings() -> void:
	if _stabilizer == null or _lock_btn == null:
		return
	_lock_idx = _find_lock_idx(_stabilizer.counter_rotate_scale)
	_lock_btn.text = "Screen Lock: " + LOCK_LABELS[_lock_idx]


func _counter_rotate_upgrade_picker() -> void:
	if _levelup_box == null:
		return
	var roll := _stabilizer.display_roll if (control_scheme == SCHEME_GYRO and _stabilizer != null) else 0.0
	if absf(roll) < 0.0005:
		_levelup_box.rotation = 0.0
		_levelup_box.scale = Vector2.ONE
		return
	var content := _levelup_box.get_combined_minimum_size()
	var room := _root.size - Vector2(LEVELUP_SCREEN_MARGIN, LEVELUP_SCREEN_MARGIN) * 2.0
	var across := absf(cos(roll))
	var along := absf(sin(roll))
	var fit := minf(
		room.x / maxf(1.0, content.x * across + content.y * along),
		room.y / maxf(1.0, content.x * along + content.y * across),
	)
	_levelup_box.pivot_offset = _levelup_box.size * 0.5
	_levelup_box.rotation = -roll
	_levelup_box.scale = Vector2.ONE * minf(1.0, fit)


func consume_touch_nitro() -> bool:
	if touch_nitro_queued:
		touch_nitro_queued = false
		return true
	return false


func show_phase(phase: String) -> void:
	_current_phase = phase
	if _editing_layout:
		return
	_title_screen.visible = phase == "title"
	_hud_layer.visible = phase != "title"
	_levelup_screen.visible = phase == "levelup"
	_pause_screen.visible = phase == "paused"
	_gameover_screen.visible = phase == "gameover"
	if phase != "playing":
		touch_nitro_queued = false
		_touch_layer.release_all()
	else:
		_hint_timer = maxf(_hint_timer, 3.6)
		_hint_label.visible = true
		_hint_label.modulate.a = 0.88
	if phase == "dying" or phase == "gameover" or phase == "title":
		set_threats([], 0.0)
		clear_enemy_indicators()


func begin_layout_edit() -> void:
	if _editing_layout:
		return
	_editing_layout = true
	_edit_return_phase = _current_phase
	_title_screen.visible = false
	_pause_screen.visible = false
	_levelup_screen.visible = false
	_gameover_screen.visible = false
	_hud_layer.visible = true
	_tuning_panel.visible = false
	_hint_label.visible = false
	_layout_edit_bar.visible = true
	_touch_layer.set_edit_mode(true)


func end_layout_edit() -> void:
	if not _editing_layout:
		return
	_editing_layout = false
	_touch_layer.save_layout()
	_touch_layer.set_edit_mode(false)
	_layout_edit_bar.visible = false
	show_phase(_edit_return_phase)


func show_game_over_stats(seconds: float, kills: int, level: int) -> void:
	_gameover_survived.text = _format_time(seconds)
	_gameover_kills.text = str(kills)
	_gameover_level.text = str(level)


func set_frame(
	hp: float,
	max_hp: float,
	xp_fraction: float,
	level: int,
	seconds: float,
	kills: int,
	kmh: float,
	smoke: float,
	fps: float,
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
		_speed_label.text = str(whole_kmh)
	var whole_hp := maxi(0, int(ceil(hp)))
	var whole_max_hp := int(round(max_hp))
	if whole_hp != _shown_hp or whole_max_hp != _shown_max_hp:
		_shown_hp = whole_hp
		_shown_max_hp = whole_max_hp
		_hull_label.text = "HULL %d / %d" % [whole_hp, whole_max_hp]
	_hull_fill.anchor_right = clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	_smoke_fill.anchor_right = clampf(smoke, 0.0, 1.0)
	_xp_fill.anchor_right = clampf(xp_fraction, 0.0, 1.0)

	if _horizon_anchor.visible and _stabilizer != null:
		_horizon_pivot.rotation = -_stabilizer.display_roll
		var roll_deg := rad_to_deg(_stabilizer.fused_roll - _stabilizer.zero_offset)
		_horizon_angle_label.text = "%+.1f°" % roll_deg

	if _tuning_panel.visible and _stabilizer != null:
		var roll_deg := rad_to_deg(_stabilizer.fused_roll - _stabilizer.zero_offset)
		_telemetry_label.text = (
			"%d FPS · %s\n"
			+ "Gyro Z: %+.2f rad/s\n"
			+ "Fused: %+.1f° | Steer: %+.2f"
		) % [
			int(round(fps)),
			"IMU" if _stabilizer.has_hardware_imu else "DESKTOP",
			_stabilizer.raw_gyro.z,
			roll_deg,
			_stabilizer.steer_output,
		]


func set_nitro(tanks: int, max_tanks: int, fill: float, burning: bool) -> void:
	if _nitro_pips.size() != max_tanks:
		for child in _nitro_tanks_box.get_children():
			child.queue_free()
		_nitro_pips.clear()
		for _i in max_tanks:
			var pip := ColorRect.new()
			pip.custom_minimum_size = Vector2(8.0, 12.0)
			pip.color = Color(0.168, 0.114, 0.102, 0.85)
			pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_nitro_tanks_box.add_child(pip)
			_nitro_pips.append(pip)
	for i in _nitro_pips.size():
		_nitro_pips[i].color = Palette.NITRO_CYAN if i < tanks else Color(0.168, 0.114, 0.102, 0.85)

	_nitro_fill.anchor_right = clampf(fill, 0.0, 1.0)
	_nitro_fill.color = NITRO_BURN_COLOR if burning else Palette.NITRO_CYAN

	var state := -2 if burning else tanks
	if state == _shown_nitro_state:
		return
	_shown_nitro_state = state
	_touch_layer.set_nitro_visual(tanks, burning)


func set_reverse_dash(cooldown: float, max_cooldown: float, dashing: bool) -> void:
	var cooling := not dashing and cooldown > 0.0
	var state := -2 if dashing else (-1 if not cooling else int(ceil(cooldown * 10.0)))
	if state == _shown_dash_state and not cooling:
		return
	_shown_dash_state = state
	_touch_layer.set_dash_visual(cooldown, max_cooldown, dashing)


func set_rush(amount: float) -> void:
	var clamped := clampf(amount, 0.0, 1.0)
	_rush_mat.set_shader_parameter("intensity", clamped)
	_rush_rect.visible = clamped > 0.005 or _rush_kick > 0.005
	var tinted := clamped > 0.3
	if tinted != _rush_tinted:
		_rush_tinted = tinted
		_speed_label.add_theme_color_override("font_color", RUSH_SPEED_COLOR if tinted else Palette.PAPER)


func kick_rush() -> void:
	_rush_kick = 1.0
	_rush_rect.visible = true
	_rush_mat.set_shader_parameter("flash", 1.0)


func flash_damage() -> void:
	_hit_flash = 1.0
	_hit_rect.visible = true
	_hit_mat.set_shader_parameter("intensity", 1.0)


func set_muted(is_muted: bool) -> void:
	_mute_btn.text = "MUTE" if is_muted else "SFX"
	_pause_mute_btn.text = "Audio: " + ("MUTED" if is_muted else "ON")


func set_loadout(levels: Dictionary) -> void:
	for child in _loadout_flow.get_children():
		child.queue_free()
	for u in Upgrades.all_upgrades():
		var lv: int = int(levels.get(u.id, 0))
		if lv <= 0:
			continue
		var accent: Color = Upgrades.CATEGORY_COLORS[u.category]
		var panel := PanelContainer.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.168, 0.114, 0.102, 0.76)
		st.border_width_left = 3
		st.border_color = accent
		st.set_corner_radius_all(3)
		st.content_margin_left = 6
		st.content_margin_right = 6
		st.content_margin_top = 2
		st.content_margin_bottom = 2
		panel.add_theme_stylebox_override("panel", st)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(row)

		var nm := Label.new()
		nm.text = u.name.to_upper()
		nm.add_theme_font_size_override("font_size", 10)
		nm.add_theme_color_override("font_color", Palette.PAPER)
		row.add_child(nm)

		var pips := Label.new()
		pips.text = "●".repeat(lv) + "○".repeat(maxi(0, u.max_level - lv))
		pips.add_theme_font_size_override("font_size", 10)
		pips.add_theme_color_override("font_color", accent)
		row.add_child(pips)

		_loadout_flow.add_child(panel)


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

	var min_x := ENEMY_EDGE_SIDE_MARGIN
	var max_x := vp_size.x - ENEMY_EDGE_SIDE_MARGIN
	var min_y := ENEMY_EDGE_TOP_MARGIN
	var max_y := vp_size.y - ENEMY_EDGE_BOTTOM_MARGIN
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
	_append_indicator_arrows(_pts_scrap, false, Palette.SCRAP_PICKUP, car, camera, inv_cam, vp_size, cx, cy, reach_x, reach_y)
	_append_indicator_arrows(_pts_repair, false, Palette.REPAIR, car, camera, inv_cam, vp_size, cx, cy, reach_x, reach_y)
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
		var sc := lerpf(0.48, 1.45, closeness) * (1.12 if pack else 1.0)
		_place_arrow(Vector2(cx + dir_x * reach, cy + dir_y * reach), angle, sc, 0.62 + 0.36 * closeness, pack, color)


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


func set_threats(threats: Array, display_roll: float, cam_yaw: float = 0.0, foreshortening: float = GROUND_FORESHORTENING) -> void:
	var vp_size := _root.get_viewport_rect().size
	if vp_size.x < 10.0 or vp_size.y < 10.0:
		return
	var min_x := THREAT_SIDE_MARGIN
	var max_x := vp_size.x - THREAT_SIDE_MARGIN
	var min_y := THREAT_TOP_MARGIN
	var max_y := vp_size.y - THREAT_BOTTOM_MARGIN
	var cx := (min_x + max_x) * 0.5
	var cy := (min_y + max_y) * 0.5
	var reach_x := maxf(1.0, (max_x - min_x) * 0.5)
	var reach_y := maxf(1.0, (max_y - min_y) * 0.5)
	var cr := cos(-display_roll)
	var sr := sin(-display_roll)

	for i in threats.size():
		var threat: EnemySystem.Threat = threats[i]
		while _threat_markers.size() <= i:
			_threat_markers.append(_add_threat_marker())
		var m := _threat_markers[i]
		var incoming := threat.countdown > 0.0
		var rel_bearing := threat.bearing - cam_yaw
		var raw_x := sin(rel_bearing)
		var raw_y := -cos(rel_bearing) * foreshortening
		var rx := raw_x * cr - raw_y * sr
		var ry := raw_x * sr + raw_y * cr
		var length := sqrt(rx * rx + ry * ry)
		if length < 0.001:
			length = 1.0
		var dir_x := rx / length
		var dir_y := ry / length
		var reach := minf(reach_x / maxf(absf(dir_x), 0.0001), reach_y / maxf(absf(dir_y), 0.0001))

		m.root.visible = true
		m.root.position = Vector2(cx + dir_x * reach, cy + dir_y * reach)
		m.arrow.rotation = atan2(dir_y, dir_x)
		m.tag.position = Vector2(-dir_x * THREAT_TAG_OFFSET, -dir_y * THREAT_TAG_OFFSET) - m.tag.size * 0.5
		if incoming:
			m.arrow.modulate.a = 1.0 if fmod(_pulse_clock, 0.45) < 0.225 else 0.45
		else:
			m.arrow.modulate.a = 1.0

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
	_selected_card = mini(1, choices.size() - 1)
	_card_buttons.clear()
	for child in _cards_col.get_children():
		child.queue_free()

	for i in choices.size():
		var u := choices[i]
		var next_lv: int = int(levels.get(u.id, 0)) + 1
		var is_rare := u.rarity == Upgrades.RARITY_RARE
		var accent: Color = Upgrades.CATEGORY_COLORS[u.category]
		var card := Button.new()
		card.focus_mode = Control.FOCUS_NONE
		card.custom_minimum_size = Vector2(0.0, 138.0)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var margin := MarginContainer.new()
		margin.set_anchors_preset(Control.PRESET_FULL_RECT)
		margin.add_theme_constant_override("margin_left", 16)
		margin.add_theme_constant_override("margin_right", 16)
		margin.add_theme_constant_override("margin_top", 12)
		margin.add_theme_constant_override("margin_bottom", 12)
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(margin)

		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_BEGIN
		row.add_theme_constant_override("separation", 16)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_child(row)

		var glyph_lbl := Label.new()
		glyph_lbl.text = u.glyph
		glyph_lbl.custom_minimum_size = Vector2(54.0, 0.0)
		glyph_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		glyph_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		glyph_lbl.add_theme_font_size_override("font_size", 42)
		glyph_lbl.add_theme_color_override("font_color", accent)
		row.add_child(glyph_lbl)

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

		var cat_lbl := Label.new()
		var base_cat: String = Upgrades.CATEGORY_LABELS[u.category]
		cat_lbl.text = ("★ RARE · %s" % base_cat) if is_rare else base_cat
		cat_lbl.add_theme_font_size_override("font_size", 11)
		cat_lbl.add_theme_color_override("font_color", Palette.SCRAP if is_rare else accent)
		top_line.add_child(cat_lbl)

		var tier_lbl := Label.new()
		if u.max_level < 999:
			tier_lbl.text = "NEW" if next_lv == 1 else "TIER %d / %d" % [next_lv, u.max_level]
		else:
			tier_lbl.text = "INSTANT"
		tier_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tier_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tier_lbl.add_theme_font_size_override("font_size", 11)
		tier_lbl.add_theme_color_override("font_color", Color(0.98, 0.94, 0.87, 0.72))
		top_line.add_child(tier_lbl)

		var name_lbl := Label.new()
		name_lbl.text = u.name.to_upper()
		name_lbl.add_theme_font_size_override("font_size", 20)
		name_lbl.add_theme_color_override("font_color", Palette.PAPER)
		info.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = u.describe(next_lv)
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 14)
		desc_lbl.add_theme_color_override("font_color", Color(0.98, 0.94, 0.87, 0.9))
		info.add_child(desc_lbl)

		var idx := i
		card.mouse_entered.connect(func() -> void: _select_card(idx))
		card.pressed.connect(func() -> void: upgrade_picked.emit(_choices[idx]))
		_cards_col.add_child(card)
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

	# Unified multi-touch control layer (floating stick/throttle + bridged DRIFT/NITRO + BACK DASH + BRAKE)
	_touch_layer = TouchControlsLayer.new()
	_touch_layer.name = "TouchControlsLayer"
	_touch_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_touch_layer.nitro_triggered.connect(func() -> void: touch_nitro_queued = true)
	_touch_layer.throttle_end_stop_reached.connect(func() -> void: throttle_stop_reached.emit())
	_hud_layer.add_child(_touch_layer)

	_enemy_arrows = Control.new()
	_enemy_arrows.set_anchors_preset(Control.PRESET_FULL_RECT)
	_enemy_arrows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_enemy_arrows)

	_threats_layer = Control.new()
	_threats_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_threats_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_threats_layer)

	# Top XP bar below Dynamic Island
	var xp_bg := ColorRect.new()
	xp_bg.set_anchors_preset(Control.PRESET_TOP_WIDE)
	xp_bg.offset_top = TOP_SAFE_INSET
	xp_bg.offset_bottom = TOP_SAFE_INSET + 7.0
	xp_bg.color = Color(0.168, 0.114, 0.102, 0.55)
	xp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(xp_bg)

	_xp_fill = ColorRect.new()
	_xp_fill.anchor_left = 0.0
	_xp_fill.anchor_top = 0.0
	_xp_fill.anchor_bottom = 1.0
	_xp_fill.anchor_right = 0.0
	_xp_fill.color = Palette.SCRAP
	_xp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp_bg.add_child(_xp_fill)

	# Top HUD bar
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 16.0
	top_bar.offset_right = -16.0
	top_bar.offset_top = TOP_SAFE_INSET + 14.0
	top_bar.offset_bottom = TOP_SAFE_INSET + 72.0
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(top_bar)

	var left_cluster := HBoxContainer.new()
	left_cluster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_cluster.add_theme_constant_override("separation", 7)
	left_cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(left_cluster)

	var lv_col := VBoxContainer.new()
	lv_col.add_theme_constant_override("separation", -2)
	lv_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_cluster.add_child(lv_col)
	lv_col.add_child(_make_caption("LVL"))
	_level_label = _make_big_stat("1", 26)
	lv_col.add_child(_level_label)

	var util_row := HBoxContainer.new()
	util_row.add_theme_constant_override("separation", 5)
	util_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left_cluster.add_child(util_row)

	var pause_btn := _make_pill_button("II", Palette.INK, Palette.PAPER)
	pause_btn.pressed.connect(func() -> void: pause_pressed.emit())
	util_row.add_child(pause_btn)

	_mute_btn = _make_pill_button("SFX", Palette.INK, Palette.PAPER)
	_mute_btn.pressed.connect(func() -> void: mute_pressed.emit())
	util_row.add_child(_mute_btn)

	_timer_label = _make_big_stat("00:00", 28)
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_bar.add_child(_timer_label)

	var right_cluster := HBoxContainer.new()
	right_cluster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_cluster.alignment = BoxContainer.ALIGNMENT_END
	right_cluster.add_theme_constant_override("separation", 6)
	right_cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(right_cluster)

	_scheme_btn = _make_pill_button("TWIN STICK", Color("#4e2d20"), Palette.SCRAP)
	_scheme_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_scheme_btn.pressed.connect(_toggle_control_scheme)
	right_cluster.add_child(_scheme_btn)

	_gyro_drawer_btn = _make_pill_button("⚙", Palette.INK, Palette.SCRAP)
	_gyro_drawer_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_gyro_drawer_btn.visible = false
	right_cluster.add_child(_gyro_drawer_btn)

	var kills_col := VBoxContainer.new()
	kills_col.add_theme_constant_override("separation", -2)
	kills_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_cluster.add_child(kills_col)
	var k_cap := _make_caption("KILLS")
	k_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	kills_col.add_child(k_cap)
	_kills_label = _make_big_stat("0", 26)
	_kills_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	kills_col.add_child(_kills_label)

	# Horizon bar (for Gyro mode tuning)
	_horizon_anchor = Control.new()
	_horizon_anchor.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_horizon_anchor.offset_top = TOP_SAFE_INSET + 90.0
	_horizon_anchor.visible = false
	_horizon_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_horizon_anchor)

	_horizon_pivot = Control.new()
	_horizon_pivot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_horizon_anchor.add_child(_horizon_pivot)

	var hline := ColorRect.new()
	hline.color = Color(0.984, 0.945, 0.875, 0.8)
	hline.position = Vector2(-60.0, -1.5)
	hline.size = Vector2(120.0, 3.0)
	hline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_horizon_pivot.add_child(hline)

	var htick := ColorRect.new()
	htick.color = Palette.CAR_STRIPE
	htick.position = Vector2(-2.0, -8.0)
	htick.size = Vector2(4.0, 16.0)
	htick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_horizon_pivot.add_child(htick)

	_horizon_angle_label = Label.new()
	_horizon_angle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_horizon_angle_label.position = Vector2(-50.0, 10.0)
	_horizon_angle_label.size = Vector2(100.0, 20.0)
	_horizon_angle_label.add_theme_font_size_override("font_size", 12)
	_horizon_angle_label.add_theme_color_override("font_color", Palette.PAPER)
	_horizon_anchor.add_child(_horizon_angle_label)

	# Gyro Tuning Drawer (exact original tuning controls when Gyro scheme is active)
	var drawer_holder := VBoxContainer.new()
	drawer_holder.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	drawer_holder.offset_left = -260.0
	drawer_holder.offset_right = -16.0
	drawer_holder.offset_top = TOP_SAFE_INSET + 76.0
	drawer_holder.offset_bottom = TOP_SAFE_INSET + 420.0
	drawer_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(drawer_holder)
	_build_gyro_drawer(drawer_holder, _gyro_drawer_btn)

	# Loadout chips right beneath top HUD bar
	_loadout_flow = HFlowContainer.new()
	_loadout_flow.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_loadout_flow.offset_left = 16.0
	_loadout_flow.offset_right = -16.0
	_loadout_flow.offset_top = TOP_SAFE_INSET + 76.0
	_loadout_flow.offset_bottom = TOP_SAFE_INSET + 148.0
	_loadout_flow.add_theme_constant_override("h_separation", 6)
	_loadout_flow.add_theme_constant_override("v_separation", 4)
	_loadout_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_loadout_flow)

	# Brief contextual hint above bottom dock
	_hint_label = Label.new()
	_hint_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint_label.offset_left = 20.0
	_hint_label.offset_right = -20.0
	_hint_label.offset_bottom = -(BOTTOM_SAFE_INSET + 266.0)
	_hint_label.offset_top = -(BOTTOM_SAFE_INSET + 290.0)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 11)
	_hint_label.add_theme_color_override("font_color", Palette.PAPER)
	_hint_label.add_theme_color_override("font_shadow_color", Color(0.12, 0.08, 0.07, 0.78))
	_hint_label.add_theme_constant_override("shadow_offset_y", 1)
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_hint_label)

	# Bottom-left pass-through gauges (never blocks left-thumb joystick/throttle!)
	var gauges := VBoxContainer.new()
	gauges.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	gauges.offset_left = 18.0
	gauges.offset_right = 276.0
	gauges.offset_bottom = -BOTTOM_SAFE_INSET
	gauges.offset_top = -(BOTTOM_SAFE_INSET + 114.0)
	gauges.alignment = BoxContainer.ALIGNMENT_END
	gauges.add_theme_constant_override("separation", 5)
	gauges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(gauges)

	var speed_row := HBoxContainer.new()
	speed_row.add_theme_constant_override("separation", 6)
	speed_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gauges.add_child(speed_row)

	_speed_label = _make_big_stat("0", 34)
	speed_row.add_child(_speed_label)
	var kmh_lbl := _make_caption("KM/H")
	kmh_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	speed_row.add_child(kmh_lbl)

	var hull_bar := _make_bar(18.0, Palette.CAR_STRIPE)
	_hull_fill = hull_bar["fill"]
	_hull_label = hull_bar["label"]
	_hull_label.text = "HULL 100 / 100"
	gauges.add_child(hull_bar["root"])

	var smoke_bar := _make_bar(10.0, Palette.PAPER)
	_smoke_fill = smoke_bar["fill"]
	var sm_lbl: Label = smoke_bar["label"]
	sm_lbl.text = "SMOKE"
	sm_lbl.add_theme_font_size_override("font_size", 8)
	sm_lbl.add_theme_color_override("font_color", Color(0.45, 0.38, 0.35))
	gauges.add_child(smoke_bar["root"])

	var nitro_row := HBoxContainer.new()
	nitro_row.add_theme_constant_override("separation", 5)
	nitro_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gauges.add_child(nitro_row)

	var nitro_bar := _make_bar(12.0, Palette.NITRO_CYAN)
	var nb_root: Control = nitro_bar["root"]
	nb_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nitro_fill = nitro_bar["fill"]
	var nb_lbl: Label = nitro_bar["label"]
	nb_lbl.text = "NITRO"
	nb_lbl.add_theme_font_size_override("font_size", 8)
	nitro_row.add_child(nb_root)

	_nitro_tanks_box = HBoxContainer.new()
	_nitro_tanks_box.add_theme_constant_override("separation", 3)
	_nitro_tanks_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nitro_row.add_child(_nitro_tanks_box)


func _build_layout_edit_bar() -> void:
	_layout_edit_bar = PanelContainer.new()
	_layout_edit_bar.visible = false
	_layout_edit_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_layout_edit_bar.offset_left = 16.0
	_layout_edit_bar.offset_right = -16.0
	_layout_edit_bar.offset_top = TOP_SAFE_INSET + 10.0
	_layout_edit_bar.offset_bottom = TOP_SAFE_INSET + 124.0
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
	info.text = "DRAG ANY BUTTON TO MOVE\nDRIFT & NITRO STAY AUTOMATICALLY CONNECTED"
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 12)
	info.add_theme_color_override("font_color", Palette.PAPER)
	col.add_child(info)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)

	var reset_btn := _make_pill_button("RESET DEFAULT", Color("#5a241d"), Palette.PAPER)
	reset_btn.pressed.connect(func() -> void: _touch_layer.reset_layout(true))
	row.add_child(reset_btn)

	var done_btn := _make_pill_button("DONE", Palette.SCRAP, Palette.INK)
	done_btn.pressed.connect(end_layout_edit)
	row.add_child(done_btn)


func _build_gyro_drawer(holder: VBoxContainer, toggle_btn: Button) -> void:
	_tuning_panel = PanelContainer.new()
	_tuning_panel.visible = false
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.168, 0.114, 0.102, 0.90)
	st.set_corner_radius_all(8)
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	_tuning_panel.add_theme_stylebox_override("panel", st)
	holder.add_child(_tuning_panel)

	toggle_btn.pressed.connect(func() -> void: _tuning_panel.visible = not _tuning_panel.visible)

	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 5)
	_tuning_panel.add_child(list)

	_lock_btn = _make_pill_button("Screen Lock: " + LOCK_LABELS[_lock_idx], Color("#3c2823"), Palette.SCRAP)
	_lock_btn.pressed.connect(_cycle_lock)
	list.add_child(_lock_btn)

	_tilt_btn = _make_pill_button("Max Tilt: %d°" % int(TILT_ANGLES[_tilt_idx]), Color("#3c2823"), Palette.PAPER)
	_tilt_btn.pressed.connect(_cycle_tilt)
	list.add_child(_tilt_btn)

	_fusion_btn = _make_pill_button("Fusion: " + FUSION_LABELS[_fusion_idx], Color("#3c2823"), Palette.PAPER)
	_fusion_btn.pressed.connect(_cycle_fusion)
	list.add_child(_fusion_btn)

	_zoom_btn = _make_pill_button("Tilt Zoom Comp: ON", Color("#3c2823"), Palette.PAPER)
	_zoom_btn.pressed.connect(_toggle_zoom)
	list.add_child(_zoom_btn)

	_horizon_btn = _make_pill_button("Horizon Bar: OFF", Color("#3c2823"), Palette.PAPER)
	_horizon_btn.pressed.connect(_toggle_horizon)
	list.add_child(_horizon_btn)

	_invert_btn = _make_pill_button("Invert Roll: OFF", Color("#3c2823"), Palette.PAPER)
	_invert_btn.pressed.connect(_toggle_invert)
	list.add_child(_invert_btn)

	var zero_btn := _make_pill_button("ZERO TILT NOW", Color("#593728"), Palette.SCRAP)
	zero_btn.pressed.connect(func() -> void: recenter_pressed.emit())
	list.add_child(zero_btn)

	_telemetry_label = Label.new()
	_telemetry_label.add_theme_font_size_override("font_size", 11)
	_telemetry_label.add_theme_color_override("font_color", Color(0.98, 0.94, 0.87, 0.85))
	list.add_child(_telemetry_label)


func _build_title_screen() -> void:
	_title_screen = _make_screen_backdrop()
	_root.add_child(_title_screen)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 80)
	margin.add_theme_constant_override("margin_bottom", 64)
	_title_screen.add_child(margin)

	var center := VBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 16)
	margin.add_child(center)

	var eyebrow := Label.new()
	eyebrow.text = "A WASTELAND DRIFT SURVIVAL"
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eyebrow.add_theme_font_size_override("font_size", 13)
	eyebrow.add_theme_color_override("font_color", Palette.CAR_STRIPE_ALT)
	center.add_child(eyebrow)

	var title := Label.new()
	title.text = "DRIFTGUY"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 68)
	title.add_theme_color_override("font_color", Palette.PAPER)
	title.add_theme_color_override("font_shadow_color", Palette.CAR_STRIPE)
	title.add_theme_constant_override("shadow_offset_x", 4)
	title.add_theme_constant_override("shadow_offset_y", 4)
	center.add_child(title)

	var tagline := Label.new()
	tagline.text = "Your smoke is your weapon. Slide wide, choke the raiders, grab their scrap. Hurting them fills your nitrous."
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tagline.add_theme_font_size_override("font_size", 14)
	tagline.add_theme_color_override("font_color", Color(0.98, 0.94, 0.87, 0.92))
	center.add_child(tagline)

	var mode_heading := Label.new()
	mode_heading.text = "CONTROL SCHEME"
	mode_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mode_heading.add_theme_font_size_override("font_size", 11)
	mode_heading.add_theme_color_override("font_color", Palette.SCRAP)
	center.add_child(mode_heading)

	var seg_row := HBoxContainer.new()
	seg_row.alignment = BoxContainer.ALIGNMENT_CENTER
	seg_row.add_theme_constant_override("separation", 12)
	center.add_child(seg_row)

	_title_stick_btn = _make_mode_choice_button("TWIN STICK\n360° Joystick")
	_title_stick_btn.pressed.connect(func() -> void: _pick_control_scheme(SCHEME_STICK))
	seg_row.add_child(_title_stick_btn)

	_title_gyro_btn = _make_mode_choice_button("ORIGINAL GYRO\n75% Horizon Lock")
	_title_gyro_btn.pressed.connect(func() -> void: _pick_control_scheme(SCHEME_GYRO))
	seg_row.add_child(_title_gyro_btn)

	var guide_panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.168, 0.114, 0.102, 0.84)
	st.border_width_top = 3
	st.border_color = Palette.SCRAP
	st.set_corner_radius_all(6)
	st.content_margin_left = 18
	st.content_margin_right = 18
	st.content_margin_top = 12
	st.content_margin_bottom = 12
	guide_panel.add_theme_stylebox_override("panel", st)
	center.add_child(guide_panel)

	var guide_col := VBoxContainer.new()
	guide_col.add_theme_constant_override("separation", 7)
	guide_panel.add_child(guide_col)

	_title_guide_heading = Label.new()
	_title_guide_heading.add_theme_font_size_override("font_size", 12)
	_title_guide_heading.add_theme_color_override("font_color", Palette.SCRAP)
	guide_col.add_child(_title_guide_heading)

	_title_guide_rows = GridContainer.new()
	_title_guide_rows.columns = 2
	_title_guide_rows.add_theme_constant_override("h_separation", 16)
	_title_guide_rows.add_theme_constant_override("v_separation", 5)
	guide_col.add_child(_title_guide_rows)

	var btn_wrap := HBoxContainer.new()
	btn_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_wrap.add_theme_constant_override("separation", 12)
	center.add_child(btn_wrap)

	_title_btn = _make_cta_button("TAP TO DRIVE")
	_title_btn.pressed.connect(func() -> void: start_pressed.emit())
	btn_wrap.add_child(_title_btn)

	var move_row := HBoxContainer.new()
	move_row.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(move_row)

	var move_btn := _make_pill_button("MOVE BUTTONS", Color("#3c2823"), Palette.PAPER)
	move_btn.pressed.connect(begin_layout_edit)
	move_row.add_child(move_btn)


func _build_levelup_screen() -> void:
	_levelup_screen = _make_screen_backdrop()
	_levelup_screen.visible = false
	_root.add_child(_levelup_screen)

	var center := VBoxContainer.new()
	center.set_anchors_preset(Control.PRESET_CENTER)
	center.offset_left = -265.0
	center.offset_right = 265.0
	center.offset_top = -290.0
	center.offset_bottom = 290.0
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 14)
	_levelup_screen.add_child(center)
	_levelup_box = center

	var eyebrow := Label.new()
	eyebrow.text = "SCRAP WELDED"
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eyebrow.add_theme_font_size_override("font_size", 13)
	eyebrow.add_theme_color_override("font_color", Palette.CAR_STRIPE_ALT)
	center.add_child(eyebrow)

	var h2 := Label.new()
	h2.text = "CHOOSE AN UPGRADE"
	h2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h2.add_theme_font_size_override("font_size", 32)
	h2.add_theme_color_override("font_color", Palette.PAPER)
	center.add_child(h2)

	_cards_col = VBoxContainer.new()
	_cards_col.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_col.add_theme_constant_override("separation", 12)
	center.add_child(_cards_col)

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

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 40)
	margin.add_theme_constant_override("margin_right", 40)
	_pause_screen.add_child(margin)

	var center := VBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 12)
	margin.add_child(center)

	var h2 := Label.new()
	h2.text = "PAUSED"
	h2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h2.add_theme_font_size_override("font_size", 46)
	h2.add_theme_color_override("font_color", Palette.PAPER)
	center.add_child(h2)

	var resume_btn := _make_cta_button("RESUME")
	resume_btn.pressed.connect(func() -> void: resume_pressed.emit())
	center.add_child(resume_btn)

	_pause_scheme_btn = _make_pill_button("Controls: TWIN STICK", Color("#4e2d20"), Palette.SCRAP)
	_pause_scheme_btn.pressed.connect(_toggle_control_scheme)
	center.add_child(_pause_scheme_btn)

	var move_btn := _make_pill_button("Move Buttons", Color("#4e2d20"), Palette.PAPER)
	move_btn.pressed.connect(begin_layout_edit)
	center.add_child(move_btn)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	center.add_child(row)

	_pause_mute_btn = _make_pill_button("Audio: ON", Color("#3c2823"), Palette.PAPER)
	_pause_mute_btn.pressed.connect(func() -> void: mute_pressed.emit())
	row.add_child(_pause_mute_btn)

	_pause_zero_btn = _make_pill_button("Zero Tilt", Color("#3c2823"), Palette.SCRAP)
	_pause_zero_btn.pressed.connect(func() -> void: recenter_pressed.emit())
	_pause_zero_btn.visible = false
	row.add_child(_pause_zero_btn)

	var restart_btn := _make_pill_button("Restart Run", Color("#5a241d"), Palette.PAPER)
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
	center.add_theme_constant_override("separation", 20)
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

	var btn_wrap := HBoxContainer.new()
	btn_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(btn_wrap)

	_retry_btn = _make_cta_button("ROLL OUT AGAIN")
	_retry_btn.pressed.connect(func() -> void: retry_pressed.emit())
	btn_wrap.add_child(_retry_btn)


func _pick_control_scheme(scheme: String) -> void:
	if control_scheme == scheme:
		return
	set_control_scheme(scheme)
	control_scheme_changed.emit(control_scheme)


func _toggle_control_scheme() -> void:
	var next := SCHEME_GYRO if control_scheme == SCHEME_STICK else SCHEME_STICK
	set_control_scheme(next)
	control_scheme_changed.emit(control_scheme)


func _refresh_title_scheme_ui() -> void:
	if _title_stick_btn == null or _title_gyro_btn == null:
		return
	var is_stick := control_scheme == SCHEME_STICK
	_style_mode_choice_button(_title_stick_btn, is_stick)
	_style_mode_choice_button(_title_gyro_btn, not is_stick)

	for child in _title_guide_rows.get_children():
		child.queue_free()

	var rows: Array
	if is_stick:
		_title_guide_heading.text = "TWIN STICK · PORTRAIT TOUCH"
		rows = [
			["DRAG ANYWHERE", "360° aim & analog gas (lift to coast)"],
			["DRIFT + NITRO", "Connected buttons · tap bridge for BOTH"],
			["SLIDE BRIDGE", "Glide thumb smoothly DRIFT ↔ NITRO"],
			["BACK DASH · BRAKE", "Separate moveable right buttons"],
		]
	else:
		_title_guide_heading.text = "ORIGINAL GYRO · 75% HORIZON LOCK"
		rows = [
			["TILT PHONE", "Steer with 75% counter-rotated horizon"],
			["SWIPE UP", "Analog throttle rail (hold)"],
			["DRIFT + NITRO", "Connected buttons · tap bridge for BOTH"],
			["BACK DASH · BRAKE", "Separate moveable buttons · ⚙ tuning"],
		]

	for pair in rows:
		var k := Label.new()
		k.text = pair[0]
		k.add_theme_font_size_override("font_size", 11)
		k.add_theme_color_override("font_color", Palette.PAPER)
		_title_guide_rows.add_child(k)

		var v := Label.new()
		v.text = pair[1]
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_theme_font_size_override("font_size", 11)
		v.add_theme_color_override("font_color", Color(0.98, 0.94, 0.87, 0.82))
		_title_guide_rows.add_child(v)


func _cycle_lock() -> void:
	_stabilizer.counter_rotate_scale = LOCK_MODES[(_lock_idx + 1) % LOCK_MODES.size()]
	_stabilizer.counter_rotate_user_set = true
	sync_gyro_settings()


static func _find_lock_idx(scale: float) -> int:
	var best_idx := 0
	var best_dist := INF
	for i in LOCK_MODES.size():
		var dist := absf(LOCK_MODES[i] - scale)
		if dist < best_dist:
			best_dist = dist
			best_idx = i
	return best_idx


func _cycle_tilt() -> void:
	_tilt_idx = (_tilt_idx + 1) % TILT_ANGLES.size()
	_stabilizer.max_steer_deg = TILT_ANGLES[_tilt_idx]
	_tilt_btn.text = "Max Tilt: %d°" % int(TILT_ANGLES[_tilt_idx])


func _cycle_fusion() -> void:
	_fusion_idx = (_fusion_idx + 1) % FUSION_VALUES.size()
	_stabilizer.gravity_correction = FUSION_VALUES[_fusion_idx]
	_fusion_btn.text = "Fusion: " + FUSION_LABELS[_fusion_idx]


func _toggle_zoom() -> void:
	zoom_compensation = not zoom_compensation
	_zoom_btn.text = "Tilt Zoom Comp: " + ("ON" if zoom_compensation else "OFF")


func _toggle_horizon() -> void:
	show_horizon = not show_horizon
	_horizon_anchor.visible = show_horizon and control_scheme == SCHEME_GYRO
	_horizon_btn.text = "Horizon Bar: " + ("ON" if show_horizon else "OFF")


func _toggle_invert() -> void:
	_stabilizer.invert_gyro = not _stabilizer.invert_gyro
	_invert_btn.text = "Invert Roll: " + ("ON" if _stabilizer.invert_gyro else "OFF")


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


static func _make_mode_choice_button(label: String) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.focus_mode = Control.FOCUS_NONE
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0.0, 62.0)
	btn.add_theme_font_size_override("font_size", 13)
	return btn


static func _style_mode_choice_button(btn: Button, selected: bool) -> void:
	var fg := Palette.INK if selected else Palette.PAPER
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	var st := StyleBoxFlat.new()
	st.bg_color = Palette.SCRAP if selected else Color(0.20, 0.14, 0.12, 0.88)
	st.set_corner_radius_all(8)
	st.set_border_width_all(2)
	st.border_color = Palette.PAPER if selected else Color(0.98, 0.94, 0.87, 0.25)
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", st)
	btn.add_theme_stylebox_override("pressed", st)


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
