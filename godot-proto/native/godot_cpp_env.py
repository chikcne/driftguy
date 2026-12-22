# Shared by both extensions: loads godot-cpp and returns its build environment.
#
# godot-cpp archives about a thousand object files by absolute path, which in a
# deep checkout (a git worktree) overflows Linux's 128 KiB limit on a single
# argument. On Linux hosts long archive commands go through a response file.
import sys

if sys.platform.startswith("linux"):
    from SCons.Platform import TempFileMunge

    env = Environment(tools=["default"], PLATFORM="")
    env["TEMPFILE"] = TempFileMunge
    env["TEMPFILEPREFIX"] = "@"
    env["MAXLINELENGTH"] = 100000
    env["ARCOM_DIRECT"] = env["ARCOM"]
    env["ARCOM"] = '${TEMPFILE(ARCOM_DIRECT, "$ARCOMSTR")}'
    env = SConscript("godot-cpp/SConstruct", exports="env")
else:
    env = SConscript("godot-cpp/SConstruct")

Return("env")
