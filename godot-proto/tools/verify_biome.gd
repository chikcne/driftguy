extends SceneTree

# Checks one biome's raiders, creatures, hazards and nemesis by playing it.
#
#   godot --path . --headless --fixed-fps 60 -s res://tools/verify_biome.gd -- [biome=<id>] [script=<path>] [seed]
#
# biome=<id> is the biome to check (default desert). script=<path> loads a
# Biome script from anywhere on disk and puts it in place of the biome with
# its id first: a biome being written, or a throwaway one that tries the
# framework out.
#
# It starts a round in the biome with a car that cannot die and takes a
# random card at every level-up, and checks that:
#   - the biome's declarations had no mistakes (EnemyVariants.problems)
#   - every row of its wave sheet names kinds that exist, and the head-count
#     stays under its cap
#   - every variant and creature it declares can be spawned, is steered and
#     drawn for three seconds, and dies when it is hurt enough
#   - two minutes of play from 0:00 and one from 14:00 keep the head-count
#     under the cap
#   - the nemesis arrives at 30:00 as tier 1 with health that ignores the
#     clock, lives through running into a rock, pays its jackpot and reaches main.gd when it dies, and a
#     tougher tier 2 arrives at 34:00
#   - the final boss, if the biome has one, arrives and wins the run
#   - whatever the biome's own verify_report() returns, if it has one
#
# A script error in the biome's code does not stop the run: read the output
# for "SCRIPT ERROR" as well as the last line.

const RoundHarness := preload("res://tools/round_harness.gd")

var _main: Node
var _biome_id := "desert"
var _seed := 1234
var _failures := 0
var _step := 0
var _wait := 0
var _crash_left := 0
var _rock := 0
var _started := false
var _subjects: Array[EnemySystem.Enemy] = []
var _nemesis: EnemySystem.Enemy
var _first_hp := 0.0
var _peak_alive := 0
var _keys := false


func _initialize() -> void:
	var script_path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("biome="):
			_biome_id = arg.get_slice("=", 1)
		elif arg.begins_with("script="):
			script_path = arg.get_slice("=", 1)
		else:
			_seed = int(arg)
	if not script_path.is_empty():
		var script: GDScript = load(script_path)
		if script == null:
			push_error("Could not load the biome script '%s'." % script_path)
		else:
			var biome: Biome = script.new()
			_biome_id = biome.id
			Biomes.replace(biome)
	Input.emulate_touch_from_mouse = false
	root.gui_disable_input = true
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _check(ok: bool, what: String) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_failures += 1


func _key(code: Key, down: bool) -> void:
	if Input.is_key_pressed(code) == down:
		return
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func _biome() -> Biome:
	return Biomes.named(_biome_id)


func _alive_bosses(tier: int) -> Array[EnemySystem.Enemy]:
	var found: Array[EnemySystem.Enemy] = []
	var enemies: EnemySystem = _main._enemies
	for list: Array in [enemies.active, enemies.monsters.burrowed]:
		for e: EnemySystem.Enemy in list:
			if (tier > 0 and e.tier == tier) or (tier == 0 and e.final_boss):
				found.append(e)
	return found


func _set_clock(seconds: float) -> void:
	_main._advance_debug_time(seconds - float(_main._time))


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		if not RoundHarness.start_round(_main, _biome_id, _seed):
			print("Biome verification: 1 failure(s)")
			quit(1)
			return true
	# Unkillable, and never left waiting at a level-up.
	RoundHarness.keep_alive(_main)
	if _main._phase == GamePhase.LEVELUP:
		var choices: Array = Upgrades.roll_choices(_main._levels, 3, _main._level)
		_main._pick_guard = 0.0
		if not choices.is_empty():
			_main._apply_upgrade(choices[randi() % choices.size()])
	if _main._phase != GamePhase.PLAYING and _step < 90:
		_main._set_phase(GamePhase.PLAYING)
	# It drives in a drifting circle, so that smoke is laid and things die.
	if _keys:
		var t := fmod(float(Engine.get_process_frames()) / 60.0, 5.0)
		_key(KEY_W, true)
		_key(KEY_D, t > 1.5)
		_key(KEY_SPACE, t > 1.5 and fmod(t, 1.0) < 0.6)
		Input.flush_buffered_events()
	_peak_alive = maxi(_peak_alive, EnemySystem.Spawner.alive(_main._enemies))
	if _crash_left > 0:
		_crash()
	if _wait > 0:
		_wait -= 1
		return false
	return _advance()


# Throws the nemesis at a rock right in front of it.
func _crash() -> void:
	var world: Node = _main._world
	if _rock == 0:
		_rock = world.add_collider(_nemesis.x + (_nemesis.spec as EnemySystem.EnemySpec).radius + 2.5, _nemesis.z, 2.0)
		world.refresh_colliders()
	_nemesis.vx = 56.0
	_nemesis.vz = 0.0
	_crash_left -= 1
	if _crash_left == 0:
		world.remove_collider(_rock)
		world.refresh_colliders()


# One step of the script each time the wait runs out.
func _advance() -> bool:
	var enemies: EnemySystem = _main._enemies
	var biome := _biome()
	var ctx: BiomeContext = _main._biomes.ctx
	_step += 1
	match _step:
		1:
			_check(enemies.variants.problems.is_empty(), "The biomes' declarations have no mistakes. Found: %s" % [enemies.variants.problems])
			_check(Route.biome_id_at(_main._car.x, _main._car.z) == _biome_id, "The round starts in %s" % biome.title)
			var bad_rows: PackedStringArray = []
			# The field is read off the sheet in play, which is still the last
			# round's until the spawner's first frame in this one.
			if EnemySystem.Spawner.current != biome:
				_main._spawner._enter_biome(biome, float(_main._time), enemies)
			for minute in 34:
				var row: Array = biome.wave_row(minute)
				for entry: Array in row[1]:
					if not enemies.specs.has(entry[0]):
						bad_rows.append("%d: %s" % [minute, entry[0]])
				if EnemySystem.Spawner.field_at(float(minute) * 60.0) > float(biome.alive_cap - biome.reserve):
					bad_rows.append("%d: field over the cap" % minute)
			_check(bad_rows.is_empty(), "Every wave row names kinds that exist and fits the cap. Bad: %s" % [bad_rows])
			for quota: Dictionary in biome.quotas:
				_check(enemies.specs.has(quota["kind"]), "Quota kind '%s' exists" % quota["kind"])
			for event: Dictionary in biome.events:
				for pack: Dictionary in event["packs"]:
					_check(enemies.specs.has(pack["kind"]), "Event '%s' sends a kind that exists ('%s')" % [event.get("id", "?"), pack["kind"]])
			# One of each thing the biome declares, 30 m ahead of the car.
			ctx.suspend_spawns(true)
			var ids: Array[String] = []
			for variant: Dictionary in biome.variants:
				ids.append(variant["id"])
			for creature: BiomeCreature in biome.creatures:
				ids.append(creature.id)
			for i in ids.size():
				var at := ctx.point_ahead(30.0, (float(i) - float(ids.size() - 1) * 0.5) * 7.0)
				var e := ctx.spawn(ids[i], at.x, at.y)
				_check(e != null, "'%s' can be spawned" % ids[i])
				if e != null:
					_subjects.append(e)
			_wait = 180
		2:
			# Three seconds of being steered, drawn and run into, then the end.
			for i in range(_subjects.size() - 1, -1, -1):
				var e := _subjects[i]
				if e.life == EnemySystem.LIFE_ACTIVE:
					enemies.hurt(e, 1e9)
				elif e.life == EnemySystem.LIFE_BURROWED:
					print("     ('%s' is under the ground: its death is not checked)" % e.spec.id)
					_subjects.remove_at(i)
			_wait = 300
		3:
			for e in _subjects:
				var burrowed := e.life == EnemySystem.LIFE_BURROWED
				_check(burrowed or e.life == EnemySystem.LIFE_GONE, "'%s' dies when hurt enough%s" % [e.spec.id, " (skipped: it is under the sand)" if burrowed else ""])
			_subjects.clear()
			ctx.suspend_spawns(false)
			_keys = true
			_peak_alive = 0
			_wait = 60 * 120
		4:
			_check(_peak_alive > 0, "Two minutes from 0:00 field something (peak %d alive)" % _peak_alive)
			_check(_peak_alive <= biome.alive_cap, "and stay under the cap of %d (peak %d)" % [biome.alive_cap, _peak_alive])
			_set_clock(Biome.MIDNIGHT * 0.5)
			_peak_alive = 0
			_wait = 60 * 60
		5:
			_check(_peak_alive <= biome.alive_cap, "A minute from %d:00 stays under the cap of %d (peak %d alive)" % [int(round(Biome.MIDNIGHT / 120.0)), biome.alive_cap, _peak_alive])
			_set_clock(Biome.MIDNIGHT - 10.0)
			_wait = 60 * 14
		6:
			var first := _alive_bosses(1)
			_check(first.size() == 1, "The nemesis arrives at %d:00 (found %d of tier 1)" % [int(round(Biome.MIDNIGHT / 60.0)), first.size()])
			if first.is_empty():
				_step = 8
				return false
			_nemesis = first[0]
			var spec := _nemesis.spec as EnemySystem.EnemySpec
			_first_hp = _nemesis.max_hp
			print("     it is '%s' (%s), %.0f health" % [spec.title, spec.id, _nemesis.max_hp])
			_check(_nemesis.max_hp <= spec.hp * DevTuning.enemy_health_scale * 1.01, "Its health ignores the clock (%.0f, its kind's %.0f)" % [_nemesis.max_hp, spec.hp])
			_check(_main._biomes.ctx.hud._boss_bar.visible, "The boss bar is up")
			if _nemesis.life == EnemySystem.LIFE_BURROWED:
				print("     (it is under the sand: the kill is not checked)")
				_step = 7
				return false
			# Then what a charge into a rock costs it.
			_crash_left = 30
			_wait = 40
			_step = 69
		70:
			_check(_nemesis.life == EnemySystem.LIFE_ACTIVE and _nemesis.hp > _nemesis.max_hp * 0.5, "It lives through running into a rock at 200 km/h (%.0f health left)" % _nemesis.hp)
			_main._run.pending_bonus_points = 0
			enemies.hurt(_nemesis, 1e9)
			_wait = 300
			_step = 6
		7:
			_check(_nemesis.life == EnemySystem.LIFE_GONE, "The nemesis dies")
			_check(_main._run.pending_bonus_points > 0 or _main._run.knowledge_bonus > 0, "main.gd heard of it (nemesis_killed paid %d points)" % _main._run.pending_bonus_points)
		8:
			# The fight may have thrown the car back over the border it began
			# on, where the next copy would be the neighbour's.
			if Route.biome_id_at(_main._car.x, _main._car.z) != _biome_id:
				var back := Route.path_at(Route.biome_along(Route.BIOME_ORDER.find(_biome_id)) + 500.0)
				_main._car.x = back.x
				_main._car.z = back.y
				_main._world.update_around(back.x, back.y)
			_set_clock(Biome.MIDNIGHT + Biome.NEMESIS_EVERY - 10.0)
			_wait = 60 * 14
		9:
			var second := _alive_bosses(2)
			_check(second.size() == 1, "A tier 2 nemesis arrives at %d:00 (found %d)" % [int(round((Biome.MIDNIGHT + Biome.NEMESIS_EVERY) / 60.0)), second.size()])
			if not second.is_empty():
				_check(second[0].max_hp > _first_hp, "and is tougher (%s, %.0f health against %.0f)" % [(second[0].spec as EnemySystem.EnemySpec).id, second[0].max_hp, _first_hp])
				enemies.hurt(second[0], 1e9)
			_wait = 120
		10:
			if biome.final_boss.is_empty():
				_step = 12
				return false
			_main._biomes.send_final_boss()
			_wait = 60 * 9
		11:
			var bosses := _alive_bosses(0)
			_check(bosses.size() == 1, "The final boss arrives (found %d)" % bosses.size())
			if not bosses.is_empty() and bosses[0].life == EnemySystem.LIFE_ACTIVE:
				_step = 90 # the run is about to end: leave the phase alone
				enemies.hurt(bosses[0], 1e9)
				_wait = 300
		91:
			_check(_main._run == null or _main._run.ended, "Killing the final boss wins the run")
			_step = 12
		_:
			if biome.has_method("verify_report"):
				var report: PackedStringArray = biome.call("verify_report")
				_check(report.is_empty(), "The biome's own report is clean. Failures: %s" % [report])
			print("Biome verification: %d failure(s)" % _failures)
			quit(1 if _failures > 0 else 0)
			return true
	return false
