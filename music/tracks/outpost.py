from driftmusic import arrange, drums, synths
from driftmusic.song import Song
from driftmusic.theory import note, notes

LAYOUT = [
    ("intro", 8, "crackle rhodes pad"),
    ("lead-in", 8, "crackle rhodes pad kick shaker rim"),
    ("groove A", 16, "crackle rhodes kick shaker rim bass hats"),
    ("groove B", 16, "crackle rhodes kick shaker rim bass hats pad plinks"),
    ("breather", 8, "crackle rhodes pad plinks rev:2"),
    ("groove C", 24, "crackle rhodes kick shaker rim bass hats pad plinks"),
    ("outro", 16, "crackle rhodes kick shaker pad bass"),
]

CHORD_BARS = 2
PROGRESSION = [
    dict(root=note("Ab1"), rhodes=notes("C4 Eb4 G4 Bb4"), pad=notes("Ab2 Eb3 C4")),
    dict(root=note("G1"), rhodes=notes("Bb3 D4 F4 A4"), pad=notes("G2 D3 Bb3")),
    dict(root=note("C2"), rhodes=notes("Bb3 D4 Eb4 G4"), pad=notes("C3 G3 Eb4")),
    dict(root=note("Bb1"), rhodes=notes("Ab3 C4 Eb4 F4"), pad=notes("Bb2 F3 C4")),
]
RHODES_HITS = [((0, 10, 0.75), (11, 4, 0.5)), ((2, 6, 0.6), (10, 5, 0.55))]
BASS_LINES = [((0, 6, 0, 0.85), (10, 3, 0, 0.7), (14, 1.5, 7, 0.6)), ((0, 5, 0, 0.85), (6, 2, 12, 0.55), (10, 4, 0, 0.7))]
PLINKS = {
    0: ((6, 2, "G5"), (10, 2, "Bb5")),
    1: ((4, 2, "F5"), (8, 3, "Eb5")),
    2: ((6, 2, "G5"), (9, 1, "F5"), (10, 3, "D5")),
    3: ((12, 2, "Bb4"), (14, 2, "C5")),
}


def chord_at(song, bar):
    return PROGRESSION[(song.local(bar) // CHORD_BARS) % len(PROGRESSION)]


def build():
    song = Song("outpost", "Lamps On", "Outposts and garages", 110, "Eb major", "5B", LAYOUT, swing=0.2, seed=99,
                mood="Slow, warm deep house for the garage: electric piano and a soft kick, kept clear for the keeper's dialogue.")

    kick = song.channel("Kick", "KICK", peak_db=-10.5, is_kick=True, midi_channel=9)
    rim = song.channel("Rim", "DRUMS", peak_db=-13.5, midi_channel=9, reverb=0.3)
    hats = song.channel("Hats", "DRUMS", peak_db=-17.0, midi_channel=9, reverb=0.06, space="room")
    shaker = song.channel("Shaker", "PERC", peak_db=-18.0, midi_channel=9)
    bass = song.channel("Bass", "BASS", peak_db=-11.5, duck=0.4, midi_channel=1)
    rhodes = song.channel("Electric piano", "CHORDS", peak_db=-10.0, high_shelf_db=4.0, duck=0.2, reverb=0.25, chorus=0.45, highpass=120.0, midi_channel=2)
    pad = song.channel("Warm pad", "PAD", peak_db=-17.0, duck=0.25, reverb=0.4, space="hall", lowpass=2600.0, highpass=110.0, midi_channel=3)
    plinks = song.channel("Kalimba", "MOTIF", peak_db=-12.5, reverb=0.35, delay=0.3, delay_steps=6.0, highpass=300.0, midi_channel=4)
    crackle = song.channel("Crackle", "FX", peak_db=-26.0)
    fx = song.channel("Transitions", "FX", peak_db=-15.0, reverb=0.3, space="hall")

    song.pattern(kick, drums.kick, "kick", "X...X...X...X...", arrange.GM_KICK, tune=51.9, decay_sec=0.22, punch=0.5, click=0.2, drive=1.1)
    song.pattern(rim, drums.rim, "rim", ["....x.......x...", "....x.......x.g."], arrange.GM_RIM, variants=2, pan=-0.2, tune=1600.0)
    song.pattern(hats, drums.hat, "hats", "..x...x...x...x.", arrange.GM_CLOSED_HAT, jitter=0.0015, variants=4, decay_sec=0.04)
    song.pattern(shaker, drums.shaker, "shaker", "ogxgogxgogxgogxg", arrange.GM_SHAKER, jitter=0.0025, variants=4, pan=0.3)

    for bar in song.bars_with("bass"):
        root = chord_at(song, bar)["root"]
        for step, length, offset, vel in BASS_LINES[song.local(bar) % CHORD_BARS]:
            song.play(bass, synths.bass_sub, bar, step, root + offset, length, vel, harmonics=0.45, drive=1.5)

    for bar in song.bars_with("rhodes"):
        tones = chord_at(song, bar)["rhodes"]
        for step, length, vel in RHODES_HITS[song.local(bar) % CHORD_BARS]:
            song.chord(rhodes, synths.rhodes, bar, step, tones, length, vel, strum=0.15, ring=0.4, bark=1.4)

    for bar, count, chord_index in arrange.chord_runs(song, "pad", lambda bar: (song.local(bar) // CHORD_BARS) % len(PROGRESSION)):
        song.chord(pad, synths.strings, bar, 0, PROGRESSION[chord_index]["pad"], count * 16, 0.7, ring=0.8, attack=0.8, release=1.2, cutoff=1600.0)

    for bar in song.bars_with("plinks"):
        for step, length, name in PLINKS[song.local(bar) % len(PLINKS)]:
            song.play(plinks, synths.kalimba, bar, step, note(name), length, 0.75, ring=0.6)

    arrange.bed(song, crackle, drums.crackle_bed, "crackle", seed=2)
    arrange.transitions(song, fx, crash_gain=0.4)
    return song
