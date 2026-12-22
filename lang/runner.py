"""Run a checked feature directly on pandas DataFrames.

This is the interpreter step: parse, check, then execute through
knownat's pit_build so a .ka file produces real feature values with
the same dual-clock eligibility the checker proved.
"""

from __future__ import annotations

from typing import TYPE_CHECKING

if TYPE_CHECKING:
    import pandas as pd

from .checker import check_feature
from .parser import parse_feature

NO_COLUMN = {"count", "recency"}


def run_feature(text: str, source: pd.DataFrame, spine: pd.DataFrame) -> pd.DataFrame:
    """Parse, check and run one feature definition.

    ``source`` is the event table named in the definition, ``spine``
    holds the prediction rows with the key and prediction-time columns.
    Returns the pit_build result with the feature column added.
    """
    from knownat import pit_build, pit_view
    import knownat

    feat = check_feature(parse_feature(text))
    view = pit_view(source, key=feat.key, event_time=feat.event_time,
                    known_time=feat.known_time, name=feat.source)
    make = getattr(knownat, f"pit_{feat.op}")
    if feat.op in NO_COLUMN:
        spec = make(window=feat.window)
    else:
        spec = make(feat.column, window=feat.window)
    return pit_build(spine, view, at=feat.at,
                     features={feat.name: spec})
