# Building a biome's raiders

How to give a biome its waves, enemies, hazards and nemesis from its own file, `godot-proto/scripts/biomes/<id>.gd`. The Desert (`scripts/biomes/desert.gd`) is the worked example for the sheet. The code that reads all this is `EnemySystem.Spawner` (in `scripts/enemies.gd`), `EnemyVariants`, `BiomeDirector` and `BiomeContext`; each documents its own keys and methods, and this guide points at them.

Everything here goes in the "Raiders, hazards and the nemesis" half of `scripts/biomes/biome.gd`. Scenery, obstacles and roads are the other half and belong to the world-and-route area.

## The short version

1. Override `raiders()` in your biome and fill in `waves`, `quotas`, `events`, `baseline`, `variants`, `creatures`, `hazards` and `nemesis`. Whatever you leave empty is the Desert's.
2. Run `godot --headless --path godot-proto --import` once after adding a `class_name`, then check your work:

```
godot --path . --headless --fixed-fps 60 -s res://tools/verify_biome.gd -- biome=<id>
godot --path . --headless --fixed-fps 60 -s res://tools/census.gd -- 34 1234 biome=<id>
godot --path . --headless --fixed-fps 60 -s res://tools/bench.gd -- 3000 1234 420 enemies=100 blasts=50 biome=<id>
```

`verify_biome.gd` plays the biome and fails on a mistake in a declaration, a kind that cannot be spawned or killed, a head-count over the cap, and a nemesis that does not come at 30:00 and 34:00. A script error in your code does not stop it, so read the output for `SCRIPT ERROR` too. The census shows the round minute by minute. The benchmark is the phone budget: compare it with and without your biome.

Declaration mistakes (an unknown key, a kind that does not exist, a sheet with fewer than 31 rows) are printed as errors when the game starts.

## What a biome file can do

| You want | Use |
| --- | --- |
| Different waves, specials and events | `waves`, `quotas`, `events` |
| Everything tougher than the last biome | `baseline` |
| A stock enemy with a new name, look and numbers | a variant |
| A stock enemy with one changed habit | a variant with `think` |
| An enemy that moves in its own way | a `BiomeCreature` |
| Something that is not an enemy: weather, rockfalls, lava | a `BiomeHazard`, or `update()` |
| A boss at midnight | `nemesis`, or `spawn_nemesis()` |
| Fewer drop pods, or a hauler that runs up the path | `pod_cap`, `hauler_flee_cone` |
| A kind that pays its whole scrap on a low `scrap` baseline | `full_scrap_kinds` |
| Kill pay that changes over the round | `scrap_pace(time_s)`, which can read rows of `[second, share]` with `paced(rows, time_s)` |
| Raiders that fire barely hurts, steam that hurts more | `fire_scale`, `steam_scale` |
| Ground that is dangerous in a shape of its own, painted to match | `World.ground_field` (below, *Borrowing*: the lava) |
| The world relit for a while: a false dawn, an eruption | `ctx.main._look.relight(mood, weight)` |
| The clock shown underground | `show_clock()` |
| A War Train that cannot shoot through buildings | `walls_block_sight` with `sight_blocked(ax, az, bx, bz)`, and `shell_spot(x, z)` for where its shells may land |
| A raider the car has lost brought back into the fight | `ctx.spawner.reseat(enemy, Vector3(x, z, heading))` |

## The wave sheet

One row a minute: `[field, [[kind, weight], ...]]`. `field` is how many enemies the waves keep alive at the start of that minute, sliding to the next row's by its end. Write rows for minutes 0 to 30 at least; past the last row the final `waves_loop` rows repeat, which is what the minutes after midnight play.

```gdscript
func raiders() -> void:
	waves = [
		[5.0, [["bike", 1.0]]],
		[9.0, [["bike", 3.0], ["plains_drover", 1.0]]],
		# ... one row for every minute to 30
	]
	waves_loop = 4
```

Quotas are specials kept up to a head-count apart from the field, and events are things on a clock of their own (war parties, bosses, swarms, and one-off scripted spawns with `"once": true`). The keys of both are documented above `Spawner` in `scripts/enemies.gd`; `desert.gd` uses nearly all of them.

```gdscript
	quotas = [
		{"kind": "plains_roper", "from": 240.0, "count": [1, 3], "full_at": 900.0, "respawn": 25.0, "warn": "roper"},
	]
	events = [
		{"id": "drive", "first": 180.0, "every": 150.0, "warn": 6.0, "packs": [
			{"icon": "stampede", "kind": "plains_buffalo", "size": [8, 20], "grow": 120.0, "approach": "across", "column": true},
		]},
		{"id": "first_bull", "first": 600.0, "once": true, "warn": 5.0, "packs": [{"icon": "herdbull", "kind": "plains_bull", "big": true}]},
	]
```

The clock runs on across a border: a car that drives into your biome at 12:40 enters your sheet at 12:40, and nothing that fell due earlier is replayed.

### The baseline

`baseline = {"hp": 1.3, "damage": 1.5, "speed": 1.08, "count": 1.1, "scrap": 1.2}` multiplies every enemy's health, damage and top speed, the head-counts, and what a kill pays, on top of the clock's own growth. Leave a key out for the default, which rises with the biome's place in `Route.BIOME_ORDER` (`Biome.default_baseline()`). The Desert is 1.0 in everything but `scrap`, which it sets to 0.32 and scales over the round with `scrap_pace(time_s)` (0.12 at the gate, 0.21 at 10:00, 0.32 from 15:00): the census bot kills a small field as fast as it is refilled, so what a kill pays is what brings it to the Desert's levelling targets, and no flat rate fitted both minute 5 and minute 20. Check a pace on several seeds: the bot's random upgrades (the Sifter above all) move one seed's level at 20:00 by four either way. Override `scrap_pace()` (the base answers 1) for a biome whose kills should be worth more or less as its round goes on. `full_scrap_kinds` names kinds whose kill pays in full whatever `scrap` says (the Desert's `["hoarder"]`: a Scrap Hauler's jackpot is a reward of its own, and `tools/verify_special_raiders.gd` checks it). `scrap` is the levelling pace: the car starts every round at level 1, so a biome whose enemies take longer to kill should pay more for them.

### Specials

`pod_cap` (12) is the most drop pods the Bike Carriers keep alive at once; Dev Mode's own maximum still applies under it. `hauler_flee_cone` (PI, any way) is how far off the path's travel heading a Scrap Hauler may run: the Desert's 35 degrees keeps it on the road ahead, where a car that is going that way anyway can chase it.

### The cap

`alive_cap` (100) counts everything alive: the field, packs, specials, burrowed worms, pods, your creatures and nemeses. The waves stop 12 short of `alive_cap - reserve` and give way first: a pack, special or nemesis that finds no room has the furthest field raiders (stock vehicles out of sight) sent off to make it. A nemesis or final boss comes even if none can be; one you spawn yourself in `spawn_nemesis()` needs `"always": true` in its `ctx.spawn()` options for that. `reserve` is head-count held back for what you spawn yourself with `ctx.spawn()`, which may fill the cap. Set `field_scale` at any time to thin or thicken the field (while a herd or a nemesis is about).

### Where raiders come from

Raiders are put ahead of and beside the way the car is going: the corridor's heading (`Route.travel_heading_at`) blended with the car's own motion, so a car that leaves the path is still met head on, and one that stops and circles is come at from every side. You can change this four ways.

- `spawn_distance = Vector2(115, 140)`: how far out, in metres. Shorten it in a forest or a tunnel.
- `spawn_roles = {"plains_roper": "side", "bomber": "path"}`: where a kind is put, whatever its wave is doing. `"ahead"`, `"path"` (ahead and on the dirt path), `"side"`, `"behind"`. A pack takes `"approach"` the same way.
- `places_spawns = true` and `place_spawn(x, z, role, kind, ctx)`: asked about every point. Return a `Vector2` to use (the same, or a better one: on a street, out of the lava), a `Vector3(x, z, heading)` to turn it too, or `null` to refuse it. The spawner tries three more bearings and then gives up until its next turn, so refuse sparingly.
- `recycle_behind` (140 m) and `catch_up` (1.35): a pursuer left that far behind along the way the car is going is brought round again, and a vehicle more than 40 m astern drives that much faster until it is back in the fight. A vehicle that sits still out of sight for four seconds is put back on the ring. Enemies you spawn with `"keep": true`, and kinds with `recycles` off, are left where they are.

The camera always looks north, so east, the way the path runs, is to the right of the screen.

## A variant

A stock kind under a new id: it behaves as its base kind does, with its own name, numbers and look. `EnemyVariants` (`scripts/enemy_variants.gd`) documents every key.

```gdscript
	variants = [
		{
			"id": "plains_drover", "of": "bike", "name": "Drover",
			"hp": 1.4, "speed": 1.1, "scrap": 1.5,            # multipliers on the bike's
			"set": {"front_armor": 20.0, "molotov": false},  # EnemySpec fields, as they are
			"tint": Color(0.9, 0.8, 0.6),
			"colors": {Palette.RAIDER_RED: Color("#3a6b2a")},
			"scale": 1.15,
			"parts": func(kit: ModelKit) -> void: kit.box(Vector3(0.2, 1.4, 0.2), Vector3(0.0, 1.8, -0.5), Palette.INK),
			"glows": [[Vector3(0.0, 1.0, 1.1), Color(1.0, 0.6, 0.2), 0.8]],
		},
		{"id": "plains_spitter", "of": "camel", "name": "Spitting Ox", "traits": {"spit_cooldown": 2.0, "keep_far": 30.0}},
	]
```

Its id then goes in wave rows, quotas and packs like any kind. Ids are global, so start them with the biome's id.

One changed habit is a `think`: `func(e, dt, ctx)`, called every frame for each one alive. It can read and write the enemy (`e.vx`, `e.vz`, `e.hp`, and `e.blind`, `e.reel`, `e.spin`, `e.knock_x` which the native update reads next frame), keep state in `e.data`, and call anything on `ctx`. To wreck a raider as a crash, `ctx.hurt_enemy(e, e.hp)`.

### What a variant can and cannot change without native work

It can change:

- its name, the fourteen multiplied numbers, and any `EnemySpec` field through `"set"`: size and mass, armour and weak-side bonuses, `molotov`, `fragile`, `recycles`, how long its wreck slides
- the `traits` its base kind's script reads (`EnemyVariants.TRAITS` lists them: a camel's spit, a worm's timing, a bomber's fuse and blast)
- its whole model: the look key `"model"`, a `func(kit: ModelKit) -> void` that builds the body in place of the stock one (wheels, riders and all; the Suburban zone's station wagon and removal van)
- what a carrier drops: the trait `"pod"`, the id of the kind it drops
- its look: a tint, exact colours swapped, the scale of model and body together, boxes, cylinders and blobs added, and glows after dusk (looks are made when the biome is taken up, by `EnemyVariants.warm_looks()`, about 20 ms each: not the first time one is spawned in a fight)
- one habit, in `think`

It cannot change:

- **How it drives.** The native AI steers by the base kind (bike, buggy, truck, interceptor, rig) and its constants are not per kind. A Drover drives exactly as a bike does. A new way of moving is a creature.
- **More than eight vehicle looks at once.** Bikes, molotov bikes, buggies, trucks, interceptors and rigs are drawn from eight native mesh slots (`EnemySystem.VEHICLE_SLOTS`), six of them the stock looks. A vehicle variant with a look of its own takes a spare slot the first time it is spawned, or the slot of a look nothing alive is using; when none is free it is drawn as its base kind and a warning is printed once. Two vehicle variants with looks are always safe. Variants of camels, worms, scarabs and the special raiders are drawn by script and have no such limit.
- **One enemy's colour.** A look belongs to a kind. There is no tint at spawn: declare a second variant.
- **A bike's rider.** Rider, legs, arms, pipe and bottle are the stock meshes at the stock size and place, whatever the bike under them looks like.
- **Its wreckage.** Gibs are the base kind's recipe in the base kind's colours.
- **How much smoke hurts it.** Smoke damage is native and the same for every kind: resistance to smoke is more health. Nothing tells a script what kind of damage (ram, bullet, blast, fire) an enemy took.
- **What it steers round.** Natively steered raiders avoid scenery and each other, not your hazards or herds.
- **A look inherited from another variant.** A variant of a variant keeps its parent's numbers but its mesh is made from the stock model with its own look keys only.

## A creature

An enemy only your biome has, steered and drawn by your script. It is an ordinary enemy to the rest of the game: smoke, weapons, nets and the bumper work on it, it drops scrap, and sheets name its id. Subclass `BiomeCreature` (`scripts/biome_creature.gd`) inside your biome's file:

```gdscript
class Buffalo:
	extends BiomeCreature

	var _bodies: SimMath.InstanceBatch

	func _init() -> void:
		id = "plains_buffalo"
		title = "Buffalo"
		like = "camel"   # the stock kind its numbers start as a copy of
		stats = {"hp": 260.0, "speed": 14.0, "radius": 1.8, "mass": 3.0, "damage": 14.0, "scrap": 6.0}
		gibs = "camel"
		glows = [[Vector3(-0.3, 1.5, 1.4), Color(1.0, 0.8, 0.3), 0.3], [Vector3(0.3, 1.5, 1.4), Color(1.0, 0.8, 0.3), 0.3]]

	func build(_ctx: BiomeContext) -> void:
		var kit := ModelKit.new()
		kit.box(Vector3(1.6, 1.5, 3.0), Vector3(0.0, 1.3, 0.0), Color("#4a3628"))
		_bodies = add_batch(kit.build(), 48)

	func on_spawn(e: EnemySystem.Enemy, _ctx: BiomeContext) -> void:
		e.data = {"panic": 0.0}

	func steer(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
		ctx.drive_toward(e, e.mon_x, e.mon_z, 1.0)   # drives as a raider drives: turn rate, scenery, smoke

	func draw_one(e: EnemySystem.Enemy, _time_s: float, ctx: BiomeContext) -> void:
		_bodies.push(e.x, ctx.ground(e.x, e.z), e.z, e.heading)

	func on_killed(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
		ctx.dust(e.x, e.z, 2.0, 8)
```

and in `raiders()`: `creatures = [Buffalo.new()]`. The native update still moves it by its velocity, holds it off scenery and other enemies, and hurts the car when it rams. `steer()` runs in GDScript for every one alive, every frame: keep a creature to a few dozen at once and watch the benchmark.

A creature is also a hazard, so `update()` and `draw()` are there for what is not one enemy: projectiles in flight, a warning on the ground. Headless censuses and test drives skip `draw()` and `draw_one()`, so nothing there may change the game. If one of them calls `randf()` or puts out smoke or sparks, which draw on the same random numbers as the game, also override `draw_rolls_dice()` to return true and it is always run. `tools/run.py checks` looks for both mistakes: it reads the scripts for drawing that rolls dice without saying so, and plays nine seconds around midnight in every biome drawn and undrawn, whose digests must match. Those seconds do not show everything, so for something that comes at another time compare it yourself: `tools/run.py bench 900 1234 <seconds> biome=<id> + bench 900 1234 <seconds> biome=<id> draw=off`. `ctx.dismiss(e)` takes one out without a kill; `ctx.shield(e, true)` makes one take no damage while it lasts.

### A creature another biome can borrow

`scripts/biomes/rainforest/rootwalker.gd` is written to be reused: `Rootwalker.walker(floor)` and `Rootwalker.grandfather(floor)` return configured creatures, and every number is a field you can change before adding one to your `creatures`. Give it an id of your own, pass `null` for the floor if you do not want felled logs, and spawn it with `ctx.spawn(id, x, z, facing)`; set `arrives_awake = true` for one that should not pose as a tree. The file's header shows the few lines Hell needs for its echo.

## A hazard

Something in the world that is not an enemy. Subclass `BiomeHazard` (`scripts/biome_hazard.gd`), add it to `hazards`, and use the context:

```gdscript
class Geyser:
	extends BiomeHazard

	var _at := Vector2.ZERO
	var _left := 0.0

	func update(dt: float, ctx: BiomeContext) -> void:
		if _left <= 0.0:
			if randf() < dt / 9.0:
				var at := ctx.point_ahead(60.0, randf_range(-12.0, 12.0))
				_at = at
				_left = 1.6
				ctx.warn_of_place("hazard", 1.6, at.x, at.y)
			return
		_left -= dt
		if _left <= 0.0:
			ctx.blast(_at.x, _at.y, 5.0, 60.0)           # hurts enemies
			ctx.ground_fire(_at.x, _at.y, 4.0, 5.0, 6.0, "geyser")
			if ctx.distance_to_car(_at.x, _at.y) < 5.0:
				ctx.hurt_car(10.0, "geyser", _at.x, _at.y)

	func draw(_time_s: float, ctx: BiomeContext) -> void:
		if _left > 0.0:
			ctx.mark(_at.x, _at.y, 5.0, _left / 1.6, Color(1.0, 0.5, 0.1))
```

Small things need no class: `Biome.enter(ctx)`, `update(dt, ctx)` and `exit(ctx)` are called for the biome the car is in.

## The context

`BiomeContext` (`scripts/biome_context.gd`) is what every hook is handed. Its fields reach the car, enemies, spawner, world, combat, effects, audio, smoke, gibs and HUD, the clock (`time`, `midnight` from 0 to 1), the frame's `dt`, and `main` for what is not wrapped. Its methods:

- **Hurting the car**: `hurt_car(damage, tag, x, z, fixed, heavy)` is a hit, with the half second of safety after it. `burn_car(damage, tag)` is continuous damage (pass a rate times `ctx.dt`): it neither waits for that safety nor starts it. Both grow with the clock unless `fixed`. The tag is what did it; `BiomeDirector.damage_by_tag` keeps the round's totals and the census prints them.
- **Moving the car**: `shove_car(dx, dz, speed, spin)` once, `slow_car(drag, floor_speed)` each frame, and `ctx.car_mods` for anything held over time (below).
- **Enemies**: `spawn(kind, x, z, facing, options)`, `spawn_offscreen(kind, options)`, `warn_of_pack(icon, seconds, kind, size)`, `drive_toward`, `dismiss`, `shield`, `hurt_enemy`, `hurt_enemies`, `alive()`, `suspend_spawns(on)` for a sealed fight. Spawn options: `"hp_scale"` (1.0 is the kind's own health whatever the time), `"no_scrap"`, `"keep"`, `"role"`.
- **Warnings on the ground**, drawn every frame from `draw()`: `mark` (a ring with a second closing in), `mark_lane` (a strip from a point along a heading, up to about 6 by 120 m, filling as the time runs out), `mark_patch` (a flat disc of colour). `ground_fire(x, z, radius, seconds, damage_per_second, tag)` is a burning patch that looks after itself.
- **HUD**: `warn_of_place(icon, seconds, x, z)` for a marker with a distance, `banner(text)` for one line across the top, `boss_bar(title, share, second, notches)` for a health bar with an optional second gauge and marks at the shares in `notches` (where its phases end). Icons are `ThreatArt` emblems; add your own with `ThreatArt.register("toad", func(ci, centre, radius, colour): ...)` from `raiders()`.
- **World and effects**: `ground`, `in_view`, `point_ahead`, `distance_to_car`, `blast`, `ring`, `shake`, `dust`, `drop_scrap`, `loudness`.
- **The camera**: `camera_back` multiplies how far back it stands (1.15 for a boss too big for the screen) and `camera_lean` is metres (x, z) added to the point it looks at, to bring something on screen without losing the car. Both hold until you set them again and are put back when the car leaves the biome.
- **Once**: `once(key)` is true the first time it is asked in a round. A thing scripted for a place is `if ctx.distance_to_car(x, z) < 300.0 and ctx.once("grove_3"): ...` in `update()`; one scripted for a time is an event with `"once": true`.

`ctx.main.pay_drift_gate(width)` pays the car as a drift gate of that width would, if it is sliding on hot tyres now, and answers with the experience paid (0 if it is not).

### Car modifiers

`ctx.car_mods` (`scripts/car_mods.gd`) is the one place to ask something of the car for a frame, so that two hazards at once add up. Call from `update()` every frame the thing lasts; it applies to the car's next physics step and is then forgotten.

`scale_grip(f)`, `scale_top_speed(f)`, `scale_engine(f)`, `add_drag(share_per_second)`, `push(ax, az)` (a force, as m/s²), `kick_yaw(rate)`, `hold(strength)`, `heat_tyres(per_second)`, `scale_heat_ceiling(f)`, `cool_tyres(share_per_second)`, `block_smoke()`.

`scale_rear_grip(f)` loosens the rear tyres only, which sends the car into a slide where `scale_grip` would make it plough on.

`ctx.nitro` is how hard the car is burning nitrous, 0 to 1.

### Notices

Override these on your `Biome` to hear what happened while the car is in it: `on_blast(x, z, radius, damage, ctx)`, `on_enemy_wrecked(e, ctx)` (destroyed and starting to slide), `on_enemy_killed(e, ctx)` (the wreck has come to rest; that is where its scrap is), `on_player_hit(e, damage, closing_speed, ctx)`, `on_smoke(x, z, compound, puffs, ctx)` (tyre smoke laid this frame), `on_jolt(x, z, damage, ctx)` (Shock smoke has jolted a raider here), `on_shell(x, z, radius, ctx)` (one of the War Train's shells has landed). `on_petrol(x, z, ctx)` is asked wherever a petrol bomb lands, thrown by a raider or from the train: return true and no fire is lit. Set `covers_smoke = true` and override `smoke_cover(x, z, out)` to make smoke last longer, spread differently or rise less where the car is: `out.life`, `out.growth` and `out.launch` are multipliers.

## The nemesis

At 30:00 the nemesis of the biome the car is in arrives, with a warning, and a tougher copy every four minutes after whether or not the earlier ones are dead. Its health and ram damage do not grow with the clock or the baseline: the numbers you declare are what it has. Killing one drops a scrap jackpot and calls `nemesis_killed(biome_id, tier)` on `main.gd`. A biome with no `nemesis` gets a placeholder: a very large purple War Rig.

Declared, it is a variant or a creature:

```gdscript
	nemesis = {"of": "rig", "name": "The Stockman", "scale": 1.8, "hp": 140.0, "damage": 7.0,
		"tier_hp": 0.6, "tier_damage": 0.25, "tier_speed": 0.03, "jackpot": 400.0}
	# or, for a creature of yours:
	nemesis = {"kind": "plains_herdbull"}
```

`tier_hp`, `tier_damage` and `tier_speed` are what each copy past the first adds. Override `nemesis_point(tier, ctx)` to say where it arrives.

A nemesis that is not one enemy (a helicopter, a boss of several parts, a serpent in lava) is yours to spawn. Override `spawn_nemesis(tier, ctx)`, do your own warning, and return the `Enemy` that must die for it to count: a creature whose enemy is the one part that can be hurt. Draw the rest from that creature's `draw()`, move it from `steer()`, shield it with `ctx.shield()` while it is closed, and show a second gauge with `ctx.boss_bar()`. Weapons, smoke, nets and blasts reach it because it is an enemy; the framework marks it, pays the jackpot and tells `main.gd` when it dies. Give the kind `"recycles": false` in its `stats` if it must stay where you put it.

Running into hard scenery costs an ordinary raider a share of its full health, all of it above 100 km/h. Nemeses and final bosses are spared this by the framework, as long as they wear no shield; one that does must see to it itself (`DesertDawn._armour`). `verify_biome` throws yours at a rock to make sure.

A nemesis whose armour opens and closes cannot ask the native code for it: every source of damage, smoke included, is applied natively at the kind's one rate. Read the enemy's health in `steer()` and give back the share the armour would have stopped (`DesertDawn._armour` in `scripts/biomes/desert/desert_dawn.gd`), leaving a blow that takes it to zero alone.

A net, or an engine seized by coolant, stops the native code steering an enemy at all, `steer()` included, and a net launcher renews it for as long as the car is near. A nemesis that moves itself should clear `e.net_timer` and `e.seize_timer` in `update()` (`Groundskeeper`). Glowing parts drawn over a raider's body need a material that writes stencil 1, or the through-smoke silhouette is painted over them (`Groundskeeper.build`).

To relight the world while yours is about, call `ctx.main._look.relight(mood, weight)` every frame from the creature's `update()`: `mood` holds any keys of a `WorldLook` mood, plus `"sun_heading"`, a `Vector2` pointing at the light in sim (x, z), and `weight` 0 to 1 is how far the time of day's own light is turned toward it. Weight 0 gives the sky back. The painted ground is lit by `"ground_light"` and not by the sun, so give both. A second `DirectionalLight3D` would double the ground's brightness.

Flat damage covers rams. A nemesis built on a worm, camel or bomber still breaches, spits or blasts for damage that follows the clock.

Hell also has `final_boss`, declared the same way. It comes when the car is within 450 m of the end of the path (`Route.distance_to_outpost`), and killing it calls `win_run()`. A final boss that is not one enemy is spawned from `spawn_final_boss(ctx)`, as a nemesis is from `spawn_nemesis()`: return the `Enemy` whose death wins the run, or null to have `final_boss` spawned the usual way. The Prime Mover (`scripts/biomes/hell/prime_mover.gd`) is a fight of several parts that keeps one enemy, shielded and out of reach, and moves it into whichever part is open.

## The clock underground

Above ground the sky shows the round clock. A biome with `underground = true` has no sky and shows it in `show_clock(ctx)`, called every frame the car is in it: `ctx.time` is the seconds and `ctx.midnight` runs 0 to 1 over the 30 minutes.

```gdscript
func show_clock(ctx: BiomeContext) -> void:
	_lamps.set_failing(ctx.midnight)        # your own presentation
	if ctx.midnight >= 1.0 and ctx.once("midnight_quake"):
		ctx.shake(1.0)
```

A biome whose lamps do not fail in a straight line sets the cave's light itself: `ctx.main._look.set_cave_light(share, flicker)` every frame from `show_clock()`, where `share` is how much of the biome's `"cave"` light shows (in place of the line from 1 to its `midnight_dim`) and `flicker` a short-lived multiplier for a blackout or a quake. Call `clear_cave_light()` from `exit()`. The Subterranean zone's `MineShift` is the worked example.

## Falling rock

`Rockfall` (`scripts/biomes/subterranean/rockfall.gd`) is a `BiomeHazard` any biome can add to its `hazards`: `fall(x, z, big, options)` for one rockfall or roof fall, and `stitch`, `curtain`, `scatter` and `ring` for the patterns. It owns the warning (a black shadow in a white ring, shown unshaded), the impact on the car and on raiders, rubble and boulders. It does not decide when rock falls: call it from your own clock. Set its callables for a biome with walls (`clearance`, `sheltered`, `boulder_fits`), `rock_scale` for kinds rock hurts less, and `landed` to hear of each impact. With none set, everywhere is open ground.

## Borrowing from another biome

Every biome's kinds are declared at boot, so `ctx.spawn()` takes any biome's variant or creature id anywhere, and a creature's `update()` and `draw()` run in every biome once it is built. These are written to be borrowed:

- **Herds** (`scripts/biomes/plains/herds.gd`). `PlainsHerds.shared(ctx)` returns the one herd system and builds it where you are. `add_herd(ctx, x, z, count, heading, state, options)` makes a herd grazing, walking, bedded or already stampeding (`options`: `bulls`, `kind` for the black Night Herd animals, `committed` for one that smoke cannot turn, `no_scrap`, `abreast`, `crescent`); `spook_toward(herd, heading, ctx)`, `spook_near(x, z, reach, ctx)`, `goad()`, `move_herd()` and `remove_herd()` drive it. Pass your `on_player_hit` on to `herds.player_hit(e, closing_speed, ctx)` and your `on_blast` to `herds.blast_at(x, z, ctx)`, or the herd neither bogs the car down nor bolts from an explosion. Animals near the car are real enemies and count against your cap (at least 20, at most `herds.real_limit`); the rest are drawn only.
- **Lava** (`scripts/biomes/magma/lava.gd` and `lava_tide.gd`). `Lava` says where lava is, `LavaTide` is the hazard that burns with it: the car, its tyres (heat bands, cooked tyres, blowouts), the raiders by weight, scrap, thrown slag and frost crust, and the picture on the ground. To flood a stretch of another underground biome, add a tide to its hazards and give it a pool:

  ```gdscript
  var tide := LavaTide.new()

  func raiders() -> void:
  	tide.follows_clock = false      # the Magma's level goes by the clock; yours does not
  	tide.weights["hell_imp"] = LavaTide.OF_THE_LAVA   # LIGHT, MEDIUM, HEAVY; a kind not listed goes by its base kind
  	hazards = [tide]

  # From update(): a flood between two x of the round, rising to `metres`, fading out over 60 m at each end.
  Lava.set_pool(from_x, to_x, metres, 60.0)
  # And when it is over:
  Lava.set_pool(0.0, 0.0, Lava.NO_LAVA)
  ```

  `metres` is a height on the terrain, which runs from about -3 to +3: -1.0 fills only the hollows (a sump), +0.5 is the Magma at midnight. Move it a little each frame to raise or drain it. There is one pool at a time. The path, the track, outposts, depots and the Terminus stay dry at any level, as in the Magma, and the painted shore is the one that burns. It works in the Magma and in Hell; the masks are not laid out for the surface or the Subterranean. For small static pools or thrown lava use `Lava.add_slag(x, z, radius, seconds, tag)` (64 at once) and for ice over it `Lava.add_frost()`. Ask `Lava.depth(x, z)` (under 0 is lava, under `SKIN_DEPTH` skin), `Lava.heat()`, `Lava.is_molten()`, `Lava.nearest_dry()`, `Lava.nearest_lava()` and `Lava.lava_between()`. A `LavaSmokes` with its `tide` set, its `on_smoke` and `on_jolt` passed on from yours, brings what lava does to the smokes. Tested by flooding a stretch of Hell; no biome but the Magma does it yet.

  Under it, `World.ground_field` is a static callable, `(base_ix, base_iz, side) -> PackedFloat32Array`, that gives three numbers for each corner of a chunk's ground; they reach the ground shader as `CUSTOM0`. The Magma has it.

- **A roadblock** (`scripts/biomes/suburban/checkpoint.gd`, `RoadCheckpoint`, a hazard): a barricade across a road with a crew behind it, one weak gate the car breaks through, skips and rubble out to the walls, and scrap behind. Make one in your biome's fields and declare its crew in `raiders()`:

  ```gdscript
  var _blocks := RoadCheckpoint.new()

  func raiders() -> void:
      creatures = [_blocks.wardens("urban_warden")]
      hazards = [_blocks]
      _blocks.sites_near = func(ctx: BiomeContext) -> Array:
          return [{"key": "5th_and_main", "x": x, "z": z, "heading": PI * 0.5,
              "half_road": 6.0, "front": 14.0, "gate_side": 1.0, "bottles": 2, "siren": true}]
  ```

  `sites_near` is asked for the fixed ones near the car; `raise(site, ctx)` puts one up now, `strike(key, ctx)` takes it away and `raze(x, z, radius, ctx)` wrecks it for the round. Every key of a site is in the file's header. `extra_bottles` adds throwers to every crew (a night shift), `"calls"` replaces the three raiders a siren brings, and `way_through(from, target)` is the point to aim at to pass the gates: return it from your `Biome.way_round()` or the self-driving tools stop at the first one. Give the `wardens()` kind an id of your own, and pass a different look by subclassing its `Warden` creature.
- **A garage door or shutter with raiders behind it** (`scripts/biomes/suburban/ambush_door.gd`, `AmbushDoor`, a creature): `var _doors := AmbushDoor.new("urban_shutter", mesh)`, `creatures = [_doors]`, then `_doors.doors_near = func(ctx): return [{"key": k, "x": x, "z": z, "heading": out, "kinds": ["bike", "truck"], "count": 3}]` for fixed ones, or `_doors.arm(door, ctx)` for one now. It rattles for `"seconds"` with a ring filling, during which the car, smoke or a weapon can break it; then it goes up and lets them out along `"heading"`. `from_time` holds them all back until a time in the round.
- **Walking trees** (`scripts/biomes/rainforest/rootwalker.gd`): `Rootwalker.walker(null)` in your `creatures`, with an `id` of your own. `arrives_awake` skips the standing tree, and `tree_mesh`, a callable that returns a mesh of the same height, dresses it for your biome (Hell's Thorns).
- **Sounds** in `GameAudio`: `hooves(dt, level)` is a low rumble loop to call each frame with a level from 0 to 1, and `bellow(loudness)` is a one-shot. For a sound of your own, `add_sound(name, stream)` once and `play(name, loudness, pitch)` after; `has_sound(name)` says whether it is there (`HellSounds` makes a dozen in code).
- **Light and warnings laid on the ground** (`scripts/biomes/urban/glow.gd`, `UrbanGlow`, a hazard to put first in yours): each frame, `UrbanGlow.pool(x, z, radius, colour)` is a lamp's light, `strip(x, z, heading, length, width, colour)` a lane or a line of fire, whole or dashed, and `ring(...)` a circle. They are projected on what the camera sees (`shaders/look/city_light.gdshader`, `city_paint.gdshader`), so they lie on kerbs, wrecks and roofs without floating, and the `over` ones show through smoke. They need nothing cleared: what is not asked for again is gone next frame.

`tools/bench.gd` takes `stage=<name>` and calls your biome's `bench_stage(name, ctx)` once a second if it has one, so a bench can be run with your heaviest thing on screen.

## What is not here

A biome that needs one of these brings its own.

- The rings and warnings private to `monsters.gd`, `train.gd` and `special_raiders.gd` are still theirs; the shared ones above are new and nothing stock has been moved onto them. The dromedary's bile pool is still only drawn: it does no damage after the splash.
- Lane strips and patches are flat and drawn over the ground, so on a steep slope a long strip floats or sinks at its ends.
- Enemies seeded dormant and woken later: spawn them with `"keep": true` and steer them yourself.
- A speed limit by terrain for native raiders: clamp `e.vx`, `e.vz` in a `think` or over `ctx.enemies.active` in `update()`.
- Hard colliders added at run time, street queries, the path as a polyline: the world-and-route area.
- Pods fixed to a wall, war parties held until released, a train with cars of its own: not built (`train_consist` picks from the stock kinds, and a hazard can add to them as `LadleTrain` and `HearseTrain` do). A pod variant can hatch a kind of its own with the traits `"hatches"` (an id) and `"hatch_count"`.
- A dromedary variant whose spit is something else: override `Biome.on_spit(kind, x, z, radius, ctx)` and return true, and the shot leaves no pool and does no splash damage of its own.
- Sounds: `GameAudio` has what the Desert uses. `ctx.audio` and `ctx.loudness(x, z)` are the way in.
