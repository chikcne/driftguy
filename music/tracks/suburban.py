from driftmusic import arrange, drums, synths
from driftmusic.song import Song
from driftmusic.theory import note, notes

LAYOUT = [
    ("intro", 16, "chords kick ^down"),
    ("groove", 16, "chords kick bass hats clap openhat ^crash"),
    ("main A", 16, "chords kick bass hats clap openhat tamb guitar ^crash riser:2 cut:2"),
    ("break", 8, "chords strings jingle riser:4 roll:2"),
    ("main B", 32, "chords kick bass hats clap openhat tamb guitar strings ^crash ^impact"),
    ("filter down", 8, "chords kick hats bass rev:2 cut:1"),
    ("main C", 16, "chords kick bass hats clap openhat tamb guitar strings jingle ^crash ^impact"),
    ("outro", 16, "chords kick hats clap rev:2"),
]

PROGRESSION = [
    dict(root=34, stab=notes("A3 D4 F4"), guitar=notes("D5 F5"), strings=notes("A4 F5")),
    dict(root=33, stab=notes("G3 C4 E4"), guitar=notes("C5 E5"), strings=notes("G4 E5")),
    dict(root=31, stab=notes("F3 A3 Bb3 D4"), guitar=notes("Bb4 D5"), strings=notes("F4 D5")),
    dict(root=36, stab=notes("G3 Bb3 D4 F4"), guitar=notes("Bb4 E5"), strings=notes("G4 E5")),
]
STAB_HITS = [((0, 2, 0.95), (3, 1.5, 0.7), (6, 2, 0.85), (10, 1.5, 0.75), (13, 1, 0.6)),
             ((0, 2, 0.95), (3, 1.5, 0.7), (6, 1.5, 0.8), (9, 1.5, 0.65), (12, 1.5, 0.85), (14, 1.5, 0.7))]
BASS_LINE = ((0, 1.5, 0, 0.95), (2, 1, 12, 0.7), (3, 1, 0, 0.6), (6, 1, 12, 0.8), (8, 1.5, 0, 0.9), (10, 1, 12, 0.7),
             (11, 1, 0, 0.6), (13, 1, 7, 0.65), (14, 1, 12, 0.8), (15, 1, 7, 0.65))
GUITAR_ROW = "..x.x..x..x.x.x."
JINGLE = ((0, "D6"), (4, "A5"), (8, "Bb5"), (12, "F5"))
JINGLE_EVERY_BARS = 4


def chord_at(song, bar):
    return PROGRESSION[song.local(bar) % len(PROGRESSION)]


def build():
    song = Song("suburban", "Take the Car", "Suburban zone and the Highway", 124, "D minor", "7A", LAYOUT, swing=0.1, seed=44,
                mood="French filter house: a sun-bleached disco loop opening up on the highway, pumping hard against the kick.")

    kick = song.channel("Kick", "KICK", peak_db=-8.0, is_kick=True, midi_channel=9)
    clap = song.channel("Clap", "DRUMS", peak_db=-11.0, reverb=0.18, midi_channel=9)
    hats = song.channel("Hats", "DRUMS", peak_db=-15.0, midi_channel=9, reverb=0.04, space="room")
    tamb = song.channel("Tambourine", "PERC", peak_db=-18.0, midi_channel=9, reverb=0.06, space="room")
    bass = song.channel("Bass", "BASS", peak_db=-10.5, duck=0.5, midi_channel=1)
    chords = song.channel("Disco chords", "CHORDS", peak_db=-11.0, duck=0.7, duck_release=0.75, reverb=0.16, chorus=0.3, highpass=140.0, drive=1.2, midi_channel=2)
    strings = song.channel("Strings", "PAD", peak_db=-15.0, duck=0.5, reverb=0.35, space="hall", highpass=300.0, midi_channel=3)
    guitar = song.channel("Guitar", "MOTIF", peak_db=-15.0, duck=0.2, reverb=0.12, space="room", delay=0.12, highpass=250.0, midi_channel=4)
    jingle = song.channel("Van jingle", "MOTIF", peak_db=-16.0, reverb=0.35, delay=0.35, delay_steps=4.0, delay_feedback=0.5, midi_channel=5)
    fx = song.channel("Transitions", "FX", peak_db=-10.0, reverb=0.25, space="hall")
    fills = song.channel("Fills", "DRUMS", peak_db=-12.0, reverb=0.15, midi_channel=9)

    song.pattern(kick, drums.kick, "kick", "X...X...X...X...", arrange.GM_KICK, respect_cut=True, tune=49.0, decay_sec=0.25, punch=1.1, click=0.6, drive=1.8)
    song.pattern(clap, drums.clap, "clap", "....X.......X...", arrange.GM_CLAP, variants=3, tail_sec=0.14)
    song.pattern(clap, drums.snare, "clap", "....x.......x...", arrange.GM_SNARE, vel=0.5, tune=200.0, noise_decay=0.1)
    song.pattern(hats, drums.hat, "hats", "xg.gxg.gxg.gxg.g", arrange.GM_CLOSED_HAT, jitter=0.001, variants=4, decay_sec=0.03)
    song.pattern(hats, drums.open_hat, "openhat", "..X...X...X...X.", arrange.GM_OPEN_HAT, variants=2, decay_sec=0.2)
    song.pattern(hats, drums.hat, "kick", "..x...x...x...x.", arrange.GM_CLOSED_HAT, vel=0.6, variants=4, decay_sec=0.04)
    song.pattern(tamb, drums.tambourine, "tamb", "g.xgg.xgg.xgg.xg", arrange.GM_TAMBOURINE, jitter=0.0015, variants=3, pan=0.3)

    for bar in song.bars_with("bass"):
        root = chord_at(song, bar)["root"]
        for step, length, offset, vel in BASS_LINE:
            song.play(bass, synths.bass_analog, bar, step, root + offset, length * 0.85, vel, respect_cut=True,
                      wave="square", cutoff=320.0, env_octaves=2.6, decay_sec=0.11, sub=0.5, drive=1.8)

    for bar in song.bars_with("chords"):
        tones = chord_at(song, bar)["stab"]
        for step, length, vel in STAB_HITS[song.local(bar) % 2]:
            song.chord(chords, synths.house_piano, bar, step, tones, length, vel, ring=0.1, brightness=1.2)
            song.chord(chords, synths.saw_stab, bar, step, [tone + 12 for tone in tones], length, vel * 0.7,
                       cutoff=2200.0, env_octaves=1.5, decay_sec=0.2, sustain=0.6, detune_cents=14.0)
    chords.automate_cutoff([(0, 220.0), (8, 420.0), (14, 1100.0), (16, 12000.0), (46, 12000.0), (48, 1500.0), (54, 5000.0),
                            (56, 12000.0), (88, 12000.0), (89, 2500.0), (95, 350.0), (96, 12000.0), (112, 12000.0),
                            (126, 600.0), (128, 250.0)], q=1.7)

    for bar in song.bars_with("strings"):
        low, high = chord_at(song, bar)["strings"]
        song.play(strings, synths.strings, bar, 0, high, 16, 0.8, ring=0.3)
        song.play(strings, synths.strings, bar, 0, low, 16, 0.55, ring=0.3)

    for bar in song.bars_with("guitar"):
        tones = chord_at(song, bar)["guitar"]
        for step in [index for index, char in enumerate(GUITAR_ROW) if char == "x"]:
            song.chord(guitar, synths.funk_guitar, bar, step, tones, 0.8, 0.8 if step % 4 == 2 else 0.6, pan=0.45, ring=0.1)

    for bar in song.bars_with("jingle"):
        if song.local(bar) % JINGLE_EVERY_BARS == JINGLE_EVERY_BARS - 1:
            for step, name in JINGLE:
                song.play(jingle, synths.bell, bar, step, note(name), 3, 0.8, ring=0.8, ratio=2.0, index=1.2, ring_sec=0.5)

    arrange.transitions(song, fx, roll_channel=fills, roll_voice=drums.snare, roll_gain=0.75, roll_params=dict(tune=200.0))
    for section in song.sections[1:]:
        arrange.tom_fill(song, fills, section.start, steps=4, tunes=(140.0, 115.0, 95.0, 80.0), gain=0.8)
    return song
