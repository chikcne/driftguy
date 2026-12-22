class_name GameHud
extends CanvasLayer

# Responsive Portrait + Landscape Driftguy HUD with True Twin-Stick Touch Controls:
# - Left half of screen: Floating 360° Drive Joystick (direction = steer, distance = analog gas, lift = coast)
# - Right side: floating 1D thumb drift bar (slide left/right to steer & swing the tail)
# - Only 3 action buttons: NITRO, BACK DASH, and BRAKE — all moveable via Settings ("Move Buttons"),
#   persisted separately for Portrait and Landscape orientations.

signal start_pressed
signal retry_pressed
signal pause_pressed
signal resume_pressed
signal smoke_creator_pressed
signal dev_sync_test_requested(url: String)
signal dev_sync_push_requested(url: String)
signal dev_sync_pull_requested(url: String)
signal dev_tuning_changed
signal mute_pressed
signal upgrade_picked(upgrade: Upgrades.UpgradeDef)
signal debug_upgrade_changed(upgrade: Upgrades.UpgradeDef, target_level: int)
signal debug_upgrades_reset
signal debug_time_advanced(delta_seconds: float)
signal debug_train_requested

const LAYOUT_SAVE_PATH := "user://button_layout_v2.cfg"
const DRIFT_PAD_GRIP_ZONE := 0.48

# What the reverse-dash widgets show: main.gd's dash state, as the HUD draws
# it. set_reverse_dash() hands it to both widgets, which keep it in _dash_show.
#
#   READY --dash--> ACTIVE --dash ends--> COOLING --cooldown spent--> READY
#   ACTIVE --the player dies--> READY
const DASH_SHOW_READY := 0
const DASH_SHOW_ACTIVE := 1
const DASH_SHOW_COOLING := 2
const INDICATOR_MAX_RANGE := 185.0
const INDICATOR_CLOSE_RANGE := 30.0
const INDICATOR_CLUSTER_ANGLE := 0.22
const INDICATOR_MAX_COUNT := 16
const INDICATOR_ONSCREEN_PAD := 14.0
const GROUND_FORESHORTENING := 0.8
# What the marker for each warning (EnemySystem.Threat.kind) is called, and
# which of them are drawn in the boss colour.
const THREAT_NAMES := {
	"party": "WAR PARTY",
	"fire": "FIRE PARTY",
	"pursuit": "PURSUIT PACK",
	"boss": "WAR RIG",
	"train": "WAR TRAIN",
	"herd": "DROMEDARY",
	"worm": "SANDWORM",
	"elder": "ELDER WORM",
	"swarm": "SCARAB SWARM",
}
const BOSS_THREATS := ["boss", "train", "worm", "elder"]
const NITRO_BURN_COLOR := Color("#e0f7ff")
const RUSH_SPEED_COLOR := Color("#c9efff")

var touch_nitro_queued := false
var touch_reverse_dash_queued := false

var _root: Control
var _ui_theme: Theme
var _current_phase := GamePhase.TITLE # Mirror of main.gd's phase; picks the screen
var _is_landscape := true

# The modal screen laid over the phase's own screen (_overlay). At most one is
# up, and _set_overlay() is the only place that changes it.
#
#   NONE --Move Controls, on the title or pause screen--> LAYOUT_EDIT --DONE, Esc or Start--> NONE
#   NONE --stats button, on the title or game over screen--> STATS --BACK, or any phase change--> NONE
#   NONE --Debug Menu on the pause screen, or ` / F1--> DEBUG --BACK, Esc, ` / F1, Start, or leaving PAUSED--> NONE
#
# LAYOUT_EDIT hides the phase's screen and shows the bare playing HUD: while
# it is up show_phase() only records the phase, and closing it shows whichever
# phase is current by then. STATS and DEBUG sit on top of the phase's screen;
# neither can be opened over the editor, and both give way to it.
const OVERLAY_NONE := 0
const OVERLAY_LAYOUT_EDIT := 1
const OVERLAY_STATS := 2
const OVERLAY_DEBUG := 3
const OVERLAY_BUILD := 4
const OVERLAY_DEV_MODE := 5
var _overlay := OVERLAY_NONE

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
var _loadout_flow: HFlowContainer
var _pause_loadout_card: PanelContainer
var _enemy_health_bars: EnemyHealthBarsLayer
var _enemy_arrows: Control
var _arrow_pool: Array[IndicatorArrow] = []
var _arrows_used := 0
var _arrows_shown := 0

# Layout edit overlay banner
var _layout_edit_bar: PanelContainer
var _drift_size_label: Label
var _drift_size_slider: HSlider
var _pad_opacity_label: Label
var _pad_opacity_slider: HSlider
var _btn_opacity_label: Label
var _btn_opacity_slider: HSlider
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
var _shown_dash_show := -1
var _rush_tinted := false
var _prewarm_shaders := false
var _threats_layer: Control
var _threat_markers: Array[ThreatMarker] = []

# Screens
var _title_screen: Control
var _title_margin: MarginContainer
var _title_lbl: Label
var _title_btn: Button
var _title_invert_btn: Button
var _levelup_screen: Control
var _levelup_margin: MarginContainer
var _levelup_heading: Label
var _levelup_slots: Label
var _cards_container: BoxContainer
var _pause_screen: Control
var _pause_margin: MarginContainer
var _pause_invert_btn: Button
var _pause_drift_size_btn: Button
var _pause_pad_opacity_btn: Button
var _pause_btn_opacity_btn: Button
var _pause_buttons_btn: Button
var _pause_mute_btn: Button
var _pause_gyro_btn: Button
var _gameover_screen: Control
var _gameover_margin: MarginContainer
var _gameover_survived: Label
var _gameover_kills: Label
var _gameover_level: Label
var _retry_btn: Button
var _gameover_drift_grid: GridContainer
var _stats_screen: Control
var _stats_margin: MarginContainer
var _stats_body: VBoxContainer
var _debug_screen: ColorRect
var _debug_margin: MarginContainer
var _debug_body: VBoxContainer
var _dev_mode_ui: DevModeUi
var _debug_return_to_dev := false
var _build_screen: ColorRect
var _build_margin: MarginContainer
var _build_body: VBoxContainer
var _build_tip_panel: PanelContainer
var _build_tip_style: StyleBoxFlat
var _build_tip_title: Label
var _build_tip_body: Label
var _build_tip_pinned: Control = null
var _build_tip_pinned_data: Array = []
var _debug_rows: Dictionary = {}
var _debug_levels: Dictionary = {}
var _debug_time_s := 0.0
var _debug_time_value: Label
var _debug_time_desc: Label
var _player_stats: PlayerStats

var _choices: Array[Upgrades.UpgradeDef] = []
var _levels_snapshot: Dictionary = {}
var _card_buttons: Array[Button] = []
var _selected_card := 0
var _pulse_clock := 0.0
const LEVEL_UP_TAP_GUARD_S := 0.56
var _levelup_guard := 0.0


class EnemyHealthBarsLayer:
	extends Control

	const BG_COLOR := Color(0.168, 0.114, 0.102, 0.82)
	const FILL_COLOR := Palette.CAR_STRIPE
	const GOLD_FILL_COLOR := Palette.SCRAP
	const GOLD_FLASH_COLOR := Palette.SCRAP_CORE
	const GOLD_TICK_COLOR := Color(Palette.INK.r, Palette.INK.g, Palette.INK.b, 0.52)
	const BORDER_COLOR := Color(Palette.INK.r, Palette.INK.g, Palette.INK.b, 0.94)
	const BOSS_BORDER_COLOR := Palette.SCRAP
	const FLASH_COLOR := Palette.PAPER
	const SCREEN_LIFT := 8.0
	const OFFSCREEN_PAD := 40.0
	const STYLE_ENEMY := 0
	const STYLE_BOSS := 1
	const STYLE_WRECK := 2

	var _xs := PackedFloat32Array()
	var _ys := PackedFloat32Array()
	var _ws := PackedFloat32Array()
	var _hs := PackedFloat32Array()
	var _fracs := PackedFloat32Array()
	var _flinches := PackedFloat32Array()
	var _styles := PackedByteArray()
	var _count := 0
	var _had_bars := false
	# Gyro counter-rotation: each bar turns about its anchor to stay level with the world.
	var view_roll := 0.0

	func clear_bars() -> void:
		_count = 0
		if _had_bars:
			_had_bars = false
			queue_redraw()

	func _push_bar(px: float, py: float, bar_w: float, bar_h: float, frac: float, flinch: float, style: int) -> void:
		if _count >= _xs.size():
			var next_cap := maxi(32, _xs.size() * 2)
			_xs.resize(next_cap)
			_ys.resize(next_cap)
			_ws.resize(next_cap)
			_hs.resize(next_cap)
			_fracs.resize(next_cap)
			_flinches.resize(next_cap)
			_styles.resize(next_cap)
		_xs[_count] = px
		_ys[_count] = py
		_ws[_count] = bar_w
		_hs[_count] = bar_h
		_fracs[_count] = frac
		_flinches[_count] = flinch
		_styles[_count] = style
		_count += 1

	func update_bars(enemies: Array, camera: Camera3D, vp_size: Vector2, loose_bodies: Array = []) -> void:
		_count = 0
		if camera != null and (not enemies.is_empty() or not loose_bodies.is_empty()):
			var inv_cam := camera.global_transform.affine_inverse()
			var cam_proj := camera.get_camera_projection()
			var packed := FastHud.compute_health_bars(enemies, loose_bodies, inv_cam, cam_proj, vp_size)
			var n := packed.size() / 7
			if n > _xs.size():
				var next_cap := maxi(32, n)
				_xs.resize(next_cap)
				_ys.resize(next_cap)
				_ws.resize(next_cap)
				_hs.resize(next_cap)
				_fracs.resize(next_cap)
				_flinches.resize(next_cap)
				_styles.resize(next_cap)
			for i in n:
				var base := i * 7
				_xs[i] = packed[base]
				_ys[i] = packed[base + 1]
				_ws[i] = packed[base + 2]
				_hs[i] = packed[base + 3]
				_fracs[i] = packed[base + 4]
				_flinches[i] = packed[base + 5]
				_styles[i] = int(packed[base + 6])
			_count = n

		if _count > 0 or _had_bars:
			_had_bars = _count > 0
			queue_redraw()

	func _draw() -> void:
		if _count <= 0:
			return
		var rolled := absf(view_roll) > 0.0005
		if not rolled:
			draw_set_transform_matrix(Transform2D.IDENTITY)
		var has_boss := false
		for i in _count:
			if _styles[i] == STYLE_BOSS:
				has_boss = true
				continue
			_draw_bar(i, _styles[i], rolled)
		if has_boss:
			for i in _count:
				if _styles[i] == STYLE_BOSS:
					_draw_bar(i, STYLE_BOSS, rolled)

	func _draw_bar(i: int, style: int, rolled: bool) -> void:
		if rolled:
			var anchor := Vector2(_xs[i], _ys[i])
			draw_set_transform_matrix(Transform2D(-view_roll, anchor) * Transform2D(0.0, -anchor))
		var w := _ws[i]
		var h := _hs[i]
		var x := _xs[i] - w * 0.5
		var y := _ys[i] - SCREEN_LIFT - h
		var rect := Rect2(x, y, w, h)
		draw_rect(rect, BG_COLOR, true)
		var fill_w := clampf(w * _fracs[i], 1.5, w)
		var base_col := GOLD_FILL_COLOR if style == STYLE_WRECK else FILL_COLOR
		var flash_col := GOLD_FLASH_COLOR if style == STYLE_WRECK else FLASH_COLOR
		var fill_col := base_col.lerp(flash_col, _flinches[i] * 0.45)
		draw_rect(Rect2(x, y, fill_w, h), fill_col, true)
		if style == STYLE_WRECK:
			for step_idx in range(1, LooseSystem.WRECK_SCRAP_STEPS):
				var tx := x + w * (float(step_idx) / float(LooseSystem.WRECK_SCRAP_STEPS))
				draw_line(Vector2(tx, y), Vector2(tx, y + h), GOLD_TICK_COLOR, 1.0)
			draw_rect(rect, BORDER_COLOR, false, 1.2)
		elif style == STYLE_BOSS:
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
	# Multi-Touch Layer:
	# - 1st thumb anywhere: Floating Hybrid Drift Pad (steer/drift + pull-down coast/brake while solo)
	# - 2nd thumb anywhere: Dedicated Coast & Brake Pad (1st thumb becomes pure drift pad)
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
	const BTN_RED := Color(0.92, 0.30, 0.24, 0.96)
	const BTN_BLUE := Color(0.11, 0.68, 0.98, 0.96)
	const BTN_BLUE_BURN := Color(0.56, 0.90, 1.0, 1.0)
	const THUMB_DRIFT_HALF_WIDTH_MM := 15.3
	const DRIFT_SCALE_MIN := 0.65
	const DRIFT_SCALE_MAX := 1.65
	const DRIFT_SCALE_DEFAULT := 1.0
	const PAD_OPACITY_MIN := 0.0
	const PAD_OPACITY_MAX := 1.0
	const PAD_OPACITY_DEFAULT := 1.0
	const BTN_OPACITY_MIN := 0.0
	const BTN_OPACITY_MAX := 1.0
	const BTN_OPACITY_DEFAULT := 0.50
	const STICK_DEADZONE_MM := 1.7

	const DEFAULT_PORTRAIT := {
		"nitro": Vector2(0.20, 0.925),
		"brake": Vector2(0.50, 0.925),
		"dash": Vector2(0.80, 0.925),
	}
	const DEFAULT_LANDSCAPE := {
		"nitro": Vector2(0.68, 0.855),
		"brake": Vector2(0.80, 0.855),
		"dash": Vector2(0.92, 0.855),
	}

	var edit_mode := false
	var show_action_buttons := true
	var gyro_steering := false
	var drift_inverted := false
	var drift_scale := DRIFT_SCALE_DEFAULT
	var pad_opacity := PAD_OPACITY_DEFAULT
	var button_opacity := BTN_OPACITY_DEFAULT

	# Live outputs
	# The drift pad is held exactly while a finger owns it (_right_finger).
	var right_active: bool:
		get:
			return _right_finger != NO_FINGER
	var right_axis_x := 0.0

	var dash_held := false
	var nitro_held := false
	var brake_held := false

	# Visual feedback
	var _shown_throttle := 0.0
	var _shown_brake := 0.0
	var _nitro_tanks := 2
	var _nitro_max_tanks := 2
	var _nitro_fill_frac := 0.0
	var _nitro_burning := false
	var _dash_cd_frac := 0.0
	var _dash_show := DASH_SHOW_READY

	# Separate persisted normalized layouts for portrait and landscape
	var _layout_portrait: Dictionary = {}
	var _layout_landscape: Dictionary = {}

	# What each finger on the glass is doing (_finger_owner: finger index -> OWNER_*).
	#
	#   NONE --pressed on a button--> NITRO / BRAKE / DASH --lifted--> NONE
	#   NONE --pressed, or dragged, off the buttons while the drift pad is free--> RIGHT_STICK --lifted--> NONE
	#
	# A finger keeps its job until it lifts. One that lands on the top HUD strip,
	# or anywhere else while another finger has the drift pad, stays NONE (it
	# has no entry) and can still pick the pad up by dragging once it is free.
	const OWNER_NONE := 0
	const OWNER_RIGHT_STICK := 1
	const OWNER_NITRO := 2
	const OWNER_DASH := 3
	const OWNER_BRAKE := 4
	var _finger_owner: Dictionary = {}

	# The floating drift pad. _right_finger is the finger that owns it
	# (the one whose _finger_owner entry is RIGHT_STICK), or NO_FINGER.
	var _right_finger := NO_FINGER
	var _right_origin := Vector2.ZERO
	var _right_knob := Vector2.ZERO
	var _right_radius := 88.0
	var _right_deadzone := 10.0

	# Layout editor drag state
	var _edit_finger := NO_FINGER
	var _edit_key := ""
	var _edit_grab_offset := Vector2.ZERO
	var _safe_left := 0.0
	var _safe_right := 0.0
	var _safe_top := 0.0
	var _safe_bottom := 0.0
	var _edit_top_clearance := 0.0
	var _reserved_rects: Array[Rect2] = []

	func _init() -> void:
		reset_all_layouts(false)
		load_layout()

	func _is_landscape() -> bool:
		return true

	func _active_layout() -> Dictionary:
		return _layout_landscape if _is_landscape() else _layout_portrait

	func set_safe_insets(left: float, right: float, top: float, bottom: float) -> void:
		_safe_left = maxf(0.0, left)
		_safe_right = maxf(0.0, right)
		_safe_top = maxf(0.0, top)
		_safe_bottom = maxf(0.0, bottom)
		queue_redraw()

	func set_edit_top_clearance(y: float) -> void:
		var next_y := maxf(0.0, y)
		if absf(next_y - _edit_top_clearance) > 0.5:
			_edit_top_clearance = next_y
			if edit_mode:
				queue_redraw()

	func set_reserved_rects(rects: Array[Rect2]) -> void:
		_reserved_rects = rects.duplicate()

	func _top_ignore_y() -> float:
		return maxf(82.0 if _is_landscape() else 136.0, _safe_top + 68.0)

	func _edit_min_y() -> float:
		var top_clear := _top_ignore_y()
		if edit_mode and _edit_top_clearance > 0.0:
			top_clear = maxf(top_clear, _edit_top_clearance + 10.0)
		return top_clear + BTN_RADIUS

	func _bottom_safe() -> float:
		return maxf(18.0 if _is_landscape() else 28.0, _safe_bottom + 8.0)

	func _side_safe() -> float:
		return maxf(36.0 if _is_landscape() else 14.0, maxf(_safe_left, _safe_right) + 12.0)

	func set_edit_mode(enabled: bool) -> void:
		edit_mode = enabled
		release_all()
		queue_redraw()

	func reset_current_layout(save_now: bool = true) -> void:
		if _is_landscape():
			_layout_landscape = DEFAULT_LANDSCAPE.duplicate()
		else:
			_layout_portrait = DEFAULT_PORTRAIT.duplicate()
		drift_scale = DRIFT_SCALE_DEFAULT
		pad_opacity = PAD_OPACITY_DEFAULT
		button_opacity = BTN_OPACITY_DEFAULT
		if save_now:
			save_layout()
		queue_redraw()

	func reset_all_layouts(save_now: bool = true) -> void:
		_layout_portrait = DEFAULT_PORTRAIT.duplicate()
		_layout_landscape = DEFAULT_LANDSCAPE.duplicate()
		drift_scale = DRIFT_SCALE_DEFAULT
		pad_opacity = PAD_OPACITY_DEFAULT
		button_opacity = BTN_OPACITY_DEFAULT
		if save_now:
			save_layout()
		queue_redraw()

	func save_layout() -> void:
		var cfg := ConfigFile.new()
		for k: String in ["nitro", "brake", "dash"]:
			cfg.set_value("portrait", k, _layout_portrait[k])
			cfg.set_value("landscape", k, _layout_landscape[k])
		cfg.set_value("settings", "drift_inverted", drift_inverted)
		cfg.set_value("settings", "drift_scale", drift_scale)
		cfg.set_value("settings", "pad_opacity", pad_opacity)
		cfg.set_value("settings", "button_opacity", button_opacity)
		cfg.set_value("settings", "show_action_buttons", show_action_buttons)
		cfg.set_value("settings", "gyro_steering", gyro_steering)
		cfg.save(LAYOUT_SAVE_PATH)

	func load_layout() -> void:
		var cfg := ConfigFile.new()
		if cfg.load(LAYOUT_SAVE_PATH) != OK:
			return
		for k: String in ["nitro", "brake", "dash"]:
			var vp_pos: Variant = cfg.get_value("portrait", k, DEFAULT_PORTRAIT[k])
			if vp_pos is Vector2:
				_layout_portrait[k] = Vector2(clampf(vp_pos.x, 0.06, 0.94), clampf(vp_pos.y, 0.14, 0.96))
			var vl_pos: Variant = cfg.get_value("landscape", k, DEFAULT_LANDSCAPE[k])
			if vl_pos is Vector2:
				_layout_landscape[k] = Vector2(clampf(vl_pos.x, 0.06, 0.94), clampf(vl_pos.y, 0.16, 0.94))
		var saved_inv: Variant = cfg.get_value("settings", "drift_inverted", false)
		if saved_inv is bool:
			drift_inverted = saved_inv
		var saved_drift_scale: Variant = cfg.get_value("settings", "drift_scale", DRIFT_SCALE_DEFAULT)
		if saved_drift_scale is float or saved_drift_scale is int:
			drift_scale = clampf(float(saved_drift_scale), DRIFT_SCALE_MIN, DRIFT_SCALE_MAX)
		var saved_opacity: Variant = cfg.get_value("settings", "pad_opacity", PAD_OPACITY_DEFAULT)
		if saved_opacity is float or saved_opacity is int:
			pad_opacity = clampf(float(saved_opacity), PAD_OPACITY_MIN, PAD_OPACITY_MAX)
		var saved_btn_opacity: Variant = cfg.get_value("settings", "button_opacity", BTN_OPACITY_DEFAULT)
		if saved_btn_opacity is float or saved_btn_opacity is int:
			button_opacity = clampf(float(saved_btn_opacity), BTN_OPACITY_MIN, BTN_OPACITY_MAX)
		var saved_btns: Variant = cfg.get_value("settings", "show_action_buttons", true)
		if saved_btns is bool:
			show_action_buttons = saved_btns
		var saved_gyro: Variant = cfg.get_value("settings", "gyro_steering", false)
		if saved_gyro is bool:
			gyro_steering = saved_gyro

	func set_drift_scale(scale_val: float, save_now: bool = true) -> void:
		var next_scale := clampf(scale_val, DRIFT_SCALE_MIN, DRIFT_SCALE_MAX)
		if absf(drift_scale - next_scale) < 0.001:
			return
		drift_scale = next_scale
		_right_radius = _calc_right_radius()
		_right_deadzone = minf(STICK_DEADZONE_MM * _units_per_mm(), _right_radius * 0.14)
		if save_now:
			save_layout()
		queue_redraw()

	func set_pad_opacity(opacity_val: float, save_now: bool = true) -> void:
		var next_opacity := clampf(opacity_val, PAD_OPACITY_MIN, PAD_OPACITY_MAX)
		if absf(pad_opacity - next_opacity) < 0.001:
			return
		pad_opacity = next_opacity
		if save_now:
			save_layout()
		queue_redraw()

	func set_button_opacity(opacity_val: float, save_now: bool = true) -> void:
		var next_opacity := clampf(opacity_val, BTN_OPACITY_MIN, BTN_OPACITY_MAX)
		if absf(button_opacity - next_opacity) < 0.001:
			return
		button_opacity = next_opacity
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

	func set_gyro_steering(enabled: bool, save_now: bool = true) -> void:
		if gyro_steering == enabled:
			return
		gyro_steering = enabled
		if save_now:
			save_layout()

	func set_show_action_buttons(enabled: bool, save_now: bool = true) -> void:
		if show_action_buttons == enabled:
			return
		show_action_buttons = enabled
		if not show_action_buttons:
			dash_held = false
			nitro_held = false
			brake_held = false
			if _edit_key == "nitro" or _edit_key == "brake" or _edit_key == "dash":
				_edit_finger = NO_FINGER
				_edit_key = ""
		if save_now:
			save_layout()
		queue_redraw()

	func set_feedback(throttle_level: float, brake_level: float) -> void:
		var t := clampf(throttle_level, 0.0, 1.0)
		var b := clampf(brake_level, 0.0, 1.0)
		if absf(t - _shown_throttle) > 0.02 or absf(b - _shown_brake) > 0.02:
			_shown_throttle = t
			_shown_brake = b
			if brake_held:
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
		var frac := 1.0 - clampf(cooldown / maxf(0.01, max_cooldown), 0.0, 1.0) if dash_show == DASH_SHOW_COOLING else 0.0
		if dash_show != _dash_show or absf(frac - _dash_cd_frac) > 0.005:
			_dash_show = dash_show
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

	func _is_button_pos_clear(pos: Vector2, key: String) -> bool:
		var pad_r := BTN_RADIUS + 8.0
		for rect in _reserved_rects:
			if rect.grow(pad_r).has_point(pos):
				return false
		var min_sep := BTN_RADIUS * 2.0 + 10.0
		for other_key: String in ["nitro", "brake", "dash"]:
			if other_key == key:
				continue
			if pos.distance_to(get_button_center(other_key)) < min_sep:
				return false
		return true

	func _snap_to_edit_grid(px: Vector2, vp: Vector2, key: String = "") -> Vector2:
		var side := _side_safe()
		var min_x := BTN_RADIUS + side
		var max_x := vp.x - BTN_RADIUS - side
		var min_y := _edit_min_y()
		var max_y := vp.y - _bottom_safe() - BTN_RADIUS
		if max_y < min_y:
			min_y = _top_ignore_y() + BTN_RADIUS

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
		var candidate := Vector2(clampf(sx, min_x, max_x), clampf(sy, min_y, max_y))
		if key == "" or _is_button_pos_clear(candidate, key):
			return candidate

		var k_min := int(ceilf((min_x - mid_x) / EDIT_GRID_STEP))
		var k_max := int(floorf((max_x - mid_x) / EDIT_GRID_STEP))
		var j_min := int(ceilf(min_y / EDIT_GRID_STEP))
		var j_max := int(floorf(max_y / EDIT_GRID_STEP))
		var best := candidate
		var best_d2 := INF
		for k in range(k_min, k_max + 1):
			var gx := mid_x + float(k) * EDIT_GRID_STEP
			for j in range(j_min, j_max + 1):
				var gy := float(j) * EDIT_GRID_STEP
				var p := Vector2(gx, gy)
				var d2 := p.distance_squared_to(px)
				if d2 < best_d2 and _is_button_pos_clear(p, key):
					best_d2 = d2
					best = p
		return best

	func set_button_center(key: String, px: Vector2) -> void:
		var vp := size
		if vp.x < 10.0 or vp.y < 10.0:
			vp = Vector2(590.0, 1278.0)
		var snapped := _snap_to_edit_grid(px, vp, key)
		var norm := Vector2(snapped.x / vp.x, snapped.y / vp.y)
		if _is_landscape():
			_layout_landscape[key] = norm
		else:
			_layout_portrait[key] = norm
		queue_redraw()

	func release_all() -> void:
		_finger_owner.clear()
		_right_finger = NO_FINGER
		right_axis_x = 0.0
		_right_knob = Vector2.ZERO
		_edit_finger = NO_FINGER
		_edit_key = ""
		dash_held = false
		nitro_held = false
		brake_held = false
		queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
			release_all()

	func _hit_button(pos: Vector2, extra_pad: float = HIT_PAD) -> String:
		if not show_action_buttons:
			return ""
		var best := ""
		var best_dist := INF
		for k: String in ["nitro", "brake", "dash"]:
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
			if hit == "nitro":
				_finger_owner[idx] = OWNER_NITRO
				nitro_triggered.emit()
			elif hit == "brake":
				_finger_owner[idx] = OWNER_BRAKE
			else:
				_finger_owner[idx] = OWNER_DASH
				dash_triggered.emit()
			_recompute_buttons()
			return

		# 2. Ignore top HUD strip
		if pos.y < _top_ignore_y():
			return

		# 3. Floating Drift Pad anywhere on the screen
		if _right_finger == NO_FINGER:
			_finger_owner[idx] = OWNER_RIGHT_STICK
			_grab_right(idx, pos)

	func _handle_play_drag(idx: int, pos: Vector2) -> void:
		var owner: int = _finger_owner.get(idx, OWNER_NONE)
		match owner:
			OWNER_RIGHT_STICK:
				_follow_right(pos)
			OWNER_NONE:
				if pos.y >= _top_ignore_y() and _hit_button(pos) == "":
					if _right_finger == NO_FINGER:
						_finger_owner[idx] = OWNER_RIGHT_STICK
						_grab_right(idx, pos)

	func _handle_play_release(idx: int) -> void:
		var owner: int = _finger_owner.get(idx, OWNER_NONE)
		_finger_owner.erase(idx)
		match owner:
			OWNER_NITRO, OWNER_BRAKE, OWNER_DASH:
				_recompute_buttons()
			OWNER_RIGHT_STICK:
				_right_finger = NO_FINGER
				right_axis_x = 0.0
				_right_knob = Vector2.ZERO
				queue_redraw()

	func _recompute_buttons() -> void:
		var dsh := false
		var ni := false
		var brk := false
		for owner: int in _finger_owner.values():
			if owner == OWNER_DASH:
				dsh = true
			elif owner == OWNER_NITRO:
				ni = true
			elif owner == OWNER_BRAKE:
				brk = true
		dash_held = dsh
		nitro_held = ni
		brake_held = brk
		queue_redraw()

	func _units_per_mm() -> float:
		var short_side := minf(size.x, size.y)
		var ppu := get_viewport().get_final_transform().get_scale().x
		var dpi := DisplayServer.screen_get_dpi(DisplayServer.window_get_current_screen())
		if ppu <= 0.0 or dpi <= 0:
			return maxf(1.0, short_side) / FALLBACK_SHORT_MM
		return float(dpi) / MM_PER_INCH / ppu

	func _calc_right_radius() -> float:
		var short_side := minf(size.x, size.y)
		if short_side < 10.0:
			short_side = 590.0
		var upm := _units_per_mm()
		var base_r := clampf(THUMB_DRIFT_HALF_WIDTH_MM * upm, short_side * 0.119, short_side * 0.204)
		return clampf(base_r * drift_scale, short_side * 0.075, short_side * 0.34)

	func _grab_right(finger: int, at: Vector2) -> void:
		var upm := _units_per_mm()
		_right_radius = _calc_right_radius()
		_right_deadzone = minf(STICK_DEADZONE_MM * upm, _right_radius * 0.14)
		_right_finger = finger
		_right_origin = at
		_right_knob = Vector2.ZERO
		right_axis_x = 0.0
		queue_redraw()

	func _follow_right(pos: Vector2) -> void:
		var dx := clampf(pos.x - _right_origin.x, -_right_radius, _right_radius)
		_right_knob = Vector2(dx, 0.0)
		var adx := absf(dx)
		if adx <= _right_deadzone:
			right_axis_x = 0.0
		else:
			var mag := clampf((adx - _right_deadzone) / maxf(1.0, _right_radius - _right_deadzone), 0.0, 1.0)
			right_axis_x = signf(dx) * mag
		queue_redraw()

	func _draw() -> void:
		var font := ThemeDB.fallback_font

		# 1. Floating right drift bar
		if edit_mode:
			_draw_edit_grid()
			_draw_right_drift_preview(font)
		elif _right_finger != NO_FINGER:
			_draw_right_thumb_slider()

		# 2. Moveable Minimal Transparent Action Buttons (NITRO, BRAKE, BACK DASH)
		if show_action_buttons:
			_draw_nitro_button(get_button_center("nitro"), edit_mode and _edit_key == "nitro")
			_draw_brake_button(get_button_center("brake"), edit_mode and _edit_key == "brake")
			_draw_dash_button(get_button_center("dash"), edit_mode and _edit_key == "dash")

	func _draw_edit_grid() -> void:
		var side := _side_safe()
		var min_x := BTN_RADIUS + side
		var max_x := size.x - BTN_RADIUS - side
		var min_y := _edit_min_y()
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

	func _with_pad_alpha(col: Color) -> Color:
		return Color(col.r, col.g, col.b, col.a * pad_opacity)

	func _with_btn_alpha(col: Color) -> Color:
		return Color(col.r, col.g, col.b, col.a * button_opacity)

	func _draw_right_drift_preview(font: Font) -> void:
		var r := _calc_right_radius()
		var track_h := 29.0
		var half_h := track_h * 0.5
		var min_center_y := (_edit_top_clearance + half_h + 36.0) if _edit_top_clearance > 0.0 else (size.y * 0.55)
		var max_center_y := maxf(min_center_y, size.y - _bottom_safe() - half_h - 14.0)
		var center_y := clampf(maxf(size.y * (0.62 if _is_landscape() else 0.58), min_center_y), min_center_y, max_center_y)
		var center := Vector2(size.x * 0.5, center_y)
		var pct := int(round(drift_scale * 100.0))
		var max_half_w := maxf(24.0, minf(center.x - 16.0, size.x - 16.0 - center.x))
		var draw_r := minf(r, max_half_w)
		var left_pt := Vector2(center.x - draw_r, center.y)
		var right_pt := Vector2(center.x + draw_r, center.y)
		if pad_opacity > 0.001:
			var backing := _with_pad_alpha(Color(0.28, 0.10, 0.09, 0.30))
			var stripe := _with_pad_alpha(Palette.CAR_STRIPE)
			draw_rect(Rect2(left_pt.x, center.y - half_h, draw_r * 2.0, track_h), backing)
			draw_circle(left_pt, half_h, backing)
			draw_circle(right_pt, half_h, backing)
			draw_line(Vector2(left_pt.x, center.y - half_h), Vector2(right_pt.x, center.y - half_h), stripe, 2.8, true)
			draw_line(Vector2(left_pt.x, center.y + half_h), Vector2(right_pt.x, center.y + half_h), stripe, 2.8, true)
			draw_arc(left_pt, half_h, PI * 0.5, PI * 1.5, 16, stripe, 2.8, true)
			draw_arc(right_pt, half_h, -PI * 0.5, PI * 0.5, 16, stripe, 2.8, true)
			draw_line(Vector2(center.x, center.y - half_h + 5.0), Vector2(center.x, center.y + half_h - 5.0), _with_pad_alpha(Color(0.984, 0.945, 0.875, 0.45)), 2.0, true)
			draw_circle(center, 19.0, _with_pad_alpha(Color(Palette.CAR_STRIPE.r, Palette.CAR_STRIPE.g, Palette.CAR_STRIPE.b, 0.82)))
			draw_arc(center, 19.0, 0.0, TAU, 32, _with_pad_alpha(Palette.INK), 2.2, true)
		var lbl := "DRIFT BAR %d%%" % pct
		var ts := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
		draw_string(font, Vector2(center.x - ts.x * 0.5, center.y - half_h - 14.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.CAR_STRIPE)

	func _draw_right_thumb_slider() -> void:
		if pad_opacity <= 0.001:
			return
		var abs_x := absf(right_axis_x)
		var active_tail := abs_x > DRIFT_PAD_GRIP_ZONE
		var active_steer := abs_x > 0.05 and not active_tail
		var accent := _with_pad_alpha(Palette.CAR_STRIPE if active_tail else (Palette.SCRAP if active_steer else Color(0.984, 0.945, 0.875, 0.76)))
		var half_w := _right_radius
		var track_h := 29.0
		var half_h := track_h * 0.5
		var draw_origin := _right_origin
		var min_ox := half_w + 10.0
		var max_ox := size.x - half_w - 10.0
		if max_ox >= min_ox:
			draw_origin.x = clampf(draw_origin.x, min_ox, max_ox)
		var left_pt := Vector2(draw_origin.x - half_w, draw_origin.y)
		var right_pt := Vector2(draw_origin.x + half_w, draw_origin.y)

		# Pill rail backing + end caps
		var backing := _with_pad_alpha(Color(0.28, 0.10, 0.09, 0.30))
		draw_rect(Rect2(left_pt.x, draw_origin.y - half_h, half_w * 2.0, track_h), backing)
		draw_circle(left_pt, half_h, backing)
		draw_circle(right_pt, half_h, backing)

		# Rail outline
		var rail_col := Color(Palette.CAR_STRIPE.r, Palette.CAR_STRIPE.g, Palette.CAR_STRIPE.b, 0.68 if active_tail else 0.36)
		if active_steer:
			rail_col = Color(Palette.SCRAP.r, Palette.SCRAP.g, Palette.SCRAP.b, 0.62)
		rail_col = _with_pad_alpha(rail_col)
		var rail_w := 3.0 if (active_tail or active_steer) else 2.2
		draw_line(Vector2(left_pt.x, draw_origin.y - half_h), Vector2(right_pt.x, draw_origin.y - half_h), rail_col, rail_w, true)
		draw_line(Vector2(left_pt.x, draw_origin.y + half_h), Vector2(right_pt.x, draw_origin.y + half_h), rail_col, rail_w, true)
		draw_arc(left_pt, half_h, PI * 0.5, PI * 1.5, 16, rail_col, rail_w, true)
		draw_arc(right_pt, half_h, -PI * 0.5, PI * 0.5, 16, rail_col, rail_w, true)

		# Center tick mark
		draw_line(
			Vector2(draw_origin.x, draw_origin.y - half_h + 5.0),
			Vector2(draw_origin.x, draw_origin.y + half_h - 5.0),
			_with_pad_alpha(Color(0.984, 0.945, 0.875, 0.42)),
			2.0,
			true,
		)

		# Dual-zone grip-steer / drift divider ticks
		var split_dx := half_w * DRIFT_PAD_GRIP_ZONE
		var split_col := _with_pad_alpha(Color(Palette.SCRAP.r, Palette.SCRAP.g, Palette.SCRAP.b, 0.55))
		draw_line(Vector2(draw_origin.x - split_dx, draw_origin.y - half_h + 3.0), Vector2(draw_origin.x - split_dx, draw_origin.y + half_h - 3.0), split_col, 1.8, true)
		draw_line(Vector2(draw_origin.x + split_dx, draw_origin.y - half_h + 3.0), Vector2(draw_origin.x + split_dx, draw_origin.y + half_h - 3.0), split_col, 1.8, true)

		# Left / right directional chevrons inside rail ends
		var l_col := _with_pad_alpha(Palette.PAPER if right_axis_x < -0.05 else Color(0.984, 0.945, 0.875, 0.32))
		var r_col := _with_pad_alpha(Palette.PAPER if right_axis_x > 0.05 else Color(0.984, 0.945, 0.875, 0.32))
		var lx := left_pt.x + 2.0
		draw_line(Vector2(lx + 6.0, draw_origin.y - 6.0), Vector2(lx - 2.0, draw_origin.y), l_col, 2.2, true)
		draw_line(Vector2(lx + 6.0, draw_origin.y + 6.0), Vector2(lx - 2.0, draw_origin.y), l_col, 2.2, true)
		var rx_end := right_pt.x - 2.0
		draw_line(Vector2(rx_end - 6.0, draw_origin.y - 6.0), Vector2(rx_end + 2.0, draw_origin.y), r_col, 2.2, true)
		draw_line(Vector2(rx_end - 6.0, draw_origin.y + 6.0), Vector2(rx_end + 2.0, draw_origin.y), r_col, 2.2, true)

		# Active horizontal fill from center to knob.x
		var knob := draw_origin + _right_knob
		if active_tail or active_steer:
			var fill_x := minf(draw_origin.x, knob.x)
			var fill_w := absf(knob.x - draw_origin.x)
			var fill_col := Color(Palette.CAR_STRIPE.r, Palette.CAR_STRIPE.g, Palette.CAR_STRIPE.b, 0.78) if active_tail else Color(Palette.SCRAP.r, Palette.SCRAP.g, Palette.SCRAP.b, 0.72)
			draw_rect(Rect2(fill_x, draw_origin.y - 7.0, fill_w, 14.0), _with_pad_alpha(fill_col))

		# Sliding thumb knob
		var ink_col := _with_pad_alpha(Palette.INK)
		draw_circle(knob, 19.0, accent)
		draw_arc(knob, 19.0, 0.0, TAU, 32, ink_col, 2.3, true)
		draw_line(Vector2(knob.x - 4.2, knob.y - 5.0), Vector2(knob.x - 4.2, knob.y + 5.0), ink_col, 1.8, true)
		draw_line(Vector2(knob.x + 4.2, knob.y - 5.0), Vector2(knob.x + 4.2, knob.y + 5.0), ink_col, 1.8, true)

	func _draw_nitro_button(center: Vector2, selected_edit: bool) -> void:
		if button_opacity > 0.001:
			var slots := maxi(1, _nitro_max_tanks)
			var filled := clampi(_nitro_tanks, 0, slots)
			var has_charge := filled > 0 or _nitro_burning
			var blue_col := _with_btn_alpha(BTN_BLUE_BURN if _nitro_burning else BTN_BLUE)
			var grey_col := _with_btn_alpha(BTN_GREY)
			var icon_col := blue_col if has_charge else grey_col

			# Transparent interior; whisper-light feedback tint only while pressed or burning
			if nitro_held or _nitro_burning:
				var tint_a := (0.16 if _nitro_burning else 0.12) * button_opacity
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
					draw_arc(center, BTN_RADIUS, a0, a1, pts_per_seg, grey_col, 3.2, true)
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

	func _draw_brake_button(center: Vector2, selected_edit: bool) -> void:
		if button_opacity > 0.001:
			var icon_col := _with_btn_alpha(BTN_RED)
			var fill_frac := clampf(_shown_brake, 0.0, 1.0)

			# Transparent interior; whisper-light crimson tint while held
			if brake_held:
				draw_circle(center, BTN_RADIUS, Color(BTN_RED.r, BTN_RED.g, BTN_RED.b, (0.14 + 0.08 * fill_frac) * button_opacity))

			# Circular outline matching Nitro & Back Dash + live pressure arc while held
			draw_arc(center, BTN_RADIUS, 0.0, TAU, 56, Color(BTN_RED.r, BTN_RED.g, BTN_RED.b, (0.55 if brake_held else 0.92) * button_opacity), 3.8, true)
			if brake_held and fill_frac > 0.01:
				draw_arc(center, BTN_RADIUS, -PI * 0.5, -PI * 0.5 + TAU * fill_frac, 48, icon_col, 4.8, true)

			# Minimal geometric automotive brake symbol: ((O))
			draw_arc(center, 10.5, 0.0, TAU, 28, icon_col, 3.4, true)
			draw_arc(center, 17.5, -0.78, 0.78, 16, icon_col, 3.6, true)
			draw_arc(center, 17.5, PI - 0.78, PI + 0.78, 16, icon_col, 3.6, true)

		if edit_mode:
			draw_arc(center, BTN_RADIUS + 6.0, 0.0, TAU, 36, Palette.SCRAP if selected_edit else Color(0.984, 0.945, 0.875, 0.58), 2.0, true)

	func _draw_dash_button(center: Vector2, selected_edit: bool) -> void:
		if button_opacity > 0.001:
			var ready := _dash_show == DASH_SHOW_READY
			var brown_col := _with_btn_alpha(BTN_BROWN)
			var grey_col := _with_btn_alpha(BTN_GREY)
			var icon_col := brown_col if ready else grey_col

			# Transparent interior; whisper-light tint only while actively held
			if dash_held:
				draw_circle(center, BTN_RADIUS, Color(icon_col.r, icon_col.g, icon_col.b, 0.12 * button_opacity))

			# Circular outline: fully brown when ready; grey base + brown recharging arc while on cooldown
			if ready:
				draw_arc(center, BTN_RADIUS, 0.0, TAU, 56, brown_col, 4.4 if dash_held else 3.8, true)
			else:
				draw_arc(center, BTN_RADIUS, 0.0, TAU, 56, grey_col, 3.4, true)
				if _dash_show == DASH_SHOW_COOLING and _dash_cd_frac > 0.005:
					draw_arc(center, BTN_RADIUS, -PI * 0.5, -PI * 0.5 + TAU * _dash_cd_frac, 48, brown_col, 4.0, true)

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
	# Gyro counter-rotation of the 3D view; the visor turns with it about the car.
	var _view_roll := 0.0

	var _nitro_tanks := 2
	var _nitro_max_tanks := 2
	var _nitro_fill := 0.0
	var _nitro_burning := false
	var _nitro_pop := 0.0

	var _dash_cd_frac := 1.0
	var _dash_show := DASH_SHOW_READY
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

	func set_view_roll(roll: float) -> void:
		if absf(roll - _view_roll) > 0.0005:
			_view_roll = roll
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
		var frac := 1.0 - clampf(cooldown / maxf(0.01, max_cooldown), 0.0, 1.0) if dash_show == DASH_SHOW_COOLING else 1.0
		var changed := dash_show != _dash_show or absf(frac - _dash_cd_frac) > 0.005
		# The arc pops as a dash starts and as the cooldown finishes.
		var recharged := _dash_show == DASH_SHOW_COOLING and dash_show == DASH_SHOW_READY
		var started := dash_show == DASH_SHOW_ACTIVE and _dash_show != DASH_SHOW_ACTIVE
		if recharged or started:
			_dash_pop = 1.0
		_dash_show = dash_show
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
		if _nitro_burning or _dash_show == DASH_SHOW_ACTIVE:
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
		# Turn the arcs and health bar with the counter-rotated world (same
		# sense as the threat markers), pivoting on the car. The speedometer
		# stays upright on screen.
		var roll_xf := Transform2D.IDENTITY
		if absf(_view_roll) > 0.0005:
			roll_xf = Transform2D(-_view_roll, _car_screen) * Transform2D(0.0, -_car_screen)
		draw_set_transform_matrix(roll_xf)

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
		var dash_ready := _dash_show == DASH_SHOW_READY
		var right_alpha := (0.46 + _dash_pop * 0.50) if dash_ready else 0.90

		draw_arc(c, radius, right_top, right_bot, 24, Color(HALO_COL.r, HALO_COL.g, HALO_COL.b, HALO_COL.a * right_alpha), halo_w, true)
		draw_arc(c, radius, right_top, right_bot, 24, Color(TRACK_COL.r, TRACK_COL.g, TRACK_COL.b, TRACK_COL.a * right_alpha), track_w, true)
		_draw_visor_tick(c, radius, right_bot, 5.5, right_alpha)
		_draw_visor_tick(c, radius, right_top, 5.5, right_alpha)

		if _dash_show == DASH_SHOW_ACTIVE:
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

		# === TOP-RIGHT PROJECTED SPEEDOMETER: 30^KM/H (follows the visor, always upright) ===
		draw_set_transform_matrix(Transform2D.IDENTITY)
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
		draw_set_transform_matrix(roll_xf)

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
	var view_roll := 0.0 # Popups rise along the counter-rotated world's "up".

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
		if absf(view_roll) > 0.0005:
			draw_set_transform_matrix(Transform2D(-view_roll, _anchor) * Transform2D(0.0, -_anchor))
		else:
			draw_set_transform_matrix(Transform2D.IDENTITY)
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


class SmokeSwatch:
	extends Control
	var cloud_color: Color = Color(0.96, 0.95, 0.92)
	var glow_amount: float = 0.0
	var comp_colors: Array[Color] = []

	func _init() -> void:
		custom_minimum_size = Vector2(72.0, 72.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.34
		# Emissive glow halo behind the smoke lump
		if glow_amount > 0.02:
			var halo_col := Color(cloud_color.r, cloud_color.g, cloud_color.b, clampf(glow_amount * 0.65, 0.10, 0.34))
			draw_circle(c, r * 1.48, halo_col)
			draw_circle(c, r * 1.24, Color(cloud_color.r, cloud_color.g, cloud_color.b, halo_col.a * 0.8))
		# Soft dark base ring
		var shadow_col := cloud_color.darkened(0.42)
		var mid_col := cloud_color.darkened(0.14)
		var hi_col := cloud_color.lightened(0.28)
		var puffs := [
			[Vector2(-r * 0.52, r * 0.22), r * 0.64],
			[Vector2(r * 0.54, r * 0.20), r * 0.62],
			[Vector2(0.0, r * 0.26), r * 0.72],
			[Vector2(-r * 0.26, -r * 0.24), r * 0.68],
			[Vector2(r * 0.28, -r * 0.20), r * 0.62],
			[Vector2(0.0, -r * 0.04), r * 0.76],
		]
		for p in puffs:
			draw_circle(c + p[0] + Vector2(0.0, 3.0), p[1], shadow_col)
		for p in puffs:
			draw_circle(c + p[0], p[1] * 0.94, mid_col)
		draw_circle(c + Vector2(-r * 0.14, -r * 0.22), r * 0.54, cloud_color)
		draw_circle(c + Vector2(r * 0.22, -r * 0.16), r * 0.44, cloud_color)
		draw_circle(c + Vector2(-r * 0.20, -r * 0.32), r * 0.28, hi_col)
		# Small ingredient color dots orbiting the bottom edge
		if comp_colors.size() >= 2:
			var n := comp_colors.size()
			var spacing := 14.0
			var start_x := c.x - float(n - 1) * spacing * 0.5
			var dot_y := size.y - 7.0
			for i in n:
				var pos := Vector2(start_x + float(i) * spacing, dot_y)
				draw_circle(pos, 5.2, Color(0.12, 0.08, 0.07, 0.95))
				draw_circle(pos, 3.8, comp_colors[i])


func setup() -> void:
	layer = 10

	_root = Control.new()
	if _ui_theme != null:
		_root.theme = _ui_theme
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
	_build_debug_screen()
	_build_build_screen()
	_build_dev_mode_screen()
	_root.add_child(_pause_btn)

	get_viewport().size_changed.connect(_apply_responsive_layout)
	_apply_responsive_layout()
	_sync_drift_inverted_ui()
	_sync_drift_scale_ui()
	_sync_pad_opacity_ui()
	_sync_button_opacity_ui()
	_sync_action_buttons_ui()
	_sync_gyro_ui()


func apply_ui_theme(ui_theme: Theme) -> void:
	_ui_theme = ui_theme
	if _root != null:
		_root.theme = ui_theme


func play_ui_confirm() -> void:
	if _root != null:
		_root.play_theme_sound(_root.get_theme_sound(&"pressed_sound", &"CtaButton"))


func play_ui_back() -> void:
	if _root != null:
		_root.play_theme_sound(_root.get_theme_sound(&"pressed_sound", &"BackButton"))


func _process(delta: float) -> void:
	_pulse_clock += delta
	if _levelup_guard > 0.0:
		_levelup_guard = maxf(0.0, _levelup_guard - delta)
		if _levelup_guard <= 0.0:
			for card in _card_buttons:
				if is_instance_valid(card):
					card.mouse_filter = Control.MOUSE_FILTER_STOP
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
	var landscape := true
	var changed := landscape != _is_landscape
	_is_landscape = landscape

	var safe_left := 0.0
	var safe_right := 0.0
	var safe_top := 0.0
	var safe_bottom := 0.0
	var safe_rect := DisplayServer.get_display_safe_area()
	var win_sz := Vector2(DisplayServer.window_get_size())
	if win_sz.x > 0.0 and win_sz.y > 0.0 and safe_rect.size.x > 0 and safe_rect.size.y > 0:
		var sx := vp.x / win_sz.x
		var sy := vp.y / win_sz.y
		safe_left = maxf(0.0, float(safe_rect.position.x) * sx)
		safe_right = maxf(0.0, float(win_sz.x - float(safe_rect.position.x + safe_rect.size.x)) * sx)
		safe_top = maxf(0.0, float(safe_rect.position.y) * sy)
		safe_bottom = maxf(0.0, float(win_sz.y - float(safe_rect.position.y + safe_rect.size.y)) * sy)

	# Keep symmetric horizontal clearance so menus stay centered and never hit the iPhone notch / Dynamic Island.
	var notch_side := maxf(safe_left, safe_right)
	var top_safe := maxf(10.0 if landscape else 80.0, safe_top)
	var side_safe := maxf(56.0 if landscape else 16.0, notch_side + 14.0)
	var bottom_safe := maxf(18.0 if landscape else 28.0, safe_bottom + 8.0)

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
		if _touch_layer != null:
			var pause_rect := Rect2(p_left, vp.y - p_bottom - p_h, p_w, p_h)
			_touch_layer.set_reserved_rects([pause_rect])

	if _touch_layer != null:
		_touch_layer.set_safe_insets(safe_left, safe_right, safe_top, safe_bottom)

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
	_layout_edit_bar.offset_top = top_safe + 8.0
	_layout_edit_bar.offset_bottom = top_safe + 8.0
	if _touch_layer != null:
		_touch_layer.set_edit_top_clearance(_layout_edit_bar.get_rect().end.y)

	if _car_arcs != null:
		_car_arcs.queue_redraw()

	# Menu screens safe-area margins (clear iPhone notch / Dynamic Island & home indicator)
	var menu_side := int(ceil(side_safe + 12.0))
	var menu_top := int(ceil(maxf(20.0, top_safe + 10.0)))
	var menu_bot := int(ceil(maxf(18.0, bottom_safe + 4.0)))

	# Title screen spacing
	_title_margin.add_theme_constant_override("margin_left", int(ceil(side_safe + 16.0)))
	_title_margin.add_theme_constant_override("margin_right", int(ceil(side_safe + 16.0)))
	_title_margin.add_theme_constant_override("margin_top", maxi(menu_top, 24 if landscape else 76))
	_title_margin.add_theme_constant_override("margin_bottom", maxi(menu_bot, 24 if landscape else 56))
	_title_lbl.add_theme_font_size_override("font_size", 58 if landscape else 68)

	# Level-up screen orientation
	_levelup_margin.add_theme_constant_override("margin_left", int(ceil(side_safe + 8.0)))
	_levelup_margin.add_theme_constant_override("margin_right", int(ceil(side_safe + 8.0)))
	_levelup_margin.add_theme_constant_override("margin_top", maxi(menu_top, 20 if landscape else 70))
	_levelup_margin.add_theme_constant_override("margin_bottom", maxi(menu_bot, 20 if landscape else 44))
	_levelup_heading.add_theme_font_size_override("font_size", 36 if landscape else 30)

	if _pause_margin != null:
		_pause_margin.add_theme_constant_override("margin_left", menu_side)
		_pause_margin.add_theme_constant_override("margin_right", menu_side)
		_pause_margin.add_theme_constant_override("margin_top", maxi(menu_top, 36))
		_pause_margin.add_theme_constant_override("margin_bottom", maxi(menu_bot, 28))
	if _gameover_margin != null:
		_gameover_margin.add_theme_constant_override("margin_left", menu_side)
		_gameover_margin.add_theme_constant_override("margin_right", menu_side)
		_gameover_margin.add_theme_constant_override("margin_top", menu_top)
		_gameover_margin.add_theme_constant_override("margin_bottom", menu_bot)
	if _stats_margin != null:
		_stats_margin.add_theme_constant_override("margin_left", menu_side)
		_stats_margin.add_theme_constant_override("margin_right", menu_side)
		_stats_margin.add_theme_constant_override("margin_top", maxi(menu_top, 24))
		_stats_margin.add_theme_constant_override("margin_bottom", maxi(menu_bot, 22))
	if _debug_margin != null:
		_debug_margin.add_theme_constant_override("margin_left", menu_side)
		_debug_margin.add_theme_constant_override("margin_right", menu_side)
		_debug_margin.add_theme_constant_override("margin_top", menu_top)
		_debug_margin.add_theme_constant_override("margin_bottom", menu_bot)
	if _build_margin != null:
		_build_margin.add_theme_constant_override("margin_left", menu_side)
		_build_margin.add_theme_constant_override("margin_right", menu_side)
		_build_margin.add_theme_constant_override("margin_top", menu_top)
		_build_margin.add_theme_constant_override("margin_bottom", menu_bot)
	if _dev_mode_ui != null:
		_dev_mode_ui.apply_margins(menu_side, menu_top, menu_bot)

	if changed and _touch_layer != null:
		_touch_layer.release_all()
	if changed and _levelup_screen.visible and not _choices.is_empty():
		open_level_up(_choices, _levels_snapshot)
	_touch_layer.queue_redraw()


func get_touch_layer() -> TwinStickTouchLayer:
	return _touch_layer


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


# Tilt-the-phone steering with the view counter-rotated by 75% of the tilt.
func is_gyro_steering() -> bool:
	return _touch_layer.gyro_steering if _touch_layer != null else false


func toggle_gyro_steering() -> void:
	if _touch_layer != null:
		_touch_layer.set_gyro_steering(not _touch_layer.gyro_steering, true)
	_sync_gyro_ui()


func _sync_gyro_ui() -> void:
	if _pause_gyro_btn != null:
		_pause_gyro_btn.text = "Gyro Steer: ON" if is_gyro_steering() else "Gyro Steer: OFF"


func _sync_action_buttons_ui() -> void:
	var shown := are_action_buttons_shown()
	if _pause_buttons_btn != null:
		_pause_buttons_btn.text = "Action Buttons: ON" if shown else "Action Buttons: OFF"
	if _edit_buttons_btn != null:
		_edit_buttons_btn.text = "BUTTONS: ON" if shown else "BUTTONS: OFF"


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
	if _drift_size_label != null:
		_drift_size_label.text = "DRIFT BAR: %d%%" % pct
	if _drift_size_slider != null and absf(_drift_size_slider.value - get_drift_scale()) > 0.005:
		_drift_size_slider.set_value_no_signal(get_drift_scale())
	if _pause_drift_size_btn != null:
		_pause_drift_size_btn.text = "Drift Bar: %d%%" % pct


func get_pad_opacity() -> float:
	return _touch_layer.pad_opacity if _touch_layer != null else TwinStickTouchLayer.PAD_OPACITY_DEFAULT


func set_pad_opacity(opacity_val: float) -> void:
	if _touch_layer != null:
		_touch_layer.set_pad_opacity(opacity_val, true)
	_sync_pad_opacity_ui()


func cycle_pad_opacity() -> void:
	var cur := get_pad_opacity()
	var steps: Array[float] = [0.0, 0.15, 0.30, 0.50, 0.75, 1.00]
	for s in steps:
		if s > cur + 0.04:
			set_pad_opacity(s)
			return
	set_pad_opacity(steps[0])


func _sync_pad_opacity_ui() -> void:
	var pct := int(round(get_pad_opacity() * 100.0))
	if _pad_opacity_label != null:
		_pad_opacity_label.text = "PAD OPACITY: %d%%" % pct
	if _pad_opacity_slider != null and absf(_pad_opacity_slider.value - get_pad_opacity()) > 0.005:
		_pad_opacity_slider.set_value_no_signal(get_pad_opacity())
	if _pause_pad_opacity_btn != null:
		_pause_pad_opacity_btn.text = "Pad Opacity: %d%%" % pct


func get_button_opacity() -> float:
	return _touch_layer.button_opacity if _touch_layer != null else TwinStickTouchLayer.BTN_OPACITY_DEFAULT


func set_button_opacity(opacity_val: float) -> void:
	if _touch_layer != null:
		_touch_layer.set_button_opacity(opacity_val, true)
	_sync_button_opacity_ui()


func cycle_button_opacity() -> void:
	var cur := get_button_opacity()
	var steps: Array[float] = [0.0, 0.25, 0.50, 0.75, 1.00]
	for s in steps:
		if s > cur + 0.04:
			set_button_opacity(s)
			return
	set_button_opacity(steps[0])


func _sync_button_opacity_ui() -> void:
	var pct := int(round(get_button_opacity() * 100.0))
	if _btn_opacity_label != null:
		_btn_opacity_label.text = "BTN OPACITY: %d%%" % pct
	if _btn_opacity_slider != null and absf(_btn_opacity_slider.value - get_button_opacity()) > 0.005:
		_btn_opacity_slider.set_value_no_signal(get_button_opacity())
	if _pause_btn_opacity_btn != null:
		_pause_btn_opacity_btn.text = "Button Opacity: %d%%" % pct


func touch_reverse_dash() -> bool:
	return _touch_layer.dash_held if _touch_layer != null else false


func is_editing_layout() -> bool:
	return _overlay == OVERLAY_LAYOUT_EDIT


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
	if phase == GamePhase.CREATOR:
		_set_overlay(OVERLAY_NONE)
	elif _overlay == OVERLAY_LAYOUT_EDIT:
		return
	_title_screen.visible = phase == GamePhase.TITLE
	_hud_layer.visible = phase != GamePhase.TITLE and phase != GamePhase.CREATOR
	_levelup_screen.visible = phase == GamePhase.LEVELUP
	_pause_screen.visible = phase == GamePhase.PAUSED
	_gameover_screen.visible = phase == GamePhase.GAMEOVER
	if _overlay == OVERLAY_STATS or ((_overlay == OVERLAY_DEBUG or _overlay == OVERLAY_BUILD) and phase != GamePhase.PAUSED) or (_overlay == OVERLAY_DEV_MODE and phase != GamePhase.TITLE and phase != GamePhase.PAUSED):
		_set_overlay(OVERLAY_NONE)
	if _pause_btn != null:
		_refresh_pause_btn()
		_set_pause_btn_resume(phase == GamePhase.PAUSED)
	if phase != GamePhase.PLAYING:
		touch_nitro_queued = false
		touch_reverse_dash_queued = false
		_touch_layer.release_all()
	if phase in [GamePhase.DYING, GamePhase.GAMEOVER, GamePhase.TITLE, GamePhase.CREATOR]:
		set_threats([])
		clear_enemy_indicators()
		clear_enemy_health_bars()
		if _car_arcs != null:
			_car_arcs.clear_anchor()


# The one place the overlay changes: shows and hides what each one owns.
func _set_overlay(next: int) -> void:
	if next == _overlay:
		return
	var was_editing := _overlay == OVERLAY_LAYOUT_EDIT
	var editing := next == OVERLAY_LAYOUT_EDIT
	_overlay = next
	_stats_screen.visible = next == OVERLAY_STATS
	_debug_screen.visible = next == OVERLAY_DEBUG
	if _build_screen != null:
		_build_screen.visible = next == OVERLAY_BUILD
	if _dev_mode_ui != null:
		_dev_mode_ui.visible = next == OVERLAY_DEV_MODE
	if editing:
		# The editor works on the bare playing HUD, whatever the phase.
		_title_screen.visible = false
		_pause_screen.visible = false
		_levelup_screen.visible = false
		_gameover_screen.visible = false
		_hud_layer.visible = true
	if editing != was_editing:
		_enemy_health_bars.visible = not editing
		if _car_arcs != null:
			_car_arcs.visible = not editing
		_layout_edit_bar.visible = editing
		_touch_layer.set_edit_mode(editing)
	_refresh_pause_btn()


# The pause button shows in the phases that can be paused or resumed, unless
# an overlay is up.
func _refresh_pause_btn() -> void:
	if _pause_btn == null:
		return
	var pausable := _current_phase == GamePhase.PLAYING or _current_phase == GamePhase.PAUSED
	_pause_btn.visible = pausable and _overlay == OVERLAY_NONE


# Styles the pause button as RESUME (a play triangle, drawn by
# _draw_pause_icon while the phase is PAUSED) or as PAUSE.
func _set_pause_btn_resume(resume: bool) -> void:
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
	if _current_phase != GamePhase.PAUSED:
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
	_set_overlay(OVERLAY_LAYOUT_EDIT)


func end_layout_edit() -> void:
	if _overlay != OVERLAY_LAYOUT_EDIT:
		return
	_touch_layer.save_layout()
	_set_overlay(OVERLAY_NONE)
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


func set_view_roll(roll: float) -> void:
	if _car_arcs != null:
		_car_arcs.set_view_roll(roll)
	if _enemy_health_bars != null:
		_enemy_health_bars.view_roll = roll
	if _xp_popups != null:
		_xp_popups.view_roll = roll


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
	_debug_time_s = maxf(0.0, seconds)
	var whole_seconds := int(floor(seconds))
	if whole_seconds != _shown_seconds:
		_shown_seconds = whole_seconds
		_timer_label.text = _format_time(seconds)
		if _overlay == OVERLAY_DEBUG:
			refresh_debug_time(_debug_time_s)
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


func set_reverse_dash(dash_show: int, cooldown: float, max_cooldown: float) -> void:
	# The widgets need telling when the state changes, and on every frame of
	# COOLING, whose arc follows the cooldown.
	if dash_show == _shown_dash_show and dash_show != DASH_SHOW_COOLING:
		return
	_shown_dash_show = dash_show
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
	_debug_levels = levels.duplicate()
	if _overlay == OVERLAY_DEBUG:
		refresh_debug_upgrades(_debug_levels)
	if _overlay == OVERLAY_BUILD:
		refresh_build_screen(_debug_levels)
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
		pips.text = "✦" if u.is_evolution() else "●".repeat(lv) + "○".repeat(maxi(0, u.max_level - lv))
		pips.add_theme_font_size_override("font_size", 12)
		pips.add_theme_color_override("font_color", accent)
		row.add_child(pips)

		_loadout_flow.add_child(panel)
	var overtunes := int(levels.get("overtune", 0))
	if overtunes > 0:
		_loadout_flow.add_child(_make_loadout_note("OVERTUNE ×%d" % overtunes, Upgrades.CATEGORY_COLORS["tune"]))
	var active_mix := SmokeMixtures.active_mix(levels)
	if active_mix != null and active_mix.tier >= 2:
		var mix_col := active_mix.color.lerp(Palette.PAPER, 0.28)
		_loadout_flow.add_child(_make_loadout_note("☁ %s" % active_mix.name.to_upper(), mix_col))
	for synergy in Upgrades.active_synergies(levels):
		_loadout_flow.add_child(_make_loadout_note("⚡ %s" % synergy.name.to_upper(), Palette.SCRAP))
	if _pause_loadout_card != null:
		_pause_loadout_card.visible = shown_count > 0


# A loadout chip with no tier pips: an active synergy, or the Overtune count.
func _make_loadout_note(text: String, accent: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.22, 0.15, 0.13, 0.92)
	st.set_border_width_all(1)
	st.border_color = accent
	st.set_corner_radius_all(5)
	st.content_margin_left = 8
	st.content_margin_right = 8
	st.content_margin_top = 4
	st.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", st)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", accent)
	panel.add_child(label)
	return panel


func clear_enemy_health_bars() -> void:
	if _enemy_health_bars != null:
		_enemy_health_bars.clear_bars()


func set_enemy_health_bars(enemies: Array, camera: Camera3D, loose_bodies: Array = []) -> void:
	if _enemy_health_bars == null:
		return
	var vp_size := _root.get_viewport_rect().size
	if vp_size.x < 10.0 or vp_size.y < 10.0:
		return
	_enemy_health_bars.update_bars(enemies, camera, vp_size, loose_bodies)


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

	var tracked_members: Array = []
	for threat: EnemySystem.Threat in threats:
		for member in threat.members:
			tracked_members.append(member)

	var min_x := 30.0 if _is_landscape else 20.0
	var max_x := vp_size.x - min_x
	var min_y := 24.0 if _is_landscape else 66.0
	var max_y := vp_size.y - (26.0 if _is_landscape else 48.0)
	var cx := (min_x + max_x) * 0.5
	var cy := (min_y + max_y) * 0.5
	var reach_x := maxf(1.0, (max_x - min_x) * 0.5)
	var reach_y := maxf(1.0, (max_y - min_y) * 0.5)
	var inv_cam := camera.global_transform.affine_inverse()
	var cam_proj := camera.get_camera_projection()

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

	_pts_enemy = FastHud.gather_enemy_points(enemies, tracked_members)

	_arrows_used = 0
	_append_indicator_arrows(_pts_scrap, false, Palette.SCRAP_PICKUP, car, inv_cam, cam_proj, vp_size, cx, cy, reach_x, reach_y, 0.80)
	_append_indicator_arrows(_pts_repair, false, Palette.REPAIR, car, inv_cam, cam_proj, vp_size, cx, cy, reach_x, reach_y, 0.72)
	_append_indicator_arrows(_pts_enemy, true, Palette.CAR_STRIPE, car, inv_cam, cam_proj, vp_size, cx, cy, reach_x, reach_y)
	for i in range(_arrows_used, _arrows_shown):
		_arrow_pool[i].visible = false
	_arrows_shown = _arrows_used


func _append_indicator_arrows(
	points: PackedFloat64Array,
	allow_pack: bool,
	color: Color,
	car: CarBody,
	inv_cam: Transform3D,
	cam_proj: Projection,
	vp_size: Vector2,
	cx: float,
	cy: float,
	reach_x: float,
	reach_y: float,
	min_scale: float = 0.48,
) -> void:
	if points.is_empty():
		return
	var arrows := FastHud.compute_indicator_arrows(
		points, allow_pack, car.x, car.z, inv_cam, cam_proj, vp_size, cx, cy, reach_x, reach_y, min_scale
	)
	var n := arrows.size() / 6
	for i in n:
		var base := i * 6
		_place_arrow(
			Vector2(arrows[base], arrows[base + 1]),
			arrows[base + 2],
			arrows[base + 3],
			arrows[base + 4],
			arrows[base + 5] > 0.5,
			color,
		)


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


func set_threats(threats: Array, foreshortening: float = GROUND_FORESHORTENING, cam_yaw: float = 0.0, view_roll: float = 0.0) -> void:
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
		var raw := Vector2(sin(rel_bearing), -cos(rel_bearing) * foreshortening).rotated(-view_roll)
		var raw_x := raw.x
		var raw_y := raw.y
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
			var is_boss := BOSS_THREATS.has(threat.kind)
			var col := Palette.CAR_STRIPE if is_boss else Palette.SCRAP
			m.arrow.is_boss = is_boss
			m.arrow.arrow_color = col
			m.arrow.queue_redraw()
			m.name_label.text = THREAT_NAMES.get(threat.kind, "WAR PARTY")
			m.name_label.add_theme_color_override("font_color", col)
			m.tag_style.border_color = col

		m.detail_label.text = ("%.1f s" % threat.countdown) if incoming else ("%d m" % int(round(threat.distance)))

	for i in range(threats.size(), _threat_markers.size()):
		_threat_markers[i].root.visible = false


func open_level_up(choices: Array[Upgrades.UpgradeDef], levels: Dictionary) -> void:
	_choices = choices
	_levels_snapshot = levels
	_selected_card = mini(1, choices.size() - 1)
	_levelup_guard = LEVEL_UP_TAP_GUARD_S
	_card_buttons.clear()
	_levelup_slots.text = "WEAPONS %d / %d  ·  MODS %d / %d" % [
		Upgrades.slots_used(levels, Upgrades.SLOT_WEAPON), Upgrades.WEAPON_SLOTS,
		Upgrades.slots_used(levels, Upgrades.SLOT_MOD), Upgrades.MOD_SLOTS,
	]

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
		card.theme_type_variation = &"UpgradeCard"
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
		var tier_txt := "NEW" if next_lv == 1 else "TIER %d / %d" % [next_lv, u.max_level]
		if u.is_evolution():
			cat_txt = "✦ %s" % base_cat
			tier_txt = "REPLACES %s" % Upgrades.find(u.evolves).name.to_upper()
		elif u.id == "overtune":
			tier_txt = "STACK %d" % next_lv
		elif u.max_level >= 999:
			tier_txt = "INSTANT"
		var hint_txt := "\n".join(Upgrades.card_hints(u, levels))

		if _is_landscape:
			card.custom_minimum_size = Vector2(236.0, 236.0)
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

			if hint_txt != "":
				var hint := Label.new()
				hint.text = hint_txt
				hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				hint.add_theme_font_size_override("font_size", 10)
				hint.add_theme_color_override("font_color", Palette.SCRAP)
				col.add_child(hint)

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

			if hint_txt != "":
				var hint := Label.new()
				hint.text = hint_txt
				hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				hint.add_theme_font_size_override("font_size", 11)
				hint.add_theme_color_override("font_color", Palette.SCRAP)
				info.add_child(hint)

		var idx := i
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.mouse_entered.connect(func() -> void: _select_card(idx))
		card.pressed.connect(func() -> void:
			if _levelup_guard <= 0.0:
				upgrade_picked.emit(_choices[idx])
		)
		_cards_container.add_child(card)
		_card_buttons.append(card)

	_select_card(_selected_card)


func move_selection(direction: int) -> void:
	if _choices.size() <= 1:
		return
	var next_card := posmod(_selected_card + direction, _choices.size())
	if next_card == _selected_card:
		return
	_select_card(next_card)
	if _selected_card >= 0 and _selected_card < _card_buttons.size():
		var card := _card_buttons[_selected_card]
		card.play_theme_sound(card.get_theme_sound(&"focus_sound"))


func confirm_selection() -> void:
	if _levelup_guard > 0.0:
		return
	if _selected_card >= 0 and _selected_card < _choices.size():
		if _selected_card < _card_buttons.size():
			var card := _card_buttons[_selected_card]
			card.play_theme_sound(card.get_theme_sound(&"pressed_sound"))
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
	st.content_margin_left = 12
	st.content_margin_right = 12
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	_layout_edit_bar.add_theme_stylebox_override("panel", st)
	_root.add_child(_layout_edit_bar)
	_layout_edit_bar.resized.connect(func() -> void:
		if _touch_layer != null:
			_touch_layer.set_edit_top_clearance(_layout_edit_bar.get_rect().end.y)
	)

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 4)
	_layout_edit_bar.add_child(col)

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
	d_minus_btn.custom_minimum_size = Vector2(38.0, 34.0)
	d_minus_btn.pressed.connect(func() -> void: set_drift_scale(get_drift_scale() - 0.10))
	drift_row.add_child(d_minus_btn)

	_drift_size_slider = HSlider.new()
	_drift_size_slider.min_value = TwinStickTouchLayer.DRIFT_SCALE_MIN
	_drift_size_slider.max_value = TwinStickTouchLayer.DRIFT_SCALE_MAX
	_drift_size_slider.step = 0.05
	_drift_size_slider.value = get_drift_scale()
	_drift_size_slider.custom_minimum_size = Vector2(160.0, 30.0)
	_drift_size_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_drift_size_slider.value_changed.connect(func(v: float) -> void: set_drift_scale(v))
	drift_row.add_child(_drift_size_slider)

	var d_plus_btn := _make_pill_button("+", Color("#3c2823"), Palette.PAPER)
	d_plus_btn.custom_minimum_size = Vector2(38.0, 34.0)
	d_plus_btn.pressed.connect(func() -> void: set_drift_scale(get_drift_scale() + 0.10))
	drift_row.add_child(d_plus_btn)

	var opacity_row := HBoxContainer.new()
	opacity_row.alignment = BoxContainer.ALIGNMENT_CENTER
	opacity_row.add_theme_constant_override("separation", 8)
	col.add_child(opacity_row)

	_pad_opacity_label = Label.new()
	_pad_opacity_label.text = "PAD OPACITY: 100%"
	_pad_opacity_label.custom_minimum_size = Vector2(118.0, 0.0)
	_pad_opacity_label.add_theme_font_size_override("font_size", 11)
	_pad_opacity_label.add_theme_color_override("font_color", Palette.CAR_STRIPE)
	opacity_row.add_child(_pad_opacity_label)

	var o_minus_btn := _make_pill_button("-", Color("#3c2823"), Palette.PAPER)
	o_minus_btn.custom_minimum_size = Vector2(38.0, 34.0)
	o_minus_btn.pressed.connect(func() -> void: set_pad_opacity(get_pad_opacity() - 0.10))
	opacity_row.add_child(o_minus_btn)

	_pad_opacity_slider = HSlider.new()
	_pad_opacity_slider.min_value = TwinStickTouchLayer.PAD_OPACITY_MIN
	_pad_opacity_slider.max_value = TwinStickTouchLayer.PAD_OPACITY_MAX
	_pad_opacity_slider.step = 0.05
	_pad_opacity_slider.value = get_pad_opacity()
	_pad_opacity_slider.custom_minimum_size = Vector2(160.0, 30.0)
	_pad_opacity_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pad_opacity_slider.value_changed.connect(func(v: float) -> void: set_pad_opacity(v))
	opacity_row.add_child(_pad_opacity_slider)

	var o_plus_btn := _make_pill_button("+", Color("#3c2823"), Palette.PAPER)
	o_plus_btn.custom_minimum_size = Vector2(38.0, 34.0)
	o_plus_btn.pressed.connect(func() -> void: set_pad_opacity(get_pad_opacity() + 0.10))
	opacity_row.add_child(o_plus_btn)

	var btn_opacity_row := HBoxContainer.new()
	btn_opacity_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_opacity_row.add_theme_constant_override("separation", 8)
	col.add_child(btn_opacity_row)

	_btn_opacity_label = Label.new()
	_btn_opacity_label.text = "BTN OPACITY: 50%"
	_btn_opacity_label.custom_minimum_size = Vector2(118.0, 0.0)
	_btn_opacity_label.add_theme_font_size_override("font_size", 11)
	_btn_opacity_label.add_theme_color_override("font_color", Palette.CAR_STRIPE)
	btn_opacity_row.add_child(_btn_opacity_label)

	var bo_minus_btn := _make_pill_button("-", Color("#3c2823"), Palette.PAPER)
	bo_minus_btn.custom_minimum_size = Vector2(38.0, 34.0)
	bo_minus_btn.pressed.connect(func() -> void: set_button_opacity(get_button_opacity() - 0.10))
	btn_opacity_row.add_child(bo_minus_btn)

	_btn_opacity_slider = HSlider.new()
	_btn_opacity_slider.min_value = TwinStickTouchLayer.BTN_OPACITY_MIN
	_btn_opacity_slider.max_value = TwinStickTouchLayer.BTN_OPACITY_MAX
	_btn_opacity_slider.step = 0.05
	_btn_opacity_slider.value = get_button_opacity()
	_btn_opacity_slider.custom_minimum_size = Vector2(160.0, 30.0)
	_btn_opacity_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_btn_opacity_slider.value_changed.connect(func(v: float) -> void: set_button_opacity(v))
	btn_opacity_row.add_child(_btn_opacity_slider)

	var bo_plus_btn := _make_pill_button("+", Color("#3c2823"), Palette.PAPER)
	bo_plus_btn.custom_minimum_size = Vector2(38.0, 34.0)
	bo_plus_btn.pressed.connect(func() -> void: set_button_opacity(get_button_opacity() + 0.10))
	btn_opacity_row.add_child(bo_plus_btn)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)

	_edit_buttons_btn = _make_pill_button("BUTTONS: OFF", Color("#3c2823"), Palette.PAPER)
	_edit_buttons_btn.theme_type_variation = &"ToggleButton"
	_edit_buttons_btn.custom_minimum_size.y = 38.0
	_edit_buttons_btn.pressed.connect(toggle_action_buttons)
	row.add_child(_edit_buttons_btn)

	var reset_btn := _make_pill_button("RESET DEFAULT", Color("#5a241d"), Palette.PAPER)
	reset_btn.theme_type_variation = &"BackButton"
	reset_btn.custom_minimum_size.y = 38.0
	reset_btn.pressed.connect(func() -> void:
		_touch_layer.reset_current_layout(true)
		_sync_drift_scale_ui()
		_sync_pad_opacity_ui()
		_sync_button_opacity_ui()
	)
	row.add_child(reset_btn)

	var done_btn := _make_pill_button("DONE", Palette.SCRAP, Palette.INK)
	done_btn.theme_type_variation = &"CtaButton"
	done_btn.custom_minimum_size = Vector2(88.0, 38.0)
	done_btn.pressed.connect(end_layout_edit)
	row.add_child(done_btn)


func _build_title_screen() -> void:
	_title_screen = _make_screen_backdrop()
	_root.add_child(_title_screen)

	_title_margin = MarginContainer.new()
	_title_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_screen.add_child(_title_margin)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_title_margin.add_child(scroll)

	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 14)
	scroll.add_child(center)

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
		["DRIFT PAD", "Slide left/right anywhere to steer & drift"],
		["BRAKE BUTTON", "Tap = trail-brake drift · hold = full brake"],
		["NITRO & DASH", "Moveable action buttons (edit in Layout)"],
	])
	card.custom_minimum_size = Vector2(440.0, 0.0)
	card_wrap.add_child(card)

	var btn_wrap := HBoxContainer.new()
	btn_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_wrap.add_theme_constant_override("separation", 12)
	center.add_child(btn_wrap)

	_title_btn = _make_cta_button("TAP TO DRIVE")
	_title_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	_title_btn.pressed.connect(func() -> void: start_pressed.emit())
	btn_wrap.add_child(_title_btn)

	var move_row := HFlowContainer.new()
	move_row.alignment = FlowContainer.ALIGNMENT_CENTER
	move_row.add_theme_constant_override("h_separation", 10)
	move_row.add_theme_constant_override("v_separation", 8)
	center.add_child(move_row)

	_title_invert_btn = _make_pill_button("INVERT DRIFT: OFF", Color("#3c2823"), Palette.PAPER)
	_title_invert_btn.theme_type_variation = &"ToggleButton"
	_title_invert_btn.custom_minimum_size.y = 42.0
	_title_invert_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	_title_invert_btn.pressed.connect(toggle_drift_inverted)
	move_row.add_child(_title_invert_btn)

	var move_btn := _make_pill_button("LAYOUT & STICK", Color("#3c2823"), Palette.PAPER)
	move_btn.custom_minimum_size.y = 42.0
	move_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	move_btn.pressed.connect(begin_layout_edit)
	move_row.add_child(move_btn)

	var stats_btn := _make_pill_button("STATS", Color("#4e2d20"), Palette.SCRAP)
	stats_btn.custom_minimum_size.y = 42.0
	stats_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	stats_btn.pressed.connect(open_stats_screen)
	move_row.add_child(stats_btn)

	var dev_btn := _make_pill_button("DEV MODE", Color("#1f4550"), Palette.NITRO_CYAN)
	dev_btn.custom_minimum_size.y = 42.0
	dev_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	dev_btn.pressed.connect(func() -> void: open_dev_mode_screen())
	move_row.add_child(dev_btn)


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

	_levelup_slots = Label.new()
	_levelup_slots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_levelup_slots.add_theme_font_size_override("font_size", 12)
	_levelup_slots.add_theme_color_override("font_color", Palette.CAR_STRIPE_ALT)
	center.add_child(_levelup_slots)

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

	_pause_margin = MarginContainer.new()
	_pause_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_margin.add_theme_constant_override("margin_left", 68)
	_pause_margin.add_theme_constant_override("margin_right", 68)
	_pause_margin.add_theme_constant_override("margin_top", 36)
	_pause_margin.add_theme_constant_override("margin_bottom", 28)
	_pause_screen.add_child(_pause_margin)

	var outer := VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 12)
	_pause_margin.add_child(outer)

	var header := HBoxContainer.new()
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_theme_constant_override("separation", 12)
	outer.add_child(header)

	var h2 := Label.new()
	h2.text = "PAUSED"
	h2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h2.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	h2.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h2.add_theme_font_size_override("font_size", 40)
	h2.add_theme_color_override("font_color", Palette.PAPER)
	header.add_child(h2)

	var resume_btn := _make_cta_button("RESUME")
	resume_btn.custom_minimum_size = Vector2(150.0, 48.0)
	resume_btn.pressed.connect(func() -> void: resume_pressed.emit())
	header.add_child(resume_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	outer.add_child(scroll)

	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.alignment = BoxContainer.ALIGNMENT_BEGIN
	center.add_theme_constant_override("separation", 12)
	scroll.add_child(center)

	# Whole UPGRADES bar is a single pressable button that opens Build & Smoke
	_pause_loadout_card = PanelContainer.new()
	_pause_loadout_card.visible = false
	_pause_loadout_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_loadout_card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	center.add_child(_pause_loadout_card)

	var lc_btn := Button.new()
	lc_btn.focus_mode = Control.FOCUS_NONE
	lc_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	lc_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lc_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lc_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var lc_norm := StyleBoxFlat.new()
	lc_norm.bg_color = Color(0.14, 0.095, 0.085, 0.90)
	lc_norm.border_width_top = 3
	lc_norm.border_color = Palette.SCRAP
	lc_norm.set_corner_radius_all(8)
	var lc_hov: StyleBoxFlat = lc_norm.duplicate()
	lc_hov.bg_color = Color(0.20, 0.135, 0.115, 0.95)
	var lc_prs: StyleBoxFlat = lc_norm.duplicate()
	lc_prs.bg_color = Color(0.25, 0.165, 0.13, 0.98)
	lc_btn.add_theme_stylebox_override("normal", lc_norm)
	lc_btn.add_theme_stylebox_override("hover", lc_hov)
	lc_btn.add_theme_stylebox_override("pressed", lc_prs)
	lc_btn.pressed.connect(func() -> void: open_build_screen(_debug_levels))
	_pause_loadout_card.add_child(lc_btn)

	var lc_pad := MarginContainer.new()
	lc_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lc_pad.add_theme_constant_override("margin_left", 14)
	lc_pad.add_theme_constant_override("margin_right", 14)
	lc_pad.add_theme_constant_override("margin_top", 10)
	lc_pad.add_theme_constant_override("margin_bottom", 12)
	_pause_loadout_card.add_child(lc_pad)

	var lc_col := VBoxContainer.new()
	lc_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lc_col.add_theme_constant_override("separation", 8)
	lc_pad.add_child(lc_col)

	var lc_head_row := HBoxContainer.new()
	lc_head_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lc_head_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lc_col.add_child(lc_head_row)

	var lc_head := Label.new()
	lc_head.text = "UPGRADES"
	lc_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lc_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lc_head.add_theme_font_size_override("font_size", 12)
	lc_head.add_theme_color_override("font_color", Palette.SCRAP)
	lc_head_row.add_child(lc_head)

	var lc_chev := Label.new()
	lc_chev.text = "›"
	lc_chev.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lc_chev.add_theme_font_size_override("font_size", 16)
	lc_chev.add_theme_color_override("font_color", Palette.SCRAP)
	lc_head_row.add_child(lc_chev)

	_loadout_flow = HFlowContainer.new()
	_loadout_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loadout_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_loadout_flow.add_theme_constant_override("h_separation", 8)
	_loadout_flow.add_theme_constant_override("v_separation", 6)
	lc_col.add_child(_loadout_flow)

	var run_lbl := _make_caption("RUN ACTIONS")
	run_lbl.add_theme_color_override("font_color", Palette.SCRAP)
	center.add_child(run_lbl)

	var run_grid := GridContainer.new()
	run_grid.columns = 2
	run_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	run_grid.add_theme_constant_override("h_separation", 10)
	run_grid.add_theme_constant_override("v_separation", 10)
	center.add_child(run_grid)

	var move_btn := _make_pause_button("Layout & Controls", Color("#4e2d20"), Palette.SCRAP)
	move_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	move_btn.pressed.connect(begin_layout_edit)
	run_grid.add_child(move_btn)

	_pause_mute_btn = _make_pause_button("Audio: ON", Color("#3c2823"), Palette.PAPER)
	_pause_mute_btn.theme_type_variation = &"ToggleButton"
	_pause_mute_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	_pause_mute_btn.pressed.connect(func() -> void: mute_pressed.emit())
	run_grid.add_child(_pause_mute_btn)

	var dev_btn := _make_pause_button("Dev Mode", Color("#1f4550"), Palette.NITRO_CYAN)
	dev_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	dev_btn.pressed.connect(func() -> void: open_dev_mode_screen())
	run_grid.add_child(dev_btn)

	var restart_btn := _make_pause_button("Restart Run", Color("#5a241d"), Palette.PAPER)
	restart_btn.theme_type_variation = &"BackButton"
	restart_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	restart_btn.pressed.connect(func() -> void: retry_pressed.emit())
	run_grid.add_child(restart_btn)

	var ctrl_lbl := _make_caption("TOUCH & STEERING")
	ctrl_lbl.add_theme_color_override("font_color", Palette.CAR_STRIPE_ALT)
	center.add_child(ctrl_lbl)

	var ctrl_grid := GridContainer.new()
	ctrl_grid.columns = 2
	ctrl_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl_grid.add_theme_constant_override("h_separation", 10)
	ctrl_grid.add_theme_constant_override("v_separation", 10)
	center.add_child(ctrl_grid)

	_pause_gyro_btn = _make_pause_button("Gyro Steer: OFF", Color("#4e2d20"), Palette.SCRAP)
	_pause_gyro_btn.theme_type_variation = &"ToggleButton"
	_pause_gyro_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	_pause_gyro_btn.pressed.connect(toggle_gyro_steering)
	ctrl_grid.add_child(_pause_gyro_btn)

	_pause_invert_btn = _make_pause_button("Invert Drift: OFF", Color("#3c2823"), Palette.PAPER)
	_pause_invert_btn.theme_type_variation = &"ToggleButton"
	_pause_invert_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	_pause_invert_btn.pressed.connect(toggle_drift_inverted)
	ctrl_grid.add_child(_pause_invert_btn)

	_pause_drift_size_btn = _make_pause_button("Drift Bar: 100%", Color("#3c2823"), Palette.PAPER)
	_pause_drift_size_btn.theme_type_variation = &"ToggleButton"
	_pause_drift_size_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	_pause_drift_size_btn.pressed.connect(cycle_drift_scale)
	ctrl_grid.add_child(_pause_drift_size_btn)

	_pause_pad_opacity_btn = _make_pause_button("Pad Opacity: 100%", Color("#3c2823"), Palette.PAPER)
	_pause_pad_opacity_btn.theme_type_variation = &"ToggleButton"
	_pause_pad_opacity_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	_pause_pad_opacity_btn.pressed.connect(cycle_pad_opacity)
	ctrl_grid.add_child(_pause_pad_opacity_btn)

	_pause_buttons_btn = _make_pause_button("Action Buttons: OFF", Color("#3c2823"), Palette.PAPER)
	_pause_buttons_btn.theme_type_variation = &"ToggleButton"
	_pause_buttons_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	_pause_buttons_btn.pressed.connect(toggle_action_buttons)
	ctrl_grid.add_child(_pause_buttons_btn)

	_pause_btn_opacity_btn = _make_pause_button("Button Opacity: 50%", Color("#3c2823"), Palette.PAPER)
	_pause_btn_opacity_btn.theme_type_variation = &"ToggleButton"
	_pause_btn_opacity_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	_pause_btn_opacity_btn.pressed.connect(cycle_button_opacity)
	ctrl_grid.add_child(_pause_btn_opacity_btn)


func _build_gameover_screen() -> void:
	_gameover_screen = _make_screen_backdrop()
	_gameover_screen.visible = false
	_root.add_child(_gameover_screen)

	_gameover_margin = MarginContainer.new()
	_gameover_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gameover_margin.add_theme_constant_override("margin_left", 68)
	_gameover_margin.add_theme_constant_override("margin_right", 68)
	_gameover_screen.add_child(_gameover_margin)

	var outer := VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 12)
	_gameover_margin.add_child(outer)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	outer.add_child(scroll)

	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 16)
	scroll.add_child(center)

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
	outer.add_child(btn_wrap)

	_retry_btn = _make_cta_button("ROLL OUT AGAIN")
	_retry_btn.pressed.connect(func() -> void: retry_pressed.emit())
	btn_wrap.add_child(_retry_btn)

	var all_time_btn := _make_pill_button("ALL-TIME STATS", Color("#4e2d20"), Palette.SCRAP)
	all_time_btn.custom_minimum_size.y = 50.0
	all_time_btn.pressed.connect(open_stats_screen)
	btn_wrap.add_child(all_time_btn)


func _build_stats_screen() -> void:
	_stats_screen = _make_screen_backdrop()
	_stats_screen.color = Color(0.168, 0.114, 0.102, 0.94)
	_stats_screen.visible = false
	_root.add_child(_stats_screen)

	_stats_margin = MarginContainer.new()
	_stats_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right"]:
		_stats_margin.add_theme_constant_override(side, 68)
	for side in ["margin_top", "margin_bottom"]:
		_stats_margin.add_theme_constant_override(side, 28)
	_stats_screen.add_child(_stats_margin)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	_stats_margin.add_child(outer)

	var top_bar := HBoxContainer.new()
	top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_theme_constant_override("separation", 10)
	outer.add_child(top_bar)

	var h := Label.new()
	h.text = "ALL-TIME STATS"
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	h.add_theme_font_size_override("font_size", 28)
	h.add_theme_color_override("font_color", Palette.PAPER)
	h.add_theme_color_override("font_shadow_color", Palette.CAR_STRIPE)
	h.add_theme_constant_override("shadow_offset_x", 3)
	h.add_theme_constant_override("shadow_offset_y", 3)
	top_bar.add_child(h)

	var back := _make_pill_button("BACK", Color("#4e2d20"), Palette.PAPER)
	back.theme_type_variation = &"BackButton"
	back.custom_minimum_size = Vector2(88.0, 42.0)
	back.add_theme_font_size_override("font_size", 13)
	back.pressed.connect(close_stats_screen)
	top_bar.add_child(back)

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


func _build_debug_screen() -> void:
	_debug_screen = _make_screen_backdrop()
	_debug_screen.color = Color(0.145, 0.098, 0.088, 0.96)
	_debug_screen.visible = false
	_root.add_child(_debug_screen)

	_debug_margin = MarginContainer.new()
	_debug_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_debug_margin.add_theme_constant_override("margin_left", 68)
	_debug_margin.add_theme_constant_override("margin_right", 68)
	_debug_margin.add_theme_constant_override("margin_top", 20)
	_debug_margin.add_theme_constant_override("margin_bottom", 18)
	_debug_screen.add_child(_debug_margin)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	_debug_margin.add_child(outer)

	var top_bar := HBoxContainer.new()
	top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_theme_constant_override("separation", 10)
	outer.add_child(top_bar)

	var header := VBoxContainer.new()
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_theme_constant_override("separation", 2)
	top_bar.add_child(header)

	var h := Label.new()
	h.text = "DEBUG"
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	h.add_theme_font_size_override("font_size", 26)
	h.add_theme_color_override("font_color", Palette.NITRO_CYAN)
	h.add_theme_color_override("font_shadow_color", Palette.INK)
	h.add_theme_constant_override("shadow_offset_x", 2)
	h.add_theme_constant_override("shadow_offset_y", 2)
	header.add_child(h)

	var sub := Label.new()
	sub.text = "Advance run duration or adjust upgrades at any time (bypasses level & prereq gates)"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", Color(0.98, 0.94, 0.87, 0.78))
	header.add_child(sub)

	var top_back_btn := _make_pill_button("BACK", Color("#4e2d20"), Palette.PAPER)
	top_back_btn.theme_type_variation = &"BackButton"
	top_back_btn.custom_minimum_size = Vector2(88.0, 42.0)
	top_back_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_back_btn.add_theme_font_size_override("font_size", 13)
	top_back_btn.pressed.connect(close_debug_screen)
	top_bar.add_child(top_back_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	outer.add_child(scroll)

	_debug_body = VBoxContainer.new()
	_debug_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_debug_body.add_theme_constant_override("separation", 12)
	scroll.add_child(_debug_body)

	var time_section := VBoxContainer.new()
	time_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	time_section.add_theme_constant_override("separation", 6)
	_debug_body.add_child(time_section)

	var time_lbl := Label.new()
	time_lbl.text = "RUN DURATION"
	time_lbl.add_theme_font_size_override("font_size", 12)
	time_lbl.add_theme_color_override("font_color", Palette.NITRO_CYAN)
	time_section.add_child(time_lbl)

	time_section.add_child(_make_debug_time_row())
	time_section.add_child(_make_debug_train_row())

	_debug_rows.clear()
	var cat_order := ["weapon", "evolution", "armory", "compound", "smoke", "car", "repair"]
	var by_cat: Dictionary = {}
	for cat in cat_order:
		by_cat[cat] = []
	for u in Upgrades.all_upgrades():
		if by_cat.has(u.category):
			by_cat[u.category].append(u)
	by_cat["repair"].append(Upgrades.patch_upgrade())

	for cat in cat_order:
		var list: Array = by_cat[cat]
		if list.is_empty():
			continue
		var accent: Color = Upgrades.CATEGORY_COLORS[cat]
		var section := VBoxContainer.new()
		section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		section.add_theme_constant_override("separation", 6)
		_debug_body.add_child(section)

		var cat_lbl := Label.new()
		cat_lbl.text = String(Upgrades.CATEGORY_LABELS[cat])
		cat_lbl.add_theme_font_size_override("font_size", 12)
		cat_lbl.add_theme_color_override("font_color", accent)
		section.add_child(cat_lbl)

		var grid := GridContainer.new()
		grid.columns = 2
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 6)
		section.add_child(grid)

		for u: Upgrades.UpgradeDef in list:
			grid.add_child(_make_debug_upgrade_row(u, accent))

	var btn_wrap := HBoxContainer.new()
	btn_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_wrap.add_theme_constant_override("separation", 10)
	outer.add_child(btn_wrap)

	var reset_btn := _make_pill_button("RESET ALL", Color("#5a241d"), Palette.PAPER)
	reset_btn.theme_type_variation = &"BackButton"
	reset_btn.custom_minimum_size = Vector2(112.0, 42.0)
	reset_btn.add_theme_font_size_override("font_size", 13)
	reset_btn.pressed.connect(func() -> void: debug_upgrades_reset.emit())
	btn_wrap.add_child(reset_btn)

	var resume_btn := _make_pill_button("RESUME", Palette.SCRAP, Palette.INK)
	resume_btn.theme_type_variation = &"CtaButton"
	resume_btn.custom_minimum_size = Vector2(128.0, 42.0)
	resume_btn.add_theme_font_size_override("font_size", 13)
	resume_btn.pressed.connect(func() -> void:
		close_debug_screen()
		resume_pressed.emit()
	)
	btn_wrap.add_child(resume_btn)


func _make_debug_time_row() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.21, 0.145, 0.125, 0.94)
	st.border_width_left = 4
	st.border_color = Palette.NITRO_CYAN
	st.set_corner_radius_all(7)
	st.content_margin_left = 10
	st.content_margin_right = 8
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", st)

	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_child(row)

	var glyph := Label.new()
	glyph.text = "⏱"
	glyph.custom_minimum_size = Vector2(24.0, 0.0)
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	glyph.add_theme_font_size_override("font_size", 20)
	glyph.add_theme_color_override("font_color", Palette.NITRO_CYAN)
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(glyph)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	info.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(info)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(top)

	var nm := Label.new()
	nm.text = "FAST-FORWARD CLOCK"
	nm.add_theme_font_size_override("font_size", 12)
	nm.add_theme_color_override("font_color", Palette.PAPER)
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(nm)

	_debug_time_value = Label.new()
	_debug_time_value.text = "00:00"
	_debug_time_value.add_theme_font_size_override("font_size", 12)
	_debug_time_value.add_theme_color_override("font_color", Palette.NITRO_CYAN)
	_debug_time_value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_debug_time_value)

	_debug_time_desc = Label.new()
	_debug_time_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_debug_time_desc.add_theme_font_size_override("font_size", 10)
	_debug_time_desc.add_theme_color_override("font_color", Color(0.98, 0.94, 0.87, 0.78))
	_debug_time_desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(_debug_time_desc)

	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_END
	controls.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	controls.add_theme_constant_override("separation", 5)
	row.add_child(controls)

	var steps := [
		["+30s", 30.0],
		["+1m", 60.0],
		["+3m", 180.0],
		["+5m", 300.0],
	]
	for step in steps:
		var lbl: String = step[0]
		var delta_s: float = step[1]
		var btn := _make_pill_button(lbl, Palette.NITRO_CYAN, Palette.INK)
		btn.custom_minimum_size = Vector2(48.0, 38.0)
		btn.mouse_filter = Control.MOUSE_FILTER_PASS
		btn.add_theme_font_size_override("font_size", 11)
		btn.pressed.connect(func() -> void: debug_time_advanced.emit(delta_s))
		controls.add_child(btn)

	return panel


func _make_debug_train_row() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.21, 0.145, 0.125, 0.94)
	st.border_width_left = 4
	st.border_color = Palette.NITRO_CYAN
	st.set_corner_radius_all(7)
	st.content_margin_left = 10
	st.content_margin_right = 8
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", st)

	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_child(row)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	info.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(info)

	var nm := Label.new()
	nm.text = "WAR TRAIN"
	nm.add_theme_font_size_override("font_size", 12)
	nm.add_theme_color_override("font_color", Palette.PAPER)
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(nm)

	var desc := Label.new()
	desc.text = "Skips the wait for the next train. It still needs a railway within 240 m, so it comes at once if you are by one and otherwise the moment you reach one."
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 10)
	desc.add_theme_color_override("font_color", Color(0.98, 0.94, 0.87, 0.78))
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(desc)

	var btn := _make_pill_button("Send now", Palette.NITRO_CYAN, Palette.INK)
	btn.custom_minimum_size = Vector2(88.0, 38.0)
	btn.mouse_filter = Control.MOUSE_FILTER_PASS
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 11)
	btn.pressed.connect(func() -> void: debug_train_requested.emit())
	row.add_child(btn)

	return panel


func _make_debug_upgrade_row(u: Upgrades.UpgradeDef, accent: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.21, 0.145, 0.125, 0.94)
	st.border_width_left = 4
	st.border_color = Palette.SCRAP if u.rarity == Upgrades.RARITY_RARE else accent
	st.set_corner_radius_all(7)
	st.content_margin_left = 10
	st.content_margin_right = 8
	st.content_margin_top = 7
	st.content_margin_bottom = 7
	panel.add_theme_stylebox_override("panel", st)

	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_child(row)

	var glyph := Label.new()
	glyph.text = u.glyph
	glyph.custom_minimum_size = Vector2(24.0, 0.0)
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	glyph.add_theme_font_size_override("font_size", 22)
	glyph.add_theme_color_override("font_color", accent)
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(glyph)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	info.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(info)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(top)

	var nm := Label.new()
	var rare_tag := " ★" if u.rarity == Upgrades.RARITY_RARE else ""
	nm.text = u.name.to_upper() + rare_tag
	nm.add_theme_font_size_override("font_size", 12)
	nm.add_theme_color_override("font_color", Palette.SCRAP if u.rarity == Upgrades.RARITY_RARE else Palette.PAPER)
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(nm)

	var pips := Label.new()
	pips.add_theme_font_size_override("font_size", 11)
	pips.add_theme_color_override("font_color", accent)
	pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(pips)

	var desc := Label.new()
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 10)
	desc.add_theme_color_override("font_color", Color(0.98, 0.94, 0.87, 0.78))
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(desc)

	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_END
	controls.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	controls.add_theme_constant_override("separation", 4)
	row.add_child(controls)

	var is_patch := u.id == "patch"
	var minus_btn: Button = null
	var max_btn: Button = null

	if not is_patch:
		minus_btn = _make_pill_button("-", Color("#3c2823"), Palette.PAPER)
		minus_btn.custom_minimum_size = Vector2(36.0, 38.0)
		minus_btn.mouse_filter = Control.MOUSE_FILTER_PASS
		minus_btn.add_theme_font_size_override("font_size", 13)
		minus_btn.pressed.connect(func() -> void:
			var cur: int = int(_debug_levels.get(u.id, 0))
			if cur > 0:
				debug_upgrade_changed.emit(u, cur - 1)
		)
		controls.add_child(minus_btn)

	var plus_label := "+%d" % int(Upgrades.PATCH_HEAL) if is_patch else "+1"
	var plus_btn := _make_pill_button(plus_label, accent, Palette.INK)
	plus_btn.custom_minimum_size = Vector2(48.0 if is_patch else 40.0, 38.0)
	plus_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	plus_btn.add_theme_font_size_override("font_size", 12)
	plus_btn.pressed.connect(func() -> void:
		if is_patch:
			debug_upgrade_changed.emit(u, -1)
		else:
			var cur: int = int(_debug_levels.get(u.id, 0))
			if cur < u.max_level:
				debug_upgrade_changed.emit(u, cur + 1)
	)
	controls.add_child(plus_btn)

	if not is_patch:
		max_btn = _make_pill_button("MAX", Color("#4e2d20"), Palette.SCRAP)
		max_btn.custom_minimum_size = Vector2(46.0, 38.0)
		max_btn.mouse_filter = Control.MOUSE_FILTER_PASS
		max_btn.add_theme_font_size_override("font_size", 10)
		max_btn.pressed.connect(func() -> void:
			var cur: int = int(_debug_levels.get(u.id, 0))
			if cur < u.max_level:
				debug_upgrade_changed.emit(u, u.max_level)
		)
		controls.add_child(max_btn)

	_debug_rows[u.id] = {
		"u": u,
		"pips": pips,
		"desc": desc,
		"minus": minus_btn,
		"plus": plus_btn,
		"max_btn": max_btn,
	}
	return panel


func is_debug_open() -> bool:
	return _overlay == OVERLAY_DEBUG


func open_debug_screen(levels: Dictionary = {}, return_to_dev: bool = false) -> void:
	if _debug_screen == null or _overlay == OVERLAY_LAYOUT_EDIT:
		return
	_debug_return_to_dev = return_to_dev
	if not levels.is_empty():
		_debug_levels = levels.duplicate()
	refresh_debug_upgrades(_debug_levels)
	refresh_debug_time(_debug_time_s)
	_set_overlay(OVERLAY_DEBUG)


func close_debug_screen() -> void:
	if _overlay == OVERLAY_DEBUG:
		if _debug_return_to_dev:
			_debug_return_to_dev = false
			open_dev_mode_screen(DevModeUi.SCREEN_HUB)
		else:
			_set_overlay(OVERLAY_NONE)


func _build_dev_mode_screen() -> void:
	_dev_mode_ui = DevModeUi.new()
	_dev_mode_ui.name = "DevModeUi"
	_root.add_child(_dev_mode_ui)
	_dev_mode_ui.setup()
	_dev_mode_ui.close_requested.connect(close_dev_mode_screen)
	_dev_mode_ui.resume_requested.connect(func() -> void:
		_set_overlay(OVERLAY_NONE)
		if _current_phase == GamePhase.PAUSED:
			resume_pressed.emit()
		elif _current_phase == GamePhase.TITLE:
			start_pressed.emit()
	)
	_dev_mode_ui.smoke_creator_requested.connect(func() -> void:
		smoke_creator_pressed.emit()
	)
	_dev_mode_ui.run_debug_requested.connect(func() -> void:
		open_debug_screen(_debug_levels, true)
	)
	_dev_mode_ui.sync_test_requested.connect(func(url: String) -> void: dev_sync_test_requested.emit(url))
	_dev_mode_ui.sync_push_requested.connect(func(url: String) -> void: dev_sync_push_requested.emit(url))
	_dev_mode_ui.sync_pull_requested.connect(func(url: String) -> void: dev_sync_pull_requested.emit(url))
	_dev_mode_ui.tuning_changed.connect(func() -> void: dev_tuning_changed.emit())


func is_dev_mode_open() -> bool:
	return _overlay == OVERLAY_DEV_MODE


func open_dev_mode_screen(subscreen: String = "") -> void:
	if _dev_mode_ui == null or _overlay == OVERLAY_LAYOUT_EDIT:
		return
	_dev_mode_ui.open(_current_phase == GamePhase.PAUSED, subscreen)
	_set_overlay(OVERLAY_DEV_MODE)


func close_dev_mode_screen() -> void:
	if _overlay == OVERLAY_DEV_MODE:
		_set_overlay(OVERLAY_NONE)


func handle_dev_mode_back() -> bool:
	if _overlay != OVERLAY_DEV_MODE:
		return false
	if _dev_mode_ui != null and _dev_mode_ui.handle_back():
		return true
	close_dev_mode_screen()
	return true


func set_dev_sync_url(url: String) -> void:
	if _dev_mode_ui != null:
		_dev_mode_ui.set_sync_url(url)


func set_dev_sync_busy(busy: bool, message: String = "") -> void:
	if _dev_mode_ui != null:
		_dev_mode_ui.set_sync_busy(busy, message)


func show_dev_sync_result(ok: bool, message: String, data: Dictionary = {}) -> void:
	if _dev_mode_ui != null:
		_dev_mode_ui.show_sync_result(ok, message, data)


func _build_build_screen() -> void:
	_build_screen = _make_screen_backdrop()
	_build_screen.color = Color(0.145, 0.098, 0.088, 0.96)
	_build_screen.visible = false
	_root.add_child(_build_screen)

	_build_margin = MarginContainer.new()
	_build_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_margin.add_theme_constant_override("margin_left", 68)
	_build_margin.add_theme_constant_override("margin_right", 68)
	_build_margin.add_theme_constant_override("margin_top", 22)
	_build_margin.add_theme_constant_override("margin_bottom", 18)
	_build_screen.add_child(_build_margin)

	var outer := VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 12)
	_build_margin.add_child(outer)

	var top_bar := HBoxContainer.new()
	top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_theme_constant_override("separation", 10)
	outer.add_child(top_bar)

	var title := Label.new()
	title.text = "BUILD & SMOKE"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Palette.SCRAP)
	title.add_theme_color_override("font_shadow_color", Palette.INK)
	title.add_theme_constant_override("shadow_offset_x", 2)
	title.add_theme_constant_override("shadow_offset_y", 2)
	top_bar.add_child(title)

	var back_btn := _make_pill_button("BACK", Color("#4e2d20"), Palette.PAPER)
	back_btn.theme_type_variation = &"BackButton"
	back_btn.custom_minimum_size = Vector2(88.0, 42.0)
	back_btn.add_theme_font_size_override("font_size", 13)
	back_btn.pressed.connect(close_build_screen)
	top_bar.add_child(back_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: _reset_build_tip())
	scroll.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			_reset_build_tip()
	)
	outer.add_child(scroll)

	_build_body = VBoxContainer.new()
	_build_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_body.add_theme_constant_override("separation", 12)
	scroll.add_child(_build_body)

	# Floating tooltip popover positioned next to the hovered/tapped attribute
	_build_tip_panel = PanelContainer.new()
	_build_tip_panel.visible = false
	_build_tip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_tip_panel.custom_minimum_size = Vector2(220.0, 0.0)
	_build_tip_style = StyleBoxFlat.new()
	_build_tip_style.bg_color = Color(0.10, 0.068, 0.062, 0.97)
	_build_tip_style.set_border_width_all(1)
	_build_tip_style.border_width_left = 3
	_build_tip_style.border_color = Palette.SCRAP
	_build_tip_style.set_corner_radius_all(7)
	_build_tip_style.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	_build_tip_style.shadow_size = 8
	_build_tip_style.content_margin_left = 10
	_build_tip_style.content_margin_right = 10
	_build_tip_style.content_margin_top = 7
	_build_tip_style.content_margin_bottom = 7
	_build_tip_panel.add_theme_stylebox_override("panel", _build_tip_style)
	_build_screen.add_child(_build_tip_panel)

	var tip_col := VBoxContainer.new()
	tip_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip_col.add_theme_constant_override("separation", 2)
	_build_tip_panel.add_child(tip_col)

	_build_tip_title = Label.new()
	_build_tip_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_tip_title.add_theme_font_size_override("font_size", 11)
	_build_tip_title.add_theme_color_override("font_color", Palette.SCRAP)
	tip_col.add_child(_build_tip_title)

	_build_tip_body = Label.new()
	_build_tip_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_tip_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_build_tip_body.custom_minimum_size = Vector2(240.0, 0.0)
	_build_tip_body.add_theme_font_size_override("font_size", 12)
	_build_tip_body.add_theme_color_override("font_color", Palette.PAPER)
	tip_col.add_child(_build_tip_body)


func _reset_build_tip() -> void:
	_build_tip_pinned = null
	_build_tip_pinned_data.clear()
	if _build_tip_panel != null:
		_build_tip_panel.visible = false


func _show_build_tip(ctrl: Control, tip_title: String, tip_body: String, accent: Color) -> void:
	if _build_tip_panel == null or _build_tip_title == null or _build_tip_body == null or ctrl == null or not is_instance_valid(ctrl):
		return
	_build_tip_title.text = tip_title.to_upper()
	_build_tip_title.add_theme_color_override("font_color", accent)
	_build_tip_title.visible = tip_title != ""
	_build_tip_body.text = tip_body
	if _build_tip_style != null:
		_build_tip_style.border_color = accent
	_build_tip_panel.visible = true
	_build_tip_panel.reset_size()
	_position_build_tip.call_deferred(ctrl)


func _position_build_tip(ctrl: Control) -> void:
	if _build_tip_panel == null or not _build_tip_panel.visible or ctrl == null or not is_instance_valid(ctrl):
		return
	var vp_ctrl := get_viewport()
	if vp_ctrl == null:
		return
	var vp := vp_ctrl.get_visible_rect().size
	var tip_sz := _build_tip_panel.get_combined_minimum_size()
	tip_sz.x = minf(maxf(tip_sz.x, 240.0), minf(310.0, vp.x - 140.0))
	_build_tip_panel.size = tip_sz
	var rect := ctrl.get_global_rect()
	var pad_x := float(_build_margin.get_theme_constant("margin_left")) if _build_margin != null else 68.0
	var pad_top := float(_build_margin.get_theme_constant("margin_top")) if _build_margin != null else 22.0
	var pad_bot := float(_build_margin.get_theme_constant("margin_bottom")) if _build_margin != null else 18.0
	var gap := 8.0
	var x := rect.position.x + (rect.size.x - tip_sz.x) * 0.5
	x = clampf(x, pad_x, maxf(pad_x, vp.x - pad_x - tip_sz.x))
	# Prefer above the control so a finger doesn't cover it; flip below if too close to the top.
	var y := rect.position.y - tip_sz.y - gap
	if y < pad_top:
		y = rect.end.y + gap
	y = clampf(y, pad_top, maxf(pad_top, vp.y - pad_bot - tip_sz.y))
	_build_tip_panel.position = Vector2(x, y)


static func _ignore_child_mouse(node: Node) -> void:
	for ch in node.get_children():
		if ch is Control:
			ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore_child_mouse(ch)


func _bind_build_tip(ctrl: Control, tip_title: String, tip_body: String, accent: Color) -> void:
	_ignore_child_mouse(ctrl)
	ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	ctrl.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ctrl.mouse_entered.connect(func() -> void:
		ctrl.play_theme_sound(ctrl.get_theme_sound(&"hover_sound", &"BaseButton"))
		_show_build_tip(ctrl, tip_title, tip_body, accent)
	)
	ctrl.mouse_exited.connect(func() -> void:
		if _build_tip_pinned != null and is_instance_valid(_build_tip_pinned) and _build_tip_pinned_data.size() == 3:
			_show_build_tip(_build_tip_pinned, _build_tip_pinned_data[0], _build_tip_pinned_data[1], _build_tip_pinned_data[2])
		else:
			_reset_build_tip()
	)
	ctrl.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			ctrl.play_theme_sound(ctrl.get_theme_sound(&"pressed_sound", &"BaseButton"))
			if _build_tip_pinned == ctrl:
				_reset_build_tip()
			else:
				_build_tip_pinned = ctrl
				_build_tip_pinned_data = [tip_title, tip_body, accent]
				_show_build_tip(ctrl, tip_title, tip_body, accent)
	)


func is_build_open() -> bool:
	return _overlay == OVERLAY_BUILD


func open_build_screen(levels: Dictionary = {}) -> void:
	if _build_screen == null or _overlay == OVERLAY_LAYOUT_EDIT:
		return
	if not levels.is_empty():
		_debug_levels = levels.duplicate()
	refresh_build_screen(_debug_levels)
	_set_overlay(OVERLAY_BUILD)


func close_build_screen() -> void:
	if _overlay == OVERLAY_BUILD:
		_set_overlay(OVERLAY_NONE)


func refresh_build_screen(levels: Dictionary) -> void:
	if _build_body == null:
		return
	_reset_build_tip()
	for child in _build_body.get_children():
		child.queue_free()

	var stats := Upgrades.derive_stats(levels)
	var mix := SmokeMixtures.active_mix(levels)
	var owned_comps := SmokeMixtures.owned_compound_ids(levels)

	# --- 1. SMOKE MIXTURE HERO CARD ---
	var mix_accent := (mix.color.lerp(Palette.PAPER, 0.22)) if mix != null else Palette.PAPER
	var smoke_card := _make_build_section_card(mix_accent)
	_build_body.add_child(smoke_card)

	var sc := VBoxContainer.new()
	sc.add_theme_constant_override("separation", 10)
	smoke_card.add_child(sc)

	# Header row: custom SmokeSwatch + Name / Tier / Catalyst badge
	var hero := HBoxContainer.new()
	hero.add_theme_constant_override("separation", 12)
	sc.add_child(hero)

	var swatch := SmokeSwatch.new()
	if mix != null:
		swatch.cloud_color = mix.color
		swatch.glow_amount = mix.glow
		for cid in owned_comps:
			var base_m := SmokeMixtures.by_puff_kind(SmokeMixtures.compound_index(cid) + 1)
			if base_m != null:
				swatch.comp_colors.append(base_m.color)
	_bind_build_tip(
		swatch,
		mix.name if mix != null else "White Tyre Smoke",
		mix.effect_text if mix != null else "Plain smoke blinds raiders and deals steady smoke damage.",
		mix_accent,
	)
	hero.add_child(swatch)

	var hero_info := VBoxContainer.new()
	hero_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_info.alignment = BoxContainer.ALIGNMENT_CENTER
	hero_info.add_theme_constant_override("separation", 4)
	hero.add_child(hero_info)

	var badge_row := HBoxContainer.new()
	badge_row.add_theme_constant_override("separation", 6)
	hero_info.add_child(badge_row)

	var tier_lbl := "PLAIN SMOKE"
	if mix != null:
		if mix.tier == 1:
			tier_lbl = "BASE COMPOUND"
		elif mix.tier == 2:
			tier_lbl = "2-COMPOUND MIX"
		else:
			tier_lbl = "3-COMPOUND MIX"
	var tier_badge := _make_tiny_badge(tier_lbl, mix_accent, Color(0.24, 0.16, 0.14, 0.95))
	_bind_build_tip(tier_badge, tier_lbl, "Up to 3 compatible compounds fuse into one unique smoke type.", mix_accent)
	badge_row.add_child(tier_badge)

	var cat_lv: int = int(levels.get("catalyst", 0))
	if cat_lv > 0:
		var p_pct := int(round((stats.compound_power - 1.0) * 100.0))
		var l_pct := int(round((stats.compound_linger_scale - 1.0) * 100.0))
		var cat_badge := _make_tiny_badge("✦ CATALYST +%d%% PWR · +%d%% LINGER" % [p_pct, l_pct], Palette.SCRAP, Color(0.28, 0.20, 0.12, 0.95))
		_bind_build_tip(cat_badge, "Volatile Catalyst", "All smoke compounds +%d%% potency and +%d%% linger duration." % [p_pct, l_pct], Palette.SCRAP)
		badge_row.add_child(cat_badge)

	var mix_title := Label.new()
	mix_title.text = mix.name.to_upper() if mix != null else "WHITE TYRE SMOKE"
	mix_title.add_theme_font_size_override("font_size", 22)
	mix_title.add_theme_color_override("font_color", mix_accent)
	hero_info.add_child(mix_title)

	# 3-Slot Compound Formula Strip
	var formula_row := HFlowContainer.new()
	formula_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	formula_row.add_theme_constant_override("h_separation", 6)
	formula_row.add_theme_constant_override("v_separation", 6)
	hero_info.add_child(formula_row)

	for slot_i in SmokeMixtures.MAX_COMPOUNDS:
		if slot_i > 0:
			var plus := Label.new()
			plus.text = "+"
			plus.add_theme_font_size_override("font_size", 13)
			plus.add_theme_color_override("font_color", Color(0.95, 0.90, 0.82, 0.45))
			formula_row.add_child(plus)
		if slot_i < owned_comps.size():
			var cid := owned_comps[slot_i]
			var u := Upgrades.find(cid)
			var lv: int = int(levels.get(cid, 0))
			var base_m := SmokeMixtures.by_puff_kind(SmokeMixtures.compound_index(cid) + 1)
			var c_col := (base_m.color.lerp(Palette.PAPER, 0.20)) if base_m != null else Upgrades.CATEGORY_COLORS["compound"]
			var short_name := u.name.replace(" Compound", "").replace(" Mist", "").replace(" Dust", "").to_upper()
			var pips := "●".repeat(lv) + "○".repeat(maxi(0, u.max_level - lv))
			var slot_chip := _make_compound_slot_chip("%s %s %s" % [u.glyph, short_name, pips], c_col, true)
			_bind_build_tip(slot_chip, "%s (Tier %d/%d)" % [u.name, lv, u.max_level], _tip_compound_effect(cid, stats), c_col)
			formula_row.add_child(slot_chip)
		else:
			var empty_chip := _make_compound_slot_chip("○ EMPTY", Color(0.85, 0.80, 0.74, 0.35), false)
			_bind_build_tip(empty_chip, "Open Compound Slot", "Pick a compatible compound at level-up to fuse a new smoke.", Palette.PAPER)
			formula_row.add_child(empty_chip)

	# Graphical Cloud Profile Bars (2x2)
	var bars_grid := GridContainer.new()
	bars_grid.columns = 2
	bars_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars_grid.add_theme_constant_override("h_separation", 12)
	bars_grid.add_theme_constant_override("v_separation", 6)
	sc.add_child(bars_grid)

	var eff_dps := stats.smoke_damage * (mix.damage_mult if mix != null else 1.0)
	var eff_spread := stats.smoke_spread * (mix.spread_mult if mix != null else 1.0)
	var eff_life := stats.smoke_life * (mix.life_mult if mix != null else 1.0)
	var eff_heat := mix.heat_mult if mix != null else 1.0
	var heat_tag := "HEAVY"
	if eff_heat >= 1.35:
		heat_tag = "RISING"
	elif eff_heat >= 1.05:
		heat_tag = "WARM"
	elif eff_heat >= 0.75:
		heat_tag = "STEADY"
	elif eff_heat >= 0.45:
		heat_tag = "LOW"

	var m_dps := _make_stat_meter("DPS", "%.0f/s" % eff_dps, clampf(eff_dps / 60.0, 0.08, 1.0), mix_accent)
	_bind_build_tip(m_dps, "Smoke DPS", "Base smoke damage/s at full cloud density. Scales with Caustic, Pressurized, Overtune and mix type.", mix_accent)
	bars_grid.add_child(m_dps)

	var m_spread := _make_stat_meter("SPREAD", "×%.2f" % eff_spread, clampf((eff_spread - 0.5) / 1.8, 0.08, 1.0), Color("#8fd0e6"))
	_bind_build_tip(m_spread, "Cloud Spread", "How wide each puff billows. Scales with Turbine Fan, Pressurized and mix type.", Color("#8fd0e6"))
	bars_grid.add_child(m_spread)

	var m_life := _make_stat_meter("DURATION", "×%.2f" % eff_life, clampf((eff_life - 0.5) / 1.8, 0.08, 1.0), Color("#6fe08a"))
	_bind_build_tip(m_life, "Cloud Duration", "How long clouds hang before fading. Scales with Heavy Oil, Pressurized and mix type.", Color("#6fe08a"))
	bars_grid.add_child(m_life)

	var m_rise := _make_stat_meter("RISE", heat_tag, clampf(eff_heat / 1.6, 0.12, 1.0), Color("#f2a03a"))
	_bind_build_tip(m_rise, "Cloud Rise", "Low/heavy smoke hugs the ground; high/warm smoke billows upward.", Color("#f2a03a"))
	bars_grid.add_child(m_rise)

	# Active Smoke Effects (brief bullet pills)
	var fx_flow := HFlowContainer.new()
	fx_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fx_flow.add_theme_constant_override("h_separation", 6)
	fx_flow.add_theme_constant_override("v_separation", 6)
	sc.add_child(fx_flow)

	if owned_comps.is_empty():
		var plain_fx := _make_effect_bullet("☁", "Blinds & chips raiders", Palette.PAPER, false)
		_bind_build_tip(plain_fx, "White Smoke", "Raiders in smoke lose sight and take steady smoke damage.", Palette.PAPER)
		fx_flow.add_child(plain_fx)
	else:
		# Base compound live effects
		for cid in owned_comps:
			var base_m := SmokeMixtures.by_puff_kind(SmokeMixtures.compound_index(cid) + 1)
			var c_col := (base_m.color.lerp(Palette.PAPER, 0.25)) if base_m != null else Palette.PAPER
			var u := Upgrades.find(cid)
			var fx_pill := _make_effect_bullet(u.glyph, _brief_compound_effect(cid, stats), c_col, false)
			_bind_build_tip(fx_pill, u.name, _tip_compound_effect(cid, stats), c_col)
			fx_flow.add_child(fx_pill)
		# Emergent mixture bonuses
		if mix != null:
			for b_row: Array in _brief_mix_bonuses(mix, stats):
				var fx_pill := _make_effect_bullet(b_row[0], b_row[1], mix_accent, true)
				_bind_build_tip(fx_pill, "%s · %s" % [mix.name, b_row[1]], b_row[2], mix_accent)
				fx_flow.add_child(fx_pill)

	# Blocked contradictory compounds (if any and player still has compound slots)
	if owned_comps.size() > 0 and owned_comps.size() < SmokeMixtures.MAX_COMPOUNDS:
		var blocked := SmokeMixtures.blocked_compound_ids(levels)
		if not blocked.is_empty():
			var blk_row := HFlowContainer.new()
			blk_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			blk_row.add_theme_constant_override("h_separation", 6)
			blk_row.add_theme_constant_override("v_separation", 4)
			sc.add_child(blk_row)

			var blk_lbl := Label.new()
			blk_lbl.text = "CLASHES:"
			blk_lbl.add_theme_font_size_override("font_size", 10)
			blk_lbl.add_theme_color_override("font_color", Color(0.95, 0.85, 0.78, 0.50))
			blk_row.add_child(blk_lbl)

			for bid in blocked:
				var bu := Upgrades.find(bid)
				var short_b := bu.name.replace(" Compound", "").replace(" Mist", "").replace(" Dust", "")
				var b_lbl := Label.new()
				b_lbl.text = "✕ %s %s" % [bu.glyph, short_b]
				b_lbl.add_theme_font_size_override("font_size", 10)
				b_lbl.add_theme_color_override("font_color", Color(0.92, 0.50, 0.42, 0.68))
				_bind_build_tip(b_lbl, "Clashes · %s" % bu.name, "Contradicts your current compounds and won't be offered this run.", Color(0.92, 0.50, 0.42))
				blk_row.add_child(b_lbl)

	# --- 2. WEAPONS & EVOLUTIONS ---
	var owned_weapons: Array[Upgrades.UpgradeDef] = []
	for u in Upgrades.all_upgrades():
		if (u.category == "weapon" or u.is_evolution()) and int(levels.get(u.id, 0)) > 0:
			owned_weapons.append(u)

	var w_used := Upgrades.slots_used(levels, Upgrades.SLOT_WEAPON)
	var w_card := _make_build_section_card(Upgrades.CATEGORY_COLORS["weapon"])
	_build_body.add_child(w_card)

	var w_col := VBoxContainer.new()
	w_col.add_theme_constant_override("separation", 8)
	w_card.add_child(w_col)
	w_col.add_child(_make_section_header("WEAPONS", "%d / %d SLOTS" % [w_used, Upgrades.WEAPON_SLOTS], Upgrades.CATEGORY_COLORS["weapon"]))

	if owned_weapons.is_empty():
		var none_w := Label.new()
		none_w.text = "No weapons mounted yet"
		none_w.add_theme_font_size_override("font_size", 12)
		none_w.add_theme_color_override("font_color", Color(0.95, 0.90, 0.82, 0.50))
		w_col.add_child(none_w)
	else:
		var w_flow := HFlowContainer.new()
		w_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		w_flow.add_theme_constant_override("h_separation", 8)
		w_flow.add_theme_constant_override("v_separation", 8)
		w_col.add_child(w_flow)
		for u in owned_weapons:
			var lv: int = int(levels.get(u.id, 0))
			var col_u: Color = Upgrades.CATEGORY_COLORS[u.category]
			var stat_txt := Upgrades.weapon_stat_line(u.id, lv) if not u.is_evolution() else u.evolution_text
			var w_tile := _make_upgrade_tile(u, lv, col_u, stat_txt)
			var w_tip := u.evolution_text if u.is_evolution() else u.describe(lv).replace("\n", " · ")
			_bind_build_tip(w_tile, u.name, w_tip, col_u)
			w_flow.add_child(w_tile)

	# --- 3. ACTIVE SYNERGIES ---
	var syns := Upgrades.active_synergies(levels)
	if not syns.is_empty():
		var syn_card := _make_build_section_card(Palette.SCRAP)
		_build_body.add_child(syn_card)

		var syn_col := VBoxContainer.new()
		syn_col.add_theme_constant_override("separation", 8)
		syn_card.add_child(syn_col)
		syn_col.add_child(_make_section_header("SYNERGIES", "%d ACTIVE" % syns.size(), Palette.SCRAP))

		var syn_flow := HFlowContainer.new()
		syn_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		syn_flow.add_theme_constant_override("h_separation", 8)
		syn_flow.add_theme_constant_override("v_separation", 6)
		syn_col.add_child(syn_flow)

		for s in syns:
			var sp := PanelContainer.new()
			var sst := StyleBoxFlat.new()
			sst.bg_color = Color(0.24, 0.17, 0.12, 0.92)
			sst.border_width_left = 3
			sst.border_color = Palette.SCRAP
			sst.set_corner_radius_all(6)
			sst.content_margin_left = 9
			sst.content_margin_right = 9
			sst.content_margin_top = 5
			sst.content_margin_bottom = 5
			sp.add_theme_stylebox_override("panel", sst)

			var sv := VBoxContainer.new()
			sv.add_theme_constant_override("separation", 2)
			sp.add_child(sv)

			var sn := Label.new()
			sn.text = "⚡ %s" % s.name.to_upper()
			sn.add_theme_font_size_override("font_size", 11)
			sn.add_theme_color_override("font_color", Palette.SCRAP)
			sv.add_child(sn)

			var sd := Label.new()
			sd.text = s.text
			sd.add_theme_font_size_override("font_size", 10)
			sd.add_theme_color_override("font_color", Color(0.96, 0.92, 0.86, 0.85))
			sv.add_child(sd)

			syn_flow.add_child(sp)

	# --- 4. MODS (Smoke, Armory, Chassis, Overtune) ---
	var owned_mods: Array[Upgrades.UpgradeDef] = []
	for u in Upgrades.all_upgrades():
		if u.category in ["smoke", "armory", "car"] and int(levels.get(u.id, 0)) > 0:
			owned_mods.append(u)
	var overtunes := int(levels.get("overtune", 0))

	var m_used := Upgrades.slots_used(levels, Upgrades.SLOT_MOD)
	var m_card := _make_build_section_card(Upgrades.CATEGORY_COLORS["armory"])
	_build_body.add_child(m_card)

	var m_col := VBoxContainer.new()
	m_col.add_theme_constant_override("separation", 8)
	m_card.add_child(m_col)
	m_col.add_child(_make_section_header("MODS", "%d / %d SLOTS" % [m_used, Upgrades.MOD_SLOTS], Upgrades.CATEGORY_COLORS["armory"]))

	if owned_mods.is_empty() and overtunes == 0:
		var none_m := Label.new()
		none_m.text = "No chassis, smoke, or armory mods yet"
		none_m.add_theme_font_size_override("font_size", 12)
		none_m.add_theme_color_override("font_color", Color(0.95, 0.90, 0.82, 0.50))
		m_col.add_child(none_m)
	else:
		var m_flow := HFlowContainer.new()
		m_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m_flow.add_theme_constant_override("h_separation", 8)
		m_flow.add_theme_constant_override("v_separation", 6)
		m_col.add_child(m_flow)
		for u in owned_mods:
			var lv: int = int(levels.get(u.id, 0))
			var col_u: Color = Upgrades.CATEGORY_COLORS[u.category]
			var m_tile := _make_upgrade_tile(u, lv, col_u, _brief_mod_stat(u.id, lv))
			_bind_build_tip(m_tile, "%s (Tier %d/%d)" % [u.name, lv, u.max_level], u.describe(lv), col_u)
			m_flow.add_child(m_tile)
		if overtunes > 0:
			var ot_u := Upgrades.overtune_upgrade()
			var ot_tile := _make_upgrade_tile(ot_u, overtunes, Upgrades.CATEGORY_COLORS["tune"], "+%d%% all dmg" % int(round(Upgrades.OVERTUNE_BONUS * float(overtunes) * 100.0)))
			_bind_build_tip(ot_tile, "Overtune ×%d" % overtunes, "+%d%% weapon and smoke damage." % int(round(Upgrades.OVERTUNE_BONUS * float(overtunes) * 100.0)), Upgrades.CATEGORY_COLORS["tune"])
			m_flow.add_child(ot_tile)


static func _make_build_section_card(accent: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.18, 0.125, 0.11, 0.92)
	st.border_width_top = 3
	st.border_color = accent
	st.set_corner_radius_all(9)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 12
	st.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", st)
	return panel


static func _make_section_header(title: String, right_text: String, accent: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var l := Label.new()
	l.text = title
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", accent)
	row.add_child(l)
	var r := Label.new()
	r.text = right_text
	r.add_theme_font_size_override("font_size", 11)
	r.add_theme_color_override("font_color", Color(0.95, 0.90, 0.82, 0.60))
	row.add_child(r)
	return row


static func _make_tiny_badge(txt: String, fg: Color, bg: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.set_border_width_all(1)
	st.border_color = Color(fg.r, fg.g, fg.b, 0.65)
	st.set_corner_radius_all(4)
	st.content_margin_left = 6
	st.content_margin_right = 6
	st.content_margin_top = 2
	st.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", st)
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 10)
	l.add_theme_color_override("font_color", fg)
	p.add_child(l)
	return p


static func _make_compound_slot_chip(txt: String, col: Color, filled: bool) -> PanelContainer:
	var p := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.24, 0.17, 0.15, 0.92) if filled else Color(0.14, 0.10, 0.09, 0.55)
	st.set_border_width_all(1)
	st.border_color = col if filled else Color(0.80, 0.74, 0.68, 0.25)
	st.set_corner_radius_all(5)
	st.content_margin_left = 7
	st.content_margin_right = 7
	st.content_margin_top = 3
	st.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", st)
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", col if filled else Color(0.85, 0.80, 0.74, 0.42))
	p.add_child(l)
	return p


static func _make_stat_meter(label: String, value_txt: String, frac: float, col: Color) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 3)

	var top := HBoxContainer.new()
	top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(top)

	var l := Label.new()
	l.text = label
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 10)
	l.add_theme_color_override("font_color", Color(0.95, 0.90, 0.82, 0.65))
	top.add_child(l)

	var v := Label.new()
	v.text = value_txt
	v.add_theme_font_size_override("font_size", 11)
	v.add_theme_color_override("font_color", col)
	top.add_child(v)

	var bar := _make_bar(5.0, col)
	bar["fill"].anchor_right = clampf(frac, 0.05, 1.0)
	box.add_child(bar["root"])
	return box


static func _make_effect_bullet(glyph: String, text: String, accent: Color, highlighted: bool) -> PanelContainer:
	var p := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(accent.r * 0.28, accent.g * 0.24, accent.b * 0.22, 0.92) if highlighted else Color(0.22, 0.155, 0.135, 0.92)
	st.border_width_left = 3
	if highlighted:
		st.border_width_top = 1
		st.border_width_right = 1
		st.border_width_bottom = 1
	st.border_color = accent
	st.set_corner_radius_all(5)
	st.content_margin_left = 8
	st.content_margin_right = 8
	st.content_margin_top = 4
	st.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", st)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	p.add_child(row)

	var g := Label.new()
	g.text = glyph
	g.add_theme_font_size_override("font_size", 12)
	g.add_theme_color_override("font_color", accent)
	row.add_child(g)

	var t := Label.new()
	t.text = text
	t.add_theme_font_size_override("font_size", 11)
	t.add_theme_color_override("font_color", Palette.PAPER)
	row.add_child(t)
	return p


static func _make_upgrade_tile(u: Upgrades.UpgradeDef, lv: int, accent: Color, stat_txt: String) -> PanelContainer:
	var p := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.23, 0.16, 0.14, 0.92)
	st.border_width_left = 3
	st.border_color = accent
	st.set_corner_radius_all(6)
	st.content_margin_left = 9
	st.content_margin_right = 10
	st.content_margin_top = 5
	st.content_margin_bottom = 5
	p.add_theme_stylebox_override("panel", st)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	p.add_child(col)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 5)
	col.add_child(top)

	var g := Label.new()
	g.text = u.glyph
	g.add_theme_font_size_override("font_size", 13)
	g.add_theme_color_override("font_color", accent)
	top.add_child(g)

	var nm := Label.new()
	nm.text = u.name.to_upper()
	nm.add_theme_font_size_override("font_size", 11)
	nm.add_theme_color_override("font_color", Palette.PAPER)
	top.add_child(nm)

	var pips := Label.new()
	if u.is_evolution():
		pips.text = "✦"
	elif u.max_level >= 999:
		pips.text = "×%d" % lv
	else:
		pips.text = "●".repeat(lv) + "○".repeat(maxi(0, u.max_level - lv))
	pips.add_theme_font_size_override("font_size", 11)
	pips.add_theme_color_override("font_color", accent)
	top.add_child(pips)

	if stat_txt != "":
		var s := Label.new()
		s.text = stat_txt
		s.add_theme_font_size_override("font_size", 10)
		s.add_theme_color_override("font_color", Color(0.95, 0.90, 0.82, 0.72))
		col.add_child(s)
	return p


static func _brief_compound_effect(cid: String, stats: Upgrades.Stats) -> String:
	match cid:
		"ash": return "Slow -%d%%" % int(round(stats.ash_slow * 100.0))
		"ember": return "Kill blast %d dmg (%.1fm)" % [int(round(stats.ember_damage)), stats.ember_radius]
		"toxic": return "Corrode %d/s" % int(round(stats.toxic_dps))
		"vapor": return "+%d%% blast/ram · %d pop" % [int(round(stats.vapor_vuln * 100.0)), int(round(stats.vapor_blast_damage))]
		"static": return "Jolt %d dmg + arc" % int(round(stats.static_jolt_damage))
		"coolant": return "Chill -%d%% · %.1fs seize" % [int(round(stats.coolant_chill * 100.0)), stats.coolant_seize_duration]
		"ferro": return "Drag -%d%% · +%d%% KB" % [int(round(stats.ferro_drag * 100.0)), int(round(stats.ferro_knockback * 100.0))]
		"brimstone": return "+%d%% all dmg · swerve" % int(round(stats.brimstone_vuln * 100.0))
		"resin": return "Tyre drag -%d%% · %.1fm snag" % [int(round(stats.resin_drag * 100.0)), stats.resin_snag_radius]
	return ""


static func _tip_compound_effect(cid: String, stats: Upgrades.Stats) -> String:
	match cid:
		"ash": return "Slows raiders by %d%% in smoke and briefly after." % int(round(stats.ash_slow * 100.0))
		"ember": return "Raiders killed while coated burst for %d damage in %.1fm and ignite neighbours." % [int(round(stats.ember_damage)), stats.ember_radius]
		"toxic": return "Corrodes coated raiders for %d damage/s after leaving smoke." % int(round(stats.toxic_dps))
		"vapor": return "Cuts accel, adds +%d%% blast/ram damage taken, and chain-detonates on fire (%d dmg)." % [int(round(stats.vapor_vuln * 100.0)), int(round(stats.vapor_blast_damage))]
		"static": return "Charges raiders in smoke until they jolt for %d damage, stagger and arc to a neighbour." % int(round(stats.static_jolt_damage))
		"coolant": return "Chills turning and accel by %d%%; sustained exposure seizes engines for %.1fs." % [int(round(stats.coolant_chill * 100.0)), stats.coolant_seize_duration]
		"ferro": return "Weighs raiders down %d%% and adds +%d%% knockback taken." % [int(round(stats.ferro_drag * 100.0)), int(round(stats.ferro_knockback * 100.0))]
		"brimstone": return "Marks raiders for +%d%% damage from all sources and makes them swerve." % int(round(stats.brimstone_vuln * 100.0))
		"resin": return "Gums raider tyres (-%d%% escape accel) and snags colliding raiders within %.1fm." % [int(round(stats.resin_drag * 100.0)), stats.resin_snag_radius]
	return ""


static func _brief_mix_bonuses(mix: SmokeMixtures.MixDef, stats: Upgrades.Stats) -> Array:
	var out: Array = []
	if mix.ignite:
		out.append(["🔥", "Ignites on contact", "Sets raiders alight on contact, dealing burn damage and lighting oil."])
	if mix.bonus_dps > 0.0:
		var dps := int(round(mix.bonus_dps * stats.compound_power))
		out.append(["✦", "+%d/s mix burn" % dps, "Deals an extra %d damage/s inside this mixture's clouds." % dps])
	if mix.spark_interval > 0.0:
		var dmg := int(round(mix.spark_damage * stats.compound_power))
		out.append(["⚡", "Auto-bolts %d dmg" % dmg, "Clouds spontaneously strike nearby raiders for %d damage and light oil." % dmg])
	if mix.pull_force > 0.0:
		out.append(["◎", "Pulls raiders inward", "Magnetic drag yanks raiders toward the cloud's centre."])
	if mix.seize_rate_mult > 1.01:
		var pct := int(round((mix.seize_rate_mult - 1.0) * 100.0))
		out.append(["❄", "Seize +%d%% faster" % pct, "Coolant buildup fills %d%% faster, seizing engines sooner." % pct])
	if mix.charge_rate_mult > 1.01:
		var pct := int(round((mix.charge_rate_mult - 1.0) * 100.0))
		out.append(["☈", "Jolt +%d%% faster" % pct, "Static charge builds %d%% faster, triggering more frequent jolts." % pct])
	if mix.vuln_bonus > 0.0:
		var pct := int(round(mix.vuln_bonus * 100.0))
		out.append(["◈", "+%d%% extra vuln" % pct, "Coated raiders take +%d%% more damage from every source." % pct])
	if mix.drag_bonus > 0.0:
		var pct := int(round(mix.drag_bonus * 100.0))
		out.append(["▼", "+%d%% extra drag" % pct, "Cuts raider top speed by an extra %d%% while coated." % pct])
	if mix.blind_mult > 1.05:
		out.append(["◉", "Blind ×%.1f" % mix.blind_mult, "Smoke blindness lasts %.1f× longer after leaving the cloud." % mix.blind_mult])
	if mix.linger_mult > 1.01:
		var pct := int(round((mix.linger_mult - 1.0) * 100.0))
		out.append(["⏳", "Linger +%d%%" % pct, "All compound effects applied by this smoke last %d%% longer." % pct])
	if mix.sway_bonus > 0.0:
		out.append(["〰", "Wild swerve", "Throws coated raiders off their steering line."])
	if mix.blast_radius_mult > 1.01:
		var pct := int(round((mix.blast_radius_mult - 1.0) * 100.0))
		out.append(["💥", "Blast +%d%% radius" % pct, "Octane Vapor detonations hit a %d%% wider blast radius." % pct])
	return out


static func _brief_mod_stat(id: String, lv: int) -> String:
	match id:
		"engine": return "+%d%% accel" % (lv * 12)
		"gearing": return "+%d%% top speed" % (lv * 8)
		"steering": return "Tier %d handling" % lv
		"armor": return "+%d max hull" % int(Upgrades.ARMOR_HP * float(lv))
		"magnet": return "+%d%% pickup range" % (lv * 40)
		"sifter": return "+%d%% scrap XP" % int(round(Upgrades.SIFTER_XP * float(lv) * 100.0))
		"overdrive": return "+%d tanks · +%d%% spd" % [int(Upgrades.OVERDRIVE_TANKS[lv]), int(round(float(Upgrades.OVERDRIVE_SPEED[lv]) * 100.0))]
		"rich": return "+%d%% smoke vol" % (lv * 35)
		"fan": return "+%d%% spread + fan" % (lv * 16)
		"linger": return "+%d%% duration" % (lv * 25)
		"caustic": return "+%d%% smoke dmg" % (lv * 25)
		"pressurized": return "+%d%% all smoke" % int(round(float(Upgrades.PRESSURIZED_BONUS[lv]) * 100.0))
		"hotloads": return "+%d%% weapon dmg" % int(round(Upgrades.HOTLOADS_DAMAGE * float(lv) * 100.0))
		"beltfeed": return "-%d%% reload" % int(round(Upgrades.BELTFEED_COOLDOWN * float(lv) * 100.0))
		"overbore": return "+%d%% radius/reach" % int(round(Upgrades.OVERBORE_AREA * float(lv) * 100.0))
		"dynamo": return "+%d%% drift haste" % int(round(Upgrades.DYNAMO_HASTE * float(lv) * 100.0))
		"salvo": return "+%d count/jumps" % int(Upgrades.SALVO_EXTRA[mini(lv, 2)])
	return ""


func refresh_debug_time(seconds: float) -> void:
	_debug_time_s = maxf(0.0, seconds)
	if _debug_time_value == null or _debug_time_desc == null:
		return
	_debug_time_value.text = _format_time(_debug_time_s)
	var hp_scale := 1.0 + _debug_time_s / EnemySystem.Spawner.HP_GROWTH_SECONDS
	var dmg_scale := 1.0 + _debug_time_s / EnemySystem.Spawner.DAMAGE_GROWTH_SECONDS
	_debug_time_desc.text = "%s · HP ×%.2f · DMG ×%.2f" % [EnemySystem.Spawner.describe(_debug_time_s), hp_scale, dmg_scale]


func refresh_debug_upgrades(levels: Dictionary) -> void:
	_debug_levels = levels.duplicate()
	for id: String in _debug_rows.keys():
		var row: Dictionary = _debug_rows[id]
		var u: Upgrades.UpgradeDef = row["u"]
		var pips: Label = row["pips"]
		var desc: Label = row["desc"]
		var minus_btn: Button = row["minus"]
		var plus_btn: Button = row["plus"]
		var max_btn: Button = row["max_btn"]
		if u.id == "patch":
			pips.text = "INSTANT"
			desc.text = u.describe(1)
			continue
		var lv: int = int(levels.get(u.id, 0))
		var maxed := lv >= u.max_level
		pips.text = "%s (%d/%d)" % ["●".repeat(lv) + "○".repeat(maxi(0, u.max_level - lv)), lv, u.max_level]
		if maxed:
			desc.text = "MAXED · %s" % u.describe(u.max_level)
		else:
			desc.text = "Next: %s" % u.describe(lv + 1)
		if minus_btn != null:
			minus_btn.disabled = lv <= 0
			minus_btn.modulate.a = 0.35 if lv <= 0 else 1.0
		plus_btn.disabled = maxed
		plus_btn.modulate.a = 0.35 if maxed else 1.0
		if max_btn != null:
			max_btn.disabled = maxed
			max_btn.modulate.a = 0.35 if maxed else 1.0


func set_player_stats(stats: PlayerStats) -> void:
	_player_stats = stats


func close_stats_screen() -> void:
	if _overlay == OVERLAY_STATS:
		_set_overlay(OVERLAY_NONE)


func open_stats_screen() -> void:
	if _player_stats == null or _stats_screen == null or _overlay == OVERLAY_LAYOUT_EDIT:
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
	_set_overlay(OVERLAY_STATS)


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
	btn.theme_type_variation = &"CtaButton"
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
