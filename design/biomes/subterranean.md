# Subterranean zone: design brief

Biome 6 of 8, id `subterranean`. The first underground round. Read `design/PLAN.md` first; this brief only adds to it. All enemy numbers here are before the biome's baseline multiplier, which the biome framework owns.

## Summary

- **Place**: Pit Nine, a worked-out mine under the dead city. Lamp-lit galleries cut between pillars of rock, opening now and then into pillar halls and natural caverns.
- **What it asks of the driver**: precise drifting between walls, and reading the roof. On the surface the ground was the only thing to watch. Here the danger is announced overhead and lands on the floor.
- **The clock**: the mine's lighting and the roof. Lamps burn steady, then brown out, then the mains fail and a third of them come back blue, then those die too. Tremors get stronger and closer together the whole way, and each one brings rock down.
- **Unique mechanic**: the roof. Rock falls on a schedule set by the clock, every fall is warned on the floor, it kills raiders as readily as it hurts the car, and the player can bring it down on purpose by knocking out pit props.
- **Who lives here**: the Pit Clans (raiders who went under when the city died, on chalk-white machines with cap lamps), and Ore Grubs, pale rock-eaters that come out of the walls once the tremors wake them.
- **Nemesis**: the Knocker, the thing that has been causing the tremors. It travels inside the rock.
- **Not here**: fire. No molotov bikes and no burning ground. Fire belongs to Magma, and keeping it out is what lets Magma feel hotter.

## 1. Feel

Cold, close and man-made. The surface biomes were wide and bright and the threat came from the horizon. Here the player can see one screen of floor cut out of blackness, the walls are near enough to clip, and sound carries: tyre squeal rings, engines echo before their lamps show.

The mood has three movements.

1. **A working mine with nobody in it (0:00-9:00).** Warm lamps every 16 m, fans humming, water dripping. It feels safe and a little eerie. The player learns the galleries, laps a pillar, finds out what a gallery full of smoke does to a file of bikes.
2. **Something is wrong (9:00-17:00).** The fans stop. The lamps go amber and start to fall. The mains fail at 14:00 and the mine goes blue. The Pit Clans start bringing the roof down on purpose, and the first grubs come out of the walls.
3. **Get out (17:00-30:00 and after).** Tremors every half minute, rock coming down in patterns, the blue lamps dying from the west. By 30:00 the only light is what the car, the raiders, the ore and the crystals make, and the roof is going. Then the Knocker comes through the wall.

It must stay a notch below Magma. The Subterranean zone is dark, cold and collapsing. It is never hot, never burning, and the player is under pressure to leave, where Magma should feel like being chased.

## 2. The clock

There is no sky. The same 30-minute round clock is told by three things at once: **lamp state**, **tremor strength and spacing**, and **how much rock is falling**. The HUD clock is unchanged.

### Lamps

A string of work lamps hangs from the unseen roof along the path only, one every 16 m, each throwing a pool of light 7 m in radius on the floor. Side galleries get one lamp at each cross-cut mouth. Caverns have none: they are lit by crystals, mushrooms and ore.

A lamp is in one of five states: **warm** (`Color(1.0, 0.86, 0.55)`), **amber** (`Color(1.0, 0.62, 0.25)`, 70% brightness), **emergency** (cold blue-white `Color(0.62, 0.78, 1.0)`, 60% brightness), **dead** (hangs dark) and **fallen** (gone; a broken shade on the floor).

During a tremor every hanging lamp on screen swings for the length of the tremor plus 3 s, and its pool of light slides up to 2 m either way across the floor. Moving pools of light are the first thing the player notices in every tremor, before anything falls.

A falling lamp drops 7 m in 0.9 s and bursts in a puff of sparks. It does no damage to the car. It staggers a raider it lands on for 0.5 s. It exists to be seen.

### Tremors

| Size | Lasts | Camera shake | Lamps | Rock (see section 5) |
| --- | --- | --- | --- | --- |
| M1 settle | 2 s | 0.15 | sway 10°, none fall | 0-1 rockfall, not aimed |
| M2 shock | 4 s | 0.30 | sway 25°, 1-2 fall on screen | one pattern of 3-5 rockfalls |
| M3 quake | 6 s | 0.50 | sway 40°, 3-5 fall | two patterns, 6-9 rockfalls, plus 1 roof fall; 25% of pit props within 60 m snap |
| M4 big one | 8 s | 0.70 | every lamp on screen swings, 6+ fall | three patterns, 10-14 rockfalls, plus 2 roof falls; 50% of props within 60 m snap |

Every tremor starts with a low rumble 0.8 s before the shake, so it is heard first.

### Stage by stage

The stages line up with the surface's day, golden hour, twilight, dusk and midnight.

| Clock | Surface equivalent | Lamps on the path | Cave light (share of the `cave` mood in `WorldLook.BIOMES`) | Tremors | What is heard |
| --- | --- | --- | --- | --- | --- |
| **0:00** | Day | 100% warm, steady | 100% | None until 3:00. At 3:00 one M1 with a single rockfall 30 m ahead in plain view, as the lesson. Then M1 every 75 s. | Fan hum, drips, the odd creak. Tyres echo. |
| **9:00** | End of day | 100% warm, then the brown-out begins | 100% | Scripted M3, "the first shock". From here M2 every 60 s. | The fan hum drops in pitch over 3 s and stops. The silence after it is the cue. Dust hisses from the roof. |
| 9:00-14:00 | Golden hour | Warm lamps turn amber one by one, west to east; 30% have fallen or died by 14:00 | Slides from 100% to 70% | M2 every 60 s | Lamps buzz. Timber groans before each shock. |
| **14:00** | Twilight | Scripted M3, "mains fail": every lamp dies at once. 3 s of darkness with only vehicle lamps, ore and crystals. Then the emergency circuit starts and one lamp in three relights blue-white. | Drops to 25% for the 3 s, then 50% | M2 every 45 s | A bang from the switchgear, then a rising electrical whine as the emergency circuit charges, then a steady thin buzz. |
| **17:00** | Dusk | Emergency lamps only (one in three), all remaining warm lamps dead and falling | 45%, and it holds here until 27:00, as the surface's blue dusk holds | M2 every 40 s, closing to every 25 s by 27:00; every third is an M3 | Rock ticking and cracking between tremors. Grubs chewing inside the walls. |
| **27:00** | Last of dusk | Scripted M4, "the big one". The emergency lamps then die in a wave that travels west to east at 60 m/s, passing the car, and by 30:00 none are lit. | Slides from 45% to 25% | M3 every 25 s | A long groan of the whole roof. Three slow knocks from far off, the first time the Knocker is heard. |
| **30:00** | Midnight | 0%. Blackout. | 25% (the existing `midnight_dim`) | Scripted M4 as the Knocker breaks through. Then M3 every 20 s. | Constant low rumble, rock rain, knocking that has a direction. |

### Staying readable at the darkest

Things that never go out, whatever the clock:

- **Ore seam at the foot of every wall**: a self-lit teal line (`Color(0.35, 0.95, 0.88)`, the ore colour already in `biome_props.gd`) 0.3 m high along the base of every rock face. It outlines every wall, pillar and bend past the reach of the headlamp. This is the single most important readability device in the biome.
- **Escape-way arrows**: photoluminescent green chevrons (`Color(0.45, 1.0, 0.55)`) painted on the floor of the path every 24 m, pointing east. They mark which gallery is the path and which way the next outpost is.
- **Rock warnings**: drawn unshaded, with a white rim (section 5).
- **Vehicle lamps**: on from 0:00, as `VehicleLights` already does underground. Creatures that carry no lamps have self-lit crystals or eyes instead.
- **The car's headlamp and halo**, crystals, mushrooms, and the lit smoke itself.
- The cave light never goes below 25%.

## 3. Ground and obstacles

### How a cave reads with no ceiling

The camera today is not a turning chase camera: `main.gd` holds `_cam_yaw` at 0, so it always looks north from the south, pitched about 52° down, and a car heading east drives left to right. A screen shows about 100 m north to south. The rules below are written for that view. If the camera is later made to turn with the car, replace rule 2 with "every rock top is 2.5 m high".

1. **The floor is cut out of black.** Everything that is not floor is rock, and rock tops are flat, unlit and the colour of the cave haze (`Color(0.035, 0.035, 0.06)`), with no flecks or cracks. The screen is mostly black with lit floor running through it. This alone says "underground".
2. **Far walls stand, near walls are cut away.** A rock mass is 5 m high. Its south face, which the camera sees, is a vertical painted wall. Its north edge, which would hide the floor behind it, is bevelled from 5 m down to 1.2 m over the last 4 m. So every gallery shows a proper wall on its far side and a low lip on its near side, and less than a metre of floor is hidden.
3. **Things hang from a roof that is not drawn.** Lamps on cables, stalactites over the rock tops and gallery edges (never over the middle of a gallery), dust trickles and drips. Their tops fade into the haze colour at 12 m.
4. **Steel arches cross the path** every 32 m: yellow-painted ribs 7 m high, legs against the walls, 0.5 m thick so they hide the car for a frame at most. Side galleries have timber sets every 16 m. From above they read like sleepers on a track and say "tunnel" at a glance.
5. **Light arrives in pools**, not as daylight, and the far end of every gallery fades into the haze.

### The plan of the mine

The mine is generated along the path as a strip of **workings** with solid rock to north and south. Off the path there are side galleries, pillar halls and caverns, so there is still somewhere to go, but there is no open ground.

The strip is a chain of **districts**, each 600-1000 m long, chosen at random with these shares. The first 1.2 km of the round is always a twin district.

| District | Share of length | Shape |
| --- | --- | --- |
| **Twin district** | 45% | The path (24 m wide, 22-26) with a side gallery (16 m wide, 14-18) either side, separated from it by a row of pillars. The whole section is 100 m wide: one screen. |
| **Pillar hall** (a worked-out stope) | 20% | One room 120-180 m long and 90-110 m wide, holding a regular grid of round-cornered pillars 9 m across, 28 m centre to centre. A slalom. |
| **Cavern** | 20% | A natural void 140-240 m long and 100-160 m wide with an uneven edge, 4-9 stalagmite columns, crystal clusters, mushroom patches and sump pools. Bosses and the Knocker's rise happen here. |
| **Single road** | 15% | The path alone, 26 m wide, no side galleries. Never longer than 300 m. The tense stretches. |

Rules the generator follows:

- **Pillars** in a twin district are stadium-shaped (a rectangle with rounded ends), 22 m thick and 40-72 m long, with the long side along the path. The gaps between them are **cross-cuts** 14 m wide. Cross-cuts on the north row are offset half a pillar from those on the south row, so junctions are T-shaped, never crossroads.
- **One lap of a pillar is one ring of smoke.** A lap around a typical pillar (56 m long) along the middle of the galleries is about 224 m, which is 8 s at 28 m/s, and tyre smoke lives 8 s here (below). Keep pillar sizes inside the ranges above so this stays true.
- **Bends.** The path's centreline never turns tighter than 160 m radius, except one marked **drift bend** every 1.5 km or so: radius 70-90 m, with the gallery widened to 30 m through it.
- **Forks.** In a twin district every cross-cut is a fork, so one every 54-86 m. Every 1.2-2 km the path itself splits around a **barrier pillar** 100-160 m long and 40 m thick, into two branches 20 m wide that rejoin. One branch carries the lamps and arrows. The other is unlit and holds a scrap cache and a cluster of pit props. The railway junction (section 7) is the one large fork.
- **Floor.** Use the desert heightfield at 0.35 of its height, so the floor rolls by no more than 1.6 m. Paint it with the `subterranean` ground already in `WorldLook.BIOMES`.
- **The west end** of the round is the shaft-bottom station (section 8). The gallery ends in an old roof fall 80 m west of it. There is nothing to drive back to.
- **The east end.** Over the last 1.5 km the pillars thin out and the galleries widen into natural tubes; over the last 400 m (`Route.BORDER_BLEND`) the rock warms from slate to basalt, cracks begin to glow, sump water steams and the lamp shades are scorched. No lava flows on this side of the border.

### Walls

The collision world is circles in a grid (`World.Collider`, read by the native code), and that cannot change. So a wall is a row of circles:

- Along every rock face place hard colliders of **radius 6 m, centred 6 m behind the face, 6 m apart**. The face this makes is scalloped by 0.8 m, which reads as rough rock and lets a car slide along it without snagging.
- Hall pillars and stalagmite columns are a single hard circle of radius 5 m.
- The inside of a rock mass needs no colliders.
- The existing rule for hitting something hard already suits galleries: only the speed into the wall counts, so sliding along a wall at a shallow angle costs speed but no health. Keep it.

The generator also keeps a **floor mask**: a grid of 4 m cells over the streamed area saying open or rock, and the distance from each open cell to the nearest wall. Spawning, rock targeting and the nemesis all read it.

### What blocks, what slows, what breaks

| Thing | Effect | Notes |
| --- | --- | --- |
| Rock faces, hall pillars, stalagmite columns (`spire` slot) | Block. Permanent. | Hard colliders. |
| Steel arch legs, timber set legs | Block | Radius 0.6 m, tight against the wall, never in the roadway. |
| Dead mine vehicles (the `wreck` prop, kept as it is) and derailed tubs | Block | At gallery edges only. |
| **Boulder** (left by a roof fall) | Blocks. Radius 3.5 m. | 120 health against rams and blasts only; breaks into rubble. Bullets and smoke do nothing to it. |
| **Rubble** (left by a rockfall) | Slows. A patch 2.4 m in radius. | The car loses 30% of its speed crossing it and scatters it. No damage. Bikes that hit it above 9 m/s crash. Lasts 90 s if nobody breaks it. Not a collider: a patch the hazard system checks. |
| **Sump water** (caverns only, in the lowest ground) | Slows | Pools 10-25 m across. Top speed -25% for car and raiders, and **wet tyres make no smoke** while in the water and for 0.6 s after. Painted by the ground shader's existing low-ground pool layer, dark teal, no glow. |
| **Pit props** (`deadTree` slot: the timber post with a lamp, already modelled) | Break, and bring the roof down | Section 5. |
| **Ore crystals** (`cactus` slot) | Break | Rooted like a cactus. They shatter and drop 1-2 scrap. They are this biome's scrap barrels. |
| Loose ore tubs (in place of tyre stacks) | Shoved about | Loose bodies, as tyre stacks are. |
| Boulders and rock clusters (`rockA`, `rockB`) | Block | Scattered in caverns and at gallery edges only. |
| Mushrooms (`shrub`), pebbles | Nothing | Dressing. |
| Cart track | Nothing | Narrow-gauge rails set flush in the floor of the path. They matter because of runaway carts (section 4). |

### Reading the path in the dark

The path is the only gallery with the lamp string, the arches, the escape arrows and the cart track. Unlit side galleries show only their ore seams. The HUD's arrow back to the path and the distance to the outpost work as on the surface.

### Never boxed in

1. No dead ends. Every gallery joins another at both ends. Alcoves are at most 8 m deep.
2. The middle 12 m of the path is the **running lane**. The generator puts nothing solid in it, and a boulder that would land in it becomes rubble instead.
3. A boulder is refused, and becomes rubble, if it would leave less than 9 m of clear width across that gallery, counting other boulders within 6 m along it.
4. Rock warnings active at the same moment always leave a clear lane at least 8 m wide across any gallery.
5. In a single road, packs and bosses arrive from one end only, never both.
6. Rubble breaks under the car at any speed above 4 m/s.

Boulders are permanent, so a player who laps one pillar for minutes will slowly wall themselves in to rule 3's limit. That is intended: it is this biome's push east.

### Smoke in a gallery

This is the reward for learning to drift between walls, and the brief leans on it.

- **Still air.** Tyre smoke lives 1.45 times as long underground (5.5 s becomes 8 s).
- **A drift plugs a gallery.** A handbrake slide at 25 m/s sweeps most of a 24 m gallery, so one slide lays smoke wall to wall. Everything chasing has to drive through it; there is no going round.
- **Raiders arrive in files.** Down a gallery they come nose to tail (section 4), so one plug takes a whole file.
- **The kill loop.** Lapping a pillar brings the car back onto its own smoke just as it thins, with the pack still inside it.
- **It looks good.** Smoke passing under a lamp is lit warm from above; after the blackout it glows in the headlamp, and raiders inside it show as the grey silhouettes the game already draws.
- **It sounds good.** Put a short reverb on engine and tyre sounds in galleries and a longer one in caverns.

Smoke is not stopped by walls (that would need native changes). It may drift a few metres into rock, where it is drawn over black and harms nothing that matters.

## 4. Raiders

### Who lives here

**The Pit Clans.** When the city died, the people who ran the mine stayed in it. Generations on they are pale, goggled, and at home in the dark. Their machines are painted chalk white with black and yellow hazard stripes, carry mining gear (drill steels, ore tubs, roll cages against rock) and every rider wears a cap lamp, drawn as a bright head glow. They know the roof and they use it.

**Ore Grubs.** Blind, pale rock-eaters the size of a buggy, with ore crystals growing along their backs. They live in the walls. The tremors wake them. They are the Knocker's young.

### Variants

Each is a base kind plus exactly what is listed. Anything not listed is the base kind's.

| Id | Name | Base | What changes |
| --- | --- | --- | --- |
| `pitbike` | Pit Bike | `bike` | Health 8 to 10, speed 24 to 22.5. The rider swings a pick handle (the pipe, same damage). Spawned in **files** of 3-6, nose to tail 3.4 m apart, down one gallery. |
| `tubbuggy` | Tub Buggy | `buggy` | Health 26 to 30, front armour 18 to 24. A cut-down ore tub with a roll cage: rock does half damage to it. |
| `oretruck` | Ore Truck | `truck` | Health 110 to 130, mass 1.5 to 1.8, speed 13.3 to 12.5, scrap 7 to 9. Heavy enough to drive through rubble without slowing and to snap pit props, so a truck can bring the roof down on its own side or on the car. |
| `shaftrunner` | Shaft Runner | `interceptor` | Health 60 to 52, speed 24.5 to 26. Matte black and **runs dark**: no headlamp beam, tail glows only, and a dim violet stripe along its roof so it can always be found from above. Loud, high engine note. |
| `powdercart` | Powder Cart | `bomber` | Blast radius 7.5 m to 6.5 m. Its blast **always brings down a roof fall** on the same spot (section 5), whoever set it off. |
| `grub` | Ore Grub | `buggy` | Health 26 to 44, speed 18.2 to 15.5, turn 2.1 to 2.4, no armour, damage 7 to 9, scrap 2 to 3. No lamps; teal crystals on its back are self-lit. **Comes out of a wall**: a patch of rock face 18-40 m from the car cracks and glows for 1.2 s, then it drops out in a burst of dust. Rock does not hurt it, and it eats rubble it crosses (the patch is removed). |
| `lamprig` | Lamp Rig | `drummer` | Same numbers. A floodlight truck: its rally aura is drawn as a pool of harsh white light of the same radius, in place of the crimson rings. Smoke, nets and frost put the light out, as they jam the speakers. Killing one leaves its pack in the dark. |
| `shotfirer` | Shotfirer | `camel` | Health 190 to 160. A clansman on a blind white pit mule with a lamp on its harness. In place of bile it throws a satchel charge up into the roof: the same ring on the floor for the same 1.05-1.5 s, then a **rockfall** lands there (radius 3.2 m, damage 14) and leaves rubble, not a pool. From 17:00 every third throw is three charges in a line across the gallery, 9 m apart. Smoke in the way makes it throw wide, as with the camel. |
| `skip` | Skip Drop | `pod` | There is no carrier. Two ore skips are dropped down a borehole: each shows a shadow and an **amber** ring for 1.4 s, lands (6 damage within 2 m), then counts down and hatches 2 Pit Bikes exactly as a Drop Pod does. White ring means get out; amber ring means go and smash it. |
| `orerunner` | Ore Runner | `hoarder` | Same numbers. An ore tub heaped with glowing teal ore. It flees along the galleries away from the car, and it clips any pit prop within 4 m of its line, dropping the roof behind itself. |
| `cart` | Runaway Cart | `scarab` | Health 9 to 40, speed 29 to 26, mass 0.25 to 1.2, scrap 0.6 to 3. An unmanned ore tub. **Follows the cart track** where a scarab runs straight. Hitting one costs the car 8 health and a hard shove. Smoke does nothing to it; rams, blasts and bullets break it and spill its ore. It mows down any raider on the track. |
| `crusher` | Crusher Rig | `rig` | Health 900 to 1000, front armour 40 to 48, speed 15.4 to 14.5. A toothed crusher drum across its nose: it destroys boulders, rubble and pit props it touches. Rock does a quarter damage to it. |
| `seameater` | Seam Eater | `rig` | Health 900 to 1100, no armour on any face, speed 15.4 to 13.5. An elder grub the size of a rig. Comes out of a wall as a grub does, with a 3 s warning and the whole face glowing. Rock does not hurt it. No lamps. **Bursts into 6 Ore Grubs** when killed. |

There are no molotov bikes, dromedaries, sandworms, scarabs or Bike Carriers here.

### Wave sheet

Same form as `Spawner.WAVES`: the head-count the field is topped up to at the start of the minute, sliding to the next row, and what the waves are made of. The numbers are lower than the Desert's on purpose: enemies arrive concentrated in galleries, the rock and the wall colliders cost frame time, and the budget is about 100 alive. The framework's baseline makes them tougher, not more numerous.

| Minute | Field | Roster (kind, weight) | Notes |
| --- | --- | --- | --- |
| 0 | 3 | pitbike 1 | |
| 1 | 10 | pitbike 4, tubbuggy 1 | Tub Buggies debut |
| 2 | 18 | pitbike 3, tubbuggy 2, powdercart 0.6 | Powder Carts debut |
| 3 | 26 | pitbike 2, tubbuggy 3, powdercart 0.7 | |
| 4 | 34 | pitbike 4, tubbuggy 2, oretruck 1, powdercart 0.7 | Ore Trucks debut |
| 5 | 32 | tubbuggy 3, oretruck 2, powdercart 0.6 | dip for the heavies |
| 6 | 44 | pitbike 5, tubbuggy 1, powdercart 0.8 | |
| 7 | 50 | pitbike 3, tubbuggy 3, oretruck 1 | |
| 8 | 56 | pitbike 4, tubbuggy 2, powdercart 0.8 | |
| 9 | 40 | tubbuggy 2, oretruck 2 | dip: the first shock, Shotfirers arrive |
| 10 | 58 | pitbike 5, tubbuggy 2, powdercart 1.0 | |
| 11 | 66 | pitbike 3, tubbuggy 2, oretruck 1, powdercart 0.7 | |
| 12 | 52 | pitbike 3, grub 2 | dip: Ore Grubs debut |
| 13 | 62 | pitbike 3, tubbuggy 2, grub 1.5, powdercart 0.7 | |
| 14 | 44 | shaftrunner 2, grub 2 | dip: mains fail; Shaft Runners debut |
| 15 | 60 | pitbike 4, shaftrunner 1.5, powdercart 0.8 | |
| 16 | 72 | pitbike 4, tubbuggy 2, grub 2, powdercart 0.8 | |
| 17 | 64 | oretruck 2, shaftrunner 2, grub 2 | |
| 18 | 80 | pitbike 5, tubbuggy 2, powdercart 1.0 | |
| 19 | 84 | pitbike 3, grub 2, shaftrunner 2, powdercart 0.8 | |
| 20 on | | rows 16-19 repeat | |
| 30 on | | the same rows at 85% of their field | leaves room for the Knocker and the rock |

Total alive is held to 100: a pack, hatch or cart run that would pass 96 is skipped, not queued.

### Quotas

Same form as `Spawner.QUOTAS`.

| Kind | From | Alive at first | Alive when full | Full at | Respawn | Warned |
| --- | --- | --- | --- | --- | --- | --- |
| `lamprig` | 3:30 | 1 | 2 | 14:00 | 20 s | first time |
| `skip` (counted in drops of two) | 5:30 | 1 drop | 2 drops | 15:00 | 26 s | first time |
| `shotfirer` | 9:20 | 1 | 4 | 21:00 | 16 s | first time |

### Events

| Event | When | What |
| --- | --- | --- |
| **Ore Runner** | Every 105 s from 1:45 | One `orerunner`, as the Scrap Hauler chase. |
| **File** | Every 65 s (the war party slot) | `4 + floor(seconds / 45)` Pit Bikes, at most 18, in one file down one gallery; from ahead 6 times in 10. |
| **Powder Run** | Every third war party from 2:00 | 2 Powder Carts in file, rising to 4 by 14:00. Set off the first and the chain goes, roof and all. |
| **Dark Run** | Another third of war parties from 14:15 | 3 Shaft Runners, rising to 6 by 24:00. |
| **Hatch** | From 17:00, every other File is a Hatch instead | 6 Ore Grubs, rising to 12 by 27:00, out of both walls along 60 m of gallery beside the car, with a 1.5 s warning along the whole stretch. |
| **Runaway carts** | From 9:45, with any M2 or stronger tremor, if a cart track is within 40 m of the car and 70 s have passed since the last | 5 carts, one more every 3 minutes, at most 9. Warned 3.5 s ahead: the rails ring, a light shows down the track, and the usual off-screen marker points at it. They come along the path's cart track from ahead. The track swaps sides of the path every 200 m or so, so neither side is always safe. |
| **Boss** | Every 165 s from 3:00 | Crusher Rig. From 15:00 it alternates with the Seam Eater. |

Debuts, for the debug clock: Tub Buggies 1:00, Ore Runner 1:45, Powder Carts 2:00, Crusher Rig 3:00, Lamp Rigs 3:30, Ore Trucks 4:00, Skip Drops 5:30, Shotfirers 9:20, Runaway carts 9:45, Ore Grubs 12:00, Shaft Runners 14:00, Dark Runs 14:15, Seam Eater 15:00, Hatches 17:00, the Knocker 30:00.

## 5. The unique mechanic: the roof

One system with three faces: rock that falls on the clock, rock the player brings down, and rock the enemy brings down.

### A fall

There are two sizes.

| | Rockfall | Roof fall |
| --- | --- | --- |
| Warning | 1.6 s | 2.6 s (1.5 s when a pit prop caused it) |
| Radius | 3.2 m | 7 m (9 m from a pit prop) |
| Damage to the car | 14, and a shove of 8 m/s outward | 34, and a shove of 12 m/s |
| Damage to raiders | 5 times that, times the current raider health scale: kills anything up to an interceptor | 5 times that, times the scale: kills anything but a boss |
| Leaves | One rubble patch | One boulder and four rubble patches around it |

Damage to the car is flat. The clock changes how many fall, never how hard one hits.

### The warning

Every fall is told the same way, so the player learns one sign:

1. **A crack** overhead, a positional sound, at the moment the warning starts.
2. **Dust and pebbles** stream down onto the spot from the top of the screen.
3. **A shadow** on the floor: a black disc that grows from 30% to the full radius of the fall, as the rock's shadow would.
4. **A white ring** (`Color(0.95, 0.95, 1.0)`) at the full radius, unshaded so it shows in a blackout, with a second ring closing in on it and meeting it at the moment of impact, as the War Train's shell markers do.

White ring over a black disc means rock, here and nowhere else in the game. The existing rings keep their colours (worm orange, bile green, bomber red-orange, pod amber).

On impact: a dust burst, stone gibs, camera shake 0.3 (0.6 for a roof fall), a thud scaled by distance.

### How it scales

Rock comes two ways: in **patterns** during tremors, and as a **background** trickle between them.

| Clock | Background | Tremors | Falls a minute, roughly |
| --- | --- | --- | --- |
| 0:00-3:00 | none | none | 0 |
| 3:00-9:00 | none | M1 every 75 s | 1 |
| 9:00-14:00 | one every 20 s | M2 every 60 s | 7 |
| 14:00-17:00 | one every 12 s | M2 every 45 s | 10 |
| 17:00-27:00 | one every 10 s, closing to one every 5 s | M2 every 40 s closing to 25 s, every third an M3 | 14, rising to 25 |
| 27:00-30:00 | one every 3 s | M3 every 25 s | 40 |
| 30:00 on | one every 2 s | M3 every 20 s | 55, before the Knocker's own |

Half of the background falls are **aimed**: placed where the car will be when the warning runs out, led by 0.55 to 1.0 of the warning time and scattered by 5 m, as the train's shells are. The rest land on open floor 12-50 m from the car, ahead of it 7 times in 10.

Patterns, laid along the gallery the car is in:

- **Stitch**: five rockfalls in a line along the gallery, 9 m apart, starting 14 m ahead of the car and landing 0.25 s apart, covering one side of the gallery.
- **Curtain**: a line across the gallery 30-40 m ahead, landing together, with one gap at least 8 m wide.
- **Scatter**: 3-5 on open floor within 45 m, at least 7 m apart.
- **Ring** (M3 and M4 only): six at 14 m around the car, then a roof fall on the centre 0.9 s later. Leave through a gap.

Limits and fairness:

- At most 16 warnings at once (24 once a Knocker is alive).
- The clear-lane and boulder rules of section 3 hold.
- No aimed fall for 2.5 s after rock has hurt the car.
- No rock within 150 m of the round's start, within 60 m of an open outpost gate, or inside a depot (section 7), which has a steel roof.

### Pit props: bringing it down yourself

About once every 180 m of gallery there is a patch of **bad roof**: one to three timber props (the `deadTree` slot's post with its hanging lamp) standing 3-5 m out from a wall, on a floor painted with black and yellow chevrons, under a steady trickle of dust. They creak when the car is within 30 m.

- A prop **breaks** when the car hits it at 8 m/s or more (no damage, 15% of speed lost, like uprooting a cactus), when a heavy raider drives through it, when a blast reaches it, or when rock lands on it. Set its root strength to 9 on today's scale (`World.steer_around_obstacles` compares it with mass times speed times 0.58): Pit Bikes, Tub Buggies and Powder Carts steer round a prop, and Ore Runners, Ore Trucks, Shaft Runners, Lamp Rigs and bosses plough through.
- 1.5 s after a prop breaks, a **roof fall 9 m in radius** lands on where it stood. Any prop within 14 m snaps 0.4 s later and brings down its own, so a row of three makes a wall of rock.
- Raiders killed by a fall the player caused count as the player's kills and drop their scrap.

The intended play: drive through a prop with a pack behind you and be 35 m away when the roof comes down on them. The boulders it leaves then slow whatever follows.

### Blasts shake the roof

Any explosion 6 m or more in radius, whoever made it, may bring a rockfall down on its own centre (1 s delay, then the usual 1.6 s warning): 35% of the time before 14:00, 60% from 14:00, always from 27:00, and never more than one every 0.5 s. A Powder Cart's blast always brings a roof fall. So the player's own grenades, mines and rockets hit harder down here and leave rubble behind, and a mine dropped behind the car is the better for it.

### Answers

- **Drifting**: the fall is a spot on the floor and the warning is long enough to slide round it. The patterns are driving puzzles with a known answer (take the open side of a stitch, the gap in a curtain, a gap in a ring).
- **Smoke**: does nothing to rock. It blinds the Shotfirers who aim it and jams the Lamp Rigs, and a smoke plug holds a pack on the spot where the rock is about to land.
- **Speed**: an aimed fall is led for the car's speed at the moment the warning starts. Changing speed, in either direction, beats it.
- **Weapons**: rams and blasts break boulders. The Ram Plow clears rubble with no loss of speed.
- **The enemy**: none of them read the warnings, except that grubs and the Seam Eater are immune and the Crusher mostly so. Everything else can be led under it.

## 6. The nemesis: the Knocker

Miners have always said that something knocks on the walls before a roof comes down. In Pit Nine it is real, it is the size of a train, and every tremor in the round has been it getting closer.

### Look

A blind, stone-plated rock-eater 47 m long: a head, seven body segments and a tail, each 5.2 m long, 4.4 m wide and 4 m high. The plates are slate, cracked and studded with teal ore crystals that are self-lit, so its whole length shows in a blackout. Between the plates, eight soft **bands** of pale amber flesh open as it flexes. The head is four stone petals that open on a gullet lined with crystal teeth. It has no eyes. Two blunt forelimbs like pile-drivers hang under the head: these are what knock.

### Where it is

It lives **inside the rock** and cannot be touched there. Its position shows as a patch of glowing cracks sliding along the wall face nearest the car, with dust falling from it, and its knocking is a positional sound. It travels through rock at 30 m/s and crosses open floor only by attacking.

At 30:00, with the scripted M4, the wall beside the path 60 m ahead of the car bulges and cracks, three knocks sound 0.6 s apart, and it comes through.

### Patterns

It runs a 28 s cycle: lunge, knock, lunge, knock, rise.

1. **Lunge.** It crosses the gallery the car is in, wall to wall, 26-40 m ahead of the car. Warning 1.5 s: the wall it will leave cracks and glows, and a lane 6 m wide is drawn across the floor with an arrow for its direction, fixed for the last 0.7 s. Then the head bursts out and the body crosses at 34 m/s, so the lane is a moving wall for about 2.1 s. The head does 40 damage and throws the car at 16 m/s; the flank does 22 and bounces it like a wall. In a twin district the way round is the next cross-cut; in a hall or cavern, the open floor.
2. **Knock.** Three knocks 0.6 s apart, then one rock pattern from section 5 (ring, stitch or curtain) centred on the car, with the ordinary warnings.
3. **Rise.** Where there is 30 m of clear floor (caverns, halls, junctions), it comes up through the floor as the sandworm does: a ring for 1.6 s, fixed for the last second, then a breach for 30 damage. Its head and three segments stand as a tower for 5 s. While up it **hammers**: once a second, a ring of eight rockfalls lands around it, at 10 m, then 18 m, then 26 m, each ring turned 22.5° from the last. Where there is no room it lunges again instead.
4. **Eating a pillar.** Every 40 s, while travelling, it passes through a pillar within 80 m of the car. The pillar's faces glow and rumble for 3 s, then it collapses into rubble and three boulders. Each pillar eaten raises the background rock by 20%, up to double. This is how it wins a long fight: the galleries, and the kill loops with them, are taken away.

### What hurts it

- The plates take nothing from anything.
- The **bands** and the open **gullet** take damage, and only while it is on the floor (crossing or risen): smoke and blasts in full, rams as the War Train's weak points do (no damage to the car), bullets at half. The gullet takes double. All of it comes off one health pool, so smoke laid along its whole length hurts it eight times over.
- **Rock.** A rockfall on it takes 1.5% of its full health. A roof fall takes **8% and stuns it for 3 s**: it lies still on the floor with every band flared open and taking double. It cannot be stunned again for 6 s.

Health: 12 times a War Rig's at 30:00 on this biome's baseline. With today's numbers a War Rig has about 9,400 at 30:00, so about 113,000 before the baseline.

### Why it is nearly unbeatable

It can be hurt for about a third of the time, through eight narrow bands, in a blackout, with more than 50 rocks a minute falling, the wave sheet still running, and the map being eaten from under the player. A run-of-the-mill build cannot put enough smoke into a 2 s crossing to matter and cannot afford the hits it takes trying. And at 34:00 there are two.

### Each copy

A copy joins every 4 minutes. Copy number `n` (the first is 0):

- Health times `1 + 0.4 n`.
- Speed through rock `30 + 3 n` m/s, at most 42.
- Every warning it gives is multiplied by `1 - 0.08 n`, never below 0.7.
- It knocks every `9 - n` s within its cycle, never less than 5.
- From copy 1: after a lunge it turns inside the rock and crosses back 1.2 s later, 12 m further along.
- From copy 2: it lunges on a diagonal, so the lane covers more of the gallery's length.
- From copy 3: it hammers four rings when risen, the last at 34 m.
- Their bands differ in colour (amber, white, violet, then red) so they can be told apart.

With several alive, no more than two lanes are ever active within 60 m of the car, and the fairness rules of section 5 still hold.

### How it can be beaten

It is the sixth nemesis and should need both a finished build and a player who knows the biome.

1. **Use the roof on it.** A pit prop knocked out as it crosses or rises nearby drops a roof fall on it: 8% and a 3 s stun. The player needs to have left props standing, or to fight in ground not yet shaken. Tremors snap props near the car, so fresh ground to the east is where the props are, which keeps the fight moving toward the outpost.
2. **Powder Carts are ammunition.** They keep arriving in the waves. Do not kill them: lead one alongside the Knocker and let it go off. Its blast brings a roof fall.
3. **Drift its whole length while it is stunned.** Eight bands at double damage, all in smoke at once, for 3 s. This is where the damage is done, and it rewards one long clean slide down a 47 m flank between two walls.
4. **What Knowledge buys.** Top speed and nitro to leave a stitch and reach a lane in time; handling to drift among boulders; health for the mistakes; tyre heat to keep smoking through a 3 s window. A maxed build that lands seven or eight roof falls and smokes each stun kills it in about three and a half minutes, just before the second arrives.

The payout is the plan's: a scrap jackpot at once, bonus upgrade points at the next outpost, and `magma_path` and `magma_rail` unlocked as places to start.

## 7. The railway

The line carries on underground as the mine's **main drift**: standard track on ballast in a tunnel of its own.

- **The tunnel** is 30 m wide. The track runs 8 m from the north wall, which leaves an 18 m roadway on the south, the camera's side, so the train is never between the camera and the car. A service gallery 14 m wide runs alongside to the south behind long pillars (120-200 m), joined by cross-cuts, so there is somewhere to break the gunners' line of sight. Arches every 32 m, lamps every 16 m, on the same clock as the path's.
- **The junction** is **the Landing**, 3-6 km into the round: a hall 200 m by 120 m where the path crosses the track on the level. Empty platforms under a steel roof, dead ore wagons on the sidings, and the track running west into a tunnel that is out of sight round a bend. No hoard, no train. East of it the drift bears away from the path until the two are a few kilometres apart, and it ends at `magma_rail`.
- **Two connecting drifts**, at about one third and two thirds of the way from the Landing to the border, join the main drift to the path's workings: straight, unlit, 14 m wide, with pit props. They are the only way to change route after the Landing.
- **Depots** become **loading stations**: the tunnel widened into a steel-arched bay 72 m across (the existing 36 m depot radius). The shed is a crusher house, the hoard is rows of full ore tubs under a loading chute, the repair crate is as before. A station has its own generator, so its floodlamps stay white and steady until 27:00 whatever the mains do: an island of light. It has a steel roof, so **no rock falls inside it**. Spacing and the growing hoards are as on the surface.
- **The War Train** becomes **the Night Shift**: a low, soot-black diesel mine locomotive with yellow chevrons and a single huge headlamp. Changes from the surface train:
  - Its headlamp lights the tunnel 60 m ahead and never fails. In the dark the light is seen before the train is.
  - Its gun fires into the roof. The shell markers and their 1.9 s timing are unchanged, but what lands is a rockfall (14 damage, rubble left), not a shell.
  - The tanker's throwers lob carbide flares: the molotov with the same numbers, burning white-blue and lighting the tunnel. This is the one flame in the biome and it stays on the railway.
  - It crushes rubble and boulders lying on the track without harm.
  - Crew, weak bands, consists and speeds are unchanged. Smoke lasts longer down here, so the crew is easier to choke.

The railway is the safer route for rock (the stations are shelter and light) and the harder one for raiders, since the train is in a tunnel with the player.

## 8. The two outposts into the mine

The Urban round ends on the surface at one of these. The Subterranean round starts at the bottom of its shaft.

The fifteen keepers and garages were edited as one set after the briefs were written; `design/CAST.md` has the whole cast and says how each differs from the ones most like it. Notes below in the form "(Cast: ...)" say what this pair must not share with the others.

### `subterranean_path`: Station Nine, the Deep Survey

A research outpost built into the old winding house at the top of Pit Nine's main shaft, at the eastern edge of the dead city. It is the field station of the Institute whose quarter the path has just come through, and it is the one place in the city with the lights still on.

**How the descent is shown.** The car parks on the surface. The garage is at the **top** of the shaft. On Drive On the cage drops: three seconds of shaft wall and lamps strobing upward past the car, then the gate at the bottom rattles open onto the lit shaft-bottom station and the round begins.

**Garage.** A tall brick hall, whitewashed to head height and bare red brick above, with steel-framed windows patched in clouded plastic. The legs of the headframe come down through the roof and into the floor, oxide red, and the winding drum, taller than the car, sits behind it with greased cable running up into the dark. The car stands on the **cage deck** in the middle of the room: chequer plate, yellow rails, and a mesh floor panel at each end through which the shaft drops away, a string of lamps shrinking to a point. The orbiting camera can look straight down it.

It is a laboratory, and a tidy one. A wall of drum seismographs, their needles twitching on paper rolls. Racks of rock cores in labelled trays. A cross-section of the mine three metres tall, inked on seismograph paper taped sheet to sheet, with depth marks down the side and a ring drawn round a question mark at the bottom. Bundled geophone cables going over the lip of the shaft. On a trolley beside the car, a geophone the size of a fist in a padded case, with a spanner: the one that goes under the car. Jars of ore glowing teal on a shelf. A tea urn. A shaft telephone on the wall. Green-shaded desk lamps.

Light: cool morning daylight from the door, green-white from the desk lamps, a little teal from the jars, and one red lamp over the cage marked CAGE UP.

Through the door (a roller shutter, open, facing west): the street the player drove in on, the broken skyline of the city behind it, and the outpost's gate guns on their posts.

**Keeper: Dr. Odile Quist.** Surveyor and seismologist, 47, the head of the Deep Survey and the last of its staff. She came to Station Nine as a student the year the city emptied and has listened to the mine ever since.

- **Look**: short, round and quick, pale from years indoors, with pink in her cheeks. A great deal of frizzy dark hair going grey, held down by a big pair of headphones worn with one ear uncovered. A quilted lab coat over a boiler suit, chalk on both sleeves, the pockets stuffed with torn-off paper trace. A hearing aid she built from a geophone, its wire running into her collar.
- **Temperament**: cheerful, exact, and hard to frighten. She is delighted by a good reading, and the delight is real, which is what makes it alarming. She is fond of drivers in the way she is fond of instruments.
- **How she stands to the drivers**: research. A driver is the best instrument she has ever been able to lower into the mine. She bolts a geophone under every car before the cage drops and listens to it for as long as it goes on sending. She does not count drivers or ask for them back; she files each trace by the depth it reached.
- **How she talks**: brightly, in measurements and full sentences. She calls the driver "the volunteer". She calls the mine "the patient". She calls the tremors "the signal" and will not say "Knocker", which she considers Mr. Marsh's word. Her word of praise is "Lovely."
- **What she wants**: the dimensions of whatever is making the signal. She has heard it for twenty-five years and never seen its source. She does not need the driver to come back. She needs them to get close to it with the geophone still on.
- **Portrait**: head and shoulders, nearly front on, her head cocked toward the covered ear with one hand pressing the headphone to it and the other raised, a finger up for quiet, a stick of chalk between two fingers. Her eyes are wide and turned down and aside toward a paper roll, and she is smiling at what she hears. Lit from the left by a green desk lamp, with the red cage lamp as a rim on her right cheek. A round pale face in cool greens with the pink of the cheeks kept, the hair a loose dark mass, the lab coat in broad off-white strokes. Behind her, out of focus, paper rolls and a needle mid-twitch. She is the only keeper who is not looking at the driver, and the only one enjoying herself this much.

Sample lines:

- (first visit by a new driver) "Ah, the volunteer! Hold still, this goes under the car. It weighs nothing and it hears everything. Do try to take it somewhere interesting."
- "Four hundred and ten metres to the bottom. The cage takes fifty seconds. The last volunteer said it felt longer; I timed it and it did not."
- "The signal comes every seventy-five seconds this morning. By tonight it will be every twenty. I would not be down there by tonight. I say this to everyone, and then I listen to them being down there tonight."
- "Mr. Marsh at the freight shaft says something is knocking. Mr. Marsh also feeds a canary at the table. If you do see what is making it, look carefully. I shall want the dimensions."

Her twelve conversations, by subject: the geophone under the car; the cage and the depth; the signal and its interval; the lamps, and what the mains will do; the roof, and what a warning looks like on the floor; pit props; the Pit Clans; the grubs; Mr. Marsh and the canary; the night the Institute rang its alarm, and the fire crew who answered it; what she thinks the patient has; the question mark.

(Cast: she was Mina Quist, 58, tall, thin, cropped grey hair, dry. Mina was also the Plains rancher's first name, and three path keepers in a row were dry, exact, grey-cropped women of 58. Brandt at `urban_path` keeps the age, Kessel at `magma_path` keeps the height, the pallor and the dryness, and Quist is now short, round, younger and cheerful. Kessel also called her lava "she", so the mine is "the patient".)

### `subterranean_rail`: the Sump Yard

The railway's counterpart: the foot of the freight shaft where wagons were once lowered into the mine, a few kilometres from Station Nine.

**How the descent is shown.** The car is lowered on the wagon hoist as it arrives: three seconds of shaft wall rising past it. The garage is at the **bottom**. On Drive On the blast door lifts and the car drives straight out into the main drift.

**Garage.** A chamber cut from slate at the foot of the shaft, low and wide, whitewashed to shoulder height and black above, held up by timber cribbing and three steel arches. The car stands on the lower deck of the **wagon hoist**, with rail stubs set in the deck under its wheels. Behind it the shaft goes up: a single column of grey daylight comes down it, full of dust and falling drips, and lands on the car's roof. The floor is wet and holds the reflections of the lamps.

It is a place people have lived in for a long time. A lamp room along one wall: racks of hundreds of cap lamps on charge, most of them dark, the pit's own from when there were shifts. A pot-bellied stove with a kettle, and two tin mugs set out. Ore tubs turned over for seats. Against the slate, **the dresser**: a kitchen dresser with its plates gone and its shelves full of what has come down the hoist from up the line. A jar of clear spirit stoppered with a scrap of signal flag. A thermos and a child's tin bucket, each with a luggage label in a careful hand. An ingot with a foundry mark. A loaf wrapped in a cloth. Beside the dresser, a candlestick telephone on a bracket, the shaft telephone to Station Nine, and a telegraph sounder he cannot read. A brass cage on a hook with a live yellow canary in it, the one bright colour in the room.

Light: warm, low and yellow from carbide lamps and the stove, with the cold grey shaft of daylight cutting through the middle of it.

Through the door (a steel blast door, half raised, facing east): the main drift running away under its arches, the track shining, the string of lamps drawing to a point, and a few teal glints in the walls.

**Keeper: Davy Marsh.** Onsetter and lampman, 70. He works the hoist, keeps the lamps, and knows everybody's business from here to the sand. Nobody remembers whether Davy is his name or the lamp's.

- **Look**: short, broad and stooped, with forearms like a younger man's. Old cuts in his face and hands have healed blue with rock dust. Small bright eyes, both good. A flat cap with a brass cap lamp, a leather waistcoat with its pockets full of other people's letters and a ring of lamp-room keys that clinks when he moves, and the canary, Deputy, usually on his shoulder.
- **Temperament**: warm, nosy, superstitious, and cheerful about death in the way of someone who has outlived a lot of people.
- **How he stands to the drivers**: gossip. A driver is news. The driver says nothing, so he reads the car instead (whose dust, whose grease, whose bread on the seat), works out where they have been and who they saw, and then tells them everything he knows about those people. He is the hub of the railway keepers: what is sent down the line ends up on his dresser. He does not count drivers and gives them nothing to carry.
- **How he talks**: short sentences, pit words, sayings, and "they say". He calls the driver "butty". He calls the tremors the Knocker and leaves it a crust by the wall each night. He calls Dr. Quist "the Doctor" and thinks she is clever and wrong.
- **What he wants**: news from up top, where he has not been in forty years. And to be proved right about the Knocker while the Doctor is still on the other end of the telephone to hear it.
- **Portrait**: close and front-on, leaning in, half smiling, holding a steaming tin mug out toward the viewer. Lit warm from the right by the stove, the rest falling into brown-black, with the cold grey daylight from the shaft on the top of his cap and one shoulder. The blue scars are single strokes of cold colour in a warm face. The canary on his shoulder is a few dabs of pure yellow. Both eyes are bright and looking straight out, and he is plainly about to ask something.

Sample lines:

- "Kettle's on, butty. That's tram grease on your sills, so you came by the rails, so you've seen the lad at the Carbarn. Still polishing that tram? Course he is."
- "Hear that? Three knocks. He does it before a fall, always has. The Doctor calls it a signal. He's not signalling her."
- "Lamps on the road east are good till the fans stop. After that, go by the green arrows and keep off the rails when they sing."
- "The lass at the Tapping Floor's got money on you making the Landing. They say. I've a bit on it myself. Don't tell the Doctor, she thinks I only bet on the bird."

His eight conversations, by subject: reading where a car has been; the hoist and the main drift; the Knocker and the crust; the Night Shift, and the rails that sing; the lamp room and whose lamps they were; the dresser and who sent what; the Doctor; Deputy.

(Cast: he was Tobiah "Tally" Marsh, with a tally board of numbered brass tokens, a token for every driver and a milky left eye. Tally is the Desert's keeper, the count and the blind eye are hers, and Tobias was the Plains rail keeper's name. What was his alone is kept: the canary, the blue scars, the crust for the Knocker, the quarrel with the Doctor.)

The two are meant to be heard against each other: top of the shaft and bottom, daylight and lamplight, readings and sayings, a woman who listens to rock and a man who listens to people. They talk on the shaft telephone and each has an opinion of the other, which gives twenty conversations something to be about.

### The shaft-bottom station

Where the Subterranean round begins on the path: a concrete-lined chamber 60 m long around the cage, floodlit, with the path leaving east under its first arch and a painted board reading PIT NINE, LEVEL 4. No rock falls within 150 m of it. The Sump Yard's blast door opens straight onto the main drift in the same way.

## 9. Build notes

### Reuse and new, cheapest first

1. **The look** (done): the `subterranean` ground, cave light and scenery meshes in `WorldLook.BIOMES` and `BiomeProps._subterranean`. Add black rock tops, the ore seam and the escape arrows.
2. **Variants that are only numbers and paint**: `pitbike`, `tubbuggy`, `oretruck`, `powdercart`, `crusher`, `lamprig`, `orerunner`. New specs with an existing `kind`, as `firebike` is done, plus a model each.
3. **The wave sheet, quotas and events**: data in the form `Spawner` already uses.
4. **Shotfirer**: the dromedary with a recoloured model, and its spit landing handed to the rock system.
5. **Runaway carts**: the scarab swarm, with the column steered along a polyline.
6. **Skip Drops**: Drop Pods with a falling entrance and no carrier.
7. **Shaft Runner**: the interceptor with lamps suppressed and a roof stripe. `VehicleLights.KINDS_WITHOUT_LAMPS` works by kind and needs to work by id.
8. **The Night Shift**: the War Train with a headlamp, a recolour, and its shell landing handed to the rock system.
9. **Pit props and ore crystals**: the rooted-plant system, with a callback when one is torn out.
10. **The rock system** (new): tremor schedule, patterns, warnings, impacts, rubble, boulders. The warnings are the sandworm's and the train's ground rings made shared.
11. **The lamp string** (new): instanced lamps with states and sway, lit by a downward cone from the existing `lamp_beam.gdshader`, not by real lights.
12. **Ore Grubs, Hatches and the Seam Eater** (new model; new spawn from a wall).
13. **The gallery generator** (new, the largest piece of world work): districts, rock masses, wall colliders, the floor mask, wall meshes with the bevel rule.
14. **The Knocker** (new, the largest piece of enemy work): the sandworm's state machine for the rise, the train's chained cars and weak bands for the body, the rock system for the rest.
15. **Two garages and two keepers**.

### Needed from shared systems

**World layout (`Route` and `World`)**

- A layout that is not open ground: districts along the path, rock masses with wall colliders as in section 3, and nothing spawned or scattered inside rock.
- A floor mask over the streamed area: `is_floor(x, z)`, the distance to the nearest wall, and a way to ask for an open point at a given distance ahead of or behind a position along the galleries.
- The centrelines of the path, the cart track and the galleries as polylines, for carts, the Ore Runner, the lamp string and the rock patterns.
- Hard colliders that can be added and removed while playing (boulders), with the collider grid rebuilt at most every 0.25 s. At most 40 boulders are kept in the streamed area; the oldest beyond 200 m go first.
- A callback from the rooted-plant system when a prop is torn out or broken, with which prop and where, and per-prop root strength.
- The railway laid inside its own tunnel, with depot bays, the Landing and the two connecting drifts.
- A round that starts against a wall, with nothing to the west.

**Spawner (biome framework)**

- Per-biome `WAVES`, `QUOTAS`, threats, events and debuts.
- Spawn points taken from the floor mask, out of view along a gallery, in place of a ring around the car. Alongside is not possible here: a side gallery is on screen.
- Spawning in files, and spawning from a wall face with a warning.
- Raiders need no path-finding if the layout keeps to section 3: every rock mass is convex, no face a raider meets is wider than about 28 m across its line of travel, and there are no dead ends, so the existing ray steering treats pillars as very large rocks. Two additions cover what is left: a raider that has moved less than 3 m/s for 2 s while more than 40 m from the car, or that ends up inside rock, is recycled to a spawn point as one that falls 215 m behind is today; and keep the colliders within 35 m of any point under `World.AVOID_MAX_OBS` (48), which the 6 m wall spacing does.
- Variant specs by id with an existing kind, and three flags the hazard reads: rock immune, rock at half, rock at a quarter.
- A hard cap of 100 alive that events respect.
- Events that a hazard can trigger (carts on a tremor), and the one-end-only rule in single roads.
- The nemesis schedule calling a per-biome nemesis, with copies numbered.

**Hazards**

- A per-biome hazard hook called each frame with the clock, the car, the enemies, the world and the smoke, able to hurt and shove the car, hurt raiders, the train and the nemesis, and credit kills to the player.
- Shared ground warnings: a pool of rings and discs any system can draw, in place of the private ones in `monsters.gd`, `train.gd` and `special_raiders.gd`.
- One hook where every blast is resolved, so the rock system hears of it (`shake_roof(x, z, radius)`).
- A flat multiplier on smoke lifetime per biome (1.45 here), and a way to stop the car's tyres smoking while in sump water.
- Camera shake and haptics driven by the hazard.

**HUD warnings**

- Nothing new on the HUD for rock or tremors: they are told in the world.
- The existing off-screen threat markers for Shotfirers (as the herd), carts (as the swarm), Skip Drops, Hatches and the Knocker inside the rock (as the worm).
- A health bar for the nemesis, if the framework gives every biome one.

**Lighting (`WorldLook` and `VehicleLights`)**

- The cave light dimmed along a per-biome curve of run seconds, not one straight line to `midnight_dim`: 100% to 9:00, 70% at 14:00, 50% just after, 45% from 17:00 to 27:00, 25% at 30:00. And a short-lived multiplier the hazard can set, for the 3 s blackout at 14:00 and for flicker during tremors.
- Unshaded, self-lit drawing for the ore seam, escape arrows and warnings that the cave dimming does not touch.
- Lamps suppressed by spec id, and self-lit marks for creatures without lamps.
- Rock tops drawn flat in the haze colour.

**Audio**

- Tremor rumble in four sizes, the overhead crack, rock impact, lamp pop, the fans stopping, the mains failing, rails ringing, grubs in the wall, the three knocks, and a reverb for galleries and a longer one for caverns.

**Not needed**: any change to the C++ in `native/`. Walls are circles in the grid it already reads, and everything else above is GDScript.

### Budget

Against the 100-enemy benchmark the biome adds: up to 16 rock warnings (24 with a Knocker), up to 24 lamps on screen, up to 40 boulders and 24 rubble patches, and several hundred wall colliders in the grid. Bench a twin district at 19:00 and a cavern at 31:00 with one Knocker before calling it done.
