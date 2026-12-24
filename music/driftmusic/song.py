import math
from dataclasses import dataclass

import numpy as np

from . import dsp
from .dsp import SR
from .midi import DRUM_CHANNEL
from .theory import hz

TAIL_SEC = 8.0
PRE_ROLL_SEC = 8.0
STEPS_PER_BAR = 16
STEM_ORDER = ("KICK", "DRUMS", "PERC", "BASS", "CHORDS", "PAD", "MOTIF", "FX")
PATTERN_LEVELS = {"X": 1.0, "x": 0.8, "o": 0.6, "g": 0.35}
SECTION_ACCENT_PREFIX = "^"
SPACES = {
    "room": dict(rt60=0.45, predelay=0.004, damping=1.2, seed=21),
    "plate": dict(rt60=1.5, predelay=0.014, damping=1.0, seed=22),
    "hall": dict(rt60=3.0, predelay=0.028, damping=1.0, seed=23),
    "cavern": dict(rt60=5.5, predelay=0.045, damping=0.7, seed=24),
}


@dataclass(frozen=True)
class Section:
    name: str
    start: int
    bars: int
    parts: frozenset
    options: dict
    accents: frozenset

    @property
    def end(self):
        return self.start + self.bars


def _parse_sections(layout):
    sections = []
    start = 0
    for name, bars, tokens in layout:
        parts, options, accents = set(), {}, set()
        for token in tokens.split():
            if token.startswith(SECTION_ACCENT_PREFIX):
                accents.add(token[1:])
            elif ":" in token:
                option, amount = token.split(":")
                options[option] = float(amount)
            else:
                parts.add(token)
        sections.append(Section(name, start, bars, frozenset(parts), options, frozenset(accents)))
        start += bars
    return sections


def pattern_steps(row):
    compact = row.replace(" ", "").replace("|", "")
    scale = STEPS_PER_BAR / len(compact)
    return [(index * scale, PATTERN_LEVELS[char]) for index, char in enumerate(compact) if char in PATTERN_LEVELS]


class Channel:
    def __init__(self, song, name, stem, peak_db=None, gain_db=0.0, duck=0.0, duck_release=0.62, reverb=0.0, space="plate",
                 reverb_highpass=220.0, delay=0.0, delay_steps=3.0, delay_feedback=0.45, delay_band=(300.0, 4500.0),
                 highpass=None, lowpass=None, drive=0.0, width=1.0, chorus=0.0, high_shelf_db=0.0, is_kick=False,
                 midi_channel=0):
        self.song = song
        self.name = name
        self.stem = stem
        self.peak_db = peak_db
        self.gain_db = gain_db
        self._levelling_gain = None
        self.duck = duck
        self.duck_release = duck_release
        self.reverb = reverb
        self.space = space
        self.reverb_highpass = reverb_highpass
        self.delay = delay
        self.delay_steps = delay_steps
        self.delay_feedback = delay_feedback
        self.delay_band = delay_band
        self.highpass = highpass
        self.lowpass = lowpass
        self.drive = drive
        self.width = width
        self.chorus = chorus
        self.high_shelf_db = high_shelf_db
        self.is_kick = is_kick
        self.midi_channel = midi_channel
        self.hits = []
        self.notes = []
        self.cutoff_points = None
        self.cutoff_q = 0.9
        self.level_points = None

    def add(self, time_sec, audio, gain=1.0, pan=0.0):
        self.hits.append((max(0, int(round(time_sec * SR))), audio, float(gain), float(pan)))

    def log(self, time_sec, duration_sec, pitch, vel):
        self.notes.append((time_sec, duration_sec, pitch, vel))

    def automate_cutoff(self, points, q=0.9):
        self.cutoff_points = points
        self.cutoff_q = q

    def automate_level(self, points):
        self.level_points = points

    def _materialise(self, first, end):
        overlapping = [hit for hit in self.hits if hit[0] < end and hit[0] + hit[1].shape[0] > first]
        if not overlapping:
            return None
        buffer = np.zeros((end - first, 2), np.float32)
        for start, audio, gain, pan in overlapping:
            skipped = max(0, first - start)
            begin = max(start, first) - first
            finish = min(start + audio.shape[0], end) - first
            piece = audio[skipped: skipped + finish - begin]
            if audio.ndim == 1:
                angle = (pan + 1.0) * math.pi / 4.0
                buffer[begin:finish, 0] += piece * np.float32(gain * math.cos(angle) * math.sqrt(2.0))
                buffer[begin:finish, 1] += piece * np.float32(gain * math.sin(angle) * math.sqrt(2.0))
            else:
                buffer[begin:finish, 0] += piece[:, 0] * np.float32(gain * min(1.0, 1.0 - pan))
                buffer[begin:finish, 1] += piece[:, 1] * np.float32(gain * min(1.0, 1.0 + pan))
        return buffer

    def levelling_gain(self):
        """Gain that brings the channel's unprocessed peak to `peak_db`, measured once over the whole song."""
        if self._levelling_gain is None:
            self._levelling_gain = 1.0
            if self.peak_db is not None:
                window = dsp.samples(20.0)
                pieces = (self._materialise(first, min(self.song.total_samples, first + window))
                          for first in range(0, self.song.total_samples, window))
                loudest = max((float(np.max(np.abs(piece))) for piece in pieces if piece is not None), default=0.0)
                self._levelling_gain = dsp.db(self.peak_db) / (loudest + 1e-9)
        return self._levelling_gain

    def render(self, start, end):
        """Processed stereo audio for samples [start, end), or None when the channel is silent there.

        Effects are run over a pre-roll before `start` so that filter state and echo and reverb tails
        from earlier notes are already in place.
        """
        song = self.song
        first = max(0, start - dsp.samples(PRE_ROLL_SEC))
        signal = self._materialise(first, end)
        if signal is None:
            return None
        signal *= np.float32(self.levelling_gain())
        if self.cutoff_points:
            sweep = song.curve(self.cutoff_points, first, end, exponential=True)
            signal = dsp.svf(signal, sweep, self.cutoff_q, "low", poles=4)
        if self.highpass:
            signal = dsp.highpass(signal, self.highpass)
        if self.lowpass:
            signal = dsp.lowpass(signal, self.lowpass)
        if self.high_shelf_db:
            signal = dsp.shelf(signal, 6000.0, self.high_shelf_db)
        if self.drive:
            signal = dsp.saturate(signal, self.drive)
        if self.chorus:
            signal = dsp.chorus(signal, mix=self.chorus, clock_offset=first)
        if self.level_points:
            signal *= song.curve(self.level_points, first, end).astype(np.float32)[:, None]
        wet = None
        if self.delay:
            wet = dsp.feedback_delay(signal, self.delay_steps * song.step_sec, self.delay_feedback, True,
                                     self.delay_band[0], self.delay_band[1]) * np.float32(self.delay)
        if self.reverb:
            send = signal if wet is None else signal + 0.6 * wet
            tail = dsp.convolve_reverb(dsp.highpass(send, self.reverb_highpass), dsp.reverb_ir(**SPACES[self.space]))
            tail *= np.float32(self.reverb)
            wet = tail if wet is None else wet + tail
        if wet is not None:
            signal = signal + wet
        if self.duck:
            signal *= song.duck_envelope(self.duck, self.duck_release, first, end)[:, None]
        signal *= np.float32(dsp.db(self.gain_db))
        if self.width != 1.0:
            signal = dsp.widen(signal, self.width)
        return signal[start - first:]


class Song:
    def __init__(self, slug, title, biome, bpm, key, camelot, layout, swing=0.0, seed=1, mood=""):
        self.slug = slug
        self.title = title
        self.biome = biome
        self.bpm = bpm
        self.key = key
        self.camelot = camelot
        self.swing = swing
        self.mood = mood
        self.sections = _parse_sections(layout)
        self.bars = self.sections[-1].end
        self.beat_sec = 60.0 / bpm
        self.step_sec = self.beat_sec / 4.0
        self.bar_sec = self.beat_sec * 4.0
        self.loop_samples = int(round(self.bars * self.bar_sec * SR))
        self.total_samples = self.loop_samples + dsp.samples(TAIL_SEC)
        self.channels = []
        self.kick_times = []
        self.random = np.random.default_rng(seed)
        self._voice_cache = {}

    def channel(self, name, stem, **settings):
        created = Channel(self, name, stem, **settings)
        self.channels.append(created)
        return created

    def time(self, bar, step=0.0):
        swing_offset = self.swing * (1.0 - abs((step % 2.0) - 1.0))
        return (bar * STEPS_PER_BAR + step + swing_offset) * self.step_sec

    def section_at(self, bar):
        for section in self.sections:
            if section.start <= bar < section.end:
                return section
        return self.sections[-1]

    def local(self, bar):
        return bar - self.section_at(bar).start

    def bars_with(self, *parts):
        return [bar for section in self.sections if section.parts.intersection(parts)
                for bar in range(section.start, section.end)]

    def has(self, bar, part):
        return part in self.section_at(bar).parts

    def is_cut(self, bar, step):
        section = self.section_at(bar)
        cut_steps = section.options.get("cut", 0.0) * 4.0
        return cut_steps > 0 and section.end * STEPS_PER_BAR - (bar * STEPS_PER_BAR + step) <= cut_steps

    def voiced(self, voice, *positional, **params):
        key = (voice.__name__, positional, tuple(sorted(params.items())))
        if key not in self._voice_cache:
            self._voice_cache[key] = voice(*positional, **params)
        return self._voice_cache[key]

    def play(self, channel, voice, bar, step, pitch, length, vel=1.0, gain=1.0, pan=0.0, ring=0.0,
             respect_cut=False, **params):
        if respect_cut and self.is_cut(bar, step):
            return
        start = self.time(bar, step)
        duration = round(length * self.step_sec + ring, 4)
        level = round(max(0.05, min(1.0, vel)) * 20.0) / 20.0
        audio = self.voiced(voice, round(hz(pitch), 3), duration, vel=level, **params)
        channel.add(start, audio, gain, pan)
        channel.log(start, length * self.step_sec, pitch, vel)

    def chord(self, channel, voice, bar, step, pitches, length, vel=1.0, strum=0.0, **params):
        for index, pitch in enumerate(pitches):
            self.play(channel, voice, bar, step + index * strum, pitch, length, vel, **params)

    def hit(self, channel, voice, bar, step, vel=1.0, gm=None, pan=0.0, jitter=0.0, respect_cut=False, **params):
        if respect_cut and self.is_cut(bar, step):
            return
        start = self.time(bar, step)
        if jitter:
            start = max(0.0, start + float(self.random.normal(0.0, jitter)))
            vel = vel * float(self.random.uniform(0.92, 1.05))
        channel.add(start, self.voiced(voice, **params), vel, pan)
        if channel.is_kick:
            self.kick_times.append(start)
        if gm is not None and channel.midi_channel == DRUM_CHANNEL:
            channel.log(start, self.step_sec, gm, vel)

    def pattern(self, channel, voice, parts, rows, gm=None, vel=1.0, pan=0.0, jitter=0.0, respect_cut=False,
                variants=0, **params):
        rows = [rows] if isinstance(rows, str) else rows
        part_names = parts.split()
        for bar in self.bars_with(*part_names):
            row = rows[self.local(bar) % len(rows)]
            for step, level in pattern_steps(row):
                extra = dict(seed=int(self.random.integers(0, variants))) if variants else {}
                self.hit(channel, voice, bar, step, vel * level, gm, pan, jitter, respect_cut, **params, **extra)

    def curve(self, points, first=0, end=None, exponential=False):
        end = self.total_samples if end is None else end
        positions = np.arange(first, end, dtype=np.float64) / (self.bar_sec * SR)
        bars = np.array([point[0] for point in points], np.float64)
        values = np.array([point[1] for point in points], np.float64)
        if exponential:
            return np.exp(np.interp(positions, bars, np.log(values)))
        return np.interp(positions, bars, values)

    def duck_envelope(self, depth, release_beats, first, end):
        window_start = first / SR
        nearby = [time_sec - window_start for time_sec in self.kick_times
                  if window_start - 2.0 <= time_sec < end / SR]
        return dsp.duck_curve(end - first, nearby, depth, release_beats * self.beat_sec)

    def stem_names(self):
        used = {channel.stem for channel in self.channels if channel.hits}
        return [stem for stem in STEM_ORDER if stem in used]

    def render_stem(self, stem, start, end):
        total = np.zeros((end - start, 2), np.float32)
        for channel in self.channels:
            if channel.stem == stem:
                audio = channel.render(start, end)
                if audio is not None:
                    total += audio
        return total
