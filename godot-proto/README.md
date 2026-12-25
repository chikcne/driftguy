# Driftguy — Godot 4 / iOS Port

Full Godot 4.8 (Metal / `Mobile` renderer) port of **Driftguy**, complete with gyroscope steering and a **counter-rotating horizon-locked screen** (camera counter-rotates around its view axis so the desert stays physically level as you turn the iPhone like a steering wheel).

## Ported Systems

- `scripts/car_body.gd` — 1:1 port of `src/vehicle.ts` (240 Hz substeps, Pacejka tyre curves, handbrake lock, drift catch, nitrous).
- `scripts/car_model.gd`, `scripts/model_kit.gd`, `scripts/models.gd` — Procedural player car + upgrade attachments (`Spiral Gun`, `Turbine Fan`, `Ram Plow`, mine chute, grenade rack, net launcher, oil tank, flamethrower, `Static Coil` mast, `Seeker Rockets` pod), all 5 enemy archetypes (`bike`, `buggy`, `truck`, `interceptor`, `rig`) plus the molotov bike variant (`firebike`), the late-run monsters (dromedary, sandworm, scarab), animated bike riders, pickups, bullets, and 7 gib piece shapes.
- `scripts/world.gd`, `scripts/props.gd`, `scripts/roots.gd`, `scripts/loose.gd`, `scripts/terrain.gd` — Chunked heightfield laid out biome by biome (see "The world" below), deterministic ruins (rings of walls round a tower) & 16 wasteland props via `MultiMeshInstance3D`, breakable scrap barrels, rooted cacti/dead trees that resist, bend, sway, and uproot, and 120 Hz loose rigid-body physics for plants and knocked-over tyre stacks.
- `scripts/smoke.gd`, `shaders/smoke_lump.gdshader`, `shaders/smoke_dust.gdshader`, `shaders/enemy_silhouette.gdshader` — Full puff simulation (wind, billows, eddies, car wake, turbine fan push, shockwaves, spatial damage/stir grid) rendered as GPU cel-shaded clustered 3D smoke clouds, plus view-space depth occluded grey silhouettes for enemies inside smoke or behind scenery.
- `scripts/enemies.gd` — All 5 raider classes, molotov bikes (bikers who hold off on the car's flank with a lit torch and lob molotovs from up to 24 m, leaving fire on the ground; smoke in the way makes them throw wide), smoke blindness/slow/ember/toxic reactions, bike rider face-covering animation, skidding out-of-control wrecks, enemy-enemy bumping, thrown bike riders, and the `Spawner`, which plays the wave sheet of the biome the car is in (`Biomes.at(x, z)`; see "Biomes define their raiders" below). What follows is the Desert's sheet, in `scripts/biomes/desert.gd`, which is also what a biome that declares nothing plays:
  - **Waves**: one row per minute giving how many raiders the field is kept topped up to and which 1-4 kinds it is made of. The mix turns over every minute or two, and the head-count dips when something heavier arrives (the first War Rig at 5:00, the first sandworm at 12:00) before surging again. Rows run to minute 33 and the last four repeat after that. Raider health grows ×4.8 by 12:00 while their damage only grows ×2.3.
  - **Quotas**: the specialist units are rationed apart from the field, each with its own cap and respawn time — molotov bikes from 2:30 (2 alive, rising to 6 by 12:00), War Drummers from 3:30 (1 rising to 3), Bike Carriers from 5:30 (1 rising to 2), dromedaries from 10:30 (1 rising to 4), sandworms from 12:00 (1 rising to 3).
  - **Events**: a Scrap Hauler chase every 105 s from 1:30, a war party every 70 s (every third one a Fire Party of molotov bikes from 2:30, and from 7:00 a Pursuit Pack of interceptors), a boss every 180 s from 5:00 (War Rig, alternating with the Elder Worm from 14:00), and from 9:00 a Scarab Swarm every 80 s.
  - **Where they come from**: ahead of and beside the way the car is going, not in a ring. That way is the corridor's heading (`Route.travel_heading_at`) blended with the car's own velocity averaged over 2.5 s, so a car off the path is still met head on, and one that stops or drifts in circles has no net motion and is come at from every side. Spawns are 115-140 m from where the car will be in 1.5 s and never where the camera can see. A pursuer left 140 m astern is brought round again, a vehicle more than 40 m astern drives 35% faster until it is back in the fight, and one stuck out of sight for 4 s is put back on the ring.
  - **The cap**: at most 100 alive, everything counted. The waves stop 12 short and give way first: a pack, special or nemesis that finds no room has the furthest field raiders sent off.
- `scripts/special_raiders.gd` — Specialist wasteland vehicles that join the raiders across the early and mid run:
  - **Nitro Bomber** (waves from 2:00): volatile fuel-drum buggy that charges in, primes with a dual ground blast ring when close, burning or low HP, and detonates with heavy friendly-fire damage that chain-primes nearby bombers. Killing it before the fuse finishes triggers an enemy-only chain blast; frost smoke holds its fuse while frozen.
  - **Scrap Hauler** (event from 1:45): gleaming gold runner that panics and flees across the dunes once spotted, spilling bonus scrap every 20% HP lost and bursting into a scrap jackpot plus a repair crate if caught before it escapes.
  - **War Drummer** (quota from 3:30): armored speaker-rig that rides inside raider packs, projecting a crimson rally aura that boosts ally speed, clears stagger and repairs damaged non-boss allies on every beat; tyre smoke, nets and frost jam its speakers.
  - **Bike Carrier & Drop Pods** (quota from 5:30): heavy teal cage-hauler that brakes to drop two fragile Drop Pods with shrinking amber countdown rings; smash them with your car, smoke or weapons for bonus scrap before they hatch into fresh raiders (nets hold them shut).
- `scripts/monsters.gd` — The monsters that join the raiders from 12:00. They are ordinary enemies as far as weapons, smoke and scrap go, so every weapon works on them, but they are steered and drawn here:
  - **Dromedary**: a war camel that keeps 22-40 m off and spits bile where the car is heading. A ring on the ground closes in on where the glob lands (1.05-1.5 s), and the bile stays as a pool that hurts to sit in. Smoke between it and the car makes it spit wide.
  - **Sandworm**: tunnels under the sand as a moving mound that nothing can hit, locks a ring onto the spot ahead of the car (1.6 s, fixed for the last second), then breaches there, throwing the car and wrecking any raiders above it. It stays up for 4.5 s as a rooted tower, the only time it can be damaged, then dives and comes round again. The **Elder Worm** is the boss-sized one.
  - **Scarab Swarm**: 14-28 fast, frail beetles that cross the car's path in a column on a fixed heading and leave; they are harmless to touch but shove the car about, and are worth scrap to anything that mows through them.
- `scripts/combat.gd`, `scripts/gibs.gd`, `scripts/effects.gd`, `scripts/skid_tracks.gd` — Spiral turret gun, mines, grenades, capture nets, flamethrower, orbiting Saw Blades, the chain-lightning Static Coil and homing Seeker Rockets, scrap & repair crate pickups with magnet pull, flying vehicle wreckage gibs with soot/fire trails and bouncing/rolling wheels, explosion spheres, shockwave rings, and ring-buffer tyre tracks. Godot 4.8's `Trail3D` draws ribbons behind exhausts, projectiles, and spinning saw blades.
- `scripts/rails.gd`, `scripts/train.gd` — The railway, the train depots on it, and the War Train boss. There is one line, laid along the course `Route` holds (see "The world" below; more track is built ahead of you as you follow it). From the Desert's start it begins at an empty depot a few kilometres down the path. In every other round it comes in from the west, meets the path at an empty junction depot 3-6 km in, and runs on east to the railway outpost on the next border. Hoard depots follow the junction about every 4 km (4.7 km in the Desert). A hoard depot holds a scrap hoard plus a repair crate, and each depot you reach in a run holds more than the last: two levels' worth at the first, three at the second, and so on (`Biome.depot_hoard_levels`; the Desert's four hold 1.5, 2, 2.5 and 3); nothing on the HUD points at one, so the only way to find a depot is to follow the line. While you are near the line a War Train turns up every minute or so (a biome sets when: `Biome.train_first_seconds`, `train_every`, and `train_waits_for_hoard`, which the Desert uses to keep the train away until the car has been to a hoard), always from behind and running the way you are heading, so it stays with you on the way to a depot: a petrol-burning steam locomotive (it runs you down at 58 m/s, brakes hard on a loud engine brake to hold your pace alongside, roars when it speeds up, and reverses after you if you stop or double back) hauling wagons of turret gunners, molotov throwers and wrench throwers. While you are more than 66 m from it, out of the crew's reach, but no further than a screen and a half, its gun shells you instead: each shell shows a target on the ground, a ring the size of the blast with a second ring closing in on it, and lands when they meet (1.9 s). The pause screen's Debug Menu has a button that sends the next train at once. The crew aim by sight, so tyre smoke between them and the car makes them fire wide at where they last saw it, and throwers standing in smoke stop to cough. Smoke does not damage the train itself, but each crew member has their own health and smoke drains it fast; one that drops is thrown off, and a replacement climbs up to the same post 8 seconds later. Each car has one weak point, a glowing band around its hull: ramming it damages it and costs you nothing (ram plow and back dash hit harder; explosives and bullets that reach a band count too), while hitting the hull anywhere else hurts like a wall. A car whose band breaks loses its crew, and breaking the locomotive's band destroys the whole train.
- `scripts/upgrades.gd` — The upgrade catalogue, level-up roll and stat derivation:
  - **10 weapons, 6 tiers each** (Spiral Gun, Ram Plow, Road Mines, Frag Grenades, Capture Net, Oil Slick, Flamethrower, Saw Blades, Static Coil, Seeker Rockets). Each tier adds one different thing (a barrel, then rate, then damage...), shown as gauges on the card; the numbers live in the per-weapon tier tables (`GUN_BARRELS`, `MINE_RADIUS`, ...) and `TIER_GAUGES` says which of them a card shows.
  - **4 smokes** (`scripts/smoke_mixtures.gd`), each doing one thing you can see on the raider: Ember (raiders that die in it explode), Toxic (it clings, and they keep corroding after they leave), Shock (lightning that jumps to a neighbour), Frost (slower, then frozen solid; a hard hit shatters them). A car burns two at once: the cloud shows both colours and does both things, with nothing else to know. `scripts/raider_coats.gd` draws what a smoke has left on each raider.
  - **15 mods** in three groups: chassis, smoke, and the armory mods that boost every weapon at once (Hot Loads damage, Belt Feed reload, Big Bore area, Twin Mounts +1 projectile, Drift Dynamo faster cycling while sliding).
  - **Slots**: a car carries 4 weapons, 2 smokes and 6 mods. Once a kind is full only what is already fitted is offered.
  - **Evolutions** (`EVOLUTIONS`): a weapon at tier 6 with its partner fitted is offered its evolved form as a guaranteed card — Lead Storm, Juggernaut, Seeker Mines, Cluster Bombs, Acid Web, Napalm Trail, Hellmouth, Whirlwind, Thunderhead, Tankbuster.
  - **Reactions** have no names and no list; they are what fire, lightning and ice do in the world. Fire, blasts and arcs light oil; fire flashes frost smoke into scalding steam; coil arcs run on through shock smoke and always strike netted raiders.
  - **Cards** (`scripts/upgrade_card.gd`): a looping recording of the upgrade at work, its name, concise numbers-first stat lines (`describe()` on offers, `describe_fitted()` on build tiles, with numbers and deltas color-highlighted), tier pips, gauges for what a weapon tier raises, and the emblem of an evolution's partner. The text leaves out what the video and marks already show. The row of sockets under the cards and on the pause screen is `scripts/loadout_strip.gd`. `tools/verify_upgrades.gd` checks that nothing is missing a recording or concise text.
  - **Recordings** (`art/upgrades/*.ogv`, played by `scripts/upgrade_clip.gd`) are the game itself in its own look, played by a script on bare painted desert at midday and looped with a direct cross-dissolve. Raiders are cel-shaded grey models there, so only the car and what the upgrade does carry colour. Base weapons have per-tier clips (`<id>.ogv` for Tier 1 and `<id>_t2.ogv`..`<id>_t6.ogv` for Tiers 2–6), so both level-up offer cards and build tiles show the exact tier's visuals. After changing how an upgrade looks or works, film it again with `tools/record_upgrades.sh <id>` (or `weapon_tiers` / `<weapon>_tiers`); `CLIPS` and `WEAPON_TIER_OVERRIDES` in `tools/record_upgrades.gd` say what happens in each.
  - **Roll**: 3 cards, weighted by rarity, ×2.5 for what is already fitted and ×1.5 for the partner a fitted weapon is waiting on; an unarmed car is always offered a weapon; every 5th level promises a rare. When nothing is left, Overtune (+3% damage, stacks without limit) and Field Repair fill in.
- `scripts/game_audio.gd` — Procedural synthesized audio (4-gear engine, tyre skid, nitrous roar, explosions, wrecks, screeches, crunches, gunshots, pickups, chimes, warnings) using pre-generated PCM buffers and native `AudioServer` DSP buses.
- `scripts/game_music.gd` — The soundtrack: picks the loop in `music/` for the title, garage, current biome or midnight and crossfades to it on the `Music` bus. The loops are rendered by `../music/render.py`.
- `scripts/game_audio.gd`, `scripts/hud.gd` — Godot 4.8 GUI theme sound items play HUD feedback through the dedicated `UI` audio bus.
- `scripts/gyro_stabilizer.gd`, `scripts/hud.gd`, `shaders/vignette.gdshader`, `scripts/main.gd` — Complete game loop (`Title`, `Outpost`, `Playing`, `Level Up`, `Paused`, `Dying`, `Game Over`; see Runs and rounds below), nitrous charging & ignition rush, horizon-aware off-screen threat indicators, fixed-to-glass touch controls, gamepad + keyboard support, and live Gyro Tuning drawer.

## Runs and rounds

The design is in `design/PLAN.md`. A **run** is a series of **rounds**, one biome each, driven west to east. `scripts/game_phase.gd` lists the phases and what moves between them.

- **A round** starts at an outpost with the clock at 0:00 and the car at level 1, nothing fitted, full health. It ends when `Route.outpost_parked_in()` says the car is inside an open outpost's gate and slow enough. The clock on the HUD is the round's, and it is also the time of day.
- **Parking** pays 1 upgrade point per level the car reached, plus the bonus for any nemesis killed that round, saves the run, and opens the outpost's screen. Drive On starts the next round from that outpost, which is now the origin of the world.
- **A run ends** when the car is destroyed, when it is abandoned from the pause screen, or when `win_run()` is called for the final boss. Every point its outposts paid, spent or not, becomes Knowledge at 10 to 1, rounded down. The round the car died in pays nothing, because it never reached an outpost, unless it was the run's first: then half of what the outpost would have paid counts (`FIRST_ROUND_SHARE`), so level 20 is worth 1 Knowledge. Winning pays the last round's levels and 10 Knowledge on top. The game-over screen lists what was earned.
- **Quit to Title** on the pause screen leaves the run saved at its last outpost. Continue resumes there with that round started again.

| File | What it holds |
| --- | --- |
| `scripts/run_state.gd` (`RunState`) | One run: where it is, its points, its chassis tiers. `arrive()` is parking, `finish()` is the end, `claim_nemesis()` is a nemesis kill. Saved to `user://run_save.cfg` at every outpost and on every chassis purchase; a finished run deletes it. |
| `scripts/profile.gd` (`Profile`) | What outlasts a run: Knowledge, Knowledge tiers, unlocked starting outposts, the keepers' dialogue progress. It also counts every run that has ended (`runs_ended`, and `driver_number()` is that plus one) and keeps how the last one went in `last_run`: `ending` ("died", "abandoned" or "won"), `biome_id`, `round_seconds` and `rounds_completed`. Saved to `user://profile.cfg`. |
| `scripts/chassis.gd` (`Chassis`) | The eight stats, what a tier does to the car, and what tiers cost. |
| `scripts/main.gd` | The lifecycle: `_begin_run`, `_continue_run`, `_drive_on`, `_start_run` (starts a round), `_park`, `_finish_run`, `_return_to_title`. `nemesis_killed(biome_id, tier)` and `win_run()` are called by the biome framework. `_run` and `_profile` are read by other areas under those names. |
| `scripts/run_menus.gd` (`RunMenus`) | Puts the screens below on the HUD and keeps keyboard and gamepad focus on whichever is in front. |
| `scripts/title_menu.gd`, `scripts/outpost_picker.gd`, `scripts/knowledge_screen.gd`, `scripts/stat_shop.gd` | The title's Continue / New Run / Knowledge, the choice of starting outpost, and the Knowledge shop. |
| `scripts/outpost_screen.gd` (`OutpostScreen`) | The screen shown while parked at an outpost. See The outpost screen below. |
| `scripts/outpost_fallback.gd` | A plain stand-in for the outpost screen: the payout, the chassis stats to buy, Drive On. It shows only while `OutpostScreen` has put nothing of its own on screen, which it now always has. |
| `scripts/run_end_panel.gd`, `scripts/nav_hud.gd` | The game-over screen's payout card, and the HUD's navigation. |

### Chassis and Knowledge

Eight stats, five tiers each. A chassis tier is bought with upgrade points at an outpost and lasts for the run. A Knowledge tier is bought on the title screen, is permanent, and is worth a fifth of a chassis tier. Both multiply the car's numbers after the round's mods have been applied (`Chassis.apply`, called from `main.gd`'s `_derive_stats`).

| Stat | One chassis tier | At tier 5 |
| --- | --- | --- |
| Top Speed | +5% top speed | 33 to 41 m/s |
| Acceleration | +6% engine pull | +30% |
| Handling | +5% steering speed, yaw response and steering lock at speed; half of that as front grip | +25% |
| Max Health | +12% hull | 100 to 160 |
| Tyre Heat | +8% on how much heat the tyres hold, so a long drift smokes harder | +40% |
| Nitro Tanks | +20% tanks carried and tanks started with. Tanks come whole; what is left over of the starting tanks is charge already in the next one | carries 12, starts with 4 |
| Nitro Burn | +10% burn time per tank | 1.2 to 1.8 s |
| Scrap Pull | +15% pickup range | 15 to 26 m |

The base pickup range is 15 m (Dev Mode, World, Pickup Range).

Costs are worked out from the assumptions at the top of `scripts/chassis.gd`, so retuning one of those rescales the costs:

| Assumption | Value | Gives |
| --- | --- | --- |
| Level reached in a 20-minute round (`TYPICAL_LEVEL_PER_ROUND`) | 30 | 30 points an outpost |
| Outposts parked in over a full run (`PAYING_ROUNDS_PER_FULL_RUN`) | 7 | 210 points a full run |
| Share of the chassis tree a full run buys (`TREE_SHARE_PER_FULL_RUN`) | 0.5 | Tiers cost 4, 7, 10, 13, 18: 52 a stat, 416 for the tree |
| Outposts an average run parks in (`TYPICAL_PAID_ROUNDS_PER_RUN`) and runs to max Knowledge (`RUNS_TO_MAX_KNOWLEDGE`) | 4 and 30 | 12 Knowledge a run; tiers cost 3, 6, 9, 12, 15: 45 a stat, 360 for the tree |
| Grant for starting past the Desert (`START_GRANT_SHARE`) | 0.6 | 18 points per biome skipped: 18 in the Plains, 126 in Hell. It does not become Knowledge |
| Nemesis kill (`NEMESIS_BONUS_POINTS`, `NEMESIS_BONUS_PER_TIER`) | 15, +5 per later copy | Paid at the next outpost. It also unlocks both outposts at the far end of that biome for good; Hell's pays 5 Knowledge at once instead |

### Screens

- **Title**: Continue (when a run is saved), New Run, Knowledge. New Run opens the outpost picker: the eight biomes west to east, each with its path and railway outposts, locked until the nemesis of the biome before is killed. Starting a new run over a saved one ends the saved one and pays its Knowledge.
- **Pause**: Quit to Title, and Abandon Run, which asks twice. The level, the clock and the navigation readouts are hidden behind the pause and game-over screens.
- **HUD**: under the round clock, the distance along the path to the next outpost. While the dirt path is off screen, a needle under that points to it and says how far off it is.
- **Debug Menu**: a Run row starts a run at any of the 15 outposts, ending the saved one as New Run does, and Park Now ends the round at the next path outpost as driving into it would (in Hell, which has none, it wins the run).
- **Keyboard and gamepad**: arrows or the d-pad move between buttons, Enter, Space or A press one, Escape or B go back. Nothing is focused until a key or pad is used.

### The outpost screen

One full-screen view: the outpost's garage in 3D with the car parked in it, the keeper as a talking head, the payout, and the chassis shop. `RunMenus.open_outpost()` opens it with the run, the profile and a visit; it emits `drive_on_pressed` when the car has rolled out.

What happens on arrival, in order: the car rolls in wearing the round's weapons, the keeper speaks, the weapons come off one by one while the payout is counted, and the shop opens. When a run starts at an outpost nothing is paid or stripped. Continuing a saved run goes straight to the shop.

- **The garage** is drawn in a world of its own at the screen's resolution, with painted surroundings and the cel-shaded car with its ink line. The camera orbits the car: drag, right stick, or A/D and the arrow keys; pinch, the triggers or Z/X zoom; R/F tilt. The wall between the camera and the car dissolves.
- **Each outpost has its own garage**, one script in `scripts/garages/<outpost_id>.gd`; an outpost without one gets `default.gd`. `desert_path.gd` (Last Pump) is the finished reference. `design/GARAGE_GUIDE.md` is how to build one. A garage that is not a box of flat walls builds its own wall meshes with `Garage.wall_from()` and its roof or loft with `Garage.piece()`, which dissolve like any wall (`plains_path.gd`, Dray's Barn), and a garage can turn the car where it stands by changing `car_yaw_deg` (`plains_rail.gd`, Longwire Halt's turntable). A room with no walls gives each side a `Garage.open_side()` to mount its posts and blinds on, so they dissolve when the camera goes behind them, and `GarageWall.sheer()` makes a mounted thing see-through, as netting is (`rainforest_path.gd`, the Stilt House). A garage with ground of its own on the car's way in or out overrides `Garage.car_moved()` to raise and tip the car over it (`suburban_rail.gd`, Vine End Motorail's ramp and wagon deck), and `"tiles"` is a wall style of small square tiles (`suburban_path.gd`, Mile Zero Car Wash). A thing standing in the room (a column, a parked tram) is adopted by a `Garage.in_the_way()` and dissolves only while it is between the camera and the car, and `Garage.dig()` cuts a hole in the land for a pit under the car (`urban_rail.gd`, the Carbarn). A `car_entry` or `car_exit` straight above or below the spot lowers or raises the car where it stands, with `car_moved()` moving the cage or hoist deck under it (`subterranean_path.gd`, Station Nine's cage; `subterranean_rail.gd`, the Sump Yard's wagon hoist), and `GarageAir.drips()` is water falling from overhead. `GarageAir.mist()` is mist lying on the floor (`magma_path.gd`, the Headworks, which is lit from its sump). `Garage.shape_land()` gives the land outside hills and slopes, and `ModelKit.slab()` and `tube()` make skewed plates and bones (`hell_path.gd`, Last Light, a hall in a ribcage); a `car_entry` ahead of the spot backs the car in (`hell_rail.gd`, End of Block's buffer stop).
- **Each outpost has its own keeper**, one file in `data/keepers/<outpost_id>.json`, and a portrait in `art/portraits/<outpost_id>.png` (640 by 800). A keeper has a queue of conversations that moves on one per visit and is remembered in the profile, one-off lines for what just happened and for how the last run ended (each once per run), and generic lines for after the queue. Tap or press to move on; Skip passes the lot. `desert_path.json` (Tally) is the reference. `design/KEEPER_GUIDE.md` is how to write one, with the portrait's size and framing. The portrait is a picture of a model: each keeper is a bust built in code (`scripts/busts/<outpost_id>.gd`), lit and photographed by `tools/keeper_portraits.gd`; `design/PORTRAIT_STYLE.md` is how to build one.
- **The shop** lists the eight chassis stats with tier, cost and what the next tier does, and buys through `RunState.buy_chassis()`. Up/down or the d-pad pick a row, Enter or A buys, Tab or Y jumps to Drive On.
- **Chassis parts show on the car.** Each stat has a part that grows with its tier 0 to 5: a rear wing (top speed), exhaust stacks (acceleration), coilovers (handling), armour plating (max health), wider tyres (tyre heat), nitro bottles (nitro tanks), afterburners (nitro burn) and a scrap magnet (scrap pull). Buying a tier changes the car in front of the player, and the same parts are on the car while driving: `CarModel.set_chassis(tiers)` is the one call, and `main.gd` makes it as each round starts.

| File | What it holds |
| --- | --- |
| `scripts/outpost_screen.gd` (`OutpostScreen`) | The stages (arriving, talking, paying, shopping, leaving), the layout and all input. |
| `scripts/garage_view.gd` (`GarageView`) | The 3D view: the garage's own world, the orbit camera, the car rolling in and out, the weapons coming off. |
| `scripts/garages/garage.gd` (`Garage`), `garage_wall.gd`, `garage_props.gd` (`GarageProps`) | What a garage is built from: the shell, walls that dissolve, lamps, signs, the land outside, and the prop meshes. |
| `scripts/garages/garage_air.gd` (`GarageAir`), `shaders/look/garage_beam.gdshader`, `garage_mist.gdshader` | Shafts of light through the air from a gap or a skylight, the dust in them, mist and drips. |
| `scripts/garages/<outpost_id>.gd`, `default.gd` | The garages. |
| `scripts/keepers.gd` (`Keepers`) | Reads the keeper files and decides what a keeper says on a visit. |
| `scripts/keeper_portrait.gd`, `scripts/chassis_shop.gd`, `scripts/outpost_ui.gd` | The portrait and its stand-in, the shop, and the look they share. |
| `scripts/chassis_parts.gd` (`ChassisParts`) | The mesh of each chassis part at each tier. |
| `shaders/look/garage_painted.gdshader`, `garage_sky.gdshader` | The painted look indoors, with the dissolve, and the sky through the door. |

`tools/outpost_shots.gd` opens the screen for one outpost or all 15 with a sample visit and saves a screenshot of each stage, and `tools/verify_keepers.gd` checks every keeper file and the dialogue rules:

```
godot --path . --display-driver x11 --disable-vsync --fixed-fps 60 -s res://tools/outpost_shots.gd -- <out_dir> outposts=desert_path shots=flow,orbit,start,parts
godot --headless --path . -s res://tools/verify_keepers.gd
```

`tools/verify_run.gd` plays all of this headless and checks it, and `tools/run_shots.gd` saves a screenshot of each screen:

```
godot --headless --path . --fixed-fps 60 -s res://tools/verify_run.gd
godot --path . --display-driver x11 --disable-vsync --fixed-fps 60 -s res://tools/run_shots.gd -- <out_dir> size=1792x828
```

Tool scripts (`godot -s ...`) start with a blank profile and write no save files, so a benchmark is the same on every machine and never touches the player's run. A tool that wants files sets `RunState.save_path`, `Profile.save_path` and `PlayerStats.save_path` to its own, as those two do. Calling `_start_run()` with no run under way, as the benchmark does, starts a throwaway round in the Desert that pays nothing.

## The world

`scripts/route.gd` (`Route`) lays the world out as a corridor. The biomes are bands along +X in `Route.BIOME_ORDER`, each `BIOME_SPAN` (22.2 km) wide, and one gives way to the next over `BORDER_BLEND` (400 m). The whole corridor comes from the run's seed; a round only chooses which outpost is the origin, so the same ground is found again in a later round. Desert to Urban are the surface, which ends in a wall east of Urban. Subterranean, Magma and Hell are a second world below it, reached by the shaft in Urban's outposts.

- **The path** is a dirt track that wanders east from the round's start outpost to the path outpost on the next border, about 24.6 km of driving, and carries on into the biomes beyond. It is painted on the ground from its real centre line (`World._create_ground` bakes the distance from it into the ground mesh, and `shaders/look/ground_painted.gdshader` paints the track, or asphalt with lane lines on the Highway and in the towns). Obstacles keep off it.
- **The railway** is one line. It meets the path at an empty junction depot 3-6 km into each biome, then drifts a few kilometres away and ends at the railway outpost on the next border, a few kilometres north or south of the path outpost. The Desert's line starts at its first depot.
- **Outposts** (`scripts/outposts.gd`) are a walled yard with a garage. The ones east of the round's start are open: green lamps on the gate towers and the beacon, the gate bar up, lit bollards down the approach. The one the round left and any to the west are closed: red lamps, a striped bar across the gate. `Route.outpost_parked_in()` gives the id of the open outpost the car is inside at under 6 m/s.
- **The Terminus** stands where Hell's outposts would be: the path ends in a round pit and the track at its rim. `Route.terminus()` gives it, and the distance on the HUD counts down to its gate.
- **Biomes in space.** Each 64 m chunk is laid out and dressed as the biome it lies in (chunks in a border's blend band fall to one side or the other), and the look follows the car across the border (`WorldLook.follow`).
- **Ruins** are the rings of walls round a tower that the scatter leaves here and there. They were called outposts before outposts were a place to park.

What a biome's ground is strewn and blocked with is set in its `scripts/biomes/<id>.gd`, from the knobs and hooks in the "Scenery, obstacles and roads" half of `scripts/biomes/biome.gd`: the scatter table and its density, the path's width and surface, features set down at intervals along the path or the track, a street grid with buildings on its lots, cave walls and other solid ground (round colliders for raiders, optionally flat sides for the car), brush that only the car meets, and a `lay_out_chunk()` hook for everything else. `World.add_collider()` and `remove_collider()` add hard obstacles during play. `design/WORLD_GUIDE.md` is the guide to all of it, including what the world does not do.

First-pass layouts, for the biome briefs to replace: the Plains are open with a straighter path; the Rainforest is thick with plants and brush; Suburban opens on 4 km of Highway strewn with wrecks, then has houses on about half its lots; Urban is a grid of solid blocks; the Subterranean is a mine and the Magma one open cavern (these have sections of their own); Hell is an open basin that narrows to a throat before the Terminus.

### Driving the route

`tools/drive_route.gd` drives the path from an outpost to the next with an unkillable car on autopilot and no raiders, and prints the distance driven and left, the biome, the speed and the obstacles hit for each minute, then the time it took. From Hell's outposts it ends inside the Terminus. It exits 1 if the car makes no headway for 25 s or runs out of time.

`tools/full_run.gd` drives one whole run that way, from the Desert to the lift out of Hell: it parks in each outpost, buys a tier, quits and continues in the second round (once with the game closed and opened again), and kills the final boss outright. Nothing can hurt its car. It buys nothing that changes how the car drives, because the autopilot does not brake for corners and a faster car loses it the path in Suburban.

```
godot --headless --path . --fixed-fps 60 -s res://tools/drive_route.gd -- from=plains_path seed=7
godot --path . --disable-vsync --fixed-fps 60 -s res://tools/drive_route.gd -- from=urban_path skip=6000 minutes=2 shots=/tmp/urban every=10
```

| Argument | Default | Meaning |
| --- | --- | --- |
| `from=ID` | `desert_path` | The outpost to start from: `<biome>_path` or `<biome>_rail` |
| `along=rail` | the path | In the last biome, keep beside the track to the end of the line instead of turning down the path at the junction |
| `seed=N` | `Route.DEFAULT_SEED` | The run's seed |
| `skip=METRES` | 0 | Start that far down the path |
| `minutes=N` | 30 | Give up after this long |
| `raiders=on` | off | Leave the spawner and the War Train running |
| `shots=DIR`, `every=SECONDS` | none, 20 | In a windowed run, save a screenshot to `DIR` this often, named by time, distance left and biome |

With the default seed every drive takes about 13:00: 24.6 km at the car's top speed of 31.8 m/s. `BIOME_SPAN` and the path's wander (`PATH_WAVES`) set that.

`tools/verify_route.gd` checks `Route`'s queries against each other for a round from each of the 15 outposts (the path and the track walk true, the junction and the outposts are where they should be, the Terminus is open) and exits 1 on any failure:

```
godot --headless --path . -s res://tools/verify_route.gd [-- seed=N]
```

## Look

The world is painted and what moves through it is cel-shaded, so the two never read as the same thing.

- **Ground** (`shaders/look/ground_painted.gdshader`): gouache brush strokes anchored to the world, toned by dune height, with shadows laid in as violet pigment rather than darkened sand.
- **Scenery** (`shaders/look/scenery_painted.gdshader`): rocks, plants, outposts, rails and depots keep their model colours under the same brush strokes, with a soft terminator and violet-filled shadows.
- **Movers**: the car, raiders, monsters, the train and pickups keep their flat model colours, lit in two hard tones, with an ink line on every silhouette and fold. `shaders/look/mover_outline.gdshader` draws the line from the depth buffer and is masked by the stencil bit those materials already write for the through-smoke silhouettes, so it costs nothing elsewhere on screen.

`scripts/world_look.gd` builds the three materials and hands them out in `main.gd`.

### HUD

`scripts/hud_look.gd` is what the HUD takes from the world's look, so the two read as one picture:

- **Ink line**: the top readouts are paper-white with an ink outline, and buttons and the recording on an upgrade card are edged in the same ink as the movers.
- **Violet shadow**: buttons, cards, threat tags and panels cast a short hard shadow in the shadow pigment instead of black.
- **Brushed wash**: the dim layer behind the title, level-up, pause and game-over screens is painted on in the ground's brush strokes and leans violet (`shaders/look/hud_backdrop.gdshader`).

### Day, dusk and midnight

The run's clock is also the time of day. `WorldLook.MOODS_BY_RUN_SECONDS` is a list of moods, each pinned to a run time, and the look is blended between the two nearest:

| Run time | Mood |
| --- | --- |
| 0:00 - 9:00 | Day, as above. |
| 12:00 | Golden hour: a low orange sun and long violet shadows. |
| 14:00 | Twilight: the sun is gone and the shadows with it; lamps come on. |
| 17:00 - 27:00 | Dusk: blue moonlight that still shows everything. |
| 30:00 on | Midnight: near black, lit by lamps, fire and smoke. |

A mood sets the sun (colour, strength, height, shadow depth), the ambient light, the haze, the light and shadow pigment the ground is painted with, the fill in scenery shadows, the glow, and how far the lamps are on. Smoke, dust and tyre marks are unshaded, so their shaders multiply by the `look_unlit_tint` shader global instead. Advancing the clock from the pause screen's Debug Menu moves the time of day with it.

`scripts/vehicle_lights.gd` is the lamps. The player's car carries a real spot light, which the painted ground answers with its daytime colours, and a small halo so the car itself stays readable. Raiders get a beam each from `shaders/look/lamp_beam.gdshader` (a box that reads the depth buffer and lights whatever lies inside its cone, so it falls correctly over dunes, scenery and other vehicles) and head and tail glows from `shaders/look/lamp_glow.gdshader`. Camels, worms, scarabs, pods and the train carry no lamps. None of it is drawn or updated while the lamps are off.

### Biomes

#### Biomes define their raiders

Each biome is a `Biome` (`scripts/biomes/<id>.gd`) that declares, in `raiders()`, its wave sheet for minutes 0 to 30 and beyond, a baseline (health, damage, speed, head-count and scrap multipliers that rise biome by biome), enemy variants, creatures and hazards of its own, and a nemesis. `design/BIOME_GUIDE.md` is the how-to and the Desert the worked example. The parts:

- `scripts/enemy_variants.gd`: a variant is a stock kind under a new id with its own name, numbers and look (tint, swapped colours, scale, added parts, glows). Natively drawn vehicles share 8 mesh slots, 6 of them the stock looks, so two vehicle variants with looks of their own can be alive at once; the guide lists what a variant cannot change without native work.
- `scripts/biome_creature.gd`, `scripts/biome_hazard.gd`: enemies steered and drawn by the biome's own script, which weapons and smoke hit like any other, and things in the world that are not enemies.
- `scripts/biome_director.gd`, `scripts/biome_context.gd`: run the biome's enter, update and exit hooks and hand them a context reaching the car, enemies, world, combat, effects, audio and HUD, with calls to hurt, burn, slow, push and hold the car, spawn and warn, and draw rings, lane strips, patches and fire on the ground. `scripts/car_mods.gd` is where hazards ask for grip, top speed, engine force, drag, pushes and tyre heat for a frame.
- **The nemesis**: at 30:00 the nemesis of the biome the car is in arrives with a warning and a health bar (`scripts/boss_bar.gd`), and a tougher copy every 4 minutes after whether or not the earlier ones are dead. Its health and ram damage ignore the clock. A kill drops a scrap jackpot and calls `nemesis_killed(biome_id, tier)` on `main.gd`. A biome with none declared gets a placeholder, a very large purple War Rig. Hell also has a final boss at the end of its path; killing it calls `win_run()`. The Debug Menu's clock row has a "29:50" button to reach midnight.
- **The clock underground**: a biome with `underground = true` shows the round clock itself, in `Biome.show_clock(ctx)`.

`combat.gd` takes scrap the car has left more than 200 m behind out of the pickup pool. The native pool holds 500 pickups and never expires one, and once full it adds every new drop to its first pickup, so a car that kept moving used to stop levelling a few minutes in.

`tools/verify_biome.gd` plays one biome and checks its declarations, that each of its kinds can be spawned and killed, the cap, and the nemesis at 30:00 and 34:00:

```
godot --path . --headless --fixed-fps 60 -s res://tools/verify_biome.gd -- [biome=<id>] [script=<path to a Biome script>]
```

#### The Desert

Biome 1 and every run's first round (`scripts/biomes/desert.gd`, with its parts in `scripts/biomes/desert/`; brief in `design/biomes/desert.md`). It is the old game refitted from circling one spot to a drive east, and the sheet the other biomes play on their own baselines until they declare one.

- **The sheet** is one row a minute for 34 minutes, repeating its last four. The field of raiders rises 3, 9, 16, 22, 26 over the first five minutes and peaks at 66 (it was 170), dipping at 5:00 for the first War Rig and at 12:00 for the first worm; the specialists the quotas keep are counted on top, so about 80 are alive at the peak against a cap of 100. Kinds arrive in turn: buggies at 1:00, the Scrap Hauler at 1:30 (it runs up the path, within 35 degrees of it), bombers at 2:00, molotov bikes and dust devils at 2:30, War Drummers at 3:30, trucks at 4:00, the War Rig at 5:00 and every 180 s, Bike Carriers at 5:30 (6 pods alive at most), interceptors at 7:00, scarab swarms at 9:00, dromedaries at 10:30, sandworms at 12:00 and the Elder Worm at 14:00, alternating with the rig from then on. War parties come every 70 s from a flank; every third is a fire party from 2:30 and another third a pursuit pack of interceptors from astern from 7:00. From 28:30 to 30:00 nothing is announced: an event due then is dropped.
- **What a kill pays rises through the round** (`BiomeDesert.SCRAP_PACE`, through `Biome.scrap_pace`): 0.12 of its kind's scrap at the gate, where the path's own scrap and gates do the levelling, 0.21 at 10:00 and 0.32 from 15:00 on. The census bot kills a small field as fast as the waves refill it, 25 to 350 raiders a minute, so what a kill pays, not the size of the field, is what brings it to the brief's levels, and no flat rate fitted both minute 5 and minute 20. A Scrap Hauler still pays in full (`Biome.full_scrap_kinds`).
- **Four stretches** by metres east of Last Pump, each a scatter table (`DesertGround.lay_out_chunk`): the Apron to 5.3 km (0-1 props a chunk, no ruins in the first 1.3 km), the Boneyard to 12 km (wrecks, tyre stacks and walls, ruins at 0.14 a chunk, extra lying scrap), the Spires to 18.9 km (spires at 1.2-1.9 scale and rocks, no wrecks), and the Fade (rocks thin, shrubs triple). The path is 9 m wide and wanders half as much as elsewhere; it weaves on its own through the Boneyard (about 170 m bends) and the Spires (130 m), 109 m at its tightest.
- **On the path**: a pole with a rag flag and an amber reflector every 96 m on alternate sides (in pairs for the first 600 m), scrap breadcrumbs every 60 m for the first 1.5 km (pairs down the avenue of poles, single pieces after; threes beside the path every 320 m from there on), and 20 drift gates about 1.3 km apart, each moved to the sharpest bend near its place: pylons and rocks 10.5-15 m apart in the Apron, walls and rocks 6.2-9.6 m in the Boneyard, spires and rocks 4.8-7 m in the Spires.
- **Three roadblocks**, at about 7.8, 12.2 and 16.6 km of path, each on the straightest ground near its place: a wall across the path with swept-back wings, wrecks and tyre stacks, a gap of 9, 7 and 5.5 m that is a drift gate (the third between two spires), and two groups of scrap behind. Its crew (trucks and bikes; a drummer from the second; firebikes at the third) is parked asleep and wakes when the car is within 80 m or one of them is hurt.
- **The railhead**: the track begins 4 km in at a buffer stop beside an empty depot, with a dead handcar, sand drifted over the first rails, and a signboard (rail north-east, tyre track east). The first hoard depot is about 3 km up the track and the rest about 4.7 km apart, three or four by seed, none dropped for being near the path (`Biome.depots_certain`); they are worth 1.5, 2, 2.5 and 3 levels. No War Train comes until the car has been to a hoard; the first follows 20 s later and the rest every 75-110 s.
- **Dust devils** (`desert_devils.gd`), 2:30 to 14:00, at most 3: whirlwinds that walk west at 7 m/s. A plain one kicks the car's tail out if it drives through the 2.5 m core (no damage), blinds and staggers bikes, scarabs, pods and middle-weight raiders within 7 m, kills the light ones in its core and spins the others away. One that walks through fresh tyre smoke is charged for 10 s (up to 16): it takes the smoke's colours, grows to 9 m, speeds up, and lays the car's own smoke, mixture and all, as it goes. A charged one does nothing to the car.
- **False Dawn** (`desert_dawn.gd`), the nemesis: a 13 m black war tractor with a sun of lamps on its prow. From 29:30 the world is relit from the west (`WorldLook.relight`): warm ground, and long shadows that always point away from the nearest Dawn. It arrives 180 m astern at 30:00 and stalks 58 m off the car's rear quarter with its beam on the car; raiders in the beam run 28% faster. Every 7 s it locks for 1.4 s, drawing a 6 by 120 m lane through where the car will be when it gets there if the car holds its speed and its turn, fixed for the last half second (red edges), then runs the lane at 64 m/s, crushing raiders in it and shouldering past small scenery; a hit costs 60 health, flat, and throws the car, so the way out is to change course once the lane is fixed. Smoke between it and the car at the moment the lane fixes aims it at where it last saw the car. It takes a fifth of all damage with its disc lit; after a charge that hits nothing it is spent for 2.6 s (full damage), and one that hits a spire, a big rock, the War Train or another Dawn stuns it for 3 s (600 damage, then half as much again as normal). Smoke on it is answered every 14 s by a horn that blows it away and throws a car within 22 m. Copies at 34:00, 38:00 and so on have 1.35 times the health each (45,000 at first), hit harder, lock faster and, from the second, may charge twice running; only one may lock in any 2 s. A kill drops scrap worth 4 levels and 2 repair crates. Near an open outpost's gate it kills its lamps and backs away.
- **The dromedary's bile pool** now burns a car standing in it, for 0.9 of the spit's damage a second, as its entry above says. Pools left by a dead monster are harmless.

`tools/desert_shots.gd` photographs each of these at its own place and hour (a windowed run):

```
godot --path . --display-driver x11 --disable-vsync --fixed-fps 60 -s res://tools/desert_shots.gd -- <out_dir> [size=1792x828] [only=avenue,gate,railhead,devil,block,boneyard,spires,night,dawn]
```

#### The Plains as built

Biome 2 (`scripts/biomes/plains.gd`, with its parts in `scripts/biomes/plains/`; the brief is `design/biomes/plains.md`). Open ground, fast raiders in small numbers, and buffalo herds that supply the crowd.

- **The herds** (`plains/herds.gd`, `PlainsHerds`): a herd is one object with a formation of slots. The 20 to 36 animals nearest the car are real enemies (`plains_buffalo`, `plains_bull`), which weapons hit and which count against the cap of 100; the rest are drawn from the formation. They stand at sites laid 900 to 1,500 m apart along the path and at least 150 m from the railway, two awake at a time: bands of 10 to 16 until 5:00, herds of 28 to 90 after, bedded down from 17:00 and restless from 27:00. A grazing herd goes ALERT for 2 s when shot, rammed, burnt, blasted or bellowed at, then stampedes away from what scared it, with a lane of chevrons drawn ahead of it and a HUD marker.
  - *Head-on*: the first animal the car hits leaves it 55% of its speed (70% with Ram Plow, 80% at its fourth level, 90% for the Juggernaut), and while animals press round it within 5 m the car drags and its engine gives half. A car driven in at 27 m/s is down to 6 m/s inside the herd. Bulls in reach gore for 6 after a 0.7 s wind-up and throw the car sideways.
  - *Smoke*: a stampede reads the tyre smoke ahead of each of five files across its front and swings away from the thick side at up to 0.7 rad/s, so a drift laid across its front turns it. A committed herd (the Crossing, the Night Herd after a Call) does not turn.
  - *Trampling*: raiders under a running herd take damage four times a second and are thrown; `herds.trampled` counts the kills. Raiders are steered natively and do not avoid herds.
  - A herd that loses 40% of its animals in a short time scatters and is gone.
- **Raiders**: the brief's wave sheet (32 rows, looping the last four), baseline health x1.3 and damage x1.15, cap 100 with 20 held back for buffalo. Variants: Outriders (bikes), Bullcatchers (cobalt trucks), Longhorns (interceptors), Striders (a flock of snaking bikes from 8:00) and the Stockade Rig (a boss that drops eight buffalo at 66% and 33% health). Stock firebikes, bombers, drummers and hoarders ride too.
- **Riders** (`plains/riders.gd`): *Drovers* light a standing herd with a flare, ride with it and goad its heading toward the car every 2.5 s; two or more with no standing herd within 260 m have a band of 16 brought in for them, at most every 45 s. *Ropers* (from 9:00) draw abeam, whirl for 0.9 s, then tether the car for 5 s and pull it toward them. Smoke, any damage, a Back Dash, nitro or distance breaks the rope; spinning the car faster than 1.6 rad/s for half a second whips the Roper off its bike.
- **Bulls** (`plains/bulls.gd`): the *Herd Bull* (a boss from 12:00, alternating with the Stockade Rig) gallops to a place ahead of the car, paws for 1.8 s behind a 6 by 90 m lane, charges at 34 m/s for 22 damage and a throw, and stands blown for 3 s. Its bellow stampedes herds within 60 m.
- **The Crossing**: from 12:30, every 150 s, a river of 160 to 240 buffalo crosses the path 350 m ahead after a 7 s warning and a marker. It cannot be turned or scattered; drive round its head or tail, or through it slowly.
- **The nemesis, the Pale Bull** (30:00, and a tougher copy every 4 minutes): 62,000 health (x1.35 a tier), and a hide that gives back 90% of damage except from the flank and rear while it skids after a charge. It stalks ahead of the car, lines up behind a 9 by 170 m lane with a ring where it will stop, charges at 46 m/s (+2 a tier) for 30 and stomps where it stops. Every third cycle it Calls: the Night Herd (30 black bulls with ember eyes, one herd however many Pale Bulls) re-forms ahead out of sight and stampedes deaf to smoke for 6 s, and every other herd within 300 m runs at the car. A stampede driven into its flank costs it 0.4% an animal; two Pale Bulls colliding stun each other for 4 s and lose 12%. While one lives the raider field is 0.6 of the sheet.
- **Scenery** (`plains/scenery.gd`): sparse scatter with four chunks in ten bare, cairns, windpumps with a tank (one in three with scrap), fence lines of breakable panels, kopjes (rings of rock with drift gates between), burrow towns whose mounds cost 2 m/s and a twitch of yaw above 15 m/s, pale hardpan (top speed +6%, grip -12%) and telegraph poles along the railway. *Long Slide*: a drift held for 3 s pays 8% of a perfect gate's experience, and again each second up to 10 s.
- **Sound**: a hoof rumble that rises with the size and nearness of running herds, and a bellow.

Not built: the outposts' side of the brief (another thread), termite mounds, stock crossings and depot stockyards on the railway, the War Train's stock car, trains braking for herds, and the Long Slide counter beside the speed readout (a pop-up shows each payment).

`tools/plains_shots.gd` stages each of these in a windowed run and saves screenshots:

```
godot --path . --display-driver x11 --disable-vsync --fixed-fps 60 -s res://tools/plains_shots.gd -- <out_dir> [only=day_graze,bogged,turned,dusk_bedded,midnight,crossing,drover,roper,herdbull,stockade,flock,palebull,tour,variants] [size=1792x828]
```

`tools/bench.gd ... biome=plains stage=herd` keeps a stampede of 60 on screen for the benchmark.

Kills pay a share of their kind's scrap that `BiomePlains.SCRAP_PACE` sets over the round, so that it levels the car as the Desert does (see the spawn census). A 35-minute census with seed 1234, taken before that was set, had 7 to 55 alive before midnight (herd animals near the car included) and 51% of arrivals ahead, 42% alongside, 7% behind. The bot is out of the Plains before 30:00, so that census meets the Rainforest's nemesis; `census.gd -- 10 1234 1500 biome=plains` starts at 25:00 and meets the Pale Bull and, four minutes later, its tier 2, with the raider field down to 0.6 between them. `drive_route.gd` reaches the Rainforest outpost from `plains_path` in 13:22 and from `plains_rail` in 13:30.

#### Biome looks

`WorldLook.BIOMES` is the look of each biome: desert, plains, rainforest, highway, suburban, urban, subterranean, magma and hell. `WorldLook.show_biome(id)` cross-fades to one. The game follows the car: `WorldLook.follow()` is given `Route.look_blend_at()` each frame, so the look is the biome the car is in and fades across a border with it. The pause screen's Debug Menu has a "Biome look" row to pick one by hand, which holds until the car next crosses into a blend.

This is the look only. What stands where is the world's (see "The world" above); the terrain's shape is the same in every biome, and lava does not burn until a biome makes it.

A biome is three things:

| Part | Where | What it holds |
| --- | --- | --- |
| Ground | `"ground"` in the biome, read by `shaders/look/ground_painted.gdshader` | The palette by height, and how much of each layer to paint. Anything left out is the desert's value from `DESERT_GROUND`. |
| Light | `"light"` in the biome | Outdoors, a tint on the haze and on the dust that vehicles kick up; the time of day does the rest. Underground, a `"cave"` mood that replaces the sky's. |
| Scenery | `scripts/biome_props.gd` | A mesh to draw in place of each natural desert prop (`rockA`, `rockB`, `spire`, `cactus`, `deadTree`, `shrub`, `pebble`). Wrecks, tyres, shacks, towers, walls and pylons are kept everywhere. |

The ground shader paints these layers, each skipped when its amount is zero:

| Layer | Used by | Uniforms |
| --- | --- | --- |
| Grass: fine strokes in patches, over the height palette | Plains (dry straw), rainforest, highway and suburban verges, hell (ash drifts) | `grass_cover`, `grass_light`, `grass_dark`, `grass_patch_metres`, `grass_blade_contrast` |
| Canopy shade: drifting blotches of shadow | Rainforest | `canopy_dapple` |
| Paving: roads with lane lines, a verge or pavement, crossings, and paved lots between the roads | Suburban and urban (a street grid). The Highway's road is the path, painted by the path layer | `paving`, `block_metres`, `cross_streets`, `road_half_width_metres`, `lots_paved` and the rest of the `paving` group |
| Cracks: a web of fissures, dark or glowing, that widens into molten pools in the lowest ground | Plains (dried mud), urban (broken concrete), subterranean, magma, hell | `cracks`, `crack_cell_metres`, `crack_glow`, `crack_lit_reach`, `molten_level` |
| A travelling swell of light in the cracks, a line west of which they go dark, and a round floor of iron plate | Hell (the Beat, midnight, the Terminus); off elsewhere | `crack_wave`, `dark_from_west`, `iron_plate` and the rest of the `iron_plate` group |
| Flecks: small twinkling lights | Subterranean (ore), magma and hell (embers) | `fleck_density`, `fleck_glow` |

Colours cross-fade between two biomes. Layers that carry a layout (a street grid, a crack size) fade out over the first half and back in with the new layout over the second, and the scenery is swapped at the halfway point; `WorldLook` emits `biome_dressed` then. Chunks are dressed with their own biome's meshes as they stream in, so only the Debug Menu's row still swaps meshes at that point (`World.dress_props`). Only the drawn mesh differs between biomes: a prop keeps its desert collider.

Vertex colours with alpha below 1 are self-lit in `shaders/look/scenery_painted.gdshader`: the lower the alpha, the more the surface glows. Street lamps, traffic lights, crystals, lava seams and mushrooms use it (`BiomeProps._self_lit`).

The underground biomes have no sky. Their `"cave"` mood gives a fixed overhead light and keeps the lamps on from the start, and the run's clock only dims it, down to `midnight_dim` of its strength at midnight, while lava and crystals keep their glow. A biome that shows the clock its own way (lamps failing in stages, a blackout) calls `WorldLook.set_cave_light(share, flicker)` each frame from `show_clock()` in place of that straight line, and `clear_cave_light()` when the car leaves.

`tools/look_shots.gd` plays the benchmark's scripted run and saves screenshots at the frames asked for. With `clocks=` or `biomes=` it freezes each of those frames and shoots it once per biome and run time listed:

```
godot --path . --disable-vsync --fixed-fps 60 -s res://tools/look_shots.gd -- <out_dir> size=1792x828 frames=560,1300 clocks=0,720,1020,1800 biomes=desert,urban,hell
```

#### The Subterranean zone

Biome 6, the first underground: Pit Nine, a worked-out mine. Brief: `design/biomes/subterranean.md`. The biome is `scripts/biomes/subterranean.gd` and its parts are in `scripts/biomes/subterranean/`.

- **The mine** (`mine_plan.gd`). `MinePlan` is the plan of the workings for the run's seed: a distance field over the path's own frame, `depth(x, z)`, positive on floor and negative in rock. Along the path it lays districts end to end: single roads 26 m wide, twin districts (the path's 24 m gallery with a side gallery each side behind 22 m pillars, joined by cross-cuts), pillar halls, natural caverns with stalagmite columns, forks round one long pillar, and wavy tubes for the last 1.5 km before Magma. The railway runs in a tunnel of its own with the track by the north wall, an 18 m roadway to the south and, where the path is far enough off, a service gallery behind long pillars. Outposts, depots (steel-roofed bays) and the Landing, where path and track meet, are rooms. Caverns and halls are about 80 to 90 m across so that a wall is always in view of the fixed camera. `tools/mine_plan.gd` prints a seed's plan.
- **The rock** (`mine_rock.gd`). The biome sets `builds_own_walls`, so the world lays no wall cells of its own. `MineRock` builds each chunk's rock from the plan: circle colliders along every face (a 4 m lattice, each as large as it is deep in the rock, which keeps raiders' steering within the native 48-obstacle search), and one mesh by marching squares with flat black tops and painted faces. Faces that look away from the camera are cut down to a 1.2 m lip so they never hide the floor behind them. A self-lit teal ore seam runs along the foot of every face and the crest of every lip: it is what outlines the mine in a blackout. The path alone carries steel arches, green escape chevrons, the cart track and the lamp string.
- **The clock** (`mine_shift.gd`). There is no sky. `MineShift` tells the round by tremors (M1 from 3:00, M2 from the first shock at 9:00, every third an M3 from 17:00, the big one at 27:00), by the lamp string (warm, amber from 9:00, all dead at 14:00 for three seconds of blackout, then one in three back on the blue emergency circuit, and those dying in a wave from 27:00), and by the cave light, which it sets through `WorldLook.set_cave_light()`: 100% to 9:00, 70% at 14:00, 45% through dusk, 25% at midnight. Lamps swing in a tremor and their pools of light slide with them; some fall.
- **The roof** (`rockfall.gd`). `Rockfall` is a hazard any biome can use: `fall(x, z, big)` and the patterns `stitch`, `curtain`, `scatter` and `ring`. Every fall is a black shadow growing inside a white ring with a second ring closing on it, drawn unshaded so it shows in the dark; then the rock lands, for 14 (a rockfall, 3.2 m) or 34 (a roof fall, 7 m) to the car whatever the clock, and five times that times the clock's health scale to raiders. A rockfall leaves rubble (the car loses 30% of its speed scattering it, bikes crash on it); a roof fall leaves a boulder, a hard collider with 120 health against rams and blasts, wherever one can stand without closing a gallery to less than 9 m or blocking the path's running lane. The clock sets how much falls: nothing before 3:00, about 55 a minute after midnight. Explosions 6 m across or more shake more down.
- **Pit props.** About every 180 m of the path there is bad roof: one to three timber props on a black and yellow floor. Knock one out (the car at speed, a heavy raider, a blast, rock) and 1.5 s later a 9 m roof fall lands there, taking the props within 14 m with it. Tremors snap props near the car.
- **Raiders.** Thirteen variants on the stock kinds: Pit Bikes, Tub Buggies (rock does half), Ore Trucks, Shaft Runners (no headlamp), Powder Carts (their blast always brings a roof fall), Ore Grubs (out of a wall face that glows first, immune to rock, eat rubble), Lamp Rigs, Shotfirers (a dromedary whose spit is a charge thrown into the roof: rock lands where bile would), Skip Drops (pods down a borehole in pairs, hatching Pit Bikes), the Ore Runner, runaway carts (down the cart track with a shock from 9:45), and the Crusher Rig and Seam Eater as bosses. Raiders are placed along the galleries out of sight (`place_spawn`), and a pack arrives as a file, nose to tail.
- **The Knocker** (`knocker.gd`). The nemesis travels inside the rock, shown as glowing cracks on the wall. It lunges across the gallery ahead of the car along a warned lane, knocks three times and brings a rock pattern down, and where there is room rises through the floor and hammers rings of rockfalls outward. Its bands take damage only while it is on the floor, and what one band takes every band on the floor takes. A roof fall landed on it takes 8% of its health and stuns it for 3 s with the bands open for double.

#### The Magma zone

Biome 7, the second underground: abandoned deep works flooding with lava. Brief: `design/biomes/magma.md`. The biome is `scripts/biomes/magma.gd` and its parts are in `scripts/biomes/magma/`.

- **The lava** (`lava.gd`). `Lava` says where the lava is and how high; nothing is placed. A point's `depth(x, z)` is its height above the level there: under 0 is open lava, under 0.35 m skin, under 0.95 m hot ground, above that cool rock. The level goes by the clock with a 40-second breath on top. Two things keep ground dry whatever the level: distance to what must never be covered (9 m either side of the path and the track, the ground between them where they run within 72 m of each other, pump pads, outposts, the junction and depots), and a crust along the ridge lines of the hills that joins the islands up. Both are kept as distances at the terrain's own 4 m vertices, and the ground shader gets the same numbers with each vertex (`World.ground_field`, `CUSTOM0`), so the painted shore and the one that burns the car are one line. Noise shapes the inside of a band, never its edge. `tools/magma_shots.gd` with `dots=on` lays the game's answer over the picture.
- **The Cold Road** is the path: a 14 m deck of frozen slag, dry all round long. Its deck, the pump pads every 600 m or so and the depot aprons are cold ground, where tyres cool twice as fast and cannot pass 1.5 heat. The last pump before Hell is dead and the road east of it is only half as cold. **Gauge towers** carry six lamps: one is lit from the start and one more at 9:00, 14:00, 17:00, 27:00 and 30:00, the next one flickering for its last minute. Each of those times is a **surge**: a rumble, `LAVA RISING`, a breath at double height, every fumarole at once.
- **What lava does** (`lava_tide.gd`). To the car: 16 health a second whatever the clock, 0.6 of its top speed and grip, and hot tyres. Skin holds anything light moving at 12 m/s or more. To raiders: light ones lose 60% of their health a second, middling ones 30%, heavy ones wade slowly and unharmed behind a bow wave; one that dies in it sinks and pays nothing, and scrap on it melts in 3 seconds. Raiders steer straight at the car, so a lake between it and the pack thins the light ones and strings out the rest. New raiders are placed where no more than 25 m of lava lies between them and the car, or on the road, so a wave is never drowned on arrival.
- **Cooked tyres.** Hot ground warms the rear tyres, soaks them faster in a slide and raises what they can hold from 1.8 to 2.4 (or whatever the car's own ceiling is, plus 0.6). Past the car's own ceiling they are cooked: up to 40% more smoke, and it is alight, so raiders in it burn. They glow, the rear steps out, a whistle rises, and 1.5 seconds at the top blows them: 10 damage and 3 seconds without smoke. The banks of the road and the railway are hot wherever lava stands at their foot.
- **Smoke, shock and oil** (`lava_smokes.gd`). Frost smoke freezes a 3.2 m crust on lava, skin or slag that carries the car for 6 seconds; it is laid at the rear wheels, so a car sliding out over a lake stays on its own ice and one driving straight does not. On hot ground it flashes to steam instead, for half as much again as elsewhere. Ember smoke over heat burns. A jolt within 3 m of lava runs on through it to six more raiders within 18 m. Oil on hot ground lights itself after 1.5 seconds, on lava at once. A Toxic coat goes off all at once when its wearer enters lava. Explosions break skin.
- **Light.** `LIGHT` in `magma.gd` is the round's lighting by the clock: pale floods overhead that fail stage by stage while the lava takes over, so midnight is glare and not dark.
- **Raiders** (`slaggers.gd`). Fifteen variants, the Slaggers, on plate that fire hurts 0.6 as much: Cinder Bikes, Clinkers (their wreck stays red hot), Slag Haulers, Kiln Runners, Slag Slingers and Cinderbacks (slag puddles where others leave petrol or bile), Blast Kilns (heat primes them, and they leave a ring of slag), Ingot Runners (flee across lava), Bellows Rigs (their beat stokes the pack and keeps it from burning), Crucible Carriers, Ash Skitters, Magma Eels (surface only through lava or skin, and leave a furrow of slag; frost over their hole stops them), and the Foundry Rig and Old Eel as bosses.
- **The Skimmer** (`skimmer.gd`), from 9:00: a skiff that never leaves the lava. It aims for 0.9 seconds down a bright line, harpoons the car and backs away, pulling at 7 m/s². A back dash, 34 m of line, smoke on the skiff, Saw Blades through the cable or killing it breaks the hold. On a frost crust it is beached and takes double damage.
- **Motherlode** (`motherlode.gd`), the nemesis: a serpent that lives under the lava, shielded, and whose breathing is the tide. It arrives on the longest ebb of the round. Then every 40 seconds: it circles and lobs slag, sends a **swell** 60 m wide over the land (cold ground stops it), or **lunges** across the road at a car that has sat on cold ground; the lake draws back under a ring where it will come up; it surfaces and **inhales** for 5 seconds with its gills open, which pulls in the car, raiders and smoke, and smoke at its mouth does three times its damage; then it **exhales** down a warned cone. It can be hurt only while it is up or lying stunned after a lunge. Frost under its head pins it up for 3 seconds more. Every copy keeps the same breath, comes up at least 60 degrees round from the last, and brings eels from the third on.
- **The railway.** The War Train is the **Ladle Train** (`ladle_train.gd`): its tank cars carry open slag, its throwers' pots and its shells leave puddles, a broken tank band tips a 10 m flood on the car's side after a second's warning, and Frost smoke on the ladle leaves its throwers empty-handed for 6 seconds. Depots have a casting floor, a gauge tower and coolant drums.
- **Also in the ground** (`magma_works.gd`): pump houses, coolant drums that burst into Frost smoke, fumaroles that wake as the shore reaches them, ore tubs, kiln huts, broken coolant pipes.

A 35-minute census over three seeds (`tools/census.gd -- 35 <seed> biome=magma`, seeds 1234, 77 and 42) puts the bot at level 10 to 13 at 5:00, 16 to 22 at 10:00, 23 to 31 at 15:00, 34 to 39 at 20:00 and 44 to 52 at 30:00. About 30 raiders are alive at 5:00, 50 from 10:00 and 45 to 70 from 20:00, under the cap of 100. The curve is steep in the scrap: a fifth more on the `scrap` baseline took the same bots past level 60. The bot does not know about lava, so what the lava costs it (about 4,000 health a round, a fortieth of all it loses) is what a car that ignores the shore pays. `tools/bench.gd` with 100 raiders and bursts of 50 runs a little faster than the Desert on the CPU at 20:00 and at 30:00, and about 5% slower on the GPU.

**Not built**, or changed from the brief: the Cold Road and the embankment are painted by the ground shader and not separate ribbons; the rails do not glow; there is no tipple at the junction; Magma Eels travel unseen between holes; Frost smoke on hot ground flashes four times a second at most, so some of it still chills a raider; sounds are the existing ones, with no lava loop of their own. A Slag Hauler and the other heavies cannot be hurt by lava at all.

`tools/magma_shots.gd` stages all of this for windowed screenshots: `only=clock` is the lava and the light at six times from one spot; `cook`, `lake`, `cut`, `frost`, `steam`, `ember`, `arc`, `skimmer`, `mother`, `lunge`, `pad`, `rail`, `junction`, `depot`, `gate`, `ladle` and `parade` are the rest.

```
godot --path . --display-driver x11 --disable-vsync --fixed-fps 60 -s res://tools/magma_shots.gd -- <out_dir> only=clock,cook at=2600
```

#### Hell

Biome 8, the last underground and the end of a run: the basin everything that dies on the surface sinks to. Brief: `design/biomes/hell.md`. The biome is `scripts/biomes/hell.gd` and its parts are in `scripts/biomes/hell/`.

- **The Beat** (`beat.gd`) is the clock. The Prime Mover's stroke comes through the floor: a swell of light runs through the cracks from east to west at 300 m/s, with a thud. It comes every 6 s at the start, 4.5 s at 12:00, 3.5 s at 14:00 and 2.5 s from 17:00. The cracks go from crimson to orange-gold at 12:00, back at the First Misfire at 14:00 (a stroke skipped, a backfire, every crack black for 1.2 s), and dull under pale ash from 17:00. From 27:00 the strokes stumble in pairs and the light flickers; at 30:00 a dark edge overtakes the car from the west, there are four seconds of silence, and the Beat goes on unseen. From 14:00 some strokes misfire, never one the Flues fire on.
- **The Slag Road** (`slag_road.gd`) is the path: 12 m of black slag that no crack or ash covers, with a breakable lantern every 90 m. By distance from the border: the Cooling Shelf, the Boneyard from 3 km (rib rows, bone piles), the Wrecking Floor from 9 km (walls of crushed cars, in lanes), the Throat from 15 km (slag banks closing from 240 m apart to 70), the Terminus. From 14:00 ash loosens the tyres everywhere but on the road and the plate, by 15% at 27:00. Sump pools of burning oil lie in the lowest ground (the Magma's `LavaTide`, at a level that never moves).
- **Raiders** (`clinkers.gd`), the clinkers, black with lit seams: Cinder Bikes and Slag Buggies (a wreck burns for 2.5 s), Furnace Trucks, Backfires (interceptors that pop blue and then burn nitro in a straight line, leaving fire), Slag Bombers, Torch Bikes, Piston Drummers, Mould Carriers and Casting Moulds, Bone Camels (burning pitch), Slag Worms, Ash Beetles, Scrap Haulers, and the Hearth Rig and Elder Slag Worm as bosses.
- **Pall** (`pall.gd`) is the enemy's own smoke, and the **Stoker** (`stoker.gd`, from 1:30) is the black car with a smokestack that lays it in a ring round the car. It burns the car and nobody else. Tyre smoke eats it, and shields a car that stands in some. Fire runs along it, burns everything in it and backfires a Stoker still laying. A field raider's wreck that stops in black Pall gets up again after 2 s, ash-white and worth nothing, unless the Pall is cleared or lit first. One pool of 220 segments serves everything that lays it.
- **Flues** (`flues.gd`) are iron grates that throw a column of flame on every second stroke. They heat from dull red to white over the stroke before and flash for the last half second. They burn the car, raiders and Pall alike. Singles stand beside the road; from 3.2 km rows lie across it and fire from one end to the other, the other way round each time, so the way through is behind the flame. Each hoard depot is ringed by four, in alternating pairs.
- **Echoes** (`echoes.gd`): every 150 s from 10:00, one at a time, something from an earlier biome comes back. The Bone Herd is 16 of the Plains' buffalo as skeletons, stampeding across the car's way a quarter faster; the Thorns, from 17:00, are two (four from 22:00) of the Rainforest's walking trees, burnt, with the fire still in them. Every misfire of the Beat shakes three to five of the Subterranean's rocks loose round the car. None come within 900 m of the Terminus.
- **The railway**: the rails are white-hot threads. The War Train is the **Hearse Train** (`hearse_train.gd`), always six cars, every 45 to 70 s, with half as much again on its crew and a third on its bands. Its Stack car vents Pall for 5 s of every 14 in a curtain 9 m off both flanks, which also blinds the crew behind it. Break the Wreck flat's band and four crushed cars roll off on the car's side with 12 scrap. No train sets out within 2 km of the Terminus, and one still running at 1.5 km leaves. The last stretch is the Sidings: dead trains to thread between.
- **The Forerunners** (`forerunner.gd`), the nemesis, from 30:00: the drivers who came before, in the player's own car burnt black. One orbits, laying Pall, breaks away, draws its lane with its headlamps and comes down it on nitro. It bleaches in thick tyre smoke (2 s of it), and then flees with its guard down; its own Pall, lit, stalls it; a pass that ends in something solid stuns it; sitting on its tail earns a back dash. The first has a spiral gun, the second mines as well, the third rockets, the fourth a net. Its 92,000 health does not grow with the clock, and each copy has 30% more.
- **The Prime Mover** (`prime_mover.gd`, `prime_mover_art.gd`), the final boss, in the **Terminus** (`terminus.gd`): a locomotive the size of a house on the turntable of a walled pit 180 m across, reached by the path or by the railway. The gate drops behind the car. Nothing hurts the engine while it runs. **Choke it, then break it**: tyre smoke laid close round it is drawn into its four intake bells, which glow pale as they drink; when the gauge under its health bar is full it stalls for 7 to 8 s, its bands glow and open, and rams and weapons break them. All of a phase's bands broken, it vents (a ring to be clear of) and starts the next phase.
  1. On the turntable: a breath of fire down a 1.3 s warned cone, a crew that throws, stomps on every Beat round a car that sits still.
  2. Under load: the Flue rings of the floor fire on the Beat, and stalls open to roll out Moulds, which can be smashed before they hatch.
  3. Runaway: it charges along the through-track down a warned lane and halts beside the car, so smoke belongs along the rails. The last band is the flywheel.

  Broken, it comes apart, daylight falls down the shaft where it stood, and parking in the light rides the lift out: `win_run()`. The Beat follows the fight inside the pit. If midnight comes the light goes and the Forerunner joins by a stall.

  Behind it is one shielded `Enemy` kept out of reach outside the wall, which is moved into whichever band is open and nearest during a stall; what it loses comes off that band.

`tools/hell_shots.gd` takes screenshots of all of this by name (`only=boss,ghost,echo`). `tools/hell_fight.gd` fights the Prime Mover through the game's own systems: it holds a drift round the block, runs at the open bands and parks in the light, and touches nothing directly. It never dodges and the car cannot die, so the damage it reports is far more than a player should take. A level 32 car arriving at 21:40 by the path wins in 7:27, a level 36 car in 8:00 with midnight falling during the fight, and a level 20 car arriving at 11:40 by the railway in 17:52: a weak car can win, slowly.

Four 35-minute censuses (`tools/census.gd -- 35 <seed> biome=hell`, seeds 42, 3, 11 and 7) had about 30 raiders alive at 5:00, 45 to 50 at 10:00 and 50 to 65 from 15:00, 46% of arrivals ahead, 40% alongside and 14% behind, and a Forerunner at 30:00 and at 34:00 on every seed. They levelled the bot to 10, 18, 24 and 30 at 5, 10, 15 and 20 minutes on average; four more with kills paying 2 to 8% more, to 12, 21, 29 and 36. `SCRAP` and `SCRAP_PACE` are set half way between the two, which has not been measured itself. `tools/drive_route.gd` reaches the Terminus from `hell_path` in about 12:55 and from `hell_rail` with `along=rail` in 12:53.

Hell is heavier to draw than the biomes it was compared with. With 100 raiders (`tools/bench.gd ... enemies=100`, `biome=hell`) a frozen frame costs the GPU about 10.3 ms where the Desert's costs 6.5 and the Magma's 8.1 on the same machine; the ground's cracks and ash are about 2 ms of that. On the CPU, headless, a frame is 8.8 ms against the Desert's 5.5 to 7.3. `stage=pall`, `flues`, `ghosts` and `boss` cost about the same as the plain field.

**Not built**, or changed from the brief: raiders have the framework's health and speed for the last biome (1.84 and 1.28) in place of the brief's 1.6 and 1.0, with the brief's 1.5 damage; a Forerunner has 92,000 health and not 4,600, which a midnight car would take off in seconds; the third phase has a smaller gauge than the second, because the engine is out of the smoke half the time; rekindled trucks and Backfires keep their black paint and only glow white, to stay within the eight vehicle looks the field can draw at once; there are at most six Forerunners, and a seventh strengthens the oldest. There is no music of its own.

#### The Rainforest

Biome 3 is `scripts/biomes/rainforest.gd`, with its larger parts in `scripts/biomes/rainforest/`. `design/biomes/rainforest.md` is the brief; this is what is built.

**The ground.** `forest_cover.gd` is a cover map: one byte for each 4 m cell of a chunk, built as the chunk streams in and kept for the round. The classes are path, verge, glade, open forest, thicket, railway cutting, game trail and logging camp. Thicket and glades come from two noise fields of their own (35% and 20% of the floor), so open forest is what lies between them. The map places the plants, slows the raiders, shelters the smoke and tells a Rootwalker where it may stand.

- The path is 9 m wide, bare, with a painted marker post every 40 m and glowing foxfire every 25 m so that it can be followed at midnight. Its verges carry almost nothing for 10 m either side.
- Open forest is scattered bushes and trees with gaps to drive through; thicket is a solid dark mass of bushes. Bushes are brush (section 5 of `design/WORLD_GUIDE.md`): each one the car ploughs through is shredded, takes 7.5% of its speed (half with the Ram Plow), tugs its nose aside, and leaves a stub and a burst of leaves, so the lane the car cut stays open behind it.
- Canopy trees are rooted: fast enough the car tears one out, slower it bounces off. Giant trees are solid. Tree crowns between the camera and the car are thinned (`World.set_cutaway`), so the car is never hidden.
- Game trails are straight shortcuts, 4 m wide and clear of brush, across those bends of the path that swing at least 13 m off the straight line; they are uncommon. Logging camps stand every 1.5 km, 60 to 170 m off the path at the end of a spur: a shack, log piles, stumps and lying scrap. Eight roadblocks of two log piles cross the path, with a gap between them that pays as a drift gate; from 5:00 a Log Truck may wait behind one. The last 1.5 km before Suburban is logged out: stumps and no thicket.
- The railway runs in a cutting 28 m wide, clear of plants, with stumps along its edges.

Measured with `tools/rainforest_speed.gd` (the scripted driver holding a line 45 to 60 m off the path, seed 1234) the car holds about 31.5 m/s on the path, 30 in the cutting, 29 to 31 across a glade, 24 in open forest and 18 to 19 in thicket.

What a kill pays is set over the round by `BiomeRainforest.SCRAP_PACE`, so that it levels the car as the Desert does (see the spawn census). This biome swings most from seed to seed: at 20:00 the bot was level 25, 37 and 44 on three of them. Averaged over a minute, at most 73 to 82 raiders are alive in the first 21 minutes, but a weak car can let the field fill to the cap of 100. The benchmark with `biome=rainforest enemies=100 blasts=50` averages 6.6 ms a frame where the Desert's averages 5.8 ms on the same machine at the same moment; a chunk takes about 2 ms to build against the Desert's 0.5 ms.

**Smoke** lasts half as long again under thicket and a quarter longer in open forest, and spreads more slowly there (`smoke_cover`).

**Raiders.** The sheet is the brief's. Variants: Trail Bikes, Swamp Buggies (with a snorkel), Log Trucks (a wrecked one spills three logs that block the way for 25 s), Burn Crews (leave fire where they die), Tappers (lob latex pots that land as a pool the car bogs down in), Toads (keep their distance), Peccaries (the stampede) and the Feller (a yellow rig that mows brush as it comes). Road kinds lose up to half their speed in thicket and forest kinds little (`COVER_FACTOR`), which is what makes the forest a place to lose a pack and the path a place to be caught.

**Rootwalkers** (`rootwalker.gd`) are trees that walk. One stands on the verge at 11:00 and they are part of the quota from 12:00; groves of 4 to 7 stand ahead on both verges from 14:00, with one in the path itself from 20:00. Asleep, one is drawn with the scenery's own material and takes a quarter damage; its eyes open within 45 m and it shivers when smoke reaches it. It wakes when the car comes within 18 m, when it is hurt, or 25 s after its eyes opened, and wakes its neighbours within 40 m. Awake it stalks the car on its roots, lashes in a wedge shown on the ground before it lands (22 damage and a sideways kick), sends a root under the ground that locks onto a ring and holds the car for 1.2 s unless nitro breaks it, and stamps smoke off itself. Dead, it falls as a log across the ground. The Grandfather is the giant of the boss event from 14:00. `Rootwalker.walker()` and `Rootwalker.grandfather()` are written so that another biome can field them.

**The Old Banyan** (`banyan.gd`) arrives at 30:00, 90 m ahead on the path: a Heart inside five trunks that the car cannot pass through. Brush regrows within 70 m of Her on every kind of ground, so the car is slowed wherever it drives. She breathes out to clear smoke (Her figs dim 1.5 s before), drops a cage of pillars round the car with gaps to escape through and slams what stays inside, sends runs of thorns along the ground, lobs figs that burst into pools of sap, heals when left alone, and sinks to come up ahead of a car that runs. Copies at 34:00 and every four minutes after have narrower gaps, faster breath and a second set of thorns.

**Events.** War parties on the path, the Grandfather and the Feller as bosses, hoarders on the path and peccary stampedes in a column down it.

**Not built**, or changed from the brief: the Downpour (cut from the brief's scope); the cage's gaps do not pay as drift gates; weapon-specific damage rules for trees (fire, saws, lightning); breaking a root's hold by reversing; the train's sight by cover; a redressed depot; mist and new sounds. Brush is one prop for the whole biome, shredded by the framework rather than torn out by its roots, and streams with its chunk.

`tools/rainforest_speed.gd` measures the speed each cover holds the car to, and `tools/rainforest_shots.gd` stages a Rootwalker, a grove, the Banyan, smoke under the trees or a time of day for screenshots:

```
OFFSET=45 godot --path . --headless --fixed-fps 60 -s res://tools/rainforest_speed.gd -- from=rainforest_path skip=1500 minutes=5
SCENE=banyan godot --path . --display-driver x11 --disable-vsync --fixed-fps 60 -s res://tools/rainforest_shots.gd -- from=rainforest_path minutes=1 shots=<dir> every=5
```

#### The Suburban zone

Biome 4 (`scripts/biomes/suburban.gd`, with its parts in `scripts/biomes/suburban/`; the brief is `design/biomes/suburban.md`). It opens on the Highway: 5 km where wreckage arrives at speed, then streets that turn the car through right angles.

- **The plan** (`plan.gd`, `SuburbPlan`) is arithmetic in metres east (`bx`) and north (`bz`) of `suburban_path`, asked by the layout, the raiders, the smoke and the shaders' grid origin alike. The Highway runs to 5,050 (six lanes, 12.6 m either side); the exit, ramp and Strip to 6,400; then blocks of 112 by 84 m to 21,600, in three districts (Outer Estates, Tract, Inner Ring) with their own mix of houses, shells, ruins, garages and open gaps. Each block has two rows of six lots, front lawns, back yards and an alley between.
- **The Parkway** is the path: a staircase of right-angle corners through that grid (`Biome.path_offset_at` with `shapes_path`). Each corner is told by an arrow painted on the road 74 and 34 m before it and by chevron boards that lean toward the camera, and the lots outside and inside it are kept clear. Buildings south of a street are set back so that the fixed camera always sees the car; in a yard, where a roof can come between, a cutaway opens (`World.set_cutaway`).
- **The Highway**: pile-ups with a lane left through, jack-knifed trailers, strays, the Toll Plaza at 2.6 km (each booth lane is a drift gate, scrap in the narrow ones) and the Fallen Span at 5.2 km, where the exit leaves.
- **Smoke in streets**: `SuburbPlan.shelter()` is a quarter on the Parkway, half in a street, and whole in an alley, a gap between two houses, a garage drive or a checkpoint. At whole, smoke lasts 1.8 times as long, spreads 30% less and is flung half as far (`BiomeSuburban.smoke_cover`).
- **The Watch** (`watch.gd`): a 35-row sheet, eight looks of their own built with the `"model"` key (Paperboy, Station Wagon, Pickup, Cruiser, Griller, Propane Runner, Jingle Van, Removal Van), and the Parcel Van. Parties every 65 s are side-street ambushes: the pack waits down the next avenue and comes when the car is 85 m short of the junction (`streets.gd`). Bin Day rolls 12 to 18 wheelie bins through a junction every 80 s from 9:00 (`bins.gd`); the Garden Mortar lobs paint tins over the roofs from the next street (`mortar.gd`); the Clubhouse, every 165 s from 5:00, is a motorhome that parks broadside across the road and lets six Paperboys out (`clubhouse.gd`). At 17:00 the Night Watch comes on: Cruisers, and one more bottle at each checkpoint. Raiders arrive by road.
- **The Hedgehopper** (`hopper.gd`) shadows the car behind the houses, sets itself at the next gap, revs for a moment with a lane drawn across the street, and lunges out of it to shove the car sideways. Smoke in the gap balks it.
- **Checkpoints** (`checkpoint.gd`, `RoadCheckpoint`) about every seven blocks: a barricade with a weak gate at one side, a crew with bottles, from 9:00 a siren that calls three more, and scrap behind. **Garage ambushes** (`ambush_door.gd`, `AmbushDoor`) from 7:00: a door rattles for 3 s as the car nears, and can be broken before it opens. Both are written for other biomes to use: "Borrowing from another biome" in `design/BIOME_GUIDE.md`.
- **The railway** (`railway.gd`): crossing lamps flash and a bell rings while a train is within 300 m, the War Train sets four Paperboys down at a crossing near the car (every 20 s at most, once a crossing), and depots are commuter halts. Parkway Halt, the junction, is at 4.6 km.
- **After dark** (`lights_out.gd`): lit windows and the odd working lamp from 14:00, which go out a block at a time from the east between 27:00 and midnight.
- **The Groundskeeper** (`groundskeeper.gd`), the nemesis: a 10.5 m mower whose deck and wings fill a street (13.6 m). It keeps to the roads at 27 m/s, 11 through corners, and takes three points (up to 4.5 s) to turn round; left behind, it comes round again 300 m ahead. The deck costs the car 70 and throws it, and kills raiders for no scrap. Its hood draws in smoke within 22 m, and the car within 14 m ahead of it. Every 5 s it lobs a bale at where the car is going (35 within 4 m), and its stack backfires at a car that sits behind it. **It can only be hurt at the engine at its tail**, and then takes 15% unless it is jammed. Wrecks that have been knocked loose, its own bales, checkpoints, Pickups and vans jam it: each is a bite, a Propane Runner is two, a reel glows for each, and three stop it for 8 s with the cowl up. A parked wreck it only noses onto the lawn. It has 110,000 health, 1.35 times more each copy: a car with every upgrade does about 20,000 in one clean jam, a mid-game one about a hundred. The second copy (34:00) makes for the junction the car will reach next and throws bales in threes; the third for the far end of the stretch, with a longer intake and 6 s jams; later ones repeat the three, faster.

Not built: fuel spills that burn, court cul-de-sacs, the copy that leaves the roads, the railway fence that breaks the War Train's contact, and the mortar's rule about roofs.

`tools/suburban_shots.gd` stages the corners, a Hedgehopper, a checkpoint, a garage ambush, smoke in a street and the Groundskeeper (its header lists the scenes).

Measured with `tools/census.gd` over 35 minutes, the mean of seeds 2, 3, 77 and 1234: level 12 at 5:00, 18.5 at 10:00, 25 at 15:00, 31 at 20:00 (25 to 34) and 45 at 30:00 (42 to 48); arrivals 29-36% ahead, 49-52% alongside, 15-19% behind; the Groundskeeper at 29:52 and its second copy at 33:52 on all four. `tools/drive_route.gd` with raiders on goes from `suburban_path` to `urban_path` in 15:30 at 26.4 m/s with 22 hits, and from `suburban_rail` in 16:23 at 26.2 m/s with 46. `tools/bench.gd` with 100 raiders, two runs of each back to back: 9.8 and 8.9 ms a frame against the Desert's 9.4 and 8.1, 95th percentile 10.9 and 10.3 against 10.5 and 9.3. One Back Dash clears any filled gap between houses: of 324 tried nose-in across the three districts, the shortest got 6 m back and half got 25 m.

#### The Urban zone

Biome 5 (`scripts/biomes/urban.gd`, with its parts in `scripts/biomes/urban/`; the brief is `design/biomes/urban.md`), the last on the surface. There is a wall on both sides of every street, so the car cannot go round anything: it chooses a street, a lane and a gap.

- **The plan** (`plan.gd`, `UrbanPlan`) is arithmetic in metres east (`bx`) and north (`bz`) of the railway's line, asked by the layout, the raiders, the smoke, the ground shader and the tests alike. Avenues run east every 96 m (30 m wall to wall, 20 of it road), cross streets north every 128 m (21 m, 15 of it road), from 100 m in to the Institute's blast wall at 22,000. A block is solid (more than half of them), split by an 8 m alley, a square, a car park or collapsed. Junctions have 6 m corners, 18 m where the path turns, and one in eight is a circus with an island. `UrbanPlan.push_out()` holds the car off the true flat walls; raiders steer by circles laid inside them.
- **Never boxed in**: a closed street is filled wall to wall at both mouths, two closures never share a junction, and nothing closes the path, the Tramway or a street beside a square. Each stretch has a clear lane 6.5 m wide through its wrecks (`Street.lane`), which nothing is laid in. A row of a jam is one solid bar to the car (`Street.bumpers`), so that it cannot be shot in between four parked cars and held there.
- **The streets' programs**: clear, scatter, slalom, jam, pile-up and chicane, in shares by district (the Fringe to 4 km, Midtown to 12, the Jam to 18, the Institute Quarter). Only pairs meant as one make a drift gate.
- **Reading the way**: a sand ribbon along the clear line, arrows on the road before each turn and boards at it, and from 12:30 the street lamps, which are lit only along the path (`lights.gd`). Block roofs carry numbers. A block south of the car thins where it would hide it (`World.set_cutaway`).
- **Smoke** in a street lasts longer, spreads to the walls and is not flung far; in a square it is ordinary (`BiomeUrban.smoke_cover`). A donut in a street fills it from wall to wall in a few seconds.
- **The Tollmen** (`tollmen.gd`): Couriers, Cabs, Dustcarts, Cruisers, Torches and the Express, on their own wave sheet, with Pincers from both ends of the street, Pursuits, and the Armoured Van (`van.gd`), which flees by street. They arrive down the car's own streets (`lanes.gd`: about 40% ahead, 45% out of side streets, 15% behind), and one that has lost the car for 4 s is put back on a street that leads to it. The **Sweeper** (`sweeper.gd`) blows a hole in the smoke for the file behind it and is hurt twice over by smoke at its back. The **Tar Wagon** (`tar_wagon.gd`, from 12:00) leaves pools that drag and burn for 7 s. From 12:00 the **Culvert Worm** comes up only at grates, which steam as it passes under them, **the Trunk** only at the covers in the middle of junctions, and rats run the streets in a tide (`sewer.gd`).
- **Shutters and roadblocks** (`tolls.gd`): every 80 s from 3:20 two to four shutters rattle in the wall ahead for 4 s and let Couriers (from 10:00 Cabs too) out; they are Suburban's `AmbushDoor`. Every 110 s from 4:00 the street ahead is closed just past the next junction but one (`roadblock.gd`, built on `RoadCheckpoint`): concrete and a bus from wall to wall, and a 7 m gap marked with a yellow X and closed by two dead cars that the car shoulders aside. Flares burn on the corners of the junction before it, both of whose side arms are always open. Two more shutters open in front of it, a chest of scrap lies behind, and from 14:00 a Longshot stands behind the gap.
- **The Longshot** (`longshot.gd`, from 7:30) parks at the end of the car's street. A thin red line follows the car for 1.5 s, widens and stops for 0.6 s, and is then fired down: 24 damage to the car, 400 to any raider in it. Hard wrecks stop the slug, and the line is only drawn as far as it reaches; smoke on the line loses it the car.
- **The Tramway** (`tramway.gd`): the railway runs dead straight down an avenue of its own, 44 m wide, with squares for its stations. Crossing bells and lamps go for 3 s before a train is on them. The War Train's crew cannot shoot through buildings; when none of them can see the car its gun fires instead, into the nearest street. The junction depot is at 5.4 km.
- **Curfew** (`curfew.gd`), the nemesis: a gunship that ignores the walls, always marked on the ground by its light and a dashed ring. High up it takes 15% from weapons and nothing from smoke. Its light holding the car for 1.2 s brings a strafing run down the street, two lanes painted for 0.9 s; every 22 s it drops four rockets in a row that leave rubble with an 8 m gap; every 40 s it calls eight Cruisers. A car hidden in thick smoke for 2.5 s brings it down to look: it hovers low for 7 s, takes full damage, and blows the smoke away with its rotor. Smoke under it that outlasts the wash chokes it (a breath of 6 in one hover), and it drops onto the street for 6 s, taking three times the damage and more from each ram. It has 180,000 health, 1.3 times it for the second copy (34:00: three lanes, six rockets, a breath of 7.5) and so on; the third has a second light and strafes both streets of a junction at once. Its own damage does not grow with the clock. It leaves a car that parks at an open outpost.

Not built: raiders that use the alleys as a lane of their own (they follow the car into one), a van that drives into a shutter when its time is up (it leaves as the Scrap Hauler does), and the rule that the War Train only comes while the car is within a block of the Tramway.

`tools/urban_shots.gd` stages every place and set piece, and a whole fight with Curfew (its header lists the scenes; `BUILD=best PLACE=circus SCENE=fight`).

Measured with `tools/census.gd` over 35 minutes, the mean of seeds 1 to 4: level 11 at 5:00, 18 at 10:00, 24 at 15:00, 32 at 20:00 (26 to 37) and 43 at 30:00 (34 to 48); about 23 raiders alive at 5:00, 45 at 10:00, 62 at 20:00 and 53 at 30:00; arrivals 36-40% ahead, 45-47% alongside, 14-17% behind; Curfew at 29:52 and its second copy at 33:52 on all four. With the raiders off `tools/drive_route.gd` goes from `urban_path` to `subterranean_path` in 17:37 at 27.1 m/s with 170 knocks and 6 Back Dashes, and from `urban_rail` in 16:01 at 26.8 m/s with 151 and 6. With `raiders=on` its car, which never gets an upgrade, is mobbed in the open street at about 19:00, some 2.7 km short of the end, from either outpost. `tools/bench.gd` with 100 raiders and bursts of 50, three runs of each back to back: 3.2, 3.9 and 3.8 ms a frame against the Desert's 3.4, 4.2 and 4.2, 95th percentile 4.1 to 4.9 against 4.8 to 5.7. A chunk takes 6 ms to build against the Desert's 4 and Suburban's 4.7. A staged fight in a circus by a car with every slot filled (`BUILD=best`), which hides, circles and lays smoke and never rams, brings Curfew down in 219 s over 5 stalls and loses 6,600 health doing it; one with only its smoke raised and few weapons takes 35,000 to 79,000 of the 180,000 in five minutes and does not.

## Controls

### iPhone (Gyro + Touch)
- **Tilt phone** (Gyro Steer, toggled in the pause menu, off by default) — tilt works like the drift bar laid along the phone's roll (48° = full width): light tilt steers (full steer ~27°), past ~23° the handbrake ramps in to drift, and ~45° is the tightest drift (drift lock). The view counter-rotates by 85% of the tilt; it recentres when gyro is switched on, a run starts, or play resumes. Haptics: crisp ticks leaving/returning to straight, a deep thud when the drift begins, a heavy clunk at the drift lock
- **Swipe on the left half** — Up to accelerate (forward only); each touch locks its own swipe axis (capped to ±45° from screen vertical, ignoring gyroscope rotation). The swipe length along that axis sets how hard (full throttle at about 18 mm up, 2 mm dead zone), holding keeps the level and lifting the thumb coasts
- **BRAKE** — Left thumb pad (brakes to a stop, never reverses)
- **BACK DASH** — Right thumb pad to the left of Nitro (hold for a powerful backwards dash up to ~half a screen that kills forward momentum, knocks enemy vehicles aside, halves collision damage, and ends early on release; 2 s cooldown)
- **NITRO** — Right thumb pad (ignites banked nitrous tank)
- **DRIFT** — Right thumb handbrake pad

## macOS Desktop Preview / Controller
- `W` / `S` or `↑` / `↓` (or `RT` / `LT`) — Throttle / Brake (stop only)
- `A` / `D` or `←` / `→` (or Left Stick) — Steer
- `Space` / `Shift` (or `B` / `X` / `RB`) — Handbrake (Drift)
- `X` / `C` (or `LB` / `Y`) — Back Dash (hold up to half-screen, release early to cut short; 2 s cooldown)
- `E` / `N` / `F` (or `A`) — Nitrous
- `Esc` / `P` (or `Start`) — Pause, `M` — Mute, `R` — Zero Tilt
- Menus: arrows (or d-pad / left stick) move, `Enter` / `Space` (or `A`) press, `Esc` (or `B`) go back

## Benchmark

`tools/bench.gd` plays a deterministic, scripted stretch of late-run gameplay and reports the cost of a frame, broken down by subsystem:

```
godot --path . --headless --fixed-fps 60 -s res://tools/bench.gd -- [frames] [seed] [start_seconds] [biome=<id>]
```

It plays a Desert round unless `biome=<id>` names another: that biome's wave sheet, variants, creatures and hazards on its baseline. All the tools start their round through `tools/round_harness.gd`.

`loadout=max` (any position) fits every weapon, mod and evolution at its top level instead of the mid-game loadout, to exercise every weapon and combo at once. Two stress options can also be added in any position: `enemies=N` keeps at least N enemies alive, spawning the shortfall 18-45 m from the car so the crowd is on screen, and `blasts=N` blows up the N enemies nearest the car in a single frame every 10 s and reports the worst frames in the second after each burst. The iPhone 11 target is `enemies=100 blasts=50` at 60 fps:

```
godot --path . --headless --fixed-fps 60 -s res://tools/bench.gd -- 3000 1234 420 enemies=100 blasts=50
```

`draw=off` skips the drawing, as headless censuses and test drives do, and must leave both digests as they are.

It also prints two digests of the final game state. With the same arguments they only change when the simulation does, so a change meant purely as an optimisation should leave them untouched. The gameplay digest leaves out the purely visual smoke (dust, fire and soot), so a change that only alters how those look moves the state digest but not the gameplay one.

`--headless` measures script cost only. A windowed run adds `gpuprobe=WxH` to time the GPU: after the measured frames it freezes the game and redraws the final scene repeatedly, giving the GPU's cost per frame at that resolution (`gpuprobe=828x1792` for an iPhone 11). The header of `tools/bench.gd` covers windowed runs and screenshot capture.

The editor binary runs GDScript on Godot's debug engine library. The release library, which `deploy-ios.sh` links by default, runs the same scripts about 25% faster, so the editor's numbers overstate the phone's script cost by that much.

## Spawn census

`tools/census.gd` plays a round with an unkillable car that takes a random upgrade at every level, and prints one line per minute of game time: the car's level and the scrap experience it collected, its average speed, how many enemies were alive, kills, damage taken, what share of arrivals came in ahead of, alongside and behind the way the car was travelling, what was spawned by kind, which events fired (war parties, bosses, worm breaches, camel spits, the nemesis) and how many molotovs were thrown. It ends with the level at minutes 5 to 30, the round's arrival shares, how far the car got, and when each nemesis arrived. Use it to check a change to a biome's sheet.

```
godot --path . --headless --fixed-fps 60 -s res://tools/census.gd -- [minutes] [seed] [start_seconds] [biome=<id>] [magnet=<metres>] [driver=path|flat|circle] [draw=on]
```

Headless, the census, `drive_route.gd`, `full_run.gd` and `hell_fight.gd` skip the drawing nobody sees (`main.gd`'s `draws`). That takes about a quarter off a long run and changes nothing they report. `draw=on` puts it back, to run the drawing code as well.

The default driver keeps to the path at the pace the plan is built round (about 15 m/s made good): it runs up the path for 5 s, weaving, then throws the car round one full drifting loop through whatever is chasing it and runs on, never turning back for scrap. `driver=flat` never loops and `driver=circle` never leaves where it started. A 35-minute round from the Desert's first outpost with seed 1234 reaches level 13 at 5:00, 22 at 10:00, 29 at 15:00, 35 at 20:00 and 45 at 30:00, with 47% of arrivals ahead, 41% alongside and 12% behind and 5 to 76 raiders alive. One seed is one build: the bot's random upgrades move its level at 20:00 by four either way, so judge a sheet on several. Seeds 7, 99, 2024 and 1234 average 11, 18, 25 and 32 at 5:00, 10:00, 15:00 and 20:00, against the Desert brief's 10, 18, 26 and 32. The other biomes' `SCRAP_PACE` is set to match; seeds 7, 99 and 2024 average:

| Level at | 5:00 | 10:00 | 15:00 | 20:00 |
| --- | --- | --- | --- | --- |
| Plains | 11 | 19 | 27 | 34 |
| Rainforest | 11 | 20 | 28 | 35 |
| Subterranean | 10 | 19 | 26 | 33 |

The bot never parks. A strong one is 28 km down the corridor and in the Plains by midnight, where the Plains' nemesis arrives at 30:00 (the tool prints it at 29:52, when it is put down astern) and its tier 2 at 34:00; a weaker one, or `driver=circle`, is still in the Desert and meets False Dawn at the same times. Before raiders came from ahead and abandoned scrap was cleared, the same driver stalled at level 14 from minute 6.

## Testing on Linux

`tools/run.py` runs any of these tools through a queue shared by every worktree on the machine, importing first if needed. `tools/run.py checks` runs the verifiers side by side and checks that skipping the drawing changes no biome's round; `tools/run.py --help` has the rest. The commands below are what it starts.

Put the official Godot 4.8 Linux x86_64 binary on `PATH` as `godot`. The Linux builds of both extensions are committed, so no compiler is needed unless the C++ changes; then rerun `native/haptics/build.sh` and `native/sim_accel/build.sh`, which build only the Linux library on a Linux host. A new checkout needs one import before anything else:

```
godot --headless --path godot-proto --import
godot --headless --path godot-proto --quit
godot --headless --path godot-proto --fixed-fps 60 -s res://tools/verify_upgrades.gd
godot --headless --path godot-proto --fixed-fps 60 -s res://tools/verify_run.gd
godot --headless --path godot-proto -s res://tools/verify_route.gd
godot --headless --path godot-proto -s res://tools/verify_keepers.gd
godot --headless --path godot-proto --fixed-fps 60 -s res://tools/verify_biome.gd -- biome=desert
godot --headless --path godot-proto --fixed-fps 60 -s res://tools/hell_fight.gd
godot --headless --path godot-proto --fixed-fps 60 -s res://tools/verify_music.gd
```

Leave out `--headless` to render on the GPU, which needs a desktop session. If the session is locked or its screen is off, vsync blocks forever: add `--display-driver x11 --disable-vsync`. Exporting to iOS still needs the Mac.

## Running & Exporting to iOS

1. **Preview on macOS:** Open `godot-proto/project.godot` in Godot 4.8+ and press **Play** (`Cmd+B`).
2. **Deploy to iPhone:** with the Xcode project exported once (below), `./deploy-ios.sh` repacks the game, builds, and installs and launches it on the connected iPhone. It links Godot's release engine library; pass `--debug` for the debug library, whose script errors carry backtraces.
3. **Native extensions (`addons/haptics`, `addons/sim_accel`):**
   - `addons/haptics` drives Core Haptics so gyro detents can set sharpness (thud vs tick); without it the game falls back to plain vibration.
   - `addons/sim_accel` is the native C++ hot-path accelerator for smoke, gibs, enemy AI/rendering, combat, world collision, tracks, loose bodies, and HUD projection.
   - Their iOS libraries aren't committed: run `native/haptics/build.sh` and `native/sim_accel/build.sh` (clones godot-cpp, builds iOS static xcframeworks + macOS frameworks), then re-export the Xcode project (`godot --headless --path . --export-debug iOS ./DriftguyProto.xcodeproj`) so they're linked. Redo after changing native C++ sources.
4. **First export:**
   - Open `godot-proto/project.godot` in Godot 4.8+ with iOS Export Templates installed.
   - Go to **Project → Export → iOS**, set **Application → App Store Team ID**, and export `build/ios/DriftguyProto.xcodeproj`.
   - Open the generated `.xcodeproj` in Xcode, enable automatic signing, connect your iPhone, and hit **Run** (`Cmd+R`).
