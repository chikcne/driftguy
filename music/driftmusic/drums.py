import numpy as np

from . import dsp
from .dsp import SR, TWO_PI

METAL_PARTIALS = (205.3, 304.4, 369.6, 522.7, 540.0, 800.0)
BAR_MODES = ((1.0, 1.0, 0.5), (2.76, 0.6, 0.32), (5.4, 0.45, 0.2), (8.93, 0.3, 0.11), (13.3, 0.18, 0.06))


def _stereo_noise(duration_sec, seed, correlation=0.35):
    shared = dsp.noise(duration_sec, seed)
    left = dsp.noise(duration_sec, seed + 101)
    right = dsp.noise(duration_sec, seed + 202)
    return np.stack([shared * correlation + left * (1 - correlation), shared * correlation + right * (1 - correlation)], axis=1)


def _metal(duration_sec, scale=1.0, seed=0):
    generator = np.random.default_rng(seed)
    total = np.zeros(dsp.samples(duration_sec), np.float32)
    for partial in METAL_PARTIALS:
        total += dsp.pulse(partial * scale * 2.0, duration_sec, 0.5, generator.uniform())
    return total / len(METAL_PARTIALS)


def kick(tune=50.0, decay_sec=0.28, punch=1.0, click=0.5, drive=1.6, sweep=1.0):
    duration = decay_sec * 2.6 + 0.06
    t = dsp.time_axis(duration)
    freq = tune + tune * 2.4 * sweep * np.exp(-t / 0.03) + 380.0 * punch * np.exp(-t / 0.005)
    body = np.sin(TWO_PI * np.cumsum(freq) / SR)
    amp = (1.0 - np.exp(-t / 0.0005)) * np.exp(-((t / decay_sec) ** 1.4))
    transient = dsp.highpass(dsp.noise(duration, 5), 1200.0) * np.exp(-t / 0.004) * click * 0.6
    shaped = dsp.saturate((body * amp).astype(np.float32), drive) + transient.astype(np.float32)
    return dsp.normalise(dsp.fade_edges(shaped, 0.0003, 0.02))


def clap(tone=1.0, tail_sec=0.15, seed=0):
    duration = 0.04 + tail_sec * 4.0
    t = dsp.time_axis(duration)
    shape = np.zeros_like(t)
    for burst_start in (0.0, 0.0105, 0.0205):
        shape += np.where(t >= burst_start, np.exp(-(t - burst_start) / 0.0055), 0.0) * 0.8
    shape += np.where(t >= 0.03, np.exp(-(t - 0.03) / tail_sec), 0.0)
    raw = _stereo_noise(duration, 40 + seed)
    voiced = dsp.bandpass(raw, 850.0 * tone, 3400.0 * tone) + 0.35 * dsp.bandpass(raw, 2200.0, 8000.0)
    return dsp.normalise(dsp.fade_edges(voiced * shape[:, None].astype(np.float32), 0.0005, 0.02))


def snare(tune=190.0, noise_decay=0.13, body=0.7, seed=0):
    duration = noise_decay * 4.0 + 0.05
    t = dsp.time_axis(duration)
    sweep = 1.0 + 0.5 * np.exp(-t / 0.012)
    tone = np.sin(TWO_PI * np.cumsum(tune * sweep) / SR) + 0.6 * np.sin(TWO_PI * np.cumsum(tune * 1.52 * sweep) / SR)
    tone *= np.exp(-t / 0.07) * body
    rattle = dsp.bandpass(dsp.noise(duration, 60 + seed), 1100.0, 9500.0) * np.exp(-t / noise_decay)
    return dsp.normalise(dsp.fade_edges((tone + rattle).astype(np.float32), 0.0004, 0.015))


def hat(decay_sec=0.04, tone=1.0, seed=0, metal=0.55):
    duration = max(0.05, decay_sec * 5.0)
    t = dsp.time_axis(duration)
    source = metal * dsp.bandpass(_metal(duration, tone, seed), 3000.0, 14000.0) * 3.0
    source = source + (1.0 - metal) * dsp.noise(duration, 70 + seed)
    voiced = dsp.highpass(source, 6800.0 * tone, order=4)
    shape = np.exp(-((t / decay_sec) ** 0.9))
    return dsp.normalise(dsp.fade_edges((voiced * shape).astype(np.float32), 0.0003, 0.01))


def open_hat(decay_sec=0.22, tone=1.0, seed=0):
    return hat(decay_sec, tone, seed, metal=0.65)


def shaker(decay_sec=0.045, tone=1.0, seed=0):
    duration = decay_sec * 5.0 + 0.02
    t = dsp.time_axis(duration)
    shape = np.minimum(t / 0.011, 1.0) ** 2 * np.exp(-np.maximum(t - 0.011, 0.0) / decay_sec)
    voiced = dsp.bandpass(dsp.noise(duration, 80 + seed), 4200.0 * tone, 11000.0)
    return dsp.normalise(dsp.fade_edges((voiced * shape).astype(np.float32), 0.001, 0.01))


def tambourine(decay_sec=0.09, seed=0):
    duration = decay_sec * 5.0
    t = dsp.time_axis(duration)
    jingles = dsp.bandpass(_metal(duration, 2.3, seed + 3), 6000.0, 15000.0) * 4.0
    voiced = dsp.highpass(dsp.noise(duration, 90 + seed), 7000.0) * 0.6 + jingles
    shape = np.minimum(t / 0.004, 1.0) * np.exp(-t / decay_sec)
    return dsp.normalise(dsp.fade_edges((voiced * shape).astype(np.float32), 0.0005, 0.01))


def ride(decay_sec=0.4, seed=0, bell=0.3):
    duration = decay_sec * 4.0
    t = dsp.time_axis(duration)
    wash = dsp.bandpass(_metal(duration, 1.7, seed), 3500.0, 15000.0) * 3.0 + 0.3 * dsp.highpass(dsp.noise(duration, seed + 7), 8000.0)
    ping = sum(np.sin(TWO_PI * partial * t) * np.exp(-t / 0.18) for partial in (2410.0, 3640.0, 5130.0)) * bell
    shape = np.exp(-t / decay_sec)
    return dsp.normalise(dsp.fade_edges((wash * shape + ping).astype(np.float32), 0.0004, 0.03))


def crash(decay_sec=1.4, seed=0):
    duration = decay_sec * 3.5
    t = dsp.time_axis(duration)
    raw = _stereo_noise(duration, 120 + seed, 0.2)
    metal = dsp.bandpass(_metal(duration, 1.35, seed), 2500.0, 15000.0)[:, None] * 2.5
    voiced = dsp.highpass(raw * 0.7 + metal, 3200.0)
    shape = (1.0 - np.exp(-t / 0.002)) * (0.6 * np.exp(-t / decay_sec) + 0.4 * np.exp(-t / (decay_sec * 0.25)))
    return dsp.normalise(dsp.fade_edges(voiced * shape[:, None].astype(np.float32), 0.0005, 0.2))


def reverse_cymbal(duration_sec=2.0, seed=0):
    forward = crash(duration_sec / 2.5, seed)
    count = min(forward.shape[0], dsp.samples(duration_sec))
    swell = forward[:count][::-1].copy()
    swell *= (np.linspace(0.0, 1.0, count, dtype=np.float32) ** 1.5)[:, None]
    return dsp.normalise(dsp.fade_edges(swell, 0.05, 0.004))


def tom(tune=90.0, decay_sec=0.22, seed=0):
    duration = decay_sec * 4.0
    t = dsp.time_axis(duration)
    freq = tune * (1.0 + 0.7 * np.exp(-t / 0.035))
    body = np.sin(TWO_PI * np.cumsum(freq) / SR) * np.exp(-t / decay_sec)
    skin = dsp.bandpass(dsp.noise(duration, 130 + seed), tune * 3.0, tune * 14.0) * np.exp(-t / 0.02) * 0.25
    return dsp.normalise(dsp.fade_edges(dsp.saturate((body + skin).astype(np.float32), 1.3), 0.0005, 0.02))


def conga(tune=220.0, decay_sec=0.16, slap=0.0, seed=0):
    duration = decay_sec * 4.0 + 0.03
    t = dsp.time_axis(duration)
    bend = 1.0 + 0.28 * np.exp(-t / 0.012)
    body = np.sin(TWO_PI * np.cumsum(tune * bend) / SR) * np.exp(-t / decay_sec)
    body += 0.35 * np.sin(TWO_PI * np.cumsum(tune * 1.59 * bend) / SR) * np.exp(-t / (decay_sec * 0.5))
    body += 0.18 * np.sin(TWO_PI * np.cumsum(tune * 2.14 * bend) / SR) * np.exp(-t / (decay_sec * 0.3))
    skin = dsp.bandpass(dsp.noise(duration, 140 + seed), 900.0, 5200.0) * np.exp(-t / 0.008) * (0.3 + 1.4 * slap)
    return dsp.normalise(dsp.fade_edges((body + skin).astype(np.float32), 0.0004, 0.015))


def frame_drum_low(tune=72.0, decay_sec=0.24, seed=0):
    duration = decay_sec * 4.0
    t = dsp.time_axis(duration)
    body = np.sin(TWO_PI * np.cumsum(tune * (1.0 + 0.5 * np.exp(-t / 0.02))) / SR) * np.exp(-t / decay_sec)
    body += 0.3 * np.sin(TWO_PI * tune * 2.3 * t) * np.exp(-t / (decay_sec * 0.35))
    skin = dsp.bandpass(dsp.noise(duration, 150 + seed), 300.0, 2400.0) * np.exp(-t / 0.014) * 0.45
    return dsp.normalise(dsp.fade_edges((body + skin).astype(np.float32), 0.0005, 0.02))


def frame_drum_high(tune=430.0, decay_sec=0.07, seed=0):
    duration = decay_sec * 5.0
    t = dsp.time_axis(duration)
    ring = np.sin(TWO_PI * tune * t) * np.exp(-t / decay_sec) + 0.5 * np.sin(TWO_PI * tune * 1.83 * t) * np.exp(-t / (decay_sec * 0.6))
    snap_noise = dsp.bandpass(dsp.noise(duration, 160 + seed), 2600.0, 7500.0) * np.exp(-t / 0.011) * 1.3
    return dsp.normalise(dsp.fade_edges((ring + snap_noise).astype(np.float32), 0.0003, 0.01))


def rim(tune=1750.0, seed=0):
    duration = 0.09
    t = dsp.time_axis(duration)
    crack = np.sin(TWO_PI * tune * t) * np.exp(-t / 0.011) + 0.6 * np.sin(TWO_PI * 470.0 * t) * np.exp(-t / 0.018)
    tick = dsp.highpass(dsp.noise(duration, 170 + seed), 3000.0) * np.exp(-t / 0.002) * 0.7
    return dsp.normalise(dsp.fade_edges((crack + tick).astype(np.float32), 0.0002, 0.01))


def snap(seed=0):
    duration = 0.16
    t = dsp.time_axis(duration)
    shape = np.exp(-t / 0.004) + 0.5 * np.where(t >= 0.012, np.exp(-(t - 0.012) / 0.03), 0.0)
    voiced = dsp.bandpass(dsp.noise(duration, 180 + seed), 1700.0, 3600.0, order=4)
    return dsp.normalise(dsp.fade_edges((voiced * shape).astype(np.float32), 0.0003, 0.01))


def woodblock(tune=1050.0, seed=0):
    duration = 0.12
    t = dsp.time_axis(duration)
    knock_tone = np.sin(TWO_PI * tune * t) * np.exp(-t / 0.02) + 0.4 * np.sin(TWO_PI * tune * 1.47 * t) * np.exp(-t / 0.012)
    tick = dsp.bandpass(dsp.noise(duration, 190 + seed), 1500.0, 6000.0) * np.exp(-t / 0.0025) * 0.4
    return dsp.normalise(dsp.fade_edges((knock_tone + tick).astype(np.float32), 0.0002, 0.01))


def cowbell(tune=540.0, decay_sec=0.12):
    duration = decay_sec * 4.0
    t = dsp.time_axis(duration)
    source = dsp.pulse(tune, duration) + dsp.pulse(tune * 1.482, duration)
    voiced = dsp.bandpass(source, tune * 1.1, tune * 4.5)
    shape = 0.7 * np.exp(-t / 0.015) + 0.3 * np.exp(-t / decay_sec)
    return dsp.normalise(dsp.fade_edges((voiced * shape).astype(np.float32), 0.0003, 0.02))


def clank(tune=640.0, decay_sec=0.35, seed=0):
    duration = decay_sec * 3.0
    t = dsp.time_axis(duration)
    ring = sum(level * np.sin(TWO_PI * tune * ratio * t) * np.exp(-t / (decay_sec * life)) for ratio, level, life in BAR_MODES)
    strike = dsp.bandpass(dsp.noise(duration, 200 + seed), 1800.0, 9000.0) * np.exp(-t / 0.004) * 0.8
    return dsp.normalise(dsp.fade_edges(dsp.saturate((ring + strike).astype(np.float32), 1.8), 0.0002, 0.03))


def chuff(decay_sec=0.09, tone=1.0, seed=0):
    duration = decay_sec * 4.0 + 0.03
    t = dsp.time_axis(duration)
    shape = np.minimum(t / 0.014, 1.0) * np.exp(-np.maximum(t - 0.014, 0.0) / decay_sec)
    voiced = dsp.bandpass(dsp.noise(duration, 210 + seed), 320.0 * tone, 2600.0 * tone) + 0.3 * dsp.highpass(dsp.noise(duration, 211 + seed), 5000.0)
    return dsp.normalise(dsp.fade_edges((voiced * shape).astype(np.float32), 0.002, 0.02))


def knock(tune=105.0, seed=0):
    duration = 0.45
    t = dsp.time_axis(duration)
    body = np.sin(TWO_PI * np.cumsum(tune * (1.0 + 0.9 * np.exp(-t / 0.01))) / SR) * np.exp(-t / 0.085)
    wood = dsp.bandpass(dsp.noise(duration, 220 + seed), 350.0, 1400.0) * np.exp(-t / 0.012) * 0.7
    return dsp.normalise(dsp.fade_edges((body + wood).astype(np.float32), 0.0003, 0.03))


def impact(tune=42.0, decay_sec=1.1, seed=0):
    duration = decay_sec * 3.0
    t = dsp.time_axis(duration)
    boom = np.sin(TWO_PI * np.cumsum(tune * (1.0 + 1.4 * np.exp(-t / 0.06))) / SR) * np.exp(-t / decay_sec)
    raw = _stereo_noise(duration, 230 + seed, 0.3)
    falling = 9000.0 * np.exp(-t / 0.35) + 220.0
    debris = np.stack([dsp.svf(raw[:, c], falling) for c in range(2)], axis=1) * np.exp(-t / (decay_sec * 0.6))[:, None]
    mixed = dsp.saturate(boom.astype(np.float32), 1.5)[:, None] * 0.9 + debris.astype(np.float32) * 0.55
    return dsp.normalise(dsp.fade_edges(mixed.astype(np.float32), 0.0005, 0.3))


def riser(duration_sec=4.0, low=250.0, high=9000.0, seed=0, resonance=2.5):
    t = dsp.time_axis(duration_sec)
    progress = t / duration_sec
    raw = _stereo_noise(duration_sec, 240 + seed, 0.25)
    sweep = low * (high / low) ** (progress ** 1.3)
    voiced = np.stack([dsp.svf(raw[:, c], sweep, resonance, "band") for c in range(2)], axis=1)
    shape = progress ** 2.2
    return dsp.normalise(dsp.fade_edges(voiced * shape[:, None].astype(np.float32), 0.05, 0.004))


def downlifter(duration_sec=3.0, seed=0):
    t = dsp.time_axis(duration_sec)
    progress = t / duration_sec
    raw = _stereo_noise(duration_sec, 250 + seed, 0.25)
    sweep = 8000.0 * (180.0 / 8000.0) ** (progress ** 0.7)
    voiced = np.stack([dsp.svf(raw[:, c], sweep, 2.0, "band") for c in range(2)], axis=1)
    return dsp.normalise(dsp.fade_edges(voiced * ((1.0 - progress) ** 1.6)[:, None].astype(np.float32), 0.003, 0.3))


def siren_rise(duration_sec=4.0, low=220.0, high=880.0):
    t = dsp.time_axis(duration_sec)
    progress = t / duration_sec
    freq = low * (high / low) ** progress * (1.0 + 0.012 * np.sin(TWO_PI * 5.5 * t))
    tone = dsp.saw(freq, duration_sec) * 0.6 + dsp.pulse(freq * 1.005, duration_sec, 0.3) * 0.4
    voiced = dsp.svf(tone, 900.0 + 3500.0 * progress, 1.4)
    return dsp.normalise(dsp.fade_edges((voiced * progress ** 1.5).astype(np.float32), 0.05, 0.01))


def drip(tune=1500.0, seed=0):
    duration = 0.2
    t = dsp.time_axis(duration)
    freq = tune * (1.0 + 0.55 * (1.0 - np.exp(-t / 0.012)))
    bloop = np.sin(TWO_PI * np.cumsum(freq) / SR) * np.exp(-t / 0.03) * np.minimum(t / 0.002, 1.0)
    return dsp.normalise(dsp.fade_edges(bloop.astype(np.float32), 0.0005, 0.02))


def wind_bed(duration_sec, low=250.0, high=1400.0, seed=0, gust_rate=0.09):
    t = dsp.time_axis(duration_sec)
    raw = _stereo_noise(duration_sec, 260 + seed, 0.15)
    generator = np.random.default_rng(seed)
    whole_cycles = [max(1, round(gust_rate * (k + 1) * 0.61 * duration_sec)) for k in range(4)]
    wander = sum(np.sin(TWO_PI * (cycles * t / duration_sec + generator.uniform())) / (k + 1) for k, cycles in enumerate(whole_cycles))
    wander = (wander - wander.min()) / (np.ptp(wander) + 1e-9)
    center = low * (high / low) ** wander
    voiced = np.stack([dsp.svf(raw[:, c], center, 3.0, "band") for c in range(2)], axis=1)
    swell = 0.45 + 0.55 * wander
    return dsp.normalise(voiced * swell[:, None].astype(np.float32))


def rain_bed(duration_sec, seed=0):
    t = dsp.time_axis(duration_sec)
    raw = _stereo_noise(duration_sec, 270 + seed, 0.1)
    voiced = dsp.lowpass(dsp.highpass(raw, 1800.0), 9500.0)
    flutter = 0.8 + 0.2 * np.sin(TWO_PI * 0.13 * t) * np.sin(TWO_PI * 0.031 * t + 1.0)
    return dsp.normalise(voiced * flutter[:, None].astype(np.float32))


def crackle_bed(duration_sec, density_hz=9.0, seed=0):
    count = dsp.samples(duration_sec)
    generator = np.random.default_rng(300 + seed)
    bed = np.zeros((count, 2), np.float32)
    pops = generator.integers(0, count, int(duration_sec * density_hz))
    bed[pops, generator.integers(0, 2, pops.shape[0])] = generator.uniform(0.2, 1.0, pops.shape[0]) ** 3
    bed = dsp.bandpass(bed, 900.0, 7000.0)
    hiss = dsp.highpass(_stereo_noise(duration_sec, 310 + seed, 0.0), 5000.0) * 0.004
    return dsp.normalise(bed) * 0.9 + hiss.astype(np.float32)


def hum_bed(duration_sec, tune=82.4, seed=0):
    t = dsp.time_axis(duration_sec)
    drone = np.sin(TWO_PI * tune * t) + 0.5 * np.sin(TWO_PI * tune * 1.5 * t + 0.4) + 0.25 * np.sin(TWO_PI * tune * 2.0 * t)
    drone *= 0.8 + 0.2 * np.sin(TWO_PI * 0.07 * t)
    air = dsp.bandpass(_stereo_noise(duration_sec, 320 + seed, 0.2), 180.0, 900.0) * 0.5
    return dsp.normalise(drone[:, None].astype(np.float32) * 0.7 + air)
