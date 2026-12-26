"""Finds biome creatures and hazards whose drawing rolls the game's dice without saying so.

Headless runs skip the drawing of any that does not answer true to
draw_rolls_dice(), so one that rolls dice as it draws would make them play a
different round from the one the player sees. This reads the scripts and
follows every call the drawing makes. A call on something whose type it cannot
tell is taken to be any function of that name.
"""
import re
from dataclasses import dataclass, field

DRAWN_KINDS = {"BiomeHazard", "BiomeCreature"}
DRAWING = ("draw", "draw_one")
DECLARATION = "draw_rolls_dice"
OTHER_DRAWING = ("_draw_frame", "show_lamps")

HEADER = re.compile(r"^(\t*)(?:static )?func (\w+)\(")
INNER_CLASS = re.compile(r"^class (\w+)(?: extends (\w+))?\s*:")
CLASS_NAME = re.compile(r"^class_name (\w+)", re.MULTILINE)
EXTENDS = re.compile(r"^(?:class_name \w+ )?extends (\w+)", re.MULTILINE)
TEXT_OR_COMMENT = re.compile(r'"(?:\\.|[^"\\])*"|#.*')
ROLL = re.compile(r"(?<![\w.])(?:randf|randi|randf_range|randi_range|randfn|randomize|seed)\(|\.(?:shuffle|pick_random)\(")
CALL = re.compile(r"(?<!func )(?:\b(\w+)(?:\[[^\]]*\])?(\.)|(\.))?\b(\w+)\(")
TYPED = re.compile(r"\b(\w+)\s*:\s*(?:\w+\.)?(?:Array\[)?(?:\w+\.)?(\w+)")
MADE = re.compile(r"\bvar (\w+)\s*:?=\s*(?:\w+\.)?(\w+)\.new\(")
OPENED = re.compile(r"\bvar (\w+)\s*:?=\s*(FileAccess|DirAccess)\b")
PRELOADED = re.compile(r'\bconst (\w+)\s*:?=\s*preload\("res://(scripts/[\w/]+\.gd)"\)')
ENGINE_CLASS = re.compile(r"[A-Z]+[a-z]")
COLLECTION = re.compile(r"\bvar (\w+)\s*:?=\s*(\{|\[|Packed\w+Array)")
NATIVE_HEADER = re.compile(r"^\w.*\b\w+::(\w+)\(")
NATIVE_ROLL = re.compile(r"\bUtilityFunctions::rand")


@dataclass(eq=False)
class Function:
    name: str
    kind: "Kind"
    rolls: bool = False
    declares: bool = False
    calls: set = field(default_factory=set)
    types: dict = field(default_factory=dict)


@dataclass(eq=False)
class Kind:
    name: str
    parent: str
    path: str
    functions: dict = field(default_factory=dict)
    types: dict = field(default_factory=dict)
    is_inner: bool = False


def note_types(types, line):
    found = TYPED.findall(line) if ":" in line else []
    if "var " in line:
        found += MADE.findall(line) + COLLECTION.findall(line) + OPENED.findall(line)
    for name, of in found:
        types.setdefault(name, set()).add(of)


def kinds_in(path, shown_path):
    text = path.read_text(errors="replace")
    named, extended = CLASS_NAME.search(text), EXTENDS.search(text)
    outer = Kind(named[1] if named else shown_path, extended[1] if extended else "", shown_path)
    kinds, kind, function = [outer], outer, None
    for nickname, script in PRELOADED.findall(text):
        outer.types.setdefault(nickname, set()).add(script)
    for raw in text.split("\n"):
        line = TEXT_OR_COMMENT.sub('""', raw) if '"' in raw or "#" in raw else raw
        if not line.strip():
            continue
        if inner := INNER_CLASS.match(line):
            kind, function = Kind(inner[1], inner[2] or "", shown_path, is_inner=True), None
            kinds.append(kind)
            continue
        if header := HEADER.match(line):
            kind = kind if header[1] else outer
            function = kind.functions[header[2]] = Function(header[2], kind)
            note_types(function.types, line)
        elif not line.startswith(("\t", ")")):
            kind, function = outer, None
            note_types(outer.types, line)
        elif function:
            note_types(function.types, line)
            function.declares |= line.strip() == "return true"
            if "(" not in line:
                continue
            function.rolls |= bool(ROLL.search(line))
            function.calls.update((receiver, bool(dot or bare_dot), called) for receiver, dot, bare_dot, called in CALL.findall(line))
        else:
            note_types(kind.types, line)
    return kinds


def native_names_that_roll(source):
    names, name = set(), ""
    for line in source.read_text(errors="replace").split("\n"):
        if header := NATIVE_HEADER.match(line):
            name = header[1]
        elif NATIVE_ROLL.search(line):
            names.add(name)
    return names


class Scripts:
    def __init__(self, project):
        paths = sorted((project / "scripts").rglob("*.gd"))
        self.kinds = [kind for path in paths for kind in kinds_in(path, str(path.relative_to(project)))]
        self.called_so = {}
        for kind in self.kinds:
            for name in {kind.name} if kind.is_inner else {kind.name, kind.path}:
                self.called_so.setdefault(name, []).append(kind)
        self.native = {name for source in (project / "native").rglob("*.cpp") for name in native_names_that_roll(source)}
        self.resolved = {}
        self.named = {}
        self.types = {}
        for kind in self.kinds:
            for function in kind.functions.values():
                self.named.setdefault(function.name, []).append(function)
            for name, of in kind.types.items():
                self.types.setdefault(name, set()).update(of)

    def kinds_called(self, name, seen_from):
        found = self.called_so.get(name, [])
        return [kind for kind in found if kind.path == seen_from.path] or [kind for kind in found if not kind.is_inner] or found

    def ancestry(self, kind):
        while kind:
            yield kind
            kind = next(iter(self.kinds_called(kind.parent, kind)), None)

    def method(self, kind, name):
        return next((k.functions[name] for k in self.ancestry(kind) if name in k.functions), None)

    def types_of(self, receiver, function):
        places = [function.types, *(kind.types for kind in self.ancestry(function.kind))]
        if known := next((place[receiver] for place in places if receiver in place), None):
            return known
        if receiver in self.called_so or ENGINE_CLASS.match(receiver):
            return {receiver}
        return self.types.get(receiver, set())

    def called(self, function, drawn):
        own = drawn if function.kind in self.ancestry(drawn) else function.kind
        key = (id(function), own.name)
        if key not in self.resolved:
            self.resolved[key] = list(self.resolve(function, own))
        return self.resolved[key]

    def resolve(self, function, own):
        for receiver, dotted, name in sorted(function.calls):
            if not dotted or receiver in ("self", "super"):
                found = [self.method(own, name)]
            elif types := self.types_of(receiver, function):
                found = [self.method(kind, name) for of in sorted(types) for kind in self.kinds_called(of, function.kind)]
            else:
                found = self.named.get(name, [])
            yield name, [f for f in found if f], dotted and name in self.native and not any(found)

    def is_drawn_by_a_biome(self, kind):
        return any(ancestor.name in DRAWN_KINDS for ancestor in self.ancestry(kind))

    def biome_drawing(self):
        return [kind.functions[name] for kind in self.kinds if self.is_drawn_by_a_biome(kind) for name in DRAWING if name in kind.functions]

    def way_to_a_roll(self, drawn, names, checked_elsewhere=()):
        waiting = [(function, [function.name]) for name in names if (function := self.method(drawn, name))]
        seen = {id(function) for function in [*checked_elsewhere, *(function for function, _ in waiting)]}
        while waiting:
            function, way = waiting.pop(0)
            if function.rolls:
                return way
            for name, found, rolls_natively in self.called(function, drawn):
                if rolls_natively:
                    return [*way, name]
                for next_function in found:
                    if id(next_function) not in seen:
                        seen.add(id(next_function))
                        waiting.append((next_function, [*way, f"{next_function.kind.name}.{name}" if next_function.kind != drawn else name]))
        return []


def problems(project):
    scripts = Scripts(project)
    biome_drawing = scripts.biome_drawing()
    for kind in scripts.kinds:
        if scripts.is_drawn_by_a_biome(kind):
            way = " > ".join(scripts.way_to_a_roll(kind, DRAWING))
            declares = scripts.method(kind, DECLARATION).declares
            if way and not declares:
                yield f"{kind.path}: {kind.name} rolls dice as it draws ({way}). Override {DECLARATION}() to return true."
            elif declares and not way:
                yield f"{kind.path}: {kind.name} says it rolls dice as it draws, but no roll was found. Drop its {DECLARATION}(), which costs every headless run."
        elif way := " > ".join(scripts.way_to_a_roll(kind, OTHER_DRAWING, biome_drawing)):
            yield f"{kind.path}: {way.split()[0]}() rolls dice ({way}), and headless runs skip it. Move the roll out of the drawing."
