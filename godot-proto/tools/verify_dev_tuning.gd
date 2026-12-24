extends SceneTree

# godot --headless --path godot-proto --fixed-fps 60 -s res://tools/verify_dev_tuning.gd
#
# Checks that the enemy, train and world sliders can show their defaults, that every parameter
# reaches the game, and that the Dev Mode screens open. Writes nothing to user://.

const FRAMES_AT_EXTREMES := 240
const DEBUT_OF_EVERYTHING := 900.0
const GAMEPLAY_SECTIONS := [DevTuning.SECTION_ENEMIES, DevTuning.SECTION_TRAIN, DevTuning.SECTION_WORLD]

var _failures := 0
var _main: Node


func _initialize() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	_run.call_deferred()


func _check(ok: bool, description: String) -> void:
	print("PASS " if ok else "FAIL ", description)
	if not ok:
		_failures += 1


func _run() -> void:
	await process_frame
	_reset()
	_check_slider_grids()
	_check_static_mirrors()
	_check_enemy_specs()
	_check_living_enemies()
	_check_drops()
	await _check_dromedary_speed()
	await _check_train()
	_check_screens()
	await _check_extremes()
	_reset()
	print("Dev tuning verification: ", _failures, " failure(s)")
	quit(0 if _failures == 0 else 1)


func _reset() -> void:
	for p in DevTuning.all_params():
		DevTuning.set_value(p.id, p.default_val, false)


func _is_enemy_stat(id: String) -> bool:
	for kind: String in DevTuning.ENEMY_TITLES:
		if id.begins_with("enemy_%s_" % kind):
			return true
	return false


func _check_slider_grids() -> void:
	var off_grid: Array[String] = []
	for p in DevTuning.all_params():
		if p.section not in GAMEPLAY_SECTIONS:
			continue
		var steps := (p.default_val - p.min_val) / p.step
		if p.default_val < p.min_val or p.default_val > p.max_val or absf(steps - roundf(steps)) > 0.01:
			off_grid.append(p.id)
	_check(off_grid.is_empty(), "Every default sits on its slider. Off it: %s" % [off_grid])


func _check_static_mirrors() -> void:
	var script: GDScript = load("res://scripts/dev_tuning.gd")
	var unmirrored: Array[String] = []
	for p in DevTuning.all_params():
		if _is_enemy_stat(p.id):
			continue
		var before: Variant = script.get(p.id)
		DevTuning.set_value(p.id, p.max_val if p.value < p.max_val else p.min_val, false)
		var after: Variant = script.get(p.id)
		if before == null or not is_equal_approx(before, p.default_val) or not is_equal_approx(after, p.value):
			unmirrored.append(p.id)
		DevTuning.set_value(p.id, p.default_val, false)
	_check(unmirrored.is_empty(), "Every parameter reaches its static var. Missing: %s" % [unmirrored])


func _check_enemy_specs() -> void:
	var enemies: EnemySystem = _main._enemies
	var unlisted: Array[String] = []
	var unapplied: Array[String] = []
	for kind: String in enemies.specs:
		var spec: EnemySystem.EnemySpec = enemies.specs[kind]
		if spec.base != null or spec.driver != null:
			# A biome's variant follows the sliders of the kind it is built on,
			# and a biome's own creature has its numbers in its biome file.
			continue
		if not DevTuning.ENEMY_TITLES.has(kind):
			unlisted.append(kind)
			continue
		for p in DevTuning.params_in_section(DevTuning.SECTION_ENEMIES):
			var prefix := "enemy_%s_" % kind
			if not p.id.begins_with(prefix):
				continue
			DevTuning.set_value(p.id, p.max_val, false)
			if not is_equal_approx(enemies.specs[kind].get(p.id.trim_prefix(prefix)), p.max_val):
				unapplied.append(p.id)
			DevTuning.set_value(p.id, p.default_val, false)
	_check(unlisted.is_empty(), "Every enemy has a Dev Mode group. Missing: %s" % [unlisted])
	_check(unapplied.is_empty(), "Every enemy stat reaches its spec. Missing: %s" % [unapplied])


func _check_living_enemies() -> void:
	_main._start_run()
	var enemies: EnemySystem = _main._enemies
	var truck := enemies.spawn("truck", 90.0, 90.0, 1.0, 0.0)
	enemies.hurt(truck, truck.max_hp * 0.5)
	var health: float = truck.max_hp
	DevTuning.set_value("enemy_truck_hp", health * 2.0, false)
	_check(is_equal_approx(truck.max_hp, health * 2.0) and is_equal_approx(truck.hp, health), "Changing health rescales enemies already in play")
	DevTuning.set_value("enemy_truck_ram_scale", 2.0, false)
	_main._hp = 100.0
	_main._invulnerable = 0.0
	_main._hurt_player(truck, 10.0, 20.0)
	_check(is_equal_approx(_main._hp, 80.0), "Crash Damage scales what a collision costs")
	_reset()


func _pickup_totals_after(action: Callable) -> Dictionary:
	_main._start_run()
	_main._stats.magnet_radius = 0.0
	action.call()
	var totals := {"scrap": 0.0, "repair": 0.0}
	var tally := func(kind: String, value: float) -> void: totals[kind] += value
	for i in 600:
		_main._combat.update_pickups(1.0 / 60.0, _main._car, 100000.0, tally)
	return totals


func _check_drops() -> void:
	var kill := func() -> void:
		_main._on_enemy_killed(_main._enemies.spawn("rig", _main._car.x + 20.0, _main._car.z, 1.0, 0.0))
	DevTuning.set_value("repair_drop_chance", 50.0, false)
	DevTuning.set_value("repair_drop_value", 44.0, false)
	DevTuning.set_value("enemy_scrap_scale", 1.0, false)
	var plain := _pickup_totals_after(kill)
	DevTuning.set_value("enemy_scrap_scale", 2.0, false)
	var doubled := _pickup_totals_after(kill)
	DevTuning.set_value("enemy_scrap_scale", 0.0, false)
	var none := _pickup_totals_after(kill)
	_check(is_equal_approx(doubled["scrap"] - none["scrap"], 2.0 * (plain["scrap"] - none["scrap"])) and plain["scrap"] > none["scrap"], "Scrap Dropped scales enemy scrap: %s" % [[none, plain, doubled]])
	_check(is_equal_approx(none["repair"], 44.0), "Dropped repairs heal the tuned amount: %s" % none["repair"])
	_reset()


func _play(frames: int) -> void:
	for i in frames:
		_main._hp = 100.0
		_main._scrap = 0.0
		if _main._phase != GamePhase.PLAYING:
			_main._set_phase(GamePhase.PLAYING)
		await process_frame


func _dromedary_approach() -> float:
	_main._start_run()
	var camel: EnemySystem.Enemy = _main._enemies.spawn("camel", _main._car.x + 120.0, _main._car.z, 1.0, 0.0)
	await _play(180)
	return 120.0 - Vector2(camel.x - _main._car.x, camel.z - _main._car.z).length()


func _check_dromedary_speed() -> void:
	var plain := await _dromedary_approach()
	DevTuning.set_value("enemy_camel_speed", 30.0, false)
	var fast := await _dromedary_approach()
	_check(plain > 10.0 and fast > plain * 1.2, "Dromedaries close in, and faster when tuned to: %.1f m, %.1f m" % [plain, fast])
	_reset()


func _check_train() -> void:
	DevTuning.set_value("train_weak_hp", 200.0, false)
	DevTuning.set_value("train_crew_hp", 50.0, false)
	DevTuning.set_value("train_weak_damage_mult", 2.0, false)
	DevTuning.set_value("train_weak_kill_share", 0.5, false)
	_main._start_run()
	var train: TrainSystem = _main._train
	var line := Rails.locate(_main._car.x, _main._car.z, 100000.0, 0)
	train._spawn_train_on_line(int(line.x), _main._car, line.y)
	var spawned := train.trains[0]
	var cars := float(spawned.cars.size())
	_check(is_equal_approx(spawned.cars[0].weak_hp, 200.0) and is_equal_approx(spawned.cars[0].crew[0].hp, 50.0), "The next train takes tuned health")
	_check(is_equal_approx(spawned.max_hp, cars * 200.0), "Hull Toughness and Weak Points To Kill set its overall health")
	train._hurt_weak(spawned, spawned.cars[0], 100.0)
	_check(is_equal_approx(spawned.hp, spawned.max_hp - 200.0), "A weak point hit costs the train its tuned share")
	_reset()


func _check_screens() -> void:
	var ui: DevModeUi = _main._hud._dev_mode_ui
	for section in DevTuning.SECTION_ORDER:
		ui.open(false, section)
		var shown := ui._param_widgets.size()
		ui._only_modified = true
		ui._rebuild_body()
		_check(shown > 0 and ui._param_widgets.is_empty(), "%s opens with %d sliders" % [section, shown])


func _check_extremes() -> void:
	for lowest in [true, false]:
		_reset()
		for section: String in GAMEPLAY_SECTIONS:
			for p in DevTuning.params_in_section(section):
				DevTuning.set_value(p.id, p.min_val if lowest else p.max_val, false)
		_main._start_run()
		_main._time = DEBUT_OF_EVERYTHING
		_main._train.send_now()
		await _play(FRAMES_AT_EXTREMES)
		var broken := 0
		for enemy: EnemySystem.Enemy in _main._enemies.active:
			broken += int(not (is_finite(enemy.x) and is_finite(enemy.z) and is_finite(enemy.hp)))
		_check(broken == 0 and is_finite(_main._car.x), "The game runs with every slider at its %s (%d enemies)" % ["lowest" if lowest else "highest", _main._enemies.active.size()])
