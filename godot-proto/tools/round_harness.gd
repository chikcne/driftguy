extends RefCounted

# The one place the tools start a round, so that the benchmark, the census
# and the verifiers all change together when the way main.gd starts one does.
#
#   const RoundHarness := preload("res://tools/round_harness.gd")
#   RoundHarness.start_round(main, "desert", 1234)
#
# The round starts at the biome's path outpost, on a fresh car, in a
# throwaway run (RunState.transient) that banks nothing.


# Starts a round in `biome_id` and seeds the random numbers it will draw.
# Returns false, with an error printed, if the game came up somewhere else.
static func start_round(main: Node, biome_id: String, run_seed: int) -> bool:
	var index := Route.BIOME_ORDER.find(biome_id)
	if index < 0:
		push_error("No biome '%s'. The biomes are: %s." % [biome_id, ", ".join(Route.BIOME_ORDER)])
		return false
	var outpost := Route.outpost_id(index, Route.KIND_PATH)
	seed(run_seed)
	# A throwaway run that starts at this biome's path outpost: nothing it
	# earns is banked, and main.gd lays the corridor out from it.
	var run := RunState.new()
	run.transient = true
	run.start_outpost_id = outpost
	run.outpost_id = outpost
	run.run_seed = run_seed
	main._run = run
	main._player_stats.begin_run()
	main._start_run()
	seed(run_seed)
	if Route.biome_id_at(main._car.x, main._car.z) != biome_id:
		push_error("Could not start a round in '%s': the car is in '%s'. tools/round_harness.gd needs teaching how main.gd starts a round now." % [biome_id, Route.biome_id_at(main._car.x, main._car.z)])
		return false
	return true


# Keeps the car from dying, so a scripted run goes the distance: call it
# every frame, before the game's own. The car is given SAFE_HP of health,
# which no hit can take at once. Returns the health it lost since the last
# call, for a tool that wants to know how hard the round is pressing.
const SAFE_HP := 1.0e7

static func keep_alive(main: Node) -> float:
	var lost := 0.0
	if is_equal_approx(main._stats.max_hp, SAFE_HP):
		lost = maxf(0.0, SAFE_HP - float(main._hp))
	main._stats.max_hp = SAFE_HP
	main._hp = SAFE_HP
	return lost


static func draw_only_if_seen(main: Node, asked_for: bool = false) -> void:
	main.draws = asked_for or DisplayServer.get_name() != "headless"


# The `biome=<id>` argument of a tool's command line, or "desert".
static func biome_argument(args: PackedStringArray) -> String:
	for arg in args:
		if arg.begins_with("biome="):
			return arg.get_slice("=", 1)
	return "desert"
