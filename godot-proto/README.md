# Driftguy — Godot 4 / iOS Port

Full Godot 4.8 (Metal / `Mobile` renderer) port of **Driftguy**, complete with gyroscope steering and a **counter-rotating horizon-locked screen** (camera counter-rotates around its view axis so the desert stays physically level as you turn the iPhone like a steering wheel).

## Ported Systems

- `scripts/car_body.gd` — 1:1 port of `src/vehicle.ts` (240 Hz substeps, Pacejka tyre curves, handbrake lock, drift catch, nitrous).
- `scripts/car_model.gd`, `scripts/model_kit.gd`, `scripts/models.gd` — Procedural player car + upgrade attachments (`Spiral Gun`, `Turbine Fan`, `Ram Plow`, mine chute, grenade rack, net launcher, oil tank, flamethrower, `Static Coil` mast, `Seeker Rockets` pod), all 5 enemy archetypes (`bike`, `buggy`, `truck`, `interceptor`, `rig`) plus the molotov bike variant (`firebike`), the late-run monsters (dromedary, sandworm, scarab), animated bike riders, pickups, bullets, and 7 gib piece shapes.
- `scripts/world.gd`, `scripts/props.gd`, `scripts/roots.gd`, `scripts/loose.gd`, `scripts/terrain.gd` — Infinite chunked desert heightfield, deterministic outposts & 16 wasteland props via `MultiMeshInstance3D`, breakable scrap barrels, rooted cacti/dead trees that resist, bend, sway, and uproot, and 120 Hz loose rigid-body physics for plants and knocked-over tyre stacks.
- `scripts/smoke.gd`, `shaders/smoke_lump.gdshader`, `shaders/smoke_dust.gdshader`, `shaders/enemy_silhouette.gdshader` — Full puff simulation (wind, billows, eddies, car wake, turbine fan push, shockwaves, spatial damage/stir grid) rendered as GPU cel-shaded clustered 3D smoke clouds, plus view-space depth occluded grey silhouettes for enemies inside smoke or behind scenery.
- `scripts/enemies.gd` — All 5 raider classes, molotov bikes (bikers who hold off on the car's flank with a lit torch and lob molotovs from up to 24 m, leaving fire on the ground; smoke in the way makes them throw wide), smoke blindness/slow/ember/toxic reactions, bike rider face-covering animation, skidding out-of-control wrecks, enemy-enemy bumping, thrown bike riders, and the `Spawner`, which is laid out like a survivors-game wave sheet:
  - **`WAVES`**: one row per minute giving how many raiders the field is kept topped up to and which 1-4 kinds it is made of. The mix turns over every minute or two, and the head-count dips when a heavier kind arrives (trucks at 4:00, interceptors at 7:00) before surging again. The last four rows repeat for as long as the run goes on. Raider health grows ×4.8 by 12:00 while their damage only grows ×2.3.
  - **`QUOTAS`**: the specialist units are rationed apart from the field, each with its own cap and respawn time — molotov bikes from 2:30 (2 alive, rising to 8 by 12:00), War Drummers from 3:30 (1 rising to 3), Bike Carriers from 5:30 (1 rising to 2), dromedaries from 12:00 (1 rising to 4), sandworms from 12:20 (1 rising to 3).
  - **Events**: a Scrap Hauler chase every 105 s from 1:45, a war party every 65 s (every third one a Fire Party of molotov bikes from 2:30, and from 7:00 a Pursuit Pack of interceptors), a boss every 165 s from 3:00 (War Rig, alternating with the Elder Worm after 12:00), and from 12:45 a Scarab Swarm every 70 s.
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
- `scripts/rails.gd`, `scripts/train.gd` — Railway lines, train depots on them, and the War Train boss. Three endless lines are laid out afresh each run (more track is laid ahead of you as you follow one). Each comes in from one cardinal direction and leaves toward another (straight through or round a long bend), wandering as it goes, and passes 260-420 m from the spawn point, so you come across one after driving out a little. Depots lie far along a line in both directions: the first about 2.6-3.6 km from the line's middle, then roughly every 4 km. A depot holds a scrap hoard plus a repair crate, and each depot you reach in a run holds more than the last: two levels' worth at the first, three at the second, and so on; nothing on the HUD points at one, so the only way to find a depot is to follow a line. While you are near a line a War Train turns up every minute or so, always from behind and running the way you are heading, so it stays with you on the way to a depot: a petrol-burning steam locomotive (it runs you down at 58 m/s, brakes hard on a loud engine brake to hold your pace alongside, roars when it speeds up, and reverses after you if you stop or double back) hauling wagons of turret gunners, molotov throwers and wrench throwers. While you are more than 66 m from it, out of the crew's reach, but no further than a screen and a half, its gun shells you instead: each shell shows a target on the ground, a ring the size of the blast with a second ring closing in on it, and lands when they meet (1.9 s). The pause screen's Debug Menu has a button that sends the next train at once. The crew aim by sight, so tyre smoke between them and the car makes them fire wide at where they last saw it, and throwers standing in smoke stop to cough. Smoke does not damage the train itself, but each crew member has their own health and smoke drains it fast; one that drops is thrown off, and a replacement climbs up to the same post 8 seconds later. Each car has one weak point, a glowing band around its hull: ramming it damages it and costs you nothing (ram plow and back dash hit harder; explosives and bullets that reach a band count too), while hitting the hull anywhere else hurts like a wall. A car whose band breaks loses its crew, and breaking the locomotive's band destroys the whole train.
- `scripts/upgrades.gd` — The upgrade catalogue, level-up roll and stat derivation:
  - **10 weapons, 6 tiers each** (Spiral Gun, Ram Plow, Road Mines, Frag Grenades, Capture Net, Oil Slick, Flamethrower, Saw Blades, Static Coil, Seeker Rockets). Each tier adds one different thing (a barrel, then rate, then damage...), shown as gauges on the card; the numbers live in the per-weapon tier tables (`GUN_BARRELS`, `MINE_RADIUS`, ...) and `TIER_GAUGES` says which of them a card shows.
  - **4 smokes** (`scripts/smoke_mixtures.gd`), each doing one thing you can see on the raider: Ember (raiders that die in it explode), Toxic (it clings, and they keep corroding after they leave), Shock (lightning that jumps to a neighbour), Frost (slower, then frozen solid; a hard hit shatters them). A car burns two at once: the cloud shows both colours and does both things, with nothing else to know. `scripts/raider_coats.gd` draws what a smoke has left on each raider.
  - **15 mods** in three groups: chassis, smoke, and the armory mods that boost every weapon at once (Hot Loads damage, Belt Feed reload, Big Bore area, Twin Mounts +1 projectile, Drift Dynamo faster cycling while sliding).
  - **Slots**: a car carries 4 weapons, 2 smokes and 6 mods. Once a kind is full only what is already fitted is offered.
  - **Evolutions** (`EVOLUTIONS`): a weapon at tier 6 with its partner fitted is offered its evolved form as a guaranteed card — Lead Storm, Juggernaut, Seeker Mines, Cluster Bombs, Acid Web, Napalm Trail, Hellmouth, Whirlwind, Thunderhead, Tankbuster.
  - **Reactions** have no names and no list; they are what fire, lightning and ice do in the world. Fire, blasts and arcs light oil; fire flashes frost smoke into scalding steam; coil arcs run on through shock smoke and always strike netted raiders.
  - **Cards** (`scripts/upgrade_card.gd`): a looping recording of the upgrade at work, its name, concise numbers-first stat lines (`describe()` on offers, `describe_fitted()` on build tiles, with numbers and deltas color-highlighted), tier pips, gauges for what a weapon tier raises, and the emblem of an evolution's partner. The text leaves out what the video and marks already show. The row of sockets under the cards and on the pause screen is `scripts/loadout_strip.gd`. `tools/verify_upgrades.gd` checks that nothing is missing a recording or concise text.
  - **Recordings** (`art/upgrades/*.ogv`, played by `scripts/upgrade_clip.gd`) are the game itself, played by a script on a warm-paper studio floor and looped with a direct cross-dissolve. Base weapons have per-tier clips (`<id>.ogv` for Tier 1 and `<id>_t2.ogv`..`<id>_t6.ogv` for Tiers 2–6), so both level-up offer cards and build tiles show the exact tier's visuals. After changing how an upgrade looks or works, film it again with `tools/record_upgrades.sh <id>` (or `weapon_tiers` / `<weapon>_tiers`); `CLIPS` and `WEAPON_TIER_OVERRIDES` in `tools/record_upgrades.gd` say what happens in each.
  - **Roll**: 3 cards, weighted by rarity, ×2.5 for what is already fitted and ×1.5 for the partner a fitted weapon is waiting on; an unarmed car is always offered a weapon; every 5th level promises a rare. When nothing is left, Overtune (+3% damage, stacks without limit) and Field Repair fill in.
- `scripts/game_audio.gd` — Procedural synthesized audio (4-gear engine, tyre skid, nitrous roar, explosions, wrecks, screeches, crunches, gunshots, pickups, chimes, warnings) using pre-generated PCM buffers and native `AudioServer` DSP buses.
- `scripts/game_audio.gd`, `scripts/hud.gd` — Godot 4.8 GUI theme sound items play HUD feedback through the dedicated `UI` audio bus.
- `scripts/gyro_stabilizer.gd`, `scripts/hud.gd`, `shaders/vignette.gdshader`, `scripts/main.gd` — Complete game loop (`Title`, `Playing`, `Level Up`, `Paused`, `Dying`, `Game Over`), nitrous charging & ignition rush, horizon-aware off-screen threat indicators, fixed-to-glass touch controls, gamepad + keyboard support, and live Gyro Tuning drawer.

## Look

The world is painted and what moves through it is cel-shaded, so the two never read as the same thing.

- **Ground** (`shaders/look/ground_painted.gdshader`): gouache brush strokes anchored to the world, toned by dune height, with shadows laid in as violet pigment rather than darkened sand.
- **Scenery** (`shaders/look/scenery_painted.gdshader`): rocks, plants, outposts, rails and depots keep their model colours under the same brush strokes, with a soft terminator and violet-filled shadows.
- **Movers**: the car, raiders, monsters, the train and pickups keep their flat model colours, lit in two hard tones, with an ink line on every silhouette and fold. `shaders/look/mover_outline.gdshader` draws the line from the depth buffer and is masked by the stencil bit those materials already write for the through-smoke silhouettes, so it costs nothing elsewhere on screen.

`scripts/world_look.gd` builds the three materials and hands them out in `main.gd`.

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

`WorldLook.BIOMES` is the look of each biome: desert, plains, rainforest, highway, suburban, urban, subterranean, magma and hell. `WorldLook.show_biome(id)` cross-fades to one. The pause screen's Debug Menu has a "Biome look" row to pick one by hand; nothing in the game picks one yet.

This is the look only. Enemies, obstacle placement, collisions and the terrain's shape stay the desert's in every biome, so roads are painted on the ground and nothing follows them, lava does not burn, and scenery stands wherever the desert put a rock or a cactus.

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
| Paving: roads with lane lines, a verge or pavement, crossings, and paved lots between the roads | Highway (one road through the origin), suburban and urban (a street grid) | `paving`, `block_metres`, `cross_streets`, `road_half_width_metres`, `lots_paved` and the rest of the `paving` group |
| Cracks: a web of fissures, dark or glowing, that widens into molten pools in the lowest ground | Plains (dried mud), urban (broken concrete), subterranean, magma, hell | `cracks`, `crack_cell_metres`, `crack_glow`, `crack_lit_reach`, `molten_level` |
| Flecks: small twinkling lights | Subterranean (ore), magma and hell (embers) | `fleck_density`, `fleck_glow` |

Colours cross-fade between two biomes. Layers that carry a layout (a street grid, a crack size) fade out over the first half and back in with the new layout over the second, and the scenery is swapped at the halfway point; `WorldLook` emits `biome_dressed` then, and `World.dress_props` swaps the meshes. Only the drawn mesh changes, so a prop keeps its desert collider and scale.

Vertex colours with alpha below 1 are self-lit in `shaders/look/scenery_painted.gdshader`: the lower the alpha, the more the surface glows. Street lamps, traffic lights, crystals, lava seams and mushrooms use it (`BiomeProps._self_lit`).

The underground biomes have no sky. Their `"cave"` mood gives a fixed overhead light and keeps the lamps on from the start, and the run's clock only dims it, down to `midnight_dim` of its strength at midnight, while lava and crystals keep their glow.

`tools/look_shots.gd` plays the benchmark's scripted run and saves screenshots at the frames asked for. With `clocks=` or `biomes=` it freezes each of those frames and shoots it once per biome and run time listed:

```
godot --path . --disable-vsync --fixed-fps 60 -s res://tools/look_shots.gd -- <out_dir> size=1792x828 frames=560,1300 clocks=0,720,1020,1800 biomes=desert,urban,hell
```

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

## Benchmark

`tools/bench.gd` plays a deterministic, scripted stretch of late-run gameplay and reports the cost of a frame, broken down by subsystem:

```
godot --path . --headless --fixed-fps 60 -s res://tools/bench.gd -- [frames] [seed] [start_seconds]
```

`loadout=max` (any position) fits every weapon, mod and evolution at its top level instead of the mid-game loadout, to exercise every weapon and combo at once. Two stress options can also be added in any position: `enemies=N` keeps at least N enemies alive, spawning the shortfall 18-45 m from the car so the crowd is on screen, and `blasts=N` blows up the N enemies nearest the car in a single frame every 10 s and reports the worst frames in the second after each burst. The iPhone 11 target is `enemies=100 blasts=50` at 60 fps:

```
godot --path . --headless --fixed-fps 60 -s res://tools/bench.gd -- 3000 1234 420 enemies=100 blasts=50
```

It also prints two digests of the final game state. With the same arguments they only change when the simulation does, so a change meant purely as an optimisation should leave them untouched. The gameplay digest leaves out the purely visual smoke (dust, fire and soot), so a change that only alters how those look moves the state digest but not the gameplay one.

`--headless` measures script cost only. A windowed run adds `gpuprobe=WxH` to time the GPU: after the measured frames it freezes the game and redraws the final scene repeatedly, giving the GPU's cost per frame at that resolution (`gpuprobe=828x1792` for an iPhone 11). The header of `tools/bench.gd` covers windowed runs and screenshot capture.

The editor binary runs GDScript on Godot's debug engine library. The release library, which `deploy-ios.sh` links by default, runs the same scripts about 25% faster, so the editor's numbers overstate the phone's script cost by that much.

## Spawn census

`tools/census.gd` drives the same scripted route as the benchmark with an unkillable car that takes a random upgrade at every level, and prints one line per minute of game time: how many enemies were alive, kills, damage taken, what was spawned by kind, which events fired (war parties, bosses, worm breaches, camel spits) and how many molotovs were thrown. Use it to check a change to `WAVES`, `QUOTAS` or the monsters across a whole run:

```
godot --path . --headless --fixed-fps 60 -s res://tools/census.gd -- [minutes] [seed] [start_seconds]
```

## Testing on Linux

Put the official Godot 4.8 Linux x86_64 binary on `PATH` as `godot`. The Linux builds of both extensions are committed, so no compiler is needed unless the C++ changes; then rerun `native/haptics/build.sh` and `native/sim_accel/build.sh`, which build only the Linux library on a Linux host. A new checkout needs one import before anything else:

```
godot --headless --path godot-proto --import
godot --headless --path godot-proto --quit
godot --headless --path godot-proto --fixed-fps 60 -s res://tools/verify_upgrades.gd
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
