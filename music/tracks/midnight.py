from driftmusic import arrange, drums, synths
from driftmusic.song import Song
from driftmusic.theory import note, notes

LAYOUT = [
    ("intro", 8, "pulse drone ^impact"),
    ("lead-in", 8, "pulse drone kick hats rev:2 roll:2"),
    ("chase A", 16, "pulse kick hats clap bass strings ^crash ^impact"),
    ("chase B", 16, "pulse kick hats clap bass strings toms openhat ^crash riser:4 cut:1"),
    ("dread", 16, "drone strings pulse sirens riser:8 roll:4"),
    ("chase C", 32, "pulse kick hats clap bass strings toms openhat ride stabs ^crash ^impact"),
    ("outro", 16, "pulse kick hats drone bass rev:2"),
]

CHORD_BARS = 2
PROGRESSION = [
    dict(name="Dm", root=note("D2"), strings=notes("D4 F4 A4"), pulse=notes("D4 D4 F4 D4 D4 E4 D4 D4 D4 D4 G4 D4 D4 F4 E4 D4")),
    dict(name="Bb", root=note("Bb1"), strings=notes("D4 F4 Bb4"), pulse=notes("D4 D4 F4 D4 D4 E4 D4 D4 D4 D4 G4 D4 D4 F4 E4 D4")),
    dict(name="Gm", root=note("G1"), strings=notes("D4 G4 Bb4"), pulse=notes("D4 D4 G4 D4 D4 F4 D4 D4 D4 D4 Bb4 D4 D4 G4 F4 D4")),
    dict(name="A", root=note("A1"), strings=notes("C#4 E4 A4"), pulse=notes("E4 E4 G4 E4 E4 F4 E4 E4 E4 E4 A4 E4 E4 G4 F4 E4")),
]
PULSE_ACCENTS = (1.0, 0.45, 0.55, 0.9, 0.45, 0.55, 0.9, 0.45, 1.0, 0.45, 0.55, 0.9, 0.45, 0.55, 0.9, 0.55)
GALLOP_STEPS = (2, 3, 6, 7, 10, 11, 14, 15)
STAB_STEPS = ((0, 0.9), (3, 0.7), (6, 0.85), (11, 0.7), (14, 0.8))
TOM_HITS = ((0, 62.0, 1.0), (3, 62.0, 0.7), (6, 78.0, 0.9), (8, 62.0, 1.0), (11, 78.0, 0.7), (14, 95.0, 0.9))
SIREN_EVERY_BARS = 4
SIREN_BARS = 2
DRONE_CLUSTER = notes("D2 A2 Eb3")


def chord_at(song, bar):
    return PROGRESSION[(song.local(bar) // CHORD_BARS) % len(PROGRESSION)]


def build():
    song = Song("midnight", "Thirty Hundred", "Midnight, when the nemesis arrives (any biome)", 130, "D minor", "7A", LAYOUT, seed=110,
                mood="Tense, relentless dark progressive: a 16th-note pulse, staccato strings and war toms for being hunted.")

    kick = song.channel("Kick", "KICK", peak_db=-8.0, is_kick=True, midi_channel=9)
    clap = song.channel("Clap", "DRUMS", peak_db=-11.0, reverb=0.22, space="hall", midi_channel=9)
    hats = song.channel("Hats", "DRUMS", peak_db=-15.5, midi_channel=9)
    ride = song.channel("Ride", "DRUMS", peak_db=-18.5, midi_channel=9)
    toms = song.channel("War toms", "PERC", peak_db=-11.0, midi_channel=9, reverb=0.3, space="hall", duck=0.3, highpass=60.0)
    bass = song.channel("Bass", "BASS", peak_db=-10.5, duck=0.6, midi_channel=1)
    stabs = song.channel("Stabs", "CHORDS", peak_db=-10.0, duck=0.35, reverb=0.25, space="hall", highpass=180.0, midi_channel=2)
    strings = song.channel("Strings", "PAD", peak_db=-15.0, duck=0.4, reverb=0.35, space="hall", highpass=200.0, midi_channel=3)
    drone = song.channel("Drone", "PAD", peak_db=-16.5, duck=0.4, reverb=0.35, space="hall", highpass=70.0, midi_channel=4)
    pulse = song.channel("Pulse", "MOTIF", peak_db=-13.0, duck=0.35, reverb=0.2, delay=0.3, delay_feedback=0.45, highpass=220.0, midi_channel=5)
    sirens = song.channel("Sirens", "FX", peak_db=-14.0, reverb=0.4, space="hall", delay=0.25)
    fx = song.channel("Transitions", "FX", peak_db=-9.5, reverb=0.3, space="hall")
    fills = song.channel("Fills", "DRUMS", peak_db=-11.0, reverb=0.18, space="hall", midi_channel=9)

    song.pattern(kick, drums.kick, "kick", "X...X...X...X...", arrange.GM_KICK, respect_cut=True, tune=55.0, decay_sec=0.28, punch=1.2, click=0.65, drive=2.4)
    song.pattern(clap, drums.clap, "clap", "....X.......X...", arrange.GM_CLAP, variants=3, tail_sec=0.18)
    song.pattern(hats, drums.hat, "hats", "xgogxgogxgogxgog", arrange.GM_CLOSED_HAT, jitter=0.0006, variants=4, decay_sec=0.026)
    song.pattern(hats, drums.open_hat, "openhat", "..X...X...X...X.", arrange.GM_OPEN_HAT, variants=2, decay_sec=0.17)
    song.pattern(ride, drums.ride, "ride", "x.x.x.x.x.x.x.x.", arrange.GM_RIDE, vel=0.8, variants=2, pan=0.25, decay_sec=0.28)
    for bar in song.bars_with("toms"):
        for step, tune, vel in TOM_HITS:
            song.hit(toms, drums.tom, bar, step, vel, arrange.GM_LOW_TOM, pan=(tune - 78.0) / 40.0, jitter=0.001, tune=tune, decay_sec=0.2)

    for bar in song.bars_with("bass"):
        chord = chord_at(song, bar)
        closing_bar = song.local(bar) % CHORD_BARS == CHORD_BARS - 1
        for index, step in enumerate(GALLOP_STEPS):
            pitch = chord["root"] + (12 if closing_bar and step >= 14 else 0)
            song.play(bass, synths.bass_analog, bar, step, pitch, 0.85, 0.95 if index % 2 else 0.75, respect_cut=True,
                      cutoff=340.0, env_octaves=2.6, decay_sec=0.09, sub=0.6, drive=2.2)

    for bar, count, chord_index in arrange.chord_runs(song, "strings", lambda bar: (song.local(bar) // CHORD_BARS) % len(PROGRESSION)):
        song.chord(strings, synths.strings, bar, 0, PROGRESSION[chord_index]["strings"], count * 16, 0.8, ring=0.3, attack=0.15, release=0.5, cutoff=3800.0)

    for bar in song.bars_with("stabs"):
        tones = [tone - 12 for tone in chord_at(song, bar)["strings"]]
        for step, vel in STAB_STEPS:
            song.chord(stabs, synths.saw_stab, bar, step, tones, 1.3, vel, cutoff=1300.0, env_octaves=3.0, decay_sec=0.1, sustain=0.1, detune_cents=18.0, voices=5)

    for bar in song.bars_with("pulse"):
        line = chord_at(song, bar)["pulse"]
        for step in range(16):
            song.play(pulse, synths.saw_stab, bar, step, line[step], 0.85, PULSE_ACCENTS[step], pan=0.35 if step % 2 else -0.35,
                      cutoff=800.0, env_octaves=3.4, decay_sec=0.06, sustain=0.0, voices=2)
    pulse.automate_cutoff([(0, 350.0), (8, 700.0), (16, 2200.0), (32, 3000.0), (44, 5000.0), (48, 600.0), (62, 6000.0),
                           (64, 9000.0), (96, 9000.0), (112, 400.0)], q=1.5)

    for section in song.sections:
        if "drone" in section.parts:
            for first in range(section.start, section.end, 8):
                song.chord(drone, synths.brass_drone, first, 0, DRONE_CLUSTER, 8 * 16, 0.8, ring=0.8, attack=2.0, release=1.5, cutoff=450.0)
        if "sirens" in section.parts:
            for first in range(section.start, section.end, SIREN_EVERY_BARS):
                rise = song.voiced(drums.siren_rise, round(SIREN_BARS * song.bar_sec, 3), low=293.66, high=587.33)
                sirens.add(song.time(first + SIREN_EVERY_BARS - SIREN_BARS), rise, 1.0, 0.0)

    arrange.transitions(song, fx, impact_gain=1.0, roll_channel=fills, roll_voice=drums.snare, roll_gain=0.85, roll_params=dict(tune=175.0, noise_decay=0.15))
    for section in song.sections[2:]:
        arrange.tom_fill(song, fills, section.start, steps=8, tunes=(110.0, 92.0, 76.0, 62.0), gain=0.9)
    return song
