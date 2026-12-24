# Urban: the design brief

Biome 5 of 8, id `urban`, the last on the surface. Read `design/PLAN.md` first; this file only adds to it. Where a number here is marked *tune*, build it as written, then drive it and change the number, not the rule.

The user's words: "Urban zone (Here almost all non-road places are blocked, so the player is forced to drive along urban roads and avoiding car wreckage on the way)".

What the city asks of the driver, in one line: **you cannot go round anything, so you choose which street, which lane and which gap, and the smoke you lay fills the street behind you from wall to wall.**

Contents: 1 Feel · 2 Ground and obstacles · 3 Raiders · 4 The two things only the city has · 5 The nemesis · 6 The railway · 7 The two outposts · 8 Build notes

---

## 1. Feel

A dead city on a strict grid. Nobody was killed here: everybody left at once, the roads jammed, and the cars are still where they stopped. The streets now belong to the **Tollmen**, a gang who charge for every block and close the ones nobody pays for. Their colours are asphalt black and hazard yellow, and everything they own has a number stencilled on its roof.

The city is seen from above, so it is a city of **roofs, street walls and shadows**. Each block is a dark roof with a big white sector number painted on it (painted long ago for the air patrol; see the nemesis). The street between two blocks is a pale trench full of wrecks. Suburban had yards, hedges and cut-throughs. Here there is a wall on both sides, always, and the only openings are the next junction, an alley or a square.

The driving has three beats that repeat every few seconds:

- **The straight**: an avenue segment, 108 m of wrecks to thread. Weaving through them is how smoke gets made here.
- **The junction**: a choice every 4-5 seconds. Straight on, or a handbrake turn into a narrower street.
- **The room**: a square, a car park or a circus (a junction with an island) every half minute or so, where there is space to turn circles and fight.

### Morning to midnight

| Clock | Mood between the towers |
| --- | --- |
| 0:00 - 9:00 | Flat white daylight on bleached concrete. Short violet shadows under the street walls. Bright, empty, almost calm. Paper and dust blow along the kerbs. The only colour is hazard yellow and the red of stuck traffic lights. |
| 12:00 | Golden hour. The sun is low and the set-back towers finally throw shadows long enough to reach the streets: avenues are striped orange and violet, cross streets are solid violet trenches. Raiders come out of shadow into light. |
| 14:00 | Twilight. Lamps come on, but only the ones along the marked path still work (sodium orange, every 32 m). Every other street goes dark blue. Shutter doors show a line of light under them before they open. |
| 17:00 - 27:00 | Dusk. Blue and readable. The path is a string of orange pools; off the path the only light is headlamps, red flares at roadblocks, the green-white steam from street grates, and the red line of a Longshot. |
| 30:00 on | Midnight. Near black. A siren starts somewhere above, a white searchlight comes down the avenue, and the city's old curfew is enforced. |

Sound, for whoever does it later (music is out of scope): wind in a canyon, a far car alarm that never stops, level-crossing bells on the Tramway, roller shutters rattling.

---

## 2. Ground and obstacles

### 2.1 The grid

The city is an **implicit, endless grid**: every fact about it (is this point street or block, what kind of block, what wrecks lie on this segment) is a pure function of position and the run seed, as the painted street grid in `ground_painted.gdshader` already is. It is generated per chunk as chunks stream in. It has no north or south edge inside the corridor.

It is axis-aligned: avenues run east-west (the direction of travel, sim `+X`), cross streets run north-south.

| Thing | Size | Notes |
| --- | --- | --- |
| Pitch | 128 m east-west, 96 m north-south | 128 m is two terrain chunks, 96 m is one and a half, so the pattern repeats every 2 x 3 chunks. |
| **Avenue** (east-west) | 30 m wall to wall | 20 m carriageway, 5 m pavement each side. Room to hold a drift at 35-45 degrees of slip with margin, and to weave. |
| **Cross street** (north-south) | 20 m wall to wall | 14 m carriageway, 3 m pavement each side. A handbrake turn fits; a sustained drift does not. *Tune: build one test street first. If a full-lock handbrake U-turn from 15 m/s does not fit in 20 m, widen cross streets to 24 m and take it out of the block.* |
| **The Tramway** (one avenue, see section 6) | 44 m wall to wall | 5 m pavement, 12 m carriageway, 10 m reserve with the track, 12 m carriageway, 5 m pavement. |
| **Alley** | 8 m wall to wall, 66 m long | North-south through the middle of a block, joining two avenues. The car fits and cannot turn round. Always straight, always empty, always open at both ends. |
| Block | 108 m x 66 m | Solid to the pavement line on every side. |
| Corner chamfer | 6 m | Every block corner is cut at 45 degrees. Junctions become octagons: more room to turn, and a sight line into the side street before you reach it. |

Pavements are drivable. The kerb is paint. A pavement is where the street furniture stands, and it is the second way through a segment (2.4).

The car is 4.3 m x 1.84 m and tops out at 33 m/s (48 on nitro): an avenue segment takes about 4 seconds, a cross-street segment about 2.5.

The round runs 22 km east (172 cross streets). The marked path adds about 4.5 km of north-south jogs to make the 26 km in the plan.

### 2.2 What a block is

Chosen per block by hash. Weights are for Midtown; section 2.7 changes them by district.

| Block | Share | What it is |
| --- | --- | --- |
| **Solid** | 58% | A street wall on all four sides. Nothing gets in. |
| **Split** | 14% | Solid, with one alley through it. |
| **Square** | 8% | The whole block is open paving, bounded only by a kerb and a ring of bollards 6 m apart (knock-down). A dry fountain or a plinth in the middle (hard, radius 5 m) to circle. 2-4 scrap barrels. This is the main room to fight in. |
| **Car park** | 10% | Open, behind a 1 m wall with two 8 m gateways on each side (eight in all). Inside: four rows of burnt husks with 9 m aisles, and lamp posts at the row ends. A slalom you choose to enter. A scrap cache in the far corner from the path. |
| **Collapsed** | 10% | A tower came down. The street wall stands on two or three sides; the rest is rubble mounds (the existing `rockA`/`rockB` urban meshes, hard) with drivable gaps of 7 m or more between them. Slow, rough, a short cut that costs speed. |

**Guarantee:** an open block (square or car park) touches the marked path at least every 5 blocks (640 m). If the hashes do not give one, the generator converts the nearest solid block beside the path.

### 2.3 Junctions

| Junction | Where | Shape |
| --- | --- | --- |
| **Crossing** | The default | The 20 m x 30 m box plus four 6 m chamfers. Always free of hard wrecks. A dead signal gantry on two corners (thin, knock-down). |
| **Tee** | Where a segment is closed (2.6) | The closed arm's mouth is filled flush with the building line by a rubble berm or a wall of stacked buses. It reads as a wall, not as a street. |
| **Wide corner** | Every junction where the marked path turns | The inside corner of the turn is chamfered 18 m instead of 6. This is the apex for a drift through 90 degrees, and it is how a path turn reads from a distance. |
| **Circus** | 1 junction in 8, by hash, and at least one on the path every 7 blocks | All four chamfers are 18 m and a round island (hard, radius 6 m, a plinth with a dead tree or a toppled statue) stands in the middle. Any circle of radius 10-22 m round the island is clear. The place to lay a ring of smoke. |
| **Level crossing** | Every cross street over the Tramway | As a crossing, 44 m long, with the track across it and a pair of bell-and-lamp posts (section 6). |

### 2.4 Wreckage

Three kinds of thing lie in the road:

| Kind | Props | Behaviour |
| --- | --- | --- |
| **Hard** (blocks) | `husk` (burnt car, 4.2 x 1.8 m, new), `bus` (11.5 x 2.6 m, new), `trailer` (jack-knifed box trailer with cab, 12 x 2.5 m, new), `wall` dressed as a concrete barrier run (exists), `pylon` dressed as a steel tank trap (exists), rubble (`rockA`, `rockB`, exist) | Never moves. Hitting it is hitting a wall. Stops a Longshot slug (section 4). |
| **Shovable** (slows, pays) | `wreck` (exists) | Today's scrap pinata: a hard hit knocks it loose as a rigid body, it sheds scrap as it takes damage, and it costs speed. At most 3 per avenue segment and 1 per cross-street segment, because loose bodies are capped at 56. |
| **Knock-down** (slows a little) | Street lamp (`deadTree` in the urban dressing), traffic light (`cactus` in the urban dressing), bollard (new, as a short `cactus`) | Rooted props: they resist, bend and tear out. On pavements and at junction corners only. At most 8 per segment. |

Breakable for scrap: barrels, as today, in squares, car parks and alley mouths.

Every street segment gets one **wreck program**, by hash:

| Program | On the path | Off the path | Contents of a 108 m avenue segment |
| --- | --- | --- | --- |
| **Clear** | 15% | 5% | 0-2 husks at the kerb. A sprint. |
| **Scatter** | 30% | 25% | 4-7 husks and wrecks, any lane, at least 14 m apart along the street. |
| **Slalom** | 20% | 15% | 5-6 husks alternating left and right of the clear line, 16-18 m apart. Forces a weave, which is a chain of small drifts. |
| **Jam** | 15% | 30% | Three lanes of cars nose to tail for 50-70 m: 10-14 husks, 2-3 wrecks, sometimes a bus. One lane is clear. In 3 jams out of 10 the clear lane changes sides half way: a chicane inside the jam. |
| **Pile-up** | 10% | 15% | A bus or trailer lying diagonally across 60% of the width with 3-5 husks piled on it. One gap, 7 m or wider, on one side. |
| **Chicane** | 10% | 10% | Two buses or trailers, one out from each wall, overlapping in the middle and 12 m apart along the street. An S-bend: the signature drift of the city. |

Cross-street segments (66 m): Clear 40%, Scatter of 2-3 at 40%, one Pile-up with a 6.5 m gap at 20%. The Tramway's reserve is always clear; its two carriageways each get their own program from the avenue table.

Rules every program obeys:

1. **Lane first.** The generator first draws the clear line: a path down the segment, 6.5 m wide (the car's collision circle is 2.9 m across), entering and leaving within 5 m of the street's centre line, moving sideways no faster than 1 m per 3 m travelled. Wrecks are then placed only outside it. A way through exists by construction.
2. **One pavement stays open.** On each segment one pavement (by hash) holds no hard wreck, only knock-down furniture. It is the second way through: narrow, fast, and every lamp you clip costs speed.
3. **Junction boxes are clear** of hard wrecks, including the chamfers and 8 m into each arm.
4. **No hard wreck within 4 m of a wall.** That strip can be hidden behind the wall from some camera angles (2.8). Raiders there still show as silhouettes; a husk would not.

**Drift gates.** The existing rule (any two obstacles 4.2-16 m apart make a gate that pays experience when drifted through) would turn every street into a sheet of gates. In the city a gate is only made where the generator flags one: each gap between consecutive slalom husks, the pile-up gap, the chicane throat, the lane change inside a jam, each car-park gateway, and the four island-to-corner gaps of a circus. At most 4 per segment. Wall-to-wreck gaps never count. Gates are a large share of the experience in this biome, on purpose: threading wreckage in a slide is the city's skill and should level the car.

### 2.5 How the route reads

The plan's dirt path is, here, a **route along streets**, and it must be readable at 30 m/s:

- **The sand ribbon.** The same path layer the other biomes paint, 4 m wide, drifted over the asphalt along the clear line of every path segment. It shows the way through the wrecks as well as the way through the city.
- **The lamps.** Street lamps stand on every avenue but only those on the path are lit (self-lit, as the urban street lamp mesh already is). From twilight on, the path is the lit street. This is the strongest cue and it costs nothing.
- **Chevron boards** at every path turn: a row of three yellow reflective chevrons (self-lit) on the wall facing the car across the junction, pointing the way, plus the wide corner (2.3).

The path's shape: it runs east along an avenue, jogs north or south for 1-3 blocks along a cross street, and runs east again. Before the junction depot (section 6) the eastward runs are 2-6 blocks; after it, 4-12. About 25-30 jogs in the round, 4.5 km of north-south in all. It never doubles back west. Section 6 says where it meets and leaves the Tramway.

Off the path the city gets worse, not better: more jams, more closures (2.6), no lamps. What it offers in return is scrap caches in car parks, squares to fight in, and a way round a roadblock.

### 2.6 Nobody gets boxed in

A dead end under pursuit is a death the player did not earn. The layout cannot make one:

1. **No stubs.** A closed street is closed for its whole segment, and both mouths are filled flush with the building line (a Tee). There is never a street you can drive into that does not come out.
2. **Closures never touch.** A segment is a closure candidate when its hash is under 0.08. A candidate is cancelled if any other candidate shares a junction with it and has a lower hash. So every junction keeps at least three open arms.
3. **Never closed:** a segment on the marked path, a segment of the Tramway, any segment bordering a square or car park, any alley.
4. **Every program has a lane** (2.4 rule 1), and shovable wrecks cannot seal one because they move.
5. **Things that appear during play** follow the same idea. A roadblock (section 4) is only built where the junction before it has both side arms open, and it has a gap that can be rammed. The nemesis's rubble (section 5) lasts 25 seconds and always leaves a 7 m gap. A worm tower or a landed gunship fills at most half a street.
6. **Alleys are safe from the generator:** no wrecks, no shutters, never the target of a roadblock. Raiders may follow you in; that is your choice.

### 2.7 Districts

26 km of one pattern would go flat, so the weights shift along the way. A driver keeping to the path reaches these at roughly minutes 4, 11 and 16.

| District | From | Changes |
| --- | --- | --- |
| **The Fringe** | 0 km | Low and open, easing in from Suburban. Car parks 25%, squares 10%, solid 45%. Clear program 30%, no Jams. Street walls 3 m high rising to 5 m by 400 m in (the plan's border blend). |
| **Midtown** | 4 km | The tables above. |
| **The Jam** | 12 km | Where the evacuation stopped moving. Jam share doubles (taken from Clear and Scatter), buses in every jam, closures 12%, collapsed blocks 15%. |
| **The Institute Quarter** | 18 km | Somebody has tidied. Wrecks are pushed to the kerbs in rows (Clear 35%, no Jams), barriers are concrete blocks in neat lines, walls are intact and windowless. Long clean sight lines, which is exactly what a Longshot wants. |

The border with Suburban is a **ring road**: a 64 m wide strip with no buildings, running north-south at the round's origin. The two grids do not need to line up across it. Both urban outposts stand on it.

**The approach to the research outpost** (the outpost itself is the Subterranean brief's): for the last 600 m the path's avenue is 44 m wide and empty of wrecks. Floodlights on tall thin masts line it, cold white, the only mains light in the city, lit in daylight too. The blocks on both sides are blank grey slabs with yellow radiation-style hazard bands at the base. The avenue ends at a concrete blast wall with one gate, barrier arms up, and above the gate the lattice headframe of the shaft with its winding wheel, thin enough to stand tall without hiding the street. Every other street in the last block ends at the same wall. East of the wall there is no ground: haze over a subsidence pit. The Tramway reaches the wall 2-3 km away and goes through its own gate.

### 2.8 The camera and the towers

The chase camera sits 62-78 m up, pitched 50-53 degrees down. Anything standing hides 0.8 m of ground behind it for every metre of its height. So:

- **The street wall is 5 m high.** Every block is drawn as a 5 m podium: shopfronts, shutter doors and blank wall, with a flat dark roof. A 5 m wall hides a 4 m strip at the foot of its far side, which is pavement. Rule 4 of 2.4 keeps hard wrecks out of that strip.
- **A bus is 3 m high** and hides 2.5 m behind it. Nothing in the road is taller.
- **Towers are set back.** A block may carry one tower in its centre, footprint at most 20 m x 14 m, at most **26 m** tall. Its nearest edge is 26 m from any street wall and a 26 m tower hides at most 21 m behind it, so it hides roof and nothing else. This is where the existing `ruined_tower` mesh goes (scaled x1.6), plus 4-5 new stumps. About half the solid blocks have one. They are what throws the long shadows at golden hour.
- **Nothing taller is modelled.** With this camera the top edge of the screen is 32 degrees below the horizon: a skyline can never be in frame. Do not build one.
- **Thin things may be tall:** lamp posts (5.5 m), signal gantries, floodlight masts, the headframe.
- **Raiders behind a wall still show.** The existing through-scenery silhouette (`enemy_silhouette.gdshader`) already draws enemies and the car as grey shapes when scenery covers them. Building walls must be drawn with the scenery material so that this works for raiders waiting in a side street. That makes the T-bone at a junction readable: you see the grey shapes coming down the cross street before they are in the open.
- **Roofs are quiet.** Dark, low contrast, a white sector number 12 m tall, a few low boxes (vents, tanks under 1.5 m). They are two thirds of the screen and must not compete with the street.

### 2.9 Collision in a grid

The world's colliders are circles in a 16 m grid, and the native raider code reads that grid. That stays.

- **For raiders, loose bodies and avoidance:** each street wall is a chain of circles of radius 9 m, centred 9 m behind the wall face, 5 m apart (the wall they make is flat to within 0.35 m). Chamfers and corners get smaller circles so no gap is wider than 0.5 m. About 75 circles per block, about 600 in the loaded chunks. Block interiors are left empty: nothing can reach them.
- **For the car:** circles would feel lumpy to scrape along, so `World.resolve` (GDScript, called once a frame for the car) also tests the car against each nearby block as a flat-sided chamfered rectangle on the drawn wall face. The circle chain is set 0.3 m back from that face, so the flat wall is the one the car touches. Wall hits use the existing hard-contact damage.
- A raider's obstacle search keeps the 48 nearest circles (a native limit). In a 20 m street it finds about 22 wall circles and up to a dozen wreck circles, so it fits; keep wreck colliders to 2 circles for a husk and 5 for a bus.

Smoke is not stopped by walls and the wind cannot be changed (both are in the native code). It does not need to be. Smoke fills a street from wall to wall because a drift cloud is 10-15 m wide in a street 20-30 m wide, and the raiders have nowhere else to drive. Puffs that drift into a block are hidden under the roof.

The terrain must be nearly flat here: scale the heightfield's amplitude to 15% in Urban (0.6 m of swell at most), or walls will float and sink.

---

## 3. Raiders

### 3.1 How they come at the car

With no flanks, raiders arrive by **lanes**. The spawner asks the layout for a point on a lane and a facing; it never spawns on a ring.

| Lane | Share at speed | Where |
| --- | --- | --- |
| **Ahead** | 45% | On the car's street, 115-140 m in front, driving at it. If the street is closed before that, from the side arms of the last open junction. |
| **Side** | 35% | Down a cross street (or an alley, bikes only) that meets the car's street at the next junction ahead, 45-75 m back from the junction, released so they reach it within a second of the car. This is the T-bone, and the grey silhouettes are its warning. |
| **Behind** | 20% | 100-125 m behind on the same street. Only kinds faster than the car is going now. A raider behind and off screen drives 20% faster until it is on screen (reuse the War Drummer's rally speed boost). |
| **Doors** | events only | Out of a shutter in the street wall, on screen, with a countdown (3.4). |

When the car is slower than 8 m/s or in a square, car park or circus: half from each end of the street it last used, the rest from side lanes, so stopping gets you pincered.

A wave is one lane's worth: a file down a street, which a wall of smoke kills in order. To stop that being the whole game, a wave of 8 or more is split across two lanes.

*Tune: head-on closing speeds reach 60 m/s here, where the Desert's raiders came from the side. If the census (`tools/census.gd`) shows rams from the Ahead lane doing most of the damage, cut Ahead to 30% and raise Side to 50%.*

### 3.2 What steering needs

Plain raiders (bike, buggy, truck, interceptor, rig and their variants) are steered natively, straight at the car, with avoidance of circle colliders. None of that may change. It copes with a grid if four things are done round it:

1. **Walls are circle chains** (2.9), so avoidance and collision see them.
2. **Only spawn where a street leads to the car** (3.1).
3. **Shorten the flank.** A raider stages about `ram_arc` metres out to the side of the car before it charges: 10 m for a bike today and 28 m for the War Rig, which is inside a building. Every urban variant has `ram_arc` 7-10.
4. **Re-seat the lost.** A raider straight-lines at the car, so when the car turns a corner the raider slides along the wall to the corner and follows: one turn works. Two turns do not. Twice a second (staggered), a raider that is off screen, has been for 4 seconds, and is neither on the car's street nor on a street that meets the car's current segment, is moved to a lane as the spawner's recycling already moves raiders left behind. The 215 m recycling rule stays as well. Bosses are re-seated too, after 6 seconds, with their horn: you cannot lose the bus by turning twice.

Raiders steered in GDScript (specials and monsters, which call `EnemySystem.drive_toward`) aim at `steer_point(from, to)` from the layout: the target itself when both are on one street or in one open space, otherwise the centre of the next junction on the shorter of the two L-shaped routes that is not closed.

Smoke gets stronger here for free: a blinded raider stops seeing obstacles, and the city is made of obstacles. Expect many more wall and wreck deaths than in the Desert. The health numbers below allow for that.

### 3.3 The Tollmen: variants

Native variants keep their base `kind` and differ in `id`, numbers and mesh (see build note 3 for why). Everything not listed is the base kind's value.

| Id | Base | Name | What changes | Look |
| --- | --- | --- | --- | --- |
| `courier` | `bike` | **Courier** | hp 7 (8), speed 26.5 (24), accel 19, turn 3.1, `ram_arc` 7. Habit: 60% of them use the Side lane and alleys. | Stripped motocross bike, black frame, yellow tank. Rider in a hi-vis vest and white helmet with a number on top. |
| `cab` | `buggy` | **Cab** | hp 34 (26), speed 19.5, turn 2.3, damage 8, front armour 22, `ram_arc` 8, scrap 2.5. | A yellow taxi hull with a black chequer band, a bull bar of scaffold tube, a roof box that glows at night. |
| `dustcart` | `truck` | **Dustcart** | hp 140 (110), speed 12.5, mass 3.0 (1.5), damage 20, front armour 34, `ram_arc` 9, scrap 8. Habit, for free: at that mass any shovable wreck it clips goes down the street ahead of it. A wreck sliding towards you means a Dustcart behind it. | Refuse truck, faded orange and white, a welded wedge blade, roof number. |
| `cruiser` | `interceptor` | **Cruiser** | hp 70 (60), speed 27 (24.5), accel 17, `ram_arc` 8, scrap 4.5. Habit: Behind lane or the far end of a Side lane only, always spawned as a pair abreast 5 m apart. | Old patrol car, black and white, a roof bar that alternates red and blue (self-lit). |
| `firebike` | - | **Torch** | Unchanged molotov bike in courier colours. Its 15 m stand-off on the flank only fits an avenue, so its quota is small and Torch parties are only sent while the car is on an avenue, the Tramway or open ground. Fire on the road in a 20 m street is already worse than in the Desert. | Courier with the torch. |
| `bomber` | - | **Nitro Bomber** | Unchanged. In a street its blast ring covers half the width and a file of them chain-primes, so its wave weight is a little lower than the Desert's. | Unchanged. |
| `express` | `rig` | **The Express** (boss) | hp 1150 (900), speed 16.5, damage 34, mass 5, `ram_arc` 10, scrap 55. Enters from the far end of the avenue the car is on, head-on, horn sounding, with 4 couriers. It is 3 m wide in a 30 m avenue: it does not block, it bowls every shovable wreck in front of it down the street. | An articulated city bus armoured in shutter slats, cow-catcher, blind reading NOT IN SERVICE, a 9 on the roof. |

GDScript variants (own steering through `steer_point`, own batches):

| Id | Base | Name | What changes |
| --- | --- | --- | --- |
| `sweeper` | `drummer` | **Sweeper** | hp 150. The rally aura is replaced by a fan: see below. |
| `van` | `hoarder` | **Armoured Van** | hp 80 (65), speed 25 (26.5). Flees along streets, turning at junctions away from the car, weaving wrecks. When its escape timer runs out it drives into a shutter door and is gone. In a grid it can be headed off: take the parallel avenue. |
| `shutter` | `pod` | **Shutter** | A pod fixed to a wall instead of dropped by a carrier: see 3.4. The Bike Carrier itself is not used in this biome. |
| `tarwagon` | `camel` | **Tar Wagon** | A flatbed with a tar boiler and a throwing arm. Holds 26-44 m off **along the street** (same street, or just inside the mouth of a side street). The lob and its closing ring are the dromedary's. The pool is radius 3.6 m (2.8), lasts 7 s (2.2) and burns at the dromedary's rate; at most 6 pools alive. Two pools side by side close a lane of a cross street for 7 seconds. Smoke between it and the car sends the lob wide, as now. |
| `culvert` | `worm` | **Culvert Worm** | Travels only under street centre lines and breaches only at **grates**: see below. |
| `trunk` | `elderworm` | **The Trunk** (boss) | The elder: breaches only at the 5 m round covers in the centre of junctions, and for 4.5 s half the junction is a tower. |
| `rat` | `scarab` | **Rat tide** | 12-20 dog-sized sewer rats, 3 abreast, out of a subway stair and down the length of a cross street, across the avenue ahead of the car. 3 times in 10 they run up the avenue at the car instead. Harmless, worth scrap, and they shove a car that is trying to hold a 6.5 m lane. |

**The Sweeper.** A street-sweeper truck with a turbine where the brushes were. It rides at the head of a file, and every 0.3 s it fires a `SmokeSystem.shockwave` 7 m ahead of its nose (reach 10 m, speed 16), blowing a 15-20 m hole in the smoke that the raiders behind it drive through. It is the Tollmen's answer to a street full of smoke, and it only makes sense where smoke fills a street. Unlike the Drummer, tyre smoke does not jam it. What answers it: the fan only works forwards, so smoke that reaches its back half (the intake) hurts it at twice the normal rate; turn at a junction and come back round on it, lay the ring at a circus and let it drive in behind its own hole, or kill it with weapons. Nets and frost still stop the fan while they hold. On death it lets go one large shockwave (reach 18 m). Seen by: the spinning drum, a cone of dust and paper blown ahead of it, a howl, and a HUD warning the first time in a round. Wreck avoidance is the Drummer's.

**The Culvert Worm.** Pale, wet and eyeless, with a collar of bent grate bars. Grates are fixed, drawn, and on the centre line: three per avenue segment (27 m, 54 m and 81 m along it), one in the middle of each cross-street segment, and a round cover in the middle of each junction. Underground it follows the car along the grid at the sandworm's 36 m/s, and each grate it passes under rattles, glows green-white and jets steam for 0.4 s, so a run of steam along the street shows where it is and which way it is going. To strike it picks the grate nearest to where the car will be in 1.3 s, within 34 m; the ring appears on that grate and does not move (the sandworm's ring chases the car first; this one cannot, so the warning is 1.3 s instead of 1.6). Breach, damage, throw and the 4.5 s it stands rooted are the sandworm's. What it does to the driving: it makes the centre line the dangerous place, which pushes the car out towards the wrecks and the pavements. What answers it: read the steam, stay off the centre line when it is close, and when it is up it is a still target in a street that holds smoke.

### 3.4 Shutters

Every block face has shutter sites, drawn as closed roller doors whether used or not: 5 on an avenue face, 3 on a cross-street face, 18 m apart. A shutter ambush arms 2-4 of the sites 45-70 m ahead of the car. An armed shutter is a `pod`: the door rattles, light shows under it, and an amber ring on the pavement in front of it shrinks for 4.0 s. Then it rolls up and 2 couriers come out, 0.35 s apart, straight across the pavement (from 10:00, a cab and 2 couriers).

It can be beaten three ways, all of them the pod's existing rules: ram the door at 8 m/s or more and it jams (the pod dies, 3 scrap); weapons do the same; and smoke lying against the door kills the pod, or the raiders as they come out. Drifting along a wall of rattling doors is the right answer and feels like one.

### 3.5 The wave sheet

Same form as `Spawner.WAVES`: the field the waves top up to, and the roster by weight. The field is far below the Desert's (which reaches 170) for two reasons: the phone budget is 100 alive, and in a street 40 raiders are a wall.

**Hard cap: 100 alive**, everything counted. The field never passes 80; quotas, events and bosses fill the rest, and a field top-up waits while an event pack is alive. A rat tide is only sent when 80 or fewer are alive.

Health and damage use the framework's baseline for the fifth biome on top of the clock's growth. This sheet assumes about x2.5 health and x1.6 damage against the Desert at the same clock time. If the framework's baseline differs by more than a third, scale the field column the other way.

| Minute | Field | Roster (weight) | Debuts and notes |
| --- | --- | --- | --- |
| 0 | 3 | courier 1 | Ahead lane only for the first 40 s. |
| 1 | 8 | courier 4, cab 1 | Cabs. Side lane opens. First Pincer at 1:05. Armoured Van at 1:45. |
| 2 | 14 | courier 3, cab 2, bomber 0.6 | Bombers. Torches from 2:30. |
| 3 | 20 | courier 2, cab 3, bomber 0.7 | The Express at 3:00. First shutters at 3:20. |
| 4 | 26 | courier 4, cab 2, dustcart 1, bomber 0.7 | Dustcarts. First roadblock at 4:00. |
| 5 | 24 | cab 3, dustcart 2, bomber 0.6 | Dip. Sweeper from 5:00. |
| 6 | 34 | courier 5, cab 1, cruiser 1, bomber 0.8 | Cruisers, and the Behind lane with them. |
| 7 | 40 | courier 3, cruiser 2, bomber 0.7 | Longshot from 7:30. |
| 8 | 46 | courier 3, cab 2, cruiser 1, bomber 0.7 | |
| 9 | 40 | cab 2, dustcart 2, cruiser 2 | Dip: all heavies. |
| 10 | 54 | courier 5.5, cab 2, bomber 1.0 | Surge. Shutters release cabs from here. |
| 11 | 60 | courier 3, cab 2, dustcart 1, cruiser 1 | |
| 12 | 46 | courier 3, cab 2, bomber 0.7 | Dip: Tar Wagons at 12:00, Culvert Worms at 12:20, rat tides at 12:45. |
| 13 | 54 | courier 3, cruiser 2, bomber 0.7 | |
| 14 | 62 | courier 4, cab 2, dustcart 1, bomber 0.8 | The Trunk at 14:00. Roadblocks gain a Longshot. |
| 15 | 54 | cab 2, dustcart 2, cruiser 2 | Dip. |
| 16 | 68 | courier 5.5, cab 2, bomber 1.0 | |
| 17 | 72 | courier 3, cab 2, cruiser 2, bomber 0.8 | |
| 18 | 66 | cab 3, dustcart 2, cruiser 1, bomber 0.7 | |
| 19 | 76 | courier 4, cab 2, dustcart 1, cruiser 1 | |
| 20 on | | rows 16-19 repeat | Health and damage keep growing with the clock. |
| 30:00 | | rows 16-19 repeat | **Curfew** arrives. A copy every 4 minutes. Each calls its own Cruiser packs, which count against the cap. |

**Quotas** (as `Spawner.QUOTAS`: kind, from, head-count at first, when full, full at, respawn, warning):

| Kind | From | First | Full | Full at | Respawn | Warning |
| --- | --- | --- | --- | --- | --- | --- |
| `firebike` | 2:30 | 1 | 4 | 12:00 | 6 s | none |
| `sweeper` | 5:00 | 1 | 2 | 14:00 | 22 s | first time |
| `longshot` | 7:30 | 1 | 3 | 18:00 | 14 s | first time (its line is the warning after that) |
| `tarwagon` | 12:00 | 1 | 3 | 18:00 | 16 s | first time |
| `culvert` | 12:20 | 1 | 2 | 20:00 | 22 s | every time |

**Events:**

| Event | Timing | What |
| --- | --- | --- |
| **Armoured Van** | every 105 s from 1:45 | As the Scrap Hauler. |
| **Pincer** (the war party) | every 65 s from 1:05 | Couriers from both ends of the car's street at once, half each: 4 + 1 per 45 s of clock, 16 at most. A 4 s warning with a marker at each end of the screen. |
| **Torch party** | every third Pincer from 2:30 | 3-6 Torches, only if the car is on an avenue, the Tramway or open ground; otherwise an ordinary Pincer. |
| **Pursuit** | another third of Pincers from 6:00 | Cruisers from behind in pairs: 2 + 1 per 180 s, 8 at most. |
| **Shutter ambush** | every 80 s from 3:20 | 2 shutters; 3 from 10:00; 4 from 18:00 (3.4). |
| **Roadblock** | every 110 s from 4:00; every 90 s from 15:00 | Section 4. One alive at a time. |
| **Boss** | every 165 s from 3:00 | The Express. From 14:00 it alternates with The Trunk. |
| **Rat tide** | every 70 s from 12:45 | 12 rats, plus one per 30 s of clock, 20 at most. |

Check the whole sheet with `tools/census.gd` once the lanes exist. The head-counts are a first pass.

---

## 4. The two things only the city has

Both exist because of the grid. One uses the street as a gun barrel; the other closes a street and makes you choose.

### 4.1 The Longshot (enemy)

A matte-black pickup with a 6 m rail gun bolted along its bed on a fixed mount and two outriggers. The barrel's coils glow white as it charges (self-lit).

**What it does.** It parks at the far end of the street you are on and shoots down the length of it.

Spec: a new GDScript-steered raider (`monster` and `custom_raider` set, as the specials are). Radius 1.8, hp 55, speed 20, accel 12, turn 1.8, no ram damage, mass 1.0, scrap 9, half-length 2.4, half-width 1.0. Sides and rear take the usual extra damage.

| State | Seconds | What happens |
| --- | --- | --- |
| ARRIVE | - | Drives in from a side street, out of frame, to the centre line of the car's street, 90-130 m from the car and with a junction between them. Ahead of the car 7 times in 10, behind it otherwise. Turns to face down the street. |
| DEPLOY | 0.8 | Outriggers drop. It is anchored from now until PACK. |
| TRACK | 1.5 | A thin red line (0.5 m wide, on the ground) runs from the muzzle down the whole street, through the car. It follows the car sideways at no more than 7 m/s. A rising whine. |
| LOCK | 0.6 | The line widens to 3.0 m, strobes white and red, and **stops moving**. |
| FIRE | instant | A slug down the locked line. The car, if any of it is inside the 3 m band, takes 24 x the damage scale (a truck's ram is 18, a War Train shell 16). Raiders in the band take 400: it kills its own side. A shovable wreck in the band is thrown down the street. The slug stops at the first hard thing: a wall, a husk, a bus, a trailer, rubble, an island. It leaves a scorch line and a row of soot puffs. |
| RELOAD | 3.5 | Then TRACK again if the car is still on its street within 160 m. |
| PACK | 0.8 | If the car has left the street: outriggers up, drive to the car's new street. It cannot fire for 6 s after packing. |

The gun traverses 10 degrees either way, so it can only ever fire along the street it is in.

**The warning** is the line itself, the whole length of the street, for 2.1 seconds before every shot. It is drawn only as far as the first hard thing it meets, so a driver can see that a bus has them covered. A HUD marker is shown for the first Longshot of a round only.

**The answers:**

- *Drifting.* The line stops for the last 0.6 s. A flick of 3 m sideways in that time gets the car out of the band. A car already sliding across the street is nearly impossible to lock.
- *Wreckage.* Hard wrecks are cover. The thing you have been avoiding all round is now the thing you want between you and the far end of the street.
- *Smoke.* It aims by sight. During TRACK it reads `SmokeSystem.obscuration_along_ray` from muzzle to car; at 0.25 or more (the pipe-thrower's threshold) the line loses the car and wanders up to 5 m either side, and LOCK waits for half a second of clear sight. After 4 s of failed tracking it fires where it happens to point. A Longshot standing in smoke (blind 0.65 or more) cannot track at all and packs up.
- *Leaving.* Turn off. It needs 0.8 s to pack, the drive, 0.8 s to deploy and 2.1 s to aim before it can fire down the new street.
- *Weapons and the car.* While deployed it is still and has 55 health. Anything works. Ramming it side-on kills it.
- *Its own side.* Put raiders between you and it.

Up to three are alive late on, never two on one street. One down the avenue and one down the cross street make a junction into a crosshair; a driver who sees both lines should be in neither.

Cost: one ground ribbon per Longshot (as a drift gate's), one segment test against hard colliders, the car and nearby enemies per shot.

### 4.2 The roadblock (hazard)

The Tollmen close the street ahead. It is an event, not layout: the street was open until they came.

**Where.** When the event fires and the car is moving faster than 10 m/s along a street, the spawner takes the segment two junctions ahead (170-260 m off, out of frame) and builds a barricade 20 m inside its near mouth, so that it is in plain view across the junction before you have to decide. It is only built if both side arms of that junction are open and neither leads within one block to a closure. Otherwise the event waits 10 s and tries again. It may be built on the marked path.

**What it is,** across a 30 m avenue, wall to wall:

- A run of concrete barrier and a bus on its side: hard, 20-23 m of the width.
- **The ram gap**: 7 m closed only by two shovable wrecks nose to nose, sprayed with a yellow X, a red flare burning at each end. Left, centre or right, by hash.
- Two shutters in the walls on the near side, armed when the car comes within 70 m, with a short 2.5 s countdown and 3 couriers each (from 10:00, a cab and 2 couriers).
- From 14:00, a Longshot deployed 60 m behind the barricade, firing along the line of the gap.
- A **toll chest** behind the gap: 12 scrap, and a repair crate 1 time in 4.

On a 20 m cross street the same, with a 6.5 m gap.

**The warning.** A ROADBLOCK marker on the HUD with its distance as soon as it is built. Red flares on the corners of the junction before it, and their smoke. The barricade itself, visible down the street for a full second at top speed.

**The answers:**

- *Turn off.* Always possible, costs a block, and the toll crew comes after you along the next street.
- *Ram the gap.* At 22 m/s or more the two wrecks are shoved aside at the usual cost in speed. A Ram Plow, a back dash or nitro does it at any speed. You have to come at it straight, through whatever wreck program the street already had, and from 14:00 through a Longshot's line. This is the fastest way and pays the chest.
- *Smoke them out.* The shutters open into a street that is closed at one end. A drift up to the barricade and back fills it, and they come out into it.

It is taken away when the car is 260 m off and it is out of frame.

Cost: 3-5 temporary hard colliders, two wrecks, two shutters.

---

## 5. The nemesis: CURFEW

At 30:00 a siren, and a white searchlight comes down the avenue from behind.

**Curfew** is a matte-black gunship helicopter, the last unit of an air patrol that is still enforcing a curfew declared the night the city emptied. It is why every roof has a number on it. Fuselage 9 m, rotor 11 m across and drawn as a faint blurred disc, a searchlight under the nose, a red and blue strobe on the tail, 00:00 stencilled in white on the boom. Since midnight is near black, what the player actually sees is the searchlight's pool on the street, the strobe, and a dashed circle on the ground under it that is always drawn.

**It is the only thing in the city that ignores the walls.** After half an hour of being told that streets are the only way, the nemesis flies over the blocks.

Fifth of eight, it has six patterns and three heights. It is not an `Enemy`: like the War Train it is its own system.

| | |
| --- | --- |
| Health | 60,000, not scaled by the clock. *Tune to the targets below.* |
| Speed | 36 m/s (the car does 33, 48 on nitro), accel 14. No collider while flying. |
| Heights | **High** (14 m): takes 15% damage, and only from Seeker Rockets, Static Coil arcs and the Spiral Gun. **Low** (5 m): takes full damage from everything, smoke included. **Down** (landed): takes triple. |

### Patterns

1. **Searchlight.** The default. A pool of radius 9 m chases the car with half a second of lag, at up to 30 m/s. While the car is in the pool and not hidden (smoke density at the car under 0.2), *exposure* rises by 1 a second; otherwise it falls by 0.5 a second. At 1.2 it starts a strafing run.
2. **Strafing run.** It swings round to 70 m behind the car on the street the car is in, and flies the street at 52 m/s firing two lanes of tracer, each 2.2 m wide, 5 m apart, centred on where the car was across the street when it committed. Warning: both lanes are painted on the road as red dashed lines for 120 m, 0.9 s before the first round lands. 9 x the damage scale every 0.15 s in a lane. Raiders in the lanes die. The lanes do not move: slide 4 m sideways, or turn off. Wrecks are no cover from above. It overshoots, banks for 3 s and returns to the searchlight. At least 6 s between runs.
3. **Demolition.** Every 22 s it fires 4 rockets into the street 60-90 m ahead of the car. Each shows the War Train's shell marker (a ring of radius 5.5 m with a second ring closing on it) for 1.6 s, does 18 x the scale, and leaves a **rubble pile** (hard, radius 3.2 m, the `rockA` mesh) for 25 s. The four land in a row across the street with one gap of at least 7 m. At a junction they close one arm, never two. This is the layout's roadblock rule (2.6) being enforced live, from the air.
4. **Low hover.** When the car has spent 2.5 s hidden in smoke (density 0.6 or more) near the pool, it has lost the car and comes down to find it: 2 s to descend to 5 m over the thickest smoke near the car, then 7 s there. Its rotor wash is a `SmokeSystem.shockwave` every 0.35 s (reach 20 m, speed 18) that clears the smoke and pushes the car and raiders outwards at 5 m/s. A door gunner fires at the car when he can see it (8 x the scale, 3 rounds a second; through smoke he fires wide, as the train's crew do). **This is when it can be hurt.**
5. **Stall.** While it is low, smoke under it is drawn into the engine. *Choke* rises by the smoke density at its ground point each second (density is capped at 2.5) and falls by 0.4 a second. At 6.0 the engine stalls: it comes down in 1.5 s onto the nearest street, crushing what is under it, and sits for 6 s as a hard obstacle of radius 4.5 m. Down, it takes triple damage, smoke hurts it at triple rate, and ramming it at 20 m/s or more does 400 and costs the car nothing (the War Train's weak-point rule). Then it lifts off behind one large shockwave.
6. **Calling it in.** At 75%, 50% and 25% health, and every 40 s besides: the siren, and 4 s later Cruisers from both ends of the car's street, 4 and 4.

### Why it is nearly unbeatable

- For most of the fight it is high, where three weapons reach it at 15%.
- The low hover is its own choice, lasts 7 s, and its wash removes smoke about as fast as an ordinary car makes it. Choke 6.0 in 7 s needs an average density of about 1.25 under it. *Tune the wash so that a car with no Tyre Heat tiers and no smoke mods holds about 0.3 there.* It never stalls for that driver, who gets 7 s of full-damage chip every half minute against 60,000 health while being strafed, rocketed and chased by Cruisers in the dark.
- Four minutes later there are two.

Targets for tuning: an ordinary strong round-30 build should take off about a tenth of its health per minute and lose. A maxed build with full Knowledge, played well, should stall it three times and kill it in 150-180 s, before the second arrives.

### Each copy is harder

| Copy | Arrives | Changes (each keeps what came before) |
| --- | --- | --- |
| Curfew | 30:00 | As above. |
| Curfew II | 34:00 | Health x1.3. Strafes three lanes, 5 m apart. Demolition every 16 s with 6 rockets. Stalls at choke 7.5. |
| Curfew III | 38:00 | Health x1.6. A second searchlight sweeps the street 40 m ahead of the car and counts for exposure. When the car is within 30 m of a junction its strafing runs come as a crossing pair, one along each street, both marked for 0.9 s. |
| Curfew IV on | 42:00, then every 4 min | Health x(1 + 0.3 per copy). On the ground for 4 s, not 6. |

Copies pile up. Only one may hover low at a time; the others keep hunting. So a stall is still possible with three in the air, under two searchlights.

### How a maxed driver wins

- **Hide to choose the moment.** Smoke hides the car from the searchlight, which stops the strafing and brings it down. A driver who can make a lot of smoke decides when the low hover happens, and can make it happen in a circus or a square with a ring of smoke already laid.
- **Out-smoke the wash.** Tyre Heat at chassis tier 5 with its Knowledge tiers, plus the smoke mods and two smokes at a high tier, is the most smoke a car can make. Tight circles under it, which a circus island is made for, should then hold the density over 1.25. *Tune the wash against that build, not the other way round.*
- **Net it.** A Capture Net (or Acid Web) that hits it while low holds it there for the net's duration and stops the rotor wash, exactly as a net holds a sandworm on the surface. Choke then builds with nothing clearing it. This is the single biggest lever and the reason to carry a net into the city.
- **Shock and coil.** Shock smoke's lightning jumps to it when it is low, and coil arcs always strike a netted target. Thunderhead reaches it high at the 15%.
- **Ram it when it is down.** Ram Plow or Juggernaut, back dash and nitro: three or four rams in a 6 s window at 400 each on top of triple weapon damage.
- **Use the city.** A Longshot's slug that crosses it while it is low does 2,000. A Sweeper's fan under it clears the smoke for it, so kill Sweepers first.
- **Or park.** The research outpost's gate is still open. Leaving is allowed.

Reward as the plan: a scrap jackpot, bonus points at the next outpost, and both research outposts unlocked as places to start a run.

---

## 6. The railway: the Tramway

**The line runs at street level down the middle of one avenue,** dead straight, the whole length of the city. That avenue is the Tramway: 44 m wide, a single track on a 10 m reserve, a 12 m carriageway on each side, and old catenary masts (thin, hard, the `pylon` prop) every 32 m along the reserve.

Why street level: an elevated line would put a deck between the camera and the cars under it, and a cutting would cut the grid in two. A straight tram line needs nothing from `Rails` that it does not already do, and a train cannot turn at a junction anyway.

Because the line cannot wander here, **the path does the wandering**:

- The rail outpost stands on the Tramway at the ring road. The path outpost stands about 2 km north or south of it (1.5-2.5 km, by run seed).
- The path's jogs lean towards the Tramway for the first 3-6 km and meet it at the **junction depot**: the block north of the Tramway there is an empty station square, with the depot's shed, fuel tower and tank standing in it and no hoard. Track runs west out of sight, as the plan asks.
- The path crosses the Tramway there and its jogs lean away for the rest of the city, ending 2-3 km to the other side of it. Those jogs are the "few kilometres apart" in the plan, and the 4.5 km they add are what makes 22 km into 26.

**Depots are stations.** Each depot with a hoard (about every 4 km, as `Rails` places them now) takes the block north of the Tramway and makes it a square: shed against the north side, hoard rows between shed and track exactly as today, a low platform canopy (3 m, thin posts). A station is also a room to fight in. Its side streets are never closed.

**Level crossings.** Every cross street crosses the track. A War Train is 60 m or more of moving wall across each one in turn. Each crossing has a pair of posts with bells and alternating red lamps (self-lit) that start 3 s before the locomotive reaches it. A raider on a crossing when the train arrives is wrecked. So is a car.

**What the War Train does differently:**

1. **Buildings block its crew.** They aim by sight today, and smoke makes them fire wide. In the city a block between a crew member and the car means no shot at all. Ask the layout `sight_blocked(a, b)`.
2. **The gun fires whenever the crew cannot.** Today the locomotive shells the car only beyond 66 m. On the Tramway the car can never be that far away without leaving the avenue, so the rule becomes: shell the car when it is beyond 66 m **or out of the crew's sight**. Shell targets are moved onto the nearest street, so no shell is wasted on a roof.
3. So on the Tramway there is no standing off: the crew can always reach you. Staying beside it means fighting it wheel to wheel on a 12 m carriageway with a wreck program on it, and ducking into a cross street swaps gunners for shells and brings it back for you (it brakes, and reverses if you double back). This is meant to be the hard route. *Tune: if the census shows the train doing most of the killing on the rail route, set `train_spawn_rate` to 0.67 in Urban.*
4. It only turns up while the car is on the Tramway or within one block of it.

The reserve is always clear of wrecks. Raiders treat the track as street. The Culvert Worm has no grates on the Tramway.

---

## 7. The two outposts

Both stand on the ring road, where the last suburban road meets the first block of the city. They must not feel like the same place.

The fifteen keepers and garages were edited as one set after the briefs were written; `design/CAST.md` has the whole cast and says how each differs from the ones most like it. Notes below in the form "(Cast: ...)" say what this pair must not share with the others.

| | `urban_path` | `urban_rail` |
| --- | --- | --- |
| Place | Engine House 31, a fire station | The Carbarn, a tram depot |
| Material | Glazed brick, brass, red paint | Riveted steel, broken glass, grease |
| Light | Warm tungsten, low | Shafts of dusty daylight, a wall of red lamps, amber tram windows |
| Keeper | Chief Imelda Brandt, 58, loud, in command | "Notch" (Teodor Lisek), 22, star-struck |
| Does with a driver | Enlists them | Believes in them |

### 7.1 `urban_path`: Engine House 31

**The garage.** The appliance bay of an old fire station. Walls of glazed brick, oxblood to shoulder height and cream above, crazed and chipped. Three tall arched doorways in the east wall with wooden roller doors; the middle one is up. A red-painted concrete floor with a brass drain channel down the middle and the worn outline of where the engine stood for sixty years: the car sits inside that outline. A brass pole comes down through a round hole in the ceiling at the back. Along the north wall, a row of open wooden lockers, each with a helmet on the shelf and a name on a strip of tape; most of the tape has been crossed through. The locker nearest the door has fresh tape, and the word on it is PROBIE. On the south wall a long wooden ladder on iron hooks and loops of flat canvas hose. By the door, **the run board**: an enamelled street plan of the whole city, taller than she is, the grid in white on dark blue, with a brass peg in every block she knows to be shut and a single red peg at the far east edge. Under it a radio set with a dead dial and a desk microphone, and beside the door the station's brass bell, which she rings at noon.

Light: two tungsten work lamps on stands, low and warm, throwing the car's shadow up the brick, and a hard block of daylight (or dusk blue, or black) through the open door. Dust in the door light.

Through the door: the first avenue, dead straight, running east between the street walls until the haze closes it. The first few wrecks. A yellow X sprayed on something a long way down. A hydrant across the road, leaking, with a green stain round it.

As the camera orbits: the lockers, then the pole and the dark stair behind it, then the ladder wall, then the run board, the door and the avenue.

**The keeper: Chief Imelda Brandt.** Station chief, 58. Her crew took Engine 31 to a call at the Institute, at the far end of the city, on the night of the curfew, and she stayed to mind the house. Nobody has stood her down since.

Look: broad, square and upright, sun-darkened, with steel-grey hair scraped back into a short tail, soot worked permanently into the lines round her eyes, and a scar through the left eyebrow. A firefighter's turnout coat, tan gone grey, with its lime reflective bands, worn open over a vest. A radio handset clipped at her left shoulder on a coiled cord: the set is dead, and she still thumbs the key before she gives an order. No glasses and no whistle.

Temperament: brisk, loud, procedural, entirely in command. She has one volume, the one that carries across an appliance bay over a running pump. She jokes without changing her face.

How she stands to the drivers: she enlists them. A driver who rolls into her bay is a probationer on her watch: issued a locker, briefed off the run board, and sent in with orders. She does not number them, chalk them up or count them; the lockers with the crossed tape are her own crew's. She is the only keeper who gives the driver orders and expects them carried out.

How she talks: short and loud. Radio habits ("Copy." "Say again." "Stand by."). She calls every driver "Probie". Instructions come as a drill, in order, and she does not say anything twice.

What she wants: to be relieved. A watch is not left until somebody takes it over, and in twenty-odd years nobody has come to take it. She looks every driver over as a possible relief and every one of them drives on. Under that, and kept for late in her queue: Engine 31's call sign, which she still sends on the dead set every night, and whether there is a light on at the Institute.

Portrait, for the painter: head and shoulders, three-quarter view turned to her left, chin up, eyes on the viewer and narrowed, as if deciding what job to give you. Her right hand is raised to the handset at her shoulder, thumb on the key. Warm lamp light from low on the left, so the cheekbone, the scarred brow and the collar are lit and the far side of the face falls into brown shadow. Behind her right shoulder the open bay door as a cold grey-blue rectangle, with one vertical stroke of the avenue in it. The coat collar is up; the reflective band across the chest is a single thick stroke of pale lime, the brightest thing in the picture. Palette: oxblood, cream, soot brown, that one lime. Loose brush in the coat and background, tight only in the eyes and mouth.

Sample lines:

- (first visit by a new driver) "Engine House Thirty-One. New face, same car. Copy. That locker's yours, Probie. Don't put anything in it you want back."
- "Streets only. The buildings are shut and the gaps belong to somebody. If a lane looks clear, ask who cleared it."
- "Smoke sits in there. Nothing to blow it away. First useful thing that city's done in years."
- (from late in her queue) "Nobody's stood me down, Probie. That's all it is. You don't walk off a watch because it got long."

Triggered lines, to show the range: arriving after midnight, "You heard the siren, then. Stand by. Sit down. Drink that."; limping in nearly dead, "Say again? No. Don't say again. I can see it."

Her twelve conversations, by subject: the locker and the word on the tape; streets only, off the run board; wrecks and which lane; smoke in a street; the Tollmen, and the pegs they have cost her; shutters; the red line of a Longshot; roadblocks; the crossing bells, and the lad at the Carbarn who sets his day by her noon bell; the night of the curfew; the radio she still keys; being relieved.

(Cast: she had a chalk duty board of tally marks, numbered the drivers and never raised her voice, as four other keepers did. The count is Tally's at `desert_path`. Brandt is now the loud one and the one who gives orders. The house was Engine House 9; three other outposts were also a Nine, and that number is left to Station Nine on Pit Nine.)

### 7.2 `urban_rail`: the Carbarn

**The garage.** The inspection road of a tram depot. The car stands over a maintenance pit, straddling it, on two rails set in a floor of oil-black setts; from the low orbit the camera can see down into the pit, where a lamp on a cable lights the underside of the car. This is the only pit in the fifteen garages. Riveted steel columns in two rows, painted green long ago. A saw-tooth roof on lattice trusses, half its glass gone, the rest grey with soot. A tower wagon, the tramway's ladder truck for the overhead wire, stands alongside with its platform cranked up and a chain block hanging off it over the bonnet. On the next road, close alongside, a dead tram: cream above and dark green below, curtains in its windows, a stovepipe through the roof, washing on a line between it and a column. This is where the keeper lives, and the windows glow amber. Its driving cab faces the door, glass polished, the brass controller handle worn bright. Against the back wall, **the board**: a black panel as long as the tram with the whole Tramway drawn on it as one white line, a lamp at every crossing and a larger one at the far end lettered TERMINUS. Every lamp on it is red.

Light: cold from above. By day, hard slanting shafts come through the holes in the roof and move across the floor. Against that, the row of red lamps on the board, the amber of the tram's windows, and the lamp in the pit. At night it is those three. No signal lanterns.

Through the door (a tall sliding steel door, half open, the track running out under it): the Tramway going east, the two rails shining down the middle of the avenue, catenary masts leaning, and at the first cross street a pair of crossing lamps blinking red, left, right, left.

As the camera orbits: the tram and its washing, the board, the pit, then the door and the rails.

**The keeper: "Notch".** Teodor Lisek, 22. Born after the city emptied, raised in the Carbarn by the last of the tramway staff, all of whom are gone now. They taught him to drive a tram on one that does not move, and named him for the notches of its controller, which he can run through in his sleep. He has never driven anything that went.

Look: tall, thin, all elbows, with big ears and a long neck. A motorman's double-breasted jacket that he has grown out of, the cuffs well short of his wrists, brass buttons he polishes. A cap that fits, worn dead square. Fingerless gloves, brass polish on the fingers. Round his neck on a bootlace, the tram's reverser key: the handle without which no tram moves, which has never been in a tram that did.

Temperament: eager, earnest, star-struck. He is superstitious about the War Train, which he calls the twelve-oh-five and will not call anything else. He is easily delighted and easily frightened, often inside one sentence.

How he stands to the drivers: faith. A driver has done the one thing he has not, which is go, and he treats each of them as the real article. He believes that if one driver gets all the way down the Tramway the board will clear, and each new arrival might be that one. He does not count them and could not tell you how many there have been.

How he talks: fast, in questions he does not wait to have answered, which suits a driver who never gives an answer. He calls every driver "Motorman". He measures time by saying the Tramway's stops in order ("Carbarn, Market, Exchange: that long").

What he wants: one green lamp at the Terminus, the rail gate at the far end. Every lamp on his board has shown red his whole life. When one clears he can put the key in and take the tram out.

Portrait, for the painter: head and shoulders seen from a little behind, turned three-quarters away, looking back at the viewer over his right shoulder with a wide, unguarded grin. The tram's windows behind him are amber and the light comes through his ears. The cap is square, the neck is long, and one hand is at his collar holding the reverser key up to show it. Across the dark behind him, out of focus, a row of red points: the board. Cold daylight from above on the cap and shoulder. Palette: bottle green, cream, amber, soot black and the red dots. Thin, quick strokes. His is the only wholly open smile in the cast, and the only face seen over a shoulder.

Sample lines:

- (first visit by a new driver) "Motorman! Sorry. Is that all right? It's the best word I've got. What's it like when it goes? No, don't. I'll find out. I'll find out."
- "There's no standing off on the Tramway, the walls are too close. When the bells start at a crossing you've got Carbarn, Market, Exchange. Said quick. Then it's there."
- "One green at the Terminus. That's all. One. I've never seen one lit. I've got the bulbs."

Triggered lines: after a nemesis kill, "It's down? The thing with the light? It's down. Oh. Oh, that changes the whole timetable."; limping in nearly dead, "Over the pit. Now. Don't talk. You don't, do you. Good."

His eight conversations, by subject: what a motorman is, and the controller he practises on; the board and its one lamp; the twelve-oh-five, the only thing in the city that still keeps its time; the crossing bells; stations as rooms to fight in; the staff who raised him, and the tram; the Chief's bell at noon from Engine House 31, which is how he knows it is noon; the bulbs, and the lady down the line who sent them labelled Lost Property.

(Cast: he was "Points", a pointsman in a coat two sizes too big who talked in times and intervals, with a lever frame behind him and green and red signal lamps on his face. Pip at `plains_rail` has the oversized coat, Sema at `rainforest_rail` has the times and the signal lamps, and Shunt at `hell_rail` is the pointsman with the lever frame. What was his alone is kept: the tram he lives in, the twelve-oh-five, the one green lamp and the bulbs.)

---

## 8. Build notes

### 8.1 Reuse and new, cheapest first

**Free or nearly (numbers and dressing):**

- Courier, Cab, Dustcart, Cruiser, The Express: specs with a new `id` on an existing `kind`. Torch and Nitro Bomber unchanged.
- Street lamps, traffic lights, rubble, the ruined tower: already in the urban dressing in `biome_props.gd`. Barrels, `wreck`, `wall`, `pylon` as they are.
- The clock, moods, lamps: as built. Path lamps are the existing self-lit street lamp; unlit ones need a dark copy of the mesh.
- Rat tide: the scarab swarm with its heading snapped to a street axis.
- Tar Wagon: the dromedary with three numbers changed and `steer_point`.
- The War Train, its shells and markers: unchanged apart from the two rules in section 6.

**Small:**

- New meshes: 4 raider variants and the bus (procedural, `Models`), Sweeper, Longshot, Tar Wagon, Armoured Van, rat, the Culvert Worm's collar, husk, bus, trailer, bollard, shutter door, grate, chevron board, crossing post, 4-5 tower stumps, podium wall modules.
- Shutter: a pod placed on a wall site. Shutter ambush event.
- Sweeper: the Drummer's steering, with the aura replaced by a timed `shockwave` and a rear-half smoke check.
- Armoured Van: the Hauler fleeing through `steer_point`.
- Culvert Worm and The Trunk: the sandworm with its path snapped to centre lines and its strike snapped to grates; grate steam.
- Pincer, Pursuit, Torch party: the war party with lane choice.

**Medium:**

- The Longshot (4.1): one new state machine, a ground ribbon, a segment query.
- The roadblock (4.2): temporary colliders, a placement test, its HUD marker.
- Wreck programs and the lane-first generator (2.4), flagged drift gates.
- War Train sight-blocking and shell clamping.
- The two garages and two portraits.

**Large:**

- The grid itself (2.1-2.9): generation per chunk, wall colliders, the car's flat walls, podium and roof instancing, districts, the path staircase, the Tramway, stations. This is the biome; everything else waits on it.
- Lane spawning and re-seating (3.1, 3.2).
- Curfew (section 5): a flying boss with its own system, searchlight, three heights, six patterns, copies.

### 8.2 Phone budget

- Enemies: 100 alive, hard cap, everything counted (3.5).
- Buildings: a block is about 22 instanced wall modules (16 m each, under 50 triangles), one roof polygon, one optional tower. Nine blocks in the loaded chunks: about 220 instances in 4-6 multimeshes. Built when the chunk streams in, spread over frames as ground meshes are.
- Colliders: about 600 wall circles and up to 150 wreck circles in the loaded chunks, against a handful in the Desert. `World._rebuild_collider_grid` runs on every chunk crossing; time it early.
- Loose bodies: capped at 56 today. The wreck programs hold shovable wrecks to 3 per avenue segment and furniture to 8, about 40 in the loaded area if every one were knocked loose.
- Curfew's wash is one `shockwave` every 0.35 s; a Sweeper's is one every 0.3 s; two Sweepers and one hovering gunship make about 10 a second. Check `shockwave`'s cost at 2,200 puffs in the benchmark.
- Run `tools/bench.gd` with `enemies=100 blasts=50` in a Jam-district street before calling it done.

### 8.3 Limits in the native code that shaped this (none may be changed)

1. **Colliders are circles.** Hence wall chains for raiders and a separate flat test for the car (2.9).
2. **A raider's obstacle search holds 48.** Hence wide wall circles and few circles per wreck.
3. **The renderer has 8 vehicle batches and 5 are used.** Four native variants and a bus cannot each have a batch. So variants share the base kind's batch, and the mesh in that batch is swapped for the biome when the scenery is (`World.dress_props` does this for props on `WorldLook.biome_dressed`). In the city every bike is a courier. The Torch keeps the bike mesh and its separate torch.
4. **A plain raider's target is always the car.** Hence lanes and re-seating in place of route-finding (3.2), and `ram_arc` in place of a new flank rule.
5. **Smoke ignores walls, and its wind is fixed.** Accepted (2.9).

### 8.4 Needed from shared systems

World layout (the world-and-route area):

1. **A street-grid layout mode** for a biome: per-chunk generation of block walls, wrecks and furniture from pure functions of position and seed, in place of the Desert's scatter, ruins and gates, with a grid origin that follows the round's coordinates.
2. **Queries on it**, used by the spawner, steering, the train, pickups and hazards: `street_at(x, z)` (which street, how far along and across, or which block), `same_street(a, b)`, `steer_point(from, to)`, `spawn_point(lane, car)` returning a position and facing, `clamp_to_street(x, z)`, `sight_blocked(a, b)`, and the lists of grates and shutter sites near a point.
3. **Flat-sided blocks for the car** in `World.resolve`, beside the circle chains.
4. **Temporary hard colliders**: add and remove at run time (roadblock pieces, Curfew's rubble) and rebuild the collider grid on demand. Today it is rebuilt only when chunks change.
5. **Hard props that are never loose** (husk, bus, trailer), and a per-biome cap on shovable wrecks.
6. **Drift gates only where flagged** in this biome, 4 per segment at most.
7. **Per-biome terrain amplitude** (15% here).
8. **`Route` on a grid**: the path as a staircase of street segments, `travel_heading_at` returning the axis of the street the car is on, `nearest_path_point` and `distance_to_outpost` measured along streets, the Tramway as a straight line on one avenue, stations and the junction depot as squares, both outposts on the ring road.
9. **Pickups dropped inside a block** are moved to the nearest street point.

The look:

10. **Paving shader**: a second road half-width and pavement width for cross streets (today one `road_half_width_metres` serves both directions), a grid origin, the Tramway's reserve, and `block_metres` set to 128 x 96 with avenues 10 m and cross streets 7 m half-width, pavements 5 m and 3 m. Chamfered corners are optional in the paint.
11. **Walls drawn with the scenery material** so the through-scenery silhouette works on them.
12. **Lit and unlit street lamps** as two meshes, chosen by whether the segment is on the path.
13. Optional: a per-biome sun heading, so that at golden hour the sun lies within 15 degrees of the avenues, behind a car driving east. Today the heading is fixed for the whole game.

Spawner and enemies (the biome framework):

14. **Lane spawning** in place of the ring and sectors, with a lane mix that depends on the car's speed and where it is; waves split across lanes; events with two origins (Pincer); events held until the car is near (shutters, the roadblock's crew).
15. **Re-seating** of raiders that have lost the car (3.2 rule 4), and the off-screen catch-up boost for the Behind lane.
16. **A per-biome hard cap on enemies alive**, with field top-ups yielding to events.
17. **Variants as `id` on a base `kind`** with per-biome mesh swap of the native batches (8.3 point 3), and `ram_arc` settable per variant.
18. **A roadblock event type**: timed, placed by the layout, one alive.
19. **The nemesis hook** able to run a boss that is not an `Enemy` (Curfew flies and has its own heights and damage rules), with damage routed to it from weapons by height.
20. **Census and benchmark** able to drive a street grid (the scripted route in both assumes open ground).

Hazards:

21. **A line warning**: a ground ribbon from a point along a heading, drawn to the first hard collider, with a segment-against-band damage query for the car, enemies and shovable wrecks (Longshot, Curfew's strafe).
22. **The War Train's shell marker and blast** callable by other systems (Curfew's rockets).
23. **A searchlight**: the lamp-beam cone shader pointed down from a moving point, with a pool test.

HUD and audio:

24. **Threat markers and icons** for: Roadblock (with distance), Longshot, Sweeper, Shutter ambush, Tar Wagon, Culvert Worm, The Trunk, Rat tide, Pincer (two markers), Curfew.
25. **The path arrow on a grid**: point at the junction that leads back to the path, not through a block.
26. A **nemesis health bar** with its height shown (high, low, down), if the framework does not already give every nemesis one.
27. Sounds: crossing bells, the siren, shutter rattle, the Longshot's whine. Out of scope for now, listed so the hooks exist.
