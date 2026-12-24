from driftmusic import arrange, drums, synths
from driftmusic.song import Song
from driftmusic.theory import notes

LAYOUT = [
    ("intro", 8, "wind pad shaker frame ^down"),
    ("lead-in", 8, "wind pad shaker frame kick hats rev:2"),
    ("groove", 16, "wind kick hats shaker frame bass clap ^crash"),
    ("main A", 16, "wind kick hats shaker frame bass clap pad oud openhat ^crash riser:4 cut:1"),
    ("main B", 16, "wind kick hats shaker frame bass clap pad pluck openhat rim ^crash ^impact"),
    ("break", 16, "wind pad oudfull frame shaker riser:8 roll:2"),
    ("main C", 32, "wind kick hats shaker frame bass clap pad pluck oud openhat rim ^crash ^impact"),
    ("outro", 16, "wind kick hats shaker frame pad bass rev:2"),
]

HARMONY_BARS = 8
HARMONY = {
    "D": dict(root=38, pad=notes("D3 A3 D4 F#4"), pluck=notes("D4 F#4 A4")),
    "Eb": dict(root=39, pad=notes("Eb3 Bb3 Eb4 G4"), pluck=notes("Eb4 G4 Bb4")),
    "Cm": dict(root=36, pad=notes("C3 G3 C4 Eb4"), pluck=notes("C4 Eb4 G4")),
}
PROGRESSION = ["D", "D", "Eb", "D", "D", "D", "Cm", "Eb"]

BASS_ROOT_FIFTH = [(2, 2, 0, 0.9), (6, 1, 0, 0.8), (7, 1, 12, 0.7), (10, 2, 0, 0.9), (13, 1, 0, 0.6), (14, 1, 7, 0.75), (15, 1, 0, 0.7)]
BASS_HIJAZ_TURN = [(2, 2, 38, 0.9), (6, 1, 38, 0.8), (7, 1, 45, 0.7), (10, 2, 38, 0.9), (13, 1, 42, 0.7), (14, 2, 39, 0.85)]

OUD_PHRASES = {
    0: [(0, 3, "A4"), (3, 1, "Bb4"), (4, 2, "A4"), (6, 2, "G4"), (8, 3, "F#4"), (11, 1, "Eb4"), (12, 4, "D4")],
    1: [(10, 1, "D4"), (11, 1, "Eb4"), (12, 2, "F#4"), (14, 2, "G4")],
    2: [(0, 3, "Bb4"), (3, 1, "G4"), (4, 2, "Bb4"), (6, 2, "C5"), (8, 4, "Bb4"), (12, 2, "G4"), (14, 2, "Eb4")],
    3: [(0, 6, "D4"), (6, 1, "Eb4"), (7, 5, "D4")],
    4: [(0, 2, "D5"), (2, 1, "C5"), (3, 1, "D5"), (4, 2, "Eb5"), (6, 2, "D5"), (8, 2, "C5"), (10, 2, "Bb4"), (12, 4, "A4")],
    5: [(0, 2, "A4"), (2, 1, "Bb4"), (3, 1, "A4"), (4, 2, "G4"), (6, 2, "F#4"), (8, 1, "G4"), (9, 1, "F#4"), (10, 2, "Eb4"), (12, 4, "D4")],
    6: [(0, 3, "G4"), (3, 1, "Eb4"), (4, 2, "G4"), (6, 2, "C5"), (8, 3, "Bb4"), (11, 1, "G4"), (12, 4, "Eb4")],
    7: [(0, 2, "Eb4"), (2, 2, "G4"), (4, 4, "Bb4"), (12, 1, "A4"), (13, 1, "G4"), (14, 1, "F#4"), (15, 1, "Eb4")],
}
SPARSE_OUD_BARS = (0, 1, 4, 5)


def chord_at(song, bar):
    return PROGRESSION[song.local(bar) % HARMONY_BARS]


def build():
    song = Song("desert", "White Gold", "Desert", 120, "D Phrygian dominant", "6A", LAYOUT, swing=0.08, seed=11,
                mood="Organic desert house: open, bright and fast, frame drums and a Hijaz oud over a D drone.")

    kick = song.channel("Kick", "KICK", peak_db=-8.0, is_kick=True, midi_channel=9)
    clap = song.channel("Clap", "DRUMS", peak_db=-12.0, reverb=0.22, space="plate", midi_channel=9)
    hats = song.channel("Hats", "DRUMS", peak_db=-16.0, midi_channel=9, reverb=0.05, space="room")
    shaker = song.channel("Shaker", "PERC", peak_db=-19.0, midi_channel=9, reverb=0.08, space="room")
    frame = song.channel("Frame drum", "PERC", peak_db=-12.0, midi_channel=9, reverb=0.16, space="plate", duck=0.25, highpass=95.0)
    rim = song.channel("Rim", "PERC", peak_db=-15.0, midi_channel=9, reverb=0.2, delay=0.2, space="plate")
    bass = song.channel("Bass", "BASS", peak_db=-11.0, duck=0.55, midi_channel=1)
    pad = song.channel("Drone pad", "PAD", peak_db=-13.0, duck=0.45, reverb=0.4, space="hall", chorus=0.35, highpass=160.0, midi_channel=2)
    pluck = song.channel("Pluck chords", "CHORDS", peak_db=-12.0, duck=0.3, reverb=0.22, delay=0.3, delay_feedback=0.42, highpass=200.0, midi_channel=3)
    oud = song.channel("Oud", "MOTIF", peak_db=-11.0, reverb=0.3, delay=0.22, delay_steps=6.0, space="plate", highpass=140.0, midi_channel=4)
    wind = song.channel("Wind", "FX", peak_db=-20.0, highpass=180.0)
    fx = song.channel("Transitions", "FX", peak_db=-10.0, reverb=0.25, space="hall")
    fills = song.channel("Fills", "DRUMS", peak_db=-13.0, reverb=0.18, midi_channel=9)

    song.pattern(kick, drums.kick, "kick", "X...X...X...X...", arrange.GM_KICK, respect_cut=True, tune=55.0, decay_sec=0.26, punch=0.8, click=0.4, drive=1.4)
    song.pattern(clap, drums.clap, "clap", "....X.......X...", arrange.GM_CLAP, variants=3, tail_sec=0.16)
    song.pattern(hats, drums.hat, "hats", ["..x...x...x...x.", "..x...x...xg..x."], arrange.GM_CLOSED_HAT, jitter=0.001, variants=4, decay_sec=0.035)
    song.pattern(hats, drums.open_hat, "openhat", "..x...x...x...x.", arrange.GM_OPEN_HAT, vel=0.7, variants=2, decay_sec=0.16)
    song.pattern(shaker, drums.shaker, "shaker", "ogxgogxgogxgogxg", arrange.GM_SHAKER, jitter=0.002, variants=4, pan=0.25)
    song.pattern(frame, drums.frame_drum_low, "frame", ["X.......x.......", "X.......x.....g."], arrange.GM_LOW_BONGO, jitter=0.0015, pan=-0.15, tune=96.0, decay_sec=0.18)
    song.pattern(frame, drums.frame_drum_high, "frame", ["..x...x.....x...", "..x...x.....x.gx", "..x..gx.....x...", "..x...x...g.x.xg"],
                 arrange.GM_HIGH_BONGO, jitter=0.0015, variants=3, pan=0.2)
    song.pattern(rim, drums.rim, "rim", ["......x......x..", "...x.....x....x."], arrange.GM_RIM, jitter=0.001, pan=-0.3)

    for bar in song.bars_with("bass"):
        chord = chord_at(song, bar)
        turn_bar = chord == "D" and song.local(bar) % HARMONY_BARS == 5
        if turn_bar:
            line = [(step, length, pitch, vel) for step, length, pitch, vel in BASS_HIJAZ_TURN]
        else:
            line = [(step, length, HARMONY[chord]["root"] + offset, vel) for step, length, offset, vel in BASS_ROOT_FIFTH]
        for step, length, pitch, vel in line:
            song.play(bass, synths.bass_analog, bar, step, pitch, length * 0.9, vel, respect_cut=True,
                      cutoff=230.0, env_octaves=2.8, decay_sec=0.14, sub=0.7)

    for bar, count, chord in arrange.chord_runs(song, "pad", lambda bar: chord_at(song, bar)):
        song.chord(pad, synths.supersaw_pad, bar, 0, HARMONY[chord]["pad"], count * 16, 0.8, ring=0.8, attack=0.6, release=1.2, cutoff=4500.0)
    pad.automate_cutoff([(0, 500.0), (8, 1400.0), (48, 3000.0), (64, 5000.0), (80, 900.0), (96, 6000.0), (112, 5000.0), (128, 600.0)])

    for bar in song.bars_with("pluck"):
        tones = HARMONY[chord_at(song, bar)]["pluck"]
        for step, vel in ((3, 0.8), (6, 0.65), (11, 0.85), (14, 0.6)):
            song.chord(pluck, synths.saw_stab, bar, step, tones, 1.5, vel, cutoff=750.0, env_octaves=3.0, decay_sec=0.1, sustain=0.0)

    for bar in song.bars_with("oud", "oudfull"):
        phrase_bar = song.local(bar) % HARMONY_BARS
        if song.has(bar, "oud") and phrase_bar not in SPARSE_OUD_BARS:
            continue
        for step, length, name in OUD_PHRASES[phrase_bar]:
            song.play(oud, synths.oud, bar, step, notes(name)[0], length, 0.85, ring=0.5)

    arrange.bed(song, wind, drums.wind_bed, "wind", low=280.0, high=1500.0, seed=3)
    wind.automate_level([(0, 1.6), (8, 1.2), (16, 0.7), (64, 0.7), (66, 1.5), (78, 1.5), (80, 0.7), (112, 0.8), (128, 1.6)])
    arrange.transitions(song, fx, roll_channel=fills, roll_voice=drums.frame_drum_high, roll_gain=0.8)
    for section in song.sections[2:]:
        arrange.tom_fill(song, fills, section.start, steps=4, tunes=(110.0, 95.0, 82.0, 70.0), gain=0.6)
    return song
