from .parser import LangError

NO_COLUMN = {"count", "recency"}


def check_feature(feat):
    for field in ("source", "key", "event_time", "at", "op"):
        if not getattr(feat, field):
            raise LangError(f"feature {feat.name}: missing {field}")
    if not feat.known_time:
        raise LangError(
            f"feature {feat.name}: missing known_time. Without it the "
            "feature can read facts not yet known at prediction time. "
            "That is temporal leakage.")
    if feat.known_time == feat.event_time:
        raise LangError(
            f"feature {feat.name}: known_time equals event_time, so the "
            "dual-clock check does nothing.")
    if feat.op not in NO_COLUMN and not feat.column:
        raise LangError(f"feature {feat.name}: {feat.op} needs a column")
    if feat.window is not None:
        w = feat.window.strip().lower()
        ok = (w.endswith(("day", "days", "week", "weeks", "hour", "hours"))
              or "calendar" in w)
        if not ok or w.startswith("0 ") or w.startswith("-"):
            raise LangError(f"feature {feat.name}: bad window {feat.window!r}")
    return feat
