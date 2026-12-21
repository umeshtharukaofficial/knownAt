import re
from dataclasses import dataclass
from typing import Optional


class LangError(Exception):
    pass


@dataclass
class FeatureDef:
    name: str
    source: Optional[str] = None
    key: Optional[str] = None
    event_time: Optional[str] = None
    known_time: Optional[str] = None
    at: Optional[str] = None
    op: Optional[str] = None
    column: Optional[str] = None
    window: Optional[str] = None


OPS = {"sum", "mean", "count", "min", "max", "median", "sd", "distinct",
       "recency", "first", "last"}


def parse_feature(text):
    m = re.search(r"feature\s+(\w+)\s*\{(.*?)\}", text, re.S)
    if not m:
        raise LangError("expected: feature <name> { ... }")
    feat = FeatureDef(name=m.group(1))
    for raw in m.group(2).splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        parts = line.split()
        head = parts[0]
        if head in ("source", "key", "event_time", "known_time", "at"):
            if len(parts) != 2:
                raise LangError(f"{head} needs one name")
            setattr(feat, head, parts[1])
        elif head in OPS:
            feat.op = head
            rest = line[len(head):].strip()
            wm = re.search(r'window\s+"([^"]+)"', rest)
            if wm:
                feat.window = wm.group(1)
                rest = rest[:wm.start()].strip()
            feat.column = rest or None
        else:
            raise LangError(f"unknown line: {line!r}")
    return feat
