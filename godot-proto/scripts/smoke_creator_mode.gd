class_name SmokeCreatorMode
extends Node

signal exit_requested
signal test_drive_requested(levels: Dictionary)
signal push_to_dev_requested

const DEFAULT_MASK := SmokeMixtures.BIT_ASH | SmokeMixtures.BIT_EMBER
const PREVIEW_MODS := ["catalyst", "rich", "fan", "linger", "caustic"]

var _smoke: SmokeSystem
var _stage := SmokeCreatorStage.new()
var _ui := SmokeCreatorUi.new()
var _active_mask := DEFAULT_MASK
var _unlock_clashes := false
var _preview_levels: Dictionary = {}
var _compound_tier := 1
var _ab_snapshot: SmokeMixtures.MixDef = null
var _previewing_a := false
var _b_buffer: SmokeMixtures.MixDef = null
var _active := false


func setup(
	smoke: SmokeSystem,
	car: CarBody,
	car_model: CarModel,
	enemies: EnemySystem,
	combat: Combat,
	effects: Effects,
	gibs: GibSystem,
	tracks: SkidTracks,
	enemy_tracks: SkidTracks,
	world: World,
	rails: Rails,
	camera: Camera3D,
	audio: GameAudio,
) -> void:
	_smoke = smoke
	add_child(_stage)
	add_child(_ui)
	_stage.bind_systems(smoke, car, car_model, enemies, combat, effects, gibs, tracks,
		enemy_tracks, world, rails, camera, audio)
	_ui.setup()
	if audio != null:
		_ui.apply_ui_theme(audio.get_ui_theme())
	_ui.compound_toggled.connect(_toggle_compound)
	_ui.unlock_clashes_changed.connect(_set_unlock_clashes)
	_ui.mix_selected.connect(_select_mix)
	_ui.mix_field_changed.connect(_edit_field)
	_ui.mix_blend_color_requested.connect(_blend_color)
	_ui.mix_auto_describe_requested.connect(_auto_describe)
	_ui.archetype_requested.connect(_apply_archetype)
	_ui.preview_levels_changed.connect(_set_levels)
	_ui.emit_mode_changed.connect(_set_emit_mode)
	_ui.camera_preset_changed.connect(_stage.set_camera_preset)
	_ui.time_scale_changed.connect(_stage.set_time_scale)
	_ui.pause_toggled.connect(_stage.set_paused)
	_ui.tether_toggled.connect(_stage.set_tether_raiders)
	_ui.spawn_raiders_requested.connect(_stage.spawn_test_raiders)
	_ui.clear_raiders_requested.connect(_stage.clear_test_raiders)
	_ui.heat_blast_requested.connect(_stage.trigger_heat_blast)
	_ui.coil_arc_requested.connect(_stage.trigger_arc_coil)
	_ui.oil_slick_requested.connect(_stage.lay_oil_patch)
	_ui.clear_smoke_requested.connect(_stage.clear_smoke)
	_ui.ab_store_requested.connect(_store_snapshot)
	_ui.ab_toggle_requested.connect(_toggle_snapshot)
	_ui.save_requested.connect(_save)
	_ui.push_to_dev_requested.connect(_push_to_dev)
	_ui.test_drive_requested.connect(_test_drive)
	_ui.copy_snippet_requested.connect(_copy_snippet)
	_ui.reset_mix_requested.connect(_reset_mix)
	_ui.reset_all_requested.connect(_reset_all)
	_ui.exit_requested.connect(exit_requested.emit)
	_ui.viewport_input.connect(_stage.handle_viewport_input)


func enter(initial_mask: int = -1, initial_levels: Dictionary = {}) -> void:
	if _active:
		exit()
	_active = true
	_preview_levels = Upgrades.empty_levels()
	_preview_levels.merge(initial_levels, true)
	_active_mask = initial_mask if initial_mask > 0 else DEFAULT_MASK
	if _active_mask >= (1 << SmokeMixtures.COMP_COUNT) or SmokeMixtures.mask_to_compound_ids(
			_active_mask).size() > SmokeMixtures.MAX_COMPOUNDS:
		_active_mask = DEFAULT_MASK
	var mix := SmokeMixtures.get_or_create_mix_for_mask(_active_mask)
	if mix == null:
		_active_mask = DEFAULT_MASK
		mix = SmokeMixtures.by_mask(_active_mask)
	_unlock_clashes = mix.is_custom or SmokeMixtures.mask_has_default_clash(_active_mask)
	_compound_tier = 1
	for cid in SmokeMixtures.mask_to_compound_ids(_active_mask):
		_compound_tier = maxi(_compound_tier, int(_preview_levels.get(cid, 0)))
	_sync_compounds()
	_smoke.sync_mix_tables()
	_stage.enter(_preview_levels, mix)
	_ui.set_creator_visible(true)
	_sync_ui()
	_sync_stage_controls()


func exit() -> void:
	if not _active:
		return
	_restore_b()
	_ab_snapshot = null
	_stage.exit()
	_ui.set_creator_visible(false)
	_active = false


func step(dt: float, clock: float) -> void:
	if _active:
		_stage.step(dt, clock)
		if not _ui.is_chrome_hidden():
			_ui.update_telemetry(_stage.get_telemetry(), _stage.get_raider_overlays())


func get_stage() -> SmokeCreatorStage:
	return _stage


func get_ui() -> SmokeCreatorUi:
	return _ui


func handle_key_input(event: InputEventKey) -> bool:
	if not _active or not event.pressed or event.echo:
		return false
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit:
		if event.keycode == KEY_ESCAPE:
			focus.release_focus()
		return true
	match event.keycode:
		KEY_TAB:
			_ui.toggle_chrome_hidden()
		KEY_ESCAPE:
			exit_requested.emit()
		KEY_R:
			if _stage.get_emit_mode() == SmokeCreatorStage.EMIT_DRIVE:
				return false
			_stage.reset_camera()
			_sync_stage_controls()
		KEY_P:
			_stage.set_paused(not _stage.is_paused())
			_sync_stage_controls()
		_:
			return false
	return true


func _set_emit_mode(mode: int) -> void:
	_stage.set_emit_mode(mode)
	_sync_stage_controls()


func _sync_stage_controls() -> void:
	_ui.sync_stage_controls(_stage.get_emit_mode(), _stage.get_camera_preset(),
		_stage.get_time_scale(), _stage.is_paused(), _stage.is_tether_raiders())


func _sync_compounds() -> void:
	_compound_tier = clampi(_compound_tier, 1, 3)
	for cid in SmokeMixtures.COMPOUND_IDS:
		var enabled := (_active_mask & SmokeMixtures.compound_bit(cid)) != 0
		_preview_levels[cid] = _compound_tier if enabled else 0


func _sync_ui() -> void:
	# Keep the tier available even with no ingredients. Only real upgrades go to the game.
	var controls := _preview_levels.duplicate()
	controls["compound_tier"] = _compound_tier
	_ui.sync_state(SmokeMixtures.by_mask(_active_mask), _active_mask, _unlock_clashes,
		controls, SmokeMixtures.all_mixes(), _ab_snapshot != null, _previewing_a)


func _refresh() -> void:
	_sync_compounds()
	_smoke.sync_mix_tables()
	_stage.set_active_design(_preview_levels, SmokeMixtures.by_mask(_active_mask))
	_sync_ui()


func _set_levels(levels: Dictionary) -> void:
	_compound_tier = int(levels.get("compound_tier", _compound_tier))
	for id: String in PREVIEW_MODS:
		if levels.has(id):
			_preview_levels[id] = clampi(int(levels[id]), 0, Upgrades.find(id).max_level)
	_refresh()


func _set_unlock_clashes(unlocked: bool) -> void:
	_unlock_clashes = unlocked
	_sync_ui()


func _toggle_compound(cid: String) -> void:
	var bit := SmokeMixtures.compound_bit(cid)
	if bit == 0:
		return
	if (_active_mask & bit) == 0 and SmokeMixtures.owned_count(_preview_levels) >= SmokeMixtures.MAX_COMPOUNDS:
		_ui.show_toast("Max 3 compounds per mix")
		return
	_select_mix(_active_mask ^ bit)


func _select_mix(mask: int) -> void:
	var mix := SmokeMixtures.by_mask(mask)
	if mask > 0 and mix == null:
		if not _unlock_clashes and SmokeMixtures.mask_has_default_clash(mask):
			_ui.show_toast("Clashes with current compound — enable Unlock Clashes to mix anyway")
			return
		_restore_b()
		mix = SmokeMixtures.get_or_create_mix_for_mask(mask)
		if mix == null:
			_refresh()
			_ui.show_toast("No free custom mix slots")
			return
	_restore_b()
	_active_mask = mask
	if mix != null and mix.is_custom:
		_unlock_clashes = true
	_refresh()


func _edit_field(field: String, value: Variant) -> void:
	_restore_b()
	var mix := SmokeMixtures.by_mask(_active_mask)
	if mix == null:
		return
	if field in SmokeMixtures.MixDef.FLOAT_FIELDS:
		mix.set(field, float(value))
	else:
		match field:
			"name", "effect_text": mix.set(field, str(value))
			"color", "secondary_color": mix.set(field, value)
			"color_mode", "ambient_fx": mix.set(field, int(value))
			"ignite": mix.ignite = bool(value)
	_refresh()


func _blend_color() -> void:
	_restore_b()
	_edit_field("color", SmokeMixtures.blended_color_for_mask(_active_mask))


func _auto_describe() -> void:
	_restore_b()
	var mix := SmokeMixtures.by_mask(_active_mask)
	if mix != null:
		_edit_field("effect_text", SmokeMixtures.auto_effect_text(mix))


func _apply_archetype(archetype_id: String) -> void:
	_restore_b()
	var mix := SmokeMixtures.by_mask(_active_mask)
	if mix == null:
		return
	match archetype_id:
		"storm":
			mix.spark_interval = 0.42
			mix.spark_damage = 30.0
			mix.charge_rate_mult = maxf(mix.charge_rate_mult, 1.35)
			mix.ambient_fx |= SmokeMixtures.FX_SPARKS
			mix.ambient_fx_rate = maxf(mix.ambient_fx_rate, 1.2)
			mix.glow = maxf(mix.glow, 0.34)
		"vortex":
			mix.pull_force = 11.5
			mix.ambient_fx |= SmokeMixtures.FX_VORTEX_SWIRL
			mix.ambient_fx_rate = maxf(mix.ambient_fx_rate, 1.2)
			mix.turbulence_mult = maxf(mix.turbulence_mult, 1.4)
		"napalm":
			mix.ignite = true
			mix.bonus_dps = maxf(mix.bonus_dps, 14.0)
			mix.linger_mult = maxf(mix.linger_mult, 1.30)
			mix.ambient_fx |= SmokeMixtures.FX_CINDERS | SmokeMixtures.FX_OIL_DROPLETS
			mix.ambient_fx_rate = maxf(mix.ambient_fx_rate, 1.1)
		"cryo":
			mix.seize_rate_mult = maxf(mix.seize_rate_mult, 1.40)
			mix.drag_bonus = maxf(mix.drag_bonus, 0.20)
			mix.heat_mult = minf(mix.heat_mult, 0.45)
			mix.ambient_fx |= SmokeMixtures.FX_FROST_MIST
			mix.ambient_fx_rate = maxf(mix.ambient_fx_rate, 1.2)
		"blister":
			mix.bonus_dps = maxf(mix.bonus_dps, 15.0)
			mix.vuln_bonus = maxf(mix.vuln_bonus, 0.16)
			mix.sway_bonus = maxf(mix.sway_bonus, 1.5)
			mix.linger_mult = maxf(mix.linger_mult, 1.35)
			mix.life_mult = maxf(mix.life_mult, 1.30)
		"clear_fx":
			var neutral := SmokeMixtures.MixDef.new()
			for field: String in ["damage_mult", "bonus_dps", "ignite", "spark_interval",
					"spark_damage", "pull_force", "blast_radius_mult", "drag_bonus",
					"vuln_bonus", "sway_bonus", "blind_mult", "linger_mult", "seize_rate_mult",
					"charge_rate_mult", "ambient_fx", "ambient_fx_rate"]:
				mix.set(field, neutral.get(field))
	_refresh()


func _store_snapshot() -> void:
	var mix := SmokeMixtures.by_mask(_active_mask)
	if mix == null or _previewing_a:
		return
	_ab_snapshot = mix.clone()
	_sync_ui()
	_ui.show_toast("Snapshot A stored")


func _toggle_snapshot(preview_a: bool) -> void:
	var mix := SmokeMixtures.by_mask(_active_mask)
	if mix == null or _ab_snapshot == null or preview_a == _previewing_a:
		return
	if preview_a:
		_b_buffer = mix.clone()
		mix.copy_from(_ab_snapshot)
		_previewing_a = true
	else:
		_restore_b()
	_refresh()


# The stage and game read the same registered objects. Never persist a temporary A.
func _restore_b() -> void:
	if not _previewing_a:
		return
	var mix := SmokeMixtures.by_mask(_active_mask)
	if mix != null:
		mix.copy_from(_b_buffer)
	_b_buffer = null
	_previewing_a = false
	_smoke.sync_mix_tables()


func _finish_comparison() -> void:
	if _previewing_a:
		_restore_b()
		_refresh()


func _save() -> void:
	_finish_comparison()
	var target := SmokeMixtures.OVERRIDES_USER_PATH if OS.has_feature("mobile") else ""
	var result := SmokeMixtures.save_overrides(target)
	_smoke.sync_mix_tables()
	if bool(result["ok"]):
		_ui.show_toast("Saved %d modified mixes to %s" % [int(result["count"]), str(result["path"])])
	else:
		_ui.show_toast("Save failed: %s" % str(result["error"]), Palette.CAR_STRIPE_ALT)


func _push_to_dev() -> void:
	_finish_comparison()
	var target := SmokeMixtures.OVERRIDES_USER_PATH if OS.has_feature("mobile") else ""
	SmokeMixtures.save_overrides(target)
	_smoke.sync_mix_tables()
	_ui.show_toast("Pushing to dev Mac over Tailscale...", Palette.NITRO_CYAN)
	push_to_dev_requested.emit()


func show_sync_toast(ok: bool, message: String) -> void:
	if _active and _ui != null:
		_ui.show_toast(message, Palette.REPAIR if ok else Palette.CAR_STRIPE_ALT)


func _test_drive() -> void:
	_finish_comparison()
	_sync_compounds()
	_smoke.sync_mix_tables()
	test_drive_requested.emit(_preview_levels.duplicate())


func _copy_snippet(all_modified: bool) -> void:
	_finish_comparison()
	var mix := SmokeMixtures.by_mask(_active_mask)
	if not all_modified and mix == null:
		return
	var text := SmokeMixtures.all_modified_gdscript() if all_modified else SmokeMixtures.to_gdscript_snippet(mix)
	if text.is_empty():
		_ui.show_toast("No modified mixes to copy")
		return
	DisplayServer.clipboard_set(text)
	_ui.show_toast("Copied all modified mixes" if all_modified else "Copied mix GDScript")


func _reset_mix() -> void:
	_restore_b()
	if not SmokeMixtures.reset_mix_to_default(_active_mask):
		return
	if SmokeMixtures.by_mask(_active_mask) == null:
		_active_mask = 0
	_refresh()
	_ui.show_toast("Custom mix removed" if _active_mask == 0 else "Mix reset to default")


func _reset_all() -> void:
	_restore_b()
	SmokeMixtures.reset_all_overrides()
	if SmokeMixtures.by_mask(_active_mask) == null:
		_active_mask = 0
	_refresh()
	_ui.show_toast("All overrides reset. Save to Game to update the file.")
