# Runs, biomes and outposts: the agreed plan

This is the design the user signed off on 2026-12-24, plus the code seams the work is split along. Every agent building part of it reads this first. Where this file and the code disagree about a design decision, this file wins; where it is silent, use judgment and say what you chose in your report.

Biome design briefs are in `design/biomes/<id>.md` once written. The fifteen keepers and garages those briefs describe are set out together in `design/CAST.md`.

## 1. The game

### World

- One corridor running **west to east** (sim `+X`; a car heading east has `heading = PI/2`). Biomes are bands across it, in this order: `desert`, `plains`, `rainforest`, `suburban` (which opens on the Highway), `urban`, then by elevator down to `subterranean`, `magma`, `hell`.
- Borders are blended, not cut. A player can drive from one surface biome into the next without stopping. Urban to Subterranean is a hard break: the only way down is the shaft inside an outpost. The three underground biomes join smoothly to each other.
- A **dirt path** runs from each outpost to the next. It is about 26 km of driving per biome, tuned so a round takes about 20 minutes of real play (13 minutes flat out on an empty road; the car tops out at 33 m/s, about 48 m/s on nitro).
- After the Rainforest the dirt path becomes a **highway** with car wrecks on it. The Highway is the first few kilometres of the Suburban round, not a round of its own.
- Things spawn and exist off the path too. A round can only end at an outpost.
- A **railway** offers a second route. In the Desert it visibly begins at an empty depot 3-6 km down the path. In every later round the path and the railway meet at an empty junction depot 3-6 km in, with track already running west out of sight. They then drift a few kilometres apart and end at two different outposts on the next border. Depots with hoards and the War Train stay on the railway. Underground the line continues as mine track on the same pattern.
- **Outposts**: one at the start of the Desert, then a path outpost and a railway outpost on each of the seven borders: 15 in all. An outpost's id is the biome it opens into plus its kind: `desert_path` (the start), `plains_path`, `plains_rail`, ... `hell_path`, `hell_rail`. Only outposts ahead (east) are open. The one the player left, and any reached by driving back west along the path or railway, are closed and cannot be parked in.
- The small ruin rings the old code calls "outposts" are **ruins** from now on. "Outpost" means only a place to park.
- The old endless mode is gone.

### A run and its rounds

- A **run** is a series of **rounds**, one biome each. It ends when the car is destroyed, when the player abandons it, or when the final boss at the end of Hell is beaten.
- A **round** starts at an outpost and ends when the car drives into the gate of an open outpost at low speed. The outpost's guns drive off anything chasing; there is no "clear the area" rule.
- Parking resets the round: clock to morning, car to level 1 with no weapons, smokes or mods, full health, and the next biome's waves from its minute 0 on a harder baseline than the last biome's.
- Driving past an outpost resets nothing. The clock runs on, upgrades are kept, and the next biome's wave sheet is entered at the current clock time.
- Raiders spawn ahead of and alongside the direction of travel, not in a ring. Levelling is paced so a player who keeps to the path has a strong build by about minute 15.
- Base scrap pickup range is 15 m (was 9 m), tunable in Dev Mode. Scrap does not chase the car from further away.
- HUD additions are minimal: distance to the next outpost, the clock, and an arrow back to the path only when the path is off screen.

### The clock and the nemesis

- The round clock is the time of day: day, golden hour, twilight (lamps on), blue dusk that stays readable, and near-black midnight at 30:00. This is already built in `world_look.gd` and `vehicle_lights.gd` against the run clock.
- Underground has no sky. The same 30-minute clock shows another way: lamps failing and quakes in the Subterranean zone, rising lava in Magma, and an equivalent in Hell.
- At 30:00 the **nemesis** of the biome the car is in appears. It is meant to be nearly unbeatable for a player without deep meta-progression. A harder copy joins every 4 minutes after that, whether or not earlier ones are dead, so they pile up. The player can still park.
- Each biome has its own nemesis, and the patterns get harder biome by biome.
- Killing a nemesis pays a scrap jackpot at once and bonus upgrade points at the next outpost, and permanently unlocks both outposts at the end of that biome as places to start a run. Hell's nemesis has nothing to unlock and pays a Knowledge bonus instead.
- Hell ends in a separate **final boss** at the end of its path. Beating it wins the run.

### Progression

- **Upgrade points**: an outpost pays 1 point per level the car reached in the round. Diegetically, the outpost repairs, feeds and shelters the driver, takes every upgrade bolted on during the round as payment, and gives points back.
- Points are spent at outposts on the **chassis**: eight stats, five tiers each. Chassis tiers last for the run and multiply on top of whatever mods are picked up during a round.
  - top speed, acceleration, handling, max health, tyre heat capacity (more smoke), nitro tanks (start with more and carry more), nitro burn length, scrap pull range.
- A full run earns enough for about half the tree.
- When a run ends for any reason, every upgrade point earned in it, spent or not, converts to **Knowledge** at 10 to 1, rounded down. A run that ends before its first outpost counts the levels it reached at half. Winning adds a bonus.
- **Knowledge** is permanent. It buys the same eight stats at one fifth the strength of a chassis tier (25% becomes 5%). Diegetically it is training for future drivers. Maxing the Knowledge tree should take roughly 30 runs.
- A run may start from any unlocked outpost. One started past the Desert gets a grant of upgrade points, about 60% of what a typical player would have earned by then. The grant does not convert to Knowledge.
- Numbers are tuned by simulation and will need balance passes after the user plays.

### Saving and screens

- The run is saved at every outpost. Quitting or being killed by the OS mid-round resumes the run at the last outpost with that round restarted.
- Title: Continue, New Run (pick an unlocked starting outpost), Knowledge. Pause: Abandon Run, which pays out Knowledge as a death does. The Debug Menu can start a run from any outpost.
- A run opens in the garage of its starting outpost.

### Outposts on screen

- Each of the 15 outposts has its own **garage**: a 3D scene with the car on show and a camera the player can orbit around it.
- Each chassis stat has a visible part on the car that changes with its tier. The car arrives wearing the round's weapons, and they are stripped off on screen when the payout is taken.
- Each outpost has its own **keeper**, shown as a talking head with a painted portrait (expressive, painterly, in keeping with the painted terrain). 15 keepers.
- Dialogue: each keeper has a queue of short conversations that advances one per visit and is remembered across runs, plus one-off lines triggered by what just happened (arrived after midnight, killed a nemesis, limped in nearly dead, skipped the previous outpost, first visit by a new driver). No dialogue choices. Path keepers start with twelve conversations, railway keepers eight; after that, generic lines repeat. The writing is placeholder fluff that fits the wasteland theme; there is no real story yet.
- The driver is silent and nameless, and each run has a new one. Keepers may compare them to the drivers who came before.

### Out of scope

Music, restyling the HUD, re-recording the upgrade-card videos, and phone performance tuning or deployment.

## 2. Code seams

The interface files below were written before the work was split up. They are the contract between agents working at the same time. Owners fill them in and may add to them. Do not rename or remove something another area calls without changing the callers in the same commit.

| Area | Owns | Interface file |
| --- | --- | --- |
| World and route | Corridor geometry, the path, the railway and its depots, outpost buildings and gates, per-biome obstacle and road layout machinery, where each biome's look applies, ruins | `scripts/route.gd` (`Route`) |
| Biome framework | Per-biome definitions, the spawner reading them, enemy variants, spawning ahead and alongside, biome hazard hooks, the nemesis schedule, benchmark and census tools | `scripts/biomes/biome.gd` (`Biome`), `scripts/biomes.gd` (`Biomes`) |
| Run spine and economy | Run and round lifecycle in `main.gd`, the round clock, parking and payout, saving, unlocks, chassis and Knowledge trees and their effect on the car, title, Knowledge and pause flows, HUD navigation readouts | `scripts/run_state.gd` (`RunState`), `scripts/profile.gd` (`Profile`), `scripts/chassis.gd` (`Chassis`) |
| Garage and dialogue | The outpost screen, garage scenes, orbit camera, weapon stripping, visible chassis parts on the car model, keepers, dialogue, portraits | `scripts/outpost_screen.gd` (`OutpostScreen`) |
| One biome each (after the foundation lands) | `scripts/biomes/<id>.gd` and anything only that biome uses | its brief in `design/biomes/<id>.md` |

Rules that keep parallel work from colliding:

- `main.gd` (3100 lines) and `hud.gd` (4600 lines) are shared by every area. Put new behaviour in new files and keep the edits to these two as small hooks. New screens are new scripts, not new sections of `hud.gd`.
- Do not change the C++ in `native/` or what it exposes. Only the Linux libraries can be rebuilt here, and the committed macOS library and the iPhone build would then be out of step. If something cannot be done without it, do the rest and say so in your report.
- World coordinates restart each round: the outpost the round starts from is at the origin and the round's biome runs east from there. This keeps coordinates small enough for single-precision rendering.
- Persistent files live in `user://`: the run in `run_save.cfg`, everything permanent in `profile.cfg`.
- Keep the benchmark budget: `tools/bench.gd` with `enemies=100 blasts=50` is the iPhone 11 target at 60 fps. A biome's creatures and hazards count against it.

## 3. Working here

`AGENTS.md` at the repo root is the workflow: your own worktree, commit, then `./land.sh`. Land when your piece works; do not wait for other agents.

Checks before landing:

- `godot --headless --path godot-proto --import` once in a new worktree, then `godot --headless --path godot-proto --quit` and read the output for `ERROR` lines. Godot exits 0 even when a script fails to parse.
- The import leaves untracked `art/upgrades/*_t[2-6].ogv.uid` files and touches `icon.svg.import`. Remove or restore them before `./land.sh`, which refuses a dirty tree. Commit the `.uid` files of scripts and shaders you add.
- For anything visible, take real screenshots and look at them. A windowed run needs `--display-driver x11 --disable-vsync` on this machine or it hangs. `tools/look_shots.gd` and `tools/bench.gd` show how a scripted run saves frames; `godot-proto/README.md` has the commands.
- Update `godot-proto/README.md` for what you add, in the same plain style as the rest of it.
