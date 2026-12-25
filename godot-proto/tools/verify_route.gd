extends SceneTree

# Checks Route's queries against each other for a round from every outpost:
#   godot --headless --path . -s res://tools/verify_route.gd [-- seed=N]
# Prints each biome's length of path and tightest bend, one line per failed
# check, and exits 1 if there were any.

var _failed := 0


func _initialize() -> void:
	var seed_value := Route.DEFAULT_SEED
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("seed="):
			seed_value = int(arg.trim_prefix("seed="))
	for id in Route.all_outpost_ids():
		Route.generate(seed_value, id)
		_check_round(id)
	print("verify_route: %s" % ("ok" if _failed == 0 else "%d checks failed" % _failed))
	quit(1 if _failed > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		print("FAILED: ", what)


func _check_round(id: String) -> void:
	var biome := Route.round_biome
	var start := Route.path_locate(0.0, 0.0)
	if Route.round_kind == Route.KIND_PATH:
		_check(absf(start.y) < 0.5, "%s: the round starts on the path (%.1f m off)" % [id, start.y])
		_check(absf(start.x - Route.biome_along(biome)) < 1.0, "%s: and at its biome's border" % id)
	_check(Route.biome_index_at(10.0, 0.0) == biome, "%s: the origin is in its biome" % id)
	_check(not Route.blocked_at(0.0, 0.0), "%s: the origin is open ground" % id)

	# Walking the path: points come back where they were put, a metre apart
	# along it is a metre apart on the ground, and nothing on it is solid.
	var from := Route.biome_along(biome)
	var to := Route.biome_along(biome + 1) if biome + 1 < Route.BIOME_ORDER.size() else Route.path_locate(Route.terminus().x, Route.terminus().y).x
	_check(to - from > 20000.0 and to - from < 30000.0, "%s: the biome's path is %.1f km" % [id, (to - from) / 1000.0])
	var tightest := INF
	# A biome that lays its own path out (Biome.shapes_path) may turn it
	# through right angles: the checks that it is smooth do not apply.
	var cornered := Biomes.at_index(biome).shapes_path
	var before := Route.path_at(from)
	var along := from + 50.0
	while along < to:
		var at := Route.path_at(along)
		var back := Route.path_locate(at.x, at.y)
		# A path that turns up a side street covers up to 300 m of it in one
		# sample, which is coarser to look up.
		_check(absf(back.x - along) < 0.5 and absf(back.y) < (0.25 if cornered else 0.1), "%s: path_locate(path_at(%.0f)) = %s" % [id, along, back])
		var step := Vector2(at.x - before.x, at.y - before.y).length()
		_check(cornered or absf(step - 50.0) < 1.0, "%s: 50 m along the path is %.1f m on the ground at %.0f" % [id, step, along])
		_check(not Route.blocked_at(at.x, at.y), "%s: the path is open at %.0f" % [id, along])
		var turn := absf(angle_difference(before.z, at.z))
		if turn > 0.0001:
			tightest = minf(tightest, 50.0 / turn)
		var right := Vector2(at.x + cos(at.z) * 20.0, at.y - sin(at.z) * 20.0)
		var beside := Route.path_locate(right.x, right.y)
		_check(cornered or (absf(beside.y - 20.0) < 1.5 and absf(beside.x - along) < 3.0), "%s: 20 m right of the path at %.0f locates as %s" % [id, along, beside])
		before = at
		along += 50.0
	if Route.round_kind == Route.KIND_PATH:
		print("%-13s %.2f km of path, tightest bend %.0f m" % [Route.BIOME_ORDER[biome], (to - from) / 1000.0, tightest])
	_check(cornered or tightest > 90.0, "%s: the path's tightest bend is %.0f m" % [id, tightest])

	# The track.
	_check(Route.rail_length() > 20000.0, "%s: the track is %.1f km" % [id, Route.rail_length() / 1000.0])
	along = 0.0
	while along < Route.rail_length():
		var at := Route.rail_at(along)
		var back := Route.rail_locate(at.x, at.y)
		_check(absf(back.x - along) < 0.5 and absf(back.y) < 0.1, "%s: rail_locate(rail_at(%.0f)) = %s" % [id, along, back])
		_check(not Route.blocked_at(at.x, at.y), "%s: the track is open at %.0f" % [id, along])
		_check(absf(Route.rail_z_at(at.x) - at.y) < 0.2, "%s: rail_at agrees with rail_z_at at %.0f" % [id, along])
		along += 200.0

	# Depots stand on the track; the first one east of the origin is the empty
	# junction, 3 to 6 km down the path.
	var junction_seen := false
	for site in Route.depot_sites():
		_check(Route.rail_distance(site.x, site.y) < 0.5, "%s: a depot stands on the track" % id)
		if site.x > 0.0 and not junction_seen and Route.biome_index_at(site.x, site.y) == biome:
			junction_seen = true
			var down := Route.path_locate(site.x, site.y).x - start.x
			_check(site.z > 0.5, "%s: the first depot is empty" % id)
			# A path laid along streets is much longer than the way east.
			_check(down > 2500.0 and (down < 6000.0 or (Biomes.at_index(biome).lays_path and site.x < 6000.0)), "%s: the junction is %.1f km down the path" % [id, down / 1000.0])
			_check(Route.path_distance(site.x, site.y) < 60.0, "%s: the path passes the junction (%.0f m)" % [id, Route.path_distance(site.x, site.y)])
	_check(junction_seen, "%s: there is a junction depot" % id)

	# Outposts: closed behind, open ahead, a few km apart on each border.
	for outpost in Route.outposts():
		_check(bool(outpost["open"]) == (int(outpost["border"]) > biome), "%s: %s is %s" % [id, outpost["id"], "open" if outpost["open"] else "closed"])
		var centre := Route.outpost_centre(outpost)
		_check(not Route.blocked_at(centre.x, centre.y), "%s: %s stands on open ground" % [id, outpost["id"]])
		if outpost["open"]:
			_check(Route.outpost_parked_in(centre.x, centre.y, 1.0) == outpost["id"], "%s: a slow car in %s is parked" % [id, outpost["id"]])
			_check(Route.outpost_parked_in(centre.x, centre.y, 20.0) == "", "%s: a fast one is not" % id)
	var next := Route.next_outpost_id(0.0, 0.0)
	var left := Route.distance_to_outpost(0.0, 0.0)
	_check(left > 20000.0 and left < 30000.0, "%s: %.1f km to drive" % [id, left / 1000.0])
	var terminus := Route.terminus()
	if biome == Route.BIOME_ORDER.size() - 1:
		_check(next == "" and terminus.z > 0.0, "%s: the Terminus is the next stop" % id)
		_check(not Route.blocked_at(terminus.x, terminus.y) and not Route.blocked_at(terminus.x + 60.0, terminus.y + 60.0), "%s: the Terminus is open" % id)
		_check(Route.blocked_at(terminus.x + 140.0, terminus.y), "%s: and walled to the east" % id)
		var gate := Route.distance_to_outpost(terminus.x - terminus.z, terminus.y)
		_check(gate < 2.0, "%s: the distance reads 0 at its gate (%.1f)" % [id, gate])
		var rail_end := Route.rail_at(Route.rail_length())
		var off := Vector2(rail_end.x - terminus.x, rail_end.y - terminus.y).length()
		_check(off > 40.0 and off < terminus.z + 5.0, "%s: the track ends at its rim (%.0f m from the centre)" % [id, off])
	else:
		_check(next == Route.outpost_id(biome + 1, Route.KIND_PATH), "%s: the next outpost is %s" % [id, next])
		_check((terminus.z > 0.0) == (biome > Route.LAST_SURFACE_BIOME), "%s: only the underground has a Terminus" % id)

	# Biomes blend across a border and nowhere else.
	var border := Route.biome_x(biome + 1)
	if biome + 1 < Route.BIOME_ORDER.size() and biome != Route.LAST_SURFACE_BIOME:
		var here := Route.BIOME_ORDER[biome]
		_check(is_equal_approx(Route.biome_weight_at(here, border - Route.BORDER_BLEND, 0.0), 1.0), "%s: wholly its own biome before the blend" % id)
		_check(absf(Route.biome_weight_at(here, border, 0.0) - 0.5) < 0.01, "%s: half and half on the border" % id)
		_check(is_zero_approx(Route.biome_weight_at(here, border + Route.BORDER_BLEND, 0.0)), "%s: none of it past the blend" % id)

	# Open-ground queries.
	var far := Vector2(Route.biome_x(Route.LAST_SURFACE_BIOME + 1) - 400.0, 0.0)
	if biome > Route.LAST_SURFACE_BIOME:
		_check(Route.blocked_at(far.x, far.y), "%s: rock west of the underground" % id)
		_check(Route.sight_blocked(50.0, 0.0, far.x, far.y), "%s: and it blocks the view" % id)
	var open := Route.nearest_open(0.0, 3000.0)
	_check(not Route.blocked_at(open.x, open.y) or Route.blocked_at(0.0, 3000.0), "%s: nearest_open gives open ground" % id)
