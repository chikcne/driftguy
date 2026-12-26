#!/usr/bin/env python3
"""Run the project's Godot tools through a queue shared by every worktree on this machine.

    tools/run.py census 35 7 biome=hell + census 35 99 biome=hell
    tools/run.py checks
    tools/run.py --window urban_shots from=urban_path shots=/some/folder

Runs are separated by "+". The command returns when all of them are done, prints
a short report of each and leaves the full logs in .godot/runs/. It exits 1 if a
run failed or printed a script error.

Two runs that differ only by "draw=off" must print the same digests, or it exits
1 too: then the drawing changes the round, and headless runs, which skip it, play
another one. "checks" compares every biome that way and reads the scripts for
drawing that rolls dice.
"""
import argparse
import contextlib
import fcntl
import hashlib
import os
import re
import signal
import subprocess
import sys
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass, field
from pathlib import Path

sys.dont_write_bytecode = True
import draw_dice

PROJECT = Path(__file__).resolve().parent.parent
CACHE = PROJECT / ".godot"
RUN_LOGS = CACHE / "runs"
IMPORT_STAMP = CACHE / "run_import.stamp"
CLASS_CACHE = CACHE / "global_script_class_cache.cfg"
QUEUE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "driftguy" / "queue"

VERIFIERS = [
    ["verify_upgrades"],
    ["verify_run"],
    ["verify_route"],
    ["verify_keepers"],
    ["verify_special_raiders"],
    ["verify_music"],
    ["verify_biome", "biome=desert"],
]
UNDRAWN = "draw=off"
ROUND_AROUND_MIDNIGHT = ["bench", "300", "1234", "1795"]
SCENES = [
    ["biome=desert"],
    ["biome=plains"],
    ["biome=rainforest"],
    ["biome=suburban"],
    ["biome=urban"],
    ["biome=subterranean"],
    ["biome=magma"],
    ["biome=hell", "stage=ghosts"],
    ["biome=hell", "stage=boss"],
]
CHECKS = VERIFIERS + [[*ROUND_AROUND_MIDNIGHT, *scene, *drawing] for scene in SCENES for drawing in ([], [UNDRAWN])]

NOT_IMPORTED = {".godot", "native", "build", "__pycache__"}

HEADLESS_FLAGS = ["--headless"]
WINDOW_FLAGS = ["--audio-driver", "Dummy"] + (["--display-driver", "x11", "--disable-vsync"] if sys.platform == "linux" else [])
DESKTOP_DISPLAY = ":0"
SCRIPT_ERROR = "SCRIPT ERROR"
DIGEST = re.compile(r"^(?:state|gameplay) digest +(\S+)$", re.MULTILINE)
ENGINE_NOISE = re.compile(r"^(Godot Engine v|WARNING: \d+ ObjectDB|ERROR: \d+ resources still in use|\s+at: (cleanup|clear) \(|\s*$)")
CLASS_LINE = re.compile(r"^(?:class_name|extends|@tool|@icon|@abstract)\b.*", re.MULTILINE)
CLASS_NAME = re.compile(r"^class_name\s+(\w+)", re.MULTILINE)

LOOK_EVERY_SECONDS = 0.5
MEMORY_LOOK_SECONDS = 2.0
SETTLE_SECONDS = 3.0
ROOMY_MB = 4000
START_NEEDS_MB = 1200
RETRIES_WHEN_KILLED = 2
MB = 1024 * 1024


@dataclass
class Run:
    words: list
    log: Path
    code: int = 0
    waited: float = 0.0
    seconds: float = 0.0
    peak_mb: int = 0
    script_errors: int = 0
    stopped_because: str = ""
    notes: list = field(default_factory=list)

    @property
    def title(self):
        return " ".join(self.words)

    @property
    def failed(self):
        return self.code != 0 or self.script_errors > 0 or bool(self.stopped_because)

    @property
    def digests(self):
        return DIGEST.findall(self.log.read_text(errors="replace"))


def default_slots():
    return max(1, (os.cpu_count() or 4) // 4)


def available_mb():
    try:
        text = Path("/proc/meminfo").read_text()
    except OSError:
        return None
    return int(re.search(r"MemAvailable:\s+(\d+)", text)[1]) // 1024


def resident_mb(pid):
    try:
        return int(Path(f"/proc/{pid}/statm").read_text().split()[1]) * os.sysconf("SC_PAGE_SIZE") // MB
    except (OSError, IndexError):
        shown = subprocess.run(["ps", "-o", "rss=", "-p", str(pid)], capture_output=True, text=True).stdout.strip()
        return int(shown) // 1024 if shown.isdigit() else 0


@contextlib.contextmanager
def locked(path):
    path.parent.mkdir(parents=True, exist_ok=True)
    with open(path, "w") as handle:
        fcntl.flock(handle, fcntl.LOCK_EX)
        yield


@contextlib.contextmanager
def queue_slot(slots):
    QUEUE.mkdir(parents=True, exist_ok=True)
    handles = [open(QUEUE / f"slot{n}", "w") for n in range(slots)]
    try:
        while not any(try_lock(handle) for handle in handles):
            time.sleep(LOOK_EVERY_SECONDS)
        yield
    finally:
        for handle in handles:
            handle.close()


def try_lock(handle):
    try:
        fcntl.flock(handle, fcntl.LOCK_EX | fcntl.LOCK_NB)
        return True
    except BlockingIOError:
        return False


def start_when_memory_allows(command, log_handle):
    with locked(QUEUE / "starting"):
        while (free := available_mb()) is not None and free < START_NEEDS_MB:
            time.sleep(MEMORY_LOOK_SECONDS)
        environment = {"DISPLAY": DESKTOP_DISPLAY, **os.environ}
        process = subprocess.Popen(command, cwd=PROJECT, env=environment, stdout=log_handle, stderr=subprocess.STDOUT)
        if free is not None and free < ROOMY_MB:
            time.sleep(SETTLE_SECONDS)
        return process


class Children:
    def __init__(self):
        self.lock = threading.RLock()
        self.live = set()

    def add(self, process):
        with self.lock:
            self.live.add(process)

    def drop(self, process):
        with self.lock:
            self.live.discard(process)

    def stop_all(self):
        with self.lock:
            for process in self.live:
                process.terminate()


CHILDREN = Children()


def godot_command(words, window):
    tool, *arguments = words
    flags = WINDOW_FLAGS if window else HEADLESS_FLAGS
    return ["nice", "-n", "10", "godot", "--path", ".", *flags, "--fixed-fps", "60", "-s", f"res://tools/{tool}.gd", "--", *arguments]


def why_stop(run, resident, seconds, limits):
    if resident > limits.max_memory:
        return f"it held {resident} MB, over the limit of {limits.max_memory} MB"
    if run.script_errors > limits.max_errors:
        return f"it printed over {limits.max_errors} script errors"
    if seconds > limits.timeout:
        return f"it ran for over {limits.timeout} s"
    return ""


def attempt(run, limits):
    run.script_errors = 0
    with open(run.log, "wb") as output, open(run.log, "r", errors="replace") as reading:
        process = start_when_memory_allows(godot_command(run.words, limits.window), output)
        CHILDREN.add(process)
        started = time.monotonic()
        try:
            while process.poll() is None:
                time.sleep(LOOK_EVERY_SECONDS)
                resident = resident_mb(process.pid)
                run.peak_mb = max(run.peak_mb, resident)
                run.script_errors += reading.read().count(SCRIPT_ERROR)
                run.stopped_because = why_stop(run, resident, time.monotonic() - started, limits)
                if run.stopped_because:
                    process.kill()
                    process.wait()
        finally:
            CHILDREN.drop(process)
        run.script_errors += reading.read().count(SCRIPT_ERROR)
        run.seconds = time.monotonic() - started
        run.code = process.returncode


def killed_from_outside(run):
    return not run.stopped_because and run.code in (-signal.SIGTERM, -signal.SIGKILL)


def carry_out(run, limits):
    queued = time.monotonic()
    with queue_slot(limits.slots):
        run.waited = time.monotonic() - queued
        attempt(run, limits)
        for _ in range(RETRIES_WHEN_KILLED):
            if not killed_from_outside(run):
                break
            run.notes.append(f"killed from outside at {run.peak_mb} MB and started again")
            attempt(run, limits)
    return run


def project_files():
    for folder, subfolders, names in os.walk(PROJECT):
        subfolders[:] = sorted(name for name in subfolders if name not in NOT_IMPORTED)
        for name in sorted(names):
            if not name.endswith((".uid", ".py", ".sh", ".md", ".pyc")) and name != "override.cfg":
                yield Path(folder) / name


def import_fingerprint():
    digest = hashlib.sha256()
    for path in project_files():
        digest.update(str(path.relative_to(PROJECT)).encode())
        if path.suffix == ".gd":
            digest.update("\n".join(CLASS_LINE.findall(path.read_text(errors="replace"))).encode())
        elif path.suffix != ".gdshader":
            about = path.stat()
            digest.update(f"{about.st_size} {about.st_mtime_ns}".encode())
    return digest.hexdigest()


def classes_missing_from_cache():
    if not CLASS_CACHE.exists():
        return True
    known = set(re.findall(r'"class": &"(\w+)"', CLASS_CACHE.read_text()))
    declared = set()
    for path in project_files():
        if path.suffix == ".gd":
            declared.update(CLASS_NAME.findall(path.read_text(errors="replace")))
    return bool(declared - known)


def import_once(slots):
    log = RUN_LOGS / "import.log"
    with queue_slot(slots), open(log, "wb") as output:
        process = start_when_memory_allows(["nice", "-n", "10", "godot", "--headless", "--path", ".", "--import"], output)
        CHILDREN.add(process)
        process.wait()
        CHILDREN.drop(process)
    return process.returncode


def import_if_needed(slots):
    with locked(CACHE / "run_import.lock"):
        if IMPORT_STAMP.exists() and IMPORT_STAMP.read_text() == import_fingerprint() and not classes_missing_from_cache():
            return
        for _ in range(3):
            if import_once(slots) == 0 and not classes_missing_from_cache():
                IMPORT_STAMP.write_text(import_fingerprint())
                return
        sys.exit(f"run: the import did not finish; see {RUN_LOGS / 'import.log'}")


def split_runs(words):
    if words == ["checks"]:
        return CHECKS
    runs = [[]]
    for word in words:
        if word == "+":
            runs.append([])
        elif word != "--":
            runs[-1].append(word)
    return [run for run in runs if run]


def log_path(words, number):
    name = re.sub(r"[^\w=.-]+", "_", "_".join(words))[:80]
    return RUN_LOGS / f"{time.strftime('%m%d_%H%M%S')}_{os.getpid()}_{number}_{name}.log"


def report(run, lines_shown, brief):
    result = "FAILED" if run.failed else "ok"
    waited = f", queued {run.waited:.0f} s" if run.waited >= 1.0 else ""
    print(f"== {run.title}: {result}, exit {run.code}, {run.seconds:.0f} s{waited}, peak {run.peak_mb} MB, {run.script_errors} script errors", flush=True)
    if brief and not run.failed and not run.notes:
        return
    print(f"   {run.log}")
    for note in run.notes:
        print(f"   {note}")
    if run.stopped_because:
        print(f"   stopped: {run.stopped_because}")
    with open(run.log, errors="replace") as log:
        lines = [line.rstrip() for line in log if not ENGINE_NOISE.match(line)]
    if run.script_errors:
        first = next(n for n, line in enumerate(lines) if SCRIPT_ERROR in line)
        shown = lines[first:first + 8]
    else:
        shown = lines[-lines_shown:]
    for line in shown:
        print(f"   {line}")
    sys.stdout.flush()


def drawn_and_undrawn(runs):
    by_words = {tuple(run.words): run for run in runs}
    for undrawn in runs:
        drawn = by_words.get(tuple(word for word in undrawn.words if word != UNDRAWN))
        if drawn is not undrawn and drawn and not drawn.failed and not undrawn.failed and (drawn.digests or undrawn.digests):
            yield drawn, undrawn


def report_what_drawing_changes(runs):
    pairs = list(drawn_and_undrawn(runs))
    changed = [(drawn, undrawn) for drawn, undrawn in pairs if drawn.digests != undrawn.digests]
    if len(pairs) > len(changed):
        print(f"== drawn and undrawn: ok, the same digests in {len(pairs) - len(changed)} of {len(pairs)}")
    for drawn, undrawn in changed:
        print(f"== {drawn.title}: FAILED, its drawing changes the round")
        print(f"   digests {' '.join(drawn.digests)} drawn, {' '.join(undrawn.digests)} with {UNDRAWN}")
        print("   see draw_rolls_dice() in design/BIOME_GUIDE.md")
    return bool(changed)


def report_drawing_that_rolls_dice():
    problems = list(draw_dice.problems(PROJECT))
    print(f"== drawing that rolls dice: {'FAILED' if problems else 'ok, all of it says so'}", flush=True)
    for problem in problems:
        print(f"   {problem}", flush=True)
    return bool(problems)


def parse_arguments():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--window", action="store_true", help="draw for real, in a window, for tools that take screenshots")
    parser.add_argument("--slots", type=int, default=int(os.environ.get("DRIFTGUY_RUN_SLOTS", default_slots())), help="most runs at once on this machine (default: a quarter of its threads)")
    parser.add_argument("--timeout", type=float, default=3600, help="seconds a run may take")
    parser.add_argument("--max-memory", type=int, default=1500, help="MB a run may hold")
    parser.add_argument("--max-errors", type=int, default=200, help="script errors a run may print")
    parser.add_argument("--lines", type=int, default=30, help="last lines of each log to show")
    parser.add_argument("words", nargs=argparse.REMAINDER, metavar="TOOL [ARGUMENT ...] [+ TOOL ...]")
    return parser, parser.parse_args()


def main():
    parser, limits = parse_arguments()
    is_checks = limits.words == ["checks"]
    wanted = split_runs(limits.words)
    if not wanted:
        parser.error("name a tool, or 'checks'")
    for tool in {words[0] for words in wanted}:
        if not (PROJECT / "tools" / f"{tool}.gd").exists():
            parser.error(f"there is no tools/{tool}.gd")
    signal.signal(signal.SIGTERM, lambda *_: (CHILDREN.stop_all(), os._exit(143)))
    RUN_LOGS.mkdir(parents=True, exist_ok=True)
    unsound = is_checks and report_drawing_that_rolls_dice()
    import_if_needed(limits.slots)
    runs = [Run(words, log_path(words, number)) for number, words in enumerate(wanted)]
    with ThreadPoolExecutor(max_workers=len(runs)) as pool:
        try:
            for run in pool.map(lambda run: carry_out(run, limits), runs):
                report(run, limits.lines, brief=is_checks)
        except KeyboardInterrupt:
            CHILDREN.stop_all()
            raise
    unsound |= report_what_drawing_changes(runs)
    sys.exit(1 if unsound or any(run.failed for run in runs) else 0)


if __name__ == "__main__":
    main()
