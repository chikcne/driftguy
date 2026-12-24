# Hell: design brief

Biome 8 of 8 (`hell`), the last underground and the end of a run. Read `design/PLAN.md` first; this brief fills in what it leaves to the biome. Numbers are starting points to be tuned with `tools/census.gd` and `tools/bench.gd`.

Words used here and nowhere else:

| Word | Meaning |
| --- | --- |
| The Beat | The stroke of the Prime Mover, felt through the floor. It is Hell's clock. |
| Flue | A vent in the floor that fires a column of flame on the Beat. |
| Pall | Black smoke laid by enemies. It does to the car what tyre smoke does to raiders. |
| Stoker | The raider that lays Pall. |
| Clinker | Any raider made down here: burnt black, with glowing seams. |
| Slag Road | The path. |
| The Terminus | The arena at the end of the path and of the railway. |
| The Prime Mover | The final boss. |
| Forerunner | The nemesis. |

## 1. Feel

Everything that dies on the surface sinks. Wrecks, spilled fuel and bones end up here, under the magma, in a red basin of burnt-oil rock lit from below by a fuel seam that has been burning since before the wasteland. Something at the east end of the basin draws on that seam: the Prime Mover, the first engine. It casts raiders out of the wrecks and sends them up the mine track by train. The raiders the driver met in the Desert were its exhaust.

So Hell is a foundry floor and a boneyard, not a pit of demons. What is strange about it is that the enemy has the player's tools. Clinkers drift. They burn nitro. They lay smoke, and theirs is black.

The mood across the round:

| Clock | Mood |
| --- | --- |
| 0:00 - 9:00 | Vast, red and quiet. Few enemies, a slow thud through the floor, the first black smoke. Unease more than danger. |
| 9:00 - 14:00 | Heat and pace. The floor runs orange, the Beat quickens, the full roster arrives. |
| 14:00 | The First Misfire: the floor blacks out for a second and comes back dimmer. Ash starts to fall. Dread. |
| 17:00 - 27:00 | Ash. Pale ground, dull cracks, muffled sound. Funereal, and the hardest fighting of the round. |
| 27:00 - 30:00 | Seizing. The Beat stumbles, the light flickers, the field thins out. Everyone is leaving. |
| 30:00 on | Cold. The floor goes black. Headlamps appear behind the car that look like its own. |

What the place asks of the driving, which no other biome does: time a crossing to a rhythm (Flues), treat smoke as contested ground (Pall), hold a slide on loose ash late in the round, and at the end hold a tight drifting orbit and then a long straight slide for minutes at a time (the Prime Mover).

## 2. The clock: the Beat

Hell's light comes up through the cracks from the fuel seam. The Prime Mover pulls on the seam once per stroke, and every stroke is a **Beat**: the cracks swell brighter in a wave that crosses the screen, the camera takes a small thump, and a sub-bass thud plays with a short chuff after it. The Beat tells the time three ways at once: how often it comes, what colour the cracks are, and how much ash is on the ground. A player who has stopped looking at the HUD clock can still say which stage they are in.

The wave always travels **from east to west** at 300 m/s (it crosses the screen in about a third of a second). It comes from the Prime Mover, so it also shows which way the goal is.

All values below are functions of the round clock, blended linearly between the times given, so a car that enters Hell mid-clock (driving past the border outposts) sees the right stage at once. The two one-off moments (14:00 and 30:00) only play if the clock crosses them while the car is in Hell.

| Clock | Stage | Surface equivalent | Beat | Crack glow (× painted) and colour | Overhead light (× painted `sun_energy`) | Ash (`grass_cover`) |
| --- | --- | --- | --- | --- | --- | --- |
| 0:00 - 9:00 | Banked | Day | every 6.0 s | 1.0, crimson as painted | 1.0 | 0.25 |
| 12:00 | Drawing | Golden hour | every 4.5 s | 1.6, orange-gold: `crack_color` (0.95, 0.45, 0.08), `crack_glow` (1.9, 0.6, 0.08) | 0.85, ambient warmed to (1.0, 0.5, 0.3) | 0.25 |
| 14:00 | First Misfire | Twilight | every 3.5 s | 0.6, back to crimson | 0.55 | 0.25, starts rising |
| 17:00 - 27:00 | Ash | Dusk | every 2.5 s | 0.35, dull cherry | 0.42, ambient cooled to violet (0.55, 0.42, 0.7) | 0.7 at 17:00, 0.85 at 27:00 |
| 27:00 - 30:00 | Seizing | Late dusk | a double beat (two thuds 0.4 s apart) every 2.0 s | flickers between 0.2 and 0.5, noise at 6 Hz | 0.42 falling to 0.3 | 0.9 |
| 30:00 on | Cold | Midnight | every 2.0 s, heard but no longer seen | 0.03 | 0.3 (the existing `midnight_dim`) | 0.9 |

Stage by stage, what the player sees and hears:

- **0:00, Banked.** The look as painted today. A slow thud every 6 s; the crack web flashes ×1.6 for 0.35 s as the wave passes. Embers drift up (`fleck_density` 0.03).
- **9:00 to 12:00, Drawing.** The cracks heat from crimson through orange to gold and the Beat closes up to 4.5 s. `fleck_density` doubles to 0.06. The thud gains a metallic ring. This is the brightest Hell gets.
- **14:00, the First Misfire.** One Beat is skipped. On the next, a backfire: a loud crack, 0.5 s of camera shake, every crack on screen goes black for 1.2 s, and they come back at 0.6. The overhead light drops with it. Ash flakes start to fall (a light particle layer in front of the camera, 20 flakes on screen rising to 80 by 17:00). From here every 8th Beat misfires: no flash, a dry cough instead of the thud.
- **17:00 to 27:00, Ash.** The ground is mostly pale ash (`grass_light` (0.62, 0.56, 0.58), `grass_dark` (0.36, 0.3, 0.34)) with the cracks reduced to thin dull lines. The light is cool violet. This stage must stay readable, and it does for the same reason blue dusk does: the ground is now the lightest thing on screen, clinkers are black with lit seams, and every hazard marker is self-lit. Every 4th Beat misfires, and each misfire shakes loose a roof-fall (section 4, echoes).
- **27:00, Seizing.** A HUD warning, "SEIZING", once. The Beat becomes a stumbling pair. The crack light flickers. A grinding drone fades in and rises in pitch over the three minutes. Path lanterns gutter (their glow flickers). The field thins in the last minute (wave sheet row 29).
- **30:00, Cold.** One last backfire. Then the dark arrives **from the west**: a hard edge of unlit ground overtakes the car from behind at 60 m/s, leaving the cracks black. Four seconds with no Beat and no music bed, only wind and the car. Then the Beat returns as a dull, unlit thud, and the first Forerunner's headlamps show in the west (section 6). From here the light is lanterns, lamps, fire, Flues and smoke, as on the surface at midnight.

Flues fire on the Beat (section 5), so the clock is also the tempo of the biome's hazard. Inside the Terminus the Beat follows the fight instead (section 7), but colour, light and ash keep following the clock.

## 3. Ground and obstacles

### Shape

A broad basin: long shallow swells, about 60% of the Desert's dune height at twice the wavelength. The lowest 4% of the ground is sump pools (the molten layer the shader already paints at `molten_level` 0.04). There is no ceiling and no walls except in the Throat and the Terminus.

### The path: the Slag Road

A ribbon of poured slag 12 m wide: near-black, slightly glassy, and **without cracks**. In a floor webbed with glowing veins it reads as a dark road. From 17:00 the ash does not settle on it, so it reads as a dark road through pale ground. After 30:00 it is found by its **lanterns**: a hurricane lamp on a bone pole every 90 m, alternating sides, 8 m off the centreline, self-lit warm gold, lit for the whole round. Lanterns are breakable (they fall like a pylon and go out) and drop nothing.

Rules:

- Nothing solid within 9 m of the centreline, except Flue rows and the set pieces below.
- Sump pools stay at least 14 m from the centreline.
- The path wanders as in other biomes (22 km of X, about 26 km driven) and bends around set pieces, not through them, unless stated.

### What blocks

Existing scenery, with the Hell meshes already built in `BiomeProps._hell`:

| Prop | What it is here | Collides |
| --- | --- | --- |
| `rockA`, `rockB` | Crimson boulders, bone-capped or veined with hellfire | Solid |
| `spire` | Horned rock stack, 14 m tall | Solid, the largest single obstacle |
| `cactus` | A small ribcage | Rooted: bends, then snaps (as a cactus uproots) |
| `deadTree` | Thorn tree | Rooted |
| `wreck`, `wall`, `tireStack`, `pylon`, `shack`, `tower` | Surface wreckage that sank here | As today |

Off-path scatter is denser than the Desert's: 1 to 3 props per chunk (Desert: 0 to 2), from this table:

| Prop | Weight |
| --- | --- |
| `rockA` | 4.0 |
| `rockB` | 3.0 |
| `cactus` (ribs) | 3.5 |
| `wreck` | 2.5 |
| bone pile (new, below) | 2.0 |
| `deadTree` (thorn) | 1.5 |
| `spire` | 1.2 |
| `tireStack` | 0.6 |
| `wall` | 0.5 |
| `pylon` | 0.3 |

Drift gates use the existing rule (two obstacles 4.2 to 16 m apart). Gate layouts for Hell: rib pair 4.0, rocks 3.0, wreck-wall ends 2.0, spire and rock 1.5, lantern pair 1.0.

Three set pieces, one per zone (zones below):

- **Rib rows** (Boneyard). The flanks of something enormous: two parallel lines of rib stumps, 24 m apart, 60 to 200 m long, each stump a solid pillar of radius 1.1 m and 6 m tall, leaning inward, spaced 14 m along the row. They do not meet overhead (the camera is above). The gaps between stumps are drift gates. One rib row per 500 m of path on average; the path runs down the middle of one in three and passes the rest within 40 m.
- **Wreck walls** (Wrecking Floor). Crushed cars stacked three high: a wall collider 3 m thick, 30 to 80 m long, with 12 to 16 m gaps between walls. They stand on a loose grid of 70 × 50 m cells turned up to 15° off the path's heading, so they make lanes and crossings: the Urban streets again, built from every car that ever died up there. The path takes one lane; walls leave it clear.
- **Slag banks** (the Throat). Two continuous impassable ridges that funnel the corridor from 240 m wide down to 70 m over 6 km. No way round: everything in the Throat is met head on.

### What slows

- **Ash banks.** Smooth pale mounds 6 to 10 m across at the foot of spires and wreck walls, one per four chunks. Driving through one caps speed at 70% while inside and throws a grey plume. Raiders are slowed the same.
- **Loose ash.** Off the Slag Road, tyre grip (front and rear) is multiplied by `1 - 0.15 × a`, where `a` runs from 0 at 14:00 to 1 at 27:00 with the ash cover. At full ash the car is 15% looser everywhere but the road and the Terminus plate. The road is grip; the ash is slide. This is deliberate: late in the round the car makes smoke more easily and is harder to place, right when Pall and Flues ask for precision.

### What hurts

- **Sump pools.** Burning oil in the lowest ground. Use whatever Magma builds for lava contact (damage per second, burn, raiders avoiding it), unchanged, but the level never rises here. If Magma's hook is not built yet: 10 HP/s base to the car, scaled like raider damage.
- **Flues** (section 5).
- **Pall** (section 5).
- Fire left by clinkers, torches and slag (section 4).

### What breaks

- **Bone piles.** A heap of ribs and skulls, 1.4 m radius. Breaks like a scrap barrel when hit above 5 m/s, scatters bone gibs, and drops 1 scrap three times in ten.
- **Lanterns**, rooted ribs and thorn trees, tyre stacks and scrap barrels, as described or as today.

### Zones, by distance east of the round's origin

| X | Zone | Layout |
| --- | --- | --- |
| 0 - 3 km | Cooling Shelf | The Magma blend: black basalt giving way to crimson. Scatter at Desert density. Single Flues only, none in rows, so the first ones are met alone. |
| 3 - 9 km | Boneyard | Rib rows, bone piles at double weight, the railway junction (section 8). First Flue rows. |
| 9 - 15 km | Wrecking Floor | Wreck walls and lanes, wrecks at triple weight, tyre stacks. |
| 15 - 21 km | The Throat | Slag banks closing in. Flue rows twice as often, some doubled. No ash banks. |
| 21 - 22 km | The Terminus | The arena (section 7). |

Ruins (the small rings the old code calls outposts) appear as today at half the Desert's rate, dressed as driver's cairns: a ring of walls around a tower hung with dead headlamps.

## 4. Raiders

### Baseline

Hell is the hardest baseline: at clock 0 every raider has **×1.6 health and ×1.5 damage** against today's Desert numbers, and in-round growth is unchanged (health +100% per 190 s, damage +100% per 540 s). Speeds are per variant below.

**No more than 100 enemies alive.** The wave sheet's field peaks at 70 to leave room. The spawner must treat 100 as a ceiling for everything together: when quota units, event packs, rekindled raiders and echoes would pass it, the field target yields first. After midnight the field target also drops by 6 for each living Forerunner.

### Variants

Every clinker shares a look: bodywork matte charred black (`#1a1214`), seams, wheel rims and exhausts self-lit ember orange, riders in featureless welding masks. Each is the base kind's model with that paint and the one or two changes listed. "Numbers" are base values before the baseline and clock scaling.

| Id | Base | Look | Numbers changed | Habit changed |
| --- | --- | --- | --- | --- |
| `cinder_bike` | `bike` | Charred bike, rider fused to the saddle | hp 8 → 10, speed 24 → 25 | Its wreck burns: where the wreck stops it leaves a fire patch of radius 2.2 m for 2.5 s (4 HP/s base). The patch lights Pall and oil. |
| `slag_buggy` | `buggy` | Cast in one piece, crusted with slag, a plough of fused bone | hp 26 → 34, front armour 18 → 26, mass 0.6 → 0.8 | None. It is the wall of the pack. |
| `furnace_truck` | `truck` | An open furnace on the bed, glowing | hp 110 → 150, speed 13.3 → 14, damage 18 → 20 | None. |
| `backfire` | `interceptor` | Low black coupe with a white-hot tailpipe | hp 60 → 70 | It burns nitro. Every 7 s, if it is 20 to 70 m from the car and facing within 30° of it: a 0.5 s tell (the tailpipe pops blue twice, with a bark), then 1.8 s at 38 m/s with its turn rate ×0.4, leaving a line of fire that lasts 1.5 s. It cannot follow a sidestep, and if it hits anything solid during the burst it is wrecked. |
| `slag_bomber` | `bomber` | Fuel drums replaced by a glowing crucible | hp 22 → 26, blast radius ×1.2 | Its blast leaves burning slag over the blast area for 3 s (4 HP/s base). |
| `torch_bike` | `firebike` | The torch is a length of burning rib | hp 14 → 18 | Its molotov fire lasts 6 s instead of 3.6 s. |
| `piston_drummer` | `drummer` | One huge piston hammering an anvil where the speakers were | hp 130 → 170 | Its rally pulse is locked to the Beat instead of its own 1.2 s timer: slow and weak early, relentless by the Ash stage. Smoke, nets and frost jam it as today. |
| `mould_carrier`, `mould` | `carrier`, `pod` | The cage hauls casting moulds with a glowing seam | carrier hp 160 → 200; hatch time 3.5 → 2.6 s | Moulds hatch `cinder_bike`s; from 15:00 one mould in three hatches a `slag_buggy`. |
| `bone_camel` | `camel` | A camel skeleton hung with burning rags | hp 190 → 240 | It spits burning pitch: the pool lasts 5 s instead of 2.2 s and counts as fire (it lights Pall). |
| `slag_worm`, `elder_slag_worm` | `worm`, `elderworm` | Plated in cooled slag; the crust around its ring flares before it breaches | hp 300 → 380 and 950 → 1,200; stays up 4.5 → 4.0 s | The hole it leaves is a burning sump pool of radius 3.5 m (elder: 5 m) for 8 s. |
| `ash_beetle` | `scarab` | Grey, trailing ash | speed 29 → 31, shove ×1.3 | None. Still harmless to touch; the danger is being shoved into Pall or over a Flue. |
| `hearth_rig` | `rig` (boss) | Hauls a furnace trailer with two stacks | hp 900 → 1,150 | It lays a Pall curtain behind it for as long as it lives (one segment every 4 m, section 5). Every 10 s both flanks vent flame 8 m sideways for 1.5 s (0.8 s tell: the side vents glow white), which punishes a badly timed side ram. Drops 60 scrap and a repair crate. |
| `hoarder` | unchanged | The Scrap Hauler stays gold. It should look like it does not belong here. | | |

### Wave sheet

`[field, roster]` per minute, in the existing `WAVES` shape. Kinds: cb `cinder_bike`, sb `slag_buggy`, ft `furnace_truck`, bf `backfire`, bm `slag_bomber`.

| Min | Field | Roster (weights) | Note |
| --- | --- | --- | --- |
| 0 | 4 | cb 1 | |
| 1 | 10 | cb 4, sb 1 | Slag buggies debut; first Stoker at 1:30 |
| 2 | 18 | cb 3, sb 2, bm 0.6 | Slag bombers debut |
| 3 | 26 | cb 2, sb 3, bm 0.8 | First Hearth Rig |
| 4 | 24 | sb 3, ft 1.5, bm 0.5 | Furnace trucks debut; the field dips |
| 5 | 34 | cb 5, sb 1, bm 0.9 | |
| 6 | 30 | cb 2, bf 2, bm 0.6 | Backfires debut; dip |
| 7 | 40 | cb 3, sb 2, bf 1, bm 0.7 | |
| 8 | 36 | sb 2, ft 2, bf 2 | |
| 9 | 48 | cb 5.5, sb 2, bm 1.1 | Drawing: a fodder surge |
| 10 | 54 | cb 3, sb 2, ft 1, bf 1 | First Stoker Ring |
| 11 | 46 | sb 3, ft 2, bm 0.7 | |
| 12 | 50 | cb 3, bf 2, bm 0.7 | Monsters join; field held down |
| 13 | 56 | cb 4, sb 2, ft 1, bm 0.8 | |
| 14 | 40 | sb 2, ft 2, bf 2 | First Misfire: a dip, heavies only |
| 15 | 58 | cb 5.5, sb 2, bm 1.1 | |
| 16 | 64 | cb 3, sb 2, bf 2, bm 0.8 | |
| 17 | 54 | sb 3, ft 2, bf 1, bm 0.7 | Ash begins |
| 18 | 66 | cb 4, sb 2, ft 1, bf 1 | |
| 19 | 60 | cb 3, bf 3 | |
| 20 | 70 | cb 5, sb 2, bm 1.2 | |
| 21 | 62 | sb 2, ft 2, bf 2 | |
| 22 | 70 | cb 3, sb 2, ft 1, bf 2 | |
| 23 | 64 | cb 4, bf 2, bm 1.0 | |
| 24 | 70 | cb 5.5, sb 2, ft 1 | |
| 25 | 62 | sb 3, ft 2, bf 2, bm 0.7 | |
| 26 | 70 | cb 3, sb 2, bf 2, bm 0.8 | |
| 27 | 56 | ft 2, bf 3 | Seizing: only the heavy and the fast |
| 28 | 64 | cb 4, sb 2, ft 1, bf 2 | |
| 29 | 36 | cb 1 | The lull before midnight |
| 30 | 60 | cb 3, sb 2, bf 2, bm 0.8 | Loop row 1 |
| 31 | 70 | cb 5, sb 2, ft 1, bf 1 | Loop row 2 |
| 32 | 60 | sb 3, ft 2, bf 2 | Loop row 3 |
| 33 | 70 | cb 4, bf 3, bm 1.0 | Loop row 4 |

Rows 30 to 33 repeat for as long as the round lasts. The field is lower than the Desert's late rows on purpose: fewer and harder suits the place and the phone.

### Quotas

In the existing `QUOTAS` shape: kind, from (s), head-count at first, head-count when full, full at (s), respawn (s), warning, warn every time.

| Kind | From | First | Full | Full at | Respawn | Warning | Every time |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `stoker` | 90 | 1 | 4 | 900 | 14 | `stoker` | no |
| `torch_bike` | 150 | 2 | 6 | 720 | 5 | none | no |
| `piston_drummer` | 240 | 1 | 2 | 720 | 20 | `drummer` | no |
| `mould_carrier` | 330 | 1 | 2 | 660 | 24 | `carrier` | no |
| `bone_camel` | 720 | 1 | 3 | 1080 | 16 | `herd` | no |
| `slag_worm` | 740 | 1 | 2 | 1200 | 22 | `worm` | yes |

### Events

- **Scrap Hauler**: every 105 s from 1:45, as today.
- **War party**: every 65 s, cycling through four kinds. A slot that has not opened yet is a bike party.
  1. Bike party: `cinder_bike`, `min(14, 4 + minutes)`.
  2. Torch party, from 2:30: `torch_bike`, `3 + minutes / 4`, at most 6.
  3. Pursuit pack, from 6:00: `backfire`, `2 + minutes / 4`, at most 6.
  4. **Stoker Ring**, from 10:00: 3 Stokers (4 from 18:00). Section 5.
- **Boss**: every 165 s from 3:00, a `hearth_rig`. From 12:00 it alternates with an `elder_slag_worm`, worm first. From 20:00 a Hearth Rig arrives with one `piston_drummer` as escort.
- **Ash beetle swarm**: every 70 s from 12:45, 12 beetles growing by one per 30 s to 22.

### Echoes

From 10:00 Hell replays the signature threat of earlier biomes, one at a time, every 150 s in the order below, then round again. Each echo is the other biome's creature or hazard **as that biome built it**, with the re-dress and number changes given; read that biome's brief for its behaviour. If it is not built yet, skip the slot: the round is complete without echoes. Echoes share a pool of 16 heads and never overlap each other.

| Order | From | Echo | Re-dress | Changes |
| --- | --- | --- | --- | --- |
| 1 | Plains | Bone Herd | The herd as skeletons trailing ash | One crossing herd; speed ×1.25; its bogging effect unchanged |
| 2 | Rainforest | Thorns | Its tree creature as a thorn tree with hellfire in the trunk | Only from 17:00 (Hell's dusk): 2 alive, 4 from 22:00 |
| 3 | Subterranean | Roof-fall | Its falling rock as slag stalactites | Not on the 150 s cycle: 3 to 5 falls land around the car on every misfire of the Beat (every 8th Beat from 14:00, every 4th from 17:00), with that biome's ground markers |

The Desert's echoes (worm, camel, beetles) are in the quotas above and need nothing from another agent. Suburban and Urban echo in the layout (wreck walls and lanes), and Magma in the sump pools.

## 5. The unique enemy and hazard

### Pall, and the Stoker that lays it

For seven biomes smoke has belonged to the player. Here the enemy has its own.

**Pall** is black smoke that hugs the ground. It is laid in a trail of segments. A segment is a circle of radius 3.4 m, and a trail drops one every 3.5 m travelled, so a trail is an unbroken wall about 7 m thick.

A segment's life:

```
SETTLING (0.6 s, grey, harmless) --> BLACK (6 s, harmful) --> FADING (1.4 s, thinning, harmless) --> gone
BLACK or SETTLING --white smoke on it--> gone
BLACK or SETTLING --fire touches it--> BURNING (0.25 s) --> gone, and lights its neighbours
```

Pall has four rules. They are the whole mechanic.

1. **It burns the car.** A car inside a BLACK segment takes 4 HP/s base, scaled like raider damage. It never hurts raiders. A straight crossing at speed costs a little; sitting in it is fatal.
2. **White smoke eats it.** A segment with tyre smoke of density 0.5 or more on it loses its body at `2.0 × density` per second (body 1.0), so a proper drift through a wall cuts a door in about half a second. While the car's own position has tyre smoke of density 0.5 or more, Pall does not hurt it. Coloured smokes count as white for this.
3. **Fire lights it.** Any fire or blast touching a segment sets it BURNING: the player's flamethrower, grenades, mines, rockets, coil arcs, and kills in Ember smoke; and the enemy's own molotovs, clinker fire patches, slag, pitch, Backfire trails and Flues. A burning segment flashes orange, deals 20% of max health to every non-boss raider in it and 6 HP base to the car if it is inside, and lights every segment within 4.5 m after 0.09 s. The flame runs along a trail at about 40 m/s, in both directions. If it reaches the Stoker that laid the trail while that Stoker is still laying, the Stoker **backfires**: it loses 40% of its max health, stalls for 2 s and cannot lay for 5 s.
4. **It gives back the dead.** When the wreck of a field raider (`cinder_bike`, `slag_buggy`, `furnace_truck`, `backfire`) comes to rest inside a BLACK segment, the spot glows through the Pall and whines for 2 s. If the Pall is still there at the end, every segment within 5 m is consumed and the raider drives back out at 60% health: **rekindled**, ash-white instead of black, worth no scrap, and never rekindled twice. Clearing or lighting the Pall inside those 2 s stops it. At most 10 rekindled raiders are alive at once, and at most one rekindles per half second.

Rule 4 is what makes Pall more than a patch of fire. Kills made in the player's own smoke stay dead, because the smoke has already eaten the Pall. Kills made with guns out in the black do not.

What it looks like: the same cel-shaded lumps as tyre smoke, but black with a dull red underglow, lower and flatter, and rolling rather than rising. Burning Pall goes orange from the inside. It must never be mistaken for the player's own smoke or for soot from a wreck.

How to draw it: use the smoke system's visual soot puffs if the puff budget allows, else a MultiMesh of dark lumps. Segments live in one pool of 220 for the whole game (Stokers, Hearth Rigs, the Hearse Train, Forerunners and the Prime Mover all lay into it). When the pool is full the oldest segment fades.

**The Stoker** (`stoker`) is a new custom raider, steered in GDScript beside the specialists in `special_raiders.gd`. It is a low, long black car with a single tall smokestack behind the cab.

| Stat | Value |
| --- | --- |
| Radius, half-length, half-width | 1.8, 2.3, 1.0 |
| Health | 95 |
| Speed, accel, turn, grip | 31, 18, 2.4, 3.0 |
| Ram damage | 10 |
| Scrap | 9 |
| Mass | 0.9 |

```
APPROACH --within 45 m of the car--> CIRCLE (6 s, laying) --> STOKE (3.5 s, not laying) --> CIRCLE ...
any --tyre smoke 0.45 or denser on it--> SMOTHERED (while in smoke, and 2 s after) --> STOKE
CIRCLE --its own trail burns back to it--> BACKFIRED (2 s stalled) --> STOKE, cannot lay for 5 s
```

- **CIRCLE.** It orbits the car at 20 m (± 3 m), in a direction fixed when it spawns. Spawns alternate clockwise and anticlockwise, so two Stokers close a ring from both ends. It drives at the car's speed plus 8 m/s, never below 16 and never above its top speed. Against a car driving flat out it cannot hold the orbit and its trail falls behind, harmless. Against a car that slows to drift in one place it closes a ring in seconds. That is the point: Pall punishes the donut on one spot that wins every other biome, and makes the player keep moving east.
- **STOKE.** It drops back to 28 m, the stack glows as it builds pressure, and it lays nothing.
- **Telegraph.** In the last 0.7 s of STOKE the stack flares orange and chuffs three times. New Pall is harmless for its first 0.6 s, so a trail laid across the car's bows can always be seen before it bites.
- **SMOTHERED.** In tyre smoke it is blinded and slowed like any raider, takes smoke damage like any raider, and its stack is choked: it cannot lay.
- **Death.** Its boiler bursts and every segment it laid that is still alive is set BURNING. Killing a Stoker cleans up after it, loudly. Do not be standing in its trail when it dies.

**Stoker Ring** (the war-party event). Three Stokers (four from 18:00) are announced together with a 4 s warning and a HUD icon of their own. They arrive evenly spaced around the car, circle at 22 m in alternating directions, and lay without a break for 8 s before falling back to the normal cycle. The ring closes in about two seconds if the car is slow.

Answers, in order of skill:

- **Drive on.** Keep speed up and the ring never closes.
- **Drift a door.** Enter the wall sliding. The smoke off the tyres clears the segments and shields the car. A car driving straight through with cold tyres pays for it.
- **Light it.** Any fire weapon, Ember smoke kill or blast on the trail burns the whole ring, hurts everything standing in it, and backfires any Stoker still laying. Leading a `backfire`'s nitro trail, a torch bike's molotov or a Flue's flame into the Pall does the same for free.
- **Smoke the Stoker.** A Stoker inside a drift ring cannot lay.
- **Kill it.** 95 health is not much. Nets and frost hold it still, and the Static Coil reaches it at orbit range.

### Flues

A **Flue** is an iron grate set flush in the floor, 2.6 m in radius, with a rim of bone. It does not collide. Every second Beat it fires a column of flame 2.8 m in radius and 9 m tall for 0.8 s.

- **Damage.** 12 HP base to the car, scaled like raider damage, and 2 s of burning. To raiders: 35% of max health (3% to bosses); bikes and beetles die outright. Raiders killed by a Flue drop scrap as usual. Raiders do not avoid Flues.
- **Telegraph.** For the whole Beat before it fires, the grate heats from dull red to white and a hiss rises. In the last 0.5 s a ring flashes on its rim. With the Beat at 6 s that is a long warning; at 2 s it is still two seconds. A Flue's glow is self-lit, so it reads at every stage, and after midnight Flues are among the few lights left.
- **Singles.** One per three chunks within 60 m of the path, never on it.
- **Rows.** A line of 5 to 7 Flues, 10 m apart, lying across the Slag Road at up to 20° off square. A row does not fire all at once: its Flues fire in order, 0.35 s apart, so a flame runs across the road in about two seconds, and the direction flips each time. The safe crossing is behind the flame. One row every 600 to 900 m of path from the Boneyard on; every 300 to 400 m in the Throat, where one row in three is doubled (two rows 18 m apart running opposite ways).
- **Budget.** At most 14 Flues are simulated at once (those within 120 m).

Flues take no side. They burn raiders, they light Pall, and smoke does nothing to them. What answers them is timing, and they can be used: drag a pack across a row as it fires, or hold raiders on a grate with a net or Frost smoke. Because their tempo is the Beat, they get faster as the round goes on without any separate tuning.

## 6. The nemesis: the Forerunners

Each run has a new driver. These are the old ones.

A **Forerunner** is the player's own car model, burnt black: tyres rimmed in orange fire, windows glowing dull red with no one visible behind them, and white headlamps that throw a real beam. It is the only enemy that looks like the player, and it is the only one that drives like the player. It drifts, it lays smoke, it burns nitro, it back-dashes, and it carries weapons from the player's own catalogue.

The first arrives at 30:00 from the west, behind the car, 4 s after the floor goes dark. Another arrives every 4 minutes.

### Numbers

| Stat | Value |
| --- | --- |
| Size | As the player's car |
| Health | 4,600 base (four Hearth Rigs), with the usual baseline and clock scaling |
| Speed | 36 m/s cruising (the player's base car does 33); accel 16 |
| Nitro pass | 52 m/s |
| Smoke damage taken | 15% while shrouded; 100% while bleached (below) |
| Weapon and ram damage taken | 100%; ×2 while stunned; ×1.25 while bleached |
| Nets | Hold for 40% of their time |
| Frost | Slows by at most 25%; never freezes solid |
| Knockback | ×0.3 |

Its attack damage is **flat**: the numbers below are not multiplied by the clock. Each later copy adds 8%.

### Behaviour

```
ORBIT (8 - 12 s) --> BREAK (drive out to 60 - 70 m) --> PASS (nitro run) --> ORBIT ...
PASS --hits something solid--> STUNNED (2.5 s) --> ORBIT
any --2 s of white smoke in any 4 s--> BLEACHED (5 s: flees to 60 m, lays nothing) --> ORBIT
```

- **Pall drift (ORBIT).** It holds a drifting orbit 14 to 22 m from the car and spirals inward, laying Pall the whole time. Its Pall is heavier than a Stoker's: segments of radius 4.2 m that stay BLACK for 10 s and burn at 12 HP/s. The other three Pall rules apply unchanged, including giving back the dead.
- **Nitro pass (PASS).** At 60 to 70 m it turns in. For 1.2 s a lane 5 m wide is drawn on the ground from it through where the car will be, its engine screams and its exhaust goes blue-white. The line is fixed for the last 0.7 s. Then it runs the lane at 52 m/s: 34 damage and a hard throw (kick 14, spin 2.6) if it connects, and a nitro fire trail that burns for 4 s either way. It does not steer round obstacles during a pass. Every 10 to 13 s.
- **Back dash.** If the car sits within 8 m behind it for half a second, its reversing lamps flash white (0.35 s) and it dashes backwards: 18 damage and a shove. Ram its sides, not its tail.
- **Weapons.** Fitted visibly on its roof, as on the player's car.
  - **Spiral Gun**, in ORBIT, every 14 s: three arms turning at 1.1 rad/s, one tracer per arm every 0.16 s for 5 s. Tracers fly at 20 m/s for 3 s and do 5 damage. They are not aimed; they are a pattern to weave through.
  - **Road Mines**, in ORBIT: 7 mines dropped into its wake over 4 s. Each arms after 0.8 s, blinks red, triggers within 3 m of the car, and blasts 5 m for 20 damage. Mines sit inside its Pall, where only the blink shows. A mine blast lights the Pall around it.
  - **Seeker Rockets**, in BREAK: four red lamps on the pod light one by one over 0.8 s with a rising beep, then four rockets at 24 m/s that turn at 1.6 rad/s for 6 s. Blast 3.5 m, 14 damage each. **A rocket that flies into tyre smoke of density 0.6 or more loses its lock and flies straight.** Tyre smoke is chaff.
  - **Capture Net**: a ring of radius 5 m on the ground where the car will be in 0.8 s; the net lands 1.0 s later. A caught car is held to 8 m/s for 1.2 s but can still steer, and a back dash tears it free at once. Every 18 s.

### Why it is nearly unbeatable

- A car without speed upgrades cannot get away from it. It is 3 m/s faster at cruise and faster on nitro.
- Smoke, the player's main weapon, does 15% to it.
- Its Pall ring closes on any car that stops to fight, and the waves keep coming through that ring and getting back up inside it.
- It has four times a boss's health and no bands, crew or weak face.
- A second one is four minutes away.

### Each copy

Copies arrive whether or not earlier ones are dead. At most 6 are alive at once; when a seventh is due, every living Forerunner takes that copy's bonuses instead.

| Copy | Clock | Health | Weapons | New habit |
| --- | --- | --- | --- | --- |
| 1 | 30:00 | ×1.0 | Spiral Gun | |
| 2 | 34:00 | ×1.3 | + Road Mines | Orbits the opposite way to copy 1, so the two close a ring in half the time |
| 3 | 38:00 | ×1.6 | + Seeker Rockets | Scissor passes: it times its nitro pass to cross another Forerunner's lane at the car, 0.4 s apart |
| 4 | 42:00 | ×1.9 | + Capture Net | Its Pall stays BLACK for 20 s |
| 5 and on | every 4 min | +0.3 each | All four | +1 m/s cruise each, and one second off the nitro pass cooldown, down to 7 s |

### How a maxed build with deep Knowledge wins

It is a duel of the same tools, and every one of its strengths has an answer that costs upgrades.

- **Outrun it.** Top Speed at chassis tier 5 and Knowledge tier 5 is +30%: about 43 m/s against its 36. Only then does the player choose when to engage.
- **Bleach it.** Keep it in dense tyre smoke (density 1.0 or more) for 2 s in any 4 s and its shroud is eaten: for 5 s it turns ash-grey, lays no Pall and takes full smoke damage, with every coloured-smoke effect. This needs the smoke output of high Tyre Heat tiers and smoke mods, and a drift tight enough to keep a faster car inside the ring.
- **Light its trail.** Its Pall follows rule 3. Every time flame runs back to it while it is laying it loses 3% of its max health and stalls for 1.5 s (no more than once every 6 s). Flamethrower, Napalm Trail, Ember smoke and blasts all do it.
- **Make it miss.** Stand in front of a spire, a rib or a wreck wall for the nitro pass and step aside in the last 0.7 s: 2.5 s stunned at double damage. This is the largest single window and costs nothing but nerve.
- **Hit its flank.** Ram Plow and Juggernaut damage apply in full, and it has no armour on any face.
- **Blind its rockets** with smoke, and back-dash out of its nets.

A top build driven cleanly takes about three minutes to kill the first one, which leaves a minute before the second arrives.

### Reward

A scrap jackpot of 150 and two repair crates where it dies. There is nothing left to unlock, so each Forerunner killed also adds Knowledge to what the run pays when it ends, win or lose: proposed **+6 for the first and +3 for each one after it**. The economy area owns the number. `RunState.note_nemesis_killed("hell")` should be called once per kill and counted, not deduplicated.

## 7. The final boss: the Prime Mover

### What it is

The first engine: a locomotive power unit the size of a three-storey building, 24 m long, 10 m wide and 12 m tall, standing on a turntable. Black cast iron. A firebox door fills its front, grilled like the War Train's locomotive ten times over. Eight exhaust stacks stand along its back in two banks of four. A cowcatcher of colossal ribs. A flywheel 6 m across turns on its rear face. Low on each flank are two **intake bells**, trumpet mouths 3 m wide at ground level: four in all. A crew of clinker **fitters** works the deck.

It is the mother of the War Train, and it is where the raiders come from.

### The arena: the Terminus

The Slag Road and the railway both end here. Centre at X = 21,600 m.

- **Floor.** A round pit 95 m in radius, floored with riveted iron plate and slag: full grip, no ash, no scatter. Rails radiate from the centre like spokes (painted, no collision).
- **Turntable.** A disc 16 m in radius at the centre, carrying the Prime Mover. It turns the boss to face the car.
- **Through-track.** One pair of rails runs straight across the pit, west to east, 170 m long, through the turntable, with a buffer stop at each end. It matters in phase 3.
- **Wall.** The roundhouse: a solid ring of twelve engine stalls with iron doors, and unfinished War Train locomotives visible inside as scenery. Raiders are cast and rolled out of the stalls.
- **Flues.** Three rings in the floor: ring A at 30 m (8 Flues), ring B at 50 m (12), ring C at 72 m (16).
- **Ways in.** The West Gate for the path: two tusks 20 m tall hung with lanterns, and a ramp down. A rail portal in the north-west or south-west wall for the line, whichever side the railway ran (section 8).

### How it starts

At the gate the HUD shows, once: "THE TERMINUS: no way back". Nothing happens until the car crosses onto the plate, 80 m from the centre. Then:

- A portcullis of ribs drops across both ways in. Anything still chasing outside is removed, as an outpost's guns would do it. Waves, quotas and events stop for the rest of the fight; the boss supplies its own.
- The camera pulls back 15% and stays there for the fight.
- The firebox door opens, the turntable starts to turn, and the Beat becomes the Prime Mover's own, loud and close. A boss bar appears: "THE PRIME MOVER", in three segments, with a thinner **Choke** gauge under it.
- The player keeps control throughout. There is no cutscene.

The boss's size for the fight is fixed at this moment from the clock (below), so a car that arrives early with a thin build meets a smaller fight.

### How it is damaged

Smoke does not hurt the block, and nothing hurts it while it runs. The loop is the same in all three phases: **choke it, then break it**.

**Choke.** Each intake bell samples tyre smoke at a point 5 m out from its mouth. Each second, the Choke gauge gains, for each bell, `min(density, 2.5) × the car's smoke damage × 0.5`. With no bell in smoke for 2 s the gauge drains at 3% of its size per second. The bells are on the flanks and the boss turns to face the car, so the smoke has to be laid where the flanks will sweep: a tight drifting orbit, 14 to 22 m from the centre, leaves a ring of smoke that the bells turn through. Soot streamers show each bell drinking, and the gauge is also drawn as a ring of light around the turntable rim.

**Stall.** When the gauge fills, the engine chokes: the turntable stops, the flame dies, the fitters double over coughing, and armoured shutters blow open on the block to show its **bands**, glowing weak points like the War Train's. The stall lasts 7.5 s in phase 1, 6.5 s in phase 2 and 5.5 s in phase 3. Then the shutters slam, the gauge resets to empty and the engine restarts.

**Break.** Each band has 100 integrity.

- A ram at 22 m/s or more takes 34: three good rams break a band. Slower rams take less, down to 12 at 8 m/s, and nothing below that. Ramming an open band costs the car nothing, as with the War Train. A back-dash hit takes 40. Ram Plow adds up to +50% by tier, Juggernaut +80%.
- Weapons that hit an open band count too. To weapons a band is an enemy with 500 base health, scaled by the baseline and by the clock at the moment the gate dropped. Rams always take the fixed share above, so the fight is about the same length for any build and a driving test first.
- Hitting the block anywhere else, or a shut band, hurts the car like a wall and does nothing to the boss.

Breaking every band of a phase ends the phase.

**What each smoke adds**, because the build should show:

- Ember: the engine backfires as it stalls, taking 20 integrity off every open band at once.
- Toxic: the gauge does not drain.
- Shock: at the stall every fitter is thrown off, and the Flues skip their next firing.
- Frost: the stall lasts 1.5 s longer.

### Its attacks

Boss damage is **flat**: not multiplied by the clock.

Used in every phase:

- **Firebox breath.** A cone of flame out of the front: 50 m long, 8° to either side. Tell: the door glares white and a faint cone is drawn on the plate for 1.3 s. Then it burns, sweeping with the turntable: 26 HP/s. It lights Pall and burns raiders. The answer is to be on its flank, which is where the bells are.
- **Stomp.** The stacks fire slugs of slag that land on ringed targets, exactly as the War Train's shells do (a ring the size of the blast, a second ring closing on it). Blast radius 6 m, 18 damage, and burning slag for 3 s (4 HP/s).
- **Fitters.** Crew on the deck, working like War Train crew with a War Train's numbers: gunners (bursts of four), wrench throwers, molotov throwers. They aim by sight, so smoke between them and the car makes them miss; smoke on them drains their health and throws them off; a replacement climbs up 8 s later.
- **Moulds.** Stall doors open and roll casting moulds onto the plate: Drop Pods, with the same shrinking ring. Smash them before they hatch. A smashed mould pays scrap, and every fourth pays a repair crate, which is how a long fight is survived and how the car keeps levelling. Never more than 28 raiders alive in the arena.
- **Flues**, on the boss's Beat.

| | Phase 1: Idle | Phase 2: Under Load | Phase 3: Runaway |
| --- | --- | --- | --- |
| Bands | 2: the cylinder heads, front left and front right | 3: both flank bearing caps and the firebox door | 4: firebox door, both flanks, and the flywheel at the rear, which opens only when the other three are broken |
| Choke gauge | 500 | 800 | 1,100 |
| Turn rate | 0.45 rad/s | 0.6 rad/s | It leaves the turntable (below) |
| Beat | 3.5 s | 2.8 s | 2.2 s |
| Breath | 3.0 s, every 9 s | 4.0 s, and once during each burn the turntable clunks, pauses 0.6 s and reverses | Fires straight ahead during each charge |
| Stomp | 3 targets every 6 s: one where the car will be, one 12 m either side along its heading. 1.9 s warning | 5 targets in a line walking toward the car, 0.25 s apart, 1.6 s warning | 7 targets scattered within 25 m of the car at each halt, 1.4 s warning |
| Fitters | 2 gunners, 2 wrench | + 2 molotov | Same six |
| Moulds | Every 22 s: 2 moulds, 3 `cinder_bike`s each, hatching in 6 s | Every 18 s: 2 moulds, 2 `slag_buggy`s each; every third time one holds a `stoker` | Every 16 s: 3 moulds, each a `backfire` and 2 `cinder_bike`s |
| Flues | Ring B: three neighbouring Flues per Beat, stepping round the ring | Rings A and C, whole ring, on alternate Beats | A, then B, then C, one ring per Beat |
| New | | **Stack Pall**: every 10 s the stacks cough a spoke of Pall from 16 m to 80 m along the boss's rear bearing | **Pall wake**: heavy Pall along the track behind it |

**Between phases.** When the last band of a phase breaks, the Prime Mover **vents**: a whistle rises for 1.5 s while a ring swells on the plate, then a shockwave to 60 m throws the car outward (kick 16), blows away every puff of smoke and Pall in the pit, and wrecks every raider on the plate. It is a breath for the player too.

**Phase 2 in play.** The Pall spokes pile up into a fan as the boss turns, and the car orbiting through them must be sliding (rule 2). The breath is also fire: when the sweep crosses a spoke the spoke burns along its length, and flame that runs inward to the stacks makes the engine cough, adding 15% to the Choke gauge. Baiting the boss into lighting its own smoke is the best play of the phase.

**Phase 3 in play.** The governor breaks. The turntable locks west to east and the Prime Mover lurches off it onto the through-track, and for the rest of the fight it shuttles:

```
HALT (2.5 s: stomp, moulds) --> WINDUP (1.5 s: the rails ahead glow white, a horn, the block rocks back)
  --> CHARGE (12 m/s² up to 28 m/s, toward the car's end of the track, breath firing ahead)
  --> BRAKE (at the buffer, or 30 m past the car) --> HALT
```

- Being in front of it during a charge is 45 damage and a throw. Touching its side is a wall.
- The breath leaves the track ahead of it a lane of fire 9 m wide, for 2.5 s after it passes.
- Its wake along the track is Pall: segments of radius 5 m that stay BLACK for 9 s.
- The bells are still on its flanks, so now the smoke has to lie **along the rails**: a long straight slide beside the track, 6 to 12 m off the centreline, lays a strip that eats the Pall wake and that the bells run through on the next charge. Orbiting it during a HALT also works but is slower and sits under the stomp.
- The last band is the flywheel, on the rear face. It has to be rammed from behind, between a stall beginning and the engine catching again.

The fight asks for a circle in phases 1 and 2 and a line in phase 3: the two shapes of drift the whole game is made of.

### How long

Ten to fifteen chokes and stalls in all, fewer with weapons that reach the bands. Five to seven minutes for a good player with a strong build, of which about a minute is phase changes. A car that keeps to the path reaches the gate between 18:00 and 22:00, so the fight normally ends before midnight with a few minutes to spare. That is the intended pressure: the clock is still running.

### If midnight comes during the fight

The clock does not stop, and neither does the nemesis schedule.

- At 30:00 the plate's cracks go dark with everything else. The Prime Mover does not change: it burns as before and is now the brightest thing in the pit.
- Four seconds later a stall door opens on white headlamps and the first Forerunner drives out onto the plate. Another follows every 4 minutes. The same holds for a car that enters the Terminus after midnight with Forerunners behind it: the portcullis shuts them out, and they come out of the stalls 6 s later.
- Black smoke is the engine's own air: each Pall segment in front of an intake bell drains the Choke gauge by 10% of its size per second. A Forerunner circling the turntable undoes the player's work.
- The breath lights a Forerunner's Pall like any other, with the usual result for the Forerunner.
- Breaking the last band still wins the run on the spot, whatever is alive.

A fight that runs past midnight is close to lost, which is the nemesis doing its job. It is not a rule that it is lost.

### When it dies

The flywheel band breaks.

1. Time runs at 0.4× for 1.2 s. The flywheel tears off its shaft, rolls 60 m across the plate on a random bearing and falls flat.
2. The block blows apart car by car, as a War Train dies, over about 3 s.
3. The Beat stops. Every Flue goes out. Every crack in the floor cools to black over 3 s, whatever the clock says.
4. Every clinker in the pit loses its light, coasts to a stop and crumbles into ash and gibs, with no blast and no scrap. Forerunners do the same: their lamps go out, they roll to a stop, and they fall in on themselves. Nothing here ran on its own.
5. At 6 s the great stack over the turntable, which went all the way up, clears. A shaft of **daylight** 22 m across falls onto the turntable: the surface's day sun colour, the first sky-light since the Urban round, with ash drifting through it. The player still has the car.
6. The run ends the way every round ends: the car drives into the light and slows below 6 m/s. The turntable is a lift. It rises with the car on it, up the shaft into white, and the win screen follows. If the player does not park within 20 s it rises anyway.

The player's last act is to drift a ring of white smoke in a column of daylight and watch it go up the shaft.

## 8. The railway

The line runs on the same pattern as every other round: it meets the path at an empty junction 3 to 6 km in, then drifts away.

- **Track.** Mine track, re-dressed: the sleepers are long bones, and the running surface of each rail is white-hot and self-lit, because down here trains never stop running. After midnight the line is two glowing threads across a black floor, the easiest thing in Hell to follow. Ash does not settle between the rails.
- **The junction.** In the Boneyard: an empty depot platform under a rib arch, with track already running west out of sight.
- **Depots.** Casting sheds, where scrap waits to be hauled to the Terminus. They hold a hoard and a repair crate as today, growing depot by depot as today, about every 4 km: three after the junction, none within 3 km of the Terminus. Each hoard sits inside a ring of four Flues that fire in alternating pairs, so taking it is a matter of timing.
- **The War Train becomes the Hearse Train.** It hauls the surface's dead home. It always runs the longest consist, six cars:
  - `loco`, as today.
  - **Stack car**, in place of the tanker: two molotov throwers, and a stack that every 14 s vents Pall down both flanks for 5 s, a curtain 9 m off each side for the length of the train. It closes the ram approach. Coming in sliding opens it, and the same smoke blinds the crew.
  - `guncar`.
  - **Wreck flat**, in place of the flatbed: crushed cars stacked on a flat wagon, with the flatbed's crew. When its band breaks the load spills: four wrecks tumble off as rolling obstacles, and 12 scrap with them.
  - `guncar`.
  - `caboose`.
  - Crew health ×1.5 and band health ×1.3 against today's. Its shells leave burning slag for 3 s. The next train comes 45 to 70 s after the last (60 to 95 s today).
- **Where the line ends.** At the Terminus. After drifting 2 to 3.5 km to the north or south of the path (by seed), the line comes back, fans out into the **Sidings**, and enters the pit through the rail portal, where it becomes the through-track the Prime Mover runs on in phase 3.
  - The Sidings: the last 1.2 km of the line, five parallel tracks 12 m apart, with dead consists parked on them in runs of 3 to 6 cars and 20 to 30 m gaps. They are solid, like hull. It is a rail yard to thread, 14 m lanes with crossings.
  - No Hearse Train spawns within 2 km of the Terminus, and one still running when the car reaches the Sidings pulls away east and is gone.
  - There is no railway outpost. A driver who follows the rails arrives at the same fight by a different door, with whatever the depots gave them.

## 9. The two outposts

Both stand on the Magma-Hell border, a few kilometres apart. They are the last shelter, and both keepers know it. They are different in every way that shows: one warm, old, quiet and built of bone; the other cold, loud, restless and built of iron. They are the last two faces a driver sees before the end, and the strangest: one is already mourning the driver, the other is hoping the driver will do what he could not.

The fifteen keepers and garages were edited as one set after the briefs were written; `design/CAST.md` has the whole cast and says how each differs from the ones most like it. Notes below in the form "(Cast: ...)" say what this pair must not share with the others.

### `hell_path`: Last Light

**Who and why.** Someone has to keep the road lit past the last place anyone lives. The lanterns along the Slag Road are hers.

**The garage.** A long hall built inside the ribcage of something colossal, half sunk in slag.

- Architecture: twelve pairs of ribs, 9 m tall, are the rafters. The spans between them are closed with riveted sheet iron low down and stitched hide tarpaulin above. The floor is swept slag flagstones. The car sits on a low round plinth of stacked truck leaf-springs, under the breastbone.
- Props: about 120 hurricane lanterns hang from the ribs on chains at every height, one for each driver who has reached her. Each has a punched tin tag with a pattern of holes, no two alike, and no number. A third of them are dark. One more hangs by itself beside the door, lit, with no tag. A workbench of wicks, tins of tallow and glass chimneys. A ladder on a trolley that runs on a rail down one side. A wall of pigeonholes holding spare lamp glasses. A pan of tallow rendering on a small forge.
- Materials: old ivory bone, soot-dark iron, tallow-yellow glass, hide.
- Light: warm gold from the lit lanterns, many small soft points, with the strongest cluster over the car. Deep umber shadow between the ribs. A thin red rim-light from the door.
- Through the door (the open east end, between the last two ribs): the Slag Road running down a long slope, its lanterns shrinking to a point; the crack web pulsing as each Beat arrives from the east; and on the horizon a dull red smudge, the Prime Mover's stack.

**The keeper: Glim**, the Lamplighter. A woman of 84, the oldest of the fifteen. A glim is a lantern's light; nobody down here has called her anything else.

- Look: tiny and upright, no taller than the car's roof. A face creased with soot that never washes out. Thick round spectacles, worn on her nose, that make her eyes very large. Wisps of white hair under a soot-black knitted cap. A long coat sewn all over with lamp-wicks like a fringe. Hands shiny with old burns, always holding something: a wick trimmer, a glass, a rag.
- Temperament: tender, patient, exact with her hands. She grieves for each driver in advance and in the open, and is at peace with doing so. She has sent a great many drivers east and has never pretended otherwise.
- How she stands to the drivers: she keeps vigil. A lamp is hung for each driver who reaches her and kept trimmed for as long as it will burn. She talks to the lamps and tells them who has just come in. Hers is the second of the two counts in the cast, and the opposite of the first: Tally at `desert_path` chalks a mark and says a number; Glim says no number and could not give one. She knows each lamp by where it hangs and how it burns.
- How she talks: softly and plainly, in short statements. She calls every driver "child". She speaks of lamps by their place ("third chain from the door"), and will turn aside in the middle of a sentence to say something to one. She does not say "good luck". What she says at the door, every time, is "Go lit."
- What she wants: an end to it. She has never put a lamp out. They go out by themselves, and she learned long ago what it means when one does. She wants to hang the lamp of the driver who stops the thing at the end of the road, and then to let the rest burn down and not trim them.
- Portrait: head and shoulders, seen from a little above, because she is looking up. She is holding a lit lantern up beside her face at the full stretch of her arm, toward the viewer, to see who has come in, so the flame itself is in the frame and is the brightest thing in it. Its gold fills both lenses and catches the cheekbone and the burn-shine on her knuckles; the far side of her face falls into warm umber. Behind her, out of focus, rows of lantern points like low stars, with gaps. Loose painterly strokes; the wicks on her coat are single dry-brush marks. Her expression is recognition: she looks at the viewer as if she already knows them.
- Sample lines:
  - (first visit by a new driver) "Come in, child. That one is yours: third chain from the door, the glass with the chip. I light one for each of you, and I have not had to buy glass in a long while."
  - "Keep to the lamps. Off the road it is ash, and ash does not hold a tyre. I only hang them where the ground will have you."
  - "When the floor goes dark they come up the road with their own lamps lit. They drove for me once. Do not stop to look at the cars."
  - (at the door, every visit) "There. Trimmed. I have told the others you are coming. Go lit."
- Her twelve conversations, by subject: the driver's own lamp; keeping to the lamps; the Beat; Flues, and crossing on the Beat; the black smoke; the ash; the dark lamps, and that she did not put them out; the ones who come up the road after midnight; the lamp by the door with no tag; the last pump on the cold road, which she heard stop, and nobody has come down to ask; the woman she has heard of at the first gate, who chalks a mark for each of them, and whose number must be so much larger than hers; the end of the road.

(Cast: she was Tallow, 71, who told each driver their number, kept a chalk tally on a rib and never said "good luck". Tally, Tallow and two more Tallys made four; the name, the chalk and the spoken number are the Desert's. Tally also never wishes anyone luck, so Glim has a blessing instead. She is now the oldest face in the game.)

### `hell_rail`: End of Block

**Who and why.** A man who fed the Prime Mover for eleven years, jumped off, and got no further than the first set of points. He throws them so the trains run past his door without stopping. He wants the thing dead and cannot make himself go and do it.

**The garage.** A signal cabin on iron legs, straddling the line, with a shed plated in under it.

- Architecture: the shed walls are riveted boiler plate, cut from locomotives, with the rivet lines still running in curves. No brick. An iron roof truss. The main line runs past the open door; inside, the car sits on **the shed road**, a stub of track he has switched out of the line, ending at a buffer stop. Its rails are black and cold, the only cold rails in Hell. Above, on a mezzanine reached by an iron stair, is the signal cabin: a frame of twenty levers banded red, blue, yellow and black, all of them connected. This is the only lever frame in the fifteen garages.
- Props: block bells and brass block instruments on a shelf, one of which rings now and then. A big station clock with no hands. A wall of locomotive number plates, all different. A semaphore arm bolted to the wall as a coat rack. Oil cans in a row. A coal stove made from a buffer. An enamel train board with slots for tin plates: every DOWN slot is full and every UP slot is empty.
- Materials: soot-black boiler plate, green-painted iron chipped to rust, brass, oiled steel.
- Light: a hard white arc lamp from above, one red signal lamp on the mezzanine rail, and through the door the white glare of the main line's rails, which throws the car's shadow back up the shed. Nothing warm.
- Through the door (sliding shed doors, open): the main line, two white-hot rails running dead straight east into red dark. A tall semaphore signal stands locked at danger, its lamp red. Now and then the lit windows of a Hearse Train cross far off on the loop.

**The keeper: Shunt**, the Pointsman. A man of 44.

- Look: broad and heavy in the shoulder, with grey-black stubble under the striped cap of a railway company nobody remembers. The left side of his jaw and neck is glazed with an old steam burn. On his left arm, a fireman's leather gauntlet to the elbow, which he does not take off. A whistle on a chain.
- Temperament: loud, sardonic, restless. He jokes to cover dread and is ashamed of being afraid. He cannot sit down.
- How he stands to the drivers: penance. Every driver is on the way to do what he could not, so he gives them everything he knows about it. He is the only keeper who tells a driver how the end of the game is won. He does not count them and does not look across at the lamps.
- How he talks: fast and clipped, in railway talk: down trains, up trains, the board, the block. He gives orders and then apologises for them.
- What he wants: the Prime Mover stopped. He tells every driver how it works, because it is the only part of the job he can do.
- Portrait: head and shoulders from slightly below, as if he is on the cabin stair. Both hands are on a lever at the bottom edge of the frame. His head is down and he looks at the viewer from under the peak of the cap, eyes in shadow with one hard glint each. Cold white light from above flattens the cap and shoulders, the red lamp edges the scarred jaw, and the whistle catches a highlight. Broad angular strokes, cooler and harder than Glim's. He is mid-word and his jaw is tight: a man asking for something and not saying what.
- Sample lines:
  - "Down train is due in six minutes. There is no up train. Never has been. I checked the whole board."
  - "I shovelled for it eleven years. It breathes, same as anything that burns. So give it something bad to breathe, and hit it while it is coughing."
  - "Look at the state of that. I have seen better come back off the buffers. Get it on the shed road, I will find you some iron."
  - "That bell? Some station up top, offering me traffic. Every time one of you sets off. I give Line Clear. I always give Line Clear. Sorry. It is the one thing I have never refused."
- His eight conversations, by subject: down trains and no up train; the Hearse Train and its stack car; the Flues round the hoards; the Sidings; the intakes, and what to give it to breathe; when it coughs; the bell from up the line; the lamp he is told she keeps lit for him across the way.

(Cast: the car stood on a wheel-drop table over a pit lit from below, with a green and a red lamp on his face. The one pit is the Carbarn's at `urban_rail`, the one room lit from the floor is the Headworks at `magma_path`, and the green and red lamps are Sema's at `rainforest_rail`. His shaved head and the clean band left by goggles were Jube's at `magma_rail` too. He keeps what was his alone: the lever frame, the down trains, and being the one who jumped.)

## 10. Build notes

### What it costs, cheapest first

Reuse:

1. **Look.** The ground, light and scenery are already painted (`WorldLook.BIOMES`, `BiomeProps._hell`). The clock only drives values that exist: `crack_glow`, `crack_color`, `grass_cover`, `grass_light`, `grass_dark`, `fleck_density`, and the cave mood's light.
2. **Clinker variants.** Each is an existing spec with new numbers and a paint job. Three have a small script habit: the `cinder_bike`'s fire patch (a molotov fire at the wreck), the `backfire`'s nitro burst (a timed speed and turn override plus the fire line), and the `piston_drummer`'s beat source.
3. **Wave sheet, quotas, events.** Data in the existing shapes. One new event kind (Stoker Ring), released like a war party.
4. **Monsters.** Worm, camel and beetle variants: numbers, and a longer-lived pool or hole using the existing pool code.
5. **Hearse Train.** Two new car definitions in the shape of `CAR_DEFS`, one consist, multipliers on crew and band health. The stack car's curtain is the Pall pool.
6. **Depots, Sidings, junction.** Existing depot and train-car meshes, re-dressed and laid out.

New, cheapest first:

7. **Bone piles, lanterns, ash banks.** Small props; one breakable, one lit.
8. **Flues.** A list of points per chunk, a flame mesh, a radius check, a timer off the Beat.
9. **The Beat.** A clock-driven timer, a travelling pulse in the ground shader, a procedural thud, and the two one-off moments.
10. **Pall and the Stoker.** A pooled list of circles with four rules, its drawing, and one new steered raider. The medium-sized piece, and everything after it depends on it.
11. **Set-piece layouts.** Rib rows, wreck walls, slag banks, Flue rows.
12. **The Forerunners.** A custom enemy with its own steering states and four small projectile pools (tracers, mines, rockets, nets). The models all exist: the car is `CarModel` with a material override, and the weapons are the player's attachments.
13. **The Prime Mover and the Terminus.** The largest piece: the arena, a boss model, the turntable and shuttle movement, the choke-and-stall loop, band rules, the phase table, the death sequence. The War Train supplies bands, crew, shells with ground rings, hull collision and the car-by-car death; Drop Pods supply moulds; Flues and Pall are already built by then.

### What I need from shared systems

Nothing here needs the C++ in `native/` changed. The sampling Pall, the bells and the seekers need is `SmokeSystem.sample_density`, which exists.

1. **Biome framework**
   - Per-biome `WAVES`, `QUOTAS`, event tables and debut list, and a baseline health and damage multiplier per biome.
   - One enemy ceiling (100) across field, quotas, events and biome-spawned enemies, with the field yielding first, and a way for a biome to lower the field target (per living Forerunner).
   - Variant specs: a base kind plus overrides, a paint or model swap, and per-variant hooks for "on wreck come to rest (kind, x, z)" and "on killed".
   - Per-enemy flags a biome can set: worth no scrap, and a tint (rekindled raiders).
   - A per-frame biome hook `update(dt, clock, car, enemies, smoke, world)` for hazards, and a way to suspend waves, quotas and events (the Terminus).
   - The nemesis schedule calling the biome at 30:00 and every 4 minutes with a copy index, letting the biome say where it spawns (behind the car, or out of a stall door), and counting every kill.
   - Threat warnings a biome can add: `stoker`, `ring`, and one per echo.
2. **World and route**
   - Layout by distance along the corridor (the five zones), and line features laid relative to the path: Flue rows, rib rows, wreck walls, slag banks, lanterns, the keep-clear corridor.
   - The Terminus as the east end of the Hell corridor in place of outposts, with the path and the railway both routed into it, and `Route.distance_to_outpost` reading the distance to its gate.
   - A surface query at a point: grip multiplier and speed cap (ash, ash banks, the plate), applied to the car and to raiders. `CarBody` needs to accept the grip multiplier.
   - Magma's lava contact hook, reusable for a static pool.
3. **Hazards, shared by several biomes**
   - One ground-fire service: a burning circle with a radius, a lifetime and damage per second. Today molotov fire, train fire and bile pools each have their own.
   - One ground-ring telegraph service (a target ring with a ring closing on it). Today the train, the monsters and the specialists each draw their own.
   - One "fire happened here" broadcast (x, z, radius), raised by every flame, blast, arc and Ember kill, that Pall and oil can both listen to. Today oil ignition is called by hand from several places in `main.gd`.
   - One entry point for damage to the car that takes a source tag.
4. **Look and lighting**
   - A way for a biome to override ground uniforms and the cave mood from the clock each frame, on top of `WorldLook.show_biome`.
   - One addition to `ground_painted.gdshader`: a travelling pulse on the crack glow (a world-space direction, a speed, a start time and a gain), and a hard-edged "dark from the west" front for 30:00.
   - A local daylight spot for the win shaft.
   - Small self-lit glows for lanterns, Flues and rails, through the existing lamp-glow shader.
5. **HUD**
   - A boss bar with named segments and a second gauge under it (Choke).
   - The one-off banners: "SEIZING" at 27:00, "THE TERMINUS: no way back" at the gate.
   - A lock-on marker for seeker rockets.
   - The distance readout naming the Terminus in Hell.
6. **Run spine and economy**
   - A win flow: on the Prime Mover's death the round's level pays upgrade points as if parked, the run ends as won, Knowledge is converted with the win bonus, and a win screen follows the lift.
   - Hell's nemesis bonus paid as Knowledge when the run ends (proposed +6, then +3 each).
   - The sealed fight still counts as "in a round" for saving: quitting inside the Terminus resumes at the last outpost like any other quit.
7. **Railway**
   - Per-biome car definitions, consists and spawn timing.
   - No trains near a given point (the Terminus), and a private straight track the boss can run on with the train's movement code.
8. **Audio**
   - Procedural sounds in `game_audio.gd`: the Beat (thud and chuff), misfire cough, backfire, the Seizing drone, Flue hiss and roar, Stoker chuff, the Forerunner's engine (the player's own, pitched down), the Prime Mover's stall and vent.
9. **Garage and dialogue**
   - The two garages and keepers of section 9. Shunt's lines should carry the hint for the Prime Mover (smoke in the intakes, then ram), since nothing else in the game explains it.
