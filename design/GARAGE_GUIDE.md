# Building a garage

Every outpost has a garage: the room the car is shown in on the outpost screen. This is how to build one. The reference is Last Pump, `godot-proto/scripts/garages/desert_path.gd`; read it beside this guide.

## The short version

1. Create `godot-proto/scripts/garages/<outpost_id>.gd`. The 15 ids are `desert_path`, then `<biome>_path` and `<biome>_rail` for `plains`, `rainforest`, `suburban`, `urban`, `subterranean`, `magma` and `hell`.
2. Start it with `extends Garage` and override `_build()`.
3. In `_build()`, call `outside()`, `ambience()` and `shell()`, then furnish the room with `put()` and `walls["left"].mount()`.
4. Look at it with the screenshot tool (below) and adjust.

An outpost with no script gets `default.gd`. Nothing else needs to be registered.

```gdscript
extends Garage

func _build() -> void:
	outside()
	ambience(Color(0.34, 0.31, 0.35))
	shell(11.0, 12.0, 4.6, {
		"wall": Palette.CONCRETE, "style": "blocks",
		"doors": {"front": {"width": 4.8, "height": 3.5}, "back": {"width": 4.8, "height": 3.5}},
	})
	walls["right"].mount(GarageProps.bench(2.6), 6.0, 0.0, 0.4)
	walls["back"].mount(signboard("MY OUTPOST"), 5.5, 3.6, 0.05)
	hanging_lamp(Vector3(0.0, 3.6, 0.4), {"shadow": true})
```

## Garage space

Every position and angle in a garage script uses the same space.

- The car stands at the origin, on the floor at `y = 0`.
- `+Z` is ahead of the car, `+X` is its right, `+Y` is up. Units are metres.
- An angle in degrees turns clockwise seen from above: 0 faces `+Z`, 90 faces `+X`.
- The car drives in from behind (`-Z`) and leaves ahead (`+Z`). So the door it arrives through is in the back wall and the door it leaves through is in the front wall.

The camera's yaw uses the same angles: at yaw 0 the camera is ahead of the car looking back at its nose, and at 90 it is on the car's right. The opening view of most garages is around yaw 35, which shows the car's front and right side with the back and left walls behind it. Put what you most want seen on those two walls.

## What the outpost screen does with it

The screen parks the car, orbits a camera around it and runs these stages: the car rolls in, the keeper talks, the weapons come off and the payout is counted, the shop opens, the car rolls out. Whichever wall is between the camera and the car dissolves, and what is mounted on it goes with it, so you never need to think about the camera being blocked. While the shop is open the screen slides the camera a few metres sideways to make room for it, and the walls go for where it has slid to; so run the floor on a few metres past the walls, or the land outside shows in a corner of the view. The roof dissolves when the camera rises above it.

## The pieces

All of these are methods of `Garage` (`scripts/garages/garage.gd`), which has a comment on each.

### The land outside: `outside(biome, opts)`

Lays the biome's painted ground to the horizon and sets the sun, haze and sky from the biome's own look. Leave `biome` empty for the biome the outpost opens into.

| Option | Meaning |
| --- | --- |
| `"clock"` | Run seconds whose time of day to show. 0 is morning. |
| `"sun_yaw_deg"` | Where the sun stands. 0 is ahead of the car, 180 behind. Default 200. |
| `"sun_elevation_deg"` | How high it is. A low sun reaches further in through a door. Default 31. |
| `"sealed"` | `true` for a room with no outdoors, such as a shaft bottom. |

### How bright the room is: `ambience(color)`

The light where no lamp and no sun reaches. The car is lit by it too. Values around 0.3 give a room lit by its door; 0.45 is a bright room; 0.15 is a cave that depends on its lamps.

### The building: `shell(width, depth, height, opts)`

A rectangular room around the car: a floor, four walls and a roof. The walls are kept in `walls` as `"front"`, `"back"`, `"left"` and `"right"`.

| Option | Meaning |
| --- | --- |
| `"wall"`, `"trim"`, `"floor"`, `"roof"` | Colours. `"roof": false` leaves the room open to the sky. |
| `"dado"`, `"dado_height"` | A second colour for the foot of the walls and how high it goes. |
| `"style"`, `"floor_style"`, `"roof_style"` | `plain`, `corrugated`, `planks`, `blocks`, `tiles`, `panels` or `slabs`. |
| `"doors"` | `{"front": {"width": 4.6, "height": 3.4, "at": 0.0}, "back": {...}}`. `"at"` shifts the door along its wall. |
| `"windows"` | `{"left": [{"at": 3.0, "width": 1.6, "height": 1.0, "sill": 1.4}]}`. |
| `"skylights"` | `[Rect2]` in X and Z: holes in the roof that let the sun fall on the floor. |
| `"rafters"` | Colour of the roof beams, or `false`. |

For a room that is not a rectangle, build it from `wall(from, to, height, color, opts)`, `floor_slab(centre, size, color, opts)` and `roof_slab(centre, size, height, color, opts)`. A round room is a ring of short walls. A room with no walls, such as a deck under a stilt house, is a floor and some `GarageProps.pillar()` posts. Give each open side an `open_side(from, to, height)` and `mount()` the posts, blinds and furniture of that side on it: they then dissolve when the camera goes behind them, as a wall's fittings do. `side.sheer(node, 0.5)` makes something mounted there see-through, for netting or gauze (`rainforest_path.gd`). For a pit under the car, lay the floor as four slabs around the hole (or build it as a mesh of your own) and call `dig(Rect2(x, z, width, depth))`, which cuts the same hole in the land outside so the pit can be seen into (`urban_rail.gd`, the Carbarn).

For a wall that is not a flat slab (boards with gaps, an arch, a gable), build the mesh yourself and give it to `wall_from(mesh, from, to, height)`. The mesh is in wall space: X along the wall from its left end as seen from inside, Y up, the inner face at Z = 0 and the thickness behind it at +Z. It dissolves and takes `mount()` like any wall. For anything else that would stand between the camera and the car, such as a pitched roof, a loft or a tall engine, use `piece(mesh, on_plane, inward)`: it goes when the camera passes behind the plane, and `piece.adopt(put(...))` sends props with it. `piece(null, ...)` is the plane alone. `wall.adopt()` does the same for a wall, as for door leaves standing open outside. A thing that stands in the room itself, where no plane suits it (a column, a parked tram, a lamp on a stand), gets `in_the_way(from, to, girth, height).adopt(put(...))`: `from` and `to` are the ends of its footprint on the floor, and it dissolves only while it is within `girth` metres of the camera's line of sight to the car, and not when the camera looks over the top of it (`urban_rail.gd`). A thing that hangs has a `foot` as well, the height of its underside, and stays while the camera looks in below it. A piece that leans on another names it in `goes_with` and dissolves whenever that one does (the lantern clumps of `hell_path.gd`).

A mesh mounted on a wall has its own +X towards *smaller* `along`: a label for the plate at X = 0.6 of a kit mounted at `along` goes at `along - 0.6`.

For land outside that is not flat, call `shape_land(height_at, cell_metres)` after `outside()`, where `height_at` takes X and Z and gives the height; it does not go with `dig()` (the road coming down to Last Light, `hell_path.gd`). For shapes that are not boxes, `ModelKit` has `slab(corners, depth, color)`, a plate with its four corners anywhere, and `tube(points, sizes, across, color)`, a bone, pipe or bent cable; `ModelKit.add()` sets down copies of a mesh already built.

### Where the car stands: `park_at(spot, yaw_deg)`

By default the car is at the origin. Call `park_at()` after `shell()` to stand it somewhere else: raised on a platform or a turntable deck, off to one side, or turned. It also moves the camera's centre and the car's way in and out to suit.

```gdscript
put(GarageProps.turntable(5.0), Vector3.ZERO)
park_at(Vector3(0.0, 0.04, 0.0))            # on the deck, 4 cm up

put(GarageProps.platform(Vector3(3.2, 0.3, 5.6)), Vector3.ZERO)
put(GarageProps.ramp(3.2, 3.0, 0.3), Vector3(0.0, 0.0, -5.8))
park_at(Vector3(0.0, 0.3, 0.0))             # on a lift, 30 cm up
```

A car parked above or below the ground climbs to its spot over the last `car_ramp` metres (3 by default) of its way in.

For ground of the garage's own on the way in or out (a loading ramp, the deck of a wagon), override `car_moved(car, at)`. The view calls it each time it moves the car, with where the car is in garage space; set `car.position.y` and tip the car with `car.rotation.x`. Vine End Motorail (`suburban_rail.gd`) takes the height of the ground under each axle and drives the car up a ramp onto its dock, and up a let-down deck onto a wagon when it leaves.

A car that comes or goes by a cage or a hoist: put `car_entry` or `car_exit` straight above or below `car_spot`. The view then lowers or raises the car where it stands instead of rolling it, and `car_moved()` tells the garage how high it is, to move the deck with it. At Station Nine (`subterranean_path.gd`) the cage drops down the shaft with the car when it leaves; at the Sump Yard (`subterranean_rail.gd`) the wagon hoist brings it down on arrival. `GarageAir.drips()` is water falling from a rectangle overhead, for under a shaft or a leaking roof.

A car that backs in: put `car_entry` ahead of the spot, at +Z, with the way out (`hell_rail.gd`, whose shed road ends at a buffer stop).

### The camera

Set these in `_build()` if the defaults do not suit the room:

```gdscript
camera_home = {"yaw_deg": 40.0, "tilt_deg": 14.0, "distance": 8.2}
camera_limits = {"min_distance": 6.0, "max_distance": 9.0, "min_tilt_deg": 5.0, "max_tilt_deg": 50.0}
camera_centre = Vector3(0.0, 0.85, 0.0)     # park_at() sets this for you
```

Keep `max_distance` under about 12, or the camera shows more of the land outside than of the room.

### Props

`put(thing, position, yaw_deg, scale)` stands a prop on the floor. `walls["left"].mount(thing, along_m, height_m, out, turn_deg)` fixes one to a wall, facing into the room: `along_m` is metres along the wall counted left to right as seen from inside, `height_m` is above the floor, and `out` is how far it stands off the wall. Both take a mesh or a node.

`GarageProps` (`scripts/garages/garage_props.gd`) builds the meshes, each with its sizes and colours as arguments:

- **Furniture**: `bench`, `shelf`, `lockers`, `tool_cart`, `stool`, `crate`, `barrel`, `jerrycan`, `tyre_stack`, `scrap_pile`, `engine_stand`, `fuel_pump`, `sandbags`, `pillar`, `chain_hoist`.
- **For a wall**: `tool_board`, `tag_board`, `tally_marks`, `banner`, `pipe_run`, `vent_fan`, `ladder`, `leaning_tyre`, `roller_door`.
- **On the floor**: `floor_stripe`, `hazard_strip`, `bay_marks`, `rug`, `oil_stain`.
- **Under the car**: `turntable`, `platform`, `ramp`.
- **Outside**: `road`, `rail_track`, `boom_gate`.

`signboard(text, opts)` makes a board with lettering to `put()` or `mount()`.

When no prop fits, build your own with `ModelKit` in the garage script, as `desert_path.gd` does for the chalk on its string and the canopy over the pumps. A colour with alpha below 1 glows by itself; `Garage.glow(color)` makes one.

### What is seen through the door

`put_outside(thing, position, yaw_deg, scale)` stands anything outside, lit as outdoors. `scenery(prop, position, yaw_deg, scale, of_biome)` stands one of the biome's own scenery props there: `rockA`, `rockB`, `spire`, `cactus`, `deadTree`, `shrub`, `pebble`, and the desert's `wreck`, `tire`, `shack`, `tower`, `wall` and `pylon`, which every biome keeps. Pass `of_biome` to take the prop from another biome's set, for an outpost on a border that shows the last biome through its back door.

Last Pump's front door shows a road (`GarageProps.road`), a boom gate, two towers and the path's poles shrinking east. Compose the view in the same way: something close to the door, something in the middle distance, something on the horizon. Fog takes anything past about 150 metres.

### Lamps

`hanging_lamp`, `wall_lamp`, `tube_light`, `work_light`, `fire_barrel` (which flickers) and the bare `lamp(position, color, energy, range)`. Each adds its fitting and its light.

- At most 7 lamps in a garage; the phone's renderer lights a mesh with no more. The script warns when you go over.
- At most one lamp with `"shadow": true`.
- `flicker(light)` makes any light gutter like a fire, as `fire_barrel` does.
- `GarageAir.shaft(garage, centre, half_across, half_up)` is a blade of light through the air from an opening, a gap between boards or a skylight, along the sun or `toward` a direction, with `dust` motes in it if asked. `GarageAir.dust()` is the motes alone. `GarageAir.mist(garage, centre, size)` is mist or steam lying level and drifting: over a grating (`magma_path.gd`, the Headworks) or a quench trough (`magma_rail.gd`, the Tapping Floor). A shaft only adds light to what is behind it, so keep `strength` low (0.01 to 0.05) and look at it from against the light as well as with it.
- A bare `lamp()` can be put anywhere, including below the floor or in a pit to light the car from underneath.

### Reacting to the stages

Override `stage_changed(stage)` to move something of the garage's own when the screen moves on. The stage is `"arriving"`, `"talking"`, `"paying"`, `"shopping"` or `"leaving"`. Animate with a tween. If you also override `_process`, call `super(delta)` so fire barrels keep flickering. The view follows `car_yaw_deg` every frame, so a garage can turn the car where it stands by tweening it, as Longwire Halt's turntable does (`plains_rail.gd`).

`profile` is the player's `Profile` (it may be `null` in tools), for a garage that shows something of it. Last Pump counts the player's runs in chalk.

## Looking at it

```sh
cd godot-proto
printf '[display]\nwindow/size/no_focus=true\n' > override.cfg    # delete it afterwards
godot --path . --display-driver x11 --disable-vsync --fixed-fps 60 \
  -s res://tools/outpost_shots.gd -- /tmp/shots outposts=desert_path
```

This saves a screenshot of every stage of an arrival, five orbit angles and the screen as a run starts. Useful arguments:

- `outposts=plains_rail,hell_path` or `outposts=all`.
- `shots=flow,orbit,start,parts`. `parts` shows each chassis part at tiers 0, 3 and 5.
- `views=285:9:9,200:10:9` replaces the orbit angles with your own (`yaw:tilt:distance`) and hides the shop, to look at one wall.
- `visits=5` makes five earlier visits first, to see a later conversation.

Run it with `--headless` to check that a garage builds without errors; it draws nothing then.

## Limits to know about

- Walls are straight. A curve is a run of short walls.
- The car always arrives and leaves in a straight line: a roll along the ground, or a lift straight up or down where it stands (a `car_entry` or `car_exit` above or below the spot). A garage animates its own machinery in `stage_changed()` and `car_moved()`; `car_moved()` can raise and tip the car along that line, and no more.
- The weapons always come off the same way, flying off to the sides. A crane or a hoist can move at the same time but does not carry them.
- There is no glass or other see-through material. A window is a hole.
- Everything is flat-coloured boxes, cylinders and blobs under the painted shader. Detail comes from many small pieces and from colour.
