# World guide: what the world gives a biome

For whoever builds a biome from its brief in `design/biomes/`. This says what the world-and-route code already does for you, how to ask it for things, and what it does not do, so you know what to bring yourself. The code is `scripts/route.gd` (the corridor), `scripts/world.gd` (the ground and everything on it), `scripts/chunk_layout.gd`, `scripts/street_grid.gd`, `scripts/outposts.gd`, `scripts/rails.gd`, and the "Scenery, obstacles and roads" half of `scripts/biomes/biome.gd`.

You configure the world from your `scripts/biomes/<id>.gd`. You should not need to edit `route.gd` or `world.gd`. If you do, keep the change general and say so when you land.

## 1. The shape of the world

- **Coordinates.** +X is east, +Z is north, heading 0 faces north and `PI / 2` faces east. The camera always looks north, so east is to the right of the screen. A round's start outpost is at the origin and the car starts facing east.
- **The corridor.** Biomes are bands along X in `Route.BIOME_ORDER`, each `Route.BIOME_SPAN` (22,200 m) wide. The whole corridor is a function of the run's seed. A round only chooses which outpost is the origin, so the same place looks the same in every round of a run. `Route.round_origin()` converts: a round position plus it is a corridor position.
- **Two worlds.** Desert to Urban are the surface. Subterranean, Magma and Hell are underground, reached by the shaft in Urban's outposts. Each world has a wall at its ends.
- **Borders.** One biome gives way to the next over `Route.BORDER_BLEND` (400 m). `Route.biome_blend_at(x, z)` gives the two biomes and how far across, and `Route.biome_weight_at(id, x, z)` gives 0 to 1 for one biome: fade hazards on that. In the blend band each 64 m chunk is dressed as one biome or the other by a roll of dice, and the look fades with the car.
- **Outposts.** A path outpost and a railway outpost stand on each border, 2 to 3.2 km apart north to south. The ones east of the round's start are open (green lamps, gate up), the rest closed (red, barred). `Route.outposts()` lists them. Scenery keeps clear of each yard and of a 70 m strip in front of its gate.
- **The Terminus.** Hell has no outposts at its east end. The path stops at the centre of a round pit `Route.TERMINUS_RADIUS` (95 m) across and the track stops at its rim, to one side. `Route.terminus()` gives it. `Route.next_outpost_id()` is `""` once it is the next stop, and `Route.distance_to_outpost()` then measures to its west gate. The pit is kept open and empty; the Hell biome builds what stands in it.

Every drive from an outpost to the next is about 24.6 km of path, 13 minutes at the car's top speed of 31.8 m/s.

## 2. The path and the railway as lines

Both always run east: each is one z for every x. That is what makes them cheap to ask about, and it means **neither can turn back on itself or run due north**. A street grid has to be laid to the path, not the path to the grid (see section 6).

Distance along a line is in metres. For the path it counts from the world's west border, so it means the same place in every round. For the track it counts from the track's west end.

| Call | Gives |
| --- | --- |
| `Route.path_at(along)` | `Vector3(x, z, heading)` at a distance along the path |
| `Route.path_locate(x, z)` | `Vector2(distance along, metres to the right)` of the nearest point of the path. South of an eastbound path is positive |
| `Route.path_distance(x, z)` | metres to the centre line |
| `Route.path_along_at_x(x)` | the distance along where the path crosses that x |
| `Route.biome_along(index)` | the distance along where a biome begins, so "4,600 m into the Plains" is `path_at(biome_along(1) + 4600.0)` |
| `Route.path_point_ahead(x, z, metres)` | the point that far on from the nearest point (negative looks back) |
| `Route.nearest_path_point`, `travel_heading_at`, `near_path`, `path_point_at_x` | as their names say |
| `Route.rail_at`, `rail_locate`, `rail_distance`, `rail_along_at_x`, `rail_length` | the same for the track |
| `Route.crossings()` | the distances along the path at which it crosses the track |
| `Route.depot_sites()` | each depot as `(x, z, 1 if empty)` |

`Rails` measures its own `s` from where the round started and only builds track near the car. Use `Route` for laying things out and `Rails` for what a train is doing.

To shape the lines in your biome, set these in your `_init()`:

| Knob | Default | Effect |
| --- | --- | --- |
| `path_wander`, `rail_wander` | 1.0 | Multiplies the wander. 0 is a smooth line from border to junction to border. Less wander is a shorter drive |
| `path_sweep` | 1.0 | Makes the path's bends that many times larger and longer: gentler bends, the same length of drive. The Plains use 2.0 for nothing tighter than about 350 m |
| `path_drift` | 1.0 | How far north or south the path ends up across the biome. 0: it leaves at the z it came in at |
| `junction_metres` | 0 | Where the junction depot stands, in metres east of the border. 0 picks 2.8 to 4.9 km by seed |
| `junction_path_share` | 0.35 | How much of the gap between the two outposts the path covers to reach the junction. 0: the track comes all the way over and the path does not bend for it |
| `depot_spacing` | 4200 | Metres between hoard depots after the junction |
| `depots_certain` | false | A hoard depot is not built where the track runs within 180 m of the path. True moves such a site east to open ground instead of dropping it (the Desert: its first hoard must be there, because no War Train comes before it) |
| `train_waits_for_hoard` | false | No War Train until the car has been to a depot's hoard this round |
| `train_first_seconds`, `train_every` | (15, 30), (60, 95) | Least and most seconds before the first train (after the track is first seen, or the hoard is reached) and between trains |
| `train_consist` | [] | What the War Train is made of, front to back, from the kinds in `TrainSystem.CAR_DEFS`. Empty: longer with each train, to six cars |
| `train_crew_scale`, `train_band_scale` | 1.0, 1.0 | Its crew's and weak bands' health against the usual |
| `path_half_width`, `path_paved`, `path_wrecks_per_km` | 3.4, 0, 0 | The path itself |

Override `trains_run(x, z)` to say where no train may set out (Hell: within 2 km of the end of the line). A train sent off with `train.leaving = true` runs on past the car at full speed and is gone once out of sight.

For bends of your own in one stretch, override `path_offset_at(into_x)`: metres added to the path's z at `into_x` metres east of your west border, on top of the wander. The Desert weaves the path through its Boneyard and Spires with it and leaves the rest alone. Keep it zero and flat at both borders and near the junction, and keep the sum inside what `tools/verify_route.gd` allows: no bend tighter than 90 m.


A path of right angles, through a street grid, uses the same hook: set `shapes_path = true` and `path_wander = 0` and have `path_offset_at()` answer the grid's z, with each north-south leg run over a few metres of x (the Suburban zone's Parkway, `SuburbPlan.path_bz`). `tools/verify_route.gd` then does not ask it to be smooth. `Route.rail_side(biome_index)` says which side of the path the railway is on, and may be asked while the corridor is being laid out. If you put something across the path that a driver has to steer through, override `way_round(from, target)` to say where to aim: only the self-driving tools ask.

For a city, where nothing may bend: `rail_straight = true` runs the track dead straight from border to border, and `lays_path = true` makes the path's z that of the border it came in at plus `path_offset_at()` and nothing else, so the offset must end at `Route.rail_gap(index()) - Route.rail_gap(index() + 1)`. `hard_border = true` keeps the neighbour's scenery from being mixed into the chunks at a border (the Urban zone has all three, `UrbanPlan.path_bz`).

Changing the wander changes the path's length, so rerun `tools/drive_route.gd` and keep the drive near 13 minutes. Run `tools/verify_route.gd` after any change to these.

## 3. Laying out the ground

The ground streams in as 64 m chunks. Each chunk belongs to one `Biome` (its `zone`) and is laid out in this order: depot, outposts, solid ground, lot buildings, wrecks on the path, your features, your `lay_out_chunk()`, then ruins or a drift gate, the scatter, lying scrap, pebbles, shrubs and brush. Later things keep clear of earlier ones.

**Knobs** (all in `biome.gd` with their defaults): `scatter` (rows of `[prop, weight]`), `scatter_min`, `scatter_max`, `scatter_scale`, `pebbles`, `shrubs`, `ruins_chance`, `gate_chance`, `gates_between_obstacles`.

**Props** are named as in `Props.build_props()`. A prop is drawn with your biome's mesh for it where `BiomeProps` has one, and keeps the Desert prop's collider, roots and loose body. A mesh `BiomeProps` gives your biome under a name no Desert prop has (the Plains' `fence`, `cairn`, `windpump`) is a prop too, with no collider: `add_mesh()` draws it, brush can be made of it, and you add colliders with `add_collider()`. A new kind of prop (a new collider, a breakable that is not a barrel, a brittle flag) is not something the world adds for you: add it to `Props` and say so.

**Props of your own.** Override `own_props()` to return props only your biome has, as `name -> Props.PropDef`: a mesh, its colliders, scale range, roots or loose body. The world takes them on the first time one of your chunks is dressed and they are then named like any other in `place()`, `set_down()`, `add_mesh()`, `features` and `brush_prop`. No other biome sees them. The Rainforest's bush, fern, stump, log pile, path marker and foxfire are made this way (`scripts/biomes/rainforest/forest_props.gd`).

**Features along a line.** `features` is a list of rows, each a `Dictionary`. Distances are metres of line into the biome from its west border (for the Desert's track, from its buffer stop).

```gdscript
features = [
	# A lantern every 90 m, 8 m off the path, on alternate sides.
	{"prop": "pylon", "every": 90.0, "first": 45.0, "across": 8.0, "alternate": true},
	# Set pieces at chosen distances, built by place_feature() below.
	{"call": "roadblock", "at": [3200.0, 9100.0, 15400.0], "reach": 40.0},
	# Something beside the track every 400 m, between 5 and 12 km in.
	{"prop": "wall", "line": "rail", "every": 400.0, "across": -9.0, "from": 5000.0, "to": 12000.0},
]
```

Keys: `prop` or `call`; `line` (`"path"` or `"rail"`); `every` with `first`, or `at`; `from` and `to`; `across` (metres to the right, negative for left); `alternate`; `turn` (radians added to the line's heading); `scale`; `reach` (for a `call` row: how far the set piece reaches from its point, so neighbouring chunks are asked too). A `prop` row is set down without checking that it fits, so one with `across` 0 blocks the path.

**The hook.** Override these on your `Biome`:

```gdscript
func lay_out_chunk(layout: ChunkLayout) -> void:
	# Vary the scatter by place.
	if layout.into > 15000.0:
		layout.scatter_max = 1
		layout.ruins_chance = 0.0
	if layout.height < -1.5:
		layout.scatter = LOW_GROUND_SCATTER
	# Set things down.
	if layout.fits(x, z, 6.0):
		layout.place("spire", x, z, yaw)

func place_feature(layout: ChunkLayout, row: Dictionary, count: int, x: float, z: float, heading: float) -> void:
	...
```

`ChunkLayout` carries where the chunk is (`x0`, `z0`, `size`, `along`, `across`, `into`, `height`, `biome_index`), the scatter it is about to get (`scatter`, `scatter_min`, `scatter_max`, `pebbles`, `shrubs`, `brush`, `ruins_chance`, `gate_chance`, all yours to change), and the tools:

| Call | Does |
| --- | --- |
| `fits(x, z, radius)` | true when something that size is clear of the path, track, depots, outposts, solid ground and everything already down |
| `place(prop, x, z, yaw, scale = 0)` | sets a prop down if it fits, with its collider, roots or loose body |
| `set_down(prop, x, z, yaw, scale = 1)` | the same without asking |
| `add_mesh(prop, transform)` | a picture only |
| `add_collider(x, z, radius, hard = true, makes_gates = false)` | a round collider of your own |
| `add_colliders(circles, hard = true, makes_gates = false)` | the same for one thing that takes several: no gate forms inside it |
| `add_wall_collider(x, z, radius)` | a circle only raiders meet; `Biome.push_out()` is what holds the car off the wall it stands for (section 4) |
| `reserve(x, z, radius)` | keeps scatter, ruins and gates clear |
| `add_brush(x, z, scale, yaw = 0)` | one plant of brush (section 5) |
| `add_scrap(points)` | a group of lying scrap |

Three rules. Everything must come out the same each time the chunk streams in: take randomness from `layout.rng` or `SimMath.hash2()` of a position, never `randf()`. Only set down what falls inside the chunk (`layout.inside(x, z)`; the tools ignore the rest), so a set piece that spans chunks is built piecewise by each. And keep it cheap: this runs for five chunks whenever the car crosses a chunk edge.

**A stretch that is something else.** `opening` and `opening_metres` lay the first part of a biome out as another `Biome` with its own look and props: Suburban opens on `BiomeHighway` for 4 km.

## 4. Solid ground: caves, walls and blocks

`Route.blocked_at(x, z)` is true where nothing can drive, stand or spawn. Two rules make it, and a biome may use either or both.

- **Caves.** `open_half_width` above 0 makes rock of all ground further than that from both the path and the track. Override `open_half_width_at(into)` to vary it along the biome: Hell is open until its Throat, then narrows.
- **A mask of your own.** Set `solid_mask = true` and override `solid_at(x, z)`. It must be a pure function of the position and `Route.run_seed`: it is asked again whenever ground streams back in.

The path and the track (with a margin), depots, outposts and the Terminus are never solid, whatever your mask says. So the path always cuts a way through.

The world fills solid ground in cells `wall_cell` metres across (16, or 8 for streets). Each cell on the face of the rock gets a round collider, which is what raiders steer by, since the native code only knows circles. Cells with rock on all four sides get none. With `walls_flat = true` the car (and anything else that uses `World.resolve`) meets the cells as flat-sided squares that join into straight walls; otherwise it meets the same rounds. One `wall_prop` is drawn on each cell at `wall_scale`; set `wall_prop = ""` and draw your own walls in `lay_out_chunk()` with `add_mesh()`.

**Walls of your own.** Set `builds_own_walls = true` (with `solid_mask`) and the world marks no cells, lays no wall colliders and draws no wall props in your chunks: you build the rock in `lay_out_chunk()`, with `layout.add_collider()` for what raiders and the car meet and `layout.add_node(node)` for a mesh or light of the chunk's own, which is freed when the chunk streams out. `solid_at()` is still what `Route.blocked_at()` answers with. The Subterranean zone does this (`scripts/biomes/subterranean/mine_rock.gd`): its walls are a distance field, with circle colliders on a 4 m lattice along every face, each as large as it is deep in the rock.

**Walls of an exact shape.** With `pushes_out = true` the car and every loose body are held off your walls by `push_out(x, z, radius)`, which answers how far to move a circle to bring it clear (ZERO when it touches none). It is asked every step, so keep it arithmetic: find the one or two blocks near the point, not a list. Lay `layout.add_wall_collider()` circles just inside the same walls for the raiders. The Urban zone's chamfered blocks are done so (`UrbanPlan.Slab`). Where such walls are loaded, `World.resolve()` also answers a car wedged between two circles with the way out of both. Everywhere else it still answers with the last one it met, by which a car nosed into a V can stand still while its speed climbs to 25 m/s; lift the `_pusher` condition there if your zone needs it.

Queries for spawns, steering and sight lines:

| Call | Gives |
| --- | --- |
| `Route.blocked_at(x, z)` | whether a point is solid |
| `Route.nearest_open(x, z, reach = 96)` | the nearest open ground |
| `Route.sight_blocked(x0, z0, x1, z1)` | whether solid ground stands between two points |
| `Route.path_at(...)`, `path_point_ahead(...)` | an open point ahead or behind along the gallery: the path is always open |
| `World.line_of_fire(x, z, heading, length)` | how far a shot along the ground gets before hard scenery stops it |
| `World.obstacles_near(x, z, radius)` | every collider and standing plant near a point, as `(x, z, radius)` |

These know the mask, not the scenery: a point can be open and still have a rock on it. `World.resolve()` on a small radius moves a point off scenery.

For raiders, keep the walls a raider meets within any 35 m under `World.AVOID_MAX_OBS` (48). 8 m cells along both sides of a street are about 18.

## 5. Other machinery

**Brush** is undergrowth that only the car meets. `brush` is how many plants a chunk gets, and `add_brush()` places more by hand. The knobs are `brush_prop`, `brush_scale`, `brush_radius` and `brush_drag`. Brush is not in the grids the native code reads, so raiders drive through it. The car shreds what it touches: the plant vanishes and the car loses `brush_drag` of its speed (half with the Ram Plow). `World.shred_brush(x, z, radius)` clears it for blasts and the like and returns the count; pass `regrow = true` to bring it back. `World.on_brush_shredded` is called with `(x, z)` for each plant, for a leaf burst or a stub. A chunk holds at most 1,024. Brush streams with its chunk, not in a smaller radius of its own. Whether the railway, a depot, the path or an outpost can reach a chunk is asked once for the whole chunk, so a plant in a chunk far from all four costs none of those checks.

**Colliders at run time.** `World.add_collider(x, z, radius, hard = true)` returns an id; `World.remove_collider(id)` takes it away. They reach the car, raiders and loose bodies within 0.25 s, or at once after `World.refresh_colliders()`. They make no drift gates and are forgotten when the world is reset. Cap how many you keep: every one is in the grid raiders search.

**Things thrown about.** `World.drop_loose(prop, x, y, z, yaw)` sets a prop's loose body down as if it had been knocked over there, `World.take_loose(body)` takes one away, and `World.flatten_lane(x, z, heading, length, half_width)` knocks over everything in a lane that can be, and its brush, without moving what comes through (the Groundskeeper's deck). `World.get_loose_bodies()` lists what is loose.

**Seeing through tall scenery.** `World.set_cutaway(at, radius, above = 4.5, kept = 0.3)` thins the scenery that stands between the camera and a point: fragments more than `above` metres over the point whose line of sight lands within `radius` of it are dithered down to `kept` of their pixels. Call it each frame with the car's position from your `update()` and clear it with a radius of 0 in `exit()`; it is off unless a biome asks. The Rainforest uses it so that a tree crown never hides the car. It is three uniforms on `shaders/look/scenery_painted.gdshader` (`cutaway`, `cutaway_above`, `cutaway_kept`), skipped in the shadow pass, so shadows stay whole.

**Passing as scenery.** `World.scenery_material()` is the material props are painted with. A creature batch given it (`batch.instance.material_override`) is lit, shaded and cut away exactly as the trees round it, which is how a sleeping Rootwalker cannot be told from one.

**Drift gates.** A gate forms between any two obstacles a gate's width apart. Set `gates_between_obstacles = false` where buildings would make a gate of every gap; gates the generator places (`gate_chance`) still count, and so do colliders you add with `makes_gates = true`.

**Streets.** `Biome.streets()` reads the grid your look paints, and `StreetGrid` answers questions about it as static functions: `from_roads`, `in_block`, `road_at`, `to_road`, `heading_along`. `lot_buildings` stands a building on a share of the plots between the streets, which is Suburban's first pass. Override `street_origin()` to move the grid: the ground is painted to match in a round that starts in your biome. A look can also have the ground shader's `city_*` uniforms set by the biome when the car enters it, for streets of more than one width, an avenue with a track down it and paved yards (`BiomeUrban._paint_streets`); they are off for everyone else.

**Depots.** Override `depot_meshes(empty)` to redress a depot's buildings by name (`shed`, `fuel_tower`, `tank`, `mast`); the colliders and the hoard stay where they are. Dress the line itself with `"line": "rail"` features, and put level crossings at `Route.crossings()`.

**Hoards.** Override `depot_hoard_levels(nth)` to say how many levels the `nth` hoard depot of the run (0 first) is worth at the car's level: 2, 3, 4 and so on by default, and 1.5 to 3 in the Desert.

**Meshes of your own.** Override `decor_meshes()` to return `{name: ArrayMesh}`, built with `ModelKit`: each is registered at start-up as a prop with no colliders, and `layout.add_mesh(name, transform)` draws it. Give it a collider yourself with `layout.add_collider()`. Names are global, so start them with your biome's id. `scripts/biomes/desert/desert_ground.gd` has the Desert's path pole, buffer stop, handcar, sand drift and signboard.

**The path's paint.** The path is painted on the ground from its real centre line, `path_half_width` wide: a dirt track in your look's `path_dirt` colour, or asphalt with lane lines as `path_paved` goes to 1. It is painted over cracks and lava, so those never show through it (`path_seals_cracks` in the look, 1 by default).

## 6. What the world does not do

Bring these yourself, or design round them.

- **Terrain height per biome.** The height field is one formula, and the native code in `native/` computes the same one for raiders, smoke and gibs. A biome cannot flatten or scale it without changing the C++, which is out of bounds. Buildings are sunk to the lowest ground under them instead.
- **A path that follows a grid.** The path and the track cannot run north or south (section 2). For a street grid, straighten the path (`path_wander = 0`, `path_drift = 0`, `junction_path_share = 0`) so it runs due east, and make it your main avenue by putting `street_origin()` on it. The track will still cross your blocks at a slant on its way to and from the junction, with its own strip kept open.
- **Ribbon meshes for the path or the rail bed.** The path is paint. The track is drawn by `Rails` with one set of meshes for every biome. A raised deck or a restyled rail bed is your own mesh, laid with a `"call"` feature along the line.
- **Tunnels, embankments and cuttings.** Features along the track can stand them up as props; nothing shapes the ground for them.
- **Moving a depot off the line or changing its colliders.** Positions come from `junction_metres` and `depot_spacing` only.
- **A cover map.** There is no per-chunk byte map of cover classes. `lay_out_chunk()` can compute cover from a noise function of position and scatter by it.
- **Undergrowth in a smaller streaming radius**, a crown cut-away, fog, rain: the look's.
- **New prop behaviours** (brittle, breakable, a new loose body): `Props` and `LooseSystem`.
- **Surface queries** (grip or a speed cap by ground type), ground fire, landing rings, hazard hooks, spawn placement: the biome framework's, built on the queries above.

## 7. Checking your work

```sh
cd godot-proto
godot --headless --path . --import
godot --headless --path . --quit                       # read it for ERROR lines
godot --headless --path . -s res://tools/verify_route.gd
godot --headless --path . --fixed-fps 60 -s res://tools/drive_route.gd -- from=<your biome>_path
```

`drive_route.gd` drives the path with an unkillable car and no raiders, prints a line a minute and the time to the next outpost, and fails if the car gets stuck. Add `shots=DIR every=10` to a windowed run for screenshots, and `skip=METRES` to start further down the path. The README has the full list.
