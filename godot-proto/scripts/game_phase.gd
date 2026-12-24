class_name GamePhase
extends RefCounted

# The game loop's top-level state. main.gd owns it (_set_phase) and the HUD
# mirrors it (GameHud.show_phase), showing one screen per phase.
#
#   TITLE --continue, or new run from a picked outpost--> OUTPOST
#   OUTPOST --drive on: the round starts--> PLAYING
#   PLAYING --parked in an open outpost: the round is paid--> OUTPOST
#   PLAYING --pause--> PAUSED --resume--> PLAYING
#   PLAYING --level gained--> LEVELUP --upgrade picked--> PLAYING
#   PLAYING --hp gone--> DYING --DEATH_SECONDS--> GAMEOVER
#   PAUSED --abandon run--> GAMEOVER
#   PLAYING --final boss beaten--> GAMEOVER
#   GAMEOVER --back to title--> TITLE
#   PAUSED --quit to title: the run stays saved at its last outpost--> TITLE
#   TITLE / PLAYING / PAUSED --desktop only--> CREATOR --exit--> TITLE
#   CREATOR --test drive--> PLAYING
#
# A run is a series of rounds (design/PLAN.md). Every round reaches PLAYING
# through main.gd's _start_run(), which resets the car and the world first,
# and every way a run ends goes through _finish_run(). Only PLAYING advances
# the simulation; TITLE, OUTPOST, DYING and GAMEOVER keep the world animating
# and PAUSED and LEVELUP freeze it. CREATOR runs its own preview simulation.
enum { TITLE, PLAYING, LEVELUP, PAUSED, DYING, GAMEOVER, CREATOR, OUTPOST }
