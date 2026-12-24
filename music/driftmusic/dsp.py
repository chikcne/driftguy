import math

import numpy as np
from numba import njit
from scipy import signal

SR = 44100
NYQUIST_GUARD = 0.45 * SR
TWO_PI = 2.0 * math.pi


def samples(duration_sec):
    return max(1, int(round(duration_sec * SR)))


def time_axis(duration_sec):
    return np.arange(samples(duration_sec), dtype=np.float64) / SR


def db(value_db):
    return 10.0 ** (value_db / 20.0)


def as_curve(value, length):
    if np.isscalar(value):
        return np.full(length, value, dtype=np.float64)
    curve = np.asarray(value, dtype=np.float64)
    if curve.shape[0] == length:
        return curve
    positions = np.linspace(0.0, curve.shape[0] - 1.0, length)
    return np.interp(positions, np.arange(curve.shape[0]), curve)


@njit(cache=True, fastmath=True)
def _saw_kernel(freq, phase):
    count = freq.shape[0]
    out = np.empty(count, np.float32)
    for i in range(count):
        step = freq[i] / SR
        value = 2.0 * phase - 1.0
        if phase < step:
            x = phase / step
            value -= x + x - x * x - 1.0
        elif phase > 1.0 - step:
            x = (phase - 1.0) / step
            value -= x * x + x + x + 1.0
        out[i] = value
        phase += step
        if phase >= 1.0:
            phase -= 1.0
    return out


def saw(freq, duration_sec, phase=0.0):
    return _saw_kernel(as_curve(freq, samples(duration_sec)), phase % 1.0)


def pulse(freq, duration_sec, width=0.5, phase=0.0):
    curve = as_curve(freq, samples(duration_sec))
    rising = _saw_kernel(curve, phase % 1.0)
    falling = _saw_kernel(curve, (phase + width) % 1.0)
    return (rising - falling + np.float32(2.0 * width - 1.0)).astype(np.float32)


def sine(freq, duration_sec, phase=0.0):
    curve = as_curve(freq, samples(duration_sec))
    angle = TWO_PI * (np.cumsum(curve) / SR + phase)
    return np.sin(angle).astype(np.float32)


def noise(duration_sec, seed=0):
    generator = np.random.default_rng(seed)
    return generator.standard_normal(samples(duration_sec)).astype(np.float32)


@njit(cache=True, fastmath=True)
def _svf_kernel(x, cutoff, q, mode):
    count = x.shape[0]
    out = np.empty(count, np.float32)
    ic1 = 0.0
    ic2 = 0.0
    damping = 1.0 / q
    for i in range(count):
        fc = cutoff[i]
        if fc > NYQUIST_GUARD:
            fc = NYQUIST_GUARD
        if fc < 10.0:
            fc = 10.0
        g = math.tan(math.pi * fc / SR)
        a1 = 1.0 / (1.0 + g * (g + damping))
        a2 = g * a1
        a3 = g * a2
        v3 = x[i] - ic2
        v1 = a1 * ic1 + a2 * v3
        v2 = ic2 + a2 * ic1 + a3 * v3
        ic1 = 2.0 * v1 - ic1
        ic2 = 2.0 * v2 - ic2
        if mode == 0:
            out[i] = v2
        elif mode == 1:
            out[i] = v1
        else:
            out[i] = x[i] - damping * v1 - v2
    return out


SVF_MODES = {"low": 0, "band": 1, "high": 2}


def svf(x, cutoff, q=0.707, mode="low", poles=2):
    if x.ndim == 2:
        return np.stack([svf(x[:, c], cutoff, q, mode, poles) for c in range(x.shape[1])], axis=1)
    curve = as_curve(cutoff, x.shape[0])
    out = x.astype(np.float32)
    for _ in range(max(1, poles // 2)):
        out = _svf_kernel(out, curve, q, SVF_MODES[mode])
    return out


@njit(cache=True, fastmath=True)
def _ladder_kernel(x, cutoff, resonance, drive):
    count = x.shape[0]
    out = np.empty(count, np.float32)
    y1 = 0.0
    y2 = 0.0
    y3 = 0.0
    y4 = 0.0
    for i in range(count):
        fc = cutoff[i]
        if fc > 16000.0:
            fc = 16000.0
        g = 1.0 - math.exp(-math.pi * fc / SR)
        feedback = 4.0 * resonance[i]
        pushed = x[i] * drive
        for _ in range(2):
            u = math.tanh(pushed - feedback * y4)
            y1 += g * (u - y1)
            y2 += g * (math.tanh(y1) - y2)
            y3 += g * (y2 - y3)
            y4 += g * (y3 - y4)
        out[i] = y4 * (1.0 + 0.6 * feedback)
    return out


def ladder(x, cutoff, resonance=0.5, drive=1.0):
    length = x.shape[0]
    return _ladder_kernel(x.astype(np.float32), as_curve(cutoff, length), as_curve(resonance, length), drive)


@njit(cache=True, fastmath=True)
def _string_kernel(excitation, delay_samples, brightness, feedback, count):
    line_length = int(delay_samples) + 4
    line = np.zeros(line_length, np.float32)
    out = np.empty(count, np.float32)
    lowpassed = 0.0
    write = 0
    loop_delay = delay_samples - (1.0 - brightness) / brightness
    if loop_delay < 2.0:
        loop_delay = 2.0
    whole = int(loop_delay)
    fraction = loop_delay - whole
    for i in range(count):
        newer = (write - whole) % line_length
        older = (write - whole - 1) % line_length
        delayed = line[newer] * (1.0 - fraction) + line[older] * fraction
        lowpassed += brightness * (delayed - lowpassed)
        value = feedback * lowpassed
        if i < excitation.shape[0]:
            value += excitation[i]
        line[write] = value
        out[i] = value
        write = (write + 1) % line_length
    return out


def plucked_string(freq, duration_sec, brightness=0.5, sustain_sec=1.2, pick=0.3, seed=0):
    count = samples(duration_sec)
    period = SR / freq
    burst = np.random.default_rng(seed).uniform(-1.0, 1.0, int(period) + 1).astype(np.float32)
    burst = one_pole_lowpass(burst, 1500.0 + 9000.0 * pick)
    feedback = 10.0 ** (-3.0 / max(1.0, sustain_sec * freq))
    out = _string_kernel(burst, period, float(np.clip(brightness, 0.05, 0.99)), feedback, count)
    return out / (np.max(np.abs(out)) + 1e-9)


def one_pole_lowpass(x, cutoff):
    coefficient = 1.0 - math.exp(-TWO_PI * cutoff / SR)
    return signal.lfilter([coefficient], [1.0, coefficient - 1.0], x).astype(np.float32)


def butter(x, kind, cutoff, order=2):
    edges = np.clip(np.atleast_1d(cutoff).astype(np.float64), 15.0, NYQUIST_GUARD)
    sos = signal.butter(order, edges if edges.size > 1 else edges[0], btype=kind, fs=SR, output="sos")
    return signal.sosfilt(sos, x, axis=0).astype(np.float32)


def highpass(x, cutoff, order=2):
    return butter(x, "highpass", cutoff, order)


def lowpass(x, cutoff, order=2):
    return butter(x, "lowpass", cutoff, order)


def bandpass(x, low, high, order=2):
    return butter(x, "bandpass", [low, high], order)


def shelf(x, cutoff, gain_db, kind="high"):
    amplitude = 10.0 ** (gain_db / 40.0)
    omega = TWO_PI * cutoff / SR
    cos_w = math.cos(omega)
    alpha = math.sin(omega) / 2.0 * math.sqrt(2.0)
    root = 2.0 * math.sqrt(amplitude) * alpha
    sign = 1.0 if kind == "high" else -1.0
    b0 = amplitude * ((amplitude + 1) + sign * (amplitude - 1) * cos_w + root)
    b1 = -sign * 2 * amplitude * ((amplitude - 1) + sign * (amplitude + 1) * cos_w)
    b2 = amplitude * ((amplitude + 1) + sign * (amplitude - 1) * cos_w - root)
    a0 = (amplitude + 1) - sign * (amplitude - 1) * cos_w + root
    a1 = sign * 2 * ((amplitude - 1) - sign * (amplitude + 1) * cos_w)
    a2 = (amplitude + 1) - sign * (amplitude - 1) * cos_w - root
    return signal.lfilter([b0 / a0, b1 / a0, b2 / a0], [1.0, a1 / a0, a2 / a0], x, axis=0).astype(np.float32)


def peak_eq(x, center, gain_db, q=1.0):
    amplitude = 10.0 ** (gain_db / 40.0)
    omega = TWO_PI * center / SR
    alpha = math.sin(omega) / (2.0 * q)
    b = [1 + alpha * amplitude, -2 * math.cos(omega), 1 - alpha * amplitude]
    a = [1 + alpha / amplitude, -2 * math.cos(omega), 1 - alpha / amplitude]
    return signal.lfilter(np.array(b) / a[0], np.array(a) / a[0], x, axis=0).astype(np.float32)


def saturate(x, drive=1.0):
    if drive <= 0.0:
        return x
    return (np.tanh(x * drive) / math.tanh(drive)).astype(np.float32)


def decay(duration_sec, time_constant, curve=1.0):
    t = time_axis(duration_sec)
    return np.exp(-((t / time_constant) ** curve)).astype(np.float32)


def envelope(duration_sec, attack=0.003, decay_sec=0.2, sustain=0.6, release=0.08, gate_sec=None):
    count = samples(duration_sec)
    gate = samples(gate_sec if gate_sec is not None else max(duration_sec - release, attack))
    gate = min(gate, count)
    t = np.arange(count, dtype=np.float64) / SR
    rising = np.minimum(t / max(attack, 1e-5), 1.0)
    falling = sustain + (1.0 - sustain) * np.exp(-np.maximum(t - attack, 0.0) / max(decay_sec, 1e-4) * 3.0)
    shape = rising * falling
    if gate < count:
        level_at_release = shape[gate - 1] if gate > 0 else 0.0
        tail = np.exp(-(t[gate:] - t[gate]) / max(release, 1e-4) * 4.0)
        shape[gate:] = level_at_release * tail
    return shape.astype(np.float32)


def fade_edges(x, fade_in=0.001, fade_out=0.006):
    out = x.astype(np.float32, copy=True)
    count_in = min(samples(fade_in), out.shape[0] // 2)
    count_out = min(samples(fade_out), out.shape[0] // 2)
    ramp_in = np.linspace(0.0, 1.0, count_in, dtype=np.float32)
    ramp_out = np.linspace(1.0, 0.0, count_out, dtype=np.float32)
    if out.ndim == 2:
        ramp_in = ramp_in[:, None]
        ramp_out = ramp_out[:, None]
    out[:count_in] *= ramp_in
    out[-count_out:] *= ramp_out
    return out


def normalise(x, peak=1.0):
    return (x * (peak / (np.max(np.abs(x)) + 1e-9))).astype(np.float32)


def to_stereo(x, pan=0.0):
    if x.ndim == 2:
        return x
    angle = (pan + 1.0) * math.pi / 4.0
    return np.stack([x * math.cos(angle), x * math.sin(angle)], axis=1).astype(np.float32) * np.float32(math.sqrt(2.0))


def widen(x, width):
    mid = (x[:, 0] + x[:, 1]) * 0.5
    side = (x[:, 0] - x[:, 1]) * 0.5 * width
    return np.stack([mid + side, mid - side], axis=1).astype(np.float32)


def chorus(x, rate_hz=0.6, depth_ms=2.5, base_ms=11.0, mix=0.5, clock_offset=0):
    stereo = to_stereo(x)
    count = stereo.shape[0]
    index = np.arange(count, dtype=np.float64)
    clock = (index + clock_offset) / SR
    out = np.empty_like(stereo)
    for channel, phase in enumerate((0.0, 0.31)):
        lfo = np.sin(TWO_PI * (rate_hz * clock + phase))
        slower = np.sin(TWO_PI * (rate_hz * 0.37 * clock + phase * 2.0))
        delay = (base_ms + depth_ms * (0.7 * lfo + 0.3 * slower)) * SR / 1000.0
        wet = np.interp(index - delay, index, stereo[:, channel], left=0.0)
        out[:, channel] = (1.0 - mix) * stereo[:, channel] + mix * wet
    return out.astype(np.float32)


_IR_CACHE = {}

IR_BANDS = ((30.0, 250.0, 1.1), (250.0, 1000.0, 1.0), (1000.0, 3500.0, 0.8), (3500.0, 8000.0, 0.5), (8000.0, 16000.0, 0.28))


def reverb_ir(rt60=1.8, predelay=0.012, damping=1.0, seed=11):
    key = (round(rt60, 3), round(predelay, 4), round(damping, 3), seed)
    if key in _IR_CACHE:
        return _IR_CACHE[key]
    count = samples(rt60 * 1.25)
    generator = np.random.default_rng(seed)
    white = generator.standard_normal((count, 2)).astype(np.float32)
    t = np.arange(count, dtype=np.float64)[:, None] / SR
    late = np.zeros((count, 2), np.float32)
    for low, high, band_scale in IR_BANDS:
        band_rt = rt60 * (band_scale ** damping if high > 1000.0 else band_scale)
        late += bandpass(white, low, high) * np.exp(-6.91 * t / band_rt).astype(np.float32)
    late *= (1.0 - np.exp(-t / 0.012)).astype(np.float32)
    early = np.zeros((count, 2), np.float32)
    for tap in range(10):
        position = samples(generator.uniform(0.004, 0.055))
        level = generator.uniform(0.35, 0.9) * (0.85 ** tap) * generator.choice([-1.0, 1.0])
        early[min(position, count - 1), generator.integers(0, 2)] += level
    late /= math.sqrt(float(np.sum(late.astype(np.float64) ** 2)) / 2.0)
    early /= math.sqrt(float(np.sum(early.astype(np.float64) ** 2)) / 2.0)
    impulse = np.concatenate([np.zeros((samples(predelay), 2), np.float32), late + 0.35 * early])
    _IR_CACHE[key] = impulse.astype(np.float32)
    return _IR_CACHE[key]


def convolve_reverb(x, impulse):
    length = x.shape[0]
    wet = np.empty((length, 2), np.float32)
    for channel in range(2):
        wet[:, channel] = signal.oaconvolve(x[:, channel], impulse[:, channel])[:length]
    return wet


def feedback_delay(x, delay_sec, feedback=0.5, ping_pong=True, low=250.0, high=4500.0, floor_db=-54.0):
    length = x.shape[0]
    offset = samples(delay_sec)
    out = np.zeros((length, 2), np.float32)
    echo = np.repeat(x.mean(axis=1, keepdims=True), 2, axis=1) if ping_pong else x.copy()
    gain = 1.0
    repeat = 1
    while gain > db(floor_db) and repeat * offset < length:
        echo = bandpass(echo, low, high, order=1)
        gain *= feedback if repeat > 1 else 1.0
        start = repeat * offset
        segment = echo[: length - start] * np.float32(gain)
        if ping_pong:
            near, far = (0.92, 0.25) if repeat % 2 else (0.25, 0.92)
            out[start:, 0] += segment[:, 0] * np.float32(near)
            out[start:, 1] += segment[:, 1] * np.float32(far)
        else:
            out[start:] += segment
        repeat += 1
    return out


def duck_curve(length, kick_times, depth, release_sec, attack_sec=0.006, hold_sec=0.025, lookahead_sec=0.004):
    """Gain curve for a window of `length` samples; kick times are seconds from the window start and may be negative."""
    attack = samples(attack_sec)
    hold = samples(hold_sec)
    release = samples(release_sec)
    ramp = np.linspace(0.0, 1.0, release, dtype=np.float32)
    shape = np.concatenate([
        np.linspace(0.0, 1.0, attack, dtype=np.float32),
        np.ones(hold, np.float32),
        1.0 - ramp * ramp * (3.0 - 2.0 * ramp),
    ])
    reduction = np.zeros(length, np.float32)
    for time_sec in kick_times:
        start = int(round((time_sec - lookahead_sec) * SR))
        skipped = max(0, -start)
        start = max(0, start)
        end = min(length, start + shape.shape[0] - skipped)
        if end > start:
            np.maximum(reduction[start:end], shape[skipped: skipped + end - start], out=reduction[start:end])
    return (1.0 - depth * reduction).astype(np.float32)


@njit(cache=True, fastmath=True)
def _compressor_kernel(x, threshold, ratio, attack_coeff, release_coeff, makeup):
    count = x.shape[0]
    out = np.empty_like(x)
    level = 0.0
    for i in range(count):
        peak = max(abs(x[i, 0]), abs(x[i, 1]))
        coeff = attack_coeff if peak > level else release_coeff
        level += coeff * (peak - level)
        gain = 1.0
        if level > threshold:
            gain = (threshold * (level / threshold) ** (1.0 / ratio)) / level
        out[i, 0] = x[i, 0] * gain * makeup
        out[i, 1] = x[i, 1] * gain * makeup
    return out


def compress(x, threshold_db=-12.0, ratio=2.0, attack_sec=0.02, release_sec=0.18, makeup_db=0.0):
    attack_coeff = 1.0 - math.exp(-1.0 / (attack_sec * SR))
    release_coeff = 1.0 - math.exp(-1.0 / (release_sec * SR))
    return _compressor_kernel(x.astype(np.float32), db(threshold_db), ratio, attack_coeff, release_coeff, db(makeup_db))


@njit(cache=True, fastmath=True)
def _limiter_kernel(x, ceiling, lookahead, release_coeff):
    count = x.shape[0]
    out = np.empty_like(x)
    gain = 1.0
    for i in range(count):
        ahead = i + lookahead
        if ahead >= count:
            ahead = count - 1
        peak = max(abs(x[ahead, 0]), abs(x[ahead, 1]))
        wanted = 1.0
        if peak > ceiling:
            wanted = ceiling / peak
        if wanted < gain:
            gain += (wanted - gain) * 0.25
        else:
            gain += (wanted - gain) * release_coeff
        left = x[i, 0] * gain
        right = x[i, 1] * gain
        if left > ceiling:
            left = ceiling
        elif left < -ceiling:
            left = -ceiling
        if right > ceiling:
            right = ceiling
        elif right < -ceiling:
            right = -ceiling
        out[i, 0] = left
        out[i, 1] = right
    return out


def limit(x, ceiling_db=-1.0, release_sec=0.12):
    release_coeff = 1.0 - math.exp(-1.0 / (release_sec * SR))
    return _limiter_kernel(x.astype(np.float32), db(ceiling_db), samples(0.0015), release_coeff)
