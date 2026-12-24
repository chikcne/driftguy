NATURAL_OFFSETS = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
ACCIDENTAL_SHIFT = {"#": 1, "b": -1}
MIDI_C4 = 60


def note(name):
    letter, rest = name[0], name[1:]
    shift = 0
    while rest and rest[0] in ACCIDENTAL_SHIFT:
        shift += ACCIDENTAL_SHIFT[rest[0]]
        rest = rest[1:]
    octave = int(rest)
    return MIDI_C4 + NATURAL_OFFSETS[letter] + shift + 12 * (octave - 4)


def notes(names):
    return [note(name) for name in names.split()]


def hz(midi_pitch):
    return 440.0 * 2.0 ** ((midi_pitch - 69) / 12.0)
