import importlib

ORDER = ("desert", "plains", "rainforest", "suburban", "urban", "subterranean", "magma", "hell", "outpost", "midnight")


def build(slug):
    return importlib.import_module(f"tracks.{slug}").build()
