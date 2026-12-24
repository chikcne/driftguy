import math

import numpy as np
from numba import njit

from . import dsp
from .dsp import SR, TWO_PI


def _cents(freq, cents):
    return freq * 2.0 ** (cents / 1200.0)


def _spread(voice_count):
    if voice_count == 1:
        return [0.0]
    return [(2.0 * index / (voice_count - 1) - 1.0) for index in range(voice_count)]


def _unison(freq, duration_sec, voice_count, detune_cents, wave="saw", seed=0, width=0.5):
    generator = np.random.default_rng(seed + int(freq * 10))
    stereo = np.zeros((dsp.samples(duration_sec), 2), np.float32)
    for position in _spread(voice_count):
        tuned = _cents(freq, position * detune_cents)
        start_phase = generator.uniform()
        voice = dsp.saw(tuned, duration_sec, start_phase) if wave == "saw" else dsp.pulse(tuned, duration_sec, width, start_phase)
        stereo += dsp.to_stereo(voice, position * 0.8)
    return stereo / math.sqrt(voice_count)


def bass_sub(freq, duration_sec, vel=1.0, harmonics=0.3, drive=1.4, attack=0.006, release=0.05):
    t = dsp.time_axis(duration_sec)
    tone = np.sin(TWO_PI * freq * t) + harmonics * np.sin(2 * TWO_PI * freq * t) + 0.4 * harmonics * np.sin(3 * TWO_PI * freq * t)
    shape = dsp.envelope(duration_sec, attack, 0.3, 0.85, release)
    return dsp.saturate((tone * shape).astype(np.float32) * 0.9, drive) * np.float32(vel)


def bass_analog(freq, duration_sec, vel=1.0, wave="saw", cutoff=260.0, env_octaves=3.0, decay_sec=0.16, q=1.3,
                sub=0.6, drive=1.6, release=0.04, sustain=0.75):
    t = dsp.time_axis(duration_sec)
    source = dsp.saw(freq, duration_sec) if wave == "saw" else dsp.pulse(freq, duration_sec, 0.42)
    sweep = cutoff * 2.0 ** (env_octaves * (0.45 + 0.55 * vel) * np.exp(-t / decay_sec))
    voiced = dsp.svf(source, sweep, q, "low", poles=4) + sub * np.sin(TWO_PI * freq * t).astype(np.float32)
    shape = dsp.envelope(duration_sec, 0.003, 0.25, sustain, release)
    return dsp.normalise(dsp.saturate(voiced * shape, drive), 1.0) * np.float32(vel)


def bass_fm(freq, duration_sec, vel=1.0, ratio=1.0, index=2.6, index_decay=0.08, drive=1.3, release=0.035, body=0.35):
    t = dsp.time_axis(duration_sec)
    modulation = (index * vel * np.exp(-t / index_decay) + body) * np.sin(TWO_PI * freq * ratio * t)
    tone = np.sin(TWO_PI * freq * t + modulation) + 0.35 * np.sin(TWO_PI * freq * t)
    shape = dsp.envelope(duration_sec, 0.002, 0.2, 0.7, release)
    return dsp.normalise(dsp.saturate((tone * shape).astype(np.float32), drive)) * np.float32(vel)


def bass_reese(freq, duration_sec, vel=1.0, cutoff=320.0, detune_cents=14.0, drive=2.0, release=0.06):
    t = dsp.time_axis(duration_sec)
    source = dsp.saw(_cents(freq, -detune_cents), duration_sec, 0.1) + dsp.saw(_cents(freq, detune_cents), duration_sec, 0.6)
    wobble = cutoff * (1.0 + 0.35 * np.sin(TWO_PI * 0.4 * t))
    voiced = dsp.svf(source * 0.5, wobble, 1.1, "low", poles=4) + 0.7 * np.sin(TWO_PI * freq * t).astype(np.float32)
    shape = dsp.envelope(duration_sec, 0.01, 0.3, 0.9, release)
    return dsp.normalise(dsp.saturate(voiced * shape, drive)) * np.float32(vel)


@njit(cache=True, fastmath=True)
def _mono_controls(count, starts, ends, log_pitches, accents, slides, glide_coeff, attack_coeff, release_coeff,
                   env_decay, accent_env_decay):
    log_freq = np.empty(count, np.float64)
    amp = np.empty(count, np.float32)
    filter_env = np.empty(count, np.float32)
    accent_env = np.empty(count, np.float32)
    event = 0
    events = starts.shape[0]
    current = log_pitches[0] if events > 0 else 5.0
    target = current
    gate_end = 0
    level = 0.0
    env = 0.0
    accent = 0.0
    env_rate = env_decay
    for i in range(count):
        while event < events and starts[event] <= i:
            target = log_pitches[event]
            if slides[event] == 0:
                current = target
                env = 1.0
                accent = accents[event]
                env_rate = accent_env_decay if accents[event] > 0.5 else env_decay
            gate_end = ends[event]
            event += 1
        current += glide_coeff * (target - current)
        wanted = 1.0 if i < gate_end else 0.0
        level += (attack_coeff if wanted > level else release_coeff) * (wanted - level)
        env *= env_rate
        accent *= accent_env_decay
        log_freq[i] = current
        amp[i] = level
        filter_env[i] = env
        accent_env[i] = accent
    return log_freq, amp, filter_env, accent_env


def acid_line(events, total_sec, cutoff, resonance=0.78, env_octaves=2.6, decay_sec=0.22, accent_decay_sec=0.09,
              glide_sec=0.055, drive=2.2, wave="saw"):
    count = dsp.samples(total_sec)
    ordered = sorted(events, key=lambda event: event[0])
    starts = np.array([int(event[0] * SR) for event in ordered], np.int64)
    ends = np.array([int(event[1] * SR) for event in ordered], np.int64)
    log_pitches = np.array([math.log2(event[2]) for event in ordered], np.float64)
    accents = np.array([1.0 if event[3] else 0.0 for event in ordered], np.float32)
    slides = np.array([1 if event[4] else 0 for event in ordered], np.int64)

    def coefficient(time_constant):
        return 1.0 - math.exp(-1.0 / (time_constant * SR))

    log_freq, amp, filter_env, accent_env = _mono_controls(
        count, starts, ends, log_pitches, accents, slides, coefficient(glide_sec), coefficient(0.003),
        coefficient(0.012), math.exp(-1.0 / (decay_sec * SR)), math.exp(-1.0 / (accent_decay_sec * SR)))
    freq = 2.0 ** log_freq
    source = dsp._saw_kernel(freq, 0.0) if wave == "saw" else dsp.pulse(freq, total_sec, 0.5)
    sweep = dsp.as_curve(cutoff, count) * 2.0 ** (env_octaves * filter_env * (1.0 + 0.45 * accent_env))
    squelch = dsp.as_curve(resonance, count) * (1.0 + 0.12 * accent_env)
    voiced = dsp.ladder(source * 0.7, sweep, np.minimum(squelch, 0.97), 1.2)
    voiced = voiced * amp * (1.0 + 0.5 * accent_env)
    return dsp.saturate(dsp.highpass(voiced, 45.0), drive) * np.float32(0.6)


def saw_stab(freq, duration_sec, vel=1.0, cutoff=700.0, env_octaves=3.2, decay_sec=0.13, q=1.1, detune_cents=9.0,
             voices=3, release=0.08, sustain=0.35, wave="saw"):
    t = dsp.time_axis(duration_sec)
    source = _unison(freq, duration_sec, voices, detune_cents, wave)
    sweep = cutoff * 2.0 ** (env_octaves * (0.5 + 0.5 * vel) * np.exp(-t / decay_sec))
    voiced = dsp.svf(source, sweep, q, "low", poles=4)
    shape = dsp.envelope(duration_sec, 0.002, decay_sec * 1.8, sustain, release)
    return voiced * shape[:, None] * np.float32(vel)


def supersaw_pad(freq, duration_sec, vel=1.0, attack=0.5, release=0.9, cutoff=2200.0, detune_cents=16.0, voices=7,
                 movement=0.25, q=0.8):
    t = dsp.time_axis(duration_sec)
    source = _unison(freq, duration_sec, voices, detune_cents)
    sweep = cutoff * (1.0 + movement * np.sin(TWO_PI * 0.11 * t + freq))
    voiced = dsp.svf(source, sweep, q, "low", poles=4)
    shape = dsp.envelope(duration_sec, attack, 1.0, 0.85, release, gate_sec=max(attack, duration_sec - release))
    return voiced * shape[:, None] * np.float32(vel)


def strings(freq, duration_sec, vel=1.0, attack=0.12, release=0.35, cutoff=3200.0):
    t = dsp.time_axis(duration_sec)
    vibrato = 1.0 + 0.004 * np.sin(TWO_PI * 5.2 * t) * np.minimum(t / 0.4, 1.0)
    stereo = np.zeros((t.shape[0], 2), np.float32)
    for position, cents in ((-0.7, -11.0), (0.0, 0.0), (0.7, 12.0)):
        stereo += dsp.to_stereo(dsp.saw(_cents(freq, cents) * vibrato, duration_sec, 0.3 + position * 0.2), position)
    voiced = dsp.svf(stereo / 1.7, cutoff, 0.7, "low", poles=2)
    shape = dsp.envelope(duration_sec, attack, 0.8, 0.9, release, gate_sec=max(attack, duration_sec - release))
    return voiced * shape[:, None] * np.float32(vel)


def rhodes(freq, duration_sec, vel=1.0, bark=1.0, sustain_sec=1.6, release=0.12):
    t = dsp.time_axis(duration_sec)
    index = bark * (1.9 * vel * np.exp(-t / 0.22) + 0.35 * vel)
    tone = np.sin(TWO_PI * freq * t + index * np.sin(TWO_PI * freq * t))
    tine = 0.22 * vel * np.sin(TWO_PI * freq * 14.0 * t + 0.6 * np.sin(TWO_PI * freq * t)) * np.exp(-t / 0.045)
    shape = np.minimum(t / 0.002, 1.0) * np.exp(-t / sustain_sec)
    gate = dsp.envelope(duration_sec, 0.001, 1.0, 1.0, release)
    return ((tone + tine) * shape * gate).astype(np.float32) * np.float32(0.8 * vel)


def organ(freq, duration_sec, vel=1.0, drawbars=(1.0, 0.9, 0.55, 0.3), click=0.35, drive=1.4, release=0.03):
    t = dsp.time_axis(duration_sec)
    tone = sum(level * np.sin(TWO_PI * freq * harmonic * t) for harmonic, level in zip((1.0, 2.0, 3.0, 4.0), drawbars))
    key_click = click * np.sin(TWO_PI * freq * 6.0 * t) * np.exp(-t / 0.006)
    shape = dsp.envelope(duration_sec, 0.002, 0.15, 0.8, release)
    return dsp.normalise(dsp.saturate(((tone + key_click) * shape).astype(np.float32) * 0.5, drive)) * np.float32(vel)


def house_piano(freq, duration_sec, vel=1.0, brightness=1.0, release=0.1):
    t = dsp.time_axis(duration_sec)
    stiffness = 0.00035
    tone = np.zeros_like(t)
    for partial in range(1, 15):
        partial_freq = freq * partial * math.sqrt(1.0 + stiffness * partial * partial)
        if partial_freq > 0.4 * SR:
            break
        level = (1.0 / partial ** (1.25 - 0.35 * vel * brightness)) * (1.0 + 0.5 * math.sin(partial * 1.7))
        life = 1.9 / (1.0 + 0.32 * partial)
        tone += level * np.sin(TWO_PI * partial_freq * t + partial) * np.exp(-t / life)
    hammer = dsp.bandpass(dsp.noise(duration_sec, int(freq)), 900.0, 5000.0) * np.exp(-t / 0.006) * 0.25 * vel
    gate = dsp.envelope(duration_sec, 0.0015, 1.0, 1.0, release)
    return dsp.normalise(((tone + hammer) * gate).astype(np.float32)) * np.float32(vel)


def marimba(freq, duration_sec, vel=1.0, release=0.05):
    t = dsp.time_axis(duration_sec)
    tone = np.sin(TWO_PI * freq * t) * np.exp(-t / 0.32)
    tone += 0.32 * vel * np.sin(TWO_PI * freq * 3.98 * t) * np.exp(-t / 0.07)
    tone += 0.12 * vel * np.sin(TWO_PI * freq * 9.6 * t) * np.exp(-t / 0.02)
    mallet = dsp.bandpass(dsp.noise(duration_sec, 3), 700.0, 3500.0) * np.exp(-t / 0.004) * 0.18
    gate = dsp.envelope(duration_sec, 0.001, 1.0, 1.0, release)
    return ((tone + mallet) * gate).astype(np.float32) * np.float32(0.9 * vel)


def kalimba(freq, duration_sec, vel=1.0, release=0.08):
    t = dsp.time_axis(duration_sec)
    tone = np.sin(TWO_PI * freq * t) * np.exp(-t / 0.55)
    tone += 0.25 * np.sin(TWO_PI * freq * 5.42 * t) * np.exp(-t / 0.05) + 0.1 * np.sin(TWO_PI * freq * 2.0 * t) * np.exp(-t / 0.3)
    thumb = dsp.bandpass(dsp.noise(duration_sec, 4), 1500.0, 6000.0) * np.exp(-t / 0.003) * 0.15
    gate = dsp.envelope(duration_sec, 0.001, 1.0, 1.0, release)
    return ((tone + thumb) * gate).astype(np.float32) * np.float32(0.9 * vel)


def bell(freq, duration_sec, vel=1.0, ratio=3.5, index=2.2, ring_sec=0.9):
    t = dsp.time_axis(duration_sec)
    tone = np.sin(TWO_PI * freq * t + index * vel * np.exp(-t / (ring_sec * 0.5)) * np.sin(TWO_PI * freq * ratio * t))
    shape = np.minimum(t / 0.001, 1.0) * np.exp(-t / ring_sec)
    return dsp.fade_edges((tone * shape).astype(np.float32), 0.0005, 0.02) * np.float32(0.8 * vel)


def oud(freq, duration_sec, vel=1.0):
    string = dsp.plucked_string(freq, duration_sec, brightness=0.32 + 0.25 * vel, sustain_sec=0.9, pick=0.25 + 0.5 * vel, seed=int(freq))
    doubled = dsp.plucked_string(_cents(freq, 7.0), duration_sec, brightness=0.3 + 0.25 * vel, sustain_sec=0.8, pick=0.3, seed=int(freq) + 1)
    body = dsp.peak_eq(dsp.highpass(string + 0.6 * doubled, 90.0), 240.0, 4.0, 1.2)
    return dsp.normalise(dsp.fade_edges(body, 0.0005, 0.03)) * np.float32(vel)


def funk_guitar(freq, duration_sec, vel=1.0):
    string = dsp.plucked_string(freq, duration_sec, brightness=0.55 + 0.3 * vel, sustain_sec=0.35, pick=0.8, seed=int(freq) + 9)
    voiced = dsp.peak_eq(dsp.highpass(string, 180.0), 1800.0, 5.0, 1.0)
    return dsp.normalise(dsp.fade_edges(voiced, 0.0005, 0.02)) * np.float32(vel)


def brass_drone(freq, duration_sec, vel=1.0, attack=1.2, release=1.5, cutoff=700.0):
    t = dsp.time_axis(duration_sec)
    source = _unison(freq, duration_sec, 5, 22.0)
    swell = cutoff * (1.0 + 1.6 * np.minimum(t / max(duration_sec * 0.6, 0.1), 1.0))
    voiced = dsp.saturate(dsp.svf(source, swell, 1.6, "low", poles=4), 2.0)
    shape = dsp.envelope(duration_sec, attack, 1.0, 0.9, release, gate_sec=max(attack, duration_sec - release))
    return voiced * shape[:, None] * np.float32(vel)


def dub_chord(freq, duration_sec, vel=1.0, cutoff=900.0, q=2.2, decay_sec=0.09):
    t = dsp.time_axis(duration_sec)
    source = dsp.saw(freq, duration_sec, 0.2) * 0.6 + dsp.pulse(_cents(freq, 6.0), duration_sec, 0.35, 0.5) * 0.4
    sweep = cutoff * 2.0 ** (1.6 * np.exp(-t / decay_sec))
    voiced = dsp.svf(source, sweep, q, "low", poles=2)
    shape = dsp.envelope(duration_sec, 0.002, decay_sec * 2.0, 0.25, 0.07)
    return (voiced * shape).astype(np.float32) * np.float32(vel)
