# Writing a keeper

Every outpost has a keeper: a talking head with a portrait who speaks when the car parks. This is how to add one. The reference is Tally of Last Pump, `godot-proto/data/keepers/desert_path.json`; read it beside this guide.

## The short version

1. Write `godot-proto/data/keepers/<outpost_id>.json` with a name, a role, the outpost's name, a queue of conversations, one-off lines and generic lines.
2. Build the keeper's bust, `godot-proto/scripts/busts/<outpost_id>.gd`, and take its portrait into `godot-proto/art/portraits/<outpost_id>.png` (`PORTRAIT_STYLE.md`).
3. Run the check: `godot --headless --path godot-proto -s res://tools/verify_keepers.gd`. It lists what is wrong with any keeper file.
4. Look at it: `tools/outpost_shots.gd` (see `GARAGE_GUIDE.md`).

The 15 ids are `desert_path`, then `<biome>_path` and `<biome>_rail` for `plains`, `rainforest`, `suburban`, `urban`, `subterranean`, `magma` and `hell`. An outpost with no file gets a placeholder keeper, and one with no portrait gets a stand-in bust in the keeper's colour.

## The file

```json
{
	"name": "Tally",
	"role": "Keeper of Last Pump",
	"place": "Last Pump",
	"accent": "#d9792b",
	"conversations": [
		["First line of the first conversation.", "Second line."],
		["The second conversation, one line."]
	],
	"events": {
		"new_driver": ["Morning, Driver. You're number {n}.", "Number {n}. Same car."],
		"near_dead": ["Let go of it. I've got it now."],
		"last_won": [["The last one didn't come back.", "So the road has an end."]]
	},
	"generic": ["Road's the same as it was. East.", "You know the lesson. Sideways."],
	"payout": ["Level {level}. That's {points} to spend."]
}
```

| Key | What it is |
| --- | --- |
| `name` | The keeper's name, shown over the talk box. |
| `role` | A few words under the name. |
| `place` | The outpost's name, shown as the screen's title. |
| `accent` | A colour for the portrait's frame and the stand-in bust. Pick the strongest colour of the portrait. |
| `portrait` | Optional: a file name in `art/portraits/` if it is not `<outpost_id>.png`. |
| `conversations` | The queue. Each entry is one visit's worth: a list of lines. |
| `events` | One-off lines by trigger. Each trigger has a list of alternatives; an alternative is one line or a list of lines. |
| `generic` | What the keeper says once the queue is used up. A list of alternatives, as above. |
| `payout` | Said while the payout is counted. A list of alternatives. |

## What gets said, and when

On each visit the keeper says, in order:

1. Up to two one-off remarks, when their triggers hold.
2. The next conversation in the queue. Once the queue is used up, the next generic line instead; those go round for ever.

Then, if the visit pays out, the payout line is said while the weapons come off.

The rules:

- **The queue moves on one conversation a visit and is remembered across runs**, in the player's profile. A player on their fifth run who has visited a keeper four times hears the fifth conversation.
- **A one-off remark does not use up a conversation.** It is said before it.
- **Each trigger is remarked on once per run at most.** The next run, it may be said again; its alternatives are used in turn.
- **How the last run ended is remarked on once per run**, by one line: the most particular trigger the keeper has a line for.
- **Continuing a saved run is not a visit.** The keeper says nothing and the shop opens.
- There are no choices. A tap or a button moves to the next line, and Skip passes the whole exchange.

Path keepers have 12 conversations and railway keepers 8. A queue of another length is reported by the check.

## Triggers

Every keeper needs a line for each of these five, which come from what happened on the way to the outpost:

| Trigger | When |
| --- | --- |
| `nemesis_killed` | The car killed a nemesis this round. |
| `near_dead` | It arrived with a quarter of its health or less. |
| `after_midnight` | It arrived after the round's clock passed midnight. |
| `skipped_outpost` | It drove past an outpost to get here. |
| `new_driver` | This is the driver's first outpost: the start of a run. |

These are optional, and come from how the run before this one ended (`Profile.last_run`):

| Trigger | When |
| --- | --- |
| `first_run` | No run has ended on this profile. The first thing a new player may hear. |
| `last_won` | The last run was won. |
| `last_abandoned` | The last run was abandoned. |
| `last_died` | The last driver's car was destroyed. |
| `last_died_in_<biome>` | It was destroyed in that biome: `last_died_in_magma`. |
| `last_died_after_midnight` | It was destroyed in a round whose clock had passed midnight. |
| `last_died_first_round` | It was destroyed before reaching any outpost. |
| `last_reached_<biome>` | The last run got to that biome or past it: `last_reached_urban`. |

When several hold, they are remarked on in this order: `nemesis_killed`, `near_dead`, `after_midnight`, `skipped_outpost`, then the last-run triggers from the most particular to the most general (`last_won`; `last_died_in_<biome>`, `last_died_after_midnight`, `last_died_first_round`; `last_reached_<biome>` from the furthest biome back; `last_died` or `last_abandoned`), then `new_driver`. Two are said per visit, and the rest wait for the next visit of the run.

Nobody ever arrives at `desert_path`: runs only start there. Its four arrival lines are written for form and are only seen in the screenshot tool, and its keeper leans on the last-run triggers instead.

## Words in braces

| Word | Becomes |
| --- | --- |
| `{n}` | The driver's number: the runs that have ended on this profile, plus one. |
| `{nth}` | The same as an ordinal: `4th`. |
| `{drivers}` | The drivers before this one: the runs that have ended. |
| `{level}` | The level the car reached this round. |
| `{points}` | The points paid for it. |
| `{bonus}` | The nemesis bonus paid with it. |
| `{total}` | `{points}` plus `{bonus}`. |

The driver is silent and nameless, and each run has a new one. Keepers call them "Driver" or by number, and may compare them with the drivers before.

## Lengths

- A line is at most 150 characters, which is three lines of the talk box on a phone. Shorter is better: most of Tally's are under 90.
- A conversation, a one-off remark or a generic alternative is 1 to 5 lines. Two or three is usual.
- At least 3 generic lines, so they do not repeat at once.

## Tone

The writing is placeholder: fluff that fits a dry wasteland, with no story to keep straight yet. What makes it work:

- Give the keeper one way of talking and hold to it. Tally speaks in short, flat statements, gives distances as numbers, and never wishes anyone luck.
- One topic per conversation. The first few conversations of a keeper near the start of the road can teach the game; Tally's first six do.
- One dry remark per conversation at most.
- A keeper wants something, and it shows without being said until late in the queue.
- Each biome's brief in `design/biomes/` describes its keepers: who they are, how they talk, sample lines and the topics of their queue.

## The portrait

| | |
| --- | --- |
| File | `godot-proto/art/portraits/<outpost_id>.png` |
| Size | 640 by 800 pixels (4:5, upright) |
| Format | PNG, sRGB, opaque, no transparency |
| Framing | Head and shoulders, as the keeper's brief poses them. The eye line near 40% from the top and the head about 46% of the width, unless the brief brings the keeper closer or puts their hands in the picture. Shoulders run off the bottom edge. |
| Margin | Keep what matters 4% in from every edge: the frame zooms in a little and nods as the keeper speaks. |

The portrait is a picture of a model: each keeper is a bust built in code, lit and photographed by `tools/keeper_portraits.gd`. `PORTRAIT_STYLE.md` is how to build one and what the set looks like. `design/portrait_template.png` shows the framing lines, and a red box to keep the face and anything else that matters inside.

The portrait is shown about 195 by 240 pixels beside the talk box on a phone, and 100 by 125 in the corner of the shop. Faces need to read at the small size: strong light and shadow shapes, one colour that carries (the keeper's `accent`), and no detail that matters smaller than a fingernail on the original. The style is a drawing in the round, cel-shaded and inked, in keeping with the rest of the game; each biome brief has a paragraph on the keeper's portrait, and the bust is built to it.

A keeper may face either way. The portrait sits on the left of the screen, so one facing right looks into the room.

## Checking

```sh
godot --headless --path godot-proto -s res://tools/verify_keepers.gd
```

It checks every keeper file (the number of conversations, a line for each of the five arrival triggers, at least three generic lines, a payout line, no line too long, no unknown word in braces, no unknown trigger) and the rules above, and prints `FAIL` lines for what is wrong.
