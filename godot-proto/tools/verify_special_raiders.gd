extends SceneTree

# godot --headless --path godot-proto --fixed-fps 60 -s res://tools/verify_special_raiders.gd
#
# Verifies every mechanic of the four new specialist enemy archetypes:
#   - Nitro Bomber: proximity/burn priming, friendly-fire blast, chain-priming,
#     safe-for-player early-kill detonation, and frost fuse hold.
#   - Scrap Hauler: evasive fleeing, pinata hit spills, repair jackpot drop,
#     and timed escape.
#   - War Drummer: ally speed + capped beat repair, boss exclusion, and smoke/net jamming.
#   - Bike Carrier & Drop Pod: pod deployment, early smash prevention, hatching,
#     and Capture Net hatch pause.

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


func _step(frames: int) -> void:
	for _i in frames:
		if _main._phase != GamePhase.PLAYING:
			_main._set_phase(GamePhase.PLAYING)
		await process_frame


func _run() -> void:
	await process_frame
	_reset_tuning()
	await _check_bomber()
	await _check_hoarder()
	await _check_drummer()
	await _check_carrier_and_pod()
	await _check_dev_tuning_overrides()
	_reset_tuning()
	print("Special raiders verification: ", _failures, " failure(s)")
	quit(0 if _failures == 0 else 1)


func _reset_tuning() -> void:
	for p in DevTuning.all_params():
		DevTuning.set_value(p.id, p.default_val, false)


func _check_bomber() -> void:
	_main._start_run()
	var enemies: EnemySystem = _main._enemies
	var car: CarBody = _main._car
	# 1. Early kill triggers enemy-only chain blast (does NOT hurt player right beside it).
	var bomber := enemies.spawn("bomber", car.x + 4.0, car.z, 1.0, 0.0)
	var neighbor := enemies.spawn("truck", car.x + 8.0, car.z, 1.0, 0.0)
	var chain_bomber := enemies.spawn("bomber", car.x + 9.0, car.z, 1.0, 0.0)
	var hp_before_neighbor := neighbor.hp
	_main._hp = 100.0
	_main._invulnerable = 0.0
	enemies.hurt(bomber, bomber.max_hp + 10.0)
	await _step(12)
	_check(bomber.life == EnemySystem.LIFE_GONE, "Killed Nitro Bomber is removed")
	_check(neighbor.hp < hp_before_neighbor - 30.0, "Early-killed Nitro Bomber blasts nearby allies (hp %.1f -> %.1f)" % [hp_before_neighbor, neighbor.hp])
	_check(is_equal_approx(_main._hp, 100.0), "Early-killed Nitro Bomber does not cheaply hurt player (hp %.1f)" % _main._hp)
	_check(chain_bomber.mon_state == SpecialRaiders.BOMBER_PRIMED or chain_bomber.life == EnemySystem.LIFE_GONE, "Nearby Nitro Bomber is chain-primed or detonated")

	# 2. Frost freeze holds a primed bomber's fuse.
	_main._start_run()
	var frozen_bomber := enemies.spawn("bomber", car.x + 6.0, car.z, 1.0, 0.0)
	frozen_bomber.mon_state = SpecialRaiders.BOMBER_PRIMED
	frozen_bomber.mon_timer = 1.0
	frozen_bomber.seize_timer = 1.5
	await _step(20)
	_check(frozen_bomber.life == EnemySystem.LIFE_ACTIVE and frozen_bomber.mon_timer >= 0.95, "Frost freeze holds a primed Nitro Bomber fuse (timer %.2f)" % frozen_bomber.mon_timer)

	# 3. Primed bomber fuse expiration damages player inside blast radius and nearby enemies.
	_main._start_run()
	_main._hp = 100.0
	_main._invulnerable = 0.0
	var live_bomber := enemies.spawn("bomber", car.x + 5.0, car.z, 1.0, 0.0)
	var nearby_truck := enemies.spawn("truck", car.x + 7.5, car.z, 1.0, 0.0)
	var truck_hp0 := nearby_truck.hp
	live_bomber.mon_state = SpecialRaiders.BOMBER_PRIMED
	live_bomber.mon_timer = 0.15
	await _step(20)
	_check(live_bomber.life == EnemySystem.LIFE_GONE, "Self-detonated Nitro Bomber leaves active list")
	_check(_main._hp < 100.0, "Self-detonated Nitro Bomber hurts player inside blast ring (hp %.1f)" % _main._hp)
	_check(nearby_truck.hp < truck_hp0 - 30.0, "Self-detonated Nitro Bomber damages nearby raiders (hp %.1f -> %.1f)" % [truck_hp0, nearby_truck.hp])


func _check_hoarder() -> void:
	_main._start_run()
	var enemies: EnemySystem = _main._enemies
	var car: CarBody = _main._car
	# 1. Spooks and flees away from stationary car.
	var hoarder := enemies.spawn("hoarder", car.x + 25.0, car.z, 1.0, 0.0)
	var d0 := Vector2(hoarder.x - car.x, hoarder.z - car.z).length()
	await _step(90)
	var d1 := Vector2(hoarder.x - car.x, hoarder.z - car.z).length()
	_check(hoarder.mon_state == SpecialRaiders.HOARDER_FLEE and d1 > d0 + 10.0, "Scrap Hauler spooks and flees away (%.1fm -> %.1fm)" % [d0, d1])

	# 2. Taking >20% damage spills bonus scrap; killing drops guaranteed repair pickup.
	_main._start_run()
	_main._stats.magnet_radius = 0.0
	var totals := {"scrap": 0.0, "repair": 0.0}
	var tally := func(kind: String, value: float) -> void: totals[kind] += value
	var h2 := enemies.spawn("hoarder", car.x + 20.0, car.z, 1.0, 0.0)
	enemies.hurt(h2, h2.max_hp * 0.45)
	await _step(3)
	for _i in 300:
		_main._combat.update_pickups(1.0 / 60.0, car, 100000.0, tally)
	_check(totals["scrap"] > 0.0, "Damaging Scrap Hauler spills pinata scrap (%.1f)" % totals["scrap"])
	var scrap_mid: float = totals["scrap"]
	enemies.hurt(h2, h2.max_hp + 10.0)
	await _step(3)
	for _i in 300:
		_main._combat.update_pickups(1.0 / 60.0, car, 100000.0, tally)
	_check(totals["scrap"] > scrap_mid + 20.0 and totals["repair"] > 0.0, "Killing Scrap Hauler drops jackpot scrap (%.1f) and repair (%.1f)" % [totals["scrap"], totals["repair"]])

	# 3. Escape timer sends it off cleanly.
	_main._start_run()
	var h3 := enemies.spawn("hoarder", car.x + 140.0, car.z, 1.0, 0.0)
	h3.mon_state = SpecialRaiders.HOARDER_ESCAPE
	h3.mon_timer = 0.2
	await _step(20)
	_check(h3.life == EnemySystem.LIFE_GONE, "Expired Scrap Hauler escapes cleanly")


func _check_drummer() -> void:
	_main._start_run()
	var enemies: EnemySystem = _main._enemies
	var car: CarBody = _main._car
	var drummer := enemies.spawn("drummer", car.x + 50.0, car.z, 1.0, 0.0)
	var ally := enemies.spawn("truck", car.x + 56.0, car.z, 1.0, 0.0)
	var boss := enemies.spawn("rig", car.x + 56.0, car.z + 4.0, 1.0, 0.0)
	ally.hp = ally.max_hp * 0.5
	boss.hp = boss.max_hp * 0.5
	var ally_hp0 := ally.hp
	var boss_hp0 := boss.hp
	drummer.mon_timer = 0.05
	await _step(12)
	_check(ally.rally_timer > 0.0, "War Drummer applies rally buff to nearby ally")
	_check(ally.hp > ally_hp0, "War Drummer repairs damaged non-boss ally on beat (%.1f -> %.1f)" % [ally_hp0, ally.hp])
	_check(is_equal_approx(boss.hp, boss_hp0), "War Drummer never heals bosses (rig hp %.1f)" % boss.hp)

	# Smoke/net jamming collapses aura and halts repairs.
	drummer.net_timer = 1.5
	drummer.mon_timer = 0.05
	var ally_hp1 := ally.hp
	await _step(30)
	_check(drummer.mon_state == SpecialRaiders.DRUMMER_JAMMED and drummer.mon_anim < 0.2, "Net/smoke jams War Drummer (state %d, anim %.2f)" % [drummer.mon_state, drummer.mon_anim])
	_check(is_equal_approx(ally.hp, ally_hp1), "Jammed War Drummer stops repairing allies")


func _check_carrier_and_pod() -> void:
	_main._start_run()
	var enemies: EnemySystem = _main._enemies
	var car: CarBody = _main._car
	# 1. Carrier deploys pods.
	var carrier := enemies.spawn("carrier", car.x + 30.0, car.z, 1.0, 0.0)
	carrier.mon_cooldown = 0.05
	await _step(60)
	_check(enemies.count_kind("pod") >= 1, "Bike Carrier deploys Drop Pods (%d active)" % enemies.count_kind("pod"))

	# 2. Capture Net pauses pod hatch timer.
	_main._start_run()
	var netted_pod := enemies.spawn("pod", car.x + 25.0, car.z, 1.0, 0.0)
	netted_pod.mon_timer = 0.5
	netted_pod.net_timer = 1.0
	await _step(25)
	_check(netted_pod.life == EnemySystem.LIFE_ACTIVE and netted_pod.mon_timer >= 0.45, "Capture Net pauses Drop Pod hatch timer (%.2f)" % netted_pod.mon_timer)

	# 3. Early smash prevents hatching.
	_main._start_run()
	var smashed_pod := enemies.spawn("pod", car.x + 25.0, car.z, 1.0, 0.0)
	var bikes_before := enemies.count_kind("bike")
	enemies.hurt(smashed_pod, smashed_pod.max_hp + 5.0)
	await _step(5)
	_check(smashed_pod.life == EnemySystem.LIFE_GONE and enemies.count_kind("bike") == bikes_before, "Destroying Drop Pod early prevents hatching")

	# 4. Letting timer expire hatches raiders.
	_main._start_run()
	var live_pod := enemies.spawn("pod", car.x + 25.0, car.z, 1.0, 0.0)
	var count_before := enemies.count_kind("bike") + enemies.count_kind("buggy")
	live_pod.mon_timer = 0.1
	await _step(15)
	var count_after := enemies.count_kind("bike") + enemies.count_kind("buggy")
	_check(live_pod.life == EnemySystem.LIFE_GONE and count_after > count_before, "Expired Drop Pod hatches raiders (%d -> %d)" % [count_before, count_after])


func _check_dev_tuning_overrides() -> void:
	var enemies: EnemySystem = _main._enemies
	var car: CarBody = _main._car

	# 1. Bomber prime range, chain fuse & player kick overrides.
	_reset_tuning()
	DevTuning.set_value("bomber_prime_range", 24.0, false)
	DevTuning.set_value("bomber_chain_fuse", 0.90, false)
	DevTuning.set_value("bomber_player_kick", 0.0, false)
	_main._start_run()
	var far_bomber := enemies.spawn("bomber", car.x + 20.0, car.z, 1.0, 0.0)
	await _step(4)
	_check(far_bomber.mon_state == SpecialRaiders.BOMBER_PRIMED, "Tuned bomber_prime_range (24m) primes bomber at 20m")
	var chain_target := enemies.spawn("bomber", car.x + 55.0, car.z, 1.0, 0.0)
	_main._specials.chain_prime_near(car.x + 52.0, car.z, 8.0)
	_check(chain_target.mon_state == SpecialRaiders.BOMBER_PRIMED and is_equal_approx(chain_target.mon_timer, 0.90), "Tuned bomber_chain_fuse (0.90s) sets chain fuse (%.2f)" % chain_target.mon_timer)
	car.vx = 0.0
	car.vz = 0.0
	car.heading = 0.0
	var close_bomber := enemies.spawn("bomber", car.x + 4.0, car.z, 1.0, 0.0)
	close_bomber.mon_state = SpecialRaiders.BOMBER_PRIMED
	close_bomber.mon_timer = 0.04
	await _step(6)
	var vx_zero := car.vx
	_check(absf(vx_zero) < 0.5, "Tuned bomber_player_kick (0) eliminates lateral blast knockback (vx %.2f)" % vx_zero)

	DevTuning.set_value("bomber_player_kick", 24.0, false)
	_main._start_run()
	car.vx = 0.0
	car.vz = 0.0
	car.heading = 0.0
	var kick_bomber := enemies.spawn("bomber", car.x + 4.0, car.z, 1.0, 0.0)
	kick_bomber.mon_state = SpecialRaiders.BOMBER_PRIMED
	kick_bomber.mon_timer = 0.04
	await _step(6)
	_check(car.vx < -10.0, "Tuned bomber_player_kick (24) shoves car strongly away (vx %.2f)" % car.vx)

	# 2. Scrap Hauler jackpot repairs & spill scrap overrides.
	_reset_tuning()
	DevTuning.set_value("hoarder_spill_scrap", 12.0, false)
	DevTuning.set_value("hoarder_jackpot_repairs", 3.0, false)
	_main._start_run()
	_main._stats.magnet_radius = 0.0
	var totals := {"scrap": 0.0, "repair": 0.0, "repair_drops": 0}
	var tally := func(kind: String, value: float) -> void:
		totals[kind] += value
		if kind == "repair":
			totals["repair_drops"] += 1
	var h := enemies.spawn("hoarder", car.x + 20.0, car.z, 1.0, 0.0)
	enemies.hurt(h, h.max_hp * 0.25)
	await _step(3)
	for _i in 300:
		_main._combat.update_pickups(1.0 / 60.0, car, 100000.0, tally)
	_check(totals["scrap"] >= 11.5, "Tuned hoarder_spill_scrap (12) increases pinata scrap (%.1f)" % totals["scrap"])
	enemies.hurt(h, h.max_hp + 10.0)
	await _step(3)
	for _i in 300:
		_main._combat.update_pickups(1.0 / 60.0, car, 100000.0, tally)
	_check(totals["repair_drops"] >= 3, "Tuned hoarder_jackpot_repairs (3) drops 3 repairs (%d)" % totals["repair_drops"])

	# 3. War Drummer stagger clear override.
	_reset_tuning()
	DevTuning.set_value("drummer_stagger_clear", 1.0, false)
	DevTuning.set_value("drummer_beat_seconds", 0.4, false)
	_main._start_run()
	var dr := enemies.spawn("drummer", car.x + 50.0, car.z, 1.0, 0.0)
	var tr := enemies.spawn("truck", car.x + 55.0, car.z, 1.0, 0.0)
	tr.reel = 1.0
	dr.mon_timer = 0.03
	await _step(5)
	_check(tr.reel < 0.05, "Tuned drummer_stagger_clear (1.0) wipes ally stagger on beat (reel %.2f)" % tr.reel)

	# 4. Bike Carrier pod count & Drop Pod bike/buggy overrides.
	_reset_tuning()
	DevTuning.set_value("carrier_pod_count", 4.0, false)
	DevTuning.set_value("carrier_deploy_seconds", 0.4, false)
	_main._start_run()
	var c := enemies.spawn("carrier", car.x + 32.0, car.z, 1.0, 0.0)
	c.mon_cooldown = 0.02
	await _step(35)
	_check(enemies.count_kind("pod") == 4, "Tuned carrier_pod_count (4) drops 4 pods (%d)" % enemies.count_kind("pod"))

	_reset_tuning()
	DevTuning.set_value("pod_hatch_bikes", 4.0, false)
	DevTuning.set_value("pod_buggy_chance", 0.0, false)
	_main._start_run()
	var p1 := enemies.spawn("pod", car.x + 25.0, car.z, 1.0, 0.0)
	var bikes0 := enemies.count_kind("bike")
	p1.mon_timer = 0.05
	await _step(10)
	_check(enemies.count_kind("bike") - bikes0 == 4, "Tuned pod_hatch_bikes (4) hatches 4 bikes (%d)" % (enemies.count_kind("bike") - bikes0))

	_reset_tuning()
	DevTuning.set_value("pod_buggy_time", 0.0, false)
	DevTuning.set_value("pod_buggy_chance", 1.0, false)
	_main._start_run()
	var p2 := enemies.spawn("pod", car.x + 25.0, car.z, 1.0, 0.0)
	var buggies0 := enemies.count_kind("buggy")
	p2.mon_timer = 0.05
	await _step(10)
	_check(enemies.count_kind("buggy") - buggies0 == 1, "Tuned pod_buggy_time (0) & pod_buggy_chance (1.0) hatches a buggy (%d)" % (enemies.count_kind("buggy") - buggies0))

	# 5. Run Debug quick-spawn hook works for all 4 specialist enemies.
	_reset_tuning()
	_main._start_run()
	for kind in ["bomber", "hoarder", "drummer", "carrier"]:
		var before := enemies.count_kind(kind)
		_main._hud.debug_special_requested.emit(kind)
		_check(enemies.count_kind(kind) == before + 1, "Run Debug summon spawns %s" % kind)
