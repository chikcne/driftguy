from driftmusic import arrange, drums, synths
from driftmusic.song import Song
from driftmusic.theory import note, notes

LAYOUT = [
    ("intro", 16, "hum drips dub ^down"),
    ("lead-in", 8, "hum kick dub hats rev:2"),
    ("groove", 16, "hum kick hats bass dub rimverb drips ^crash"),
    ("main A", 16, "hum kick hats bass dub rimverb shaker pad riser:4"),
    ("break", 8, "hum dub pad drips knocks"),
    ("main B", 32, "hum kick hats bass dub rimverb shaker pad openhat drips ^impact"),
    ("strip", 8, "hum kick bass dub drips knocks cut:1"),
    ("main C", 16, "hum kick hats bass dub rimverb shaker pad openhat ^crash"),
    ("outro", 8, "hum kick hats dub rev:2"),
]

PHRASE_BARS = 8
HOME = dict(root=note("E2"), dub=notes("G3 B3 D4 F#4"), pad=notes("E4 B4 F#5"))
AWAY = dict(root=note("C2"), dub=notes("G3 B3 C4 E4"), pad=notes("E4 G4 C5"))
BASS_LINE = ((2, 3, 0, 0.9), (7, 2, 0, 0.75), (10, 2, 0, 0.85), (14, 1.5, -2, 0.7))
DUB_HITS = [((3, 0.9), (10, 0.7)), ((3, 0.85),), ((3, 0.9), (10, 0.7), (13, 0.5)), ((6, 0.8),)]
KNOCK_SPACING_SEC = 0.6
KNOCK_COUNT = 3
DRIP_TUNES = (980.0, 1310.0, 1650.0, 1960.0)


def chord_at(song, bar):
    return AWAY if song.local(bar) % PHRASE_BARS >= PHRASE_BARS - 2 else HOME


def build():
    song = Song("subterranean", "Pit Nine", "Subterranean zone", 122, "E minor", "9A", LAYOUT, seed=66,
                mood="Dub techno: cold, close and echoing, chord stabs trailing off down the galleries over a deep sub.")

    kick = song.channel("Kick", "KICK", peak_db=-8.5, is_kick=True, midi_channel=9)
    hats = song.channel("Hats", "DRUMS", peak_db=-15.0, midi_channel=9, delay=0.3, delay_feedback=0.4, reverb=0.15, delay_band=(2500.0, 9000.0))
    rimverb = song.channel("Rim", "DRUMS", peak_db=-13.0, midi_channel=9, reverb=0.55, space="hall", delay=0.2)
    shaker = song.channel("Shaker", "PERC", peak_db=-19.0, midi_channel=9, reverb=0.15)
    bass = song.channel("Sub bass", "BASS", peak_db=-10.0, duck=0.55, midi_channel=1)
    dub = song.channel("Dub chord", "CHORDS", peak_db=-9.0, duck=0.3, reverb=0.35, space="cavern", delay=0.6, delay_feedback=0.64,
                       delay_band=(350.0, 3200.0), chorus=0.25, highpass=200.0, midi_channel=2)
    pad = song.channel("Cold air", "PAD", peak_db=-15.0, reverb=0.5, space="cavern", highpass=400.0, midi_channel=3)
    hum = song.channel("Fan hum", "FX", peak_db=-24.0)
    drips = song.channel("Drips", "FX", peak_db=-16.0, reverb=0.6, space="cavern", delay=0.4, delay_steps=5.0)
    knocks = song.channel("The Knocker", "FX", peak_db=-9.0, reverb=0.5, space="cavern")
    fx = song.channel("Transitions", "FX", peak_db=-11.0, reverb=0.35, space="cavern")

    song.pattern(kick, drums.kick, "kick", "X...X...X...X...", arrange.GM_KICK, respect_cut=True, tune=46.0, decay_sec=0.32, punch=0.7, click=0.3, drive=1.3)
    song.pattern(hats, drums.hat, "hats", ["..x...x...x...x.", "..x...x..gx...x."], arrange.GM_CLOSED_HAT, jitter=0.001, variants=4, decay_sec=0.03)
    song.pattern(hats, drums.open_hat, "openhat", "......x.......x.", arrange.GM_OPEN_HAT, vel=0.6, variants=2, decay_sec=0.15)
    song.pattern(rimverb, drums.rim, "rimverb", ["....x.......x...", "....x.......x..g"], arrange.GM_RIM, variants=2, tune=1500.0)
    song.pattern(shaker, drums.shaker, "shaker", "ogxgogxgogxgogxg", arrange.GM_SHAKER, jitter=0.002, variants=4, pan=0.3)

    for bar in song.bars_with("bass"):
        root = chord_at(song, bar)["root"]
        for step, length, offset, vel in BASS_LINE:
            song.play(bass, synths.bass_sub, bar, step, root + offset, length, vel, respect_cut=True, harmonics=0.45, drive=1.8)

    for bar in song.bars_with("dub"):
        tones = chord_at(song, bar)["dub"]
        for step, vel in DUB_HITS[song.local(bar) % len(DUB_HITS)]:
            song.chord(dub, synths.dub_chord, bar, step, tones, 1.6, vel, cutoff=1500.0)
    dub.automate_cutoff([(0, 500.0), (16, 900.0), (24, 1400.0), (40, 2200.0), (52, 3200.0), (56, 800.0), (64, 2400.0),
                         (80, 4200.0), (96, 1500.0), (104, 2600.0), (120, 3200.0), (128, 500.0)], q=1.4)

    for bar, count, away in arrange.chord_runs(song, "pad", lambda bar: chord_at(song, bar) is AWAY):
        song.chord(pad, synths.strings, bar, 0, (AWAY if away else HOME)["pad"], count * 16, 0.6, ring=1.0, attack=1.5, release=2.0, cutoff=2400.0)

    arrange.bed(song, hum, drums.hum_bed, "hum", tune=82.41)
    for bar in song.bars_with("drips"):
        for _ in range(int(song.random.integers(0, 3))):
            step = float(song.random.integers(0, 32)) / 2.0
            song.hit(drips, drums.drip, bar, step, float(song.random.uniform(0.4, 1.0)), pan=float(song.random.uniform(-0.8, 0.8)),
                     tune=float(song.random.choice(DRIP_TUNES)))

    for section in song.sections:
        if "knocks" in section.parts:
            for knock_index in range(KNOCK_COUNT):
                knocks.add(song.time(section.start) + knock_index * KNOCK_SPACING_SEC, song.voiced(drums.knock, tune=92.0), 1.0, -0.3)

    arrange.transitions(song, fx, crash_gain=0.35)
    return song
