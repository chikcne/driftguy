extends SceneTree

# Prints the plan of the Subterranean zone's mine for a seed: every segment
# along the path, and how the length divides between the kinds.
#
#   godot --headless --path . -s res://tools/mine_plan.gd -- [seed=N] [from=subterranean_path]


func _init() -> void:
	var seed_value := Route.DEFAULT_SEED
	var from := "subterranean_path"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("seed="):
			seed_value = int(arg.trim_prefix("seed="))
		elif arg.begins_with("from="):
			from = arg.trim_prefix("from=")
	Route.generate(seed_value, from)
	var started := Time.get_ticks_usec()
	MinePlan.ensure()
	print("mine_plan: seed %d, built in %.1f ms" % [seed_value, float(Time.get_ticks_usec() - started) / 1000.0])
	print("mine_plan: %s" % MinePlan.describe())
	for seg in MinePlan.segments:
		var span := MinePlan.segment_span(seg)
		print("  %6.0f to %6.0f  %s" % [span.x, span.y, MinePlan.TYPE_NAMES[MinePlan.segment_type(seg)]])
	for room in MinePlan.rooms():
		var u := MinePlan.u_at_x(room.x - Route.round_origin().x)
		print("  room at path %.0f m, %.0f m off it, %.0f by %.0f" % [u, absf(MinePlan.locate(room.x - Route.round_origin().x, room.y - Route.round_origin().y).y), (room.z + room.w) * 2.0, room.w * 2.0])
	started = Time.get_ticks_usec()
	var open := 0
	for i in 20000:
		if MinePlan.depth(float(i % 200) * 3.0 + 500.0, float(i / 200) * 2.0 - 100.0) > 0.0:
			open += 1
	print("mine_plan: depth() takes %.2f us (%d of 20000 samples open)" % [float(Time.get_ticks_usec() - started) / 20000.0, open])
	quit()
