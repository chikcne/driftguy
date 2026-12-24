from . import drums, dsp

GM_KICK = 36
GM_RIM = 37
GM_SNARE = 38
GM_CLAP = 39
GM_CLOSED_HAT = 42
GM_LOW_TOM = 45
GM_OPEN_HAT = 46
GM_MID_TOM = 47
GM_CRASH = 49
GM_HIGH_TOM = 50
GM_RIDE = 51
GM_TAMBOURINE = 54
GM_COWBELL = 56
GM_HIGH_BONGO = 60
GM_LOW_BONGO = 61
GM_MUTE_CONGA = 62
GM_OPEN_CONGA = 63
GM_LOW_CONGA = 64
GM_SHAKER = 70
GM_WOODBLOCK = 76


def transitions(song, fx, crash_gain=0.5, riser_gain=0.5, impact_gain=0.7, roll_channel=None, roll_voice=drums.snare,
                roll_gain=0.7, roll_params=None, riser_voice=drums.riser):
    """Place the section-boundary effects named in the song layout.

    Section tokens: ^crash, ^impact and ^down fire on the section's first beat; riser:N, rev:N and roll:N
    fill the last N bars of the section.
    """
    for section in song.sections:
        if "crash" in section.accents:
            song.hit(fx, drums.crash, section.start, 0, crash_gain, GM_CRASH, seed=section.start % 3)
        if "impact" in section.accents:
            song.hit(fx, drums.impact, section.start, 0, impact_gain)
        if "down" in section.accents:
            song.hit(fx, drums.downlifter, section.start, 0, riser_gain * 0.8, duration_sec=round(2 * song.bar_sec, 3))
        riser_bars = section.options.get("riser")
        if riser_bars:
            length = round(riser_bars * song.bar_sec, 3)
            song.hit(fx, riser_voice, section.end - riser_bars, 0, riser_gain, duration_sec=length)
        reverse_bars = section.options.get("rev")
        if reverse_bars:
            length = round(reverse_bars * song.bar_sec, 3)
            song.hit(fx, drums.reverse_cymbal, section.end - reverse_bars, 0, crash_gain, duration_sec=length)
        roll_bars = section.options.get("roll")
        if roll_bars and roll_channel is not None:
            snare_roll(song, roll_channel, section.end, roll_bars, roll_voice, roll_gain, roll_params or {})


def snare_roll(song, channel, end_bar, bars, voice, gain, params):
    total_steps = int(bars * 16)
    for index in range(total_steps):
        progress = index / total_steps
        final_bar = index >= total_steps - 16
        if not final_bar and index % 2:
            continue
        absolute_step = end_bar * 16 - total_steps + index
        level = gain * (0.3 + 0.7 * progress ** 1.5)
        song.hit(channel, voice, absolute_step // 16, absolute_step % 16, level, GM_SNARE, jitter=0.0008, **params)
        if final_bar and index >= total_steps - 4:
            song.hit(channel, voice, absolute_step // 16, absolute_step % 16 + 0.5, level * 0.85, GM_SNARE, **params)


def tom_fill(song, channel, end_bar, steps=8, tunes=(150.0, 120.0, 95.0, 75.0), gain=0.8, pan_width=0.5):
    for index in range(steps):
        absolute_step = end_bar * 16 - steps + index
        tune = tunes[min(len(tunes) - 1, index * len(tunes) // steps)]
        pan = pan_width * (2.0 * index / max(1, steps - 1) - 1.0)
        level = gain * (0.6 + 0.4 * index / steps)
        song.hit(channel, drums.tom, absolute_step // 16, absolute_step % 16, level, GM_LOW_TOM, pan, tune=tune)


def chord_runs(song, part, chord_for_bar):
    """Yield (first_bar, bar_count, chord) for each stretch of bars where the part plays one unchanged chord."""
    run_start, run_chord, previous = None, None, None
    for bar in song.bars_with(part):
        chord = chord_for_bar(bar)
        contiguous = previous is not None and bar == previous + 1 and song.section_at(bar) is song.section_at(previous)
        if run_start is not None and not (contiguous and chord == run_chord):
            yield run_start, previous - run_start + 1, run_chord
            run_start = None
        if run_start is None:
            run_start, run_chord = bar, chord
        previous = bar
    if run_start is not None:
        yield run_start, previous - run_start + 1, run_chord


def bed(song, channel, voice, part, gain=1.0, tile_bars=8, overlap_sec=1.0, **params):
    """Lay a continuous texture under every bar that names the part, tiled from one short crossfaded render."""
    tile_sec = round(tile_bars * song.bar_sec + overlap_sec, 3)
    tile = dsp.fade_edges(song.voiced(voice, tile_sec, **params), overlap_sec, overlap_sec)
    active = set(song.bars_with(part))
    for first in range(0, song.bars, tile_bars):
        if any(bar in active for bar in range(first, first + tile_bars)):
            channel.add(song.time(first), tile, gain)
