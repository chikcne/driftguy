# driftguy soundtrack: house backing tracks

Ten house backing tracks, one per biome plus the outpost garage and midnight. They are beds to produce on top of: drums, bass, chords, pads and a few optional hooks, with the lead and vocal range left mostly open.

Everything is synthesised by the Python code in this folder. No samples are used, so there is nothing to license and every part can be re-rendered or changed.

## The set

| # | Track | Where it plays | Style | BPM | Key (Camelot) |
| --- | --- | --- | --- | --- | --- |
| 01 | White Gold | Desert | Organic desert house | 120 | D Phrygian dominant (6A) |
| 02 | Let Off the Lead | Plains | Melodic progressive house | 122 | F# minor (11A) |
| 03 | Under the Canopy | Rainforest | Deep house | 118 | C minor (5A) |
| 04 | Take the Car | Suburban zone and the Highway | French filter house | 124 | D minor (7A) |
| 05 | Sector Toll | Urban zone | Tech house | 126 | G minor (6A) |
| 06 | Pit Nine | Subterranean zone | Dub techno | 122 | E minor (9A) |
| 07 | The Long Red | Magma | Acid house | 128 | A minor (8A) |
| 08 | Prime Mover | Hell | Dark techno-house | 132 | F Phrygian (4A) |
| 09 | Lamps On | Outposts and garages | Slow deep house | 110 | Eb major (5B) |
| 10 | Thirty Hundred | Midnight, when the nemesis arrives | Dark progressive | 130 | D minor (7A) |

Section maps with bar numbers are in [TRACKS.md](TRACKS.md).

Each track borrows something from its biome brief in `design/biomes/`:

- **Desert**: wind, frame drums in a maqsum rhythm and an oud phrase on the Hijaz scale.
- **Plains**: the bass and low toms play a gallop (two 16ths into every kick) for the herds.
- **Rainforest**: rain and drips, congas, marimba and kalimba.
- **Suburban**: a low-passed disco loop that opens up over the first 16 bars, for the Highway; the Jingle Van's four notes as a bell.
- **Urban**: two alternating level-crossing bells.
- **Subterranean**: the Knocker's three knocks, 0.6 s apart, at the start of the break and the strip-down.
- **Magma**: the pumps' slow double thump, and a 303 whose filter rises through the track like the lava.
- **Hell**: the Beat as kick and steam chuff, a bar with no kick before the second drop (the misfire), and an outro where the kick stumbles (seizing).

## What gets rendered

`uv run music/render.py` writes one folder per track to `music/renders/` (not committed):

| File | What it is |
| --- | --- |
| `stems/<track>_<STEM>.wav` | 24-bit, 44.1 kHz stems. They start on bar 1 beat 1 and run 8 s past the last bar so reverb and delay tails finish. |
| `<track>_premaster.wav` | The stems summed, with no bus processing, peaking at -6 dBFS. The stems share one gain, so they sum to this file exactly. |
| `<track>_loop_master.wav` | A seamless loop of exactly the bar count, tails wrapped round to the start, lightly compressed and limited to about -12 LUFS. This is the one to drop into the game. |
| `NN_<track>.mid` | Every part as MIDI with the tempo set and a marker at each section. Drum parts are on channel 10 with General MIDI note numbers. Swing is written into the note positions. |

Committed alongside the code: `midi/NN_<track>.mid`, and the mastered loop as `godot-proto/music/NN_<track>.ogg`, which is the file the game plays. Rendering a track overwrites its `.ogg`, so a re-render changes the game's music.

Stems:

| Stem | Contents |
| --- | --- |
| KICK | Kick only, dry. Everything that ducks, ducks against this. |
| DRUMS | Clap or snare, hats, ride, fills. |
| PERC | Shaker, hand drums, toms, biome percussion. |
| BASS | Bass, with its sidechain ducking printed. |
| CHORDS | Stabs and keys. |
| PAD | Sustained pads, strings and drones. |
| MOTIF | Optional hooks: oud, arp, marimba, bells, the 303. Mute this stem to get a plain bed to write your own lead over. |
| FX | Risers, crashes, impacts and ambience beds. |

Reverb, delay and sidechain ducking are printed into each stem. To re-voice a part with your own instrument, mute its stem and use the MIDI.

## Rendering

Needs [uv](https://docs.astral.sh/uv/) and, for the `.ogg` loops the game plays, `ffmpeg`.

```
uv run music/render.py                 # all ten tracks, about a minute each
uv run music/render.py magma hell      # only these
uv run music/render.py --out ~/Music/driftguy-soundtrack
uv run music/render.py desert --levels # print each part's peak and RMS, write nothing
```

Rendering is deterministic: the same code gives the same audio on any machine. It works in 20-second windows and stays under about 550 MB of memory.

## Changing a track

- `tracks/<name>.py` is one track: its section layout, chords, patterns and the mixer settings of each part.
- A layout row is `(section name, bars, parts)`. A part plays in every section that names it. `^crash`, `^impact` and `^down` fire on the section's first beat; `riser:N`, `rev:N` and `roll:N` fill its last N bars; `cut:N` drops the kick and bass for its last N beats.
- Drum rows are 16 steps to the bar: `X` loud, `x` normal, `o` soft, `g` ghost, `.` rest.
- `peak_db` on a channel is the level its dry signal is brought to before effects, so parts can be balanced against each other by number.
- `driftmusic/drums.py` and `driftmusic/synths.py` hold the instruments; `driftmusic/dsp.py` the oscillators, filters and effects.

## In the game

`godot-proto/scripts/game_music.gd` plays the loops on a `Music` bus:

- Title, outpost garage and the run-end screen: Lamps On.
- Driving: the track of the biome the car is in. A new biome's track takes over once the car has been in it for 4 seconds.
- 30:00 on the round clock: the biome track fades out, 4 seconds of hush, then Thirty Hundred until the car parks.
- Paused or picking an upgrade: the music is low-passed, not stopped. Dying fades it out.

Music level is `Music Volume` in Dev Mode under World (default -8 dB). The pause menu's Audio toggle mutes it with everything else.

To put your own produced version of a track in the game, export it as a seamless loop of the same length and replace `godot-proto/music/NN_<track>.ogg`.
