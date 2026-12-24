import struct

PPQ = 480
META = 0xFF
META_TEXT_MARKER = 0x06
META_TRACK_NAME = 0x03
META_TEMPO = 0x51
META_TIME_SIGNATURE = 0x58
META_KEY_END = 0x2F
NOTE_ON = 0x90
NOTE_OFF = 0x80
DRUM_CHANNEL = 9


def _variable_length(value):
    chunks = [value & 0x7F]
    value >>= 7
    while value:
        chunks.append((value & 0x7F) | 0x80)
        value >>= 7
    return bytes(reversed(chunks))


def _meta(kind, payload):
    return bytes([META, kind]) + _variable_length(len(payload)) + payload


def _track_chunk(timed_messages):
    body = bytearray()
    previous_tick = 0
    for tick, _, message in sorted(timed_messages, key=lambda item: (item[0], item[1])):
        body += _variable_length(tick - previous_tick) + message
        previous_tick = tick
    body += _variable_length(0) + _meta(META_KEY_END, b"")
    return b"MTrk" + struct.pack(">I", len(body)) + bytes(body)


def _conductor_track(bpm, title, markers):
    microseconds_per_beat = int(round(60_000_000 / bpm))
    messages = [
        (0, 0, _meta(META_TRACK_NAME, title.encode("ascii", "replace"))),
        (0, 1, _meta(META_TEMPO, struct.pack(">I", microseconds_per_beat)[1:])),
        (0, 2, _meta(META_TIME_SIGNATURE, bytes([4, 2, 24, 8]))),
    ]
    for tick, text in markers:
        messages.append((tick, 3, _meta(META_TEXT_MARKER, text.encode("ascii", "replace"))))
    return _track_chunk(messages)


def _note_track(name, channel, note_events):
    messages = [(0, 0, _meta(META_TRACK_NAME, name.encode("ascii", "replace")))]
    for tick, length, pitch, velocity in note_events:
        pitch = max(0, min(127, int(pitch)))
        velocity = max(1, min(127, int(velocity)))
        messages.append((tick, 2, bytes([NOTE_ON | channel, pitch, velocity])))
        messages.append((tick + max(1, length), 1, bytes([NOTE_OFF | channel, pitch, 0])))
    return _track_chunk(messages)


def write_midi(path, bpm, title, tracks, markers):
    """Write a type 1 MIDI file.

    tracks: list of (name, channel, [(tick, length_ticks, pitch, velocity)]).
    markers: list of (tick, text).
    """
    chunks = [_conductor_track(bpm, title, markers)]
    chunks += [_note_track(name, channel, events) for name, channel, events in tracks]
    header = b"MThd" + struct.pack(">IHHH", 6, 1, len(chunks), PPQ)
    with open(path, "wb") as handle:
        handle.write(header + b"".join(chunks))
