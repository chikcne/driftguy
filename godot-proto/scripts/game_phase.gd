class_name GamePhase
extends RefCounted

# The game loop's top-level state. main.gd owns it (_set_phase) and the HUD
# mirrors it (GameHud.show_phase), showing one screen per phase.
#
#   TITLE --start--> PLAYING
#   PLAYING --pause--> PAUSED --resume--> PLAYING
#   PLAYING --level gained--> LEVELUP --upgrade picked--> PLAYING
#   PLAYING --hp gone--> DYING --DEATH_SECONDS--> GAMEOVER --retry--> PLAYING
#   TITLE / PLAYING / PAUSED --desktop only--> CREATOR --exit--> TITLE
#   CREATOR --test drive--> PLAYING
#
# Starting, retrying and restarting from the pause screen all reach PLAYING
# through main.gd's _start_run(), which resets the run first. Only PLAYING
# advances the simulation; TITLE, DYING and GAMEOVER keep the world animating
# and PAUSED and LEVELUP freeze it. CREATOR runs its own preview simulation.
enum { TITLE, PLAYING, LEVELUP, PAUSED, DYING, GAMEOVER, CREATOR }
