# Rainforest (biome 3 of 8)

Design brief for `scripts/biomes/rainforest.gd` and whatever only this biome uses. Read `design/PLAN.md` first. Numbers here are starting values for the first playable build; they are meant to be tuned, but every one is a decision, not a placeholder.

Names used below: **cover** is what kind of ground a spot is (path, verge, glade, open forest, thicket, rail cut). **Brush** is the collidable undergrowth. **Rootwalker** is the tree creature. **The Banyan** is the nemesis.

## 1. Feel

The Desert and the Plains are open: the player sees a threat coming and picks a line across empty ground. The Rainforest takes that away. The dirt path is a 9 m ribbon through a wall of green, it bends every few hundred metres, and green haze takes the top of the screen, so what is ahead shows itself about 50 m out. Off the path the ground fights the car: every bush is a thud, a lost 2 m/s and a tug on the steering. The fast way is the path, and the raiders know it.

What it asks of the driver:

- **Hold a line on a narrow road** and drift its bends, instead of circling in the open.
- **Choose when to leave the path**: to cut a loop, to shake path-bound raiders, to reach a logging camp, or to lay smoke where it hangs longest. The price is speed.
- **After dusk, keep moving.** The trees that wake are slower than a car on the path and as fast as a car in a thicket.

The mood through the round:

| Clock | Mood |
| --- | --- |
| 0:00 - 3:00 | Morning mist. Low white mist lies in the hollows (`PUFF_MIST` puffs, 1 per 40 m² in glades, drawn within 60 m). Soft green light, loud birds. Almost no raiders. |
| 3:00 - 8:30 | Day. Hot, saturated green, hard dapple on the ground, insects. Loggers' machines are the only threat. |
| 8:30 - 10:30 | The Downpour (section 4.3). Grey light, rain, thunder. Smoke washes out on open ground. |
| 10:30 - 12:00 | Steam and gold. The rain stops, mist rises off the path, the sun comes in low between the trunks. At 11:00 the first Rootwalker is standing on the verge. |
| 12:00 - 14:00 | Golden hour. Long violet trunk shadows across the path. Fireflies come out. Toads start calling. |
| 14:00 - 17:00 | Twilight. Lamps on. Trail markers and foxfire mushrooms begin to glow along the path. Highway patrols come up the path with their lamps lit. |
| 17:00 - 27:00 | Blue dusk. Moonlight comes through the canopy as blue blotches. Raiders thin out; the forest takes over. |
| 27:00 - 30:00 | Towards midnight. Near black. The path is a line of marker lights; the only other lights are lamps, fireflies around trees that are alive, and pairs of eyes. |
| 30:00 | The Banyan. |

Sound, for whoever does it: bird and insect beds by time of day, rain, a wooden creak when a Rootwalker wakes, leaf-thrash for brush hits (lighter and wetter than the desert plant thud).

## 2. Ground and obstacles

### 2.1 Cover

Every spot of ground has one cover class. The biome answers `cover_at(x, z)`; the classes come from distance to the path and the railway first, then from a noise field (wavelength about 90 m, so patches are 40-140 m across).

| Cover | Where | Brush per m² | Ferns per m² | Canopy trees per m² | Giant trees per m² | Car speed, flat out |
| --- | --- | --- | --- | --- | --- | --- |
| Path | within 4.5 m of the path centreline | 0 | 0 | 0 | 0 | 33 m/s (100%) |
| Game trail | within 1.5 m of a trail centreline | 0 | 0 | 0 | 0 | 33 m/s if the line is held |
| Verge | 4.5 - 10 m from the path | 0.004 | 0.03 | 0 | 0 | 32 m/s |
| Rail cut | within 14 m of the railway | 0 | 0.01 | 0 | 0 | 33 m/s |
| Glade | 20% of the rest | 0.002 | 0.01 | 0 | 0 | 32 m/s |
| Open forest | 45% of the rest | 0.012 | 0.02 | 0.0020 | 0.0010 | about 27 m/s (82%) |
| Thicket | 35% of the rest | 0.045 | 0.035 | 0.0030 | 0.0012 | about 18 m/s (55%) |

A chunk is 64 x 64 m (4096 m²), so a chunk of pure thicket holds about 184 brush, 143 ferns, 12 canopy trees and 5 giant trees. An average chunk away from the path holds about 88 brush and 95 ferns.

How the speeds come about. The car's engine gives `13 x (1 - (v/33)²)` m/s². Brush is rooted and torn out through `Roots.strain`, which already takes `tear / mass` off the car's closing speed and twists its yaw (`PLANT_TWIST`). With the car's swept width of about 4.5 m against a bush, driving at `v` through brush of density `d` costs `d x 4.5 x tear x v` m/s². At thicket density that balances the engine at about 18 m/s, at open-forest density at about 27 m/s. These two figures are the tuning targets: if the plant numbers change, keep 55% and 82%.

- **Nitro cuts through.** On nitro (+21 m/s² thrust) a thicket holds the car to about 45 m/s instead of 48. Nitro is the machete, and it is a limited one.
- **The Ram Plow is a brush-cutter.** `Roots.strain` already divides the loss by the plow's mass. Tier 1 (mass 2.8) raises thicket speed to about 26 m/s, tier 6 (mass 7.0) to about 30 m/s. No new code; say so on nothing, let the player find it.
- **Brush never damages the car.** It costs speed and steering only.

### 2.2 What blocks, what slows, what breaks

| Thing | Model | Collision | Behaviour |
| --- | --- | --- | --- |
| Giant tree | `spire` slot of `BiomeProps._rainforest` (exists) | hard, radius 3.45 x scale | Blocks. Never breaks. Hurts like a wall. Never within 14 m of the path centreline. |
| Mossy boulder, boulder cluster | `rockA`, `rockB` slots (exist) | hard | Blocks. |
| Fallen log | **new**: cylinder 0.9 m thick, 7 m long, moss blob on top | hard, three colliders of radius 0.6 in a row | Blocks. One per 2 chunks in open forest and thicket, never on the path. |
| Canopy tree | `deadTree` slot (exists), scale 0.9 - 1.6 | rooted, hold 10 x scale², tear 5 x scale² (today's dead-tree roots) | Breaks, at a heavy price: a full-speed hit tears it out and costs 4 - 13 m/s. Below the hold speed the car bounces off. Becomes a loose body as today. |
| Broadleaf | `cactus` slot (exists) rebuilt without its underground roots, which a shredded plant never shows: about 96 triangles. Scale 0.8 - 1.3 | brush, collider radius 0.45, hold 6 x scale², tear 3.2 x scale² | Slows. One brush plant in five. |
| Bush | **new prop, existing mesh**: `BiomeProps._hedge` with the rainforest leaf colours, its three blobs built at icosphere detail 0 (60 triangles, not 240), at scale 2.0 - 2.8 | brush, collider radius 0.8 x (scale / 2.4), hold 3.0, tear 2.2, both x (scale / 2.4)² | Slows. Four brush plants in five. The thud of the biome. |
| Fern | `shrub` slot (exists), cut from 7 fronds to 5 and its core blob to detail 0: 80 triangles | none, and no loose body | Dressing only. It is what makes the floor look full between the brush. |
| Pebble | `pebble` slot (exists) | none | Dressing. |
| Stump | **new**: cylinder 1.0 m across, 0.5 m high, pale cut top | hard, radius 0.5 | Low obstacle. Only in logging camps, along the edges of the rail cut, and in the logged-out last 1.5 km. |
| Log pile | **new**: three logs stacked, 7 x 2.2 m | hard, three colliders of radius 1.1 | Blocks. Logging camps and roadblocks. |

Wrecks, tyre stacks, shacks, walls and pylons are not scattered in the forest. Shacks and wrecks appear only in logging camps.

**Brush shreds; it does not uproot.** A torn bush or broadleaf is not turned into a loose body. Its instance is hidden, a burst of 6 leaf scraps flies off (pooled, at most 24 bursts alive), `_burst_soil` fires at half size, and a flattened stub (a dark green disc 0.2 m high, no collider) is left so the lane the car cut stays readable. Brush the car has shredded stays shredded for the round.

**Low speed.** A bush holds below 3 m/s and a broadleaf below 6 m/s, so a car that has stopped in a thicket can bump brush without tearing it. It takes 0.25 s of throttle to get above the bush's hold. The back dash and nitro both go straight through.

### 2.3 The path

- Bare dark earth (`low_ground` of the rainforest look) with two paler ruts, 9 m wide, against the green. By day it reads by colour and by being the only ground with nothing on it.
- **Trail markers**: a stake with a strip of pale tin, every 40 m on alternating sides, 5.5 m from the centreline. No collider. Self-lit from 14:00 (vertex alpha below 1, as street lamps do), so at midnight the path is a dotted line of lights.
- **Foxfire mushrooms**: clusters of 3, self-lit pale green, 1 per 25 m along the verge, on from 14:00. Reuse the Subterranean mushroom mesh.
- **It winds.** Lateral wander of about 220 m over 700 - 1100 m, plus a bend of 30 - 70 degrees every 150 - 300 m. That makes about 26 km of path over the 22 km span, and gives a drift every 6 - 10 seconds.
- **Cutting a loop is a fair bet, not a free one.** The tightest loops are 1.45 times as long as the straight line across them. Across open forest the cut is about 19% faster than the path; across thicket it is about 20% slower. The player has to read the ground from the path's edge: bright ground with gaps is open forest, a dark solid mass of bushes is thicket.
- **Game trails**: narrow animal tracks, 3 m wide, clear of brush, with canopy trees right at their edges. One crosses about 60% of loops, leaving and rejoining the path at an angle of 30 - 50 degrees. A driver who can hold a 3 m line gets the whole shortcut at full speed.
- **Roadblocks**: about 8 a round, on the path. Two log piles with a 6 m gap between them, set at a bend. They are ordinary drift gates (`DriftGate`) and pay as one. From 5:00 each has a 50% chance of a Log Truck parked behind it.
- **Logging camps** (this biome's ruins): about one per 1.5 km, 60 - 200 m off the path at the end of a 5 m spur track. A glade 40 m across with 12 - 20 stumps, 2 log piles, a shack, sometimes a wreck, 5 - 6 scrap, and a repair crate 35% of the time.
- **The east end.** The last 1.5 km is logged out: thicket share falls to zero, canopy trees give way to stumps, and no Rootwalker is seeded here. Over the final 400 m (`Route.BORDER_BLEND`) the dirt turns to gravel, then to the cracked asphalt of the Highway, with the first car wrecks on it. The Suburban outposts stand beyond.

### 2.4 The canopy and the camera

There is no modelled canopy layer. The canopy is the `canopy_dapple` shade already painted on the ground, plus the crowns of the trees that stand there. Three rules keep the car and the raiders in view:

1. Giant trees keep 14 m from the path, canopy trees 10 m, so on the path nothing is ever between the camera and the car.
2. **Crown cut-away** (new, in the scenery shader): any scenery fragment more than 4.5 m above the ground and within 12 m of the car on the ground plane is dithered down to 30% coverage. One vec3 uniform, no extra pass.
3. Raiders behind a trunk or crown already show as grey silhouettes (`enemy_silhouette.gdshader`). Nothing new.

Haze. The camera sits 78 - 102 m from the car and looks steeply down, so the screen shows about 57 m of ground ahead of the car, 33 m behind and 70 m to each side, and the Desert's fog (125 - 320 m of depth) hardly touches any of it. Here the fog is tied to the camera's distance `D` from the car: it begins at depth `D + 5` and is full at `D + 60`, in the rainforest `haze_tint`. The car is always clear, the ground 30 m ahead is a quarter lost, and the top edge of the screen is two-thirds lost. To the sides the depth barely changes, so there the trees do the hiding. Roadblocks carry a marker stake on each log pile so they show through the haze.

### 2.5 Keeping density affordable

Thicket brush is denser than anything the Desert has by about 15 times, so it is drawn and collided differently from desert plants:

- **Only the car collides with brush.** Brush is kept out of the root and collider grids that are synced to `FastWorld`, in a brush grid of its own that only `_plough_through_plants` queries. Raiders never avoid it, never shove it and never trigger `may_shove_fast` because of it. The cost is one grid query a frame, whatever the head-count.
- **Raiders are slowed by cover, not by collisions** (section 3.2): one table lookup per raider every third frame.
- **Brush and ferns exist only in chunks that come within 80 m of the car**, which covers the screen with a margin: 9 to 16 chunks, 12 as a rule. Trees and rocks keep today's 5 x 5. That is about 1,050 brush and 1,150 ferns alive as a rule, and at most 1,400 and 1,500.
- **No loose bodies from brush** (section 2.2), so `LooseSystem.MAX_BODIES` (56) is left for canopy trees, logs and wrecks.
- **A shred is one instance write.** Brush and ferns have a MultiMesh per chunk, so hiding one plant is a single `set_instance_transform`, not a rebuild of every instance of that prop as `_rebuild_instances_of` does today, and chunks off screen are culled whole. About three chunks' worth is on screen at once.
- **Neither brush nor ferns cast shadows.** The ground's dapple is the shade.
- **Budgets to hold in a GPU probe**: undergrowth about 160,000 triangles alive as a rule and 220,000 at most, of which about 50,000 are on screen; cover map 16 x 16 bytes per chunk (one byte per 4 m cell), built when the chunk streams in and used for placement, raider slowing, smoke and the train's sight.

## 3. Raiders

Two kinds of people use this forest: the **loggers** (trucks, burn crews, the Feller) who made the path and stay on it, and the **trail gangs** (trail bikes, swamp buggies, tappers) who live under the trees. From twilight, **highway patrols** come up the path from the east.

### 3.1 Variants

Each is a base kind plus exactly what is listed. Anything not listed is the base kind's value in `EnemySystem.build_specs()`. Register them the way `firebike` is: `kind` stays the base, `id` is new.

| Id | Base | Look | Changed numbers | Changed habit |
| --- | --- | --- | --- | --- |
| `trailbike` | `bike` | Mud-brown dirt bike, knobbly tyres, rider in a rain cape; the thrown pipe is a machete | hp 9 (8), speed 22 (24), cover factor 0.9 | none |
| `swampbuggy` | `buggy` | Buggy on four balloon tyres, snorkel, moss-green | hp 32 (26), speed 17 (18.2), mass 0.75 (0.6), cover factor 0.85 | none |
| `logtruck` | `truck` | Flatbed with a chained stack of three logs | hp 120 (110), cover factor 0.9 | When wrecked, its three logs spill as loose bodies (mass 0.5, 7 m long) that lie where they stop for the rest of the round, or until 6 are down, when the oldest rots away. |
| `burncrew` | `bomber` | The Nitro Bomber repainted soot-black with a drip torch on the nose | cover factor 0.7 | Its blast shreds all brush inside the blast radius and leaves ground fire there for 3 s (the train molotov's fire patch). Lured into a thicket, it clears one. |
| `tapper` | `firebike` | Rider with a yoke of white latex pots | none; cover factor 0.9 | Throws a latex pot in place of a molotov, same arc, ring and spread. A direct hit does the molotov's 5 damage. The pot leaves a white pool of radius 3.2 m for 6 s that does not burn: a car in it has engine force x 0.5 and top speed x 0.6. Raiders are not affected. |
| `toad` | `camel` | Car-sized warty toad, moss-backed; its throat sac glows pale yellow from 14:00 | hp 160 (190); keeps 14 - 28 m off (22 - 40); longest spit 34 m (48); spit in the air 0.9 - 1.3 s (1.05 - 1.5); cover factor 1.0 | none. It hops, which is animation only. |
| `peccary` | `scarab` | Bristly grey bush pig, tusks | hp 11 (9), speed 26 (29), mass 0.4 (0.25) | A stampede runs along the path towards the car, 3 abreast, instead of across the car's bows. |
| `feller` | `rig` | Yellow feller-buncher: a tracked cab with a saw head on a boom, half its paint gone | hp 1000 (900), cover factor 1.0 | Shreds all brush within 4 m of itself as it drives, leaving a cleared lane 8 m wide that the player can use. It already tears out canopy trees by mass. |

Used unchanged: `bike` (cover factor 0.5), `interceptor` (0.45), `drummer` (0.6), `carrier` (0.6; its pods hatch `trailbike`), `hoarder` (0.5; see events).

### 3.2 How they get through the forest

- **Cover factor.** A raider's top speed is `spec.speed x lerp(1.0, factor, c)`, where `c` is 0 on path, trail, verge, glade and rail cut, 0.3 in open forest and 1.0 in thicket. So a stock bike does 24 m/s on the path and 12 m/s in a thicket; a trail bike does 22 and 19.8. Applied after the native enemy step: if the raider is faster than its cap, its velocity is eased down to the cap at 6 /s. The lookup is the cover map, done for each raider every third frame.
- **Path-bound kinds** (`bike`, `interceptor`, `logtruck`, `drummer`, `carrier`, `feller`, `hoarder`, `burncrew`) are spawned on the path, 95 - 120 m ahead of or behind the car along it, and aim for the nearest path point whenever they are more than 25 m from the path and the car is on it.
- **Forest kinds** (`trailbike`, `swampbuggy`, `tapper`, `toad`, Rootwalkers) are spawned 95 - 115 m out to the sides and ahead, in open forest or thicket, and come straight through the trees. The native steering already takes them round trunks and rocks.
- **Trees finish what smoke starts.** A blinded raider stops seeing obstacles (`BLIND_SIGHT_LOSS`), and a raider that hits a hard collider takes speed damage (`ENEMY_SOLID_*`). Both exist today; in a forest of trunks they make smoke far more lethal to fast raiders than it is in the open. No change, but it is the reason head-counts here are lower.

### 3.3 Wave sheet

`[field, roster]` per minute, as `Spawner.WAVES`. The field is capped at 84 and the whole biome at **110 enemies alive**, specials and event packs included: waves only top up to whatever room is left under 110. On the Rainforest baseline (the framework's biome scaling; if it has to be authored here, health x 1.55 and damage x 1.3 over the Desert's), with today's growth over the clock on top.

| Min | Field | Roster (kind weight) | What changes |
| --- | --- | --- | --- |
| 0 | 3 | trailbike 1 | |
| 1 | 10 | trailbike 4, bike 1 | Stock bikes, on the path |
| 2 | 18 | trailbike 3, bike 2, swampbuggy 1 | Swamp buggies |
| 3 | 26 | bike 3, swampbuggy 2, burncrew 0.6 | Burn crews; tapper quota; first boss |
| 4 | 34 | trailbike 4, swampbuggy 2, burncrew 0.7 | |
| 5 | 28 | swampbuggy 3, logtruck 1.5, burncrew 0.6 | Log trucks; the field dips |
| 6 | 42 | trailbike 5, bike 2, burncrew 0.8 | Stampedes begin |
| 7 | 50 | trailbike 3, swampbuggy 2, logtruck 1 | Carrier quota |
| 8 | 44 | swampbuggy 3, logtruck 2 | Downpour from 8:30 |
| 9 | 48 | swampbuggy 3, trailbike 2, logtruck 1, burncrew 0.4 | |
| 10 | 60 | trailbike 5, bike 2, swampbuggy 1 | Rain ends 10:30; surge |
| 11 | 54 | trailbike 3, swampbuggy 3, logtruck 1, burncrew 0.8 | First Rootwalker at 11:00 |
| 12 | 44 | trailbike 3, swampbuggy 2 | Dusk dip; toad and Rootwalker quotas |
| 13 | 54 | trailbike 4, swampbuggy 2, logtruck 1, burncrew 0.7 | |
| 14 | 62 | trailbike 4, bike 2, interceptor 1 | Interceptors; groves; Grandfather |
| 15 | 56 | swampbuggy 2, logtruck 2, interceptor 2 | |
| 16 | 70 | trailbike 5, swampbuggy 2, burncrew 1 | |
| 17 | 76 | trailbike 3, swampbuggy 2, interceptor 2, burncrew 0.7 | |
| 18 | 68 | swampbuggy 3, logtruck 2, interceptor 1 | |
| 19 | 80 | trailbike 4, swampbuggy 2, logtruck 1, interceptor 1 | |
| 20 | 72 | trailbike 5, swampbuggy 2, burncrew 1 | |
| 21 | 80 | trailbike 3, swampbuggy 2, interceptor 2, burncrew 0.7 | |
| 22 | 72 | swampbuggy 3, logtruck 2, interceptor 1 | |
| 23 | 84 | trailbike 4, swampbuggy 2, logtruck 1, interceptor 1 | Peak |
| 24 | 72 | trailbike 4, swampbuggy 2, interceptor 1 | The raiders start to leave the forest to the trees |
| 25 | 66 | swampbuggy 3, logtruck 2 | |
| 26 | 70 | trailbike 5, burncrew 1 | |
| 27 | 62 | trailbike 3, swampbuggy 2, interceptor 2 | |
| 28 | 66 | swampbuggy 2, logtruck 2, interceptor 1 | |
| 29 | 60 | trailbike 4, swampbuggy 2 | |
| 30 on | | rows 26 - 29 repeat (`WAVES_LOOP = 4`) | The Banyan, and a copy every 4 minutes |

Debuts for the debug clock: Swamp buggies 2:00, Scrap Hauler 1:45, Burn crews 3:00, Tappers 3:00, the Feller 3:00, War Drummers 4:30, Log trucks 5:00, Stampedes 6:00, Bike Carriers 7:00, Downpour 8:30, Rootwalker 11:00, Toads 12:00, Interceptors 14:00, Groves 14:00, Grandfather 14:00, the Banyan 30:00.

### 3.4 Quotas

As `Spawner.QUOTAS`: kind, from, head-count at first, head-count when full, full at, respawn, warning.

| Kind | From | First | Full | Full at | Respawn | Warning |
| --- | --- | --- | --- | --- | --- | --- |
| `tapper` | 3:00 | 1 | 5 | 14:00 | 6 s | none |
| `drummer` | 4:30 | 1 | 2 | 14:00 | 20 s | `drummer`, first time |
| `carrier` | 7:00 | 1 | 1 | 7:00 | 26 s | `carrier`, first time |
| `toad` | 12:00 | 1 | 3 | 20:00 | 16 s | `toad`, first time |
| `rootwalker` | 12:00 | 1 | 8 | 30:00 | 14 s | none: they are seeded dormant (section 4.2) |

### 3.5 Events

| Event | From | Every | What |
| --- | --- | --- | --- |
| Scrap Hauler | 1:45 | 105 s | Stock `hoarder`, but it flees **along the path** ahead of the car, a road chase. Forced off the path it is at half speed and easy to catch. |
| War party | 1:05 | 65 s | Two in three are **trail gangs**: `trailbike`, `4 + floor(t / 45 s)` up to 14, out of the trees on one flank. From 3:00 every third is a **tapper party** of 3 - 6. From 14:00 another third is a **highway patrol**: 3 - 6 `interceptor` up the path from ahead, lamps on. |
| Boss | 3:00 | 165 s | **The Feller**. From 14:00 it alternates with **Grandfather** (section 4.2), Grandfather first. |
| Stampede | 6:00 | 90 s | 10 `peccary`, one more for every 60 s past 6:00, up to 20. Warned 3.5 s ahead with the swarm warning. It comes down the path at the car; the answer is to get onto the verge or mow through it with smoke for the scrap. From 14:00 a stampede is always running away from a grove, so it is also a warning of what is ahead. |
| Grove | 14:00 | 150 s (110 s from 24:00) | 4 dormant Rootwalkers, one more for every 150 s past 14:00 up to 7, seeded 140 m ahead along the path: on both verges and, from 20:00, one standing in the path itself. No warning. They wake together. |
| Downpour | 8:30 | once | Section 4.3. |
| First Rootwalker | 11:00 | once | One dormant Rootwalker on the verge 130 m ahead along the path, 6 m from the centreline, alone. |

While an event pack or a grove is alive its head-count comes out of the 110, so the waves stand back for it.

Spawn distance in this biome is 95 - 120 m (`SPAWN_RING_MIN` and `MAX` are 115 and 140 today). That is just off screen in every direction, and with half the Desert's head-count a wider ring would only delay arrivals.

## 4. Unique mechanics

### 4.1 Undergrowth and still air

Undergrowth is section 2. The part that touches the weapon is the air.

Under trees nothing moves the air, so **smoke laid under cover hangs**:

| Where the puff is laid | Puff life | Puff growth | Upward launch |
| --- | --- | --- | --- |
| Path, trail, verge, glade, rail cut | x 1.0 | x 1.0 | x 1.0 |
| Open forest | x 1.25 | x 0.9 | x 0.8 |
| Thicket | x 1.5 | x 0.8 | x 0.6 |

Applied at emission in `_emit_tyre_smoke` from the cover under the wheel. A drift through a thicket leaves a low, dense wall that lasts half as long again. So the place where the car is slowest is the place where its weapon is strongest, and a player being chased down the path can dive into a thicket, lay a wall and let the gang drive into it and into the trunks behind it.

Other uses of smoke that are particular to this biome:

- **Smoke tells a tree from a Rootwalker** (section 4.2): a dormant one shivers when smoke touches it.
- **Rootwalkers stamp smoke away**, with `SmokeSystem.shockwave`, so a wall has to be re-laid.
- **Rain washes smoke off open ground** (section 4.3).

### 4.2 Rootwalkers

A tree that walks. It is the mid-sized canopy tree (the mesh in the `deadTree` slot) at scale 1.5, about 8 m tall, carried on four root-legs.

**Numbers** (before biome and clock scaling): radius 1.5, hp 280, walking speed 17 m/s, accel 8, turn rate 1.1 rad/s, mass 3.0, lash damage 22, scrap 22, cover factor 1.0. It walks through brush and canopy trees as if they were not there, and round giant trees and rocks. It carries no lamps.

**When they first wake.** None exist before 11:00. At 11:00 one is seeded on the verge. From 12:00 the quota seeds them 100 - 130 m ahead of the car, within 25 m of the path or of the car's line if it is off the path. Groves from 14:00. They are spawned by the spawner, not converted from scenery: they stand among the scenery trees and look like them.

**How to tell one from a tree while it sleeps.** A dormant Rootwalker is drawn with the painted scenery material, exactly as a tree is. The tells, strongest first:

1. **Trees do not grow on the verge.** No scenery tree stands within 10 m of the path centreline. A tree closer than that is a Rootwalker. This is the rule a player learns.
2. **Fireflies.** From 12:00, six firefly motes (self-lit specks) circle the crown of every Rootwalker, awake or asleep, and no other tree. At midnight this is the main tell.
3. **Eyes.** Two pale yellow-green knots on the trunk, self-lit, fade in over 0.5 s when the car is within 45 m.
4. **Rust-tipped crown.** Its lightest leaf colour is replaced by a dull red-brown. Visible in daylight, lost at dusk.
5. **It shivers in smoke.** When the smoke density at its position passes `SMOKE_THRESHOLD`, its crown shakes for 0.6 s and sheds leaves, and its eyes open. Smoke does not wake it.

**Waking.** It wakes when the car comes within 18 m, when it takes damage, when another Rootwalker within 40 m wakes, or 25 s after its eyes first opened. Waking takes 0.9 s: an amber crack ring of radius 5 m on the ground, a soil burst, a wooden creak, the eyes flare. At the end of it the creature switches from the painted scenery material to the cel-shaded mover material with its ink outline, so it changes from world to thing in front of the player. That switch is the game's own look rule doing the telling.

A car at full speed on the path covers 30 m while a verge Rootwalker gets up, so it is already 12 m past and pulling away, and a Rootwalker never catches a car doing 33 m/s. It catches cars that are fighting, bogged in latex, stopped at a roadblock, or in a thicket, where it is as fast as they are. After dusk the undergrowth is no longer a refuge.

**States.**

```
DORMANT --car near, hurt, neighbour woke, or timed out--> WAKING (0.9 s) --> STALK
STALK   --car within 9 m--> LASH_WINDUP (0.7 s) --> LASH --> RECOVER (2.6 s) --> STALK
STALK   --car 12-40 m away for 3 s--> PLANT (0.5 s) --> ROOT_OUT (root runs, locks, erupts) --> RECOVER (2.0 s) --> STALK
STALK   --in smoke for 1.5 s, stamp ready--> STAMP_WINDUP (0.5 s) --> STAMP --> STALK
STALK   --in smoke for 3.0 s without a stamp ready--> CHOKE (1.6 s, stands still) --> STALK
any     --hp 0--> FALLING (1.2 s) --> a log
```

**Attacks.**

- **Lash.** Within 9 m of the car it rears for 0.7 s; a wedge of 120 degrees and radius 9 m is drawn on the ground in amber in front of it. Then one sweep: 22 damage and the car is thrown sideways (the sandworm's `WORM_KICK` 12 and `WORM_KICK_SPIN` 2.4). It then stands rooted for 2.6 s. It turns at 1.1 rad/s, so a car that drifts round behind it during the wind-up is outside the wedge.
- **Root.** If the car stays 12 - 40 m away for 3 s it plants itself. A root runs underground from it towards the car as a moving mound and furrow (the sandworm's tunnel drawing) at 30 m/s, and locks a ring of radius 3 m ahead of the car for 1.3 s, fixed for the last 0.8 s (the sandworm's lock, shorter). The roots erupt in the ring: a car inside takes 12 damage and is **held** for 1.2 s (velocity damped at 14 /s, as a netted raider is). The back dash and nitro break the hold at once. The roots stay up for 3 s as a hard obstacle of radius 2.2. The Rootwalker stands still from planting until 2 s after the eruption, about 5.5 s in all, and that is the time to smoke it.
- **Stamp.** Once it has stood in smoke for 1.5 s it lifts a root-leg for 0.5 s and stamps: `shockwave(x, z, 12, 18)` blows the smoke off it, and a car within 6 m is pushed away at 5 m/s. No damage. Then it cannot stamp again for 6 s.

**How smoke, drifting and weapons answer it.**

- Smoke does full damage to it. The stamp clears one pass, so the answer is two: lay smoke, let it stamp, lay smoke again inside the next 6 s. Smoke it cannot stamp away for 3 s makes it **choke** and stand still for 1.6 s.
- It is not blinded by smoke (it does not see), so smoke does not make its lash or its root miss.
- **Fire burns it twice as fast**: ember smoke, the flamethrower, burning oil and ground fire do x 2, and a burn lasts twice as long. A burn crew's fire patch hurts it as well as the car.
- Frost slows and freezes it as normal, and a frozen one cannot stamp. Nets hold it half as long.
- Saw Blades do x 1.5; lightning (Static Coil, shock smoke) does x 0.5. These two need the damage type at the point of hurt, which only `train.gd` has today; if that is not cheap, drop them and keep the fire rule, which rides on status timers that already exist.
- Ramming the trunk hurts the car like a wall. With a Ram Plow fitted it is an ordinary ram.
- Driving: on the path, speed. Off the path, do not stop near one; drift round the wedge; treat a locked ring as a sandworm's.

**How it dies.** It groans, sheds its fireflies, and over 1.2 s topples away from the last thing that hit it. It lands as a log 7 m long (hard, three colliders of radius 0.6) and crushes raiders under the strip it falls on for 110 damage. It drops its scrap where the stump is. The log stays for the round, up to 6 fallen Rootwalkers; then the oldest rots away. A Rootwalker killed on the path leaves a log on the path.

A dormant Rootwalker takes a quarter of all damage and is a hard trunk to hit.

**Grandfather** (boss, from 14:00, alternating with the Feller). The giant tree (the mesh in the `spire` slot) at scale 1.0: 14 m tall, walking on its five buttress roots. Radius 3.4, hp 1100, walking speed 12 m/s, turn rate 0.7 rad/s, lash damage 34 over a wedge of 120 degrees and radius 14 m (wind-up 0.9 s), scrap 90. It sends three roots at once, 0.4 s apart, each locking its own ring. Its stamp is `shockwave(x, z, 20, 22)` every 8 s. It is announced with the boss warning and arrives awake. It falls as a log 20 m long, which blocks the path from verge to verge if it dies across it; the verge is passable. Crown cut-away matters most here.

**Cost.** Each Rootwalker is steered and drawn in GDScript like a camel: one trunk-and-crown instance posed with `Roots.lean_transform`, four leg instances, two eye quads, six firefly specks. At most 12 alive.

### 4.3 The Downpour

Once a round, 8:30 to 10:30. Thunder and a darkening of the light from 8:26.

- **Smoke**: puffs laid on path, trail, verge, glade or rail cut live x 0.5. Under open forest and thicket the still-air bonus is cut to x 1.1 and x 1.2. For two minutes the weapon barely works on the road and still works under the trees.
- **Grip**: on the path, `grip_front` and `grip_rear` x 0.88. The car slides earlier and further; raiders are unaffected.
- **Fire**: burn crews' ground fire and molotov fire last half as long.
- **Look**: rain streaks (one screen-space layer), the ground's `light_pigment` darkened 20%, haze full at 85 m.

This is the cheapest of the three mechanics and the first to cut if the build runs long.

## 5. The nemesis: the Banyan

Keepers call it **the Old Banyan**, or just **Her**.

**Look.** A strangler fig that has become a walking grove: five pale grey trunks standing in a ring 16 m across, joined 9 m up by arching limbs, 14 m tall. There is no leafy crown, only bare limbs hung with curtains of aerial roots and clusters of red figs that glow (self-lit), so at midnight it is a ring of pale pillars under red lights and nothing hides the car. Hanging in the middle of the ring, 2.5 m off the ground, is the **Heart**: an amber knot of sapwood 2 m across, the brightest thing in the forest.

**What it is made of.** The five trunks are hard colliders of radius 1.6 and cannot be hurt. The gaps between them are 4.5 m wide. Only the Heart takes damage, and anything that reaches it counts: smoke that is inside the ring, a blast, a bullet, a saw, fire. Ramming the Heart with the car does 60 and costs the car nothing, as a train's weak band does.

**Why it is nearly unbeatable.**

1. **It cannot be outrun.** It walks at 14 m/s. Whenever the car is more than 120 m away it sinks into the ground over 2 s and comes up 90 m ahead of the car on its heading, over 3 s, under a rumbling ring of radius 10 m. It stops 150 m short of an open outpost, so parking still ends the round.
2. **Regrowth.** Within 70 m of it brush grows on every kind of ground, the path included, at thicket density, and brush the car shreds there is back in 3 s. Near Her the car is held to about 18 m/s wherever it drives. Every dormant Rootwalker within 90 m wakes.
3. **The Heart heals.** After 4 s without damage it regenerates 1.5% of its health a second.
4. **It breathes out.** Every 12 s: the fig lights dim for 1.5 s, then `shockwave(x, z, 45, 26)` clears every puff of smoke for 45 m and pushes the car outwards at 6 m/s. Smoke only works in the window after an exhale.
5. **Health.** The Heart has 14 times a Grandfather's health, 15,400 before scaling. Tune it against the benchmark's `loadout=max` car with every chassis stat at tier 5: that car should take off 30 - 35% in one 12 s window driven well. A mid-run build should take off under 10%, which the Heart heals back before the next window.

**Attack patterns.** The Desert's and the Plains' nemeses are expected to throw one pattern at a time. This is the third: its three patterns overlap, each on its own timer.

- **Cage** (every 9 s). Twelve root pillars erupt on a circle of radius 11 m centred on where the car will be in 1.4 s, with three gaps of 5 m. For those 1.4 s the circle is drawn on the ground as glowing amber cracks with the gaps left dark. 1.2 s after the pillars are up, the ground inside a radius of 8 m is slammed for 35 damage. The pillars stand for 5 s. The way out is through a gap, sliding; a gap is a drift gate and pays as one.
- **Runners** (every 7 s). Three roots race out from Her towards the car as parallel furrows 7 m apart, 60 m long, at 40 m/s. One second after a furrow is drawn it erupts along its whole length as a thorn wall 2.5 m wide: 18 damage and held for 1 s. The lanes between are 4.5 m wide. Steer into a lane or cross all three before they erupt.
- **Figs** (every 11 s). Six glowing figs are lobbed to land in a hexagon of radius 9 m around the car, with one of the six left out as the way through (the dromedary's spit, rings and flight, 1.2 s). Each bursts into a sap pool of radius 2.8 m for 6 s that does 4 damage a second and slows like a tapper's latex.

**Each copy is harder.** Copy 1 arrives at 30:00, copy 2 at 34:00, and so on, each standing as another ring of trunks.

| Copy | Heart health | Cage | Runners | Exhale every |
| --- | --- | --- | --- | --- |
| 1 | x 1.0 | 3 gaps of 5 m | 3 | 12 s |
| 2 | x 1.5 | 2 gaps of 5 m | 5 | 10 s |
| 3 on | x 2.0, then +0.5 each | 2 gaps of 4.2 m | 5, plus a second set of 3 at right angles 0.5 s later | 8 s |

Copies share sap: with `n` alive, every Heart heals `n` times as fast. A player who has not killed the first by 34:00 is very unlikely to kill either.

**How a maxed build with deep Knowledge can still win.**

1. **Get speed back.** Ram Plow at tier 6 (or Juggernaut) makes each bush cost a seventh of what it costs anyone else: about 30 m/s through Regrowth instead of 18. Top speed, acceleration and handling at chassis tier 5 with Knowledge behind them do the rest. Without the plow the fight is at walking pace and is lost.
2. **Fight in the windows.** Wait out the exhale, then drive **through Her**: in one 4.5 m gap, past the Heart, out of another, sliding, so the smoke is laid across the Heart itself. Under Her limbs counts as thicket, so that smoke hangs x 1.5. Two or three passes fit in a window. Nitro tanks from Knowledge are what make the third pass.
3. **Stop the healing.** Toxic smoke clings and keeps corroding after the exhale has blown the cloud away, so the Heart never gets its 4 quiet seconds. Fire does double to wood, so Ember smoke or the flamethrower line (Hellmouth) is the damage. Toxic with Ember is the build. Mines and grenades dropped on the way through burst against the Heart.
4. **Use the cage.** A cage gap pays as a drift gate. A driver who can thread gaps is paid in EXP for the pattern meant to kill them.

Played that way, copy 1 dies in four or five windows, a little over a minute, well before 34:00. The kill pays as `design/PLAN.md` says and unlocks `suburban_path` and `suburban_rail` as starts.

**Reuse.** Sinking and rising: the sandworm's tunnel and breach. Cage and runner telegraphs: the sandworm's rings and furrows. Figs: the dromedary's spit and pool. Exhale: `SmokeSystem.shockwave`. Heart: the War Train's weak-band logic. New: the model, pillars and thorn walls as temporary hard colliders, Regrowth.

## 6. The railway here

- **The cut.** The line runs in a cleared corridor 28 m wide with no brush and no trees, edged with stumps every 20 m or so. Along the railway the car does its full 33 m/s. It is the fast, straight, exposed way through the forest, where the path is the winding, sheltered one.
- **Cover hides the car from the War Train.** The crew's `SIGHT_RANGE` is 62 m while the car is in the cut and 36 m while the car is under open forest or thicket. Artillery scatter (`ARTILLERY_SCATTER`, 5 m) is x 2.5 while the car is under cover. Ducking into the trees breaks the train's aim at the price of the trees.
- **Shells clear ground.** A shell shreds all brush and uproots canopy trees inside its blast. A long fight beside the line leaves the forest edge full of clearings.
- **Rootwalkers do not cross ballast.** They will not step within 6 m of the track, and none is seeded within 20 m of it. From dusk the line is safe from trees and not from the train; the path is the other way round. That is the choice between the two routes in this biome.
- **Depots are timber yards.** Same footprint, colliders and hoard as today; the structures are redressed as a saw shed, a log stack and a loading crane. The empty junction depot where path and railway meet, 3 - 6 km in, is an abandoned sawmill siding with a logging camp's stumps around it.
- The War Train itself is unchanged: same consists, crew and weak bands.

## 7. The two outposts

Both stand on the Plains-Rainforest border, a few kilometres apart, with grassland behind them and the forest wall in front. They are meant to be opposites: wood against iron, low against tall, an old man who knows every tree and no driver against a woman who is hunting a train.

The fifteen keepers and garages were edited as one set after the briefs were written; `design/CAST.md` has the whole cast and says how each differs from the ones most like it. Notes below in the form "(Cast: ...)" say what this pair must not share with the others.

### 7.1 `rainforest_path`: the Stilt House

**Garage.** An old forestry checkpoint: a stilt house of dark hardwood, and the garage is the space underneath it. The car stands on a deck of wide, worn planks between eight thick posts, with the house's floor joists 3 m overhead. There are no solid walls. The sides are hung with rolled-up bamboo blinds and mosquito netting that moves in the draught, so the orbit camera looks through gauze and posts at green.

- Materials: black-brown hardwood, split bamboo, rattan lashings, a rusted tin gutter, rope.
- Props: a rack of machetes and a two-man saw on one post; rain barrels with a bamboo pipe dripping into them; orchids growing in cut tin cans along a beam; a hammock; a hand-cranked winch for the weapon stripping; a standing desk with **the ledger** on it, a book the size of a paving slab, open, a pen in the gutter. Hung on the back posts, in place of a wall, **the rounds**: forty or so discs sawn from trunks, pale end-grain a hand's width to a cartwheel across, each with its growth rings showing and a brass tag nailed at its heart. One from every stand he cruised.
- Light: soft green daylight filtered through the netting, with one hissing pressure lamp, white-warm, hanging over the bonnet. Rain on the tin roof above, always, a little.
- Through the door (east): the dirt path running 60 m across cut grass and into a black archway in the forest wall, the first two trail markers either side of it, mist lying in the opening.

**Keeper: Efraim Rook**, 78, gatekeeper. Before the collapse he was a timber cruiser: the man a logging company sends in to count and tag the trees worth cutting. He tagged this forest. Every tree he tagged is in the ledger. Some of them have since got up.

- Look: very tall, gaunt and stooped; a long face, deep brown skin gone leathery, white stubble, heavy eyelids. He wears an oilskin rain cape the colour of wet bark with the hood up, indoors and out, and water beads on it. A girthing tape hangs round his neck like a tailor's, and under it a brass tree tag stamped with a number on a cord. Long hands, a lumber crayon in the right one. No spectacles.
- Temperament: courtly, mournful, absent, and funnier than he lets on. He is never unkind and never encouraging. He is listening to the forest for most of any conversation and to the driver for the rest.
- How he stands to the drivers: he cannot tell them apart and has stopped trying. They all come in the same car, and he never had the eye for people. He greets each one unsure whether they have met. Trees he knows one by one, by number, species and lean. A driver matters to him as a pair of eyes that is going where his tags are. He does not count drivers and has no board for them; what he counts is trees.
- How he talks: slowly and politely, in long sentences that fork and sometimes do not come back. He gives a tree its number and its species in full. He calls the driver "my friend" because he has no other way to be sure. He breaks off to listen, and then says "Where was I."
- What he wants: to close his ledger. Some of the ones that walk still carry his brass tags, and he wants to know which numbers got up. He asks drivers to read him any tag they see. Under that, and said only late in his queue: he thinks they are looking for the man who nailed a number to them, and he lives at the edge of the forest so that they will not have far to come.
- Portrait, for the painter: head and shoulders, three-quarter view facing left, the hood up and the long face inside it. His head is tilted and his eyes are raised past the viewer into the canopy: he is listening, mouth a little open in the middle of a sentence he has lost. The pressure lamp is white-warm on the near cheek and the wet shoulder of the cape; the far side is cool green. The brass tag catches the light at his collar and the tape hangs beside it. Background a dark wash of green with two or three of the pale rounds ghosted into it. Palette of ochre, bark brown and deep green; broad dry brushwork in the cape, finer in the face. The hood is the silhouette: no other keeper wears one.

Sample lines:

1. (first visit by a new driver) "Have we met? No. Forgive me. You all come in the same car, and I never had the eye for people. Come in under the house, my friend. The rain is only pretending to have stopped."
2. "Keep to the dirt until the light goes gold. After that, keep to it harder. Nothing grows on the verge. If something is standing there, I didn't count it this morning."
3. "If one comes close enough, read me its tag. Brass, about so big, nailed at chest height. Chest height on me. On it, somewhat higher now."
4. (after a Banyan was killed) "Number one. A strangler fig, on a host I never did identify. She was the first I ever tagged, and I was a young man and very pleased with myself. I shall write it in. Thank you. No, I don't believe I am glad."

His twelve conversations, by subject: why he cannot place the driver; keeping to the dirt; the tags; the ledger and what closing it would mean; how a forest is counted; the rounds on the posts; the Downpour and what it does to smoke; the loggers who are still cutting; the first one he saw standing on the verge; the railway cut, which took a strip of his numbers, and the woman at the shed who has never set foot under the trees; the Old Banyan, who is number one; why he lives at the edge.

(Cast: he was "Tally" at "the Tally House" with a chalk board of drivers. The name, the board and the driver numbers are gone: Tally is the Desert's keeper, and she is the one who numbers drivers. His dry, exact, unhurried manner was hers too, and is now courtly and absent. No spectacles: three other keepers have them.)

### 7.2 `rainforest_rail`: the Cutting Shed

**Garage.** An iron engine shed at the mouth of the railway cut, built for locomotives and far too big for a car. The car stands on a low deck of creosoted sleepers laid across the rails of the shed's one road, and the orbit camera circles the deck.

- Architecture: riveted iron columns and walls of corrugated iron, rust-red and green with moss to head height, under a roof of iron trusses and glass 11 m up with half its panes gone. No brick. A strangler fig has come through the back wall and its roots run down the iron like pipes.
- Materials: iron, rust, moss, oil, wet glass.
- Props: **the Train**, painted on the long north wall in whitewash, life size and car by car: locomotive, tanker, gun car, flatbed, caboose, with every gunner and thrower drawn at their post and notes beside each in a quick hand (which arm, how far, how often they miss). A hand-cranked breakdown crane on its own wagon, which lifts the weapons off. Stacked sleepers. A locomotive boiler turned into a still. Signal flags strung from truss to truss like bunting. A telegraph sounder nailed to a column, with a wire going out through the roof. A pair of goggles on a nail. A workbench of lamp parts.
- Light: tall cold shafts of grey-green daylight from the broken roof, falling through hanging dust, and two signal lanterns, one red and one green, that put coloured edges on the car. No warm light anywhere. This is the only garage lit by signal lamps.
- Through the door (east): twin rails running dead straight down a 28 m cut between two walls of forest, wet and shining, to a vanishing point. A semaphore signal beside the track, its arm at danger.

**Keeper: Sema.** Short for Semaphore, the only name the shed crew ever gave her. 33, signal keeper and stoker. She was born in the shed, has run it alone for eleven years, and has never been into the forest.

- Look: lean and long-armed, with a stoker's shoulders; brown skin with coal dust in every crease; black hair in a dozen short braids wired back off her face; a boiler suit with the top half tied round her waist; a red signal flag knotted round her neck as a scarf; a stopwatch on a bootlace round her wrist; a chipped front tooth that shows when she smirks. No cap and no goggles.
- Temperament: competitive, cocky, restless, cheerful about terrible things. She has a hunter's patience about one thing and none about anything else. She likes drivers and does not expect to see any of them twice.
- How she stands to the drivers: rivalry. The Train is her quarry and every driver is a runner she clocks against it. She tells each one how she would have done it, and she has never driven anything. She does not count drivers; she keeps times.
- How she talks: fast, clipped, in railway slang. She calls every driver "Hotshot". Everything is timed in minutes ahead of or behind the Train: of the fifteen keepers she is the one who talks in times.
- What she wants: the War Train's whistle. She logs every pass, knows each of its gunners by their throwing arm, and has decided the whistle is going on her shed. She would like a driver to bring it to her and understands why none has.
- Portrait, for the painter: head and shoulders in profile, facing right, down the cut, chin up, with her eyes cut sideways to the viewer and a smirk that shows the chipped tooth. She holds a green signal lantern up in front of her, level with her face, so the profile is lit green from ahead; the danger lamp puts a red rim down the back of her head and shoulder. The red flag at her neck is the strongest colour. Background rust-dark, with a few whitewash lines of the painted Train crossing it. Palette of rust black, signal red and lantern green; quick, loaded strokes, thick paint on the lit planes. Hers is the only profile in the cast.

Sample lines:

1. "Morning, Hotshot! You're eleven minutes ahead of the Train. That's not a compliment, that's a timetable."
2. "Stay in the cut and she shells you. Go in the trees and she can't see you, but then you're in the trees. I'd take the shelling. I've never been in the trees."
3. "Last driver said the rails were the easy way and left me his goggles in case he was wrong. They're good goggles."
4. (limped in nearly dead) "That's the third gunner, the left-hander. I can tell by where it landed. He's good. I've got him on the wall, go and look, I did his arm specially."

Her eight conversations, by subject: the Train and the clock; the cut against the trees; the wall, gunner by gunner; the whistle and where it is going; the still; the trees she has never been under; the wire (the boy at Longwire Halt who reports everything, and her bets with the Tapping Floor, which she loses); the old man at the Stilt House, who has not forgiven the cut.

(Cast: she was 19 in a cap two sizes too big, one of three young signal apprentices who talked in times. She is now the only one: Pip at `plains_rail` is a telegraph boy and Notch at `urban_rail` wants to drive trams. She called drivers "Freight", which is Jube's word at `magma_rail`. The turntable she stood the car on is now only at `plains_rail`.)

## 8. Build notes

### 8.1 Reuse and new work, cheapest first

1. **Free today**: the rainforest look and its seven scenery meshes; `Roots.strain` giving a speed cost and a yaw twist per plant; the Ram Plow dividing that cost; blinded raiders hitting trunks; drift gates for roadblocks and cage gaps; stock `bike`, `interceptor`, `drummer`, `carrier`, `hoarder`.
2. **Numbers only**: `trailbike`, `swampbuggy`, `toad`; the wave sheet, quotas and event timings; the spawn ring at 95 - 120 m; fog distances.
3. **One small habit each**: `tapper` (pool that slows instead of burning), `burncrew` (blast shreds brush, leaves fire), `logtruck` (spills logs), `peccary` (stampede along the path), `feller` (shreds brush as it drives), Scrap Hauler fleeing along the path.
4. **New meshes, all simple**: bush prop from `_hedge`, fallen log, stump, log pile, trail marker, firefly speck, flattened brush stub, 5-frond fern, timber-yard dressing for depots.
5. **Still air and the Downpour**: three multipliers at smoke emission; grip and fire-life multipliers and a rain overlay for two minutes.
6. **Cover map and layout**: the noise field, the per-chunk byte map, scatter by cover class, game trails, logging camps, roadblocks, the logged-out east end.
7. **Brush layer**: car-only grid, per-chunk MultiMesh, shred and stub, leaf bursts, the 80 m radius. This is the core of the biome and the main performance risk; build and benchmark it before anything in 8 - 10.
8. **Rootwalker and Grandfather**: a new monster in the style of `monsters.gd` (dormant state, wake, lash wedge, root attack on the sandworm's tunnel and lock, stamp, fall into a log), the material switch on waking, the firefly and eye tells, groves.
9. **Railway differences**: sight range and scatter by cover, shells shredding brush, the no-go strip for Rootwalkers, the cut.
10. **The Banyan**: model, Heart as the only damageable part, sink and rise, Regrowth, cage, runners, figs, exhale, copy scaling.

Performance plan: a forest benchmark (`tools/bench.gd` with the car driven through thicket, `enemies=100 blasts=50`) must hold the iPhone 11 target with 1,400 brush live, 12 Rootwalkers among the 100, and thicket smoke at x 1.5 life. If smoke at x 1.5 life pushes the puff count to `MAX_DENSE` (1800), cut tyre puffs per second by 20% under cover and not the life.

Balance note: the field here peaks at 84 where the Desert's peaks at 170. If levelling comes from kills, scrap per raider in this biome needs to be about x 1.6 for a path-keeping player to have a strong build by minute 15; logging camps and roadblock gates make up some of it.

### 8.2 Needed from shared systems

Not in the code today. Each is something this biome calls or relies on, not something it should build alone.

**World and route**

1. `Route`: the path as points that can be walked (a point a given distance ahead of or behind a position along the path), distance from a point to the path, and the same for the railway. The path's wander and bend spacing set per biome. Game trails and spur tracks as extra polylines.
2. A per-biome layout hook that replaces `World.SCATTER_TABLE` and the fixed pebble and shrub counts: the biome is asked for cover at a point and for what to place by cover class. Per-chunk cover map (16 x 16 bytes) kept with the chunk and readable by other systems.
3. The brush layer of section 2.5: rooted plants kept out of the grids synced to `FastWorld`, queried only by the car, drawn from a per-chunk MultiMesh, shredded instead of made loose, able to be shredded in a radius by other systems (burn crew, Feller, shells) and regrown (the Banyan).
4. Undergrowth streamed in a smaller radius (chunks within 80 m of the car) than trees and rocks (5 x 5), in a MultiMesh per chunk.
5. `ROOTED_ID_STRIDE` is 256 rooted plants per chunk; a thicket chunk needs up to about 220 with brush counted. Either brush gets ids of its own or the stride goes to 1024.
6. Hard colliders added and removed at run time (erupted roots, cage pillars, thorn walls, fallen Rootwalkers, spilled logs), visible to both `World.resolve` and `FastWorld.resolve_fast`. Today the grid is only rebuilt when the car changes chunk.
7. Ruins placement that takes a biome's own layout (logging camps) in place of the desert ring.

**Biome framework and spawner**

8. Per-biome `WAVES`, `QUOTAS`, events, `THREATS` and debuts read from the `Biome`, and variants registered as `firebike` is (base `kind`, own `id`), with a per-spec cover factor.
9. A cap on everything alive (110 here) that the waves respect, with event packs and specials counted in it.
10. Spawn placement by kind: on the path ahead or behind, or off the path to the sides; and a per-biome spawn distance.
11. Scripted one-off spawns at a clock time and place (the first Rootwalker, groves), and enemies that are seeded dormant, are not recycled when left behind, and are released when the car is 300 m past them.
12. A per-raider terrain speed hook applied after the native enemy step (the cover factor). No C++ change: it is a clamp on `vx`, `vz` in GDScript.
13. A biome hazard hook each frame with the clock, the car and the systems (the Downpour, groves, Regrowth), and car modifiers a hazard can set for a frame: engine force scale, top speed scale, grip scale, and a hold.
14. A smoke emission hook: life, growth and launch multipliers by position, read in `_emit_tyre_smoke`.
15. The damage type at the point an enemy is hurt (ram, saw, bullet, blast, shock, fire), as `train.gd` has for the train. Wanted for the Rootwalker's saw and lightning rules; the design survives without it.
16. The nemesis schedule (30:00, then every 4 minutes, with the copy number passed in), and a boss made of indestructible hard parts with one damageable part that smoke, blasts and rams can all reach.
17. A forest mode for `tools/bench.gd` and `tools/census.gd`: pick the biome and drive through thicket.

**Look and HUD**

18. Crown cut-away in `scenery_painted.gdshader`: one uniform for the car's position, fading fragments more than 4.5 m up within 12 m of it.
19. Fog start and end per biome, given relative to the camera's distance from the car (`D + 5` and `D + 60` here) so the zoom does not move the haze, and a per-biome way to darken the light for weather.
20. A rain overlay, and firefly specks (a small self-lit MultiMesh).
21. Switching one creature between the painted scenery material and the cel-shaded mover material at run time (the Rootwalker waking).
22. Threat icons for `toad`, Rootwalker (shown the first time one wakes), Grandfather and the Banyan; the swarm warning reused for stampedes; a short "RAIN" notice at 8:26.
23. The planned arrow back to the path matters more here than in any other biome: after dusk a player off the path must be able to find it in the dark.

**Railway and garage**

24. `train.gd`: crew sight range and artillery scatter as functions of the cover the car is under, and a callback where a shell lands so the biome can clear the ground.
25. `rails.gd`: the cut's width passed to the layout so nothing is placed in it, and depot structures that a biome can redress.
26. Garage and dialogue: the two rooms and keepers of section 7. The Cutting Shed wants the orbit camera's centre and radius to match its sleeper deck.
