from driftmusic import arrange, drums, synths
from driftmusic.song import Song
from driftmusic.theory import note, notes

LAYOUT = [
    ("intro", 8, "drone beat"),
    ("lead-in", 8, "drone kick chuff rumble rev:2"),
    ("groove", 16, "drone kick chuff rumble hats clank ^crash"),
    ("main A", 16, "kick chuff rumble hats clank bass stab ^crash riser:4 cut:4"),
    ("main B", 16, "kick chuff rumble hats clank bass stab ride drone ^crash ^impact"),
    ("ash", 16, "drone beat clank choir riser:8 roll:2"),
    ("main C", 32, "kick chuff rumble hats clank bass stab ride drone ^crash ^impact"),
    ("seizing", 16, "stumble chuff drone rumble rev:2"),
]

PHRASE_BARS = 8
HOME_ROOT = note("F2")
FLAT_TWO_ROOT = note("Gb2")
HOME_STAB = notes("F3 Ab3 C4")
FLAT_TWO_STAB = notes("Gb3 Bb3 Db4")
RUMBLE_ROOT = note("F1")
RUMBLE_STEPS = (1, 2, 3, 5, 6, 7, 9, 10, 11, 13, 14, 15)
BASS_OFFBEATS = ((2, 0, 0.9), (6, 0, 0.8), (10, 0, 0.9), (14, 0, 0.8))
BASS_DESCENT = ((2, 0, 0.9), (6, 0, 0.8), (10, 3, 0.9), (14, 1, 0.9))
STAB_STEPS = ((3, 0.9), (6, 0.65), (10, 0.85), (13, 0.6))
STUMBLE_ROWS = ["X...X...X...X...", "X...X.......X...", "X.......X...X...", "X...X...X.......",
                "X...X...X...X...", "X...........X...", "X...X...........", "X..............."]
DRONE_CLUSTER = notes("F2 C3 Gb3")
CHOIR = notes("F4 Ab4 C5")


def on_flat_two(song, bar):
    return song.local(bar) % PHRASE_BARS in (3, 7)


def build():
    song = Song("hell", "Prime Mover", "Hell", 132, "F Phrygian", "4A", LAYOUT, seed=88,
                mood="Dark driving techno-house: the Beat as thud and steam chuff, anvil backbeats and a rumbling floor.")

    kick = song.channel("Kick", "KICK", peak_db=-8.0, is_kick=True, midi_channel=9)
    chuff = song.channel("Chuff", "DRUMS", peak_db=-13.0, midi_channel=9, reverb=0.12, space="room")
    hats = song.channel("Hats", "DRUMS", peak_db=-16.0, midi_channel=9)
    ride = song.channel("Ride", "DRUMS", peak_db=-18.5, midi_channel=9)
    clank = song.channel("Anvil", "PERC", peak_db=-12.0, midi_channel=9, reverb=0.4, space="hall", delay=0.12)
    rumble = song.channel("Rumble", "BASS", peak_db=-13.5, duck=0.7, lowpass=150.0, midi_channel=1)
    bass = song.channel("Bass", "BASS", peak_db=-11.5, duck=0.5, midi_channel=2)
    stab = song.channel("Stab", "CHORDS", peak_db=-12.5, duck=0.3, reverb=0.3, space="hall", delay=0.4, delay_feedback=0.5, highpass=200.0, drive=1.5, midi_channel=3)
    drone = song.channel("Furnace drone", "PAD", peak_db=-14.0, duck=0.5, reverb=0.35, space="hall", highpass=90.0, midi_channel=4)
    choir = song.channel("Ash choir", "PAD", peak_db=-16.0, reverb=0.55, space="cavern", highpass=300.0, midi_channel=5)
    fx = song.channel("Transitions", "FX", peak_db=-9.5, reverb=0.3, space="hall")
    fills = song.channel("Fills", "DRUMS", peak_db=-11.0, reverb=0.15, midi_channel=9)

    kick_sound = dict(tune=43.65, decay_sec=0.3, punch=1.4, click=0.7, drive=3.2)
    song.pattern(kick, drums.kick, "kick", "X...X...X...X...", arrange.GM_KICK, respect_cut=True, **kick_sound)
    song.pattern(kick, drums.kick, "beat", "X...............", arrange.GM_KICK, **kick_sound)
    song.pattern(kick, drums.kick, "stumble", STUMBLE_ROWS, arrange.GM_KICK, **kick_sound)
    song.pattern(chuff, drums.chuff, "chuff", "..X...x...X...x.", arrange.GM_OPEN_HAT, variants=3, pan=0.15, decay_sec=0.08)
    song.pattern(chuff, drums.chuff, "beat", "........X.......", arrange.GM_OPEN_HAT, variants=3, decay_sec=0.2, tone=0.8)
    song.pattern(hats, drums.hat, "hats", "xgogxgogxgogxgog", arrange.GM_CLOSED_HAT, jitter=0.0005, variants=4, decay_sec=0.022, tone=1.1)
    song.pattern(ride, drums.ride, "ride", "..x...x...x...x.", arrange.GM_RIDE, variants=2, pan=-0.25, decay_sec=0.3)
    song.pattern(clank, drums.clank, "clank", ["....X.......o...", "....X.......o..g"], arrange.GM_COWBELL, variants=2, pan=-0.2, tune=640.0)

    for bar in song.bars_with("rumble"):
        for index, step in enumerate(RUMBLE_STEPS):
            song.play(rumble, synths.bass_sub, bar, step, RUMBLE_ROOT, 0.9, 0.9 - 0.15 * (index % 3), respect_cut=True, harmonics=0.5, drive=2.5)

    for bar in song.bars_with("bass"):
        root = FLAT_TWO_ROOT if on_flat_two(song, bar) else HOME_ROOT
        line = BASS_DESCENT if song.local(bar) % PHRASE_BARS == PHRASE_BARS - 2 else BASS_OFFBEATS
        for step, offset, vel in line:
            song.play(bass, synths.bass_reese, bar, step, root + offset, 1.3, vel, respect_cut=True, cutoff=380.0)

    for bar in song.bars_with("stab"):
        tones = FLAT_TWO_STAB if on_flat_two(song, bar) else HOME_STAB
        for step, vel in STAB_STEPS:
            song.chord(stab, synths.saw_stab, bar, step, tones, 1.2, vel, cutoff=1100.0, env_octaves=3.0, decay_sec=0.09, sustain=0.05, detune_cents=20.0, voices=5)
    stab.automate_cutoff([(0, 1500.0), (48, 2500.0), (64, 7000.0), (80, 7000.0), (96, 3500.0), (112, 9000.0), (128, 9000.0)], q=1.2)

    for section in song.sections:
        if "drone" in section.parts:
            for first in range(section.start, section.end, PHRASE_BARS):
                song.chord(drone, synths.brass_drone, first, 0, DRONE_CLUSTER, PHRASE_BARS * 16, 0.8, ring=0.8, attack=2.5, release=1.5, cutoff=420.0)
        if "choir" in section.parts:
            for first in range(section.start, section.end, PHRASE_BARS):
                song.chord(choir, synths.strings, first, 0, CHOIR, PHRASE_BARS * 16, 0.6, ring=1.5, attack=2.0, release=2.5, cutoff=1800.0)

    arrange.transitions(song, fx, impact_gain=1.0, roll_channel=fills, roll_voice=drums.snare, roll_gain=0.8, roll_params=dict(tune=160.0, noise_decay=0.16))
    for section in song.sections[2:]:
        arrange.tom_fill(song, fills, section.start, steps=4, tunes=(100.0, 85.0, 70.0, 58.0), gain=0.9)
    return song
