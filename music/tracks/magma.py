from driftmusic import arrange, drums, synths
from driftmusic.dsp import SR
from driftmusic.song import Song
from driftmusic.theory import hz, note, notes

LAYOUT = [
    ("intro", 8, "pump pad acid"),
    ("lead-in", 8, "kick pump acid hats rev:2"),
    ("groove", 16, "kick hats clap sub acid ^crash"),
    ("main A", 16, "kick hats clap sub acid openhat ^crash riser:4 roll:2 cut:1"),
    ("main B", 16, "kick hats clap sub acidhot openhat ride stab ^crash ^impact"),
    ("break", 16, "pad pump acid riser:8 roll:4"),
    ("main C", 32, "kick hats clap sub acidhot openhat ride stab ^crash ^impact"),
    ("outro", 16, "kick hats sub acid pump rev:2"),
]

REST = None
ACID_COOL = [("A1", True, False), ("A1", False, False), ("A2", False, True), ("A1", False, False),
             ("C2", True, False), REST, ("A1", False, False), ("G2", False, True),
             ("A2", True, False), ("A1", False, False), REST, ("E2", False, False),
             ("A1", True, False), ("A1", False, False), ("Bb1", False, True), ("G1", False, False)]
ACID_HOT = [("A1", True, False), ("A2", False, False), ("A1", False, False), ("C3", True, True),
            ("A1", False, False), ("A2", False, False), ("E2", True, False), ("A1", False, False),
            ("G2", False, True), ("A2", True, False), ("A1", False, False), ("C2", False, False),
            ("A1", True, False), ("D2", False, True), ("E2", False, False), ("A2", True, False)]
ACID_PHRASE_BARS = 4
ACID_GATE_STEPS = 0.55
ACID_SLIDE_GATE_STEPS = 1.05
ACID_CUTOFF = [(0, 260.0), (8, 420.0), (16, 600.0), (32, 850.0), (44, 1200.0), (48, 2600.0), (64, 1500.0), (65, 380.0),
               (72, 700.0), (80, 4200.0), (96, 1900.0), (104, 3000.0), (112, 2200.0), (128, 280.0)]
STAB_PROGRESSION = [notes("A3 C4 E4"), notes("A3 C4 E4"), notes("A3 C4 F4"), notes("G3 B3 D4")]
STAB_CHORD_BARS = 2
STAB_STEPS = ((3, 0.9), (6, 0.7), (11, 0.85))
SUB_ROOT = note("A1")
PUMP_EVERY_BARS = 2


def acid_events(song, pattern, first_bar, bars):
    events = []
    for bar in range(bars):
        for step, cell in enumerate(pattern):
            if cell is REST:
                continue
            name, accent, slide = cell
            following = pattern[(step + 1) % len(pattern)]
            held = following is not REST and following[2]
            start = song.time(first_bar + bar, step) - song.time(first_bar)
            length = (ACID_SLIDE_GATE_STEPS if held else ACID_GATE_STEPS) * song.step_sec
            events.append((start, start + length, note(name), accent, slide))
    return events


def lay_acid(song, channel, part, pattern):
    bars = song.bars_with(part)
    for first_bar in [bar for bar in bars if song.local(bar) % ACID_PHRASE_BARS == 0]:
        phrase_bars = min(ACID_PHRASE_BARS, song.section_at(first_bar).end - first_bar)
        events = acid_events(song, pattern, first_bar, phrase_bars)
        first_sample = int(song.time(first_bar) * SR)
        last_sample = int(song.time(first_bar + phrase_bars) * SR)
        sweep = song.curve(ACID_CUTOFF, first_sample, last_sample, exponential=True)
        audible = [(start, end, hz(pitch), accent, slide) for start, end, pitch, accent, slide in events]
        channel.add(song.time(first_bar), synths.acid_line(audible, phrase_bars * song.bar_sec, sweep, resonance=0.84, env_octaves=3.0))
        for start, end, pitch, accent, _ in events:
            channel.log(song.time(first_bar) + start, end - start, pitch, 1.0 if accent else 0.7)


def build():
    song = Song("magma", "The Long Red", "Magma", 128, "A minor", "8A", LAYOUT, seed=77,
                mood="Acid house: a 303 line whose filter rises like the lava, over a hard 909-style kit.")

    kick = song.channel("Kick", "KICK", peak_db=-8.0, is_kick=True, midi_channel=9)
    clap = song.channel("Clap", "DRUMS", peak_db=-11.0, reverb=0.16, midi_channel=9)
    hats = song.channel("Hats", "DRUMS", peak_db=-15.0, midi_channel=9)
    ride = song.channel("Ride", "DRUMS", peak_db=-18.0, midi_channel=9)
    pump = song.channel("Pumps", "PERC", peak_db=-12.0, midi_channel=9, reverb=0.4, space="hall", reverb_highpass=120.0)
    sub = song.channel("Sub bass", "BASS", peak_db=-11.5, duck=0.6, midi_channel=1)
    acid = song.channel("Acid 303", "MOTIF", peak_db=-9.5, duck=0.3, delay=0.16, delay_feedback=0.35, reverb=0.1, highpass=95.0, midi_channel=2)
    stab = song.channel("Stab", "CHORDS", peak_db=-13.0, duck=0.3, reverb=0.3, delay=0.35, delay_feedback=0.5, highpass=220.0, midi_channel=3)
    pad = song.channel("Heat drone", "PAD", peak_db=-15.0, duck=0.4, reverb=0.35, space="hall", highpass=110.0, midi_channel=4)
    fx = song.channel("Transitions", "FX", peak_db=-10.0, reverb=0.25, space="hall")
    fills = song.channel("Fills", "DRUMS", peak_db=-11.0, reverb=0.14, midi_channel=9)

    song.pattern(kick, drums.kick, "kick", "X...X...X...X...", arrange.GM_KICK, respect_cut=True, tune=55.0, decay_sec=0.26, punch=1.3, click=0.7, drive=2.4)
    song.pattern(clap, drums.clap, "clap", "....X.......X...", arrange.GM_CLAP, variants=3, tail_sec=0.13)
    song.pattern(clap, drums.snare, "clap", "....x.......x...", arrange.GM_SNARE, vel=0.6, tune=185.0)
    song.pattern(hats, drums.hat, "hats", "xgogxgogxgogxgog", arrange.GM_CLOSED_HAT, jitter=0.0006, variants=4, decay_sec=0.028)
    song.pattern(hats, drums.open_hat, "openhat", "..X...X...X...X.", arrange.GM_OPEN_HAT, variants=2, decay_sec=0.2)
    song.pattern(ride, drums.ride, "ride", "x.x.x.x.x.x.x.x.", arrange.GM_RIDE, vel=0.8, variants=2, pan=0.25, decay_sec=0.28)
    for bar in song.bars_with("pump"):
        if song.local(bar) % PUMP_EVERY_BARS == 0:
            song.hit(pump, drums.tom, bar, 0, 1.0, arrange.GM_LOW_TOM, tune=52.0, decay_sec=0.5)
            song.hit(pump, drums.tom, bar, 3, 0.7, arrange.GM_LOW_TOM, tune=52.0, decay_sec=0.5)

    for bar in song.bars_with("sub"):
        for step in (2, 6, 10, 14):
            song.play(sub, synths.bass_sub, bar, step, SUB_ROOT, 1.8, 0.9, respect_cut=True, harmonics=0.4, drive=1.8)

    lay_acid(song, acid, "acid", ACID_COOL)
    lay_acid(song, acid, "acidhot", ACID_HOT)

    for bar in song.bars_with("stab"):
        tones = STAB_PROGRESSION[(song.local(bar) // STAB_CHORD_BARS) % len(STAB_PROGRESSION)]
        for step, vel in STAB_STEPS:
            song.chord(stab, synths.saw_stab, bar, step, tones, 1.4, vel, cutoff=1300.0, env_octaves=3.0, decay_sec=0.1, sustain=0.1, detune_cents=16.0)

    for section in song.sections:
        if "pad" in section.parts:
            song.chord(pad, synths.brass_drone, section.start, 0, notes("A2 E3 A3"), section.bars * 16, 0.8, ring=1.0,
                       attack=2.0, release=2.0, cutoff=450.0)

    arrange.transitions(song, fx, roll_channel=fills, roll_voice=drums.snare, roll_gain=0.85, roll_params=dict(tune=185.0))
    for section in song.sections[2:]:
        arrange.tom_fill(song, fills, section.start, steps=4, tunes=(130.0, 110.0, 90.0, 75.0), gain=0.8)
    return song
