from driftmusic import arrange, drums, synths
from driftmusic.song import Song
from driftmusic.theory import notes

LAYOUT = [
    ("intro", 8, "pad arp ^down"),
    ("lead-in", 8, "kick hats shaker pad arp rev:2"),
    ("groove", 16, "kick hats shaker clap bass openhat ^crash"),
    ("main A", 16, "kick hats shaker clap bass openhat pad arp ^crash riser:4 cut:1"),
    ("stampede", 16, "kick hats shaker clap bass openhat pad arp herd ride ^crash ^impact"),
    ("break", 16, "pad arp piano riser:8 roll:4"),
    ("main B", 32, "kick hats shaker clap bass openhat pad arp piano ride herdlight ^crash ^impact"),
    ("outro", 16, "kick hats shaker bass pad rev:2"),
]

CHORD_BARS = 2
PROGRESSION = [
    dict(root=42, pad=notes("F#3 A3 C#4 E4 G#4"), piano=notes("A3 C#4 E4 G#4")),
    dict(root=38, pad=notes("D3 F#3 A3 C#4 E4"), piano=notes("A3 C#4 F#4")),
    dict(root=33, pad=notes("E3 A3 B3 C#4 E4"), piano=notes("A3 C#4 E4 B4")),
    dict(root=40, pad=notes("E3 G#3 B3 E4 F#4"), piano=notes("G#3 B3 E4 F#4")),
]
GALLOP_STEPS = (2, 3, 6, 7, 10, 11, 14, 15)
ARP_ORDER = (0, 1, 2, 3, 4, 3, 2, 1, 0, 2, 1, 3, 2, 4, 3, 1)
ARP_ACCENTS = (1.0, 0.4, 0.5, 0.9, 0.4, 0.5, 0.9, 0.4, 1.0, 0.4, 0.5, 0.9, 0.4, 0.5, 0.9, 0.5)
PIANO_HITS = ((0, 2.5, 0.9), (3, 2.5, 0.7), (6, 3.5, 0.85), (10, 1.5, 0.65), (12, 3.5, 0.8))
HERD_ROWS = ["..xo..xo..xo..xo", "..xo..xo..xo.xxo"]


def chord_at(song, bar):
    return PROGRESSION[(song.local(bar) // CHORD_BARS) % len(PROGRESSION)]


def build():
    song = Song("plains", "Let Off the Lead", "Plains", 122, "F# minor", "11A", LAYOUT, seed=22,
                mood="Melodic progressive house: wide open and flat out, a galloping bass under big sidechained chords.")

    kick = song.channel("Kick", "KICK", peak_db=-8.0, is_kick=True, midi_channel=9)
    clap = song.channel("Clap", "DRUMS", peak_db=-11.5, reverb=0.2, midi_channel=9)
    hats = song.channel("Hats", "DRUMS", peak_db=-15.5, midi_channel=9, reverb=0.04, space="room")
    ride = song.channel("Ride", "DRUMS", peak_db=-19.0, midi_channel=9, reverb=0.08)
    shaker = song.channel("Shaker", "PERC", peak_db=-19.0, midi_channel=9)
    herd = song.channel("Herd toms", "PERC", peak_db=-13.0, midi_channel=9, reverb=0.2, space="hall", duck=0.4, highpass=70.0)
    bass = song.channel("Bass", "BASS", peak_db=-10.5, duck=0.6, midi_channel=1)
    pad = song.channel("Chord pad", "PAD", peak_db=-12.0, duck=0.65, reverb=0.35, space="hall", chorus=0.3, highpass=170.0, midi_channel=2)
    piano = song.channel("Piano", "CHORDS", peak_db=-11.0, duck=0.3, reverb=0.25, space="plate", highpass=150.0, midi_channel=3)
    arp = song.channel("Arp", "MOTIF", peak_db=-14.0, duck=0.35, reverb=0.25, delay=0.35, delay_feedback=0.5, highpass=250.0, midi_channel=4)
    fx = song.channel("Transitions", "FX", peak_db=-10.0, reverb=0.25, space="hall")
    fills = song.channel("Fills", "DRUMS", peak_db=-12.0, reverb=0.2, space="hall", midi_channel=9)

    song.pattern(kick, drums.kick, "kick", "X...X...X...X...", arrange.GM_KICK, respect_cut=True, tune=49.0, decay_sec=0.27, punch=1.0, drive=1.7)
    song.pattern(clap, drums.clap, "clap", "....X.......X...", arrange.GM_CLAP, variants=3, tail_sec=0.17)
    song.pattern(hats, drums.hat, "hats", "x.g.x.g.x.g.x.gg", arrange.GM_CLOSED_HAT, jitter=0.001, variants=4, decay_sec=0.03)
    song.pattern(hats, drums.open_hat, "openhat", "..x...x...x...x.", arrange.GM_OPEN_HAT, vel=0.8, variants=2, decay_sec=0.18)
    song.pattern(ride, drums.ride, "ride", "x.o.x.o.x.o.x.o.", arrange.GM_RIDE, variants=2, pan=0.3, decay_sec=0.3)
    song.pattern(shaker, drums.shaker, "shaker", "gogxgogxgogxgogx", arrange.GM_SHAKER, jitter=0.002, variants=4, pan=-0.3)
    for part, level in (("herd", 1.0), ("herdlight", 0.55)):
        for bar in song.bars_with(part):
            for step, hit_level in ((2, 0.8), (3, 0.6), (6, 0.8), (7, 0.6), (10, 0.8), (11, 0.6), (14, 0.9), (15, 0.7)):
                tune = 62.0 if step % 4 == 2 else 78.0
                pan = -0.35 if step % 4 == 2 else 0.35
                song.hit(herd, drums.tom, bar, step, level * hit_level, arrange.GM_LOW_TOM, pan, jitter=0.002, tune=tune, decay_sec=0.16)

    for bar in song.bars_with("bass"):
        chord = chord_at(song, bar)
        closing_bar = song.local(bar) % CHORD_BARS == CHORD_BARS - 1
        for index, step in enumerate(GALLOP_STEPS):
            pitch = chord["root"] + (12 if closing_bar and step == 15 else 0)
            song.play(bass, synths.bass_analog, bar, step, pitch, 0.85, 0.95 if index % 2 else 0.75, respect_cut=True,
                      cutoff=300.0, env_octaves=2.4, decay_sec=0.1, sub=0.65)

    for bar, count, chord_index in arrange.chord_runs(song, "pad", lambda bar: (song.local(bar) // CHORD_BARS) % len(PROGRESSION)):
        song.chord(pad, synths.supersaw_pad, bar, 0, PROGRESSION[chord_index]["pad"], count * 16, 0.8, ring=0.5,
                   attack=0.08, release=0.7, cutoff=5200.0, detune_cents=18.0)
    pad.automate_cutoff([(0, 450.0), (16, 2200.0), (32, 2600.0), (44, 3500.0), (48, 9000.0), (64, 7000.0), (66, 1200.0),
                         (80, 10000.0), (112, 9000.0), (128, 500.0)])

    for bar in song.bars_with("piano"):
        tones = chord_at(song, bar)["piano"]
        for step, length, vel in PIANO_HITS:
            song.chord(piano, synths.house_piano, bar, step, tones, length, vel, ring=0.25)

    for bar in song.bars_with("arp"):
        tones = chord_at(song, bar)["pad"]
        for step in range(16):
            pitch = tones[ARP_ORDER[step]] + 12
            song.play(arp, synths.saw_stab, bar, step, pitch, 0.9, ARP_ACCENTS[step], pan=0.5 if step % 2 else -0.5,
                      cutoff=900.0, env_octaves=3.2, decay_sec=0.07, sustain=0.0, voices=2)
    arp.automate_cutoff([(0, 700.0), (16, 2500.0), (32, 3000.0), (48, 8000.0), (64, 9000.0), (66, 1500.0), (80, 9000.0),
                         (112, 9000.0), (128, 800.0)])

    arrange.transitions(song, fx, roll_channel=fills, roll_voice=drums.snare, roll_gain=0.7)
    for section in song.sections[2:]:
        arrange.tom_fill(song, fills, section.start, steps=8, tunes=(120.0, 100.0, 82.0, 66.0), gain=0.9)
    return song
