extends SceneTree

# godot --headless --path godot-proto --fixed-fps 60 -s res://tools/verify_smoke_creator.gd
const TMP_PATH := "user://verify_smoke_overrides_tmp.json"
const CLASH := SmokeMixtures.BIT_EMBER | SmokeMixtures.BIT_COOLANT

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, description: String) -> bool:
	print("PASS " if ok else "FAIL ", description)
	if not ok:
		_failures += 1
	return ok


func _run() -> void:
	SmokeMixtures.ensure_init()
	# Ignore existing user designs in memory. Never write to the game's override paths.
	SmokeMixtures.reset_all_overrides(false)
	_verify_mixtures()
	SmokeMixtures.reset_all_overrides(false)
	if FileAccess.file_exists(TMP_PATH):
		_check(DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_PATH)) == OK,
			"Removed temporary overrides")
	var original_touch := Input.emulate_touch_from_mouse
	await _verify_game()
	SmokeMixtures.reset_all_overrides(false)
	Input.emulate_touch_from_mouse = original_touch
	print("Smoke Creator verification: ", _failures, " failure(s)")
	quit(0 if _failures == 0 else 1)


func _verify_mixtures() -> void:
	var mixes := SmokeMixtures.all_mixes()
	_check(mixes.size() == 61, "61 built-in mixtures")
	var invalid: Array[String] = []
	for mix in mixes:
		if (mix.is_custom or mix.scale_mult != 1.0 or mix.density_mult != 1.0
				or mix.turbulence_mult != 1.0 or mix.secondary_mix != 0.0 or mix.ambient_fx != 0):
			invalid.append(mix.id)
	_check(invalid.is_empty(), "Neutral visual and FX defaults. Exceptions: %s" % [invalid])
	var base := SmokeMixtures.by_mask(SmokeMixtures.BIT_ASH)
	if not _check(base != null, "Ash is registered"):
		return
	base.scale_mult = 1.5
	base.density_mult = 0.75
	base.bonus_dps = 7.0
	_check(not SmokeMixtures.can_add_compound("coolant", {"ember": 1}), "Default clash blocks coolant")
	var custom := SmokeMixtures.get_or_create_mix_for_mask(CLASH)
	if not _check(custom != null and custom.is_custom, "Created custom ember + coolant"):
		return
	custom.name = "Thermal Shock"
	custom.turbulence_mult = 1.25
	custom.secondary_mix = 0.5
	custom.ambient_fx = SmokeMixtures.FX_SPARKS | SmokeMixtures.FX_FROST_MIST
	var expected_base := base.clone()
	var expected_custom := custom.clone()
	var result := SmokeMixtures.save_overrides(TMP_PATH)
	if not _check(result.ok and result.path == TMP_PATH and result.count == 2, "Saved two temporary overrides"):
		return
	SmokeMixtures.reset_all_overrides(false)
	_check(base.scale_mult == 1.0 and SmokeMixtures.by_mask(CLASH) == null
		and not SmokeMixtures.can_add_compound("coolant", {"ember": 1}), "Reset restores defaults and clash")
	SmokeMixtures.load_overrides(TMP_PATH)
	_check(expected_base.equals_values(SmokeMixtures.by_mask(base.mask)), "Reloaded base edits")
	custom = SmokeMixtures.by_mask(CLASH)
	if not _check(custom != null and custom.is_custom and expected_custom.equals_values(custom),
			"Reloaded custom mixture and FX"):
		return
	_check(SmokeMixtures.can_add_compound("coolant", {"ember": 1})
		and SmokeMixtures.can_add_compound("ember", {"coolant": 1}), "Reload unlocks both directions")
	var snippet := SmokeMixtures.to_gdscript_snippet(custom)
	_check(snippet.begins_with("SmokeMixtures.get_or_create_mix_for_mask(%d).apply_dict(" % CLASH)
		and snippet.contains(custom.name) and snippet.contains("turbulence_mult"), "Exported custom GDScript")


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func _verify_game() -> void:
	var main := preload("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	seed(1234)
	_check(main._creator == null, "Main starts without loading the creator node")
	Input.emulate_touch_from_mouse = true
	main._hud.begin_layout_edit()
	main.open_smoke_creator()
	var creator: SmokeCreatorMode = main._creator
	if not _check(main._phase == GamePhase.CREATOR and creator != null, "Opened desktop creator"):
		main.queue_free()
		return
	var stage := creator.get_stage()
	var ui := creator.get_ui()
	_check(not Input.emulate_touch_from_mouse and not main._hud._hud_layer.visible
		and not main._hud._title_screen.visible and not main._hud.is_editing_layout()
		and not main._hud._pause_btn.visible and ui.visible, "Creator takes mouse input and closes the HUD and layout editor")
	var modes := {
		SmokeCreatorStage.EMIT_DONUT: "Donut", SmokeCreatorStage.EMIT_PLUME: "Plume",
		SmokeCreatorStage.EMIT_PULSE: "Pulse", SmokeCreatorStage.EMIT_DRIVE: "Drive",
	}
	for mode: int in modes:
		ui.emit_mode_changed.emit(mode)
		if mode == SmokeCreatorStage.EMIT_DRIVE:
			_key(KEY_W, true)
		for i in 30:
			await process_frame
		if mode == SmokeCreatorStage.EMIT_DRIVE:
			_key(KEY_W, false)
		_check(stage.get_emit_mode() == mode and main._smoke.count > 0, "%s emits smoke" % modes[mode])

	ui.emit_mode_changed.emit(SmokeCreatorStage.EMIT_PLUME)
	stage.spawn_test_raiders()
	_check(stage.get_telemetry().raiders == 4, "Spawned four test raiders")
	for i in 30:
		await process_frame
	# Smoke may already have killed a raider. Compare with the live roster.
	var telemetry := stage.get_telemetry()
	_check(telemetry.raiders == main._enemies.active.size() and telemetry.puffs == main._smoke.count
		and telemetry.peak_density > 0.0, "Telemetry tracks raiders and cloud density")
	var overlays := stage.get_raider_overlays()
	_check(not overlays.is_empty() and overlays[0].pos.is_finite() and overlays[0].hp_frac > 0.0,
		"Raider overlays include screen coordinates and health")
	stage.trigger_heat_blast()
	stage.trigger_arc_coil()
	var before_oil: int = main._smoke.count
	stage.lay_oil_patch()
	_check(main._smoke.count > before_oil, "Oil patch adds puffs")
	telemetry = stage.get_telemetry()
	_check(telemetry.blasts > 0 and telemetry.bolts > 0 and not main._combat._bolts.is_empty(),
		"Heat blast and coil arc fire")
	for i in 30:
		await process_frame
	_check(main._combat._bolts.is_empty(), "Preview bolts expire")

	ui.unlock_clashes_changed.emit(true)
	ui.mix_selected.emit(CLASH)
	ui.mix_field_changed.emit("scale_mult", 2.0)
	ui.mix_field_changed.emit("density_mult", 0.5)
	ui.test_drive_requested.emit()
	var active := SmokeMixtures.active_mix(main._levels)
	_check(main._phase == GamePhase.PLAYING and active != null and active.mask == CLASH
		and active.is_custom and Input.emulate_touch_from_mouse, "Test drive applies custom mix and restores touch")
	# At full intensity, base radii are 0.7–1.0 and density is 0.9.
	main._car.rear_tyre_heat = 1.0
	main._car.rear_tyre_slip = CarBody.TYRE_SMOKE_SCRUB_SLIP
	main._emit_tyre_smoke(0.05)
	_check(main._smoke.count > 0 and main._smoke.start_radius[0] >= 1.39
		and main._smoke.start_radius[0] <= 2.0 and is_equal_approx(main._smoke.density[0], 0.45),
		"Test drive uses edited puff size and density")
	_key(KEY_F2, true)
	_key(KEY_F2, false)
	await process_frame
	_check(main._phase == GamePhase.CREATOR and main._creator == creator and ui._mask == CLASH,
		"F2 reopens the creator with the owned mix")
	ui.exit_requested.emit()
	_check(main._phase == GamePhase.TITLE and Input.emulate_touch_from_mouse and not ui.visible,
		"Exit returns to title and restores touch")
	Input.emulate_touch_from_mouse = false
	main._hud.smoke_creator_pressed.emit()
	main.open_smoke_creator(SmokeMixtures.BIT_ASH)
	_check(ui._mask == SmokeMixtures.BIT_ASH, "Explicit initial mask overrides the default")
	ui.exit_requested.emit()
	_check(not Input.emulate_touch_from_mouse, "Re-entry preserves disabled touch emulation")
	main.queue_free()
	await process_frame
	SmokeMixtures.reset_all_overrides(false)
	var launcher := preload("res://scenes/smoke_creator.tscn").instantiate()
	root.add_child(launcher)
	await process_frame
	var launched := launcher.get_node_or_null("Main")
	_check(launched != null and launched._phase == GamePhase.CREATOR, "Standalone scene launches creator")
	launcher.queue_free()
	await process_frame
