# Suburban zone (biome 4 of 8), opening on the Highway

Design brief for `scripts/biomes/suburban.gd` and whatever only this biome uses. Read `design/PLAN.md` first. Numbers here are starting values to build with and then tune; names of constants and files are today's code.

## At a glance

- **Two movements in one round.** A 5 km highway where the hazard is wreckage met at speed, then 15 km of suburbs where house rows and rubble turn the car onto streets, with yards, alleys and gaps as the loose ways through.
- **What it asks of the driving.** Hold a line between wrecks at 120 km/h, then drift 90° street corners someone else laid out, about one every 25 seconds, and know when to leave the street.
- **Who holds it.** The Neighbourhood Watch ("the Watch"): the householders who never left, in up-armoured family cars painted hi-vis yellow and white. Every Watch vehicle is a variant of an existing raider.
- **What streets do to smoke.** Smoke laid between house rows lasts up to 1.8 times as long, so a drifted corner stays smoked for the pack behind and can be driven back through. Walls also kill raiders who cannot make the corner (the native wall-impact damage already does this).
- **Only here.** The **Street Sweeper**, a raider that blows the car's smoke away down the street, and the **Roadblock**, a crewed barricade with one weak gate.
- **Nemesis.** **The Groundskeeper**: a street-wide gang mower that inhales the car's smoke, cannot be hurt from the front, and has to be made to choke on what it ate.

### The round by distance

Distances are metres of corridor X from the outpost the round starts at (`Route.BIOME_SPAN` is 22,000). The path wanders, so about 26 km is driven.

| X (m) | Stretch | What it is |
| --- | --- | --- |
| 0 - 400 | On-ramp | The Rainforest blend. The dirt path climbs onto asphalt. No wrecks. |
| 400 - 5,200 | **Highway** | Six lanes, wreckage, the Toll Plaza at 2,600. |
| 4,600 | Parkway Halt | Level crossing and the empty junction depot where path and railway meet. |
| 5,050 - 5,200 | Exit | The off-ramp peels away; the Fallen Span closes the highway at 5,200. |
| 5,200 - 6,400 | The Strip | A four-lane road between car parks, a gas station and a diner. First roadblock at 6,300. |
| 6,400 - 11,000 | Outer Estates | Street grid begins. Most open: many gaps, few ruins. |
| 11,000 - 17,000 | The Tract | The standard suburb. Garage ambushes begin. |
| 17,000 - 21,600 | Inner Ring | Densest: terraces, rubble in the streets, a roadblock every few blocks. |
| 21,600 - 22,000 | Blend into Urban | The `urban_path` and `urban_rail` outposts stand at 22,000. |

A player keeping pace is on the highway until about 4:00, reaches the grid at about 5:00, the Tract at 9:00, the Inner Ring at 14:00 (twilight) and the outposts at about 20:00.

## 1. Feel

This is the first biome where the world was built by people, and it is built for cars. After twenty minutes of forest that grabbed at the car, the highway is a relief: wide, bright, straight, and fast enough that the wrecks arrive before they have been read. Then the off-ramp, and a place that looks safe and is not. Lawns, mailboxes, hedges, a tricycle on a drive; every gap between two houses is either a way out or a rubble heap, and something is waiting behind a garage door.

The tone is dry and a little comic on top of menace. The Watch are neighbours with clipboards and molotovs. Their vehicles are the things found in a suburb: station wagons, pickups, an ice-cream van, a school bus, a road sweeper.

How the mood moves with the clock (the moods are `WorldLook.MOODS_BY_RUN_SECONDS`, unchanged):

| Clock | Where a player on pace is | Mood |
| --- | --- | --- |
| 0:00 - 4:00, day | Highway | Morning glare off pale asphalt, heat haze, billboards on long legs, a flock rising off the median. The sound is tyres on tarmac after dirt. Lonely, not hostile: the first minute has only mopeds. |
| 4:00 - 9:00, day | Strip, Outer Estates | The first hi-vis paint: a "NEIGHBOURHOOD WATCH AREA" sign, a barricade, a siren that starts when the car is seen. Green lawns gone to seed, white fences, everything a bit too tidy near the roadblocks. |
| 9:00 - 14:00, to golden hour | The Tract | Low orange sun straight down the east-west streets, house shadows laid across them in bars. Garage doors start flying up. Wheelie bins come rolling. |
| 14:00 - 17:00, twilight | Inner Ring | One street lamp in four still works and flickers sodium orange. Lit windows mark the houses someone is in. Amber beacons on every Watch roof. |
| 17:00, dusk | Inner Ring | **Curfew.** An air-raid siren across the whole suburb, and from then on the patrols are Cruisers. Blue light, reflective chevrons flaring in the car's headlamp. |
| 27:00 - 30:00 | Wherever the car still is | The working lamps go out one block at a time, from the east. Somewhere a large two-stroke engine is started. |
| 30:00, midnight | | Near black. Four floodlights turn into the street ahead. |

## 2. Ground and obstacles

### What can be reused as it stands

- **Looks**: `WorldLook.BIOMES` already has `highway` and `suburban` grounds (paving, lanes, verges, a street grid of `block_metres = Vector2(112, 84)`), and `BiomeProps` already has a billboard, yellow sign post, street lamp, house, rubble mound, rubble heap, stop sign, canopy tree and hedge. The highway look applies for X below 5,200 and the suburban look after 6,400, cross-faded over the Strip.
- **Colliders** are circles in a 16 m grid (`World.Collider`). Every solid below is one to five circles, like today's `wall` and `wreck`. Nothing needs a new collider shape.
- **Wrecks**: the existing `wreck` prop (three circles of 1.3 m) is already shovable, takes damage, drops scrap and blows up. It is the highway's main obstacle unchanged.
- **Knock-down scenery**: sign posts, lamps and trees are already rooted props that bend and tear out.
- **Drift gates**: a gap between two solids pays XP when drifted through. Wreck gaps, toll gates, side gaps and roadblock gates are all gates.
- **Seeing through scenery**: the car and every raider already draw a silhouette when hidden by scenery or smoke.
- **Walls hurt raiders**: a raider that hits a hard collider at more than 30 km/h loses health (half of it at 80 km/h, all of it at 120). In a place made of walls this becomes a main way to kill: drift a corner and the ones who overshoot hit the house.

### What blocks, slows and breaks

| | Things | Rule |
| --- | --- | --- |
| **Blocks** (hard colliders, never move) | Houses, ruins, shells, rubble mounds and heaps, jack-knifed trucks, toll islands, sheds, skips, roadblock barricades, the Fallen Span | Hitting one is a wall hit, as a desert rock is. |
| **Shoves** (loose bodies) | Wrecks, bales, shopping trolleys, wheelie bins | Wrecks cost speed and health to shunt and can be shunted into raiders. Trolleys and bins weigh nothing. |
| **Breaks** (costs a little speed) | Fences, roadblock boards, toll barrier arms, level-crossing arms, bus shelters, mailboxes | A fence panel or board takes 6% of the car's speed. A Ram Plow takes none. |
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

At X 6,300 a sign, "WELCOME TO FAIRVIEW · NEIGHBOURHOOD WATCH AREA", and the first roadblock: one warden, no siren, weak gate on the right.

### Suburb layout (X 6,400 to 21,600)

**The grid** is fixed to the world's axes and is the grid the shader already paints. **Streets** run east-west every 84 m. **Avenues** run north-south every 112 m. Both have asphalt half-width 4.6 m (one lane each way) and a 2.2 m pavement each side, so 13.6 m from one pavement's back edge to the other. The grid goes on to either side as far as the player cares to drive.

**The Parkway** takes over one street at a time. It runs east along a street for 5 to 9 blocks (560 to 1,008 m), turns onto an avenue for 1 or 2 blocks (84 or 168 m), then east again. Each jog goes the opposite way to the last 65% of the time, and the Parkway stays within five streets of the corridor's centre line. That makes about 19 jogs and 38 right-angle corners, one roughly every 25 seconds.

Every Parkway corner is built to be drifted:

- The lot on the **inside** of the corner is empty: a paved forecourt or a pocket park 34 m by 28 m with only a bench, a bin and a sapling. The drift cuts across it.
- The two lots on the **outside** of the corner are set back 12 m instead of 6, with a hedge and a fence in front. An overshoot goes through the fence into the lawn before it reaches the house.
- No roadblock within 80 m after a corner, and no pinch within 40 m of one.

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

**No dead ends.** Rubble never closes a street. Only a roadblock does, and a roadblock always has its weak gate, stands at least 30 m past a junction so there is a turn-off before it, and is never built at both ends of the same stretch of street.

**How the route reads.** By day: the Parkway is the only wide road, has the only double yellow line, and has the lamps. Gaps that are open show clear grass to the alley; blocked ones show the blocker from the street. After twilight: working lamps stand only on the Parkway and at junctions, lit windows mark occupied houses, and roadblocks burn oil drums that can be seen from two blocks off. The HUD's path arrow and outpost distance do the rest.

### New scenery to model

In rough order of need: three bungalows (10 by 8.4 m, different roofs, one with a garage door that has an open and a shut mesh), a roofless shell, the fence panel, the semi cab and trailer (box and tanker), the toll island, the barricade (a wreck plated with road signs), the skip, the "ROAD CLOSED" board, the shed, the mailbox, the wheelie bin, the shopping trolley, the pump island, the gantry sign, the bale, and one water tower. Everything else is already in `Props` or `BiomeProps`.

## 3. Raiders

### The Watch

Residents who stayed, organised street by street. Their paint is hi-vis yellow-green and white with orange chevrons, and every roof has an amber beacon (self-lit, so it shows at dusk at no cost). Chevrons are bright enough to catch the car's headlamp at midnight.

They fight the way a suburb allows:

1. **Columns.** They arrive along streets, so they come in files, not rings.
2. **Side-street ambushes.** Packs wait down the next avenue and come out as the car passes the junction.
3. **Garages.** A door flies up and two or three come out across the pavement.
4. **Roadblocks.** A barricade, bottle throwers and a siren that calls more.
5. **The Bus.** The boss pulls broadside across the street and lets riders out of the back.
6. **Sweepers.** They take the smoke away.
7. **Mortars.** From the next street, over the roofs.
8. **Bin Day.** A column of bins sent rolling across a junction.
9. **Curfew.** At dusk the fast cars take over.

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
| **Propane Runner** (`propane`) | `bomber` | A ride-on mower stacked with white gas cylinders. | hp 22 → 28. Speed 21.5 → 19. Fuse 1.35 → 1.1 s. Primes at 9.5 m instead of 11.5. Its blast lights fuel spills. |
| **Jingle Van** (`jingle`) | `drummer` | An ice-cream van with roof speakers and a fibreglass cone. | hp 130 → 150. Rally reach 42 → 34 m. A four-note chime in place of the drum. |
| **Removal Van** (`removal`) | `carrier` | A box van lettered "MOVERS". Its pods are wheelie bins that shake, and hatch into Paperboys. | hp 160 → 170. Nothing else. |
| **Parcel Van** (`parcel`) | `hoarder` | A gold-brown courier van. | Scrap 35 → 40. Nothing else. |
| **School Bus** (`bus`) | `rig`, but steered in GDScript | An armoured yellow school bus with a cow-catcher. | hp 900 → 1,000. Speed 15.4 → 14.5. Half-length 5.4 → 6.2. Scrap 45 → 50. **New habit: the block** (below). |
| **Garden Mortar** (`mortar`) | `camel` | A ride-on mower towing a drainpipe mortar, the gunner in a deckchair. Lobs paint tins. | hp 190 → 130. Speed 15 → 13.5. Keeps 26 to 44 m off instead of 22 to 40. Blast radius 2.8 → 3.2 m, damage 9 → 10. The pool it leaves is fire and lasts 3 s. **Changed habit:** when a house row lies within its band it stands behind it and fires over the roofs. Smoke on the straight line to the car still makes it lob wide; houses do not. |
| **Bin Day** (`bin`) | `scarab` swarm | Wheelie bins and trolleys rolling four abreast. | hp 9 → 7. Speed 29 → 20. 12 to 18 of them. **Changed habit:** the column runs down the avenue the car is about to cross, through the junction, and on. |

**The School Bus's block.** The Bus spawns ahead on the car's street and drives at it. At 70 m it slews across the carriageway and stops broadside, kerb to kerb, leaving only the lawns. Six Paperboys climb out of the rear door over 3 s. It holds for 8 s, or until the car is 20 m past, then turns and chases. Broadside it shows its side (armour 10) rather than its front (40), and it is standing still in a street where smoke sits: that is the moment to kill it. Because it is steered in GDScript it follows street waypoints and brakes to 8 m/s for corners, below the speed at which walls hurt.

No burrower lives here. The ground is paved; worms come back underground.

### Baseline

On a harder footing than the Rainforest and softer than Urban. Suggested for the framework's ladder: raider health ×1.35 and damage ×1.25 against the Desert at the same clock time, with the Desert's growth rates.

### Wave sheet

`field` is the head-count the waves keep alive at the start of the minute, sliding to the next row's by its end, as in `Spawner.WAVES`. This biome's field never goes above 76, which with the specials below keeps the total under the 100 the phone can carry.

| Min | Field | Roster (weights) | Also at this time |
| --- | --- | --- | --- |
| 0 | 4 | paperboy 1 | |
| 1 | 12 | paperboy 4, wagon 1 | Wagons. Block parties from 1:05. Parcel Van 1:45. |
| 2 | 20 | paperboy 3, wagon 2, propane 0.5 | Propane Runners. |
| 3 | 28 | paperboy 2, wagon 3, propane 0.7 | Grillers 3:00. |
| 4 | 26 | paperboy 3, wagon 2, cruiser 1 | Cruisers: the field dips. |
| 5 | 38 | paperboy 4, wagon 2, propane 0.8 | First School Bus 5:00. Jingle Van 5:30. |
| 6 | 34 | wagon 3, pickup 1.5, propane 0.6 | Pickups: the field dips. Sweepers 6:30. |
| 7 | 46 | paperboy 5, wagon 2, cruiser 1 | Garage ambushes live. Cruiser packs. |
| 8 | 54 | paperboy 3, wagon 2, pickup 1, propane 0.8 | Removal Van 8:00. |
| 9 | 48 | wagon 2, pickup 2, cruiser 2 | Bin Day 9:00. Roadblocks gain sirens. |
| 10 | 62 | paperboy 5, wagon 2, propane 1.0 | Garden Mortars 10:00. |
| 11 | 68 | paperboy 3, wagon 2, cruiser 2, propane 0.7 | |
| 12 | 60 | wagon 3, pickup 2, cruiser 1 | Golden hour. The Gritter alternates with the Bus. |
| 13 | 72 | paperboy 5, wagon 2, propane 1.0 | |
| 14 | 76 | paperboy 3, wagon 2, pickup 1, cruiser 1 | Twilight: lamps and lit windows. |
| 15 | 66 | wagon 2, pickup 2, cruiser 2 | |
| 16 | 76 | paperboy 5, wagon 2, propane 1.1 | |
| 17 | 68 | cruiser 4, paperboy 2, pickup 1 | **Curfew.** |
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
| sweeper | 6:30 | 1 | 3 | 18:00 | 26 s | first time |
| removal | 8:00 | 1 | 2 | 16:00 | 26 s | first time |
| mortar | 10:00 | 1 | 2 | 20:00 | 18 s | first time |

At most four bin pods alive. Total alive at the worst: field 76, specials 13, pods 4, wardens 4, a boss: 98.

### Events

| Event | When | What |
| --- | --- | --- |
| **Parcel Van** | Every 105 s from 1:45 | The Scrap Hauler chase, unchanged. |
| **Block party** | Every 65 s from 1:05 | A pack of Paperboys, `4 + minutes × 0.75`, at most 16. From 3:00 every third is a Griller party of 3 to 6. From 7:00 another third are Cruiser packs of 3 to 6. After Curfew every party that is not Grillers is Cruisers. On the highway a party comes up the lanes from behind in file. In the suburbs it is a **side-street ambush**: the warning arrow points at the junction one or two ahead on the car's street, the pack is placed 40 m down that avenue and let go when the car is 60 m short of the junction. If the car turns off first, the pack is released anyway and chases. |
| **Boss** | Every 165 s from 5:00 | The School Bus. From 12:00 it alternates with **the Gritter**, a boss-sized Street Sweeper (section 4). |
| **Bin Day** | Every 80 s from 9:00, only while fewer than 80 are alive | 12 bins, one more each minute to 18. Waves pause while the bins are rolling. A 3.5 s warning and a rumble. |
| **Garage ambush** | By place, from 7:00 | Tract: one house in 14. Inner Ring: one in 10. None in the Outer Estates. When the car comes within 40 m along the street the door shakes, light shows under it and an engine revs for 1.2 s; then two raiders come out at 14 m/s (three after 12:00), Wagons and a Paperboy. Once per house per round, and not while 90 or more are alive. By day the house has a Watch sticker on the garage door; after twilight its window is lit. Both can be learned. |
| **Roadblock** | By place | Section 4. |
| **Curfew** | 17:00 | A siren, a one-line banner. Parties become Cruisers, every roadblock gains a bottle warden and a searchlight, and every Cruiser's bar goes from amber to red and blue. |

### Where raiders are put, and what steering needs

Raiders must be spawned on ground they can drive off. The spawner asks the biome for the point:

- **Highway**: on the road, 115 to 140 m from the car: 55% behind, 30% ahead and oncoming, 15% out on the verge.
- **Suburbs**: where the 115 to 140 m ring crosses a street or avenue centre line (ten to fourteen points). Ahead 45%, to the sides 35%, behind 20%. Facing along the road toward the junction nearest the car.

The C++ steering chases the car directly and swerves round circle colliders by casting rays 9 to 26 m ahead (`World.steer_around_obstacles`). That is enough for streets provided the layout keeps three promises, which the rules in section 2 do:

1. **Every solid mass is convex and at most one street side long.** A raider that meets a house row slides along it and comes out at an avenue or a gap within 98 m. Seen from the car this reads as raiders taking the next street and cutting in at the junction.
2. **Nothing is a pocket.** No dead ends, courts always have their footpath, alleys open at both ends.
3. **Fences are not obstacles to raiders.**

Two cheap safety nets in GDScript, checked for a few raiders each frame:

- A raider more than 25 m from the car that has moved less than 4 m in 3 s, and is not netted, frozen or blinded, is stuck. If it is off screen it is put back on the spawn ring, as `RECYCLE_DISTANCE` already does for raiders left behind. If it is on screen its `avoid_side` is flipped.
- A helper that answers "which junction next" between two points on the grid. The grid is regular, so this is arithmetic and a short breadth-first search, not a navmesh. Only the GDScript-steered kinds use it: the Bus, Sweepers, Mortars, vans and the nemesis.

## 4. The unique enemy and hazard

### Smoke in streets

Not an enemy, but what both of the following play against.

The layout gives every point a **shelter** value:

| Place | Shelter |
| --- | --- |
| Highway, Strip, car parks, empty lots, back yards | 0 |
| The Parkway | 0.25 |
| Streets and avenues between house rows | 0.5 |
| Alleys, side gaps, court circles, 12 m either side of a roadblock | 1.0 |

Tyre smoke emitted at shelter `s` gets, at the moment it is emitted (in `main.gd`'s `_emit_tyre_smoke`):

- lifetime × (1 + 0.8 s): 7.7 s in a street and 9.9 s in a pocket, against 5.5 s in the open;
- growth × (1 − 0.3 s), so it stays thick rather than spreading thin;
- rise × (1 − 0.5 s), so it lies on the ground;
- the part of its fling that points across the street × (1 − 0.6 s), so a drift down a street leaves a long ribbon along it.

What this gives the player:

- **A corner stays corked.** A drifted Parkway corner is smoked for the next eight seconds, and the file coming round it drives into it.
- **Lap the block.** Out of the street through a gap, along the alley, back in at the avenue: about 200 m, eight seconds, and the car is behind the pack with the first cloud still standing in front of them.
- **The court.** Drive in, turn a full circle in the turning circle, leave by the footpath. The pack follows into a bowl of smoke that lasts ten seconds.
- **Walls finish what smoke starts.** A blinded raider between two house rows hits one of them.

The smoke simulation is native and does not know about walls: puffs drift with the wind and pass through houses. That is accepted. Shelter is the whole of the effect.

### Street Sweeper

The Watch's answer to a car that fights with smoke: a municipal road sweeper with a turbine on its nose.

**Look.** A boxy orange cab-forward sweeper, 5.8 m long and 2.6 m tall. Two disc brushes under the nose, a wide slot nozzle fed by a salvaged jet starter, an amber beacon, hi-vis chevrons across the tail, and the rear hopper door hanging open.

**Spec** (`sweeper`, steered in GDScript like the specials). Radius 2.3, hp 240, speed 12.5, accel 6.5, turn 1.1, grip 2.1, ram damage 14, scrap 12, half-length 2.9, half-width 1.25, mass 1.7. Front armour 30; no side or rear armour.

**Behaviour.**

| State | What it does | How it leaves |
| --- | --- | --- |
| **Seek** | Every 0.3 s samples smoke density (`SmokeSystem.sample_density`) at six points 8 m apart on the line to the car and at where the car was 0.5, 1.0 and 1.5 s ago. Drives at the nearest point at 0.35 or more. With none, it follows 20 m behind the car on the car's own track, which is where smoke gets laid. | Smoke at 0.35 or more within 20 m and within 35° of its nose. |
| **Spool** (0.7 s) | The tell: the beacon goes from amber to red and doubles its rate, the turbine whine climbs, the brushes spin up, and a fan of chevrons 18 m long is drawn on the ground ahead of it. | Time. |
| **Blow** (up to 6 s) | Every 0.1 s calls `SmokeSystem.shockwave` at a point 2 m ahead of the nozzle, reach 18 m, speed 2.2. Smoke near the nozzle is driven off at 8 to 10 m/s, falling to nothing at 18 m. It drives at 60% speed. | No smoke above 0.2 in the fan for 1.2 s, or 6 s up. |
| **Cool** (2.5 s) | Blower off, beacon amber, a tick of cooling metal. | Time. |
| **Jammed** (2.5 s) | Its own `blind` reached 0.35, or it was netted or frozen. The blower cuts out with a cough of soot and it crawls at 40% speed. | Time. |

**What it does to a fight.**

- The pack behind a Sweeper drives through cleared air. The cloud on a corked corner is gone in a second and a half.
- The smoke is moved, not removed, and it still does everything it did. It goes where the Sweeper is facing: usually on past the car, into whatever is beyond it. In a street that is the roadblock ahead, or the file coming the other way. Raiders alongside a blowing Sweeper get the sideways share.
- The shockwave is radial, so while the blower runs no smoke stays on the Sweeper at all. It is smoke-proof for up to six seconds at a time and that is intended.

**Answers.**

- **Smoke from outside the fan.** The blower only starts for smoke in front of it. It turns at 1.1 rad/s, three seconds for a half turn. Drift a ring round it, or come at it from a side gap, and it sits in smoke it has not turned to face; once blind it jams and cannot blow.
- **The cool window.** 2.5 s after every blow.
- **Nets and frost** jam it outright.
- **Its flanks.** No armour on the sides or the rear: ram it at a junction, or shoot it from behind.
- **A wall.** It corners badly.
- **Use it.** Lay smoke between it and a roadblock and let it deliver the cloud.

**The Gritter** (boss, alternating with the Bus from 12:00). A highway gritter with a plough blade: a Sweeper at boss size. Radius 3.4, hp 1,000, speed 12, front armour 45. Reach 26 m, shockwave speed 2.6, blows for up to 9 s and cools for 3. It also rams. Scrap 45.

### Roadblock

A barricade the Watch has built across a street, with a crew. It is the one thing that closes a street, and it always has one weak place.

**Where.** Fixed sites laid out with the chunk, so they are the same every time a place is revisited in a round.

- On the Parkway: one every 600 to 900 m, about twenty in all, never within 80 m after a corner.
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
- **One siren warden, from 9:00.** While the car is within 70 m and in sight it cranks a hand siren: a rising wail and a red ring pulsing over it for 1.5 s, then three raiders of the current roster arrive from the nearest avenue on the far side of the roadblock. Every 8 s, three times at most per roadblock. Smoke on it stops the crank.
- **After Curfew:** a third bottle warden and a searchlight sweeping the approach (the existing lamp beam; mood only).

**Told by.** A threat marker at 150 m. Amber barrier lamps and the oil-drum fires, visible from two blocks at night. The siren.

**Answers.**

- **Turn off.** There is always a junction at least 30 m before it. Round the block is about 200 m.
- **Take the gate sideways.** A drift through it is paid.
- **Break the boards** and pay the speed.
- **Smoke it.** The 12 m either side of a barricade is a pocket (shelter 1.0). A cloud laid against it stays ten seconds, and wardens have 26 health.
- **Shunt the wreck** at the far end of the gate.
- **Cork the gate behind.** Everything chasing comes through one 5.6 m hole.
- **Let a Sweeper do it.**

## 5. The nemesis: the Groundskeeper

At 30:00 the lamps are out and the Watch stand back on their lawns. What comes down the street is the thing that kept the verges.

**Look.** A tractor unit the size of a house: 10.5 m long, 4.2 m wide, 4.2 m to the cab roof, in municipal green and hazard yellow gone to rust. Across its front a **gang-mower deck 8.4 m wide**: three reels of helical blades that throw sparks off the asphalt. Above the deck a wide **intake hood** with an orange beacon. At the back a wire-cage **hopper** two metres across, and a tall exhaust stack. Four floodlights on a roll bar (the existing lamp beams). The driver sits high in an open cab in a wide-brimmed hat and ear defenders, and never looks round.

It is its own system in a new file, as `TrainSystem` is, not a member of the enemy pool.

### How it moves

It keeps to the roads. It plans along the street grid to the stretch the car is on, replanning twice a second. 27 m/s on a straight, slowing to 11 m/s to turn at a junction. To reverse along a street it must make a three-point turn that takes 4.5 s, with a reversing bleeper.

The deck is as wide as a street's asphalt. **In a street it cannot be passed.** The ways to get clear are a junction, a side gap, the lawns of an empty lot, or the block's alley.

If the car is still on the highway it chases directly over open ground. The deck spans two lanes and the shoulders stay open.

### What it does

| Pattern | What happens | Tell | Numbers |
| --- | --- | --- | --- |
| **The Cut** | The deck's front face destroys whatever it touches: raiders (no scrap), wrecks, bales, fences. It throws the car back. The hull's sides and rear are a wall. | It is eight metres of sparks with floodlights on it. | 70 damage to the car, thrown at 14 m/s. |
| **Intake** | Smoke within 22 m ahead of the hood, in a 70° cone, is drawn in: `SmokeSystem.shockwave` at the hood with a negative speed (−2.6, every 0.1 s). The smoke balls up at the hood and feeds the **fill**. Inside 14 m the car is drawn in too. | A howl that rises with the fill. Streaks on the ground running into the hood. The hopper cage lights up in five bands, in the colours of the car's own mixture. It is a gauge, and it can be read from beside and behind. | Fill takes 6 s of thick smoke at the hood (density 2.5 or more), and drains at 0.04 a second when unfed. Pull on the car 6 m/s². |
| **Vent** | At full it must vent. It slows to 40% speed for 6 s, the intake stops, and the hopper doors open and pour out what it ate: 8 puffs a second of the car's own mixture, around its own rear. **The open hopper is the only part that can be hurt.** | One second of horn, then the cage doors drop. | Hopper radius 2.2 m. Smoke and weapons do full damage to it. |
| **Bale** | When the car is 25 to 90 m away and not in the cone, on any street, the hopper compacts what the deck has eaten and lobs it at where the car is heading. The bale stays where it lands as a loose body the weight of a wreck. | A two-second thump of the compactor. A ring on the ground, fixed for its last second, as a sandworm's. | Every 5 s. Flight 1.4 s. 35 damage within 4 m and a 10 m/s shove. Six bales at most; each lasts 30 s. Not during a vent. |
| **Backfire** | The car within 11 m of its rear when it is not venting. | A 0.8 s ring round the stack, and the stack glows. | 30 damage within 9 m and a 12 m/s shove. Every 4 s at most. |
| **Marshal** | Raiders within 50 m of it carry the Jingle Van's rally: faster, never staggered. | The beacon's light on them. | The waves go on at four fifths. |

**Health.** 3,200 before scaling, multiplied by the raider health scale at the moment it appears: about 33,600 at 30:00. Outside a vent, hits on its rear third do 15%; hits anywhere else do nothing. Smoke counts only on the open hopper.

### Why it is nearly unbeatable

- The weapon is smoke, and it eats smoke. Nothing laid in front of it lasts, including the cloud that was keeping the raiders off.
- The front and sides take no damage at all, and the front kills.
- In a street it is a wall coming at 27 m/s. The car is faster on a straight and slower through a corner; it does not lose time at corners that are driven badly.
- It can only be hurt for six seconds at a time, and only after the car has drifted in front of it for long enough to fill it.
- An ordinary build fills it slowly, the fill drains, and one vent takes about a hundredth of its health.
- Four minutes later there are two.

### Each copy

A copy arrives every 4 minutes whether or not the others are alive. Each has 35% more health than the last, on top of the health scale at its own arrival.

| Copy | Arrives | What is new |
| --- | --- | --- |
| 1 | 30:00 | As above. It hunts the stretch of street the car is on. It appears 300 m ahead on the car's street, coming toward it. |
| 2 | 34:00 | 29 m/s. Bales in threes, fanned 10° apart. It hunts the junction the car will reach next, so the two close a street from both ends. |
| 3 | 38:00 | It leaves the roads. It folds its outer reels to 5.6 m and takes alleys and side gaps at 16 m/s, flattening fences and sheds. Houses still stop it. A block's alley is no longer shelter. |
| 4 | 42:00 | Intake reach 30 m, pull on the car 9 m/s², vent cut to 4.5 s. It takes the far end of whatever stretch copy 1 is entering. |
| 5 on | every 4 min | The four roles in turn, 35% more health and 5% more speed each time, to 32 m/s at most: just under the car. From copy 5 the Cut also rises by 10 a copy, from 70 to 110 at most. |

### How a maxed build with deep Knowledge wins

The fight is the biome's own lesson played back at night: drift the corners, remember where the smoke is, use the block.

1. **Feed it at corners, not on straights.** A drifted corner leaves a pooled cloud that it drives straight into and swallows. Four good corners, one lap of a block, fills it. Tyre Heat tiers and smoke-volume mods bring that down toward two.
2. **Read the cage.** Five bands lit and the horn means six seconds.
3. **Get behind it through the block.** It cannot be passed in the street. Dive through a side gap as it comes, run the alley, and come out on the avenue behind it while it is slowed and venting. Top Speed, Acceleration and a nitro tank are what make this fit inside six seconds.
4. **Pour it on.** The vented cloud is the car's own mixture round the open hopper and does what that mixture does: a rich two-smoke build is already hurting it. Add everything that reaches backward or homes: Seeker Rockets, the gun, grenades. Toxic keeps corroding after the doors shut.
5. **Leave before the doors shut.** Backfire guards the rear the moment the vent ends.
6. **The court.** Lead it into a court and leave by the footpath, which is too narrow for it. It fills in the bowl, vents in the bowl with its rear to the avenue, and needs a three-point turn to come out.
7. **Max Health** decides how many mistakes with the deck the run can take: a base 100 survives one hit of 70 and not a second, and 170 survives two.

Tune its health so that a maxed build with a deep Knowledge tree needs six to eight clean vents, about three and a half minutes: just inside the four before the second arrives. A typical build at minute 30 should need more than twenty-five.

Killing one pays as `design/PLAN.md` says: a scrap jackpot at once, bonus points at the next outpost, and `urban_path` and `urban_rail` unlocked as starting points.

## 6. The railway

**The line.** It leaves `suburban_rail`, which stands about 3 km to one side of `suburban_path` (called north here; `Route` picks the side), and runs east-south-east over open scrub past rusted container wagons on a siding. It meets the highway at X 4,600.

**Parkway Halt (the junction depot, X 4,600).** A commuter station where the line crosses the highway on the level. Per the plan it is empty: no hoard. It has the footprint and colliders of today's depot (`Rails.DEPOT_COLLIDERS`), dressed as a platform shelter, a signal box and a water tank, with a park-and-ride lot beside it full of wrecks in rows. The level crossing has breakable barrier arms and a pair of red lamps. For a driver who started at the rail outpost this is where the highway is first seen, with 600 m of it left.

**Through the suburbs.** East of the Halt the line turns to run along the north edge of the grid, 1.5 to 3 km from the Parkway, in a corridor 24 m wide between back fences: the track on low ballast, 10 m of gravel either side, chain-link fence (breakable, as garden fence) and then back yards. Every third avenue (336 m) crosses it at a level crossing with arms, bells and lamps. It ends at `urban_rail`.

**Driving it.** The corridor is a straight run with no corners and nothing solid in it: the fast, simple way east. It gives up what the streets give: no corners to cork, no shelter (0 in the corridor), and so thin smoke. The fences either side are the way out.

**Depots.** Suburban depots are commuter halts with the same footprint and the same rule: a scrap hoard and a repair crate, each richer than the last, about every 4.2 km (four of them east of the junction). The hoard is stacked on the platform.

**The War Train here.** The same train, with three differences that belong to this biome:

- **Crossing bells.** When a train is within 300 m of a level crossing its bells ring and its lamps flash. This is a free warning nothing else in the game gives, and both keepers mention it.
- **The fence breaks contact.** In the suburbs the crew cannot see past the corridor: a car more than 14 m from the track centre, on the yard side of the fence, is not fired on by gunners or throwers. The gun still shells it, as it does anything more than 66 m off. This is a distance test, not a sight test.
- **It sets riders down.** Passing a level crossing within 150 m of the car, the flatbed drops four Paperboys there. Once per crossing, and not more than once every 20 s.

## 7. The two outposts that open into this biome

Both stand where the forest stops. They are opposites: one bright, cool, plastic and loud; the other dark, warm, iron and quiet.

### `suburban_path`: Mile Zero Car Wash

**The garage.** The wash bay of a highway service station, the first building of the old world on this road. A tunnel 16 m long, 7 m wide and 5 m high, and the car sits in the middle of it on the conveyor track.

- **Architecture.** A straight tunnel with a roller door at each end. Three stainless steel arches cross it, the wash gantries, with spray bars. Two tall roller brushes stand either side of the car, their blue felt strips hanging still, and a curtain of rubber strips hangs across the entry.
- **Materials.** White and aqua wall tile with cracked and missing squares, a wet concrete floor with a drain channel and yellow guide rails, brushed steel, translucent corrugated roof panels gone green at the edges.
- **Props.** A vending machine with its front levered open, mop buckets, a rack of mismatched tyres, a wall of faded air fresheners, a chamois drying on a line, a CB radio on a shelf with its handset on a curly lead, a chalkboard tally of five-bar gates in two columns headed OUT and BACK. The BACK column is empty.
- **Light.** Soft cool daylight through the roof panels, and one pink neon sign that says OPEN with the N flickering. Wet reflections under the car.
- **Through the door.** The on-ramp rising to the highway, a green gantry sign, a billboard, the first wreck standing in lane two, heat haze. Through the rear door the last trees of the rainforest with a vine already across the kerb.

**The keeper: Odalys "Suds" Vane.**

- **Role.** Runs the wash. Drove long-haul on this highway for thirty years before it stopped going anywhere.
- **Age.** 58.
- **Look.** Broad and solid, sun-browned, deep laugh lines, one eyebrow always up. Grey-streaked black hair tied in a faded aqua bandana. Mirrored trucker sunglasses pushed up on her forehead. A quilted orange hi-vis vest over a floral house dress, sleeves shoved up, a chamois over one shoulder, the CB handset clipped at her collar.
- **Temperament.** Brisk, dry, kind by way of insult. Talks while she works and does not wait for answers, which suits a driver who gives none.
- **How she talks.** Short and practical, in road talk: mile markers, lanes, "ten-four". Calls every driver "hon". Never says anything is dangerous; she says what it costs.
- **What she wants.** The highway clear: she sweeps the first hundred metres of it every morning. And one entry in the BACK column. She asks each driver to bring her something from the city, and it gets smaller each time she asks.
- **Portrait.** Head and shoulders, three-quarter view, chin up, looking the viewer over with amusement. The pink neon rims her left cheek and shows as two small bars in the sunglasses on her forehead; cool aqua tile out of focus behind. Loose, confident brushwork: the skin in warm browns and ochres, the vest a slab of orange, the bandana and the tile the same faded aqua. A water droplet on the lens of the glasses.
- **Sample lines.**
  - "Mile zero, hon. Tarmac from here. Your tyres'll sing on it, and so will everything behind you."
  - "A wreck won't move for you. Hit it square and I'm hosing you off lane two. Clip its tail and it spins into whoever's following. Your choice of afternoon."
  - "Out on the lanes the wind has your smoke before you've finished making it. In among the houses it sits. Remember where you left it."
- **Her twelve conversations, by subject.** The tally board. Sweeping the highway. Reading a pile-up for its gap. The toll plaza ("it pays you now"). The Watch, who were her customers. Why smoke sits in streets. Sweepers ("they used to come here to fill up"). The crossing bells. Curfew. What she hauled. The thing she wants from the city. What she thinks starts up at midnight.

### `suburban_rail`: the Roundhouse at Vine End

**The garage.** One stall of a brick locomotive roundhouse where the line comes out of the forest. The car stands on the turntable.

- **Architecture.** A wedge-shaped stall 18 m deep under iron roof trusses 9 m up, opening through a tall brick arch onto a 12 m turntable, with a smoke hood hanging over where a locomotive's chimney would be. The car sits on the turntable's deck over an inspection pit. The back wall has fallen in and the forest has come through it.
- **Materials.** Soot-black brick, cast-iron columns with flaking green paint, oiled timber decking, brass. Rails polished only where something still runs on them.
- **Props.** A frame of signal levers in red, yellow and blue taken from a signal box and bolted to the floor. A wall of pigeonholes holding timetables. A station clock that runs, and a second beside it stopped at 5:15. A forge with a hood, tongs and an anvil. Oil cans in a row by size. A hand lamp with red and green glass. A camp bed under the pigeonholes.
- **Light.** Dusty shafts from the clerestory windows crossing the stall, the orange of the forge from one side, deep warm shadow everywhere else. Green light at the back where the vines are.
- **Through the arch.** Two rails running dead straight east across scrub to a level crossing, a semaphore signal with its arm raised, a water tower, a string of rusted container wagons on a siding. Very small on the horizon, a billboard.

**The keeper: Tobiah "Tick" Marsh.**

- **Role.** Signaller. Raised in the roundhouse by a grandfather who kept the line and has died. He keeps the timetable for trains that do not run, and a log of the one that does.
- **Age.** 19.
- **Look.** Thin and long-necked, light brown skin smudged with soot. Large dark eyes behind round wire spectacles, one lens cracked. A stationmaster's cap that is too big for him, with a tarnished brass badge. A navy serge uniform coat with the sleeves rolled four times, a green flag under one arm, a pocket watch on a chain in his hand.
- **Temperament.** Shy, exact, literal, apologetic. Frightened of the War Train and offended by it, because it is never on time.
- **How he talks.** In times and procedures, in complete careful sentences that he sometimes abandons halfway. He does not joke and does not know when he has made one.
- **What he wants.** The points oiled and the log kept. And to know what is at the end of the line, where he has never been past the first crossing. He does not ask the driver to come back and tell him. He asks them to look, so that somebody has.
- **Portrait.** Head and shoulders, nearly full face, head tipped down a little so he looks up from under the cap's peak, caught glancing from the watch to the viewer. One shaft of dusty light from the upper left across the cap badge and one lens; forge orange on the other cheek. Thin, careful paint in the face against broad dark strokes in the coat and the brick behind. Navy, soot black and brass, with one red and one green point from the lever frame behind his shoulder.
- **Sample lines.**
  - "You are four minutes late. That is... I'm sorry. Nobody else is on time either."
  - "If you hear the crossing bells, it is the 5:15. It is never at 5:15. Be on the other side of somebody's fence when it comes."
  - "Grandfather said the line ends under a glass roof. Would you look? You needn't come back and tell me. The next one can."
- **His eight conversations, by subject.** The two clocks. The log of the War Train. How to read the crossing bells. The fence and why the crew cannot see over it. The halts and what is left on their platforms. His grandfather's cap. The glass roof at the end of the line. What he heard start up at midnight, and the time he wrote down.

## 8. Build notes

### Reuse, and what is new, cheapest first

**Tables and numbers only.**

1. The wave sheet, quotas and events as data.
2. The variants that are a new spec and a new mesh: Paperboy, Wagon, Pickup, Cruiser, Griller, Propane Runner, Jingle Van, Removal Van and its bins, Parcel Van.
3. Highway wreckage: the existing `wreck` prop placed by the set-piece rules, with `road_half_width_metres` at 12.6.
4. Bin Day: the scarab swarm with a new mesh and its heading taken from the avenue.

**New, small.**

5. Smoke shelter: one function on the layout and one multiplication where tyre smoke is emitted.
6. The grid generator: lots, cells and gaps placed as existing props and circle colliders, with gates tagged by the generator.
7. Fences: one multimesh per chunk and a line test against the lot grid.
8. Spawn points on roads, and the stuck check.
9. The Garden Mortar's standing rule and its fire pool.
10. Garage ambushes: a trigger, two door meshes and a spawn.
11. New scenery (the list in section 2).

**New, medium.**

12. **Street Sweeper**: a specials-style state machine using `drive_toward`, `sample_density` and `shockwave`. The Gritter is the same with larger numbers.
13. **Roadblock**: a site in the generator, the warden kind, the lob through `TrainSystem.lob_molotov`, the siren's spawns.
14. The junction helper, and the School Bus on top of it.
15. The Parkway's staircase and its corner lots.
16. The railway's corridor, level crossings and halts, and the three War Train differences.

**New, large.**

17. **The Groundskeeper**: its own system, as the train is.

**Cut from the bottom if time is short**, in this order: fuel spills, the Toll Plaza, the Gritter, courts, the mortar's roof rule, riders set down at crossings, the third and fourth nemesis roles (later copies then repeat the first two with more health and speed).

### What cannot be done without C++, and what the brief does instead

- **Smoke stopped by walls, or a wind that differs by place.** The puff simulation is native. Shelter is applied at emission, and puffs passing through houses is accepted.
- **Native raiders following streets.** They chase directly and swerve. The layout is kept convex and free of pockets, and stuck raiders are put back on the ring.
- **Per-variant molotov-bike numbers.** They are shared constants. The Griller changes only in health and looks.
- **A push in one direction.** `shockwave` is radial. The Sweeper's blast is centred ahead of its nozzle, and its being smoke-proof while blowing is part of the design. A negative speed gives the nemesis's intake.

Two things to check before building on them:

- Whether native wall-impact damage applies to the `rig` kind and to GDScript-steered kinds. If it does, anything large must brake below 30 km/h for corners, as the Bus is specified to.
- Whether `shockwave` with a negative speed behaves as an inward pull in practice. The code adds `spd × (1 − dist/reach)` along the outward direction, so it should. If it misbehaves at the centre, clamp the pull to puffs more than 1.5 m out.

### What this biome needs from shared systems

**World and route**

1. **The path as geometry the biome can query**: position and direction at a distance along it, and distance along it for a point. The highway's set pieces, the Parkway and the exit are all placed by distance along the path.
2. **Road paint that follows the path.** Today the highway look paints one road north-south through the origin and the suburban look paints one width of road everywhere. Needed: the highway painted along the path with the highway profile (half-width 12.6), and the Parkway painted over the grid at half-width 7.2.
3. **A per-biome chunk layout hook** in place of the desert scatter, with access to what `World._place` does: props, circle colliders, rooted props, reserved clearings, scrap groups. Deterministic by position.
4. **Drift gates placed by the generator, and automatic gate detection switched off in this biome.** With houses 6.4 m apart every pair would otherwise become a gate.
5. **Flat ground under paving**: height variation of 0.3 m or less.
6. **A public way to add a ground fire** (`TrainSystem`'s fire patches are private), for fuel spills and the mortar.
7. **A public way to spawn a loose body at run time** (`LooseSystem.spawn` exists; `World` needs to pass it through), for bales, bins and trolleys.
8. **Railway**: level crossings and the corridor as part of the line's dressing; the junction depot placed at a distance the biome names (4,600 m); depots that take a biome's meshes. Hooks on the War Train for "passing a crossing" and for the biome's rule on when crew can see the car.

**Biome framework and spawner**

9. **The sheet per biome**: `WAVES`, `WAVES_LOOP`, `QUOTAS`, the threat table, event timers, a cap on the field and on the total alive, and the health and damage baseline.
10. **Variants**: a new `id` on an existing `kind` with its own mesh and batch, still steered natively; and new GDScript-steered kinds (`sweeper`, `warden`, `bus`, `mortar`, `bin`) routed to the biome's own steering as the specials are.
11. **Spawn positions asked of the biome**: given the car, a bearing and a distance, the biome returns a point and a heading. Also for war parties, with a hold until released.
12. **Spawns by place**: the biome can spawn and withdraw enemies itself (ambush garages, roadblock crews) and have them counted against the cap.
13. **A per-frame biome update** with the clock, the car, the enemies, the smoke and the world, for hazards and for clock events such as Curfew.
14. **The stuck check**, which every biome with solid scenery will want.
15. **The nemesis schedule** calling a factory on the biome at 30:00 and every 4 minutes, and being told when one dies.

**Run spine (`main.gd`)**

16. **One hook where tyre smoke is emitted** (`_emit_tyre_smoke`) to scale lifetime, growth, rise and fling by the biome's shelter at that point.
17. **A way for a biome to change the car's speed and health directly** (fence panels, roadblock boards, the intake's pull, the Cut), through whatever damage and knock path the train uses.

**HUD**

18. **Threat icons** for: sweeper, roadblock, bin day, mortar, jingle van, removal van, school bus, gritter. The existing marker with distance is enough.
19. **A one-line banner** for Curfew and for the nemesis's arrival.

**Audio** (procedural, as the rest): the siren, crossing bells, the turbine whine, the jingle's four notes, a garage door, the reversing bleeper. Music is out of scope and none of these is music.

### Performance

- Total alive is capped at 100, and the field at 76. Wardens stand still and cost almost nothing. At most 3 Sweepers, 2 Mortars, 4 vans, 18 bins and one boss are steered in GDScript at once, about what the Desert's specials cost.
- A block is about 45 circle colliders: 24 for houses, the rest gap blockers, sheds and pinches. The 320 m square the world keeps loaded holds about twelve blocks, so about 550 circles, against `AVOID_MAX_OBS = 48` within any one raider's look-ahead. Check that limit in the Inner Ring, where it is tightest.
- Houses are four meshes in four multimeshes. Fences are one multimesh per chunk, about 55 panels a block.
- The Sweeper's and the nemesis's `shockwave` calls walk every puff ten times a second each. With three Sweepers and two nemeses that is 50 passes over at most 2,200 puffs a second, which is small.
- Shelter raises the number of puffs alive by up to 1.8 times in a pocket. `MAX_DENSE` is 1,800 and a hard drift keeps about 250 alive in the open, so there is room.
- Run `tools/bench.gd` with `enemies=100 blasts=50` on a Tract block and on a Queue set piece before calling it done.
