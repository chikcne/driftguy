# Desert: design brief

Biome 1 of 8, `desert`. Every run's first round starts here, at the outpost `desert_path`. Read `design/PLAN.md` first; this brief only says what the Desert adds to it.

The Desert is the game as it plays today, refitted from circling one spot to a 20-minute drive east. It keeps every raider, specialist and monster that exists, with their numbers. It adds one hazard (dust devils), one placed set-piece (roadblocks), its nemesis (False Dawn) and its outpost (Last Pump, kept by Tally).

Contents: 1 Feel · 2 Ground and obstacles · 3 Raiders · 4 Unique enemies and hazards · 5 Nemesis · 6 Railway · 7 Outpost, garage and keeper · 8 Build notes

Terms used below:

| Term | Meaning |
| --- | --- |
| Path km | Distance driven along the dirt path from the `desert_path` gate. The path is 26 km long. |
| Travel heading | `Route.travel_heading_at()` at the car. |
| Ahead | Within 35° of the travel heading. |
| Flank | 50° to 110° off the travel heading, either side. |
| Astern | More than 120° off the travel heading. |
| Design pace | 1.3 km of path per minute, which is a player who keeps to the path and fights on the move. Clock times given for places assume it. |

## 1. Feel

Open, bright and fast. The Desert is the one biome where nothing forces the car's line: the ground is wide, obstacles are sparse, and a drift can be as long as the player likes. What it asks of the driving is to **read the ground**: the path, the gaps worth drifting through, and the rings and moving things that say where not to be in one second's time. Everything that hurts here announces itself on the sand first.

The mood moves with the clock, and each step brings one new kind of thing:

| Clock | Light | What the Desert is doing |
| --- | --- | --- |
| 0:00 - 9:00 | Day. White-gold sand, violet shadows. | Raiders only, a new kind every minute or two. Dust devils wander in from 2:30. This is the lesson. |
| 9:00 - 12:00 | Late afternoon. | The wind gets up: dust devils are at their most frequent. Scarabs boil out of the ground at 9:00 and camels appear on the high ground at 10:30. |
| 12:00 | Golden hour. Long shadows. | The sand starts to move: sandworms. |
| 14:00 | Twilight. Lamps on. | The wind drops and the last dust devil dies. The first Elder Worm. Raiders become beams sweeping over the dunes. |
| 17:00 - 27:00 | Blue dusk. | Cold and clear. Fire reads from far off (molotovs, bombers). The next outpost's beacon shows on the horizon. A path-keeper parks at about 20:00. |
| 28:30 - 30:00 | Nearly dark. | The hush: packs and bosses stop and the field thins. |
| 30:00 on | Midnight. | A light comes up in the west, where the sun went down. False Dawn. |

## 2. Ground and obstacles

### The four stretches

The Desert is one theme in four stretches, so the drive changes under the wheels without changing biome. Each is a scatter table and a path shape; all use scenery that is already modelled.

| Stretch | Path km | Clock at design pace | Ground | Path |
| --- | --- | --- | --- | --- |
| The Apron | 0 - 6 | 0:00 - 4:40 | Today's rolling sand, emptier: scatter 0-1 props a chunk instead of 0-2, mostly cactus, dead tree and shrub. No ruins in the first 1.5 km. | Nearly straight. Bends no tighter than 250 m radius, drivable flat out. |
| The Boneyard | 6 - 14 | 4:40 - 10:45 | An old convoy's graveyard. Scatter 1-2 a chunk, weighted to `wreck` 5, `tireStack` 3, `wall` 2, `rockA` 2, `pylon` 1, `cactus` 1. Ruins (the shack, tower and wall rings) at 0.14 a chunk instead of 0.08. Twice today's barrels and lying scrap. | Threads between wreck clusters. Bends of 120-200 m radius. |
| The Spires | 14 - 22 | 10:45 - 17:00 | Rock country. Scatter 1-3 a chunk, weighted to `spire` 4, `rockB` 4, `rockA` 4, `deadTree` 1. No wrecks, few ruins (0.04). Spires at scale 1.2-1.9, so they throw long shadows at golden hour. | Winds between spires. Bends of 60-120 m radius, which cannot be taken flat out without a drift. |
| The Fade | 22 - 26 | 17:00 - 20:00 | Rocks thin to scatter 0-1; shrubs triple. The last 400 m is the blend into the Plains look, which `Route.BORDER_BLEND` already covers. | Straightens toward the outpost. |

The terrain's shape stays today's heightfield (`DesertTerrain`) in all four. Decision: no dune ridges or soft sand. Reason: bogging the car down is the Plains' idea, and the Desert should leave the car free.

### What blocks, slows and breaks

All existing, with today's colliders:

- **Blocks**: `rockA`, `rockB`, `spire`, `shack`, `tower`, `wall`, depot buildings, a sandworm while it is up.
- **Slows**: rooted `cactus` and `deadTree` (they bend, resist and uproot), `wreck` hulls and `tireStack` (loose bodies that shove), scarab columns, bile pools (damage rather than drag, but they are driven round), dust devils (section 4).
- **Breaks**: barrels (scrap), cactus and dead tree (uprooted), tyre stacks (scattered), Drop Pods, shrubs.
- **Neither**: `pylon`, `pebble`, `shrub`, as today.

### How the path reads

The path is guidance and reward, not a speed lane: grip and top speed are the same on and off it. A player follows it because the scrap, the gates and the outposts are on it.

- **On the ground**: 9 m wide. Packed sand two tones darker and redder than the surrounding mid ground, about `Color(0.80, 0.52, 0.36)`. Two tyre ruts 1.8 m apart, painted as darker strokes along it. Edges feathered over 1.5 m. Under the car's headlamp at night it shows in its day colours, as the rest of the painted ground does.
- **Path poles** (new prop `pathPole`, a variant of `pylon`): the existing telegraph pole with a rag flag on one cross-arm and an amber reflector disc at 2 m, self-lit at strength 0.5 (`BiomeProps._self_lit`). One every 96 m, alternating sides, 7 m off the centreline, never hard. By day the line of poles shows the path's direction beyond the next dune; by night the amber dots are the path. For the first 600 m out of Last Pump they stand in pairs, as an avenue.
- **Scrap breadcrumbs**: for the first 1.5 km, a 3-piece cluster of lying scrap on the path every 60 m. After that, today's lying-scrap rate, with half of all clusters moved to within 12 m of the path.
- **Path gates**: 20 drift gates placed on the path, one about every 1.3 km, at bends. Each is a pair of existing gate obstacles (`rocks`, `walls`, `spire`, `wallRock`, `pylons` from `World.GATE_TABLE`) either side of the path with the usual glowing line. The first is at 400 m, a wide one (10-16 m gap). Gaps tighten by stretch: wide in the Apron, 6-10 m in the Boneyard, 4.2-7 m in the Spires. Off the path, today's chance gates stay at 0.15 a chunk.
- **Off the path**: the HUD arrow from the plan. Nothing else.

### Roadblocks (new, placed)

Three raider roadblocks stand across the path, at path km 8, 12.5 and 17 (each ±0.8 km, never on a bend):

- A line across the path made of 4 `wall`, 2 `wreck` and 2 `tireStack`, 44 m wide in all, with one gap on the path. The gap is a drift gate: 9 m wide at km 8, 7 m at km 12.5, 5.5 m at km 17 (between two spires there, with walls only as wings).
- Behind it, parked and facing west: 2 trucks and 4 bikes at km 8; 2 trucks, 1 drummer and 6 bikes at km 12.5; 3 trucks, 1 drummer and 6 firebikes at km 17. They sit still until the car is within 80 m, then behave as normal raiders. They count against the alive budget from the moment they are placed (placed when the car is within 400 m).
- A hoard behind the line: 8 pieces of lying scrap and one barrel cluster. Going round costs nothing but the hoard and the gate.

Reason: a reason to drift through a gap at speed with raiders waiting, built only from props and raiders that exist.

### Teaching beats, in order

| Path km | Clock | What the player learns | How |
| --- | --- | --- | --- |
| 0 | 0:00 | The outpost, its gate and guns, the way east | The round starts inside the gate, facing east down the avenue of poles. |
| 0 - 1.5 | 0:00 - 1:10 | The path pays | Scrap breadcrumbs. Three bikes. |
| 0.4 | 0:20 | Drifting through a gap pays | The first, wide path gate. |
| 2 | 1:30 | Chasing east pays | The first Scrap Hauler, which here runs along the path (section 3). |
| 3 | 2:30 | Smoke is a thing you place | The first dust devil is sent across the path 160 m ahead. |
| 3 - 6 | 2:30 - 4:40 | There is a second road | The railhead (section 6). |
| 6.5 | 5:00 | Big things can be fought or driven round | The first War Rig, head-on down the path. |
| 8 | 6:10 | Gaps under pressure | The first roadblock. |
| all | all | The clock | The light. Tally says it once (section 7). |
| 26 | 20:00 | Parking | The beacon, the gate, slow in. |

## 3. Raiders

### Base kinds

The Desert uses every existing kind **unchanged**. It defines no variants: these are the bases other biomes vary. Numbers are today's `EnemySpec` values before the clock's scaling.

| Kind | Health | Speed m/s | Damage | Scrap | Role in a drive | Spawns |
| --- | --- | --- | --- | --- | --- | --- |
| `bike` | 8 | 24.0 | 3.5 (thrown pipe) | 1 | Hunts | Ahead 55%, flank 35%, astern 10% |
| `buggy` | 26 | 18.2 | 7 | 2 | Meets | Ahead 60%, flank 40% |
| `truck` | 110 | 13.3 | 18 | 7 | Meets | Ahead only, within 30 m of the path |
| `interceptor` | 60 | 24.5 | 14 | 4 | Hunts | Flank 50%, astern 30%, ahead 20% |
| `rig` (War Rig, boss) | 900 | 15.4 | 30 | 45 | Meets | 150 m ahead on the path, driving west at the car |
| `firebike` | 14 | 22.5 | 5 (molotov) | 2 | Hunts | Flank |
| `bomber` | 22 | 21.5 | 18 (blast) | 3 | Meets | Ahead 70%, flank 30% |
| `hoarder` (Scrap Hauler) | 65 | 26.5 | 0 | 35 | Flees | 92 m ahead on the path |
| `drummer` | 130 | 15.5 | 10 | 14 | Meets | Ahead, 20-40 m off the path |
| `carrier` + `pod` | 160 / 18 | 14.0 / 0 | 12 / 0 | 22 / 3 | Meets | Ahead, 20-40 m off the path |
| `camel` | 190 | 15.0 | 9 (bile) | 16 | Meets | Ahead, 25-45 m off the path, on the highest of 5 candidate spots |
| `worm` / `elderworm` | 300 / 950 | 36.0 under the sand | 14 / 20 | 30 / 90 | Hunts | Anywhere on the spawn ring, burrowed |
| `scarab` | 9 | 29.0 | 0 | 0.6 | Crosses | Swarm event only |

Roles are what the refit to a drive comes down to. The car cruises at 33 m/s and averages about 22 m/s along the path, so:

- **Meets**: too slow to chase. It is placed ahead and the car drives into it. Once passed and left behind it is moved ahead again (below).
- **Hunts**: fast enough to stay with a car that is fighting. May come from any side.
- **Flees / Crosses**: the Scrap Hauler and the scarabs, as today, with the one change that a spooked Scrap Hauler picks its escape heading within 35° of the travel heading, so chasing it is progress east and never a detour west.

Three rules for the Desert's spawner (shared needs, section 8):

1. **Spawn sectors are relative to the travel heading**, not the compass. The spawn ring stays 115-140 m.
2. **Left behind means moved ahead**: a raider more than 140 m behind the car along the travel heading (or 215 m away in any direction, as today) is recycled to the spawn ring by its role's sector. Bosses and specials are recycled too, keeping their damage. Scrap Haulers, scarabs and pods are not (`recycles = false`, as today).
3. **Slipstream**: a raider that hunts and is more than 60 m astern drives at up to 1.35 times its speed until it is within 40 m (bike 32.4 m/s, interceptor 33.1 m/s). Use the per-enemy speed boost the War Drummer's rally already applies. A car at full throttle still pulls away from bikes; interceptors just hold it.

Health and damage grow with the clock as today (`DevTuning` 190 s and 540 s): health ×2.6 at 5:00, ×4.2 at 10:00, ×7.3 at 20:00, ×10.5 at 30:00; damage ×2.1 at 10:00, ×3.2 at 20:00, ×4.3 at 30:00. The Desert's baseline is 1.0 for both.

### The alive budget

The phone budget is 100 alive. Today's sheet rises to 170, so the field is cut to a peak of 66 and the rest is rationed:

- `ALIVE_CAP = 100`, counting everything in `EnemySystem.active`, burrowed worms, pods and nemeses. `MAX_ENEMIES` drops from 200 to 110 (the slack is for pod hatches and nemeses arriving at the cap).
- The field the waves top up to is `min(sheet field, 100 - specials alive - event members alive - 4)`. A war party or swarm therefore comes out of the field's allowance while it lives, and the field refills as it dies.
- A quota, pack or swarm that would pass the cap is cut to what fits. A boss or nemesis is never cut: it replaces the youngest fodder raiders instead.

### Wave sheet

One row a minute, in today's format: the head-count the waves work to keep alive at the start of the minute (sliding to the next row's by its end), and the roster as kind and weight.

| Minute | Field | Roster | What arrives |
| --- | --- | --- | --- |
| 0 | 3 | bike 1 | |
| 1 | 9 | bike 4, buggy 1 | Buggies. Scrap Hauler at 1:30. |
| 2 | 16 | bike 3, buggy 2, bomber 0.6 | Nitro Bombers. Molotov bikes and dust devils at 2:30. |
| 3 | 22 | bike 2, buggy 3, bomber 0.7 | War Drummers at 3:30. |
| 4 | 26 | bike 4, buggy 2, truck 1 | Trucks. |
| 5 | 24 | buggy 3, truck 2, bomber 0.6 | War Rig at 5:00 (the field dips for it). Bike Carriers at 5:30. |
| 6 | 34 | bike 5, buggy 1, bomber 0.8 | Roadblock 1. |
| 7 | 38 | bike 3, interceptor 2, bomber 0.6 | Interceptors. Pursuit Packs. |
| 8 | 44 | bike 3, buggy 2, interceptor 1, bomber 0.7 | War Rig. |
| 9 | 38 | buggy 2, truck 2, interceptor 2 | Scarab swarms (dip). Roadblock 2. |
| 10 | 50 | bike 5.5, buggy 2, bomber 1.0 | Dromedaries at 10:30. |
| 11 | 54 | bike 3, buggy 2, truck 1, interceptor 1 | War Rig. |
| 12 | 40 | bike 3, buggy 2, bomber 0.7 | Sandworms at golden hour (dip). |
| 13 | 46 | bike 3, interceptor 2, bomber 0.7 | Roadblock 3. |
| 14 | 52 | bike 4, buggy 2, truck 1, bomber 0.8 | Elder Worm. Dust devils end. |
| 15 | 46 | buggy 2, truck 2, interceptor 2 | |
| 16 | 58 | bike 5.5, buggy 2, bomber 1.1 | |
| 17 | 62 | bike 3, buggy 2, interceptor 2, bomber 0.8 | War Rig. |
| 18 | 58 | buggy 3, truck 2, interceptor 1, bomber 0.7 | |
| 19 | 64 | bike 4, buggy 2, truck 1, interceptor 1 | A path-keeper is parking about now. |
| 20 | 60 | bike 3, buggy 2, interceptor 2, bomber 1.0 | Elder Worm. |
| 21 | 64 | bike 4, interceptor 3, bomber 0.8 | |
| 22 | 58 | buggy 2, truck 3, interceptor 2 | |
| 23 | 66 | bike 5, buggy 2, bomber 1.2 | War Rig. |
| 24 | 62 | buggy 2, truck 2, interceptor 3, bomber 0.8 | |
| 25 | 66 | bike 3, buggy 2, truck 1, interceptor 3 | |
| 26 | 60 | truck 3, interceptor 3, bomber 1.0 | Elder Worm. |
| 27 | 66 | bike 5, interceptor 2, bomber 1.2 | |
| 28 | 56 | buggy 2, truck 2, interceptor 2 | The hush begins at 28:30. |
| 29 | 40 | bike 3, interceptor 2 | |
| 30 | 50 | bike 4, interceptor 3, bomber 1.0 | False Dawn. |
| 31 | 58 | buggy 2, truck 2, interceptor 3, bomber 0.8 | |
| 32 | 62 | bike 5, buggy 2, interceptor 2, bomber 1.2 | |
| 33 | 54 | truck 3, interceptor 3, bomber 1.0 | |

Past 33:00 the last four rows repeat (`WAVES_LOOP = 4`). A nemesis copy arrives every four minutes, so each arrives on the loop's lowest row. A car that enters the Desert's sheet mid-clock (having driven past an outpost) reads the row for the clock time, as the plan says.

What moved, against today's sheet, and why:

- **The field peaks at 66, not 170**: the phone budget. Difficulty past minute 10 comes from the mix and the clock's health growth, not from count.
- **The first War Rig is at 5:00, not 3:00, and bosses come every 180 s, not 165 s**: 3:00 is when the player reaches the railhead, and a boss would bury that lesson.
- **Monsters start earlier and are spread out**: scarabs at 9:00 (were 12:45), camels at 10:30 (were 12:00), worms at 12:00 (were 12:20), the Elder Worm at 14:00 (unchanged). A round now ends at about 20:00, so each needs its own debut and enough minutes afterwards. Scarabs go first because they are harmless and pay scrap; they announce that the ground is alive.
- **Minutes 20-29 are new**: they are for the player who stays out. Fodder thins and interceptors and trucks take its place.
- **Nothing is announced from 28:30 to 30:00**: the nemesis gets a quiet stage.

### Quotas

Today's format: kind, from, head-count at first, head-count when full, full at, respawn, warning, warn every time.

| Kind | From | First | Full | Full at | Respawn | Warning | Every time |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `firebike` | 2:30 | 2 | 6 | 12:00 | 6 s | none | no |
| `drummer` | 3:30 | 1 | 2 | 14:00 | 20 s | `drummer` | no |
| `carrier` | 5:30 | 1 | 2 | 12:00 | 26 s | `carrier` | no |
| `camel` | 10:30 | 1 | 4 | 24:00 | 18 s | `herd` | no |
| `worm` | 12:00 | 1 | 3 | 26:00 | 24 s | `worm` | yes |

At 20:00 that is 6 firebikes, 2 drummers, 2 carriers, 3 camels and 2 worms: 15 specials. A carrier drops 2 pods as today, but at most 6 pods are alive (was 12).

### Events

| Event | First | Every | Size | Notes |
| --- | --- | --- | --- | --- |
| Scrap Hauler | 1:30 | 105 s | 1 | 92 m ahead on the path. Flees within 35° of the travel heading. |
| War party | 1:10 | 70 s | Bikes: `min(14, 4 + minutes)` | From a flank, never dead ahead or astern. Every third is a Fire Party from 2:30 (3 to 6 firebikes, one more per 4 minutes); another third are Pursuit Packs from 7:00 (3 to 6 interceptors, one more per 3 minutes), which come from astern and use slipstream. |
| Boss | 5:00 | 180 s | 1 | War Rig. From 14:00 they alternate, starting with the Elder Worm: rig at 5, 8, 11; elder at 14; rig at 17; elder at 20; rig at 23; elder at 26. |
| Scarab swarm | 9:00 | 80 s | 12, one more per 45 s, at most 20 | Across the car's bows, as today. |
| Roadblock | path km 8, 12.5, 17 | placed | section 2 | Not on the clock. |
| The hush | 28:30 | once | | No war party, boss, hauler or swarm is announced until 30:00. One due in that window is dropped, not postponed. |
| Nemesis | 30:00 | 240 s | 1 | Section 5. |

Past 30:00 every event continues on its interval.

### Levelling targets

The plan asks for a strong build by minute 15 for a player who keeps to the path. Targets for the census tool to check, with a bot that drives the path at design pace and takes a random upgrade at each level:

| Clock | 2:00 | 5:00 | 10:00 | 15:00 | 20:00 | 30:00 |
| --- | --- | --- | --- | --- | --- | --- |
| Level | 5 | 10 | 18 | 26 | 32 | 40 |

Level 26 is about 3 weapons at tier 5-6, both smokes and 3 mods. With the smaller field, expect raider scrap to give about two thirds of that, path gates and roadblock hoards about a sixth, and lying scrap, barrels and haulers the rest. If the census comes in low, raise `DevTuning.scrap_xp` for the Desert first; do not raise the field.

## 4. The unique enemies and hazards

The Desert has two things whose mechanic belongs to it: the **dust devil**, which is new, and the **sandworm**, which exists. Dromedaries and scarabs are also the Desert's, unchanged, but their mechanics (a lobbed shot with a landing ring, a crossing column) are the kind other biomes may vary.

### Dust devil (new hazard)

A whirlwind that wanders west across the corridor by day. Left alone it is a small moving obstacle that spins the car and throws bikes. Fed tyre smoke, it carries that smoke on into whatever is chasing the car. It is the Desert's lesson that smoke is a thing in the world to be placed, and its mechanic (a neutral thing the player arms with their own smoke) exists nowhere else.

It is not an enemy: it has no health, cannot be hurt, gives no scrap and does not count against the alive budget.

**Look**: a leaning funnel 12 m tall, 1.2 m across at the foot and 5 m at the top, built from three stacked cones turning at different rates, sand-coloured and unshaded (it multiplies by `look_unlit_tint` like dust). A flat swirl on the ground, 7 m in radius, shows its reach. It kicks up `PUFF_DUST` at its foot, 4 puffs a second. From the chase camera it reads as a pale column leaning toward the lens with a turning disc under it, and at golden hour its shadow is 30 m long.

**When and where**:

- From 2:30 to 14:00 on the clock. None start after 14:00; those alive fade out over 3 s at 14:00. The air cools at twilight and the wind drops.
- One starts every 50 s at 2:30, shortening evenly to every 25 s from 9:00 to 12:00, then lengthening to 40 s by 14:00. At most 3 alive.
- It starts 150-190 m ahead of the car and up to 120 m either side of the path, and lives 40-60 s.
- It travels at 7 m/s on a heading within 30° of due west, weaving ±4 m over 5 s. West is toward the oncoming car and on into the raiders behind it.
- The first of a round is sent straight down the path at the car from 160 m.

**Plain (sand-coloured)**:

| What meets it | Within the 7 m reach | Within the 2.5 m core |
| --- | --- | --- |
| The car | Nothing. | Yaw kick of 2.2 rad/s, always anticlockwise seen from above; speed ×0.75; rear grip −60% for 0.8 s. No damage. A driver who expects it can carry the kick into a drift. |
| `bike`, `firebike`, `scarab`, `pod` | `blind` held at 0.5 or more and `reel` at 0.5 or more: throws go wide, no Akira slide, loose steering. | Thrown and killed as a lethal crash. Scrap drops; it counts as a kill. |
| `buggy`, `bomber`, `interceptor`, `hoarder` | The same blind and reel. | Spun (5 rad/s) and knocked 8 m/s outward. No damage. |
| Trucks and heavier, camels, worms, the train, the nemesis | Nothing. | Nothing. |

**Charged (the colour of the car's smoke)**:

- Every 0.25 s the devil samples smoke density at its foot (`SmokeSystem.sample_density`, tyre smoke kinds). After 0.5 s in total at density 0.6 or more it becomes charged for 10 s. Passing through more smoke adds time, up to 16 s.
- While charged it takes the colours of the car's current smoke (white, or both colours of the mixture), its reach grows to 9 m, and it speeds up to 9 m/s.
- It emits the car's current smoke kind: 6 puffs a second spread over its reach at 0.5-3 m height, radius 1.6 m, life 3.5 s, density 1.0. That is about as thick as a held drift. Raiders in it take smoke damage with every mixture effect, exactly as in tyre smoke, and kills count as smoke kills. An Ember charge is a fire devil; a Frost one freezes what it crosses.
- It still throws and spins raiders in its core.
- It does nothing to the car: a charged devil can be driven through.

**Telegraph**: it is visible from its start, 150 m or more away, and moves slower than anything else on the field. No HUD warning. The change of colour is the feedback for charging, with a rising whoosh.

**How the player answers it**:

- **Drifting and smoke**: lay a drift across its path, or a half circle round it, and drive on. It walks into the cloud, charges, and carries the smoke west into the pursuit. A war party chasing from astern runs straight into it.
- **Driving**: steer round the core, or take the kick on purpose as the start of a drift. Lead bikes through a plain one to throw them.
- **Weapons**: none act on it. Smoke mixtures decide what a charged one does.

**Cost**: one new script (`scripts/biomes/desert_devils.gd`, about 250 lines), one `MultiMesh` of three funnels and a ground swirl. No C++: it uses `SmokeSystem.emit` and `sample_density`, and the `blind`, `reel`, `spin` and `knock` fields raiders already have. At most 63 extra puffs alive against `MAX_PUFFS` 2200. If setting `blind` from script does not hold against the native update, drop the blind and keep the reel, spin and throw.

### Sandworm (existing, the Desert's own)

Unchanged in behaviour and numbers (`monsters.gd`): it tunnels at 36 m/s as a mound nothing can hit, locks an orange ring ahead of the car for 1.6 s (the ring is fixed for the last 1.0 s), breaches there for 14 damage (20 for the Elder Worm) times the clock's scale and throws the car, then stands rooted for 4.5 s, the only time it can be hurt.

What the drive changes, without touching the code:

- The fixed second of the ring is a swerve at speed rather than a tighter circle. In the Spires there is less room to swerve into, which is where worms are worst.
- A car that drives on leaves the standing worm behind, and at 110 m it dives and comes round again (`WORM_ABANDON_RANGE`). So a worm is a hazard for as long as the player keeps driving, and 30 scrap (90 for an Elder) for the player who stops and circles it. That choice is the point: leave both as they are.
- Its breach still wrecks raiders above it at 5 times its damage. Drawing the ring under a pack is the skilled answer.
- **Smoke** hurts it while it is up, as it does any enemy. **Nets** hold it on the surface. **Drifting** a ring of smoke round the breach point during the lock means it comes up inside the cloud.

Recommendation to the other biomes: vary camels and scarabs freely, but leave the untouchable-under-the-ground approach to the Desert.

## 5. The nemesis: False Dawn

A black war machine with a sun on its prow. It comes out of the west at midnight, from where the sun set, and its light is so strong that the car's shadow appears in front of it. Keepers call it the Dawn. Nobody has seen who drives it.

It is the plainest nemesis: one enemy with one attack to dodge, one answer to the player's smoke, and a clear moment when it can be hurt.

### Look

- A wedge-nosed tractor on eight wheels, 13 m long, 4.4 m wide, 4.6 m tall. Matt black hull with gilded ribs along the flanks, which give the ink line something to catch. No cab windows.
- **The sun disc**: an upright ring 4.2 m across on the prow, twelve lamps round one large one, self-lit white-gold.
- **The furnace**: a glowing orange grille across the whole stern, with two exhaust flames trailing 3 m.
- **The beam**: one `lamp_beam` cone 70 m long, 9° either side of its heading, white-gold. It is always on the car while the Dawn can see it.
- **Armoured and open**: while it is armoured the disc blazes and the furnace is dull. While it is open the disc goes dark and the furnace and the hull's vents flare bright orange. This is the only thing the player needs to read to know when to hit it.
- For the alive budget it counts as one enemy. Size for collisions: radius 4.2, half-length 6.5, half-width 2.2, mass 8 (a War Rig is 4).

### Arrival

- **29:30**: a warm light comes up from due west: a directional light at 4° elevation, `Color(1.0, 0.82, 0.55)`, rising from 0 to 0.5 energy over 30 s, with shadows. Every rock, pole and raider throws a long shadow east, and so does the car. The HUD shows one warning chip, `nemesis`, with a low horn.
- **30:00**: it spawns 180 m astern on the car's own track and closes at 48 m/s to 60 m.
- While any copy lives, the light stays, and it shines from the bearing of the nearest copy. **The car's shadow always points away from the Dawn**, so a player can tell where it is when it is behind the camera.
- When the last copy is dead, or the car has parked, the light fades over 5 s.

### States

```
STALK --charge timer spent, holds the lock token--> LOCK --lock time--> CHARGE
CHARGE --hits hard scenery, the train or another Dawn--> STUNNED --3.0 s--> STALK
CHARGE --120 m run, or hits the car--> SPENT --2.6 s--> STALK
STALK --horn timer spent and smoke on or near it--> HORN --1.0 s--> STALK
```

| State | What it does | Damage it takes |
| --- | --- | --- |
| STALK | Holds 45-70 m off the car on its rear quarter (120-160° off the travel heading), changing sides after each charge. Top speed 36 m/s; 48 m/s while more than 120 m from the car. Its beam is on the car. | 20% (armoured) |
| LOCK | 1.4 s. The beam narrows from 9° to 2.5° and turns hot white, with a rising turbine whine. A lane is drawn on the ground from its nose through where the car will be in 0.5 s: 6 m wide, 120 m long, white-gold with red edges. The lane swings with the car for the first 0.9 s and is fixed for the last 0.5 s. | 20% |
| CHARGE | Runs the fixed lane at 64 m/s for up to 120 m (1.9 s). It cannot steer. It crushes raiders in the lane. | 20% |
| SPENT | Brakes to a crawl over 2.6 s, turning slowly back toward the car. | 100% (open) |
| STUNNED | Stopped dead for 3.0 s after hitting something hard. It also takes 600 damage from the crash. | 150% (open) |
| HORN | 1.0 s: a ring 22 m in radius closes on it, with a low horn. Then a shockwave (`SmokeSystem.shockwave`, reach 26 m) blows all smoke away from it. A car within 22 m is thrown 12 m/s outward and takes 15 damage. | 20% |

Numbers, for the first copy:

- **Health**: 45,000, flat. It is not multiplied by the clock's health scale. (A War Rig at 30:00 has about 9,400.) The 20% applies to every source, smoke included; use a per-copy `EnemySpec` and switch its `hit_scale` by state, and check that smoke damage honours it.
- **Charge damage**: 60, flat, not multiplied by the clock's damage scale. The car is also thrown 16 m/s sideways and spun 3 rad/s. A base car has 100 health.
- **Charge timer**: 7 s, counted from the end of SPENT or STUNNED.
- **Horn timer**: 14 s. The horn only sounds if the Dawn's `blind` is 0.3 or more, or smoke density at its position is over the raiders' threshold.
- **Hard scenery** that stuns it: `spire`, `rockA` and `rockB` at scale 2.5 or more, depot buildings, outpost walls, the War Train's hull, and another Dawn (both are stunned). Lesser props are flattened and do not stop it.

### How smoke answers it

The Dawn aims by sight, like every other aimer in the game.

- If the line from its disc to the car is obscured (`SmokeSystem.obscuration_along_ray` over 0.25) at the moment the lane would fix, the lane fixes on where it last saw the car. A drift laid between the car and the Dawn during the lock makes the dodge for the player.
- Smoke on it raises its `blind` and hurts it at its current rate: a fifth while armoured, in full while open.
- Its answer is the horn, which strips the smoke away. The 14 s between horns is the player's time to work.
- **The beam is a rally**: raiders inside the stalking beam get the War Drummer's speed bonus (+28%, no repair). Smoke that blinds the Dawn turns the beam off the car and ends it.

### What makes it nearly unbeatable

- A base car cannot get away from it or choose its range: the Dawn stalks at 36 m/s and the car tops out at 33.
- Two charges kill a base car, and the night field around it is hitting 4.3 times as hard as at 0:00.
- Outside its open moments it takes a fifth of everything. A typical minute-20 build needs far longer than four minutes to cut through 45,000 that way.
- The horn takes away the smoke a weaker build depends on.
- At 34:00 a second one arrives, whether or not the first is dead.

### Copies

A copy joins every 240 s. Copy `n` is 1 at 30:00.

| | Copy 1 | Copy 2 | Copy 3 | Copy 4 | Later |
| --- | --- | --- | --- | --- | --- |
| Health | 45,000 | 60,750 | 82,000 | 110,700 | ×1.35 each, up to 200,000 |
| Charge damage | 60 | 70 | 80 | 90 | 100 |
| Lock time | 1.4 s | 1.25 s | 1.1 s | 1.0 s | 1.0 s |
| Stalk speed | 36 m/s | 37.5 | 39 | 40.5 | 42 |
| Charge timer | 7 s | 6.5 s | 6 s | 5.5 s | 5 s |
| Horn timer | 14 s | 14 s | 10 s | 10 s | 10 s |
| Second wind | no | half the time | always | always | always |
| Beam colour | white-gold | amber | orange-red | crimson | crimson |

- **Second wind**: after a charge that ends in SPENT, the copy locks again at once from where it stopped (0.8 s, fixed for the last 0.4 s) and charges a second time before it is SPENT. A stun cancels it.
- **The lock token**: only one Dawn may start a lock within any 2.0 s. With three alive, a lane arrives about every 2.2 s, in turn, never two at once. Copies stalk on different quarters: the first two on the rear quarters, the third dead astern, the fourth and later ahead on alternate sides.
- A Dawn that charges into another stuns both. Two lanes that cross are an opening, not only a threat.

### How a maxed build with deep Knowledge wins

Each chassis stat removes one of the things that make it unbeatable:

- **Top Speed** (tier 5 with full Knowledge is about 43 m/s) outruns the stalk, so the player chooses the range and where the fight happens.
- **Nitro Tanks and Nitro Burn** make a dodge available on demand: a burn straight across the lane.
- **Max Health** (about 170 before armour mods) survives two charges and the chip damage between.
- **Tyre Heat** makes enough smoke to hide the car at every lock and to keep the escort dying.
- **Scrap Pull**, and staying out until 30:00, means arriving at about level 40 with four weapons at tier 6 and two or more evolutions.

The fight itself:

1. Be in the Spires (path km 14-22) or beside the railway when the light comes up. Both have things to stun it on. Stay within a few kilometres of the border outposts so that parking is still the way out.
2. Put a spire, a depot or the War Train behind the car as the lock begins. Step out of the lane in its fixed half second, or lay smoke between and let it charge blind.
3. It hits and is STUNNED: 600 from the crash, then 3 s at 150% from every weapon and from the smoke of a ring drifted round it.
4. If it misses everything it is SPENT: 2.6 s at 100%.
5. Back off before the horn, keep the escort thinned, and repeat. One cycle is about 10 s.

A build that does about 250 damage a second to one target takes roughly 2,200 a cycle and kills the first copy in about 3.5 minutes, just inside the four it has. Starting values only: tune the health so that the benchmark's `loadout=max` car, stunning it every cycle, kills copy 1 in 150-210 s, and the census's median minute-20 loadout would need more than 8 minutes.

### Death, rewards and leaving

- **Death**: the disc shatters lamp by lamp, the hull burns from the furnace forward for 2 s, then it blows up (the War Rig's death, larger). The western light dims by one copy's share.
- **At once**: a scrap jackpot worth 4 levels at the car's level, and 2 repair crates.
- **At the next outpost**: 6 bonus upgrade points for the first copy killed in the round, 8 for the second, 10 for each after that (`RunState.pending_bonus_points`).
- **For good**: the first kill unlocks `plains_path` and `plains_rail` as starting outposts, as the plan says.
- **Parking**: at 150 m from an open outpost's gate a Dawn kills its lamps, stops, and backs away into the dark. It is removed once off screen.
- **Borders**: a Dawn follows the car across the border and stays until it is killed or the car parks.

## 6. The railway here

The Desert is where the railway is introduced, so the line is gentler and more legible here than anywhere after.

- **The railhead**: at path km 4.5 (anywhere from 3 to 6), the path passes 40 m south of a depot with no hoard and no repair crate. The track begins here at a buffer stop under the engine shed. Dressing, all cheap: sand drifted over the first 30 m of rail, a dead handcar on the track, and a signboard on two poles with two painted arrows, a rail symbol pointing north-east and a tyre track pointing east.
- **Beside the path first**: for its first 400 m the line runs 30-60 m north of the path, so the player sees rail and path side by side. Then it bears north-east.
- **Where it goes**: it swings up to 3 km north of the path and ends at `plains_rail` on the border. It is one line, not today's three, and it never crosses the path after the railhead.
- **Depots**: four with hoards, at about 3.5, 8, 13 and 18 km of track from the railhead. Their hoards are worth 1.5, 2, 2.5 and 3 levels at the level they are found (today: 2, 3, 4 and so on). Reason: they are now certain finds on a known route, not luck, and the rail route should pay more than the path without doubling a round's levels. Each still holds a repair crate.
- **The War Train**:
  - No train before the car has taken the first hoard. The first one arrives 20 s after that, from astern, as today. Taking their scrap is what brings it.
  - After that, one every 75-110 s while the car is within 240 m of the line (today 60-95 s).
  - Trains never run west of a point 400 m east of the railhead. One reversing that far stops there.
  - Train strength grows per train within the round, as today.
- **At night**: the train carries no lamps today and would be invisible at midnight. It needs a headlamp on the locomotive (one `lamp_beam`, one head glow), firebox glow in the cab, and a tail glow on the last wagon, on with the other lamps from twilight. This is wanted in every biome.
- **The Dawn and the train**: the train's hull is hard scenery to a charging Dawn (section 5).
- **What the rail route is**: fewer raiders are met head-on (no roadblocks, no path gates), the hoards pay more than the path's gates, and the train is on the car for most of it. Dust devils and all waves apply off the path as on it; spawn sectors follow the car's own heading when it is more than 300 m from the path.

## 7. The outpost: `desert_path`, Last Pump

Every Desert run starts here. Nobody ever arrives here: it is the west end of the road, so its garage never shows a payout or weapons being stripped. The car on show is always the bare level-1 car, wearing its chassis and Knowledge parts. That makes it the simplest of the fifteen to build.

The fifteen keepers and garages were edited as one set after the briefs were written; `design/CAST.md` has the whole cast and says how each differs from the ones most like it.

In the world it is a roadside fuel station from before: a flat canopy on four posts over two dead pumps, a cinder-block workshop, a water tower on a steel frame, and a ring of `wall` props with two `tower` props either side of a boom gate on the east side. The path leaves through the gate between the avenue of paired poles.

### The garage

The workshop of the fuel station, at the start of a morning.

- **Room**: one bay, 9 m wide, 12 m deep, 4.5 m to the trusses. Cinder-block walls painted cream to shoulder height and sun-faded teal above, flaking to grey block. A corrugated tin roof on rusted steel trusses, with a few sheets missing so that shafts of light come down. Oil-stained concrete floor.
- **The car** stands in the middle of the bare floor, inside a ring of worn yellow paint 5 m across. The concrete inside the ring is darker than the rest: every car she has sent east stood here and dripped. The orbit camera turns about the ring's centre. (Not a turntable. The only turntable in the fifteen garages is at `plains_rail`.)
- **The door**: the whole east wall is a roll-up door, fully open. Through it, in order of distance: the boom gate and its two gun towers of tyres and sheet metal, the path running east between paired poles until it drops over a dune, heat haze, and pale sky. The sun is up and to the right of the door, so light rakes across the floor toward the car.
- **North wall, the tally wall**: covered from floor to truss in chalk tally marks in fives, hundreds of them, older ones ghosted and newer ones white. A chalk stub hangs on a string. If cheap, the newest marks count the player's runs (from `Profile`); if not, a fixed pattern.
- **South wall**: a workbench with a vice, a pegboard of tools drawn round in paint, a stack of four tyres, a chain hoist hanging from a truss, and a row of spare steering wheels on nails, each bound in a different colour of tape.
- **By the door**: an old glass-globe hand-cranked fuel pump brought indoors, and a blue water drum with a tin cup on a chain.
- **Above the bench**: the station's old sign, the letters LAST PUMP in sheet metal, the second P hanging crooked.
- **Light**: a warm key from the door and the roof gaps, dust motes in the shafts. Shadows are filled violet-teal, as the painted style fills them outdoors. One caged work lamp over the bench, off.
- **Materials**: the room is painted scenery (`scenery_painted`) and the car is cel-shaded with its ink line, so the car is the sharpest thing in the room.
- **Camera**: orbit radius 6-9 m, pitch 5° to 50°, full circle. Walls are single-sided and culled from behind, so whichever wall is between the camera and the car is not drawn. Reason: a full orbit with no camera collision to write.
- **Sound**: wind through the roof, the sign ticking against the wall, a radio playing static with no station.

### The keeper: Tally

- **Name**: Tally. Nobody at Last Pump uses another name for her.
- **Role**: keeper of Last Pump and its only mechanic. She trains the drivers, numbers them, and sends them east. Knowledge, the permanent training in the plan, is diegetically hers.
- **How she stands to the drivers**: she is their teacher and she counts them. Of the fifteen keepers she is the one who gives a driver a number and says it aloud, and the only one with a tally wall. (The other count is at the far end of the road: the lamplighter at `hell_path` hangs a lamp for each driver who reaches her and never says a number. Nobody has ever set the two counts side by side.) She is a new player's first friend, and the plainest and sanest voice in the cast; the keepers get stranger from here down.
- **Age**: 61.
- **Look**: a lean, weathered woman with deep brown, sun-lined skin and cropped grey hair under a faded orange headscarf marked with old oil. Nothing else on her head: no goggles, no cap. Her left eye is clouded pale; the right is dark and steady. Hers is the only blind eye in the cast. A stub of chalk behind one ear. A sleeveless grey mechanic's coverall with a hand-stitched number patch that reads 00. Forearms dusted with chalk over grease.
- **Temperament**: dry, exact, unhurried. She is kind in a way that comes out as instruction. She has trained herself not to get attached to drivers and has not quite managed it.
- **How she talks**: short declarative sentences, present tense, straight to the driver. Distances and times as numbers. She calls the driver "Driver" or by number. She never raises her voice and never wishes anyone luck. One deadpan remark per conversation at most.
- **What she wants**: for one of her numbers to send word back from the end of the road. No one has. Under that, and never asked for: the Dawn put out. It is why her left eye is white.
- **Portrait, for the painter**: head and shoulders, three-quarter view facing right toward the open door. Warm morning light on the right side of her face, cool teal shadow on the left, where the pale eye sits in shade and still catches a point of light. Behind her, the tally wall out of focus, chalk marks as loose white strokes. Gouache, visible brushwork, the same violet in the shadows as the dunes. Her expression is the moment before she decides someone is worth explaining things to: mouth level, one eyebrow slightly up. The orange scarf is the strongest colour in the picture.

Three sample lines:

1. First visit by a new driver, which makes it the first thing a new player hears: "Morning, Driver. You're number {n}. Road goes east. The smoke off your tyres does the killing, so drive it sideways. That's the lesson. Go and get the rest."
2. From her queue, on the clock and parking: "Next gate is twenty-six kilometres on. Roll in slow and they open up. Be inside before full dark. I mean that more than the other things I say."
3. From her queue, on the Dawn: "If your shadow gets out in front of you at night, that isn't morning. I looked at it once. Once is the number."

Her twelve queued conversations, one topic each, in order, so that the first six visits cover the lesson:

1. The lesson (line 1 above, then: the poles mark the road, amber eyes on them after dark).
2. Gaps: two rocks with a line between them pay more sideways than straight.
3. The clock and parking (line 2).
4. The railhead: about five kilometres out the rails start; it is the other way east, richer and worse.
5. Outposts take what was bolted on as payment and send the driver on bare, the way she is sending this one.
6. Dust devils: feed one smoke and it carries it for you.
7. The gold one runs east; chase it.
8. Rings on the sand: that is where it comes up, so do not be the middle of it.
9. The wall: what the marks are. She does not cross any out. She only stops adding to them.
10. Her patch: 00 was before she started counting.
11. The Dawn (line 3).
12. What she wants: word back from the end of the road, if there is one.

Because nobody arrives here, her one-off lines react to **the run before**, not to this one. Triggers she needs, all read from `Profile`: the last driver died before the railhead; died after midnight; killed a False Dawn; reached Urban or further; won the run; and this is the very first run on the profile. For example, after a death before the railhead: "The last one made four kilometres. You're allowed to beat that."

## 8. Build notes

### Reuse, no new behaviour

- Every raider, specialist and monster, with today's specs, AI, models and warnings.
- The ground look, the day-to-midnight moods and the lamps.
- All 16 props, ruins, barrels, lying scrap and drift gates.
- Rails, depots and the War Train.
- Ground rings (`MonsterSystem._mark`, `SpecialRaiders._push_dual_ring`), the rally buff, `SmokeSystem.shockwave`, `obscuration_along_ray`, `lamp_beam`.

### New, cheapest first

1. **The sheet as data**: the Desert's `WAVES`, `QUOTAS`, event times and sizes from section 3, in `scripts/biomes/desert.gd`. Numbers only.
2. **Scrap Hauler flees along the travel heading**; **carriers capped at 6 pods**. One line each.
3. **Stretch scatter tables** (Apron, Boneyard, Spires, Fade): four weight tables and four ruin and gate rates.
4. **`pathPole`**: the pylon mesh with a flag and a self-lit reflector.
5. **Railhead dressing**: buffer stop, handcar, signboard, sand over the rails.
6. **Roadblocks**: a placed layout of existing props with sleeping raiders and a gate.
7. **Dust devils**: one script, one small mesh set (section 4).
8. **False Dawn**: one model, one state machine in `scripts/biomes/desert_nemesis.gd`, the lane mark, per-copy numbers (section 5).
9. **Last Pump's garage scene and Tally's portrait** (section 7), for the garage area.

### Needed from shared systems, not in the code today

Spawner and biome framework:

1. Wave rows, quotas, event schedules, boss lists and quiet windows read from the `Biome`, not from `Spawner` constants.
2. Spawn sectors relative to `Route.travel_heading_at()` (or to the car's own heading when it is more than 300 m from the path), with a placement role per kind (meets, hunts, flees) and "ahead, on or near the path" as a placement.
3. Recycling of raiders left more than 140 m behind along the travel heading, bosses and specials included.
4. Slipstream for hunters astern (×1.35 until within 40 m).
5. An alive cap of 100 that counts burrowed worms, pods and nemeses, with packs and specials taken out of the field's allowance.
6. The nemesis schedule: 30:00 and every 240 s, passing the copy number to the biome; flat health and damage that skip the clock's scaling; on death the jackpot, `RunState.note_nemesis_killed`, bonus points and the unlock.
7. A per-frame hazard hook on `Biome` (clock, car, world, smoke, enemies) for the dust devils.
8. From script: kill a raider as a crash, and set a raider's `blind`, `reel`, `spin` and `knock` so that they hold for the frame.
9. A census bot that drives the path at design pace and prints level by minute.

World and route:

10. A dirt-path layer in the ground shader (width, colour, ruts, feathered edge) and props placed at intervals along the path.
11. Scatter tables, ruin rate and gate rate chosen by distance along the path.
12. Set-pieces placed at a path distance: path gates, scrap breadcrumbs, roadblocks, the railhead.
13. `Route` queries: the path distance of a point, the point and heading at a path distance, and the same for the railway.
14. A single railway that starts at a buffer stop, with depot positions and hoard sizes set per biome, and trains barred from the track's west end.
15. Outposts that drive off pursuers, the nemesis included, and a beacon on each that is visible at dusk from 600 m.

Look, HUD and car:

16. A light override in `WorldLook` for the nemesis: direction, colour and strength of a low directional light with shadows, at a time when the sun is off.
17. A lane mark: a ground strip 6 m by 120 m in the style of the existing closing rings.
18. A `nemesis` threat chip and icon.
19. Lamps on the War Train from twilight.
20. One way for hazards to push the car: a yaw kick, a speed factor, and a rear-grip factor for a time. The worm and the bomber each do this their own way today.

Run spine and dialogue:

21. `Profile` keeps a count of runs and a summary of the last one (biome reached, path km reached, cause and clock time of the end, nemeses killed), for a starting keeper's lines.
22. `{n}` in a dialogue line is replaced by the driver's number (the run count).
23. Depot hoard sizes and the War Train's first appearance settable per biome.

### Checks for whoever builds it

- `tools/bench.gd ... enemies=100 blasts=50` with three charged dust devils and two Dawns alive stays inside the frame budget.
- The census holds the alive count at or under 100 for a full 36 minutes, and meets the levelling targets in section 3 within two levels.
- Screenshots at 0:00, 12:00, 17:00 and 30:00: the path and its poles read in all four, a dust devil reads at 150 m by day, and at 30:00 the car's shadow visibly points away from the Dawn.
