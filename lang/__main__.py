"""python -m lang check <file.ka> - contract check, exit 1 on leakage."""
import sys

from .checker import check_feature
from .parser import LangError, parse_feature


def main(argv=None):
    argv = list(sys.argv[1:] if argv is None else argv)
    if len(argv) != 2 or argv[0] != "check":
        print("usage: python -m lang check <file.ka>", file=sys.stderr)
        return 2
    try:
        with open(argv[1], encoding="utf-8") as f:
            feat = check_feature(parse_feature(f.read()))
    except (LangError, FileNotFoundError) as e:
        print(f"error: {e}", file=sys.stderr)
        return 1
    print(f"ok: {feat.name} ({feat.op}, known_time={feat.known_time})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
