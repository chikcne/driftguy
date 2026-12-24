# Suburban zone (biome 4 of 8), opening on the Highway

Design brief for `scripts/biomes/suburban.gd` and whatever only this biome uses. Read `design/PLAN.md` first. Numbers here are starting values to build with and then tune; names of constants and files are today's code.

## At a glance

- **Two movements in one round.** A 5 km highway where the hazard is wreckage met at speed, then 15 km of suburbs where house rows and rubble turn the car onto streets, with yards, alleys and gaps as the loose ways through.
- **What it asks of the driving.** Hold a line between wrecks at 120 km/h, then drift 90° street corners someone else laid out, about one every 25 seconds, and know when to leave the street.
- **Who holds it.** The Neighbourhood Watch ("the Watch"): the householders who never left, in up-armoured family cars painted hi-vis yellow and white. Every Watch vehicle is a variant of an existing raider.
- **What streets do to smoke.** Smoke laid between house rows lasts up to 1.8 times as long, so a drifted corner stays smoked for the pack behind and can be driven back through. Walls also kill raiders who cannot make the corner (the native wall-impact damage already does this).
- **Only here.** Pockets that hold smoke, and the **Hedgehopper**: a raider that keeps pace through the back gardens and comes out of the gap between two houses, unless the gap has been shut with smoke.
- **Nemesis.** **The Groundskeeper**: a gang mower as wide as a street that eats the car's smoke and cannot be hurt from the front. It has to be jammed by feeding it wrecks, and then reached from behind.
- **Shared with Urban.** Checkpoints and garage ambushes are the soft, early form of Urban's roadblocks and shutters, and should share their code.

### The round by distance

Distances are metres of corridor X from the outpost the round starts at (`Route.BIOME_SPAN` is 22,000). The path wanders, so about 26 km is driven.

| X (m) | Stretch | What it is |
| --- | --- | --- |
| 0 - 400 | On-ramp | The Rainforest blend. The dirt path climbs onto asphalt. No wrecks. |
| 400 - 5,200 | **Highway** | Six lanes, wreckage, the Toll Plaza at 2,600. |
| 4,600 | Parkway Halt | Level crossing and the empty junction depot where path and railway meet. |
| 5,050 - 5,200 | Exit | The off-ramp peels away; the Fallen Span closes the highway at 5,200. |
| 5,200 - 6,400 | The Strip | A four-lane road between car parks, a gas station and a diner. First checkpoint at 6,300. |
| 6,400 - 11,000 | Outer Estates | Street grid begins. Most open: many gaps, few ruins. |
| 11,000 - 17,000 | The Tract | The standard suburb. Garage ambushes begin. |
| 17,000 - 21,600 | Inner Ring | Densest: terraces, rubble in the streets, a checkpoint every few blocks. |
| 21,600 - 22,000 | Blend into Urban | The `urban_path` and `urban_rail` outposts stand at 22,000. |

A player keeping pace is on the highway until about 4:00, reaches the grid at about 5:00, the Tract at 9:00, the Inner Ring at 14:00 (twilight) and the outposts at about 20:00.

## 1. Feel

This is the first biome where the world was built by people, and it is built for cars. After twenty minutes of forest that grabbed at the car, the highway is a relief: wide, bright, straight, and fast enough that the wrecks arrive before they have been read. Then the off-ramp, and a place that looks safe and is not. Lawns, mailboxes, hedges, a tricycle on a drive; every gap between two houses is either a way out or a rubble heap, and something is waiting behind a garage door.

The tone is dry and a little comic on top of menace. The Watch are neighbours with clipboards and molotovs. Their vehicles are the things found in a suburb: station wagons, pickups, an ice-cream van, a removal van, a motorhome, a ride-on mower.

How the mood moves with the clock (the moods are `WorldLook.MOODS_BY_RUN_SECONDS`, unchanged):

| Clock | Where a player on pace is | Mood |
| --- | --- | --- |
| 0:00 - 4:00, day | Highway | Morning glare off pale asphalt, heat haze, billboards on long legs, a flock rising off the median. The sound is tyres on tarmac after dirt. Lonely, not hostile: the first minute has only mopeds. |
| 4:00 - 9:00, day | Strip, Outer Estates | The first hi-vis paint: a "NEIGHBOURHOOD WATCH AREA" sign, a barricade, a siren that starts when the car is seen. Green lawns gone to seed, white fences, everything a bit too tidy near the checkpoints. |
| 9:00 - 14:00, to golden hour | The Tract | Low orange sun straight down the east-west streets, house shadows laid across them in bars. Garage doors start flying up. Wheelie bins come rolling. |
| 14:00 - 17:00, twilight | Inner Ring | One street lamp in four still works and flickers sodium orange. Lit windows mark the houses someone is in. Amber beacons on every Watch roof. |
| 17:00, dusk | Inner Ring | **The Night Watch comes on.** A siren across the whole suburb, and from then on the patrols are Cruisers. Blue light, reflective chevrons flaring in the car's headlamp. |
| 27:00 - 30:00 | Wherever the car still is | The working lamps go out one block at a time, from the east. Somewhere a large two-stroke engine is started. |
| 30:00, midnight | | Near black. Four floodlights turn into the street ahead. |

## 2. Ground and obstacles

### What can be reused as it stands

- **Looks**: `WorldLook.BIOMES` already has `highway` and `suburban` grounds (paving, lanes, verges, a street grid of `block_metres = Vector2(112, 84)`), and `BiomeProps` already has a billboard, yellow sign post, street lamp, house, rubble mound, rubble heap, stop sign, canopy tree and hedge. The highway look applies for X below 5,200 and the suburban look after 6,400, cross-faded over the Strip.
- **Colliders** are circles in a 16 m grid (`World.Collider`). Every solid below is one to five circles, like today's `wall` and `wreck`. Nothing needs a new collider shape.
- **Wrecks**: the existing `wreck` prop (three circles of 1.3 m) is already shovable, takes damage, drops scrap and blows up. It is the highway's main obstacle unchanged.
- **Knock-down scenery**: sign posts, lamps and trees are already rooted props that bend and tear out.
- **Drift gates**: a gap between two solids pays XP when drifted through. Wreck gaps, toll gates, side gaps and checkpoint gates are all gates.
- **Seeing through scenery**: the car and every raider already draw a silhouette when hidden by scenery or smoke.
- **Walls hurt raiders**: a raider that hits a hard collider at more than 30 km/h loses health (half of it at 80 km/h, all of it at 120). In a place made of walls this becomes a main way to kill: drift a corner and the ones who overshoot hit the house.

### What blocks, slows and breaks

| | Things | Rule |
| --- | --- | --- |
| **Blocks** (hard colliders, never move) | Houses, ruins, shells, rubble mounds and heaps, jack-knifed trucks, toll islands, sheds, skips, checkpoint barricades, the Fallen Span | Hitting one is a wall hit, as a desert rock is. |
| **Shoves** (loose bodies) | Wrecks, bales, shopping trolleys, wheelie bins | Wrecks cost speed and health to shunt and can be shunted into raiders. Trolleys and bins weigh nothing. |
| **Breaks** (costs a little speed) | Fences, checkpoint boards, toll barrier arms, level-crossing arms, bus shelters, mailboxes | A fence panel or board takes 6% of the car's speed. A Ram Plow takes none. |
| **Bends and tears out** (rooted, as cacti) | Street lamps, sign posts, street trees | Existing root values. |
| **Does nothing** | Hedges, washing lines, garden furniture | Drawn only. Hedges rustle and shed leaves. |

Nothing solid within 10 m of a road or alley is taller than 4.5 m, so no building hides more than about 3 m of ground behind it from the chase camera. New houses are modelled squat (3.0 m eaves, 4.4 m ridge) rather than scaling today's house up. Trailers lie on their sides (2.8 m). Tall things (billboards, a water tower, a church spire, a radio mast) stand on thin legs or at the middle of a block, at most one per six blocks, and serve as landmarks.

The ground is flat where it is paved: terrain height varies by no more than 0.3 m on roads, lots and yards.

### Highway layout (X 400 to 5,200)

**Cross-section.** One undivided road following the path, which bends gently (never more than 12° off east; curves of 600 m radius or more). Set `road_half_width_metres` to 12.6: the shader then paints three 3.6 m lanes and a 1.8 m shoulder each way with a double yellow centre line, 25.2 m of asphalt. A 2.4 m gravel verge each side, then open grass with boulders, sign posts, lamps and billboards at the desert's scatter density. The grass is driveable and is the way round a pile-up; it costs nothing but the boulders and the line.

Lanes are numbered 1 to 6 from the left edge. Lane centres are 9.0, 5.4 and 1.8 m either side of the centre line.

**Segments.** The highway is cut into 200 m segments. Each holds one set piece, placed 40 to 160 m into it, plus stray wrecks.

| Set piece | What it is | Ways through |
| --- | --- | --- |
| **Clear** | Strays only. | |
| **Pile-up** | 8 to 12 wrecks jammed across every lane and both shoulders in a band 14 to 20 m deep, with one gap. The gap is two lanes wide (7.8 m) before X 2,600 and 5.6 m after, never on a shoulder. | The gap (a drift gate), the grass (a 30 m detour), or shunting through at a cost. |
| **Jack-knifed truck** | A cab (one circle, 1.7 m) and a 14 m trailer on its side (five circles of 1.5 m, 2.8 m apart) lying at 55 to 75° across the road from one edge, covering four lanes. Two to four wrecks crumpled against its upstream side, one stray 20 to 30 m beyond in the open lanes. | The two open lanes and shoulder on the other side, about 11 m. |
| **Queue** | 90 m of stopped traffic. For the first 30 m lanes 1 to 3 hold wrecks nose to tail (four each, 7.5 m apart) and lanes 4 to 6 are open; then 30 m of empty road; then lanes 4 to 6 are full and 1 to 3 open. Before X 2,600 the second half leaves lanes 2 to 4 open, so lane 4 runs straight through. | A flick across three lanes in the 30 m crossover. |
| **Tanker** | A jack-knifed truck whose trailer leaks: a fuel spill 18 to 30 m long and 6 m wide on the downstream side. | As a truck. See fuel spills below. |

Weights by distance:

| X (m) | Clear | Pile-up | Truck | Queue | Tanker | Strays per km |
| --- | --- | --- | --- | --- | --- | --- |
| 400 - 1,000 | only | | | | | 6 |
| 1,000 - 2,600 | 2 | 3 | 2 | 1 | 0 | 10 |
| 2,600 - 5,000 | 1 | 3 | 3 | 2 | 1 | 14 |

Never the same set piece twice running, and a Clear after any three that are not. The segment at X 1,000 is always a Pile-up with its gap on the centre line.

**Strays** are single wrecks standing in a lane: 80% within 25° of the road's direction, 20% slewed 40 to 90°. At least 30 m apart in the same lane and 18 m from a set piece.

**Fixed landmarks.**

- **Toll Plaza, X 2,600.** Four toll islands (one circle of 1.0 m each) across the road 7.2 m apart, making three gates 5.2 m wide and a 3.4 m gate on each shoulder. Booth roofs are gone. Each gate has a breakable barrier arm and is a drift gate: the toll pays the driver. One wreck stands in one gate.
- **Parkway Halt, X 4,600.** See section 6.
- **Exit, X 5,050.** A green gantry sign on two legs off the road, painted arrows, and the path turning right onto a ramp that curves through 90° on a 120 m radius.
- **Fallen Span, X 5,200.** A collapsed overpass: rubble heaps shoulder to shoulder across the road and 60 m beyond each edge. It is the only full-width hard block in the biome and it says the highway is over.

**Fuel spills.** Twelve `PUFF_OIL` slicks in a streak, laid when the car comes within 120 m and laid again if they expire unburnt. The car is not affected by oil today and is not here; raiders slip in it as they do in the car's own Oil Slick. Anything fiery lights it (`SmokeSystem.trigger_heat_at`: molotovs, bomber blasts, the flamethrower, ember kills). Once lit, the biome lays ground fire along the streak for 6 s that burns the car and raiders alike, as a molotov's fire patch does. Tell: rainbow sheen, a dripping valve, a hazard diamond on the trailer.

### The Strip (X 5,200 to 6,400)

The ramp drops onto the **Parkway**: asphalt half-width 7.2 m (two lanes each way, double yellow), a 2.4 m pavement each side. For the rest of the round the Parkway is the path.

Either side are paved lots 60 to 90 m by 40 to 60 m (`lots_paved`), with wrecks parked in rows 16 m apart at 35% of bays, light poles, and loose shopping trolleys. This is open tarmac between the two movements: a place to drift freely and thread gates before the streets close in. Three low ruins stand on it: a gas station (four pump islands of 0.8 m, the canopy a rubble heap behind them, two fuel spills), a roofless diner (walls 2.5 m high, three circles), and a hardware yard with a caged stack of propane cylinders.

At X 6,300 a sign, "WELCOME TO FAIRVIEW · NEIGHBOURHOOD WATCH AREA", and the first checkpoint: one warden, no siren, weak gate on the right.

### Suburb layout (X 6,400 to 21,600)

**The grid** is fixed to the world's axes and is the grid the shader already paints. **Streets** run east-west every 84 m. **Avenues** run north-south every 112 m. Both have asphalt half-width 4.6 m (one lane each way) and a 2.2 m pavement each side, so 13.6 m from one pavement's back edge to the other. The grid goes on to either side as far as the player cares to drive.

**The Parkway** takes over one street at a time. It runs east along a street for 5 to 9 blocks (560 to 1,008 m), turns onto an avenue for 1 or 2 blocks (84 or 168 m), then east again. Each jog goes the opposite way to the last 65% of the time, and the Parkway stays within five streets of the corridor's centre line. That makes about 19 jogs and 38 right-angle corners, one roughly every 25 seconds.

Every Parkway corner is built to be drifted:

- The lot on the **inside** of the corner is empty: a paved forecourt or a pocket park 34 m by 28 m with only a bench, a bin and a sapling. The drift cuts across it.
- The two lots on the **outside** of the corner are set back 12 m instead of 6, with a hedge and a fence in front. An overshoot goes through the fence into the lawn before it reaches the house.
- No checkpoint within 80 m after a corner, and no pinch within 40 m of one.

**A block** is the ground inside four roads, 98.4 m east-west by 70.4 m north-south.

```
            street (east-west)
   ┌──────────────────────────────────────┐
   │ lawn  6 m                            │
   │ [H] g [H] g [H] g [H] g [H] g [H]    │  6 lots of 16.4 m: house 10 m wide, side gap 6.4 m
   │ back yards  16.8 m deep              │
 a │ ====== alley, 8 m wide ============= │ a
 v │ back yards  16.8 m deep              │ v
 e │ [H] g [H] g [H] g [H] g [H] g [H]    │ e
   │ lawn  6 m                            │
   └──────────────────────────────────────┘
            street (east-west)
```

- **Lots.** Six lots of 16.4 m along each street side, twelve to a block. Each has a 6 m front lawn and a building cell 10 m wide and 8.4 m deep, leaving a 6.4 m **side gap** between neighbours.
- **Building cells.** An intact house (two circles of 4.0 m set 1.6 m either side of its centre), a roofless shell (the same collider, walls 1.5 to 3 m), a ruin (one rubble heap, a circle of 4.5 m, no higher than 2 m), or an empty lot (a burnt slab, nothing solid).
- **Side gaps.** Open (a cut-through and a drift gate), blocked soft (a wreck or caravan on the drive, which can be shoved), or blocked hard (a rubble mound, a shed, a garden wall).
- **The alley.** An 8 m lane east-west through the middle of every block, between back fences, open onto both avenues. Sometimes blocked halfway by a rubble heap.
- **Back yards.** Open grass 16.8 m deep, divided by fences on the lot lines. A shed (a circle of 1.7 m) against the alley fence in half of them, a tree in a third. The avenue sides of a block are fence, not wall, so a block can be entered from an avenue anywhere at the price of the fence.
- **Fences** come in 8.2 m panels. They are not colliders. The lot grid says where the fence lines are, so the biome tests the car's movement against those lines, takes 6% of its speed per panel crossed, hides that panel and throws planks. Raiders on screen break panels the same way; raiders off screen ignore them. Broken panels stay broken for the round.

Mix by neighbourhood:

| | Outer Estates | Tract | Inner Ring |
| --- | --- | --- | --- |
| Intact houses | 50% | 48% | 42% |
| Roofless shells | 15% | 17% | 16% |
| Ruins | 17% | 25% | 36% |
| Empty lots | 18% | 10% | 6% |
| Side gaps open, of the 5 on a street side | 2 | 1 | 0.6 on average |
| Side gaps blocked soft | 1 | 1 | 1 |
| Side gaps blocked hard | 2 | 3 | 3.4 on average |
| Alleys open end to end | 85% | 75% | 60% |
| Street pinches per 98 m of street | 0.33 | 0.5 | 1.0 |
| Courts | 1 block in 5 | 1 block in 5 | none |
| Area of a block that is solid | 17% | 20% | 24% |
| Street frontage closed to the car | 60% | 80% | 90% |
| Open cut-through, on average | every 50 m | every 100 m | every 165 m |

In the Inner Ring houses stand in joined pairs with a solid garage between them, which is where the lost gaps go.

**Street pinches.** A rubble mound spilled from a ruin onto the carriageway, or a wreck at the kerb opposite one, narrowing the street. At least 5.2 m always stays open, and pinches are at least 40 m apart. A pinch between two solids is a drift gate.

**Courts.** A stub street 40 m into a block from an avenue, ending in a turning circle 11 m in radius ringed by five houses. The far side always has a footpath 5 m wide between two houses, closed only by breakable bollards, leading to the alley. A court is never a dead end, and it is the best place in the biome to pool smoke (section 4).

**Street furniture.** A stop sign at each corner of a junction and one lamp per junction; lamps every 28 m on alternate sides of the Parkway; a mailbox on 60% of lots; a street tree every second lot on alternate sides; a wreck at the kerb on one lot in four; a wheelie bin on 30% of lots; a hedge along the front of 25% of lots.

**No dead ends.** Rubble never closes a street. Only a checkpoint does, and a checkpoint always has its weak gate, stands at least 30 m past a junction so there is a turn-off before it, and is never built at both ends of the same stretch of street.

**How the route reads.** By day: the Parkway is the only wide road, has the only double yellow line, and has the lamps. Gaps that are open show clear grass to the alley; blocked ones show the blocker from the street. After twilight: working lamps stand only on the Parkway and at junctions, lit windows mark occupied houses, and checkpoints burn oil drums that can be seen from two blocks off. The HUD's path arrow and outpost distance do the rest.

### New scenery to model

In rough order of need: three bungalows (10 by 8.4 m, different roofs, one with a garage door that has an open and a shut mesh), a roofless shell, the fence panel, the semi cab and trailer (box and tanker), the toll island, the barricade (a wreck plated with road signs), the skip, the "ROAD CLOSED" board, the shed, the mailbox, the wheelie bin, the shopping trolley, the pump island, the gantry sign, the bale, and one water tower. Everything else is already in `Props` or `BiomeProps`.

## 3. Raiders

### The Watch

Residents who stayed, organised street by street. Their paint is hi-vis yellow-green and white with orange chevrons, and every roof has an amber beacon (self-lit, so it shows at dusk at no cost). Chevrons are bright enough to catch the car's headlamp at midnight.

They fight the way a suburb allows:

1. **Columns.** They arrive along streets, so they come in files, not rings.
2. **Side-street ambushes.** Packs wait down the next avenue and come out as the car passes the junction.
3. **Garages.** A door flies up and two or three come out across the pavement.
4. **Checkpoints.** A barricade with a weak gate, bottle throwers and a siren that calls the neighbours.
5. **The Clubhouse.** The boss pulls broadside across the street and lets riders out of its side door.
6. **Hedgehoppers.** Through the back gardens, and out of the next gap (section 4).
7. **Mortars.** From the next street, over the roofs.
8. **Bin Day.** A column of bins sent rolling across a junction.
9. **The Night Watch.** At dusk the fast cars take over.

### Variants

Each is a new spec with a new `id` and mesh. Kinds steered in C++ (`bike`, `buggy`, `truck`, `interceptor`) keep their `kind`, so they can only change in looks and in `EnemySpec` numbers; the molotov bike's throwing constants are shared and stay as they are. Kinds already steered in GDScript can change a habit.

Watch vehicles are a little slower and turn a little better than their desert bases, so that most survive a street corner. The Cruiser is the exception on purpose.

| Variant (`id`) | Base | Look | What changes |
| --- | --- | --- | --- |
| **Paperboy** (`paperboy`) | `bike` | A moped with panniers, rider in a hi-vis tabard. Throws half-bricks. | hp 8 → 7. Speed 24 → 22.5. Turn 2.8 → 3.4. Thrown damage 3.5 → 3.0. The pipe mesh becomes a brick. |
| **Wagon** (`wagon`) | `buggy` | A wood-panelled station wagon, mattress on the roof, fence posts for a bull bar. | hp 26 → 34. Speed 18.2 → 17.5. Turn 2.1 → 2.3. Damage 7 → 8. Half-length 1.5 → 1.9. Wreck slides for 2.0 s instead of 1.25, so a dead Wagon blocks a lane for a moment. Scrap 2 → 2.5. |
| **Pickup** (`pickup`) | `truck` | A crew-cab pickup with a snow plough blade and tool racks. | hp 110 → 125. Speed 13.3 → 14.5. Turn 1.2 → 1.4. Front armour 28 → 34, side armour 6 → 2: hit it from the side at a junction. |
| **Cruiser** (`cruiser`) | `interceptor` | An old patrol car with an amber light bar that strobes. | hp 60 → 66. Speed 24.5 → 26 (94 km/h, so a wall takes more than half its health). Turn 1.9 → 2.2. Damage 14 → 15. |
| **Griller** (`griller`) | `firebike` | A moped rider with a barbecue lighter and a crate of bottles. | hp 14 → 12. Nothing else. |
| **Propane Runner** (`propane`) | `bomber` | A golf cart stacked with white gas cylinders. | hp 22 → 28. Speed 21.5 → 19. Fuse 1.35 → 1.1 s. Primes at 9.5 m instead of 11.5. Its blast lights fuel spills. |
| **Jingle Van** (`jingle`) | `drummer` | An ice-cream van with roof speakers and a fibreglass cone. | hp 130 → 150. Rally reach 42 → 34 m. A four-note chime in place of the drum. |
| **Removal Van** (`removal`) | `carrier` | A box van lettered "MOVERS". Its pods are wheelie bins that shake, and hatch into Paperboys. | hp 160 → 170. Nothing else. |
| **Parcel Van** (`parcel`) | `hoarder` | A gold-brown courier van. | Scrap 35 → 40. Nothing else. |
| **The Clubhouse** (`clubhouse`) | `rig`, but steered in GDScript | The committee's motorhome: a long armoured camper with an awning, a satellite dish and a barbecue bolted to the back step. | hp 900 → 1,000. Speed 15.4 → 14.5. Half-length 5.4 → 6.2. Scrap 45 → 50. **New habit: the block** (below). |
| **Garden Mortar** (`mortar`) | `camel` | A quad bike towing a drainpipe mortar on a trailer, the gunner in a deckchair. Lobs paint tins. | hp 190 → 130. Speed 15 → 13.5. Keeps 26 to 44 m off instead of 22 to 40. Blast radius 2.8 → 3.2 m, damage 9 → 10. The pool it leaves is fire and lasts 3 s. **Changed habit:** when a house row lies within its band it stands behind it and fires over the roofs. Smoke on the straight line to the car still makes it lob wide; houses do not. |
| **Bin Day** (`bin`) | `scarab` swarm | Wheelie bins and trolleys rolling four abreast. | hp 9 → 7. Speed 29 → 20. 12 to 18 of them. **Changed habit:** the column runs down the avenue the car is about to cross, through the junction, and on. |

**The Clubhouse's block.** The Clubhouse spawns ahead on the car's street and drives at it. At 70 m it slews across the carriageway and stops broadside, kerb to kerb, leaving only the lawns. Six Paperboys come out of its side door over 3 s. It holds for 8 s, or until the car is 20 m past, then turns and chases. Broadside it shows its side (armour 10) rather than its front (40), and it is standing still in a street where smoke sits: that is the moment to kill it. Because it is steered in GDScript it follows street waypoints and brakes to 8 m/s for corners, below the speed at which walls hurt. From 12:00 it arrives with a Jingle Van behind it.

Urban's boss is also a long vehicle (an armoured city bus that bowls wrecks down an avenue). This one does not bowl: it parks.

No burrower lives here. The ground is paved, and Urban keeps the one that uses the drains.

### Baseline

On a harder footing than the Rainforest and softer than Urban. Suggested for the framework's ladder: raider health ×1.35 and damage ×1.25 against the Desert at the same clock time, with the Desert's growth rates.

### Wave sheet

`field` is the head-count the waves keep alive at the start of the minute, sliding to the next row's by its end, as in `Spawner.WAVES`. This biome's field never goes above 76, which with the specials below keeps the total at or under the 100 the phone can carry.

| Min | Field | Roster (weights) | Also at this time |
| --- | --- | --- | --- |
| 0 | 4 | paperboy 1 | |
| 1 | 12 | paperboy 4, wagon 1 | Wagons. Block parties from 1:05. Parcel Van 1:45. |
| 2 | 20 | paperboy 3, wagon 2, propane 0.5 | Propane Runners. |
| 3 | 28 | paperboy 2, wagon 3, propane 0.7 | Grillers 3:00. |
| 4 | 26 | paperboy 3, wagon 2, cruiser 1 | Cruisers: the field dips. |
| 5 | 38 | paperboy 4, wagon 2, propane 0.8 | First Clubhouse 5:00. Jingle Van 5:30. |
| 6 | 34 | wagon 3, pickup 1.5, propane 0.6 | Pickups: the field dips. Hedgehoppers 6:30. |
| 7 | 46 | paperboy 5, wagon 2, cruiser 1 | Garage ambushes live. Cruiser packs. |
| 8 | 54 | paperboy 3, wagon 2, pickup 1, propane 0.8 | Removal Van 8:00. |
| 9 | 48 | wagon 2, pickup 2, cruiser 2 | Bin Day 9:00. Checkpoints gain sirens. |
| 10 | 62 | paperboy 5, wagon 2, propane 1.0 | Garden Mortars 10:00. |
| 11 | 68 | paperboy 3, wagon 2, cruiser 2, propane 0.7 | |
| 12 | 60 | wagon 3, pickup 2, cruiser 1 | Golden hour. The Clubhouse brings a Jingle Van. |
| 13 | 72 | paperboy 5, wagon 2, propane 1.0 | |
| 14 | 76 | paperboy 3, wagon 2, pickup 1, cruiser 1 | Twilight: lamps and lit windows. |
| 15 | 66 | wagon 2, pickup 2, cruiser 2 | |
| 16 | 76 | paperboy 5, wagon 2, propane 1.1 | |
| 17 | 68 | cruiser 4, paperboy 2, pickup 1 | **The Night Watch.** |
| 18 | 76 | paperboy 4, wagon 2, cruiser 2, propane 0.8 | |
| 19 | 72 | wagon 3, pickup 2, cruiser 2 | |
| 20 - 29 | | Rows 16 to 19 repeat (`WAVES_LOOP = 4`). | Health and damage keep growing. |
| 30 on | ×0.8 | The same four rows, field cut to four fifths (61 at most). | The Groundskeeper, and another every 4 minutes. |

### Quotas

As `Spawner.QUOTAS`: a head-count that grows from `first` to `full`, one more sent `respawn` seconds after the field falls short.

| Kind | From | First | Full | Full at | Respawn | Warning |
| --- | --- | --- | --- | --- | --- | --- |
| griller | 3:00 | 1 | 4 | 14:00 | 6 s | none |
| jingle | 5:30 | 1 | 2 | 14:00 | 22 s | first time |
| hedgehopper | 6:30 | 1 | 4 | 16:00 | 14 s | first time |
| removal | 8:00 | 1 | 2 | 16:00 | 26 s | first time |
| mortar | 10:00 | 1 | 2 | 20:00 | 18 s | first time |

Hedgehoppers are only sent while the car is on the grid (X past 6,400). At most four bin pods alive. Total alive at the worst: field 76, specials 14, pods 4, wardens 4, a boss and its van: 100.

### Events

| Event | When | What |
| --- | --- | --- |
| **Parcel Van** | Every 105 s from 1:45 | The Scrap Hauler chase, unchanged. |
| **Block party** | Every 65 s from 1:05 | A pack of Paperboys, `4 + minutes × 0.75`, at most 16. From 3:00 every third is a Griller party of 3 to 6. From 7:00 another third are Cruiser packs of 3 to 6. Once the Night Watch is on, every party that is not Grillers is Cruisers. On the highway a party comes up the lanes from behind in file. In the suburbs it is a **side-street ambush**: the warning arrow points at the junction one or two ahead on the car's street, the pack is placed 40 m down that avenue and let go when the car is 60 m short of the junction. If the car turns off first, the pack is released anyway and chases. |
| **Boss** | Every 165 s from 5:00 | The Clubhouse. From 12:00 with a Jingle Van. |
| **Bin Day** | Every 80 s from 9:00, only while fewer than 80 are alive | 12 bins, one more each minute to 18. Waves pause while the bins are rolling. A 3.5 s warning and a rumble. |
| **Garage ambush** | By place, from 7:00 | Below. |
| **Checkpoint** | By place | Below. |
| **The Night Watch** | 17:00 | A siren across the suburb and a one-line banner. Parties become Cruisers, every checkpoint gains a bottle warden, and every Cruiser's bar goes from amber to red and blue. |

### Garage ambush

A garage is a Drop Pod fixed to a house. Urban's shutters (its section 3.4) are the same thing fixed to a street wall, and the two should be one piece of code with two door meshes.

- **Where.** Tract: one house in 14. Inner Ring: one in 10. None in the Outer Estates. By day the house has a Watch sticker on its garage door; after twilight its window is lit. Both can be learned.
- **Armed** when the car comes within 45 m along the street, from 7:00, and not while 90 or more are alive. Once per house per round.
- **Told by.** The door rattles, light shows under it, an engine revs, and an amber ring on the drive shrinks for 3.0 s.
- **Then** the door flies up and two raiders come out at 14 m/s across the pavement (three after 12:00): Wagons and a Paperboy.
- **Answers.** The door is a pod: smash it with the car, smoke or a weapon before the ring closes, for scrap, and nothing comes out. Or lay smoke on the drive, which is a pocket (section 4): they come out blind and cross the street into the house opposite.

### Checkpoint

The Watch's fixed position: a home-made barricade across a street with a crew on it. Urban's roadblock (its section 4.2) is the hard version of the same idea, built in front of the car as it drives and walled in on both sides. A suburban checkpoint stands where it has always stood, can be seen coming, and has lawns and blocks around it. The barricade pieces, the weak gate and the HUD marker should be built once for both.

**Where.** Fixed sites laid out with the chunk, so they are the same every time a place is revisited in a round.

- On the Parkway: one every 600 to 900 m, about twenty in all, never within 80 m after a corner. The first, at X 6,300, has one warden and no siren.
- On other streets and avenues: one stretch in 8 in the Outer Estates, one in 5 in the Tract, one in 3 in the Inner Ring.

**Built from**, across the 25.6 m between two house fronts (31 m on the Parkway):

- **Centre:** two barricades nose to tail across the carriageway (wrecks plated with road signs; three circles of 1.3 m each, hard, not shovable).
- **Sealed end:** a skip on the pavement (a circle of 1.9 m) and a rubble mound on the lawn up to the house.
- **Weak gate:** at the other end, 5.6 m wide, closed by two striped "ROAD CLOSED" boards between two burning oil drums (the existing breakable scrap barrels). Boards break like fence panels but cost 20% of the car's speed and 4 health; a Ram Plow pays nothing. The gate is a drift gate: taken sliding with hot tyres it pays the gate's XP and the boards cost nothing.
- **Beyond the gate**, the last of the lawn is filled by a hedge and a wreck that can be shoved.
- A cache of 5 or 6 scrap behind the barricade.

The weak gate is on a random side. Raiders treat the barricade as solid and the gate as open, so a pack following the car squeezes through 5.6 m.

**Crew.** Wardens (`warden`): people in hi-vis standing on the barricades. A new kind with speed 0, radius 0.9, hp 26, scrap 3, killed outright by any ram. They are ordinary enemies, so smoke, weapons and scrap all work on them with no new code. They appear when the car comes within 150 m and are withdrawn, not killed, when it is 260 m away.

- **Two bottle wardens.** Each lobs a molotov (`TrainSystem.lob_molotov`) at where the car will be in 0.8 s, from 8 to 34 m, every 3.2 s, the first one second after seeing the car. 5 damage and a 3.6 s fire patch, the train's numbers. With clear sight it lands within 1.6 m; with smoke on the line (`obscuration_along_ray` above 0.25) within 9 m. Standing in smoke (`blind` at 0.65) they cough and cannot throw.
- **One siren warden, from 9:00.** While the car is within 70 m and in sight it cranks a hand siren: a rising wail and a red ring pulsing over it for 1.5 s, then three raiders of the current roster arrive from the nearest avenue on the far side of the checkpoint. Every 8 s, three times at most per checkpoint. Smoke on it stops the crank.
- **Once the Night Watch is on:** a third bottle warden.

**Told by.** A threat marker at 150 m. Amber barrier lamps and the oil-drum fires, visible from two blocks at night. The siren.

**Answers.**

- **Turn off.** There is always a junction at least 30 m before it. Round the block is about 200 m.
- **Take the gate sideways.** A drift through it is paid.
- **Break the boards** and pay the speed.
- **Smoke it.** The 12 m either side of a barricade is a pocket. A cloud laid against it stays ten seconds, and wardens have 26 health.
- **Shunt the wreck** at the far end of the gate.
- **Cork the gate behind.** Everything chasing comes through one 5.6 m hole.

### Where raiders are put, and what steering needs

Raiders must be spawned on ground they can drive off. The spawner asks the biome for the point:

- **Highway**: on the road, 115 to 140 m from the car: 55% behind, 30% ahead and oncoming, 15% out on the verge.
- **Suburbs**: where the 115 to 140 m ring crosses a street or avenue centre line (ten to fourteen points). Ahead 45%, to the sides 35%, behind 20%. Facing along the road toward the junction nearest the car.

The C++ steering chases the car directly and swerves round circle colliders by casting rays 9 to 26 m ahead (`World.steer_around_obstacles`). That is enough for streets provided the layout keeps three promises, which the rules in section 2 do:

1. **Every solid mass is convex and at most one street side long.** A raider that meets a house row slides along it and comes out at an avenue or a gap within 98 m. Seen from the car this reads as raiders taking the next street and cutting in at the junction.
2. **Nothing is a pocket for a raider.** No dead ends, courts always have their footpath, alleys open at both ends.
3. **Fences are not obstacles to raiders.**

Two cheap safety nets in GDScript, checked for a few raiders each frame:

- **Re-seating the lost.** A raider more than 25 m from the car that has moved less than 4 m in 3 s, and is not netted, frozen or blinded, is stuck. If it is off screen it is put back on the spawn ring, as `RECYCLE_DISTANCE` already does for raiders left behind. If it is on screen its `avoid_side` is flipped. Urban asks for the same thing (its rule 4 in 3.2); build it once.
- **Street queries.** "Which street or block is this point in", "which junction next from here to there", "the nearest point on a road". Urban's build notes ask for these by name (`street_at`, `steer_point`, `spawn_point`, `clamp_to_street`); the suburbs need the same ones, plus "which openings does this side of this block have" for section 4. The grid is regular, so each is arithmetic and a short search, not a navmesh. Only the GDScript-steered kinds use them: the Clubhouse, Hedgehoppers, Mortars, vans and the nemesis.

## 4. What only the suburbs have

One rule and one enemy. Both exist because the blocks here have a soft inside: gaps, gardens and alleys that the city does not have and the open country does not need.

### Smoke in streets

The layout gives every point a **shelter** value:

| Place | Shelter |
| --- | --- |
| Highway, Strip, car parks, empty lots, back yards, the rail corridor | 0 |
| The Parkway | 0.25 |
| Streets and avenues between house rows | 0.5 |
| **Pockets:** alleys, side gaps, court circles, garage drives, 12 m either side of a checkpoint | 1.0 |

Tyre smoke emitted at shelter `s` gets, at the moment it is emitted (in `main.gd`'s `_emit_tyre_smoke`):

- lifetime × (1 + 0.8 s): 7.7 s in a street and 9.9 s in a pocket, against 5.5 s in the open;
- growth × (1 − 0.3 s), so it stays thick rather than spreading thin;
- rise × (1 − 0.5 s), so it lies on the ground;
- the part of its fling that points across the street × (1 − 0.6 s), so a drift down a street leaves a long ribbon along it.

This is the same hook the Rainforest uses for still air under trees (its section 4.1), with a fourth number. Urban does not use it: its streets are walled, and a cloud fills one without help. Here the houses stand apart, so the smoke needs the help and the player needs to know where the pockets are.

What it gives the player:

- **A corner stays corked.** A drifted Parkway corner is smoked for the next eight seconds, and the file coming round it drives into it.
- **Lap the block.** Out of the street through a gap, along the alley, back in at the avenue: about 200 m, eight seconds, and the car is behind the pack with the first cloud still standing in front of them.
- **The court.** Drive in, turn a full circle in the turning circle, leave by the footpath. The pack follows into a bowl of smoke that lasts ten seconds.
- **Doors can be shut.** Smoke in a side gap or on a garage drive stays for ten seconds. That is what answers the Hedgehopper.
- **Walls finish what smoke starts.** A blinded raider between two house rows hits one of them.

The smoke simulation is native and does not know about walls: puffs drift with the wind and pass through houses. That is accepted. Shelter is the whole of the effect.

### Hedgehopper

Something is keeping pace through the back gardens.

A Hedgehopper never uses the street. It runs the yards on the other side of the house row, level with the car, and comes out of a gap between two houses at full speed, across the lawn, into the car's side. The gaps and alleys are the player's way out of a street; the Hedgehopper makes every one of them a door that something may come through.

**Look.** A stripped ride-on mower with a motorbike engine, the deck gone and a hedge-trimmer bar 1 m long sticking out of each side at axle height. The rider wears ear defenders and a visor. A single headlamp. 2.2 m long, 1.4 m tall.

**Spec** (`hedgehopper`, steered in GDScript as the specials are). Radius 1.2, hp 42, speed 26, accel 18, turn 2.8, grip 3.0, mass 0.5, scrap 5, half-length 1.1, half-width 0.7 (1.7 with the bars, for hitting the car). Contact damage 12. No armour.

**Doors.** A door is an opening in the house row beside the car's street, on the Hedgehopper's side: an open side gap, an empty lot, the footpath of a court, or (when the car is on an avenue) the yard fence itself. Gaps blocked by a wreck, rubble or a shed are not doors.

| State | What it does | Leaves when |
| --- | --- | --- |
| **Shadow** | Drives the back-yard band of the house row beside the car's street (8.4 m behind the houses), holding a point 25 to 35 m ahead of the car. Fence panels break as it goes through them and it throws a plume of grass and planks 3 m high. Sheds and trees it steers round with `drive_toward`. | It has a door. |
| **Pick** (every 0.4 s while shadowing) | Takes the nearest door 20 to 50 m ahead of the car. Reads smoke at the door's mouth and middle with `SmokeSystem.sample_density`. At 0.35 or more it **balks**: it marks that door off for 6 s and takes the next. If no other door lies within 60 m it comes through the smoke anyway. | A door is chosen. |
| **Set** | Stops at the garden end of the door, facing the street. | The car is 0.8 s from drawing level with the door. |
| **Lunge** | The tell lasts 0.8 s: the hedge at the mouth shakes, an amber chevron is drawn across the lawn from the gap to the kerb, and the engine note jumps. Then it comes out at 28 m/s, aimed at where the car will be. About 1.6 s from the first shake to the hit. | It hits, or crosses the street. |
| **Hit** | 12 damage, times the damage scale. The car is shoved sideways at 8 m/s, toward the far kerb and the houses behind it. | |
| **Miss** | It carries on across the street. If it reaches the far house row it loses half its health and sits stalled on the lawn for 1.2 s. Then it goes into the gardens on that side by the nearest door and shadows again. | 5 s before it may lunge again. |

A Hedgehopper more than 60 m behind the car is re-seated in the yards ahead. They do not appear on the highway or the Strip, where there are no gardens.

**Told by.** Before it is ever seen: the plume moving along behind the roofs, fence panels going over one after another, a two-stroke that keeps level with the car, and after twilight a single headlamp beam crossing the gaps. Behind a house it shows as the grey silhouette every raider shows behind scenery. The first of a round gets a HUD marker.

**Answers.**

- **Shut the door.** Swing the tail at a gap's mouth in passing. The gap is a pocket, so the smoke stays ten seconds: the Hedgehopper balks and has to take the next door, and if it has no other, it comes through blind and thin-skinned into smoke at its thickest.
- **Count the doors.** Only open gaps are doors, and they can be seen from the street. In the Inner Ring there may be one on a whole side. Along a row with none it cannot reach the car at all.
- **Make it miss.** It aims at where the car will be. Brake or swerve to the far kerb inside the 0.8 s and it goes past the nose into the house opposite, and is stalled on the lawn with half its health.
- **Put something in the way.** A wreck shunted across the gap's mouth shuts it for good. A raider between the gap and the car takes the hit.
- **Go in after it.** In the yards it runs a straight band and is busy with fences. A mine in the alley, a rocket, or the car's nose: it weighs half what the car does.
- **Use the far side.** It shadows on one side at a time. Hug the other kerb and its lunge has 8 m further to come.

**What it does to the driving.** It makes the player read the house row instead of the road: which gaps are open, which side the plume is on. It makes sealing gaps with smoke a habit, which is also what protects a street from being flanked. And it makes the cut-throughs a contested place rather than a free exit, without closing them. That is the lesson the nemesis examines.

**Cost.** At most four alive. Each is one `drive_toward` call a frame, two smoke samples every 0.4 s, and the fence line test that the car already has.

## 5. The nemesis: the Groundskeeper

At 30:00 the lamps are out and the Watch stand back on their lawns. What comes down the street is the thing that kept the verges.

**Look.** A tractor unit the size of a house: 10.5 m long, 4.2 m wide, 4.2 m to the cab roof, in municipal green and hazard yellow gone to rust. Across its front a **gang-mower deck**: a centre reel 8.4 m wide, and a wing reel on each side that folds down in a street to make 13.6 m of helical blades throwing sparks off the asphalt and both pavements. Above the deck a wide **intake hood** with an orange beacon. At the back an **engine cowl** two metres across under a tall exhaust stack. Four floodlights on a roll bar (the existing lamp beams). The driver sits high in an open cab in a wide-brimmed hat and ear defenders, and never looks round.

It is its own system in a new file, as `TrainSystem` is, not a member of the enemy pool.

### How it moves

It keeps to the roads. It plans along the street grid to the stretch the car is on, replanning twice a second. 27 m/s on a straight, slowing to 11 m/s to turn at a junction. To reverse along a street it must make a three-point turn that takes 4.5 s, with a reversing bleeper.

**In a street it fills the road and both pavements.** What is left is the front lawn on each side: 6 m of grass with a tree every second lot, mailboxes, hedges and the odd wreck. It can be passed there, barely. The other ways clear are a junction, a side gap, an empty lot, or the block's alley.

If the car is still on the highway it chases directly over open ground with its wings up. The centre reel spans two lanes.

### What it does

| Pattern | What happens | Tell | Numbers |
| --- | --- | --- | --- |
| **The Cut** | The deck's front face destroys what it touches: raiders (no scrap), fences, trees, mailboxes. It throws the car back. The hull's sides and rear are a wall. | It is fourteen metres of sparks with floodlights on it. | 70 damage to the car, thrown at 14 m/s. |
| **Intake** | Smoke within 22 m ahead of the hood, in a 70° cone, is drawn in and held in a ball at the hood: `SmokeSystem.shockwave` there with a negative speed (−2.6, every 0.1 s). Nothing laid in front of it reaches its flanks, its rear, or the raiders behind it. Inside 14 m the car is drawn in too. | A howl. Streaks on the ground running into the hood. | Pull on the car 6 m/s². |
| **Bale** | When the car is 25 to 90 m away and not in the cone, on any street, it compacts what the deck has eaten and lobs it at where the car is heading. The bale stays where it lands as a loose body the weight of a wreck. | A two-second thump of the compactor. A ring on the ground, fixed for its last second, as a sandworm's. | Every 5 s. Flight 1.4 s. 35 damage within 4 m and a 10 m/s shove. Six bales at most; each lasts 30 s. Not while jammed. |
| **Backfire** | The car within 11 m of its rear when it is not jammed. | A 0.8 s ring round the stack, and the stack glows. | 30 damage within 9 m and a 12 m/s shove. Every 4 s at most. |
| **Marshal** | Raiders within 50 m of it carry the Jingle Van's rally: faster, never staggered. | The beacon's light on them. | The waves go on at four fifths. |
| **Jam** | The reels cut grass, fence and raiders. They do not cut cars. Each **heavy thing** that goes under the deck is a bite: a loose wreck, a bale, a Pickup, a van. A Propane Runner is two, because it goes off in the reels. At three bites the deck jams. | Each bite: a shriek, a gout of sparks, and one of the three reels glows red and stays red. A bite cools after 12 s without another. At three: one second of horn. | Jammed for 8 s: it stops dead, the reels grind backwards and cut nothing, the intake stops, and **the engine cowl lifts**. |

**Health.** 3,200 before scaling, multiplied by the raider health scale at the moment it appears: about 33,600 at 30:00. The open cowl (radius 2.2 m) takes full damage from smoke and weapons. Outside a jam, hits on its rear third do 15%, and hits anywhere else do nothing.

**Where the bites come from.** One lot in four has a wreck at the kerb, so a block's length of street holds about six. Clipping one's tail as the car passes spins it into the road behind, in front of the deck; that costs what shunting a wreck always costs, less with a Ram Plow or a Back Dash. Its own bales count, and they lie where the car was heading. Pickups and vans come to the car of their own accord, and a Propane Runner that the car sidesteps runs on into the deck.

### Why it is nearly unbeatable

- The weapon is smoke, and it eats smoke. Nothing laid in front of it lasts, including the cloud that was keeping the raiders off.
- The front and sides take no damage at all, and the front kills.
- In a street it is a wall coming at 27 m/s. The car is faster on a straight and slower through a corner; it does not lose time at corners that are driven badly.
- Jamming it means hitting three wrecks on purpose, within twelve seconds, while running from it, and each one costs speed and health.
- When it jams its cowl is on the far side of it. Eight seconds have to cover the way round.
- An ordinary build takes about a hundredth of its health in one jam.
- Four minutes later there are two.

### Each copy

A copy arrives every 4 minutes whether or not the others are alive. Each has 35% more health than the last, on top of the health scale at its own arrival.

| Copy | Arrives | What is new |
| --- | --- | --- |
| 1 | 30:00 | As above. It hunts the stretch of street the car is on. It appears 300 m ahead on the car's street, coming toward it. |
| 2 | 34:00 | 29 m/s. Bales in threes, fanned 10° apart. It hunts the junction the car will reach next, so the two close a street from both ends. |
| 3 | 38:00 | It leaves the roads. With its wings up (5.6 m with the centre reel half folded) it takes alleys and side gaps at 16 m/s, flattening fences and sheds. Houses still stop it. A block's alley is no longer shelter. Bites cool after 8 s. |
| 4 | 42:00 | Intake reach 30 m, pull on the car 9 m/s², jam cut to 6 s. It takes the far end of whatever stretch copy 1 is entering. |
| 5 on | every 4 min | The four roles in turn, 35% more health and 5% more speed each time, to 32 m/s at most: just under the car. From copy 5 the Cut also rises by 10 a copy, from 70 to 110 at most. |

### How a maxed build with deep Knowledge wins

The fight is the round played back at night: the highway taught how to move a wreck, the streets taught where the gaps are.

1. **Choose the street.** A stretch with wrecks at the kerb is an arena; one without is only a place to be caught. The Parkway and the Inner Ring have the most.
2. **Feed it three.** Clip each wreck's tail so it spins into the road rather than stopping the car. A Ram Plow (and Juggernaut above all) makes the shunt free; a Back Dash knocks a wreck aside for nothing. Lead it over its own bales. Let Pickups come.
3. **Read the reels.** Two red means the next wreck is the one. At the horn, turn.
4. **Get behind it.** Past it on the lawn, since a jammed deck cuts nothing and is only a wall; or through a gap and along the alley. Top Speed, Acceleration and a nitro tank are what fit this inside eight seconds.
5. **Pour it on.** Drift a ring round the tail. The cowl is standing in a street, where smoke sits, and with the intake stopped nothing takes it away. A rich two-smoke build does most of the work; Toxic keeps corroding after the cowl shuts. Add rockets, the gun, grenades, mines under the tail.
6. **Leave at the second horn.** Backfire guards the rear the moment the reels clear.
7. **Max Health** decides how many mistakes with the deck the run can take: a base 100 survives one hit of 70 and not a second, and 170 survives two. It also pays for the shunts.
8. **Handling and Tyre Heat** decide how much smoke one ring round the tail lays down.

Tune its health so that a maxed build with a deep Knowledge tree needs six to eight clean jams, about three and a half minutes: just inside the four before the second arrives. A typical build at minute 30 should need more than twenty-five.

The final boss in Hell is stalled by feeding it smoke. This one is stalled by feeding it cars, and smoke is what is done to it afterwards; keep the two apart when tuning.

Killing one pays as `design/PLAN.md` says: a scrap jackpot at once, bonus points at the next outpost, and `urban_path` and `urban_rail` unlocked as starting points.

## 6. The railway

**The line.** It leaves `suburban_rail`, which stands about 3 km to one side of `suburban_path` (called north here; `Route` picks the side), and runs east-south-east over open scrub past rusted car-carrier wagons on a siding. It meets the highway at X 4,600.

**Parkway Halt (the junction depot, X 4,600).** A commuter station where the line crosses the highway on the level. Per the plan it is empty: no hoard. It has the footprint and colliders of today's depot (`Rails.DEPOT_COLLIDERS`), dressed as a platform shelter, a signal box and a water tank, with a park-and-ride lot beside it full of wrecks in rows. The level crossing has breakable barrier arms and a pair of red lamps. For a driver who started at the rail outpost this is where the highway is first seen, with 600 m of it left.

**Through the suburbs.** East of the Halt the line turns to run along the north edge of the grid, 1.5 to 3 km from the Parkway, in a corridor 24 m wide between back fences: the track on low ballast, 10 m of gravel either side, chain-link fence (breakable, as garden fence) and then back yards. Every third avenue (336 m) crosses it at a level crossing with arms, bells and lamps. It ends at `urban_rail`.

**Driving it.** The corridor is a straight run with no corners and nothing solid in it: the fast, simple way east. It gives up what the streets give: no corners to cork, no shelter, and so thin smoke. The fences either side are the way out, and the yards behind them are where Hedgehoppers run.

**Depots.** Suburban depots are commuter halts with the same footprint and the same rule: a scrap hoard and a repair crate, each richer than the last, about every 4.2 km (four of them east of the junction). The hoard is stacked on the platform.

**The War Train here.** The same train, with three differences that belong to this biome:

- **Crossing bells.** When a train is within 300 m of a level crossing its bells ring and its lamps flash. This is a warning nothing else in the round gives, and both keepers mention it.
- **The fence breaks contact.** In the suburbs the crew cannot see past the corridor: a car more than 14 m from the track centre, on the yard side of the fence, is not fired on by gunners or throwers. The gun still shells it, as it does anything more than 66 m off. This is a distance test, not a sight test.
- **It sets riders down.** Passing a level crossing within 150 m of the car, the flatbed drops four Paperboys there. Once per crossing, and not more than once every 20 s.

## 7. The two outposts that open into this biome

Both stand where the forest stops. They are opposites: one bright, cool, tiled and quick; the other dim, warm, glazed and slow.

The fifteen keepers and garages were edited as one set after the briefs were written; `design/CAST.md` has the whole cast and says how each differs from the ones most like it. This pair needed the least change. No other garage is a car wash or a loading dock, and no other keeper is a salesman or an announcer. There is no tally board, turntable, lever frame or signal apprentice here, and after the edit there is one of each at most in the whole set.

### `suburban_path`: Mile Zero Car Wash

**The garage.** The wash bay of a highway service station, the first building of the old world on this road. A tunnel 16 m long, 7 m wide and 5 m high, and the car sits in the middle of it on the conveyor track.

- **Architecture.** A straight tunnel with a roller door at each end. Three stainless steel arches cross it, the wash gantries, with spray bars. Two tall roller brushes stand either side of the car, their blue felt strips hanging still, and a curtain of rubber strips hangs across the entry.
- **Materials.** White and aqua wall tile with cracked and missing squares, a wet concrete floor with a drain channel and yellow guide rails, brushed steel, translucent corrugated roof panels gone green at the edges.
- **Props.** A price board: BASIC, DELUXE, SUPREME, THE WORKS, with every price painted out. A vending machine with its front levered open, a rack of mismatched tyres, a wall of faded air fresheners, chamois leathers on a line sorted by size, a row of squeegees on hooks, and a cork board pinned full of loyalty cards, each with one stamp.
- **Light.** Soft cool daylight through the roof panels, and one pink neon sign that says OPEN with the N flickering. Wet reflections under the car.
- **Through the door.** The on-ramp rising to the highway, a green gantry sign, a billboard, the first wreck standing in lane two, heat haze. Through the rear door the last trees of the rainforest with a vine already across the kerb.

**The keeper: Wendell "Suds" Pryce.**

- **Role.** Proprietor. He was the valet here; the owner drove up the highway one morning and Wendell kept the place open.
- **Age.** 36.
- **Look.** Tall, narrow and immaculate in a place where nothing else is. A pressed white short-sleeved shirt with SUDS stitched over the pocket, a clip-on bow tie, yellow rubber gloves to the elbow, a squeegee in a holster on his belt. Dark brown skin, a pencil moustache, hair parted with a ruler. Mirrored aviators that he takes off to look at the car and puts back on to look at the driver.
- **Temperament.** Bright, fussy, proud. A salesman with nothing to sell, so he sells anyway. Dirt on the car offends him personally. Brittle under it: he cleans because cleaning is the part of the day that works.
- **How he stands to the drivers.** Commerce. A driver is a customer, and the car is the customer he actually cares about: he looks at it first and longest. He is the only keeper who is selling something, and the only one who would be put out to be thanked instead of paid.
- **How he talks.** Fast patter, in packages and upgrades ("that's the Deluxe; for the Supreme I'd do the arches"). He narrates what he is doing to the car. He never asks the driver a question he cannot answer himself in the next breath.
- **What he wants.** Repeat business. Every driver gets a loyalty card and one stamp; the tenth wash is free, and nobody has had a second. He does not want news from the east or word of anyone: he wants a second stamp on one card, and, once, to see a car leave clean and come back clean.
- **Portrait.** Head and shoulders, turned a little, one gloved hand raised mid-gesture with a chamois in it, smiling with every tooth and not with the eyes. The pink neon rims one cheek and shows as two bars in the aviators; cool aqua tile out of focus behind. Crisp, flat brushwork in the shirt and gloves, looser in the face. White, rubber-glove yellow and aqua, with the pink as the only warm note. A single bead of water on the moustache.
- **Sample lines.**
  - "Welcome to Mile Zero! That's forest on your sills, that's forest in your arches, and I don't know what that is. We'll call it the Works."
  - "Tarmac from here. Out on the lanes the wind has your smoke before you've finished making it. In among the houses it sits. I'd remember where I left it, personally."
  - "Your card. One stamp. Ten and the tenth is free. I've a very good feeling about you; I had one about the last one too."
- **His twelve conversations, by subject.** The price board. The loyalty cards. How to clip a wreck without stopping ("tail, never nose"). The toll plaza ("it pays you now"). The Watch, who were his best customers and never tipped. Why smoke sits between houses. What keeps pace in the back gardens. The crossing bells. The Night Watch. The owner, and the morning he left. What the tenth wash would be. The engine he hears start up at midnight, and how clean its blades are.

### `suburban_rail`: Vine End Motorail

**The garage.** The loading dock of a car-carrying holiday train: the place where families once drove onto a wagon and were taken, car and all, to the coast. The car stands at the buffer-stop end of the dock, nose toward the ramp of a double-deck car-carrier wagon whose upper deck is folded down to meet it.

- **Architecture.** A long platform under an iron-and-glass canopy on slender columns, open at the sides, 30 m by 12 m and 7 m to the ridge. At the head of the dock a timber booth with a sliding window, the announcer's box, with a horn loudspeaker on its roof. The forest has taken the west end: vines run along the canopy's ribs and hang through the missing panes.
- **Materials.** Cream and maroon paint peeling off cast iron, wired glass gone amber with age, herringbone brick underfoot worn in two tracks by tyres, the wagon's galvanised deck plates and chains.
- **Props.** Enamel holiday posters in a row, sun-bleached to pinks and pale blues: a beach, a pier, a lighthouse, "TAKE THE CAR. LEAVE THE DRIVING." A split-flap departures board showing one destination and no time. Luggage trolleys. Wheel chocks and ratchet straps hung on pegs. Along the booth's wall, shelves labelled LOST PROPERTY, full and tagged: a child's bucket, a thermos, single gloves, a steering-wheel cover, a pair of sunglasses. On the booth's counter a telegraph sounder with a knitted tea cosy over it: the line's wire comes through here, and she finds the clicking common.
- **Light.** Daylight through the glass, broken into a grid of soft amber squares that lies across the car and moves if the camera does. A green cast from the vines at one end. One warm bulb in the booth.
- **Through the open end.** Past the wagon, two rails running dead straight east across scrub to a level crossing, a semaphore signal with its arm raised, a water tower. Very small on the horizon, a billboard.

**The keeper: Marguerite "Tannoy" Dunmore.**

- **Role.** Announcer and dock mistress. She called every departure from this booth for forty years and has not stopped.
- **Age.** 63.
- **Look.** Short, round and upright. Pale, powdered skin, a great deal of silver hair pinned up under a maroon pillbox cap with a gold band, half-moon glasses on a bead chain, coral lipstick put on carefully. A maroon uniform jacket with brass buttons over a hand-knitted cardigan. An old stalk microphone on a heavy base, always within reach, and a brass hand bell.
- **Temperament.** Unhurried, gracious, a little grand, a little deaf. Entirely at ease. Nothing has surprised her since the trains stopped, and that did not surprise her much.
- **How she stands to the drivers.** Ceremony. A driver is a passenger, and a passenger is someone to be announced, advised and reunited with their belongings. She does not teach, count or sell. Of the seven railway keepers she is the one who behaves as if the railway were still a public service.
- **How she talks.** In announcements. Whole, rounded sentences with a rise at the end, the important word said twice. She addresses the driver as "the passenger" and the car as "your vehicle". When she is moved she drops the voice for half a line and then picks it up again.
- **What she wants.** To give things back. Every visit she takes something off the Lost Property shelf and asks whether it is the driver's, because it was the last one's, or might have been. What stays unclaimed long enough she labels and sends on down the line with the next wagon that will take it, as the rule book says. And, once, to announce an arrival: forty years of departures went out over that loudspeaker and the arrivals were always somebody else's board.
- **Portrait.** Head and shoulders, full face, leaning slightly toward the microphone at the lower edge of the frame, eyes raised over the half-moon glasses to the viewer, mouth just open to speak. An amber square of canopy light across one side of the face and the cap's gold band; the warm booth bulb behind. Soft, blended paint in the face and hair, the maroon jacket in a few broad strokes. Maroon, cream and amber, with coral at the lips and a vine's green in one corner.
- **Sample lines.**
  - "The passenger is advised that this service calls at Parkway Halt, and after that at wherever it can. At wherever it can. Mind the gap between the houses."
  - "Should the passenger hear bells at a level crossing, the passenger is reminded that the next train does not stop. Please stand behind somebody's fence."
  - "One pair of sunglasses, gentleman's, left on the dock. Not yours? No. They never are. I'll keep them on the shelf, dear."
- **Her eight conversations, by subject.** The departures board and its one destination. The posters, and which beach was real. Lost Property, and where it goes when nobody claims it. The crossing bells and the train that does not stop. The fence, and why its crew cannot see over it. The halts down the line and what is left on their platforms. The last holiday train she loaded. The announcement she has ready for midnight.

## 8. Build notes

### Reuse, and what is new, cheapest first

**Tables and numbers only.**

1. The wave sheet, quotas and events as data.
2. The variants that are a new spec and a new mesh: Paperboy, Wagon, Pickup, Cruiser, Griller, Propane Runner, Jingle Van, Removal Van and its bins, Parcel Van.
3. Highway wreckage: the existing `wreck` prop placed by the set-piece rules, with `road_half_width_metres` at 12.6.
4. Bin Day: the scarab swarm with a new mesh and its heading taken from the avenue.

**New, small.**

5. Smoke shelter: one function on the layout and the Rainforest's hook where tyre smoke is emitted.
6. The grid generator: lots, cells and gaps placed as existing props and circle colliders, with gates tagged by the generator.
7. Fences: one multimesh per chunk and a line test against the lot grid.
8. Spawn points on roads, and re-seating the lost (shared with Urban).
9. The Garden Mortar's standing rule and its fire pool.
10. Garage ambushes: Urban's shutter with a garage door mesh.
11. New scenery (the list in section 2).

**New, medium.**

12. **Hedgehopper**: a specials-style state machine using `drive_toward`, `sample_density` and the block's list of openings.
13. **Checkpoint**: a site in the generator, the warden kind, the lob through `TrainSystem.lob_molotov`, the siren's spawns. Pieces shared with Urban's roadblock.
14. The street queries, and the Clubhouse on top of them.
15. The Parkway's staircase and its corner lots.
16. The railway's corridor, level crossings and halts, and the three War Train differences.

**New, large.**

17. **The Groundskeeper**: its own system, as the train is.

**Cut from the bottom if time is short**, in this order: fuel spills, the Toll Plaza, courts, the mortar's roof rule, riders set down at crossings, sirens at checkpoints, the third and fourth nemesis roles (later copies then repeat the first two with more health and speed).

### What cannot be done without C++, and what the brief does instead

- **Smoke stopped by walls, or a wind that differs by place.** The puff simulation is native. Shelter is applied at emission, and puffs passing through houses is accepted.
- **Native raiders following streets.** They chase directly and swerve. The layout is kept convex and free of pockets, and the lost are re-seated.
- **Per-variant molotov-bike numbers.** They are shared constants. The Griller changes only in health and looks.
- **Removing smoke.** Nothing in GDScript can delete a puff. The nemesis's intake pulls smoke to its hood with a negative `shockwave` and holds it there.

Two things to check before building on them:

- Whether native wall-impact damage applies to GDScript-steered kinds. If it does, anything large must brake below 30 km/h for corners, as the Clubhouse is specified to, and the Hedgehopper's own loss of half its health on a miss should be left to the native rule.
- Whether `shockwave` with a negative speed behaves as an inward pull in practice. The code adds `spd × (1 − dist/reach)` along the outward direction, so it should. If it misbehaves at the centre, clamp the pull to puffs more than 1.5 m out.

### What this biome needs from shared systems

**World and route**

1. **The path as geometry the biome can query**: position and direction at a distance along it, and distance along it for a point. The highway's set pieces, the Parkway and the exit are all placed by distance along the path.
2. **Road paint that follows the path.** Today the highway look paints one road north-south through the origin and the suburban look paints one width of road everywhere. Needed: the highway painted along the path with the highway profile (half-width 12.6), and the Parkway painted over the grid at half-width 7.2.
3. **A per-biome chunk layout hook** in place of the desert scatter, with access to what `World._place` does: props, circle colliders, rooted props, reserved clearings, scrap groups. Deterministic by position.
4. **Street queries** on that layout, the ones Urban lists (`street_at`, `steer_point`, `spawn_point`, `clamp_to_street`), extended for a block with a soft inside: the shelter at a point, and the openings (gaps, lots, footpaths, alley mouths) on a side of a block.
5. **Drift gates placed by the generator, and automatic gate detection switched off in this biome.** With houses 6.4 m apart every pair would otherwise become a gate.
6. **Flat ground under paving**: height variation of 0.3 m or less.
7. **A public way to add a ground fire** (`TrainSystem`'s fire patches are private), for fuel spills and the mortar.
8. **A public way to spawn a loose body at run time** (`LooseSystem.spawn` exists; `World` needs to pass it through), for bales, bins and trolleys, and a way to ask which loose wrecks lie inside a box, for the nemesis's bites.
9. **Railway**: level crossings and the corridor as part of the line's dressing; the junction depot placed at a distance the biome names (4,600 m); depots that take a biome's meshes. Hooks on the War Train for "passing a crossing" and for the biome's rule on when crew can see the car.

**Biome framework and spawner**

10. **The sheet per biome**: `WAVES`, `WAVES_LOOP`, `QUOTAS`, the threat table, event timers, a cap on the field and on the total alive, and the health and damage baseline.
11. **Variants**: a new `id` on an existing `kind` with its own mesh and batch, still steered natively; and new GDScript-steered kinds (`hedgehopper`, `warden`, `clubhouse`, `mortar`, `bin`) routed to the biome's own steering as the specials are.
12. **Spawn positions asked of the biome**: given the car, a bearing and a distance, the biome returns a point and a heading. Also for war parties, with a hold until released, and for a quota that is only filled in part of the biome (Hedgehoppers on the grid).
13. **Spawns by place**: the biome can spawn and withdraw enemies itself (garages, checkpoint crews) and have them counted against the cap. A pod that can be fixed to a wall, shared with Urban's shutters.
14. **A per-frame biome update** with the clock, the car, the enemies, the smoke and the world, for hazards and for clock events such as the Night Watch.
15. **Re-seating the lost**, shared with Urban.
16. **The nemesis schedule** calling a factory on the biome at 30:00 and every 4 minutes, and being told when one dies.

**Run spine (`main.gd`)**

17. **The hook where tyre smoke is emitted** (`_emit_tyre_smoke`) to scale lifetime, growth, rise and fling by the biome's cover at that point. The Rainforest asks for the same hook with three of the four numbers.
18. **A way for a biome to change the car's speed and health directly** (fence panels, checkpoint boards, a Hedgehopper's shove, the intake's pull, the Cut), through whatever damage and knock path the train uses.

**HUD**

19. **Threat icons** for: hedgehopper, checkpoint, bin day, mortar, jingle van, removal van, clubhouse. The existing marker with distance is enough.
20. **A one-line banner** for the Night Watch and for the nemesis's arrival.

**Audio** (procedural, as the rest): the siren, crossing bells, a two-stroke that pans with the Hedgehopper, the jingle's four notes, a garage door, the reels' shriek, the reversing bleeper. Music is out of scope and none of these is music.

### Performance

- Total alive is capped at 100, and the field at 76. Wardens stand still and cost almost nothing. At most 4 Hedgehoppers, 2 Mortars, 4 vans, 18 bins and one boss are steered in GDScript at once, about what the Desert's specials cost.
- A block is about 45 circle colliders: 24 for houses, the rest gap blockers, sheds and pinches. The 320 m square the world keeps loaded holds about twelve blocks, so about 550 circles, against `AVOID_MAX_OBS = 48` within any one raider's look-ahead. Check that limit in the Inner Ring, where it is tightest.
- Houses are four meshes in four multimeshes. Fences are one multimesh per chunk, about 55 panels a block.
- The nemesis's intake walks every puff ten times a second. With three alive that is 30 passes over at most 2,200 puffs a second, which is small.
- Shelter raises the number of puffs alive by up to 1.8 times in a pocket. `MAX_DENSE` is 1,800 and a hard drift keeps about 250 alive in the open, so there is room.
- Run `tools/bench.gd` with `enemies=100 blasts=50` on a Tract block and on a Queue set piece before calling it done.
