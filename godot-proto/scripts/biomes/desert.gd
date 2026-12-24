class_name BiomeDesert
extends Biome

# The Desert. Brief: design/biomes/desert.md.


# --- Raiders, hazards and the nemesis ---
#
# The Desert is the reference biome: this is the game's original wave sheet,
# and what every other biome plays as until it writes its own. The keys are
# explained in EnemySystem.Spawner and the how-to is design/BIOME_GUIDE.md.

# The 12 minute mark. Everything monstrous is timed from here: dromedaries
# and sandworms join the specials, scarab swarms start crossing, and every
# other boss is an Elder Worm instead of a War Rig.
const MONSTER_TIME := 720.0


func raiders() -> void:
	# One row a minute: [field, roster]. The roster holds one to four kinds
	# and they rotate, rather than every kind unlocked so far piling in
	# together. The field dips whenever something tougher arrives (heavies at
	# 5:00 and 9:00, the monsters at 12:00) and surges on fodder in between.
	# The last four rows are midnight's, and repeat for as long as the nemesis
	# leaves the car alive.
	waves = [
		[3, [["bike", 1.0]]],
		[12, [["bike", 4.0], ["buggy", 1.0]]],
		[22, [["bike", 3.0], ["buggy", 2.0], ["bomber", 0.7]]],
		[34, [["bike", 2.0], ["buggy", 3.0], ["bomber", 0.8]]],
		[46, [["bike", 4.0], ["buggy", 2.0], ["truck", 1.0], ["bomber", 0.8]]],
		[44, [["buggy", 3.0], ["truck", 2.0], ["bomber", 0.7]]],
		[66, [["bike", 5.0], ["buggy", 1.0], ["bomber", 0.9]]],
		[80, [["bike", 3.0], ["interceptor", 2.0], ["bomber", 0.7]]],
		[96, [["bike", 3.0], ["buggy", 2.0], ["interceptor", 1.0], ["bomber", 0.7]]],
		[84, [["buggy", 2.0], ["truck", 2.0], ["interceptor", 2.0]]],
		[124, [["bike", 5.5], ["buggy", 2.0], ["bomber", 1.1]]],
		[146, [["bike", 3.0], ["buggy", 2.0], ["truck", 1.0], ["interceptor", 1.0]]],
		[100, [["bike", 3.0], ["buggy", 2.0], ["bomber", 0.7]]],
		[116, [["bike", 3.0], ["interceptor", 2.0], ["bomber", 0.7]]],
		[130, [["bike", 4.0], ["buggy", 2.0], ["truck", 1.0], ["bomber", 0.8]]],
		[112, [["buggy", 2.0], ["truck", 2.0], ["interceptor", 2.0]]],
		[150, [["bike", 5.5], ["buggy", 2.0], ["bomber", 1.1]]],
		[160, [["bike", 3.0], ["buggy", 2.0], ["interceptor", 2.0], ["bomber", 0.8]]],
		[150, [["buggy", 3.0], ["truck", 2.0], ["interceptor", 1.0], ["bomber", 0.7]]],
		[170, [["bike", 4.0], ["buggy", 2.0], ["truck", 1.0], ["interceptor", 1.0]]],
		[150, [["bike", 5.5], ["buggy", 2.0], ["bomber", 1.1]]],
		[162, [["bike", 3.0], ["buggy", 2.0], ["interceptor", 2.0], ["bomber", 0.8]]],
		[154, [["buggy", 3.0], ["truck", 2.0], ["interceptor", 1.0], ["bomber", 0.7]]],
		[172, [["bike", 4.0], ["buggy", 2.0], ["truck", 1.0], ["interceptor", 1.0]]],
		[156, [["bike", 5.5], ["buggy", 2.0], ["bomber", 1.1]]],
		[166, [["bike", 3.0], ["buggy", 2.0], ["interceptor", 2.0], ["bomber", 0.8]]],
		[158, [["buggy", 3.0], ["truck", 2.0], ["interceptor", 1.0], ["bomber", 0.7]]],
		[176, [["bike", 4.0], ["buggy", 2.0], ["truck", 1.0], ["interceptor", 1.0]]],
		[164, [["bike", 5.5], ["buggy", 2.0], ["bomber", 1.1]]],
		[172, [["bike", 3.0], ["buggy", 2.0], ["interceptor", 2.0], ["bomber", 0.8]]],
		[180, [["buggy", 3.0], ["truck", 2.0], ["interceptor", 1.0], ["bomber", 0.7]]],
		[180, [["bike", 4.0], ["buggy", 2.0], ["truck", 1.0], ["interceptor", 1.0]]],
		[180, [["bike", 5.5], ["buggy", 2.0], ["bomber", 1.1]]],
		[180, [["bike", 3.0], ["buggy", 2.0], ["interceptor", 2.0], ["bomber", 0.8]]],
	]
	waves_loop = 4

	# The specialists, rationed apart from the field. Dev Mode sets the War
	# Drummer's and Bike Carrier's head-counts and respawn times, here and in
	# every other biome that fields them.
	quotas = [
		{"kind": "firebike", "from": 150.0, "count": [2, 8], "full_at": 720.0, "respawn": 5.0},
		{"kind": "drummer", "from": 210.0, "count": [1, 3], "full_at": 720.0, "respawn": 18.0, "warn": "drummer"},
		{"kind": "carrier", "from": 330.0, "count": [1, 2], "full_at": 660.0, "respawn": 24.0, "warn": "carrier"},
		{"kind": "camel", "from": MONSTER_TIME, "count": [1, 4], "full_at": 1080.0, "respawn": 16.0, "warn": "herd"},
		{"kind": "worm", "from": MONSTER_TIME + 20.0, "count": [1, 3], "full_at": 1200.0, "respawn": 22.0, "warn": "worm", "warn_always": true},
	]

	events = [
		# A war party every 65 s. Two in three are bikers; the rest are
		# molotov bikes and, from 7:00, interceptors, in smaller packs.
		{"id": "war_party", "first": 65.0, "every": "war_party_interval", "warn": 4.0, "packs": [
			{"icon": "party", "kind": "bike", "size": [4, 24], "grow": 35.0, "spread": 0.22},
			{"icon": "pursuit", "kind": "interceptor", "from": 420.0, "size": [2, 8], "grow": 180.0, "spread": 0.22},
			{"icon": "fire", "kind": "firebike", "from": 150.0, "size": [3, 8], "grow": 240.0, "spread": 0.22},
		]},
		# A boss every 165 s from 3:00: the War Rig, taking turns with the
		# Elder Worm once the monsters are out.
		{"id": "boss", "first": 180.0, "every": "boss_interval", "warn": 6.0, "packs": [
			{"icon": "elder", "kind": "elderworm", "from": MONSTER_TIME, "big": true},
			{"icon": "boss", "kind": "rig", "big": true},
		]},
		# A Scrap Hauler to chase, from in front, unless one is still about.
		{"id": "hoarder", "first": 105.0, "every": "hoarder_interval", "warn": 3.5, "packs": [
			{"icon": "hoarder", "kind": "hoarder", "only_one": true, "approach": "ahead", "distance": 92.0},
		]},
		# A scarab swarm across the car's bows, never from behind, where it
		# could not catch up: 14 beetles, one more every 30 s, up to 28.
		{"id": "swarm", "first": MONSTER_TIME + 45.0, "every": "swarm_interval", "warn": 3.5, "packs": [
			{
				"icon": "swarm", "kind": "scarab", "size": [14, 28], "grow": 30.0, "grow_from": MONSTER_TIME + 45.0,
				"approach": "across", "column": true, "distance": 95.0,
			},
		]},
	]

	# The Desert is what the others are measured against.
	baseline = {"hp": 1.0, "damage": 1.0, "speed": 1.0, "count": 1.0, "scrap": 1.0}

	# No variants, creatures or hazards: the Desert's raiders and monsters are
	# the stock kinds. Its nemesis is the placeholder until it has one.


func _init() -> void:
	id = "desert"
	title = "Desert"
	underground = false
