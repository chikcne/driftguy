# Magma: design brief

Biome 7 of 8, the second underground. Id `magma`. Read `design/PLAN.md` first; this brief fills in what that plan leaves to the biome. Numbers here are starting values for tuning, stated before the biome's harder baseline and the clock's health and damage growth are applied.

Contents: 1 Feel · 2 The clock · 3 Ground and obstacles · 4 Raiders · 5 Unique enemy and hazards, smokes and fire · 6 The nemesis · 7 The railway · 8 The two outposts · 9 Build notes.

## The idea in one paragraph

Deep basalt caverns under the mines, flooding with lava. The lava level is the round's clock: it rises on a fixed schedule from veins to lakes, and at 30:00 the only continuous ground left is the **Cold Road**, a path kept frozen by a coolant main buried under it. Heat is the biome's subject. Ground near lava is hot, hot ground cooks the tyres, and cooked tyres make more smoke than anywhere else in the game, and burning smoke at that, until they blow. The safe road makes thin smoke. So the driving question every minute is how close to the shore to drift, and the shore moves.

Three things exist only here: **the lava and its heat bands** (with cooked tyres), the **Skimmer** (a raider that lives on the lava and harpoons the car to drag it in), and the nemesis **Motherlode**.

## 1. Feel

An abandoned deep works. A mining company drove the Subterranean galleries down until they broke into a magma chamber, then tried to mine that too: it laid a coolant main to freeze a haul road across the chamber floor, and a rail embankment for the ore. The company is gone. The pumps still turn, and the foundry crews who stayed behind, the **Slaggers**, smelt scrap in the lava and ride out to take more.

There is no sky and no ceiling drawn. Light comes from two places, and the round is the hand-over from one to the other: old work floods far overhead, pale and cold, which fail stage by stage, and the lava underneath, which takes over.

| Clock | Name | Mood |
| --- | --- | --- |
| 0:00 - 9:00 | The cool shift | Grey-black basalt under pale flood light. Thin orange veins, a glow in the haze to the east, quiet. Roomy: nearly all of it can be driven. It reads as a place people left. |
| 9:00 - 14:00 | The rise | The first surge. Veins open into ponds and streams, fumaroles wake, the light warms. The player starts steering around things. |
| 14:00 - 17:00 | Rivers | The floods go out. From here the light comes from below. Streams have joined into rivers that have to be crossed or followed. |
| 17:00 - 27:00 | The long red | Lakes. Ten steady minutes in a maze of necks and peninsulas, black ground against bright lava, everything a silhouette with an ink line. Hot, loud, readable. |
| 27:00 - 30:00 | Last ground | The fast final rise. Necks close one after another and land becomes islands. |
| 30:00 on | High tide | The whole lake draws back once, then comes up to the kerb of the Cold Road. Motherlode surfaces. |

Midnight here is not dark, which is what separates it from the Subterranean zone (lamps failing into black). It is glare: the ground goes darker while the lava gets brighter, so the contrast between safe and deadly grows as time runs out.

What it asks of the driving: read the shoreline, drift along it for heat, and put lava between the car and the pack. Compared with its neighbours: the Subterranean zone is about confinement and things falling on the car; Magma is open, the hazard is underfoot, and it advances on a timetable the player can see.

## 2. The clock

### 2.1 The lava level

One number, `level`, in metres on the existing heightfield (`DesertTerrain.ground_height`, which ranges from -4.45 m to +4.49 m). Ground lower than the level is lava. The terrain's shape is not changed; it cannot be, because `native/sim_accel/src/terrain_fast.h` carries its own copy of the height function.

The level is a straight-line blend between these keys, pinned to the same run times as `WorldLook.MOODS_BY_RUN_SECONDS`. The shares of ground were measured on the real heightfield over 48 km2 at 4 m resolution.

| Run time | Surface equivalent | `level` | Open lava | Skin | Hot ground | What the player sees |
| --- | --- | --- | --- | --- | --- | --- |
| 0:00 | Day | -3.0 m | 3% | 2% | 6% | Glowing veins everywhere (as painted today), and about 20 small pools per km2 in the deepest hollows, the largest 90 m across. Glow on the eastern haze. |
| 9:00 | Day ends | -2.2 m | 9% | 4% | 10% | Ponds 20-50 m across in most hollows; the first short streams. Land is one piece. |
| 12:00 | Golden hour | -1.6 m | 17% | 6% | 12% | Streams link the ponds. The largest lake is 160 m across. |
| 14:00 | Twilight | -1.2 m | 24% | 7% | 13% | Rivers: lakes up to 340 m across, joined in chains. Floods out, light from below. |
| 17:00 | Dusk begins | -0.7 m | 34% | 8% | 14% | Lakes up to 500 m across. Land is still one piece, but going east now means finding the necks. |
| 27:00 | Dusk ends | -0.1 m | 48% | 8% | 13% | Half the ground is gone. Land is still connected west to east (measured), through necks 10-30 m wide. One lake system runs for kilometres. |
| 30:00 | Midnight | +0.5 m | 61% | 8% | 12% | Land no longer connects (measured). It is islands, typically 200 m across (one in ten under 25 m, one in ten over 550 m), about 7 per km2, and the Cold Road. The furthest any lava is from dry ground is 140 m; half of it is within 30 m. |
| 46:00 on | Cap | +1.0 m | 72% | 7% | 9% | Islands typically 180 m across. |

The shape follows the surface's: a slow creep while it is "day" (0.09 m a minute), a rise through golden hour and twilight (0.2 m a minute), ten nearly steady minutes of "dusk" (0.06 m a minute), and a fast last rise (0.2 m a minute). After 30:00 the level goes up 0.125 m with each further nemesis copy (34:00, 38:00, 42:00, 46:00) and stops at +1.0.

Two things are added to the keyed level:

- **Breath**: `0.12 * sin(TAU * t / 40)`. The whole lake rises and falls 12 cm every 40 seconds, which moves a typical shore about 2 m in and out. It makes the lava look alive, it lets the player see the level without a gauge (each breath comes a little higher up the same rock), and at 30:00 it turns out to be something breathing.
- **West drop**: the level is lowered by 2.0 m at the Subterranean border (the round's origin, x = 0), fading to nothing by x = 1500 m with a smoothstep. A round started at 0:00 leaves the outpost onto dry rock and meets the first pools about 800 m in. At the Hell border the level is not changed; Hell's own brief decides what the lava becomes.

A player who drives past an outpost into Magma meets the level for the clock they arrive with.

The rise is slow on purpose. The median slope of the heightfield is 0.055, so at 0.2 m a minute a shore creeps forward about 4 m a minute. Ground is never taken from under a moving car faster than it can be seen going.

### 2.2 Surges

At 9:00, 14:00, 17:00, 27:00 and 30:00 there is a **surge**: a 6 second rumble and camera tremble, every fumarole on screen fires at once, one breath runs at double height (0.24 m), and the HUD shows `LAVA RISING` for 3 seconds. It changes nothing by itself; it marks the stage the way lamps coming on mark twilight on the surface.

### 2.3 Reading "how long have I got" at a glance

In order of how fast they read:

1. **The HUD clock**, as everywhere.
2. **Stage lamps.** A gauge tower is a 7 m post with six lamps in a column: white, white, amber, amber, red, red. One lamp is lit from 0:00, and one more lights at 9:00, 14:00, 17:00, 27:00 and 30:00. The next lamp to light flickers for the last 60 seconds before its stage. At 30:00 all six flash red. A tower stands at every pump pad on the Cold Road (about every 600 m), at the junction, at every depot and beside each outpost gate, so one is nearly always on screen from the path. Count the lamps: that is the stage. A flicker: under a minute.
3. **The colour of the light**, cold white to red (section 9.4 has the values).
4. **The ground itself**: how much of the screen is lava.

No new HUD gauge. The plan asks for minimal HUD additions and the lamps do the job in the world.

### 2.4 What the lava may and may not cover

The standing lava **never** covers, at any level:

- The **Cold Road**: the path's deck, 7 m either side of its centreline, plus a 2 m shoulder each side (9 m in all either side).
- **Pump pads**: circles of 20 m radius beside the road (section 3.3).
- The **rail embankment**: 9 m either side of the track centreline.
- **Aprons**: 60 m around each of the four outpost gates (`magma_path`, `magma_rail`, `hell_path`, `hell_rail`), 40 m around the junction, 30 m around each depot.
- Ground higher than +1.12 m (the cap plus a breath), which is where ruins are put.

So the path from outpost to outpost is drivable at 30:00, at 46:00 and for as long as the round lasts.

Lava that is thrown or pushed (slag puddles, Motherlode's Swell and breath) is allowed on that ground, with these limits: a slag puddle on the Cold Road deck or a pad lasts 2 seconds at most; the Swell dies at the road's shoulder; and nothing lands inside an outpost's 60 m apron.

## 3. Ground and obstacles

### 3.1 The heat bands

Every point is in exactly one band, decided by its height above the level there. No state is stored; it is a function of position and time. `d = ground_height(x, z) - level_at(x, t)`.

| Band | Where | Look | Effect |
| --- | --- | --- | --- |
| **Cool rock** | `d >= 0.95` | Basalt plates with thin veins, as painted today. | None. Fast, hard ground. |
| **Hot ground** | `0.35 <= d < 0.95` | The crack web lights fully and its glow spreads onto the plates. Heat shimmer. | Ground heat `g` rises from 0 at the top of the band to 1 at the bottom. Cooks tyres (3.2). No damage. |
| **Skin** | `0 <= d < 0.35` | Dark plates floating between wide bright seams: the "molten" look `ground_painted.gdshader` already paints in the lowest ground. | `g = 1`. Holds anything light moving at 12 m/s or more; anything slower or heavy is in open lava. |
| **Open lava** | `d < 0` | Solid, bright, slowly flowing. No plates. | Burns (3.2). `g = 1`. |
| **Cold** | The Cold Road deck, pump pads, depot aprons | Frost-grey fused slag with rime along cracks; pale mist at the edges. | `g = 0`, tyres cool twice as fast, tyre heat cannot pass 1.5. Never lava. |

The other dry-masked ground (road shoulders, the rail embankment, the outpost and junction aprons) is clamped: it takes its natural band down to hot ground and can never be skin or open lava. The embankment is at least `g = 0.5` wherever the natural ground under it would be skin or lava.

How wide the warning is: at the median slope the hot band is 11 m across and the skin 6 m, so open lava always has about 17 m of two visibly different warning bands in front of it, and never less than about 10 m on the steepest ground. That is the answer to "visible before it is deadly": the hot band is a warning and a reward, the skin is forgiveness for clipping a shore at speed, and only then does anything burn.

The car and every raider are tested at their centre point.

### 3.2 What lava does

**To the car, in open lava** (or on skin below 12 m/s):

- **16 health a second**, as continuous damage. It is not scaled by the clock or the biome baseline (geology does not level up), and it must not use the half-second hit invulnerability in `main.gd::_damage_player`, in either direction: lava neither grants it nor is blocked by it. A 12 m stream at speed costs about 6 health; a 60 m lake about 45 and a blowout.
- **Top speed x0.6**, with 8 m/s2 of extra drag while above that. Lava is thick.
- **Grip x0.6**, front and rear.
- **Tyre heat +1.5 a second**, straight into the cooked range.

A channel is a toll. A lake is a wall.

**On skin at 12 m/s or more**: no damage, sparks and cracking under the wheels, `g = 1`. Between 12 and 16 m/s the seams under the car flare white: it is about to let go.

**Cooked tyres.** Today rear tyre heat runs 0 to 1.8 (`DevTuning.tyre_max_heat`), tyres smoke above 0.3, and smoke output grows with heat (`CarBody.smoke_intensity`). Magma adds ground heat to that model:

| Rule | Number |
| --- | --- |
| Heat input from the ground | `heat_in += 0.5 * g` |
| Soak rate on hot ground | x `(1 + g)`, so full heat arrives in half the time |
| Heat ceiling | `tyre_max_heat + 0.6 * g`, up to 2.4. Off hot ground the ceiling falls back at 0.3 a second and the excess bleeds away. |
| **Cooked** (heat above `tyre_max_heat`) | Smoke output keeps growing on the same line: 3.0 at heat 2.4 against 2.14 at 1.8, 40% more smoke. The smoke is **alight**: raiders in it burn as under the flamethrower. Rear grip falls in a line to x0.75 at 2.4. The rear tyres glow orange, then white. |
| **Blowout** | 1.5 seconds spent at or above ceiling - 0.1 (the timer drains at the same rate when below). 10 damage, then for 3 seconds no tyre smoke and rear grip x0.6, tyres trailing flame; then heat is set to 1.0 and the tyres cannot blow for 4 seconds. A rising whistle starts 0.25 below the threshold. |
| Cold ground | Cooling x2, heat capped at 1.5 (smoke output 1.7 at most). |

The chassis and Knowledge stat **Tyre Heat** scales `tyre_max_heat`, and the cooked ceiling and blowout threshold move up with it. Here that stat buys time on the shore.

**To raiders, in open lava**, as a share of their full health per second so it keeps its meaning at any health scale:

| Weight | Kinds | In open lava | On skin |
| --- | --- | --- | --- |
| Light | Cinder Bike, Slag Slinger, pods | 60% a second, speed x0.6 | Holds at 12 m/s or more |
| Medium | Clinker, Kiln Runner, Blast Kiln (which is also primed by it), Cinderback | 30% a second, speed x0.6 | Holds at 12 m/s or more |
| Heavy | Slag Hauler, Bellows Rig, Crucible Carrier, Ingot Runner, Foundry Rig | No damage. They wade at speed x0.6 with a bow wave. | Never holds; they break through |
| Of the lava | Skimmer, Magma Eel, Ash Skitter, Motherlode | Nothing | Nothing |

A raider that dies in open lava sinks: no wreck, no scrap. A raider that leaves lava alive burns for 2 seconds (`BURN_LINGER`).

**Scrap** that comes to rest on open lava melts in 3 seconds, visibly. One rule covers everything: lava kills pay nothing, and a kill made over lava has to be collected fast or lost.

### 3.3 Layout rules for the generator

1. **Lava is not placed.** It is `ground_height < level_at`, minus the dry masks. The 30 m ripple in the heightfield scallops every shore and leaves pocket pools, so no extra noise is needed.
2. **The Cold Road** is the round's dirt path, drawn here as a 14 m deck of frost-grey slag with a 2 m shoulder of black rock each side and a lagged pipe showing through every 40 m. It is a ribbon mesh draped on the terrain and drawn over the ground, so it hides the lava the ground shader paints under it. It needs no special routing: it runs where the route runs and crosses whatever is there. At 0:00 it is a road across rock; by 30:00 it is a causeway.
3. **Pump pads.** Every 600 m of path, give or take 80 m, alternating sides: a cold circle of 20 m radius centred 18 m off the centreline. On its far edge a pump house (collider radius 4 m) and a gauge tower; on it, none to two coolant drums. Pads are where a fight can turn round on the causeway at midnight.
4. **Pump Twelve.** The last pump, 600 m short of the `hell_path` outpost, is dead. East of it the deck is not cold: still never lava, but `g = 0.5` once lava is at its foot, and painted as bare black slag. The chill fails as Hell gets near.
5. **Scenery with a collider** (boulders, basalt stacks): the desert's scatter, with the density x1.5 on ground above +1.0 m and x0.5 below -1.0 m, none within 12 m of the path centreline, none within the railway's existing `TRACK_CLEARANCE`. Late islands have cover and drift gates; lake beds are clear, so a lake reads as a lake. A rock standing in lava still blocks.
6. **Ruins** only on ground above +1.5 m, so each is an island by midnight: a kiln hut ring to make a stand in.
7. **Fumaroles**: one for about every three chunks, on ground between -1.5 m and +0.5 m, at least 14 m from the path centreline.
8. **Scrap groups** as the desert's, but not on ground below -1.0 m.
9. **Borders.** West, 0-1500 m: the west drop keeps lava low, Subterranean props (timber, ore crystals) thin out and the veins light up as `WorldLook` cross-fades. East, the last 1500 m: nothing changes in the rules; the look blends toward Hell's and the road goes warm past Pump Twelve.

### 3.4 What blocks, slows, burns and breaks

| Thing | Prop slot | Behaviour |
| --- | --- | --- |
| Basalt boulders | `rockA`, `rockB` | Block. Unchanged. |
| Basalt stacks with lava seams | `spire` | Block. Tall enough to read from far off. |
| Obsidian shards | `cactus` | **Break.** The cactus's rooted behaviour: they resist, bend, then snap into loose pieces. |
| Pit props and pipe stanchions | `deadTree` | Break, as dead trees do. Swap the charred tree for mine timber and broken coolant branch pipes. |
| Slag tufts, pebbles | `shrub`, `pebble` | Nothing. |
| **Coolant drums** | scrap barrel variant, blue | Break. Besides its scrap, a drum bursts into a 5 m cloud of Frost smoke for 4 seconds, with everything Frost smoke does here (5.3). Only on pump pads and depot aprons. |
| **Fumarole** | new, small | A crack that jets steam. Live only while its own spot is hot ground or skin; drowned, it is a patch of bubbles. Cycle 7 seconds: a white ring on the ground closes for 2 seconds with a hiss, then a 2.5 second jet 4 m in radius. The jet scalds whatever is in it (6 health a second to the car, steam damage to raiders) and leaves a white steam cloud for 5 seconds that blinds raiders exactly as tyre smoke does but hurts nothing. They switch on as the shore reaches them, which is one more way to see the level coming. |
| Lava, skin, hot ground | | As 3.1 and 3.2. **Burns**: open lava and slag puddles. **Slows**: only lava itself. There is no mud or rubble here; the heat bands ask enough. |
| **Slag puddle** | timed patch | Thrown lava. Open lava for burning and tyre heat, without the drag, on any ground, for the time its source gives (4-7 seconds; 2 at most on cold ground). Always announced by a landing ring or a blast. |
| **Frost crust** | timed patch | Lava frozen over by Frost smoke (5.3). Dry, `g = 0.3`, 6 seconds. |

**Blasts break skin**: any explosion on skin (mine, grenade, bomber, an Ember kill) leaves a slag puddle there for 4 seconds, 0.6 of the blast's radius.

## 4. Raiders

### 4.1 Who is down here

The **Slaggers**: foundry crews who stayed when the company left. Black plate with orange-hot seams, chain-mesh tyres that throw sparks, riders in slag aprons and welding masks with a slot of blue glass. They wear what the lava gives them.

**Do they fear the lava? No, and that is the player's best weapon.** They grew up beside it and they misjudge it. They cross skin flat out without a thought, and they take the straight line to the car even when it runs through a lake. (This is also what the code can do: the vehicle AI in `native/` steers around colliders and cannot see lava.) Lights and mediums die in open lava; heavies wade. So a pack is cut down by drifting round a bay and letting it cut the corner, and the heavies that wade out of the far side are what the smoke is for.

Two rules keep that fair on the raiders' side:

- **Reachable spawns.** A raider is only spawned at a point that is not in open lava and whose straight line to the car crosses no more than 25 m of open lava (sample the line every 8 m). After six failed tries it is spawned on the Cold Road 120-140 m ahead of or behind the car. Without this, most of the field would die on the way in at midnight and the last minutes would be the easiest.
- **Biome-wide plate.** While the car is in Magma, burn and flame damage to raiders is x0.6 and steam damage is x1.5 (it gets under the plate). These are applied to the stats handed to the native code for the round, not per kind.

### 4.2 Variants

Each is its base kind with a new look and exactly the changes listed. Everything not listed is the base kind's.

| Id | Name | Base | Look | What changes |
| --- | --- | --- | --- | --- |
| `cinder_bike` | Cinder Bike | `bike` | Black frame, spark-throwing chain tyres, masked rider with a slag hook. | Speed 24 -> 26. Light in lava. |
| `clinker` | Clinker | `buggy` | Buggy under rough slag plate, glowing at the seams. | Health 26 -> 34, front armour 18 -> 24. **Habit: its wreck is red-hot for 4 seconds.** Driving over it adds 0.4 tyre heat and does no damage: free smoke, or a blowout. |
| `slag_hauler` | Slag Hauler | `truck` | Ore truck on iron tracks-over-tyres, a crucible on the bed. | Health 110 -> 150, speed 13.3 -> 12. **Habit: wades lava unharmed** behind a bow wave. |
| `kiln_runner` | Kiln Runner | `interceptor` | Low, obsidian-black, white-hot exhaust. | Speed 24.5 -> 26. Numbers only. |
| `slag_slinger` | Slag Slinger | `firebike` | Cinder Bike with a ladle on a pole and a pot of slag. | **Habit: throws slag, not petrol.** The pot leaves a slag puddle 2.6 m in radius for 7 seconds, in place of 3.6 seconds of fire. Range, timing, the standoff and throwing wide through smoke are unchanged. |
| `blast_kiln` | Blast Kiln | `bomber` | A sealed furnace on wheels, door glowing. | **Habit: heat primes it.** Open lava, a slag puddle or burning smoke starts its fuse at once. Its blast leaves five slag puddles (1.8 m, 5 seconds) in a ring 9 m out. One that cuts across an inlet goes off in the lava among its friends. |
| `ingot_runner` | Ingot Runner | `hoarder` | The gold runner, stacked with ingots. | Heavy: wades unharmed. **Habit: when it flees it heads for the nearest open lava** and across it. Cut it off, shoot it over the lake, or follow on a frost crust. Its scrap is thrown toward the nearest dry ground when it dies. |
| `bellows_rig` | Bellows Rig | `drummer` | The speaker rig with forge bellows in place of horns, pumping on the beat. | **Habit: its beat stokes the pack.** Allies in the aura keep the speed boost and are **immune to lava and to burning** for that beat; it no longer repairs them. While one is alive the shoreline trick does not work on its pack. Smoke, nets and frost jam it, as now. |
| `crucible_carrier` | Crucible Carrier | `carrier` | The cage-hauler carrying sealed crucibles. | Heavy: wades. Pods float on lava and hatch Cinder Bikes. Otherwise unchanged. |
| `foundry_rig` | Foundry Rig | `rig` (boss) | A War Rig carrying a furnace and a tipping ladle. | Health 900 -> 1100. Wades. **Habit: its death blast leaves a slag lake** 9 m in radius for 10 seconds. |
| `cinderback` | Cinderback | `camel` | A blind, low cave beast with a shell like a spatter cone; the vent on its back smokes, then fires. | Health 190 -> 240, speed 15 -> 11. **Habit: it lobs slag, not bile.** Same ring, same flight (1.05-1.5 s), same wide shots through smoke; the glob leaves a slag puddle 2.8 m in radius for 7 seconds where bile left only a stain. |
| `magma_eel` | Magma Eel | `worm` | Plated black back, white-hot between the plates; under the lava it shows as a bright bow wave. | **Habit: it lives in the lava.** It travels only under open lava and skin, and breaches only there: the ring locks on the lava or skin nearest to the spot ahead of the car, and if that is more than 12 m from the car's lead point it does not strike and shadows the car along the shore. Its breach also throws four slag puddles (2 m, 5 seconds) 7 m out. A frost crust over the ring stops the breach. Inland the car is safe from it; the hot shore is where it hunts. |
| `old_eel` | The Old Eel | `elderworm` (boss) | The same, three times the girth. | As the Magma Eel; eight puddles 10 m out. |
| `ash_skitter` | Ash Skitter | `scarab` | Burning beetles; a swarm is a line of sparks. | **Habit: alight, and at home on lava.** They cross lava unharmed, so a swarm is usually first seen coming across a lake. Each one touched adds 0.12 tyre heat besides the shove. Frost smoke or steam kills one outright with a pop. |

### 4.3 Wave sheet

`[field, roster]` per minute, as `Spawner.WAVES`: the field is the head-count the waves keep alive, sliding to the next row's across the minute. The field peaks at 68 so that the specials below fit inside about 100 alive.

| Min | Field | Roster (kind and weight) | Notes |
| --- | --- | --- | --- |
| 0 | 4 | cinder_bike 1 | |
| 1 | 12 | cinder_bike 4, clinker 1 | Clinkers debut 1:00 |
| 2 | 20 | cinder_bike 3, clinker 2, blast_kiln 0.6 | Blast Kilns debut 2:00 |
| 3 | 28 | cinder_bike 2, clinker 3, blast_kiln 0.7 | |
| 4 | 36 | cinder_bike 4, clinker 2, slag_hauler 1, blast_kiln 0.7 | Slag Haulers debut 4:00 |
| 5 | 32 | clinker 3, slag_hauler 2, blast_kiln 0.7 | Dip for the heavies |
| 6 | 42 | cinder_bike 5, clinker 1, blast_kiln 0.9 | |
| 7 | 48 | cinder_bike 3, kiln_runner 2, blast_kiln 0.7 | Kiln Runners debut 7:00 |
| 8 | 54 | cinder_bike 3, clinker 2, kiln_runner 1, blast_kiln 0.7 | |
| 9 | 46 | clinker 2, slag_hauler 2, kiln_runner 2 | First surge; Skimmers debut. Dip. |
| 10 | 56 | cinder_bike 5, clinker 2, blast_kiln 1.0 | |
| 11 | 62 | cinder_bike 3, clinker 2, slag_hauler 1, kiln_runner 1 | |
| 12 | 48 | cinder_bike 3, clinker 2, blast_kiln 0.7 | Cinderbacks and eels arrive. Dip. |
| 13 | 54 | cinder_bike 3, kiln_runner 2, blast_kiln 0.7 | |
| 14 | 60 | cinder_bike 4, clinker 2, slag_hauler 1, blast_kiln 0.8 | Surge: rivers |
| 15 | 54 | clinker 2, slag_hauler 2, kiln_runner 2 | |
| 16 | 64 | cinder_bike 5, clinker 2, blast_kiln 1.0 | |
| 17 | 68 | cinder_bike 3, clinker 2, kiln_runner 2, blast_kiln 0.8 | Surge: lakes |
| 18 | 60 | clinker 3, slag_hauler 2, kiln_runner 1, blast_kiln 0.7 | |
| 19 | 68 | cinder_bike 4, clinker 2, slag_hauler 1, kiln_runner 1 | |
| 20 | 62 | cinder_bike 3, slag_hauler 2, kiln_runner 2 | From here the mix leans to waders as the lakes grow |
| 21 | 68 | cinder_bike 4, clinker 2, slag_hauler 2, blast_kiln 1.0 | |
| 22 | 60 | clinker 2, slag_hauler 3, kiln_runner 2 | |
| 23 | 68 | cinder_bike 3, clinker 2, slag_hauler 2, kiln_runner 1 | |
| 24 | 62 | cinder_bike 3, slag_hauler 2, kiln_runner 2, blast_kiln 0.8 | |
| 25 | 68 | cinder_bike 4, clinker 2, slag_hauler 2, blast_kiln 1.0 | |
| 26 | 62 | clinker 2, slag_hauler 3, kiln_runner 2 | |
| 27 | 54 | clinker 2, slag_hauler 3, kiln_runner 2 | Surge: the last rise. Dip while the ground goes. |
| 28 | 62 | cinder_bike 3, slag_hauler 3, kiln_runner 2 | |
| 29 | 68 | cinder_bike 2, slag_hauler 3, kiln_runner 2, blast_kiln 1.0 | |
| 30 on | | Rows 26-29 repeat (`WAVES_LOOP = 4`), with their fields x0.8 | Room for Motherlode and what it sheds |

### 4.4 Quotas

As `Spawner.QUOTAS`: `[kind, from, head-count at first, head-count when full, full at, respawn, warning, warn every time]`.

| Kind | From | First | Full | Full at | Respawn | Warning | Also needs |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `slag_slinger` | 2:30 | 2 | 5 | 12:00 | 5 s | none | |
| `bellows_rig` | 3:30 | 1 | 2 | 12:00 | 18 s | `drummer`, first time | |
| `crucible_carrier` | 5:30 | 1 | 2 | 11:00 | 24 s | `carrier`, first time | |
| `skimmer` | 9:00 | 1 | 5 | 27:00 | 14 s | `skimmer`, first time | Open lava within 60 m of the car; spawned on it |
| `cinderback` | 12:00 | 1 | 3 | 18:00 | 16 s | `herd`, first time | |
| `magma_eel` | 12:20 | 1 | 3 | 20:00 | 22 s | `worm`, every time | Open lava within 60 m of the car |

Peak: 68 in the field and 20 specials, 88, with pods, a war party or a swarm on top for a few seconds. Parties and swarms are trimmed so the total stays under 110.

### 4.5 Events

| Event | When | What |
| --- | --- | --- |
| Ingot Runner | Every 105 s from 1:45 | One `ingot_runner`, as the Scrap Hauler chase. |
| War party | Every 65 s | A **Cinder Party** of `4 + t / 35 s` Cinder Bikes, 16 at most. From 2:30 every third is a **Slag Party** of 3-6 Slag Slingers; from 7:00 another third are a **Runner Pack** of 3-6 Kiln Runners. |
| Boss | Every 165 s from 3:00 | A **Foundry Rig**. From 14:00, when a quarter of the ground is lava, it alternates with **the Old Eel**. |
| Skitter swarm | Every 70 s from 12:45 | 12-20 Ash Skitters in a column across the car's bows. Pick the bearing so the column starts on lava when any is within reach. |
| Surge | 9:00, 14:00, 17:00, 27:00, 30:00 | Section 2.2. |
| Nemesis | 30:00, then every 4 minutes | Section 6. |

## 5. The unique enemy and hazards, and what heat does to the smokes

### 5.1 The lava, the bands and cooked tyres

Defined in sections 2 and 3. As a mechanic to answer:

- **Telegraph**: two bands of ground that look different before anything burns; stage lamps; surges; the breath.
- **Drifting answers it** by riding the hot band: more smoke, sooner, and alight once cooked. The shoulder of the Cold Road is hot ground once lava is at the kerb, so even on the causeway there is a choice: run with the car's centre out on the shoulder to warm the tyres, or stay on the deck and stay cool.
- **Smoke answers it** through Frost (5.3): frost crust bridges lava and puts out puddles.
- **Weapons answer it** through blasts breaking skin under a pursuing pack.

### 5.2 The Skimmer

Id `skimmer`. A new kind, steered in script as the specialist raiders are. It lives where the car cannot go and tries to pull the car in.

**Look.** A flat iron pan of a boat, 3.4 by 1.8 m, glowing along the waterline, with a caged fan at the stern that throws a rooster tail of sparks, and one rider standing at a harpoon winch. It is visible, and audible as a drone, from well off.

| Stat | Value |
| --- | --- |
| Health | 70 |
| Speed | 22 m/s, on open lava and skin only. It cannot touch dry ground. |
| Radius, mass | 1.6 m, 0.7 |
| Harpoon | 60 m/s, range 28 m, hit radius 1.6 m, 6 damage |
| Scrap | 6, thrown onto the nearest dry ground when it dies |
| Fire | Takes the biome's x0.6. Immune to lava. |

**Behaviour.**

```
PROWL --loaded, car within 28 m, sees it--> AIM --0.9 s--> FIRE --hit--> HOOKED --line breaks or 4 s--> RECOVER --3 s--> PROWL
                                                              \--miss--> RECOVER
```

- **PROWL**: rides the lava alongside the car, holding 12-24 m from it where the lake allows, otherwise the nearest lava to it. To stay on lava it probes 10 m ahead, left, centre and right, and takes the probe nearest its wanted heading that is lava; with none, it turns about.
- **AIM**, 0.9 seconds: a bright line is drawn from the winch to the car and the winch whines up. It aims by sight: smoke along the line (`SmokeSystem.obscuration_along_ray` above 0.25, as the train crew) makes it fire wide, and smoke on the skiff itself above 0.6 makes the rider stop to cough.
- **FIRE**: the harpoon leads the car by 0.3 seconds. A change of direction during the last third of the aim dodges it.
- **HOOKED**: a cable is drawn from the skiff to the car. The skiff backs toward deep lava and the car is pulled toward it at **7 m/s2** for up to 4 seconds. That is about half the car's engine: flat out and pointed away, the car holds its ground or gains slowly; sliding sideways, it is dragged. Six seconds between harpoons.

**Breaking the line**, any one of:

- **Back dash**: snaps it at once. While hooked, the Back Dash pad flashes.
- Getting 34 m from the skiff.
- Smoke on the skiff above 0.6: the rider lets go.
- **Saw Blades** cut a cable they sweep through.
- Killing the skiff.

Only one Skimmer may have the car hooked at a time before 20:00, and two after. Two hooks together pull harder than the engine pushes, and that is meant to be the moment the player learns to dash.

**How the player answers it.**

- **Smoke**: lay it along the shore between the car and the lake. They cannot aim through it, and tyre smoke drifts out over the lava on the wind and with the Turbine Fan, which is the only way smoke reaches them.
- **Drifting**: the pull is weakest against a car pointed away from it, so a hooked driver has to catch the slide and straighten, which is the opposite of what the biome otherwise rewards.
- **Weapons**: anything with reach. Shock is strong, because lava conducts (5.3). Frost is stronger: a Skimmer on a frost crust is **beached**, stopped dead and taking double damage until the crust melts, and a car on that crust can ram it. A ram at 15 m/s or more kills it.

They debut at 9:00 because that is when there are lakes for them, and they are capped by the lava itself: no open lava within 60 m, no Skimmer. Their ground grows as the player's shrinks.

### 5.3 The four smokes

All of this is driven by the band (or patch) under the smoke or under the raider. A "heat source" below means hot ground at `g >= 0.5`, skin, open lava or a slag puddle.

| Smoke | Away from heat | Here |
| --- | --- | --- |
| **Frost** | Slows, then freezes. | Three behaviours by ground. Over **open lava, skin or a slag puddle** each puff freezes a **frost crust**: a disc 3.2 m in radius under where the puff was laid, dry for 6 seconds, its seams flashing orange for the last 1.5. It puts a slag puddle out for good. The steam it throws up scalds raiders there. Over **hot ground** it flashes straight to scalding steam and does not freeze anyone (this is the existing reaction; call `SmokeSystem.trigger_heat_at(x, z, pad, true)` where the puff is laid, at most 4 times a second). Over **cool rock and the Cold Road** it is ordinary Frost smoke. The crust is laid at the rear tyres and the car is tested at its centre, so a car that enters a lake already sliding, tyres hot, drives across on a road of its own frost. If it straightens up half way, it is in the lake. |
| **Ember** | Raiders that die in it explode. | Ember smoke over a heat source catches: raiders in it burn, as cooked smoke does. An Ember kill on skin breaks the skin (3.4), which drops whatever was following. |
| **Toxic** | Clings; they keep corroding after they leave. | A coated raider that enters open lava or a slag puddle has all its remaining corrosion dealt at once, x1.5. Heavies wade, so this is what punishes a Slag Hauler for crossing. |
| **Shock** | Lightning jumps to one neighbour within 6.5 m. | **Lava conducts.** When a raider jolts within 3 m of lava, skin or a slag puddle, the arc also runs through the lava to up to six enemies that are in or within 3 m of lava inside 18 m, at 60% of the jolt. Skimmers and surfaced eels always count as in the lava. Fighting on the shore with Shock smoke clears the lake as well. |

### 5.4 Fire weapons

- **Flamethrower, Hellmouth**: against the biome's plate, x0.6. They still flash Frost smoke to steam, which here does x1.5. Flame is a poor weapon alone in Magma and a good trigger.
- **Oil Slick, Napalm Trail**: oil lights itself. On hot ground at `g >= 0.5` it catches 1.5 seconds after it is laid; on skin, lava or a slag puddle at once. It cannot be banked for a combo near a shore.
- **Raiders' fire**: there are no petrol fires down here. Slag Slingers and the train's ladlers throw slag (puddles), and Frost smoke puts those out.
- **Burning smoke** from cooked tyres and from Ember over heat does not hurt the car.

## 6. The nemesis: Motherlode

**What it is.** The thing whose breathing is the tide. For thirty minutes the lake has risen and fallen every 40 seconds; at 30:00 the player finds out why. It is not a demon (that is Hell's business) and it has no face: it is the chamber's own animal, the mother of the eels, as much rock as creature.

**Look.** A serpent 46 m long: a head 4.6 m in radius and ten body segments of 3.4 m, all black basalt plate over a white-hot core that shows at every joint. The head is a blunt wedge like a drill shield. Down each side of it are six **gills**, plates that swing open like furnace doors onto white light. Closed, the head is a rock. Open, it is the brightest thing on screen, which is the signal to hit it. Lava sheets off it when it rises. No eyes.

**Arrival.** At 30:00 the fifth surge fires. The lake draws back to its 27:00 level for 6 seconds, the longest ebb of the round, then comes up to +0.5 m as Motherlode surfaces for the first time 60 m ahead of the car and roars. The nemesis warning shows through the ebb.

### 6.1 The cycle

It runs on the tide, 40 seconds a turn.

| Seconds | Phase | What happens |
| --- | --- | --- |
| 0 - 22 | **Circling** | Submerged, a bow wave orbiting the car 45-70 m out at up to 30 m/s. **Slag mortar** every 6 seconds: five globs with landing rings (flight 1.2-1.6 s, 2.8 m, 14 damage on a direct hit, puddles for 7 seconds), scattered 9 m around the car's lead point. At 10 seconds, one **Swell**, or a **Lunge** in its place (below). |
| 22 - 26 | **Ebb** | The level drops 0.3 m, in sight of everywhere: shores pull back and uncover fresh hot ground. A ring 6 m in radius marks where it will surface: the open lava nearest the car that is 14-40 m from it. This is the telegraph, and it is also the moment to cook the tyres, because the newly bared shore is at full heat. |
| 26 - 31 | **Inhale** | The head rises 9 m and the gills open. It draws in everything within 30 m: **smoke** streams into the mouth, the **car** is pulled toward it at 6 m/s2 (fading to nothing at 45 m), and raiders are dragged in at 12 m/s2 and eaten. Touching the head (5 m) is a bite: 40 damage, and the car is thrown clear toward the nearest dry ground at 18 m/s, never into the lake. **This is the only real opening**: smoke in reach of the head does x3, and weapons do full damage to it. |
| 31 - 31.8 | Tell | The gills flare and the throat lights. |
| 31.8 - 34.3 | **Exhale** | A cone of fire 42 m long and 25 degrees either side of its heading, which swings toward the car at 0.6 rad/s. 28 health a second, continuous. It burns off all the smoke in the cone and leaves four slag puddles (5 seconds) down its length. Get behind the head or out of reach. Frost smoke in the cone flashes to steam, and steam within 8 m of the head hurts it: 2% of its full health a flash, three flashes a breath at most. |
| 34.3 - 40 | Dive | It goes under and the level comes back up with a wash. |

**Swell.** From where it is, a wave of lava 60 m wide runs over the land toward the car at 14 m/s for 70 m. Two and a half seconds of warning: the shore there bulges and brightens, and chevrons on the ground show the strip it will cross. Touching the front: 12 damage, 0.6 tyre heat and an 8 m/s shove. It kills light raiders and takes 40% from mediums. It dies at cold ground. Get out of its width, or onto the road.

**Lunge.** If the car has been on the Cold Road or a pad for 8 seconds running when Circling begins, the Swell is replaced: a ring 8 m in radius on the car's lead point, 1.6 seconds, fixed for the last 1.0 (the Elder Worm's rule), then the head comes out of the lake and down across the deck. 30 damage and a 14 m/s throw **along** the road, never off it. The head lies stunned on the deck for 3 seconds, a solid wall across the road, taking x2 from smoke and full damage from weapons, then slides off. The deck is not broken and is clear again when it goes.

So the two refuges trade off. Islands have the heat and the smoke and are open to the Swell. The road is safe from the Swell, makes thin smoke and draws the Lunge.

**Between openings** it is immune under the lava, except for two things: Shock arcs carried through the lava reach it at 30%, and a Toxic coat taken in while surfaced goes on corroding it down there.

Health 10,000 (an Elder Worm has 950), before the clock's scaling.

### 6.2 Why it is nearly unbeatable

- It can be hurt for about 8 seconds in every 40, at a place it chooses, which is in the lake.
- The opening has to be paid for in advance: the smoke must already be hanging at the right shore when the gills open, and the best smoke comes from the hottest ground, where the tyres are a second from blowing.
- During the opening the car is being pulled toward a bite, and the opening ends in a cone of fire that erases whatever smoke was not swallowed.
- It arrives when 61% of the ground is lava and the field is still 54-68 raiders, with Skimmers at their full quota hooking the car toward the same lake.
- A level-1-chassis car at the end of an ordinary round does well to take 15% of its health before the second one arrives.

### 6.3 The copies

One more every 4 minutes whether or not the earlier ones are dead. Copy `k` (the first is 1):

| | Change |
| --- | --- |
| Health | x `1 + 0.35 * (k - 1)` |
| Mortar | `4 + k` globs a volley, 9 at most |
| Exhale | `20 + 5 * k` degrees either side, 40 at most |
| Lava | The level rises 0.125 m as it arrives, to +1.0 m at most: the islands shrink under the fight |
| From 2 alive | They share the tide and surface in the **same** breath, at shores at least 60 degrees apart as seen from the car. The pulls fight each other, the smoke is split between mouths, and the cones cross. |
| Copy 3 on | Each sheds two Magma Eels as it dives (six eels alive at most). |
| Copy 4 on | Each does both a Swell and a Lunge every turn. |

### 6.4 How a maxed build with deep Knowledge wins

The target for tuning: a car with a full chassis, about fifteen Knowledge tiers, six tier-6 fittings and a good smoke pair kills the first Motherlode in five or six breaths, about four minutes, which is just as the second arrives, having lost about 70% of its own health.

- **Cook on the ebb.** The four seconds of ebb bare the hottest ground of the cycle right beside where it will surface. Drift along it and the smoke is at its 40% best, alight, and already in place when the gills open. **Tyre Heat** from the chassis and Knowledge raises the cooked ceiling, so a deep build can stay cooked through all five seconds of the inhale without blowing; a shallow one blows half way and makes no smoke for the rest.
- **Frost and Toxic** is the pair. Frost taken in turns to steam inside the plate (x1.5 on top of the x3). A frost crust laid around the surfaced head pins it: it stays up 3 seconds longer and the car can drive out on the crust and ram the open gills, which a Juggernaut turns into the biggest single hit there is. Toxic is the only damage that carries on while it is under.
- **Ember and Shock** is the other: Shock reaches it through the lava at any time, and Ember's smoke catches on the hot shore for nothing.
- **Turbine Fan** feeds smoke to the mouth from further back. **Seeker Rockets, Tankbuster and Lead Storm** have the reach to use the opening from outside the pull.
- **Acceleration and Nitro** beat the pull; **Max Health** absorbs one mistake a breath; **Handling** catches the slide on a cooked rear.
- And the player can still park.

## 7. The railway

The line carries on as **mine track**: the same pattern, narrow-gauge in look, with strings of rusted ore tubs on stub sidings as scenery.

- **The embankment.** Over lava the track runs on a bank of black clinker ballast, 9 m either side of the centreline: the rails in the middle and 7 m of shoulder each side, which keeps `TRACK_CLEARANCE` and room to pass the train. It is a draped ribbon like the Cold Road and is never covered. It is **not cold**: once lava is at its foot the bank is hot ground (`g` at least 0.5), and the rails themselves glow dull red there. The railway is the hot route. The path makes thin smoke safely; the railway makes heavy burning smoke on a bank 18 m wide, shared with a train, with no pads to turn on.
- **The junction** (3-6 km in): **Number Nine Siding**, an empty ore-loading siding with a tipple, a dead weighbridge and a gauge tower, on a 40 m apron. The Cold Road crosses the track on the level here and the two part.
- **Depots** are **pour houses**: an open-sided casting shed over the track, the hoard stacked as ingots beside the repair crate, a gauge tower, one or two coolant drums. Each stands on a 30 m **cold** apron, the only cold ground on the hot route, so a depot is also where tyres and nerves are let down. Hoard sizes and spacing as today.
- **The War Train** is the **Ladle Train**. Same locomotive behaviour, guns, shells, crew, weak bands and consists, with these changes:
  - The `tanker` car becomes a **ladle car**, an open crucible of slag. Its two throwers are ladlers: their pots leave slag puddles (2.6 m, 7 seconds), not petrol fires.
  - When a ladle car's weak band breaks, it tips: a slag flood 10 m in radius on the side the car is on, for 8 seconds, after a 1 second ring.
  - Every artillery shell leaves a slag puddle (3 m, 5 seconds) where it lands.
  - The train is immune to lava and to its own slag. Its firebox and wheels glow; it can be seen coming along the bank from a long way off.
  - Frost smoke on a ladle car chills the ladle: its throwers have nothing to throw for 6 seconds.
- The line ends at the `hell_rail` outpost.

## 8. The two outposts

Both stand on the Subterranean-Magma border, a few kilometres apart, and both are where a Magma round starts. They are meant as opposites: one cold, old, quiet and dutiful; one hot, young, loud and on the make.

The fifteen keepers and garages were edited as one set after the briefs were written; `design/CAST.md` has the whole cast and says how each differs from the ones most like it. Notes below in the form "(Cast: ...)" say what this pair must not share with the others.

### 8.1 `magma_path`: the Headworks

**Garage.** The head of the Cold Road: the pump hall that starts the coolant on its way, Pump One of twelve. A long room cut square into basalt and lined to shoulder height with white-glazed brick gone grey. Two coolant mains as thick as the car is wide run down the hall and out through the far wall, lagged in silver cloth and furred with rime; between them, three pump flywheels taller than a person turn slowly, never quite in step. The car stands on a steel grating over the coolant sump, and the sump lights it from below in blue-white through a knee-high mist. On the back wall is the **tide board**: a slate the height of the room with thirty years of chalked levels and dates in two hands, her mother's and hers, and a brass float gauge on a chain creeping up it. Under it a desk, one warm filament lamp, a kettle sitting on a pipe flange, a ledger.

- Materials: glazed brick, riveted steel, brass, lagging cloth, frost.
- Props: pipe wrenches on a shadow board, rolls of lagging, blue coolant drums, a row of twelve pressure gauges, one for each pump down the road, all reading a little low and the twelfth reading nothing.
- Light: cold cyan from below, one small warm lamp, and orange from the door. The only room in the game lit from the floor.
- Sound: the pumps, a slow double thump. It keeps time with the tide outside.
- **Through the door**: a guillotine blast door raised half way. Beyond it the Cold Road runs out dead straight, frost-grey, into a cavern going orange, veins of lava either side of it, and the first gauge tower with its lamps lit to the stage the round will start at.

**Keeper: Marit Kessel**, 66. Warden of the Main, the last of the pump wardens. She was born at the works, took the wardenship from her mother and has never been to the far end of her own road.

- **Look.** Very tall and spare, with the pallor of someone who has not seen a sun. White hair in one long plait wound round her head and pinned, rimed at the ends. Fingertips frost-scarred white. A long quilted coat cut from pipe lagging, silver-grey, stitched in squares; a brass pressure gauge worn on a cord as a pendant, which she reads when she is thinking. Wire spectacles, one lens always fogged. Her breath shows.
- **Temperament.** Remote, formal and patient. She keeps the pumps the way an order keeps its hours, and the driver is an interruption to the round of readings, received correctly. She is not unkind. She is not very interested.
- **How she stands to the drivers.** Indifference. A driver is a load on her road. She takes their reading as they stand (how warm the car came in, what the tyres will bear), states it, and goes back to the gauges. She does not count them, teach them, feed them or ask anything of them. Of the fifteen keepers she is the one a driver cannot charm.
- **How she talks.** Short statements, readings and tolerances ("within tolerance", "out of tolerance"). She never gives an instruction, only the consequence. She calls the lava "she" and speaks of her as a colleague of long standing: punctual, and not otherwise to be praised.
- **What she wants.** To keep the road cold one more shift. The pressure in the main falls a little every year. And, as near as she comes to a grievance: that the drivers would use it. She keeps the only safe ground in the chamber and they leave it for the hot shore because the smoke is better there. Pump Twelve has not reported in eleven years; she logs it each shift as not reporting, and does not ask drivers to look, because a reading taken by a driver is not a reading.
- **Portrait.** Bust, three-quarter view, turned slightly away. One eye is hidden behind the fogged lens, a flat white disc; the other looks straight at the viewer through clear glass, level and incurious. Lit cyan from below left by the sump, with a small warm light on the right cheek from the desk lamp. A long-boned face, rime in the eyebrows and on the plait, the clear lens catching one stroke of orange from the door: the only hot colour in the picture. Behind her, rimed pipe and the brass of the float gauge, loosely painted. Palette of cool greys and blue-whites; dry, deliberate brushwork, edges kept.
- **Sample lines.**
  - First visit: "Thirty minutes of cold in the main, then she comes up to the kerb. I have never known her late."
  - Generic: "Stay on my road and you will live. You will make no smoke worth the name, but you will live."
  - After a driver died in the Magma: "The last one ran hot along the shore for the smoke. A fine plume. I found the wheels."
  - From late in her queue: "Pump Twelve is not reporting. Not reporting is a reading. Stopped would be an opinion."
- **Her twelve conversations, by subject.** The main and its thirty minutes. The tide board. The gauge towers and their lamps. Hot ground, and what tyres will bear. The shore, and the drivers who prefer it. The pads. Skimmers. The yard at the Tapping Floor, which melts what her road carries. Her mother's hand on the board. The pressure. Pump Twelve. High tide.

(Cast: she was 58, with cropped iron-grey hair, "exact, dry, unhurried", the same three words as the Desert's and the Rainforest's keepers, with a chalk tally of drivers by her door, and she wanted a driver to come back with word of Pump Twelve. Eleven of the fifteen wanted a driver to come back or send word. That want is now Tally's at `desert_path`. Kessel is older, remote instead of dry, and wants nothing a driver can bring. The outpost was Pump House Nine; that number is left to Station Nine on Pit Nine.)

### 8.2 `magma_rail`: the Tapping Floor

**Garage.** A casting house where the mine track leaves the mines. A round room of buff firebrick, glazed brown by heat, rising into a brick dome like the inside of a kiln, with an iron-ringed hole at the top that the smoke goes out of. The car is parked in the middle on the **casting bed**, a disc of rammed black sand 7 m across where the pours were once made, so the camera's orbit is the room's own geometry. A slag gutter runs in a ring around the bed, slow and bright. Overhead a travelling crane carries a ladle, glowing, that sways a little; now and then it drops a spark that dies on the sand. Around the wall, rows of ingot moulds cooling from orange through dull red to black, chain hoists, a quench trough that hisses, a brass bell. The upgrades stripped from the car go straight into a mould, on screen.

- Materials: firebrick, cast iron, sand, chain, leather.
- Props: ingot stacks stamped with the yard's mark, tongs, aprons on hooks, a weighbridge dial, and the **tote board**: a sheet of boiler plate with the day's odds hung on it in cast-iron numerals on hooks, which she moves with tongs. A telegraph sounder on a shelf beside it, for bets from up the line.
- Light: hot orange from above and from the gutter, red in the bounce, shadows left black. One accent of cobalt: the blue glass in the goggles hung by the door.
- Sound: chains, the roar of a furnace next door, somebody laughing.
- **Through the door**: a brick arch wide enough for a locomotive, the rails running out through it onto the embankment and glowing dull red where they go, a lake either side, and the tail lamp of a Ladle Train getting smaller.

**Keeper: Jubilee "Jube" Tamm**, 26. First Tapper, the youngest the yard has had, which she got by being right about a pour when three older hands were wrong.

- **Look.** Short, broad, strong. Shaved head with a clean line across the brow where the goggles sit and soot above it. Forearms freckled with old spatter burns. A leather apron over bare shoulders, cobalt-glass tapping goggles pushed up on her forehead, and one gold tooth, which she cast herself from the first ingot she poured and will tell anyone about.
- **Temperament.** Loud, quick, teasing, generous with everything except money. She likes drivers and bets on them, and does not pretend the bet is not the reason she likes them.
- **How she stands to the drivers.** Appetite. The car is scrap by weight and the driver is a runner she has money on. She is the only keeper who comes out ahead or behind on what happens to a driver after they leave, and the only one who says so. She does not number them: the board carries odds on "this one".
- **How she talks.** Fast, in weights, odds and prices, laughing at her own jokes before she finishes them. She calls every driver "Freight".
- **What she wants.** Scrap: everything the outpost strips off a car is hers to melt, and the yard runs on it. Beyond that, the Ladle Train's ladle car, whole, for the yard, and a winning ticket on a driver for once.
- **Portrait.** Bust, square on, chin up, a wide grin with the gold tooth catching the light. Lit hard from above right in ladle orange with a red rim on the left; sweat and soot; the goggles on her forehead holding a small bright reflection of the ladle in cobalt, the only cold colour in the picture. Behind her, chain and a falling spark, a few strokes each. Palette of blacks, oranges and reds; fast, loaded brushwork, edges lost in the shadows. Hung beside Kessel's, the two are each other's negative.
- **Sample lines.**
  - Generic, on the payout: "Strip it, weigh it, pour it. Don't look sour, Freight, you'll have bolted on more before the first bend."
  - First visit: "The rails run hot out there. Good for smoke, bad for rubber. I've got money on you making the junction, so make the junction."
  - Arrived after midnight: "Kessel up at the Headworks will tell you the lava's punctual. Down here we say she's hungry. Same thing, fewer manners."
- **Her eight conversations, by subject.** Strip, weigh, pour. The hot rails. The junction, and the bet. The Ladle Train and the car she wants off it. The tooth. The tote board, and who bets by wire (the Cutting Shed backs the Train every time and pays up; the Sump Yard bets small and often). Kessel. What comes up the line from further down, and why it will not pour clean.

(Cast: the room was a roundhouse with the car on a locomotive turntable; four garages had a turntable, and the one that keeps it is `plains_rail`. Her chalkboard of bets by driver number is now odds on a tote board, with no numbers for drivers. "Freight" was also the Rainforest rail keeper's word and is now hers alone, and so are the goggles pushed up on the forehead and the clean line they leave.)

## 9. Build notes

Roughly cheapest first. Nothing here needs the C++ in `native/` changed.

### 9.1 Reuse, nearly free

- **Variant numbers**: Cinder Bike, Kiln Runner and the health, speed and armour changes of the others are new `EnemySpec` rows built from a base kind, as `firebike` is built from `bike` in `EnemySystem.build_specs`.
- **Wave sheet, quotas, events**: the tables in section 4 in the shape `Spawner` already reads.
- **Props**: `BiomeProps._magma` already swaps the meshes. Replace `deadTree` with mine timber and pipe.
- **The skin's look**: the "molten" widening of cracks in `ground_painted.gdshader` is already the right picture for the skin band.
- **Steam from frost**: `SmokeSystem.trigger_heat_at` exists and is what the flamethrower calls.
- **Landing rings**: the camel's spit ring and the train's shell ring (`MonsterSystem._mark`, `TrainSystem` shells) serve every slag glob, the fumarole and the Lunge.
- **Shock through lava**: the jolt loop in `main.gd` (around the `static_jolts` handling) picks one neighbour; the biome adds its lava pass over the same list.
- **Lava damage to raiders**: a pass over `EnemySystem.active` ten times a second using `hurt`, `burn_timer` and the `vx`/`vz` the scripts already write. 100 raiders is 1000 cached height lookups a second.

### 9.2 New, small

- **`Lava`** (one new script): `level(t)`, `level_at(x, t)`, `band(x, z, t)`, `ground_heat(x, z, t)`, with the key table, the breath, the west drop, the dry masks and the patch lookup. Everything else in this brief calls it.
- **Timed ground patches**: one ring buffer of discs of two types, slag (open lava without the drag) and frost crust (dry, `g = 0.3`), 64 of each, crust winning where they overlap. `TrainSystem.Fire` is the pattern for slag (a disc that hurts the car and emits fire puffs). The camel's bile pool is drawn but does no damage after the splash, so it is a model for the drawing only.
- **Cooked tyres**: the extra heat input, ceiling, grip loss and blowout, as a wrapper around `CarBody._update_tyre_heat`'s inputs and limits, plus glowing rear tyres and the whistle.
- **Fumaroles and coolant drums**: a small prop each, a timer, steam puffs (`PUFF_STEAM`) and Frost puffs through `SmokeSystem.emit`.
- **Gauge towers**: one prop, six lamps lit from the clock, using the self-lit vertex colours scenery already has.
- **Variant habits that are a hook on an event**: Clinker's hot wreck, Blast Kiln's priming and puddle ring, Foundry Rig's slag lake, Slag Slinger's and Cinderback's puddles (swap what the existing throw leaves behind).

### 9.3 New, medium

- **Open lava in the ground shader**, and the bands drawn from the exact height (9.4).
- **The Cold Road and embankment ribbons**, pads, Pump Twelve.
- **Frost crust laying**: where the car's Frost puffs are emitted, drop crust discs.
- **Bellows Rig, Ingot Runner, Magma Eel, Ash Skitter**: each a changed habit in script that already steers its base kind (`special_raiders.gd`, `monsters.gd`).
- **Reachable spawns** and the quota conditions.
- **The Ladle Train**: a renamed car, slag for molotovs, the tip on a broken band, puddles from shells.
- **The Skimmer**: a new specialist with its own model, lava-bound steering by three probes, the harpoon and cable, the pull on the car and the ways to break it.

### 9.4 New, large

- **Motherlode**: a segmented body (the worm's segment drawing, scaled), the tide-driven cycle, mortar, Swell, Lunge, inhale pull on car, raiders and smoke, the exhale cone, damage windows, and copies that share a breath. Its damage multipliers can be had without native changes by measuring the health it lost in a frame and topping it up or giving it back.
- **The two garages and two portraits.**

### 9.5 Needed from shared systems

Things this biome needs that the code does not have today, by owner.

**Terrain and look**

1. A lava layer in `ground_painted.gdshader` driven by uniforms set every frame: `lava_level`, plus the west drop's amount, start and length. The open/skin/hot thresholds must be tested against the true `world_position.y` with **no noise added**. Today `molten_level` is tested against a height that has value noise mixed in, which would draw the shore somewhere other than where the game burns the car. Noise may shape the inside of a band, never its edge.
2. A solid, flowing, self-lit paint for open lava; the present molten look kept for skin; the hot band as a wider glow reach on the crack web.
3. A cold-ground paint for the deck and pads (or leave it to the ribbon meshes).

**World and route**

4. Queries on `Route`: distance from a point to the path centreline and how far along it, the same for the railway, and the list of aprons (outposts, junction, depots, pads) near a point. `Lava`'s dry masks are built from these.
5. The path and the rail bed drawn as ribbon meshes draped on the terrain above the ground, with a per-biome material, so they cover painted lava.
6. Per-biome placement rules for scenery: density by ground height, clearance from the path, ruins only above a height, things placed at intervals along the path (pump pads, gauge towers), and a barrel variant (coolant drum).
7. Where a biome's rules start and stop at a border, as a blend value by position (`Route.biome_blend_at` is the stub for it).

**Spawner and biome framework**

8. Per-biome `WAVES`, `QUOTAS`, events and debuts, with the total trimmed to the phone budget.
9. Variants declared as base kind plus overrides plus a look, and a way to register a new script-steered kind (the Skimmer) with its model.
10. A veto on spawn points from the biome (`can_spawn_at(kind, x, z, car)`), with a fallback point on the path, and a condition on a quota (`needs open lava within 60 m`).
11. Biome-wide multipliers on burn, flame and steam damage for the round.
12. The nemesis schedule: first arrival at 30:00, a copy every 4 minutes with its index, and a callback at each so the biome can raise the level.

**Hazard hooks**

13. A per-frame biome hook that is given the clock, the car, `EnemySystem`, `SmokeSystem` and `Combat`.
14. A **continuous damage** call on the player that bypasses and does not set the half-second hit invulnerability in `main.gd::_damage_player`, with the damage flash throttled.
15. Per-frame modifiers on the car from the biome: grip scale, top speed scale and drag, an outside force (the harpoon, the inhale), a throw, and the tyre heat inputs (extra heat in, ceiling, cooling rate, a block on smoke).
16. Notices to the biome of: each blast (where, radius), each batch of the car's smoke laid (where, which compounds), each raider death (where, and whether it left a wreck), and each pickup dropped (so one on lava can be given 3 seconds).
17. A shared timed-patch and landing-ring service, since Subterranean's falling rock and Hell will want the same thing.

**HUD warnings**

18. Threat icons for `skimmer` and the nemesis in `threat_art.gd`; the eel, Cinderback, swarm and bosses reuse `worm`, `herd`, `swarm` and `boss`.
19. A one-line banner (`LAVA RISING`) that a biome can raise for a few seconds.
20. A cooked-tyre warning near the car (the rear tyres' glow is the main signal; a pulse on the existing arc around the car would do) and a flash on the Back Dash pad while hooked.

**Lighting**

21. A list of cave moods pinned to run times for an underground biome, in place of one `"cave"` mood and a `midnight_dim`. Magma's:

| Run time | Flood light (`sun_energy`, colour) | Ambient (colour, energy) | Haze | Glow | `crack_lit_reach` | Dry ground palette |
| --- | --- | --- | --- | --- | --- | --- |
| 0:00 - 9:00 | 0.7, (1.0, 0.86, 0.72) | (0.62, 0.50, 0.50), 0.6 | (0.05, 0.025, 0.025) | 0.5 | 0.3 | as now |
| 14:00 | 0.45, (1.0, 0.7, 0.5) | (0.95, 0.5, 0.36), 0.7 | (0.09, 0.025, 0.015) | 0.7 | 0.45 | as now |
| 17:00 - 27:00 | 0.25, same | (1.0, 0.42, 0.24), 0.8 | (0.16, 0.04, 0.015) | 0.85 | 0.7 | x0.85 |
| 30:00 on | 0.1, same | (1.0, 0.3, 0.12), 0.9 | (0.28, 0.06, 0.02) | 1.0 | 1.0 | x0.75 |

The 14:00 row is the mood `WorldLook.BIOMES` has for Magma today with the flood light turned down from 0.6. Shadows from the flood light fade with it (`shadow_opacity` 0.65 to 0.3), since by midnight the light is from below.

22. Self-lit rear tyres on the car model, driven by tyre heat.

**Tools**

23. `tools/bench.gd` and `tools/census.gd` taking a biome and a start clock, so the 100-enemy budget can be checked at 30:00 with lava patches and Motherlode on screen.

### 9.6 Open questions left to tuning

- Whether 16 health a second is right for lava once chassis health tiers are in play.
- Whether Frost crust makes Frost a must-pick here. If so, shorten the crust to 4 seconds before making anything else worse.
- Whether lava kills paying no scrap makes the shoreline trick feel unrewarding. If so, pay a quarter.
