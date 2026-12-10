# Driftguy — Godot 4 / iOS Port

Full Godot 4.7 (Metal / `Mobile` renderer) port of **Driftguy**, complete with gyroscope steering and a **counter-rotating horizon-locked screen** (camera counter-rotates around its view axis so the desert stays physically level as you turn the iPhone like a steering wheel).

## Ported Systems

- `scripts/car_body.gd` — 1:1 port of `src/vehicle.ts` (240 Hz substeps, Pacejka tyre curves, handbrake lock, drift catch, nitrous).
- `scripts/car_model.gd`, `scripts/model_kit.gd`, `scripts/models.gd` — Procedural player car + upgrade attachments (`Spiral Gun`, `Turbine Fan`, `Ram Plow`, mine chute, grenade rack, net launcher, oil tank, flamethrower, `Static Coil` mast, `Seeker Rockets` pod), all 5 enemy archetypes (`bike`, `buggy`, `truck`, `interceptor`, `rig`) plus the molotov bike variant (`firebike`), animated bike riders, pickups, bullets, and 7 gib piece shapes.
- `scripts/world.gd`, `scripts/props.gd`, `scripts/roots.gd`, `scripts/loose.gd`, `scripts/terrain.gd` — Infinite chunked desert heightfield, deterministic outposts & 16 wasteland props via `MultiMeshInstance3D`, breakable scrap barrels, rooted cacti/dead trees that resist, bend, sway, and uproot, and 120 Hz loose rigid-body physics for plants and knocked-over tyre stacks.
- `scripts/smoke.gd`, `shaders/smoke_lump.gdshader`, `shaders/smoke_dust.gdshader`, `shaders/enemy_silhouette.gdshader` — Full puff simulation (wind, billows, eddies, car wake, turbine fan push, shockwaves, spatial damage/stir grid) rendered as GPU cel-shaded clustered 3D smoke clouds, plus view-space depth occluded grey silhouettes for enemies inside smoke or behind scenery.
- `scripts/enemies.gd` — All 5 raider classes, molotov bikes (from 200 s: bikers who lob molotovs from up to 24 m, leaving fire on the ground; smoke in the way makes them throw wide), smoke blindness/slow/ember/toxic reactions, bike rider face-covering animation, skidding out-of-control wrecks, enemy-enemy bumping, thrown bike riders, and progressive `Spawner` with War Party waves and War Rig bosses.
- `scripts/combat.gd`, `scripts/gibs.gd`, `scripts/effects.gd`, `scripts/skid_tracks.gd` — Spiral turret gun, mines, grenades, capture nets, flamethrower, orbiting Saw Blades, the chain-lightning Static Coil and homing Seeker Rockets, scrap & repair crate pickups with magnet pull, flying vehicle wreckage gibs with soot/fire trails and bouncing/rolling wheels, explosion spheres, shockwave rings, and ring-buffer tyre tracks.
- `scripts/rails.gd`, `scripts/train.gd` — Railway lines, train depots on them, and the War Train boss. Three endless lines are laid out afresh each run (more track is laid ahead of you as you follow one). Each comes in from one cardinal direction and leaves toward another (straight through or round a long bend), wandering as it goes, and passes 260-420 m from the spawn point, so you come across one after driving out a little. Depots lie far along a line in both directions: the first about 2.6-3.6 km from the line's middle, then roughly every 4 km. A depot holds a scrap hoard plus a repair crate, and each depot you reach in a run holds more than the last: two levels' worth at the first, three at the second, and so on; nothing on the HUD points at one, so the only way to find a depot is to follow a line. While you are near a line a War Train turns up every minute or so, always from behind and running the way you are heading, so it stays with you on the way to a depot: a petrol-burning steam locomotive (it runs you down at 58 m/s, brakes hard on a loud engine brake to hold your pace alongside, roars when it speeds up, and reverses after you if you stop or double back) hauling wagons of turret gunners, molotov throwers and wrench throwers. While you are more than 66 m from it, out of the crew's reach, its gun shells you instead: each shell shows a target on the ground, a ring the size of the blast with a second ring closing in on it, and lands when they meet (1.9 s). The pause screen's Debug Menu has a button that sends the next train at once. The crew aim by sight, so tyre smoke between them and the car makes them fire wide at where they last saw it, and throwers standing in smoke stop to cough. Smoke does not damage the train itself, but each crew member has their own health and smoke drains it fast; one that drops is thrown off, and a replacement climbs up to the same post 8 seconds later. Each car has one weak point, a glowing band around its hull: ramming it damages it and costs you nothing (ram plow and back dash hit harder; explosives and bullets that reach a band count too), while hitting the hull anywhere else hurts like a wall. A car whose band breaks loses its crew, and breaking the locomotive's band destroys the whole train.
- `scripts/upgrades.gd` — The upgrade catalogue, level-up roll and stat derivation:
  - **10 weapons, 6 tiers each** (Spiral Gun, Ram Plow, Road Mines, Frag Grenades, Capture Net, Oil Slick, Flamethrower, Saw Blades, Static Coil, Seeker Rockets). Each tier adds one different thing (a barrel, then rate, then damage...), named on the card; the numbers live in the per-weapon tier tables (`GUN_BARRELS`, `MINE_RADIUS`, ...) and the headlines in `TIER_NOTES`.
  - **21 mods** in four groups: chassis, smoke, compounds, and the armory mods that boost every weapon at once (Hot Loads damage, Belt Feed reload, Overbore Kit area, Twin Mounts +1 projectile, Drift Dynamo faster cycling while sliding).
  - **Slots**: a car carries 4 weapons and 8 mods. Once a kind is full only what is already fitted is offered.
  - **Evolutions** (`EVOLUTIONS`): a weapon at tier 6 with its partner mod fitted is offered its evolved form as a guaranteed card — Lead Storm, Juggernaut, Seeker Mines, Cluster Bombs, Acid Web, Napalm Trail, Hellmouth, Whirlwind, Thunderhead, Tankbuster.
  - **Synergies** (`SYNERGIES`): ten named combos that switch on by themselves when both halves are fitted, e.g. Flash Fire (oil + anything that blasts or arcs: slicks catch fire), Lightning Rod (net + coil), Sandblast (ash + ram or saws). Cards say which combo or evolution they would complete; active ones are listed on the pause screen.
  - **Roll**: 3 cards, weighted by rarity, ×2.5 for what is already fitted and ×1.5 for what would complete a combo; an unarmed car is always offered a weapon; every 5th level promises a rare. When nothing is left, Overtune (+3% damage, stacks without limit) and Field Repair fill in.
- `scripts/game_audio.gd` — Procedural synthesized audio (4-gear engine, tyre skid, nitrous roar, explosions, wrecks, screeches, crunches, gunshots, pickups, chimes, warnings) using pre-generated PCM buffers and native `AudioServer` DSP buses.
- `scripts/gyro_stabilizer.gd`, `scripts/hud.gd`, `shaders/vignette.gdshader`, `scripts/main.gd` — Complete game loop (`Title`, `Playing`, `Level Up`, `Paused`, `Dying`, `Game Over`), nitrous charging & ignition rush, horizon-aware off-screen threat indicators, fixed-to-glass touch controls, gamepad + keyboard support, and live Gyro Tuning drawer.

## Controls

### iPhone (Gyro + Touch)
- **Tilt phone** — Steer (world rotates around the player so you always drive toward the top of the screen; switch to `Rotate: CAR` in the GYRO drawer for fixed-north horizon-locked counter-rotation)
- **Swipe on the left half** — Up to accelerate (forward only); each touch locks its own swipe axis (capped to ±45° from screen vertical, ignoring gyroscope rotation). The swipe length along that axis sets how hard (full throttle at about 18 mm up, 2 mm dead zone), holding keeps the level and lifting the thumb coasts
- **BRAKE** — Left thumb pad (brakes to a stop, never reverses)
- **BACK DASH** — Right thumb pad to the left of Nitro (hold for a powerful backwards dash up to ~half a screen that kills forward momentum, knocks enemy vehicles aside, halves collision damage, and ends early on release; 2 s cooldown)
- **NITRO** — Right thumb pad (ignites banked nitrous tank)
- **DRIFT** — Right thumb handbrake pad
- **GYRO** (top-right) — Live tuning drawer (Gyro Steer, Rotate `WORLD / CAR`, Screen Lock `100% / 75% / 50% / 0%`, Max Tilt, IMU Fusion, Tilt Zoom Comp, Horizon Bar, Invert Roll, Zero Tilt)
- **Defaults** — On phones gyro steering is on, `Rotate: WORLD` is enabled, and Screen Lock starts at `0%` (automatically switching to `75%` if you switch to `Rotate: CAR` unless you've set Screen Lock manually); on iPad-sized screens, or whenever a controller is connected, all three start off until you change them in the drawer

### macOS Desktop Preview / Controller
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

## Running & Exporting to iOS

1. **Preview on macOS:** Open `godot-proto/project.godot` in Godot 4.7+ and press **Play** (`Cmd+B`).
2. **Deploy to iPhone:** with the Xcode project exported once (below), `./deploy-ios.sh` repacks the game, builds, and installs and launches it on the connected iPhone. It links Godot's release engine library; pass `--debug` for the debug library, whose script errors carry backtraces.
3. **First export:**
   - Open `godot-proto/project.godot` in Godot 4.7+ with iOS Export Templates installed.
   - Go to **Project → Export → iOS**, set **Application → App Store Team ID**, and export `build/ios/DriftguyProto.xcodeproj`.
   - Open the generated `.xcodeproj` in Xcode, enable automatic signing, connect your iPhone, and hit **Run** (`Cmd+R`).
