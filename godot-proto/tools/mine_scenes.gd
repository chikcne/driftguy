extends "res://tools/drive_route.gd"

# Stages the Subterranean zone's set pieces during a drive_route run, so that
# a windowed run can screenshot them without waiting for them to happen:
#
#   MINE_SCENE=prop|knocker godot --path . --display-driver x11 --disable-vsync --fixed-fps 60 -s res://tools/mine_scenes.gd -- from=subterranean_path skip=1500 clock=1000 minutes=0.5 raiders=on shots=DIR every=1
#
#   prop     a file of Pit Bikes is put behind the car and the next pit prop
#            ahead is knocked out as the car passes it.
#   knocker  (use clock=1801) the first Knocker is stunned by a roof fall the
#            first time it is half way across, and made to rise after that.
#
# Everything else is drive_route.gd's: see it for the arguments.

var _scene := OS.get_environment("MINE_SCENE")
var _stage := 0
var _target: MineShift.Prop = null


func _process(delta: float) -> bool:
	var done := super._process(delta)
	if _main == null or not _started or done:
		return done
	var biome := Biomes.named("subterranean") as BiomeSubterranean
	var ctx: BiomeContext = _main._biomes.ctx
	var car: CarBody = _main._car
	match _scene:
		"prop":
			if _stage == 0:
				for prop in MineShift.props:
					if not prop.done and prop.x > car.x + 45.0 and prop.x < car.x + 70.0:
						_target = prop
						_stage = 1
						var heading := car.heading
						for n in 12:
							var back := 9.0 + 3.0 * float(n)
							ctx.spawn(BiomeSubterranean.PITBIKE, car.x - sin(heading) * back, car.z - cos(heading) * back, heading)
						break
			elif _stage == 1 and car.x > _target.x - 2.0:
				biome.shift.snap(_target, ctx)
				_stage = 2
		"knocker":
			for m in biome.knocker._minds:
				if _stage == 0 and m.mode == Knocker.LUNGE and m.head > m.reach * 0.5 + 10.0:
					var at := biome.knocker._segment(m, 2)
					biome.rock.fall(at.x, at.y, true, {"forced": true, "warning": 0.25})
					_stage = 1
				elif _stage == 1 and m.mode == Knocker.TRAVEL and MinePlan.depth(car.x + car.vx, car.z + car.vz) > Knocker.RISE_ROOM:
					m.step = 4
					m.timer = 0.0
					_stage = 2
	return done
