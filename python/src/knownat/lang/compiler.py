"""Compile a checked feature to runnable knownat Python code.

Convention: the source name in the .ka file is the name of a pandas
DataFrame variable, and the spine (prediction rows) is in a variable
named ``spine``. The emitted code builds the view with both clocks and
runs pit_build, so the dual-clock rule checked here is enforced again
on real data.
"""

NO_COLUMN = {"count", "recency"}


def _feature_call(feat):
    args = []
    if feat.op not in NO_COLUMN:
        args.append(repr(feat.column))
    if feat.window:
        args.append(f"window={feat.window!r}")
    return f"pit_{feat.op}({', '.join(args)})"


def compile_feature(feat):
    """Emit knownat Python code for a checked feature."""
    return (
        f"# {feat.name}: dual-clock checked, "
        f"event_time={feat.event_time}, known_time={feat.known_time}\n"
        f"from knownat import pit_build, pit_{feat.op}, pit_view\n"
        f"view = pit_view({feat.source}, key={feat.key!r}, "
        f"event_time={feat.event_time!r}, "
        f"known_time={feat.known_time!r}, name={feat.source!r})\n"
        f"result = pit_build(spine, view, at={feat.at!r}, "
        f"features={{{feat.name!r}: {_feature_call(feat)}}})"
    )
