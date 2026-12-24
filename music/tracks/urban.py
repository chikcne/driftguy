from driftmusic import arrange, drums, synths
from driftmusic.song import Song
from driftmusic.theory import note, notes

LAYOUT = [
    ("intro", 8, "kick hats wind"),
    ("lead-in", 8, "kick hats rim bass wind rev:2"),
    ("groove", 16, "kick hats rim bass clap openhat ^crash"),
    ("main A", 16, "kick hats rim bass clap openhat stab perc ^crash riser:4 cut:1"),
    ("main B", 16, "kick hats rim bassturn clap openhat stab perc bells ^crash ^impact"),
    ("break", 16, "wind stab bells pad riser:8 roll:2"),
    ("main C", 32, "kick hats rim bassturn clap openhat stab perc bells ride pad ^crash ^impact"),
    ("outro", 16, "kick hats rim bass wind rev:2"),
]

PHRASE_BARS = 8
HOME_ROOT = note("G1")
AWAY_ROOT = note("Eb1")
HOME_STAB = notes("F3 Bb3 D4")
AWAY_STAB = notes("G3 Bb3 D4")
BASS_STEADY = ((2, 0, 0.9), (5, 0, 0.75), (7, 12, 0.7), (10, 0, 0.9), (13, -2, 0.7), (14, 0, 0.85))
BASS_CLIMB = ((2, 0, 0.9), (5, 0, 0.75), (7, 12, 0.7), (10, 0, 0.9), (12, 3, 0.75), (14, 5, 0.8), (15, 6, 0.8))
BELL_HIGH = note("D5")
BELL_LOW = note("Bb4")


def away_from_home(song, bar):
    return song.has(bar, "bassturn") and song.local(bar) % PHRASE_BARS >= PHRASE_BARS - 2


def build():
    song = Song("urban", "Sector Toll", "Urban zone", 126, "G minor", "6A", LAYOUT, swing=0.16, seed=55,
                mood="Tech house: tight, shuffled and hard-edged between walls, with level-crossing bells for a hook.")

    kick = song.channel("Kick", "KICK", peak_db=-8.0, is_kick=True, midi_channel=9)
    clap = song.channel("Clap", "DRUMS", peak_db=-11.0, reverb=0.14, space="room", midi_channel=9)
    hats = song.channel("Hats", "DRUMS", peak_db=-15.0, midi_channel=9)
    ride = song.channel("Ride", "DRUMS", peak_db=-19.0, midi_channel=9)
    rim = song.channel("Rim", "PERC", peak_db=-14.0, midi_channel=9, reverb=0.12, space="room", delay=0.15)
    perc = song.channel("Low perc", "PERC", peak_db=-14.0, midi_channel=9, reverb=0.15, space="room", duck=0.3, highpass=90.0)
    bass = song.channel("Bass", "BASS", peak_db=-10.0, duck=0.45, drive=1.3, midi_channel=1)
    stab = song.channel("Stab", "CHORDS", peak_db=-12.0, duck=0.35, reverb=0.25, delay=0.45, delay_feedback=0.55, highpass=220.0, midi_channel=2)
    pad = song.channel("Drone", "PAD", peak_db=-16.0, duck=0.5, reverb=0.3, space="hall", highpass=120.0, midi_channel=3)
    bells = song.channel("Crossing bells", "MOTIF", peak_db=-15.0, reverb=0.3, delay=0.25, delay_steps=2.0, highpass=400.0, midi_channel=4)
    wind = song.channel("Canyon wind", "FX", peak_db=-21.0, highpass=200.0)
    fx = song.channel("Transitions", "FX", peak_db=-10.0, reverb=0.25, space="hall")
    fills = song.channel("Fills", "DRUMS", peak_db=-12.0, reverb=0.12, space="room", midi_channel=9)

    song.pattern(kick, drums.kick, "kick", "X...X...X...X...", arrange.GM_KICK, respect_cut=True, tune=49.0, decay_sec=0.2, punch=1.3, click=0.7, drive=2.0)
    song.pattern(clap, drums.clap, "clap", "....X.......X...", arrange.GM_CLAP, variants=3, tail_sec=0.11)
    song.pattern(hats, drums.hat, "hats", "xg.gxg.gxg.gxg.g", arrange.GM_CLOSED_HAT, jitter=0.0008, variants=4, decay_sec=0.025)
    song.pattern(hats, drums.open_hat, "openhat", "..X...X...X...X.", arrange.GM_OPEN_HAT, variants=2, decay_sec=0.13)
    song.pattern(hats, drums.hat, "kick", "..x...x...x...x.", arrange.GM_CLOSED_HAT, vel=0.55, variants=4, decay_sec=0.05)
    song.pattern(ride, drums.ride, "ride", "..x...x...x...x.", arrange.GM_RIDE, variants=2, pan=0.3, decay_sec=0.25)
    song.pattern(rim, drums.rim, "rim", ["....g..x.x..g..x", "...x...x.x....x."], arrange.GM_RIM, jitter=0.001, pan=-0.3)
    song.pattern(perc, drums.tom, "perc", ["...x..x......x..", "...x..x...x..x.x"], arrange.GM_LOW_CONGA, vel=0.9, jitter=0.0015, pan=0.3, tune=150.0, decay_sec=0.09)
    song.pattern(perc, drums.cowbell, "perc", "......g.......x.", arrange.GM_COWBELL, vel=0.5, pan=-0.4, tune=720.0, decay_sec=0.06)

    for bar in song.bars_with("bass", "bassturn"):
        root = AWAY_ROOT + 12 if away_from_home(song, bar) else HOME_ROOT
        climbing = song.has(bar, "bassturn") and song.local(bar) % 2 == 1 and not away_from_home(song, bar)
        for step, offset, vel in (BASS_CLIMB if climbing else BASS_STEADY):
            song.play(bass, synths.bass_fm, bar, step, root + offset, 0.9, vel, respect_cut=True, ratio=1.0, index=3.2, index_decay=0.07)

    for bar in song.bars_with("stab"):
        tones = AWAY_STAB if away_from_home(song, bar) else HOME_STAB
        step = 3 if song.local(bar) % 2 == 0 else 11
        song.chord(stab, synths.organ, bar, step, tones, 1.2, 0.85)
        song.chord(stab, synths.saw_stab, bar, step, tones, 1.2, 0.7, cutoff=1400.0, env_octaves=2.5, decay_sec=0.08, sustain=0.0)
    stab.automate_cutoff([(0, 1200.0), (48, 2500.0), (64, 6000.0), (80, 900.0), (94, 9000.0), (128, 9000.0)], q=1.3)

    for bar, count, away in arrange.chord_runs(song, "pad", lambda bar: away_from_home(song, bar)):
        low = AWAY_ROOT + 24 if away else HOME_ROOT + 12
        song.chord(pad, synths.brass_drone, bar, 0, [low, low + 7], count * 16, 0.7, ring=0.6, attack=1.0, release=1.2, cutoff=500.0)

    for bar in song.bars_with("bells"):
        for beat in range(4):
            pitch = BELL_HIGH if beat % 2 == 0 else BELL_LOW
            song.play(bells, synths.bell, bar, beat * 4 + 2, pitch, 2, 0.7, pan=-0.4 if beat % 2 == 0 else 0.4, ring=0.5,
                      ratio=3.5, index=1.8, ring_sec=0.35)

    arrange.bed(song, wind, drums.wind_bed, "wind", low=350.0, high=2400.0, seed=8, gust_rate=0.14)
    arrange.transitions(song, fx, roll_channel=fills, roll_voice=drums.snare, roll_gain=0.75, roll_params=dict(tune=210.0, noise_decay=0.09))
    for section in song.sections[2:]:
        arrange.tom_fill(song, fills, section.start, steps=4, tunes=(170.0, 150.0, 130.0, 110.0), gain=0.8)
    return song
