# Plains: biome 2 of 8

Brief for `scripts/biomes/plains.gd` and whatever only the Plains uses. Read `design/PLAN.md` first. Numbers here are starting values to build with and then tune; where a number depends on another system's scale it is given relative to something that already exists.

**In one paragraph.** Open, pale, nearly empty grassland where the car finally runs flat out and a drift can be held for hundreds of metres. The danger is mass. Herds of rustback buffalo graze, walk and stampede across it. Driving straight into one costs almost all of the car's speed, the animals close round the slowed car, and the raiders, who are faster here than anywhere else, arrive while it is pinned. Smoke is the answer in a new way: buffalo fear it, so a line of tyre smoke turns a stampede, and a turned stampede tramples whatever was chasing you.

Ids used below: `buffalo`, `bull`, `herdbull`, `nightbull`, `palebull` (creatures); `outrider`, `bullcatcher`, `longhorn`, `stockade`, `drover`, `roper`, `strider` (raiders and fodder).

---

## 1. Feel

Dry-season grassland after the ranches died: straw to the horizon, cracked mud pans, a windpump turning with nothing left to water, fence lines that keep nothing in. After the Desert's dunes and clutter it should feel like being let off a lead. The first minute is quiet on purpose. There is nothing to hit, the car reaches top speed and stays there, and the herds are dark smudges a long way off.

The Plains ask one thing of the driver that no other biome does: **read what is moving and decide early**. In the Desert you steer round things that stand still. Here the obstacle is 40 m wide, moves at 20 m/s and can be pushed around with smoke. Rainforest is the opposite problem (too much to hit, low speed), which is why this sits between it and the Desert.

How the mood moves with the clock:

| Clock | Light (already built) | What the Plains do |
| --- | --- | --- |
| 0:00 - 5:00 | Day | **Grazing.** Small bands stand still, well apart. Outriders arrive in ones and twos. The player learns what a herd costs at their own pace. |
| 5:00 - 12:00 | Day | **On the move.** Bigger herds, half of them walking in columns across the path. Drovers appear and start driving herds at the car. First stampedes. |
| 12:00 - 17:00 | Golden hour, twilight | **The run.** Great herds cross the path in rivers that take 23 seconds to pass (the Crossing). Dust walls lit orange, shadows 30 m long. The most beautiful and the busiest stretch. |
| 17:00 - 27:00 | Blue dusk | **Bedding and torches.** Herds lie down in packed, silent discs, often on the warm dirt of the path. They show as eyeshine in the headlamps. Drovers' flares are visible a kilometre off, and a flare into a bedded herd wakes all of it at once. |
| 27:00 - 30:00 | Falling dark | **Restless.** Every herd is on its feet and facing west. They spook at twice the usual distance. Dry thunder with no rain. |
| 30:00 on | Midnight | **The Pale Bull** comes out of the west with the Night Herd. |

Sound carries the mass more cheaply than polygons: a hoof-thunder loop whose volume and low-pass follow the nearest moving herd, and silence when everything is bedded.

---

## 2. Ground and obstacles

### Shape and surface

- **Flat.** Ask the world area for the terrain height scaled to 0.4 of the Desert's in this biome. If that is not available, the Desert's rolling shape is acceptable as it is.
- **Straw** (the default, already painted: `grass_cover 0.5`): drives exactly as Desert sand does today.
- **Hardpan** (new surface): pans of cracked mud, ellipses 80-200 m long, one every 600-900 m, on or beside the path. Painted by raising the existing `cracks` layer to 1.0 inside the pan and dropping `grass_cover` to 0. On hardpan the car's top speed is ×1.06 and grip ×0.88, so it is the fastest ground in the game and slides go long. Raiders are unaffected. This is where "the highest speeds and the longest drifts" comes from, and it is deliberately also where herds like to stand.
- **Burrow towns** (new, the only thing that slows without a herd): patches 30-50 m across of 14-22 pale mounds, one every 1.5 km or so, never on the path. A mound hit above 15 m/s costs 2 m/s and kicks the yaw by 0.25 rad/s, with no damage. Bikes and their variants that hit one above 18 m/s wipe out. The native raider steering will not avoid them, which makes them a place to lead outriders through.

### What blocks, what breaks

Scatter is a third of the Desert's: 70% of 64 m chunks hold nothing, the rest hold one prop. Everything already has a Plains mesh in `BiomeProps._plains` unless marked new.

| Thing | Mesh | Behaviour | Density |
| --- | --- | --- | --- |
| Granite boulder | `rockA` | Solid | weight 2 |
| Acacia | `deadTree` (canopy tree) | Rooted: resists, bends, uproots, as today | weight 2 |
| Termite mound | `cactus` (termite mound) | **Brittle** (new flag): solid below 10 m/s, above it bursts into clods and costs 3 m/s. Do not reuse the cactus's bend-and-sway; clay does not bend | weight 3 |
| Cattle-truck wreck | `wreck` | Solid | weight 0.6 |
| Straw tufts, pebbles | `shrub`, `pebble` | No collider | as Desert |
| **Kopje** | `rockB` + `spire`, grouped | An island of 5-9 rocks 30-45 m across, every 1.2-2.0 km, within 300 m of the path. Always holds at least two drift gates (gaps of 4.2-10 m). The only cover on the Plains: herds flow round it, and so can the car. 30% have a ruin on them (shack, tyre stack, barrels, scrap) | 12-18 a round |
| **Windpump** (new mesh) | lattice tower 9 m tall with a turning fan, and a round water tank (solid, radius 2.5 m) | A landmark visible from 400 m, one every 2.2-3.0 km beside the path. Marks a herd site. 35% have a repair crate at the tank | 8-11 a round |
| **Fence run** (new mesh) | 16 m sections: four grey posts, three wires | Each section is a breakable, like a scrap barrel: it snaps on touch, costs 1.2 m/s, no damage, and one in ten drops a piece of scrap. Runs are 120-400 m long at any angle, one every 800 m or so. Where a run meets the path it has an 8 m gap that counts as a wide drift gate. Raiders and buffalo break them at no cost | 25-30 runs a round |
| **Mile cairn** (new, tiny) | a knee-high rock stack with a rag pennant | No collider. One every 500 m on alternate sides of the path | 52 |

No pylons, walls or tyre stacks in the open; they stay on ruins and kopjes.

### How the path reads

Two pale wheel ruts with a darker strip of flattened grass between them, 7 m wide, on straw that is otherwise unmarked. It is straighter here than anywhere: straights of 800-1500 m joined by sweepers of at least 350 m radius, so the car can hold top speed on it. Mile cairns and windpumps make it findable from off the path in daylight; at night the cairns' pennants catch the headlamps and each windpump carries one hanging lantern. If the straighter path comes out shorter than 26 km, leave it shorter: the Crossings cost the time back.

### Drift pay on open ground

With so few obstacles there are few drift gates, so the Plains pay for the thing they are for. **Long Slide:** a drift held unbroken for 3 s pays the EXP of a wide drift gate, and the same again for every further second, up to 10 s. It ends when the car straightens or touches anything. A small counter rides next to the speed readout while it runs. Kopje gates and fence gaps pay as gates do today.

---

## 3. Raiders

### Who rides the plains

**The Drovers.** They were stockmen. They still live off the herds, and they have worked out that a thousand tonnes of frightened animal is a better weapon than anything they could build. Their vehicles are lighter and faster than the Desert's because there is nothing here to hit. Paint: **cobalt blue with bone-white horns and canvas**, chosen because blue is the complement of the straw and cannot be mistaken for the brown animals. Bikes carry horn handlebars; the heavy vehicles carry bull bars.

How they use the herds: they do not fight inside them. Drovers stampede a herd at the car and ride its flank to keep it on line. Ropers wait for the car to be slowed and then hold it. Everyone else piles onto whatever the herd has stopped. The ordinary raiders are steered by the native code and will blunder into herds themselves, and that is left in on purpose: a herd is neutral mass, and putting it between the car and the pack is the player's best defence.

Nothing on the Plains outruns the car flat out (33 m/s). Everything catches a car slowed below 27.

### Variants

Baseline for the biome: raider health ×1.3 and damage ×1.15 of the Desert's at the same clock time, on top of the usual growth.

| Id | Base | What changes | Look |
| --- | --- | --- | --- |
| `outrider` | `bike` | speed 24 → 27, accel 16 → 18, hp 8 → 7. Still fragile, still throws pipes | Horn handlebars, a hide cloak streaming behind |
| `buggy` | unchanged | nothing | Blue coat, canvas roof |
| `bullcatcher` | `truck` | speed 13.3 → 15, mass 1.5 → 2.2, front armour 28 → 40, front bonus 16 → 22 | Cattle truck with a welded bull bar and slatted sides |
| `longhorn` | `interceptor` | speed 24.5 → 29, hp 60 → 50, front bonus 14 → 18 | Low and long, a pair of horns 2 m across on the bonnet |
| `bomber` | unchanged | nothing in itself, but any blast stampedes herds within 60 m away from it (section 4) | as Desert |
| `firebike` | unchanged | nothing in itself; its fire on the ground spooks herds like any fire. Half the Desert's head-count | Blue, called Grassburners |
| `drummer` | unchanged | nothing | Blue; the speakers are mounted in a horn frame |
| Scrap Hauler | `hoarder` | When it flees and a herd is within 150 m, it flees through the herd: its target point is the herd's far side | as Desert |
| `strider` | `scarab` | A flock of tall flightless birds. speed 29 → 31, height 1.0 → 1.9. The column snakes ±12 m across its line on a 3 s sine instead of running dead straight, so mowing the whole flock takes steering. Harmless, shoves the car, pays scrap | Grey-pink runners with long necks |
| `stockade` (boss) | `rig` | hp 900 → 1000, speed 15.4 → 17. When its health first drops through 66% and 33% it drops its tailgate: 8 buffalo run out of the trailer and stampede at the car | War Rig hauling a two-deck cattle trailer |
| `herdbull` (boss) | new, section 4 | A lone bull the size of a truck with one attack, the lane charge. It teaches the nemesis's pattern at a tenth of the stakes | section 4 |
| `drover` | new habit, section 4 | Stampedes herds at the car and steers them | Bike with a 3 m goad pole tipped with a burning flare |
| `roper` | new mechanic, section 4 | Ropes the car and holds it back | Bike with a coiled rope; whirls a loop overhead |

Not on the Plains: Bike Carriers and pods, dromedaries, sandworms, scarabs.

### Head-count and the budget

The phone budget is 100 alive. The Plains split it like this:

- **20 are always reserved for buffalo**, and buffalo may use up to 36 when there is room.
- Waves, specials and event packs share the other 80. The wave machine's cap (`FIELD_MAX` today) becomes 80 minus the specials and event raiders alive.
- `field` in the sheet below is what the waves top up to when no herd is near. Parties and packs count against the field: while one is alive the waves send less.

Fewer raiders than the Desert, so each is faster and the herds supply the crowd.

### Wave sheet

`[field, roster]` per minute, in the format of `Spawner.WAVES`.

| Min | Field | Roster (kind, weight) | Also begins |
| --- | --- | --- | --- |
| 0 | 3 | outrider 1 | Grazing bands |
| 1 | 9 | outrider 4, buggy 1 | Outrider party (1:10) |
| 2 | 16 | outrider 3, buggy 2 | Scrap Hauler (1:45) |
| 3 | 22 | outrider 2, buggy 3, bomber 0.5 | Stockade Rig (3:00), Grassburners (3:30) |
| 4 | 28 | outrider 4, buggy 2, bullcatcher 1 | Bullcatchers (4:00), Drovers and the first Drive (4:30) |
| 5 | 26 | buggy 3, bullcatcher 2, bomber 0.5 | Herds start walking |
| 6 | 36 | outrider 5, buggy 1, longhorn 1 | Longhorns, War Drummer, Longhorn packs |
| 7 | 42 | outrider 3, longhorn 2, bomber 0.6 | |
| 8 | 48 | outrider 3, buggy 2, longhorn 1, bomber 0.6 | Strider flocks |
| 9 | 42 | buggy 2, bullcatcher 2, longhorn 2 | Ropers |
| 10 | 52 | outrider 5.5, buggy 2, bomber 0.9 | |
| 11 | 56 | outrider 3, buggy 2, bullcatcher 1, longhorn 1 | |
| 12 | 40 | outrider 3, buggy 2, bomber 0.6 | Herd Bull (as every other boss), the Crossing (12:30) |
| 13 | 46 | outrider 3, longhorn 2, bomber 0.6 | |
| 14 | 52 | outrider 4, buggy 2, bullcatcher 1, bomber 0.7 | |
| 15 | 46 | buggy 2, bullcatcher 2, longhorn 2 | Drovers ride the Crossings |
| 16 | 56 | outrider 5.5, buggy 2, bomber 0.9 | |
| 17 | 58 | outrider 3, buggy 2, longhorn 2, bomber 0.7 | Herds bed down |
| 18 | 52 | buggy 3, bullcatcher 2, longhorn 1, bomber 0.6 | |
| 19 | 60 | outrider 4, buggy 2, bullcatcher 1, longhorn 1 | |
| 20 - 29 | | rows 16-19 repeat | Herds restless from 27:00 |
| 30 on | ×0.6 | rows 16-19 repeat with the field at 0.6 while any Pale Bull is alive, and in full while none is | The Pale Bull (30:00), a harder copy every 4 minutes |

The field dips at 5:00, 9:00, 12:00, 15:00 and 18:00, each time something heavier or stranger arrives. A player who drives past `plains_path` from the Desert enters this sheet at the current clock time, as the plan says.

### Quotas

In the format of `Spawner.QUOTAS`: kind, from, head-count at first, head-count when full, full at, respawn, warning.

| Kind | From | First | Full | Full at | Respawn | Warning |
| --- | --- | --- | --- | --- | --- | --- |
| `firebike` | 3:30 | 1 | 4 | 15:00 | 6 s | none |
| `drover` | 4:30 | 1 | 4 | 15:00 | 14 s | `drover`, first time only |
| `drummer` | 6:00 | 1 | 2 | 15:00 | 20 s | `drummer`, first time only |
| `roper` | 9:00 | 1 | 3 | 18:00 | 16 s | `roper`, first time only |

### Events

| Event | From | Every | What |
| --- | --- | --- | --- |
| Scrap Hauler | 1:45 | 105 s | As Desert, fleeing through herds |
| War party | 1:10 | 70 s | Outriders, `min(12, 4 + minutes)`. Every third from 4:30 is a **Drive**; every third (the other one) from 6:00 is a **Longhorn pack** of 3-6 |
| Drive | 4:30 | as above | Two drovers take station on the nearest herd within 260 m of the car and stampede it. With no herd that near, a band of 16 is brought in with them from 150 m off, ahead and to one side |
| Boss | 3:00 | 165 s | Stockade Rig. From 12:00 it alternates with the Herd Bull |
| Strider flock | 8:00 | 80 s | 14 striders, one more per 40 s, up to 24. Crosses the car's bows as scarabs do |
| The Crossing | 12:30 | 150 s | Section 4. Three in an ordinary round |
| Nemesis | 30:00 | 240 s | Section 5 |

---

## 4. The unique enemies and hazards

### 4.1 Herds of rustback buffalo

The rustback is a wasteland buffalo: longer than a buggy, taller than a truck, and twice a truck's weight.

**The animal** (`buffalo`, a `monster` spec so it is steered from script, like the scarab):

| | |
| --- | --- |
| Size | half-length 1.7 m, half-width 0.8 m, height 2.3 m, radius 1.5 m |
| Mass | 3.0 (a truck is 1.5, a War Rig 4.0) |
| Health | 260, fixed. It does not grow with the clock |
| Speed | grazing 0-1 m/s, walking 6, running 14, stampede 20; accel 9 |
| Attack | none |
| Scrap | 4 |
| Flags | `hit_scale 0.5`, `ram_scale 0.5`, `recycles false`, not fragile |
| Look | Dark umber body, a cream stripe along the spine and a rust-red shag over the hump, short pale horns. Seen from the chase camera it is a dark lozenge with a light stripe on gold ground: the highest contrast on screen |

One animal in eight is a **`bull`**: 1.25 times the size, mass 4.0, health 420, with a wide white horn sweep that reads from above. Bulls run at the front of a stampede and are the ones that gore (below).

**Herd sizes**

| Size | Animals | When |
| --- | --- | --- |
| Band | 10-16 | From 0:00. The only size before 5:00 |
| Herd | 28-90 | From 5:00 |
| Great herd | 160-240 | Only as the Crossing |

**Where they are.** Herds are part of the world, not spawned in a ring. The round lays out one **herd site** every 900-1500 m of path (about 22 a round), each within 250 m of the path, 40% of them straddling it, biased towards hardpan and windpumps. A site is dormant and free until the car is within 320 m of it; at most two herds are awake at once, the nearest two. The clock decides what an awakened herd is doing (the table in section 1), and how big it is. The first site of every round is fixed: a band of 12 standing 30 m to the side of the path, 600 m from the gate, so the first herd a new driver meets can be passed, clipped or hit on purpose with nothing chasing.

**Herd states**

```
GRAZE --spooked--> ALERT (2 s) --> STAMPEDE --14-20 s, or 400 m--> WALK (6 s) --> GRAZE
WALK  --spooked--> ALERT ...
BED   --spooked--> RISE (1.2 s) --> STAMPEDE          (17:00 to 27:00)
any   --lost 40% of its animals in 10 s--> SCATTER (8 s) --> gone
part of any herd, around a slowed car: BUNCH (below)
```

| State | Formation | Speed |
| --- | --- | --- |
| GRAZE | A loose disc, radius `2.6 × sqrt(n)` m (21 m for 64), animals facing every way | 0-1 m/s |
| WALK | A column five abreast with 5 m gaps, on a fixed heading, usually across the path | 6 m/s |
| BED | A packed disc, radius `1.9 × sqrt(n)` m, animals lying down and half as tall | 0 |
| STAMPEDE | A block `clamp(round(sqrt(2.2 n)), 6, 16)` abreast, 3.6 m between animals across and 4.2 m along. 30 animals are 8 abreast and 4 deep (29 m wide); 90 are 14 abreast and 7 deep (50 m wide). Bulls in the front rank | 20 m/s |
| SCATTER | None: every animal on its own heading within 60° of away from the car | 22 m/s |

A herd is one object with a centre, a heading and a list of **slots** (one per animal: an offset in the formation, health, alive or dead). Each animal steers for its own slot. That is the whole of the flocking, and it is what makes the rest cheap.

**What spooks a herd, and which way it runs**

| Cause | Reach | It runs |
| --- | --- | --- |
| Any blast (bomber, mine, grenade, rocket, shell) or fire on the ground | 60 m | Directly away from it |
| Nitro igniting | 35 m | Away from the car |
| The car hitting an animal at 12 m/s closing or more | whole herd | The way the car was travelling |
| Bullets, saws, flame or coil arcs hurting an animal | whole herd | Away from the car |
| Tyre smoke on a fifth of its animals | whole herd | Away from the middle of the smoke |
| A drover's flare | whole herd | Away from the flare, which the drover places so that is towards the car |

From 27:00 every reach doubles. A stampede holds its heading unless turned by smoke or goaded by a drover.

**The telegraph.** A stampede is announced three ways, and they are the same for every cause:

1. **ALERT, 2 seconds.** Heads come up, a bellow, a ring of dust bursts from under the herd. Nothing moves yet.
2. **The lane.** A streak on the ground ahead of the front, as wide as the front and 80 m long, drawn as flattened grass with chevrons sliding the way the herd is going. It is one mesh per herd. It appears in ALERT and stays for the whole run, turning as the herd turns.
3. **The HUD.** A `stampede` marker (a horned head) on the screen edge with its distance, like today's threat boxes, whenever a lane will cross within 30 m of where the car will be in the next 6 seconds. With it, a ground rumble (camera shake 0.05 rising to 0.2 as it closes) and the hoof thunder.

A dust wall stands behind every running herd, so it is visible from further than the animals are.

**What a collision costs.** The native collision already takes speed off the car when it touches something heavy: up to 6.8 m/s along the line of contact for a 3.0-mass animal. `plains.gd` adds to that from the player-hit callback, which reports the closing speed `c`. With `f` the cosine between the car's direction of travel and the direction to the animal:

```
head_on = smoothstep(0.55, 0.9, f) × clamp((c − 10) / 15, 0, 1)
car speed ×= lerp(1.0, KEEP, head_on)          KEEP = 0.55
```

It is the direction of travel that counts, not where the nose points, so sliding broadside into a herd is still head-on.

| Hit | What happens |
| --- | --- |
| **Head-on, standing herd, 33 m/s** | 33 → 14 m/s on the first animal, → 9 on the second rank, → 6 on the third. Half a second from top speed to walking pace. About 5 health at minute 0 (the car has 100), rising with the clock as all ramming does |
| **Head-on into a stampede coming the other way** | Closing at 53 m/s. The car is stopped on the first animal and then carried backwards with the herd at 5-10 m/s. About 9 health. The worst thing that can happen short of the nemesis |
| **Glancing** (`f` below 0.55: the animal is off to the side of where the car is going) | The native shove only: 2-4 m/s of forward speed and a kick of yaw. Clipping the corner of a herd in a drift is survivable and is meant to be |
| **Running with it** (same heading as a stampede, inside it) | Closing speed is near zero, so nothing. The car is safe from raiders in there, capped at the herd's 20 m/s, with no room to drift and tyres going cold. A moving shelter with a price |
| **Slow** (`c` below 10) | A nudge. The animal barely moves; the car stops |

**Bunching: how a slowed car gets swarmed.** When the car has touched a buffalo and is under 12 m/s with six or more animals within 14 m, the ten nearest go to BUNCH: they turn inward and walk at 3 m/s until they stand shoulder to shoulder 2.2 m from the car, the way musk oxen ring a calf. They do not attack. They are a wall of three-tonne bodies the car cannot shove at that speed, and it lasts until the car is above 14 m/s or the animals are driven off. Any bull in the ring **gores**: a head toss with its horns flashing white for 0.7 s, then 6 damage and a 4 m/s shove sideways, once every 3 s per bull. Meanwhile every raider on the field converges on a car that is not moving. That is the real danger, and it is why a head-on hit is a mistake that can end a run at any minute of the clock.

A bedded herd is already packed at bunching distance, so hitting one at dusk is a head-on stop and a bunch in the same second.

**How the player answers it**

| Tool | Effect |
| --- | --- |
| **Smoke turns a herd.** | A buffalo samples the smoke 2 m ahead of its nose five times a second. Above the density that blinds a raider (0.2) it **shies**: it veers away from the thicker side for 1.5 s. While a quarter of the front rank is shying, the herd's heading swings away from the smoke at up to 0.5 rad/s. One drift across the front of a stampede, 50 m or more ahead of it (the outer half of the lane), turns it 45-90° within 3 seconds, and it then runs along the smoke line. This is the thing to learn on the Plains |
| **Smoke clears a bunch.** | Bunching animals that take smoke back off 8 m within a second and stay off for 3 s. A burnout or a donut in the middle of a bunch opens the ring. The car makes smoke from wheelspin at a standstill already |
| **Smoke kills, slowly.** | Base smoke does 20 a second; an animal has 260. Killing a herd is possible for a strong build and rarely worth 4 scrap a head. A herd that loses 40% of its animals inside 10 seconds breaks and SCATTERs, which removes the wall and leaves fast single animals going every way for 8 seconds |
| Back Dash | Knocks the animals behind the car back about 9 m/s and opens a gap in a bunch. The first thing to reach for when pinned |
| Nitro | Spooks the herd (35 m) and has the thrust to push out of a bunch. Igniting it while facing a herd stampedes it away from you; igniting it inside a bunch gets you out and sets the herd running |
| Ram Plow | `KEEP` rises from 0.55 to 0.7 at tiers 1-3 and 0.8 at tiers 4-6. Juggernaut: 0.9, and its shockwave staggers animals within its radius for 1.2 s, which punches a hole. The plow is the Plains' comfort pick and still does not make head-ons free |
| Mines, grenades, rockets | Stampede the herd away from the blast. Dropping a mine behind the car as it passes a grazing herd sends the herd into whatever is following |
| Frost smoke | Slows and then freezes animals in place. A frozen rank is a wall for the animals behind it: the stampede piles up and stops for as long as the freeze lasts |
| Oil | Animals on oil slide and fall for 1.5 s. A slick across a lane trips the front rank and the rest split round it |
| Capture Net | Holds one animal. Almost useless against a herd, and meant to be |
| Ember and Flamethrower | Fire on the ground spooks herds like any fire. There is no spreading grass fire: it would turn the player's own Ember build into a hazard they cannot predict, and it is a second simulation the budget does not have |

**Herds and raiders**

- A running buffalo **tramples** raiders it touches, once per 0.6 s per raider. Bikes of every kind (outriders, drovers, ropers, Grassburners) are killed outright and their riders thrown. Buggies lose 60% of their full health, longhorns 35%, bullcatchers 10% and a shove. Bosses lose 2% and plough through. Trample kills pay full scrap and EXP whoever started the stampede.
- Standing and walking animals simply block raiders, by the collision the game already has.
- Raiders steered by the native code do not avoid herds. Drovers and ropers, steered from script, keep 8 m off them.
- The Stockade Rig carries its own (section 3). Drovers aim them (4.2).

So the same herd is the thing that stops the car and the best weapon on the map, and which one it is depends on who is upwind with the smoke.

**Making 30 real animals feel like 200.** Only the animals near the car are real enemies. The rest of the herd are **ranks**: instances in the same MultiMesh, placed straight from the slot formation, with no steering, no collision and no entry in the enemy list.

- The 36 slots nearest the point half a second ahead of the car are real (20 when the field is full). A slot is promoted when it is within 70 m and demoted when it is beyond 85 m, back on its slot and no longer among the nearest. Promotion puts a real enemy at the same transform with the same gallop phase and the slot's stored health, so nothing pops.
- The car can never reach a rank. If it is inside a herd's outline with fewer than three real animals within 6 m, promote the nearest at once, over the cap.
- Raiders inside the rank part of a herd are handled statistically, four times a second: they are held to the herd's speed plus 4 m/s, and in a stampede they take the trample above.
- One animal is one instance of about 180 triangles. Legs gallop in the vertex shader from a per-instance phase; there are no separate leg instances as the camel has. 240 animals are 43,000 triangles and one draw call.
- Dust: at most six animals on the herd's edges emit real dust puffs (4 a second each). The dust wall is one unshaded mesh per herd, 1.2 times the front's width and 9 m tall, tinted by `look_unlit_tint` and the biome's `dust_tint`.
- At night every animal within 45 m of the car, or inside its headlamp cone out to 90 m, shows **eyeshine**: two pale green dots from the existing lamp-glow shader. A bedded herd in the dark is first seen as forty pairs of eyes.

**The Crossing** (from 12:30, every 150 s). A great herd of 160-240 crosses the path ahead as a river: 8 abreast (34 m wide), about 320 m long, at a run of 14 m/s, within 25° of square to the direction of travel. It is placed so that its head reaches the path 350 m ahead of the car. A `crossing` marker and the rumble give 7 seconds' warning, and the dust wall and the lane across the path are visible well before the animals are. It takes 23 seconds to pass a point.

A Crossing is committed: it does not spook, turn or bunch as a whole. The ways past it:

| Way | Cost |
| --- | --- |
| Wait | 23 seconds standing still with the field closing in |
| Round the tail | A detour of 150-300 m against the flow. The safe choice |
| Round the head | A race: possible on nitro if started early, a head-on if misjudged |
| **Thread it** | The river runs in pods with two or three breaks of 10-14 m between them. Drifting through a break, angled with the flow, pays twice a drift gate |
| **Cut it** | Run alongside the river, with the flow, drifting smoke into its flank. The animals that take smoke shy out of line and a hole about 12 m wide opens for as long as the smoke hangs. Turn back through your own smoke |
| Run with it | Join the river and be carried sideways off the path at 14 m/s, safe, until it thins out |

A Crossing cuts the raiders off as well. One that passes between the car and the pack is 23 seconds of peace, and a player who learns to time their run to put it there has understood the biome. From 15:00 four drovers ride its flanks and throw flares at the car as Grassburners throw molotovs.

**The Herd Bull** (`herdbull`, every other boss from 12:00). A lone bull as big as a truck: half-length 2.8 m, mass 6, health 1100 before the clock's scaling, scrap 40. One attack, the nemesis's Charge at teaching strength: it stops and paws for 1.8 s while a lane 6 m wide and 90 m long is drawn through the car (fixed for the last 0.6 s), charges it at 34 m/s for 22 damage and a throw, then stands blown for 3 s with its flank open. Smoke, weapons and ramming all hurt it normally. It spooks every herd within 60 m when it bellows at the start of each charge.

### 4.2 Drovers

`drover`: a bike steered from script. Health 14, speed 28, accel 18, scrap 3, fragile. The flare on its goad pole is a lit point of orange at any hour, which is how it is picked out at a distance.

```
SEEK --on station--> LIGHT (1.0 s) --flare lands--> ESCORT --herd has passed the car, or is gone--> SEEK
SEEK --no herd within 260 m of the car--> HARRY
```

- **SEEK**: rides to the far side of the nearest herd from the car, 12 m outside its edge.
- **LIGHT**: raises the pole for a second and lobs the flare into the herd's far edge. The flare is the molotov that exists today (same arc, same fire on the ground for 3.6 s). The fire spooks the herd away from it, which is towards the car.
- **ESCORT**: rides the stampede's outer flank 8 m off. Every 2.5 s it goads: the herd's heading turns by up to 0.3 rad towards where the car will be when the herd arrives (looking no more than 4 s ahead). Two drovers on one herd goad alternately; more than two add nothing. This is the only way a stampede ever follows the car.
- **HARRY**: with no herd to drive, it behaves as a Grassburner and throws its flares at the car.

Answers: a drover blinded by smoke cannot light or goad, so the herd runs straight. Kill the drovers and the stampede is just a stampede, and it is running at the raiders behind them if you turn it. Drovers ride outside the herd and so are exposed to everything.

### 4.3 Ropers

`roper`: a bike steered from script. Health 12, speed 28, accel 18, scrap 3, fragile. It cannot catch a car at top speed. It catches one that is drifting, or one a herd has just stopped.

```
CLOSE --9-12 m abeam, clear view--> WHIRL (0.9 s) --throws--> TETHERED (5 s) --rope lost--> CLOSE (4 s cooldown)
                                                   --misses--> CLOSE
```

- **WHIRL**: a loop spins over the rider's head, drawn as a pale ring 1.5 m across, with a rising whirr. It needs a clear view inside 14 m. Smoke on the line to the car (the same obscuration test the pipe throwers use) makes the throw miss.
- **TETHERED**: a rope up to 12 m long, drawn as a thick tan ribbon. The roper sits back and brakes. While the rope is taut the car is pulled towards the roper at 9 m/s², which in practice holds it to about 60% of its top speed and drags its tail round. Two ropes can be on the car at once, never three.
- What a tethered car is worth to everything else is the point. Ropers arrive at 9:00, as the herds get big.

Breaking a rope:

| How | Result |
| --- | --- |
| **Whip it.** Hold a yaw rate above 1.6 rad/s for half a second with the rope taut (any committed drift) | The roper is swung off its line and becomes a flail on the end of the rope for up to 1.5 s, at up to 30 m/s across the ground. Whatever it hits takes a bike-killing blow. Then the rope parts and the roper is wrecked, for double scrap |
| Smoke the roper | It lets go. Drifting makes smoke, so the whip and the smoke usually arrive together |
| Kill the roper | Rope gone |
| Saw Blades touch the rope, or 0.5 s of Flamethrower on it | Rope cut |
| Back Dash with the rope taut | Yanks the rider off. Kills it |
| Pass 38 m/s on nitro | Snaps the rope and throws the rider |

A roped car inside a bunch is the worst case the biome can build, and a burnout answers both halves of it at once.

---

## 5. The nemesis: the Pale Bull

**What it is.** A rustback bull the size of a house, bone white. The keepers call it Old Salt and will not say who named it. It has been shot at for longer than anyone at the outposts has been alive: its hump carries a thicket of broken harpoons and goad poles with raiders' pennants still on them, and it drags two lengths of snapped chain. Its horn tips are wrapped in tar rags that burn.

**Look, for the dark.** Body 9.5 m long and 5.2 m at the shoulder (half-length 4.6, half-width 1.9, mass 14). The hide is self-lit at about 35%, so it is a pale shape in near black without lighting anything else. Two orange horn fires (lamp glows, 1.2 m across) mark which way it faces. Every hoofbeat throws a ring of pale dust.

It brings the **Night Herd**: 30 `nightbull` (the `bull` in black, health 420, with ember-red eye glows that are always on). There is only ever one Night Herd, however many Pale Bulls are alive. From 30:00 the raider field drops to 0.6 and ordinary herds are held to 16 real animals to make room.

**Health.** Eight times a Stockade Rig's at the same clock time (roughly 75,000 at 30:00 before the biome baseline). Damage arriving within 60° of its facing is cut to a tenth: the plate of horn across its skull is, properly, called the boss. It cannot be blinded, slowed, netted or shoved. Smoke hurts it at the normal rate, except during a Charge.

### Patterns

```
STALK (4 s) --> LINE UP (1.6 s) --> CHARGE (up to 3.7 s) --> SKID (2.4 s) --> STALK
every third cycle, CALL (1.5 s) replaces STALK
STALK or SKID, car within 13 m and under 10 m/s --> STOMP (0.9 s)
```

| Pattern | What it does | Telegraph |
| --- | --- | --- |
| **STALK** | Trots at 16 m/s, holding 60-90 m from the car, ahead and to one side. The Night Herd flows round it | The horn fires |
| **LINE UP** | Stops and paws. A lane 9 m wide and 170 m long is drawn from the bull through the car, with a **stop ring** 9 m in radius at its far end. The lane follows the car's lead position for the first 1.1 s and is fixed for the last 0.5 s, which is the time there is to get out of it | The lane, in the same ring-and-closing-ring language as the worm and the shells: chevrons run down it and close on the bull as the time runs out. A rising bellow |
| **CHARGE** | Runs the lane at 46 m/s, faster than the car on nitro. A hit is 40 damage, a 16 m/s throw sideways with a spin, and a dead stop, with the Night Herd arriving to bunch. It kills raiders and scatters buffalo in the lane | It is the lane |
| **SKID** | Slides to a halt in the stop ring and takes 2.4 s to turn round, flank and rear open, standing in whatever is on the ground there | Dust, and the horn fires swinging round |
| **CALL** | Bellows. A white ring spreads from it to 120 m. The Night Herd re-forms as a crescent 70 m wide across the car's heading, 60 m ahead, and stampedes at the car at 18 m/s. Every ordinary herd within 300 m stampedes at the car. For 6 s the Night Herd's eyes burn white and it ignores smoke | The ring, and the eyes |
| **STOMP** | Rears and comes down: 30 damage and a throw to anything inside 12 m | A ring 12 m in radius with a second closing on it over 0.9 s |

Second of eight, so it has three attacks, one telegraph vocabulary and no projectiles. Its difficulty is one idea: a pattern that must be read from the ground (the lane) while something else (the crescent) takes away the room to dodge into.

### Why it is nearly unbeatable

- The Charge cannot be outrun, only left. Getting 5.4 m sideways in the half second after the lane fixes needs the car to be already sliding across it. Driving straight is death; drifting is the only footing.
- It can be hurt only in the SKID, about 2.4 s in every 11, and only from the side or behind.
- A round's build with no chassis tiers and no Knowledge, played perfectly, needs about seven minutes of those windows. The second bull arrives at four.
- Every mistake costs 40 health, and the Night Herd turns a stopped car into a bunched one.

### How each copy is harder

`n` is 1 for the bull at 30:00, 2 at 34:00, and so on. Earlier ones stay if alive.

| | n = 1 | n = 2 | n = 3 | n = 4 | n ≥ 5 |
| --- | --- | --- | --- | --- | --- |
| Health | ×1.0 | ×1.35 | ×1.7 | ×2.05 | +0.35 each |
| LINE UP | 1.6 s | 1.45 s | 1.3 s | 1.15 s | 1.0 s |
| Charge speed | 46 m/s | 48 | 50 | 52 | 54 |
| New | | Bulls charge in pairs: the second lines up 0.8 s after the first, at 60-110° to its lane, so the lanes make an X | One bull is always Calling while the others charge. There is no quiet moment again | Each charge is double: a 1.2 s skid, a 1.0 s line-up and a second charge. Only the second skid is a full window | |

### How a maxed build with deep Knowledge wins

1. **Smoke the stop ring before it gets there.** The ring is on the ground 5.3 s before the bull stops in it. Leave the lane by drifting, carry the drift on round through the ring, and the bull skids to a halt in the thickest smoke the car can make and stands in it for 2.4 s. Tyre Heat tiers decide how much smoke that is. Top Speed and Nitro tiers decide whether there is time to get there and lay it twice. Max Health decides how many mistakes the fight allows. With the chassis maxed and about twenty Knowledge tiers the first bull should die in about three and a half minutes, just inside the clock.
2. **Mines and oil in the ring.** Mines go off under its belly, which is not armoured. Oil stretches the SKID from 2.4 to 3.6 s; Frost adds 30%.
3. **Turn a herd into it.** Every ordinary buffalo that runs into its flank during a SKID does 0.4% of its health. A 30-head stampede turned with smoke at the right moment is 12%. The Night Herd can be turned too, except in the 6 s after a Call.
4. **Cross the lanes.** From the second copy on, a charging bull that hits another bull stuns both for 4 s, flanks open, and costs each 12% of its health. Standing where two lanes cross and leaving at the last moment is the way to fight three of them, and the only one.

Killing a Pale Bull pays what the plan says (a scrap jackpot at once, bonus points at the next outpost) and unlocks `rainforest_path` and `rainforest_rail` as places to start.

---

## 6. The railway here

This is the **stock line**, built to carry cattle east.

- **The line** runs straighter than the path, on an embankment 1.2 m high: the only raised thing on the Plains and visible from far off. A line of telegraph poles (the `pylon` prop) follows it every 60 m, so it can be followed at night. By rail the biome is about 3 km shorter than by path.
- **Herds keep off it.** No herd site lies within 150 m of the line. Herds cross only at **stock crossings**, one every 3 km or so, where the embankment drops to ground level for 40 m and a walking column passes over from 5:00 on. So the path is the herd road and the railway is the train road, and the choice between them at the junction is a choice of danger.
- **The junction depot** (3-6 km in) is an empty stockyard with a water tower: pens of fence sections, a loading ramp, nothing in them.
- **Depots are stockyards.** The hoard sits inside the pens, which are fence sections and break as fences do. One depot in three has a band of 10 buffalo shut in a pen: breaking the fence lets them out, running away from the car.
- **The War Train** carries one extra wagon here, a **stock car**: a slatted cattle wagon whose weak band, when it breaks, spills 8 buffalo out of both sides in a stampede instead of throwing off a crew.
- **Herds stop trains.** A War Train that meets buffalo on the line ploughs through them with its cowcatcher, killing them, but brakes to 12 m/s for 6 s to do it. A herd turned onto the track ahead of the train is the best opening there is to ram its weak bands. This only happens near stock crossings or when the player brings a herd to the line.
- Nothing else about the train changes. Its gun, its crew and their blindness in smoke are as in the Desert.

---

## 7. The two outposts

Both stand on the line where the sand ends and the grass starts, about 4 km apart, with their doors facing east into the Plains.

The fifteen keepers and garages were edited as one set after the briefs were written; `design/CAST.md` has the whole cast and says how each differs from the ones most like it. Notes below in the form "(Cast: ...)" say what this pair must not share with the others.

### `plains_path`: Dray's Barn

**The garage.** A hay barn. A tall gambrel roof on grey, weathered posts, planked walls with gaps between the boards, so the morning comes in as thirty thin blades of light with dust turning in them. The car sits on a worn timber threshing floor in the middle; round it the floor is packed earth and loose straw. Overhead a hay loft with a block and tackle, which is what lifts the weapons off the car when the payout is taken. On the walls: branding irons in a row (one hook empty), coils of fence wire, two saddles nobody has used, a cattle crush pushed into a corner and used as a workbench, an anvil. A horned skull the width of the car hangs over the door. Against the north wall, the one thing no other garage has: a long plank table laid for one, with a bench, a bread crock, a ham under a cloth and a black range with a stockpot on it. Three oil lamps made from preserving jars, lit only after dusk.

Materials: silvered wood, rust, rope, straw. Colour: honey and grey, with the gold of the grass outside as the brightest thing in the frame.

Through the double doors: the path running out as two pale ruts, a fence line going with it for a way and then giving up, a windpump turning, and far out a herd, small and dark. After dusk, the jar lamps and a blue field with eyes in it.

**The keeper: Hester Dray**, 67, the last rancher. Everyone calls her Ma Dray and she has stopped objecting.

- **Look.** Short, broad and heavy, brown as a saddle, with deep lines that all run the way a squint into wind runs and very pale blue eyes, both good. A wide straw hat, never off, with a horn-tip toggle on its cord, and a grey plait as thick as a rope down her back. A canvas coat mended in three colours of thread over an apron with flour on it. Her hands are too big for her, the knuckles swollen, and the left one has no third or fourth finger: a rope took them, or a gate, or a horn, and she tells it differently every time. She is usually doing something with them, splicing or kneading.
- **Temperament.** Warm, loud, bossy and tactile. She laughs with her whole chest and she handles drivers the way she handled stock: turns their face to the light, looks at their eyes and their teeth, and feeds them. She has seen a great many drivers and liked most of them.
- **How she stands to the drivers.** Husbandry. A driver is a calf that has come in thin: to be fed, looked over, rested and turned out again. She does not count them, number them or ask them to come back. She has an opinion of the keeper before her, and says so: Tally at the Pump sends them out thin and full of numbers.
- **How she talks.** Slowly and at length, in plain words, nearly always about animals or weather when she means people. She calls every driver "calf". She never says a number if she can help it: "a good few", "more than I'd want", "a while back". Half of what she says is an order to eat.
- **What she wants.** Her herd back, which she knows she will not get: the Drovers took it and put their mark over hers. From the driver she wants two things she can have at her own table: that they eat before they go, and that they leave Old Salt alone. She will not hear a word against the Pale Bull and does not want it killed, and says so to the drivers who have just killed it.
- **Portrait.** Three-quarter view from slightly below, the hat brim cutting a hard shadow across the top of her face, out of which the pale eyes look. Lit from one side by a blade of barn light, warm, with straw dust in the air behind her. Loose, thick paint on the coat and hat, tighter on the face and the hands, which are in the frame at the bottom, working at a splice, the left one plainly two fingers short. Palette of ochres, straw and greys with one cold note, the eyes. Her mouth is open: she is laughing, or about to tell someone to sit down.
- **Conversation queue (twelve), in outline:** sit down and eat; the herds and how to pass them; smoke and why buffalo hate it; the brand and the empty hook; the Drovers, whom she knew as children; the windpumps; the hand (three versions, three visits apart); Old Salt; Tally at the Pump and her numbers; the drivers she remembers, by what they would and would not eat; the range, and who she used to cook for; what she thinks is east.

Sample lines:

> *(first visit by a new driver)* "Sit down, calf. Eat that. That's sand in your teeth, that's the desert, that'll wash out. Out there it's grass. The grass is harder."

> *(queue, early)* "A herd is weather. You don't drive at weather. You go round it, or you go the way it's going, or you get a fire lit and you send it somewhere else."

> *(arrived nearly dead)* "I've cut calves out of wire in better shape than this. No, don't tell me. I can see what it was. It had horns."

> *(after a Pale Bull was killed)* "You've been at Old Salt. I can smell him on the car. Eat your supper. I'm not speaking to you till you've eaten, and not a great deal after."

(Cast: no blind or white eye, which is Tally's alone at `desert_path`; no counting; she is the cast's only cook and its loudest laugh. Where Tally instructs, Ma Dray feeds.)

### `plains_rail`: Longwire Halt

**The garage.** A locomotive roundhouse. Soot-black brick, riveted iron trusses, a ring of sooty skylights that let down a cold, even, grey-blue light. The car sits on the **turntable**, a steel bridge over a circular pit, where an engine would. This is the only turntable in the fifteen garages, and the only roundhouse. Rails run off it like spokes to arched doors, all bricked up but one. On the next road stands a dead shunting engine with its smokebox open, which donates parts. Oil cans in a rack by size. A travelling crane on the trusses lifts the weapons off.

Against the wall by the open arch is the telegraph office, which is a desk: a brass key and sounder on green baize, a tall stool, a message pad, and one yellow oil lamp, the only warm colour in the room. The sounder clicks now and then by itself. Above the desk, running a third of the way round the wall, is **the wire wall**: a row of iron spikes, one for each station down the line, each with a painted name board over it and a sheaf of message forms impaled on it. The sheaves get thinner along the row. The last spike has a call sign painted over it, two letters, EB, and no station name. From the desk a single wire goes up to an insulator in the arch and away east along the poles.

Materials: brick, cast iron, brass, paper. Colour: slate and soot, the cream of the message forms, and the one yellow lamp.

Through the one open arch: the rails running dead straight east to a vanishing point, the telegraph poles shrinking with them, a water tower, the embankment lifting the line just clear of the grass, heat shimmer. After dusk, the wire humming, and sometimes a headlamp a very long way off.

**The keeper: Pip** (Philip Okafor), 16, telegraph boy. He was the operator's apprentice, and then the operator stopped coming in.

- **Look.** Small, thin, quick, very dark, and plainly a boy. A stationmaster's coat two sizes too big with its brass buttons polished, sleeves rolled four times. A peaked cap pushed back because it comes down over his eyes otherwise. A pencil on a string round his neck, ink on his fingers to the second knuckle. He holds the message pad against his chest like a shield.
- **Temperament.** Nervous, exact, earnest. He is frightened most of the time and deals with it by writing things down. Under that he is braver than he knows: he is sixteen and keeping a wire open alone.
- **How he stands to the drivers.** He reports them. A car is traffic on his line, so he classes it ("unscheduled, one, eastbound"), logs its condition and wires it ahead as he would a train. He does not number drivers and does not count them. What happens to a driver after the wire has been sent is, he tells himself, the next station's business.
- **How he talks.** Fast, in the clipped style of telegrams, and when he is tired the word "stop" gets into his speech and he has to apologise for it. When he has written something down he says "Logged." He talks about the War Train as a service that is running badly.
- **What he wants.** To know who is at the end of the wire. Every message he sends east is acknowledged, promptly and correctly, from a station signing EB that is on no list he has. He has asked it who it is and it has acknowledged the question. He would like to go and look, and cannot leave the key. (For dialogue writers: EB is End of Block, the cabin at `hell_rail`, and the hand on the bell is Shunt's. Pip never learns this in so many words.)
- **Portrait.** Straight on, a little too close, as if he has stepped up to the car window. Cool overhead light flattening his face under the cap, and the yellow desk lamp from low on one side warming his chin, the pad and the brass buttons. Wide eyes, mouth open in the middle of a word. The message pad and the ink-stained fingers along the bottom of the frame. Thin, quick, scratchy brushwork, with the brass buttons the only thing painted thickly. Palette of slate blue and black with lamp yellow. He is the only child in the cast and should read as one in a thumbnail: the cap and the coat are wearing him.
- **Conversation queue (eight), in outline:** what "unscheduled" means and why he logs it; the wire wall and the last spike; the War Train's lateness; the operator who stopped coming in; herds on the line and the stock crossings; the key that clicks by itself; the others down the wire, who send things that are not railway business (the Cutting Shed's remarks, the Tapping Floor's bets) and which he relays anyway; what he would pack.

Sample lines:

> *(first visit by a new driver)* "Unscheduled, one, eastbound, off the sand. One headlamp, brakes not worth the name. Logged. Welcome to Longwire Halt. I've wired you ahead. Somebody acknowledged. Somebody always does."

> *(queue, early)* "The Train is running, stop. It slows for cattle on the line, stop. That is your chance, stop. Sorry. I do that when I've been on the key all night. Cattle on the line. That's your chance."

> *(arrived after midnight)* "I'd closed the book. I'd ruled the line under the day and sent Good Night down the wire. I'll have to... no. No, new page. One, arrived, late, alive, and I am glad of it. Logged."

(Cast: the seven railway keepers each have a different trade. Pip's is the telegraph, and his wire is what joins them. He is not a signalman, he does not talk in minutes and intervals, which is Sema's habit at `rainforest_rail`, and no signal lamps light this room.)

### How the two differ

| | Dray's Barn | Longwire Halt |
| --- | --- | --- |
| Building | Timber, earth, straw | Brick, iron, brass, paper |
| Light | Warm blades through gaps | Cold, even, from above, with one yellow lamp |
| The car stands on | A threshing floor | A turntable over a pit |
| Keeper | Old, heavy, loud, warm | A boy, quick, anxious, exact |
| Speaks in | Animals and weather | Telegrams |
| Does with a driver | Feeds them | Reports them down the wire |
| Calls the driver | "calf" | "unscheduled" |

---

## 8. Build notes

### Reuse and new, cheapest first

1. **Wave sheet, quotas, event timings.** Data in the shape `Spawner` already reads.
2. **Number-only variants**: `outrider`, `bullcatcher`, `longhorn`, `stockade`'s stats. New specs on existing kinds, as `firebike` is on `bike`, plus coats and small model changes (horns, bull bars, the trailer).
3. **Strider flock.** The scarab with a new model and a sine added to its heading.
4. **Scenery.** The Plains meshes exist. New meshes: windpump and tank, fence section, mile cairn, burrow mound. New behaviours: the brittle flag for termite mounds, fence sections as breakables.
5. **The buffalo, real animals only.** A new `monster` spec, steered from script towards a slot; the herd object and its states; spooking; shying from smoke; the head-on bleed in the player-hit callback; bunching and goring. This is the heart of the biome and is shippable by itself with herds capped at 36. Build it before anything below.
6. **Stampede telegraph**: the lane mesh, the dust wall, the HUD marker, the rumble, the hoof-thunder loop.
7. **Trample**, and the Stockade Rig's tailgate.
8. **Drovers.** A script-steered bike, reusing the molotov and its fire.
9. **Ranks**: promotion and demotion, the shared MultiMesh with the gallop in the vertex shader, the statistical handling of raiders inside ranks, eyeshine. This is what makes herds of 60-240 and the Crossing possible.
10. **The Crossing**, and herd sites laid out along the path.
11. **Herd Bull**: the lane charge. Build the lane telegraph here so the nemesis reuses it.
12. **Ropers**: the rope, the pull on the car, the whip.
13. **The Pale Bull** and the Night Herd, and its copies.
14. **Railway**: stockyard depots, penned bands, the stock car, trains braking for herds.
15. **Hardpan, burrow towns, Long Slide.** Last because each needs a hook into the car or the run that does not exist yet.

### What I need from shared systems

**World and route**

- Per-biome scatter: density, the prop table, and placed features (kopjes, windpumps, fence runs, burrow towns, hardpan pans), with a `surface_at(x, z)` query that answers straw, hardpan or burrow town.
- Terrain height scaled per biome (0.4 here), if it can be done without the native code.
- A straighter path in this biome (sweepers of 350 m radius or more).
- The path and the railway as polylines that `plains.gd` can sample by distance along them, to lay out herd sites, Crossings and stock crossings. `Route` has `nearest_path_point` and `travel_heading_at` today and nothing that walks the path.
- A breakable prop that is not a barrel (fence sections), and a brittle flag on a rooted prop (termite mounds).
- The railway embankment, stock crossings, and a stockyard variant of the depot with pens.

**Biome framework**

- The wave sheet, quotas and events read from the `Biome`, including events the Desert does not have (Drive, flock, Crossing).
- A total alive cap of 100 with a reserve the biome can hold back for its own creatures (20 here), and `FIELD_MAX` derived from it.
- Variant registration: an id, a base kind, the changed numbers and a coat.
- Hooks on `Biome`, called from the existing places: `steer(enemy, ...)` for kinds the biome owns (from `_steer_monster_trampoline`), `update(dt, ...)`, the three render calls that `MonsterSystem` gets, `on_player_hit(enemy, damage, closing_speed, plow_hit)` (from `_hurt_player`), `on_blast(x, z, radius)`, `on_nitro(x, z)` and `on_enemy_killed`.
- A way to spawn a kind with its own health scale, since buffalo do not grow with the clock.
- The nemesis schedule calling `spawn_nemesis(copy_index)` on the biome, and a field multiplier the biome can set while one is alive.

**HUD and audio**

- Threat markers for `stampede`, `crossing`, `drover`, `roper`, `flock`, `herdbull` and the nemesis in `threat_art.gd`. Today's `herd` marker is a camel.
- The Long Slide counter beside the speed readout.
- A hoof-thunder loop and a bellow in `game_audio.gd`.

**Car and run**

- A multiplier on top speed and on grip that something outside the car can set each frame (hardpan), and an external force on the car (the rope). The head-on bleed and the burrow jolt write `vx`, `vz` and `yaw_rate` directly and need nothing new.
- A drift-held duration, or the signal to compute it, for Long Slide. `main.gd` has `_last_tail_drifting`.

**Train**

- Wagon types a biome can add (the stock car), and a call to hold a train to a speed for some seconds (braking for a herd).

**Lights**

- Lamp glows on a creature (eyeshine, ember eyes, horn fires). `vehicle_lights.gd` gives none to monsters today.

**Native code:** nothing. Two things follow from leaving it alone and are designed round rather than fixed. Raiders steered by the native code cannot be made to avoid herds, so they do not, and the brief makes that a feature. Smoke damage cannot be scaled per kind, so a buffalo's resistance to smoke is simply its 260 health. One thing to check early: that the native raider-against-enemy bump behaves sensibly when the other party has mass 3.0 and is standing still.
