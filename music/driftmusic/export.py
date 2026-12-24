import math
import shutil
import subprocess
from pathlib import Path

import numpy as np
import soundfile

from . import dsp, midi
from .dsp import SR

PREMASTER_PEAK_DB = -6.0
MASTER_TARGET_LUFS = -12.0
MASTER_CEILING_DB = -1.0
SEAM_PAD_SEC = 2.0
LOUDNESS_BLOCK_SEC = 0.4
LOUDNESS_HOP_SEC = 0.1
ABSOLUTE_GATE_LUFS = -70.0
RELATIVE_GATE_LU = -10.0
OGG_QUALITY = "4"
HOP_SAMPLES = int(LOUDNESS_HOP_SEC * SR)
WINDOW_SAMPLES = HOP_SAMPLES * 200
HOPS_PER_BLOCK = int(round(LOUDNESS_BLOCK_SEC / LOUDNESS_HOP_SEC))


def _block_loudness(mean_square):
    return -0.691 + 10.0 * np.log10(np.maximum(mean_square, 1e-12))


def _k_weighted(audio):
    return dsp.highpass(dsp.shelf(audio, 1681.97, 4.0, "high"), 38.0)


def _hop_energies(weighted):
    whole_hops = weighted.shape[0] // HOP_SAMPLES
    squared = weighted[: whole_hops * HOP_SAMPLES].astype(np.float64) ** 2
    return squared.reshape(whole_hops, HOP_SAMPLES, 2).mean(axis=1).sum(axis=1)


def _lufs_from_hops(hop_energy):
    if hop_energy.size < HOPS_PER_BLOCK:
        return ABSOLUTE_GATE_LUFS
    running = np.concatenate([[0.0], np.cumsum(hop_energy)])
    energy = (running[HOPS_PER_BLOCK:] - running[:-HOPS_PER_BLOCK]) / HOPS_PER_BLOCK
    loud_enough = energy[_block_loudness(energy) > ABSOLUTE_GATE_LUFS]
    if loud_enough.size == 0:
        return ABSOLUTE_GATE_LUFS
    relative_gate = _block_loudness(loud_enough.mean()) + RELATIVE_GATE_LU
    return float(_block_loudness(loud_enough[_block_loudness(loud_enough) > relative_gate].mean()))


def _windows(total):
    return [(start, min(total, start + WINDOW_SAMPLES)) for start in range(0, total, WINDOW_SAMPLES)]


def _circular(source, start, end):
    return np.take(source, np.arange(start, end) % source.shape[0], axis=0)


def _wav_writer(path):
    return soundfile.SoundFile(str(path), "w", SR, 2, "PCM_24")


def _write_scaled(raw_path, wav_path, total, gain):
    source = np.memmap(raw_path, np.float32, "r", shape=(total, 2))
    peak = 0.0
    with _wav_writer(wav_path) as writer:
        for start, end in _windows(total):
            block = source[start:end] * gain
            peak = max(peak, float(np.max(np.abs(block))))
            writer.write(block)
    del source
    return 20.0 * math.log10(peak + 1e-9)


def _build_loop(mix_path, loop_path, song, gain):
    mix = np.memmap(mix_path, np.float32, "r", shape=(song.total_samples, 2))
    loop = np.memmap(loop_path, np.float32, "w+", shape=(song.loop_samples, 2))
    for start, end in _windows(song.loop_samples):
        loop[start:end] = mix[start:end] * gain
    tail = song.total_samples - song.loop_samples
    loop[:tail] += mix[song.loop_samples:] * gain
    loop.flush()
    del mix
    return loop


def _glue(loop, glued_path):
    pad = dsp.samples(SEAM_PAD_SEC)
    glued = np.memmap(glued_path, np.float32, "w+", shape=loop.shape)
    for start, end in _windows(loop.shape[0]):
        context = _circular(loop, start - pad, end + pad)
        glued[start:end] = dsp.compress(dsp.highpass(context, 28.0), -15.0, 2.0, 0.03, 0.2)[pad:-pad]
    glued.flush()
    return glued


def _limited_windows(glued, gain):
    pad = dsp.samples(SEAM_PAD_SEC)
    for start, end in _windows(glued.shape[0]):
        limited = dsp.limit(_circular(glued, start - pad, end + pad) * np.float32(gain), MASTER_CEILING_DB)
        yield limited, pad


def _loudness_at(glued, gain):
    hops = [_hop_energies(_k_weighted(limited)[pad:-pad]) for limited, pad in _limited_windows(glued, gain)]
    return _lufs_from_hops(np.concatenate(hops))


def master_loop(loop, glued_path, wav_path):
    glued = _glue(loop, glued_path)
    gain = 1.0
    for _ in range(4):
        gain *= dsp.db(MASTER_TARGET_LUFS - _loudness_at(glued, gain))
    with _wav_writer(wav_path) as writer:
        for limited, pad in _limited_windows(glued, gain):
            writer.write(limited[pad:-pad])
    loudness = _loudness_at(glued, gain)
    del glued
    return loudness


def _encode_ogg(wav_path, ogg_path):
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav_path), "-c:a", "libvorbis",
                    "-q:a", OGG_QUALITY, str(ogg_path)], check=True)


def write_song_midi(song, path):
    def ticks(time_sec):
        return int(round(time_sec / song.beat_sec * midi.PPQ))

    tracks = []
    for channel in song.channels:
        if not channel.notes:
            continue
        events = [(ticks(start), max(1, ticks(length)), pitch, round(min(1.0, vel) * 127)) for start, length, pitch, vel in channel.notes]
        tracks.append((channel.name, channel.midi_channel, events))
    markers = [(ticks(section.start * song.bar_sec), section.name) for section in song.sections]
    midi.write_midi(path, song.bpm, f"{song.title} ({song.bpm} BPM, {song.key})", tracks, markers)


def render_song(song, out_dir, preview_dir, midi_dir, index):
    track_dir = Path(out_dir) / f"{index:02d}_{song.slug}"
    stems_dir = track_dir / "stems"
    scratch_dir = track_dir / ".scratch"
    stems_dir.mkdir(parents=True, exist_ok=True)
    scratch_dir.mkdir(exist_ok=True)
    stems = song.stem_names()
    mix_path = scratch_dir / "mix.f32"
    raw_files = {stem: open(scratch_dir / f"{stem}.f32", "wb") for stem in stems}
    mix_peak = 0.0
    with open(mix_path, "wb") as mix_file:
        for start, end in _windows(song.total_samples):
            mix = np.zeros((end - start, 2), np.float32)
            for stem in stems:
                audio = song.render_stem(stem, start, end)
                audio.tofile(raw_files[stem])
                mix += audio
            mix_peak = max(mix_peak, float(np.max(np.abs(mix))))
            mix.tofile(mix_file)
    for raw_file in raw_files.values():
        raw_file.close()
    common_gain = np.float32(dsp.db(PREMASTER_PEAK_DB) / (mix_peak + 1e-9))
    stem_levels = {stem: _write_scaled(scratch_dir / f"{stem}.f32", stems_dir / f"{song.slug}_{stem}.wav",
                                       song.total_samples, common_gain) for stem in stems}
    _write_scaled(mix_path, track_dir / f"{song.slug}_premaster.wav", song.total_samples, common_gain)
    loop = _build_loop(mix_path, scratch_dir / "loop.f32", song, common_gain)
    master_path = track_dir / f"{song.slug}_loop_master.wav"
    loudness = master_loop(loop, scratch_dir / "glued.f32", master_path)
    del loop
    shutil.rmtree(scratch_dir)
    Path(preview_dir).mkdir(parents=True, exist_ok=True)
    _encode_ogg(master_path, Path(preview_dir) / f"{index:02d}_{song.slug}.ogg")
    Path(midi_dir).mkdir(parents=True, exist_ok=True)
    midi_path = Path(midi_dir) / f"{index:02d}_{song.slug}.mid"
    write_song_midi(song, midi_path)
    shutil.copy(midi_path, track_dir / midi_path.name)
    return {
        "index": index,
        "slug": song.slug,
        "title": song.title,
        "biome": song.biome,
        "bpm": song.bpm,
        "key": song.key,
        "camelot": song.camelot,
        "bars": song.bars,
        "seconds": song.bars * song.bar_sec,
        "swing": song.swing,
        "mood": song.mood,
        "sections": [(section.name, section.start + 1, section.bars) for section in song.sections],
        "stems": stems,
        "stem_peaks_db": stem_levels,
        "master_lufs": loudness,
        "midi_parts": [channel.name for channel in song.channels if channel.notes],
    }
