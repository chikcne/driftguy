from driftmusic import arrange, drums, synths
from driftmusic.song import Song
from driftmusic.theory import note, notes

LAYOUT = [
    ("intro", 8, "rain pad conga shaker marimba"),
    ("lead-in", 8, "rain pad conga shaker marimba kick snap rev:2"),
    ("groove", 16, "rain kick hats shaker conga wood bass snap ^crash"),
    ("main A", 16, "rain kick hats shaker conga wood bass snap rhodes marimba ^crash riser:4 cut:1"),
    ("main B", 16, "rain kick hats shaker conga wood bass snap rhodes pad kalimba openhat ^crash ^impact"),
    ("break", 8, "rain pad rhodes marimba drips riser:4 roll:1"),
    ("main C", 32, "rain kick hats shaker conga wood bass snap rhodes pad marimba kalimba openhat ^crash ^impact"),
    ("outro", 16, "rain kick hats shaker conga bass pad rev:2"),
]

CHORD_BARS = 2
PROGRESSION = [
    dict(name="Cm9", root=36, rhodes=notes("Eb3 G3 Bb3 D4"), pad=notes("C3 G3 D4 Eb4")),
    dict(name="Abmaj9", root=32, rhodes=notes("Eb3 G3 Bb3 C4"), pad=notes("Ab2 Eb3 Bb3 C4")),
    dict(name="Fm9", root=41, rhodes=notes("Ab3 C4 Eb4 G4"), pad=notes("F3 C4 Eb4 G4")),
    dict(name="Gm7", root=43, rhodes=notes("F3 Bb3 D4 G4"), pad=notes("G3 D4 F4 Bb4")),
]
RHODES_HITS = [((0, 5, 0.8), (6, 3, 0.6), (11, 4, 0.7)), ((3, 4, 0.75), (8, 3, 0.6), (14, 2, 0.65))]
BASS_LINES = [
    ((0, 1.5, 0, 0.9), (3, 1, 0, 0.7), (6, 2, 0, 0.85), (10, 1, 12, 0.7), (11, 1.5, 0, 0.8), (14, 1.5, 7, 0.7)),
    ((0, 1.5, 0, 0.9), (3, 1, 0, 0.7), (6, 2, 0, 0.85), (11, 1, 0, 0.8), (12, 1, 7, 0.7), (14, 2, 12, 0.75)),
]
MARIMBA_STEPS = (0, 3, 6, 8, 11, 14)
MARIMBA_TONES = notes("G4 C5 Bb4 G4 Eb4 F4")
MARIMBA_TONES_OVER_G = notes("G4 C5 Bb4 G4 D4 F4")
KALIMBA_PHRASE = {
    0: ((4, 2, "Eb5"), (10, 2, "D5")),
    1: ((12, 2, "C5"), (14, 2, "Bb4")),
    2: ((4, 2, "G5"), (10, 3, "Eb5")),
    3: ((8, 2, "F5"), (12, 4, "G5")),
}
DRIP_TUNES = (1250.0, 1500.0, 1880.0, 2240.0, 2500.0)


def chord_at(song, bar):
    return PROGRESSION[(song.local(bar) // CHORD_BARS) % len(PROGRESSION)]


def build():
    song = Song("rainforest", "Under the Canopy", "Rainforest", 118, "C minor", "5A", LAYOUT, swing=0.12, seed=33,
                mood="Humid deep house: congas, marimba and warm electric piano on a narrow road through the green.")

    kick = song.channel("Kick", "KICK", peak_db=-8.5, is_kick=True, midi_channel=9)
    snap = song.channel("Snap", "DRUMS", peak_db=-11.0, reverb=0.25, midi_channel=9)
    hats = song.channel("Hats", "DRUMS", peak_db=-15.5, midi_channel=9, reverb=0.05, space="room")
    shaker = song.channel("Shaker", "PERC", peak_db=-17.5, midi_channel=9)
    conga = song.channel("Congas", "PERC", peak_db=-12.5, midi_channel=9, reverb=0.15, space="room", duck=0.2)
    wood = song.channel("Woodblock", "PERC", peak_db=-18.0, midi_channel=9, reverb=0.2, delay=0.15)
    bass = song.channel("Bass", "BASS", peak_db=-10.5, duck=0.5, midi_channel=1)
    rhodes = song.channel("Electric piano", "CHORDS", peak_db=-9.5, high_shelf_db=4.0, duck=0.3, reverb=0.2, chorus=0.4, highpass=130.0, midi_channel=2)
    pad = song.channel("Pad", "PAD", peak_db=-12.0, duck=0.4, reverb=0.4, space="hall", chorus=0.3, highpass=180.0, midi_channel=3)
    marimba = song.channel("Marimba", "MOTIF", peak_db=-11.0, reverb=0.22, delay=0.25, delay_feedback=0.4, highpass=200.0, midi_channel=4)
    kalimba = song.channel("Kalimba", "MOTIF", peak_db=-14.0, reverb=0.3, delay=0.3, delay_steps=6.0, highpass=300.0, midi_channel=5)
    rain = song.channel("Rain", "FX", peak_db=-25.0)
    drips = song.channel("Drips", "FX", peak_db=-17.0, reverb=0.45, space="hall", delay=0.3)
    fx = song.channel("Transitions", "FX", peak_db=-11.0, reverb=0.25, space="hall")
    fills = song.channel("Fills", "PERC", peak_db=-13.0, reverb=0.2, midi_channel=9)

    song.pattern(kick, drums.kick, "kick", "X...X...X...X...", arrange.GM_KICK, respect_cut=True, tune=49.0, decay_sec=0.3, punch=0.7, click=0.35, drive=1.3)
    song.pattern(snap, drums.snap, "snap", "....X.......X...", arrange.GM_CLAP, variants=3)
    song.pattern(hats, drums.hat, "hats", ["..x...x...x...x.", "..x..gx...x..gx."], arrange.GM_CLOSED_HAT, jitter=0.001, variants=4, decay_sec=0.035)
    song.pattern(hats, drums.open_hat, "openhat", "..x...x...x...x.", arrange.GM_OPEN_HAT, vel=0.6, variants=2, decay_sec=0.14)
    song.pattern(shaker, drums.shaker, "shaker", "ogxgogxgogxgogxg", arrange.GM_SHAKER, jitter=0.002, variants=4, pan=0.3)
    song.pattern(conga, drums.conga, "conga", ["..x..x....g..x..", "..x..x..g....x.."], arrange.GM_MUTE_CONGA, vel=0.6, jitter=0.002, pan=-0.25, tune=320.0, decay_sec=0.05, slap=0.3)
    song.pattern(conga, drums.conga, "conga", "....o.......o...", arrange.GM_HIGH_BONGO, vel=0.5, jitter=0.002, pan=-0.1, tune=300.0, decay_sec=0.07, slap=1.0)
    song.pattern(conga, drums.conga, "conga", ["..........x...xx", ".......x..x...x."], arrange.GM_LOW_CONGA, jitter=0.002, pan=0.25, tune=190.0, decay_sec=0.2)
    song.pattern(wood, drums.woodblock, "wood", "x..x..x...x.x...", arrange.GM_WOODBLOCK, vel=0.8, jitter=0.001, pan=0.4)

    for bar in song.bars_with("bass"):
        chord = chord_at(song, bar)
        for step, length, offset, vel in BASS_LINES[song.local(bar) % CHORD_BARS]:
            song.play(bass, synths.bass_analog, bar, step, chord["root"] + offset, length, vel, respect_cut=True,
                      wave="square", cutoff=190.0, env_octaves=1.8, decay_sec=0.18, sub=0.9, drive=1.3)

    for bar in song.bars_with("rhodes"):
        tones = chord_at(song, bar)["rhodes"]
        for step, length, vel in RHODES_HITS[song.local(bar) % 2]:
            song.chord(rhodes, synths.rhodes, bar, step, tones, length, vel, strum=0.06, ring=0.3, bark=1.7)

    for bar, count, chord_index in arrange.chord_runs(song, "pad", lambda bar: (song.local(bar) // CHORD_BARS) % len(PROGRESSION)):
        song.chord(pad, synths.supersaw_pad, bar, 0, PROGRESSION[chord_index]["pad"], count * 16, 0.7, ring=0.8,
                   attack=0.8, release=1.3, cutoff=4200.0, voices=5)

    for bar in song.bars_with("marimba"):
        tones = MARIMBA_TONES_OVER_G if chord_at(song, bar)["name"] == "Gm7" else MARIMBA_TONES
        for index, step in enumerate(MARIMBA_STEPS):
            song.play(marimba, synths.marimba, bar, step, tones[index], 2.0, 0.9 if index in (0, 3) else 0.65,
                      pan=0.35 if index % 2 else -0.35, ring=0.3)

    for bar in song.bars_with("kalimba"):
        for step, length, name in KALIMBA_PHRASE[song.local(bar) % 4]:
            song.play(kalimba, synths.kalimba, bar, step, note(name), length, 0.8, ring=0.6)

    arrange.bed(song, rain, drums.rain_bed, "rain", seed=5)
    rain.automate_level([(0, 1.5), (16, 0.8), (64, 0.8), (65, 1.6), (72, 1.6), (73, 0.8), (104, 0.9), (120, 1.5)])
    for bar in song.bars_with("rain"):
        dense = song.has(bar, "drips")
        for _ in range(3 if dense else int(song.random.random() < 0.45)):
            step = float(song.random.integers(0, 32)) / 2.0
            tune = float(song.random.choice(DRIP_TUNES))
            song.hit(drips, drums.drip, bar, step, float(song.random.uniform(0.4, 1.0)), pan=float(song.random.uniform(-0.8, 0.8)), tune=tune)

    arrange.transitions(song, fx, roll_channel=fills, roll_voice=drums.conga, roll_gain=0.8, roll_params=dict(tune=260.0, decay_sec=0.1))
    for section in song.sections[2:]:
        arrange.tom_fill(song, fills, section.start, steps=6, tunes=(240.0, 200.0, 170.0), gain=0.8)
    return song
