class_name OutpostScreen
extends Control

# The screen shown while parked at an outpost: its garage with the car on
# show, the keeper's talking head, the payout, and the chassis shop. See
# design/PLAN.md. Owned by the garage-and-dialogue area; the run spine opens
# it and waits for drive_on_pressed.

signal drive_on_pressed

# Things that just happened, which a keeper may remark on. Passed in
# visit["events"].
const EVENT_NEW_DRIVER := "new_driver" # this driver's first outpost
const EVENT_AFTER_MIDNIGHT := "after_midnight"
const EVENT_NEMESIS_KILLED := "nemesis_killed"
const EVENT_NEAR_DEAD := "near_dead"
const EVENT_SKIPPED_OUTPOST := "skipped_outpost"

var _run: RunState
var _profile: Profile


# visit:
#   "outpost_id": String
#   "arriving": bool           false when a run starts here, so nothing is paid
#   "level": int               the level the car reached this round
#   "payout": int              upgrade points for that level, already added to the run
#   "bonus": int               nemesis bonus points, already added to the run
#   "levels": Dictionary       the upgrade levels the car arrived with (Upgrades.empty_levels() shape)
#   "events": Array[String]    EVENT_* constants
func open(run: RunState, profile: Profile, visit: Dictionary) -> void:
	_run = run
	_profile = profile
	visible = true
	if visit.is_empty():
		return


func close() -> void:
	visible = false
