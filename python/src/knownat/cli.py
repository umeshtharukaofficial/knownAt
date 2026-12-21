"""Command line interface: knownat scan / build / audit / doctor."""

from __future__ import annotations

import argparse
import json
import sys

import pandas as pd

from .core import pit_build, pit_count, pit_max, pit_mean, pit_min, pit_sum, pit_view
from .quality import data_quality
from .report import dashboard_html

FEATURES = {"sum": pit_sum, "mean": pit_mean, "min": pit_min, "max": pit_max}


def scan_leakage(events: pd.DataFrame, event_time: str, known_time: str,
                 at: str) -> dict:
    """Count rows that event-time-only filtering would leak."""
    event = pd.to_datetime(events[event_time])
    known = pd.to_datetime(events[known_time])
    cutoff = pd.Timestamp(at)
    event_only = event <= cutoff
    dual = event_only & (known <= cutoff)
    leaked = int((event_only & ~dual).sum())
    return {"rows": int(len(events)), "event_time_only": int(event_only.sum()),
            "dual_clock": int(dual.sum()), "leaked_rows": leaked,
            "leaked_share": leaked / len(events) if len(events) else 0.0}


def _parse_feature(spec: str):
    """name=op:column[:window_days], or name=count[:window_days]."""
    name, _, rest = spec.partition("=")
    parts = rest.split(":")
    op = parts[0]
    window = None
    if op == "count":
        if len(parts) > 1:
            window = float(parts[1]) * 86400
        return name, pit_count(window=window)
    if op not in FEATURES or len(parts) < 2:
        raise ValueError(f"bad feature spec: {spec}")
    if len(parts) > 2:
        window = float(parts[2]) * 86400
    return name, FEATURES[op](parts[1], window=window)


def build_features(events: pd.DataFrame, spine: pd.DataFrame, key: str,
                   event_time: str, known_time: str, at: str,
                   feature_specs: list) -> pd.DataFrame:
    view = pit_view(events, key=key, event_time=event_time, known_time=known_time)
    features = dict(_parse_feature(s) for s in feature_specs)
    return pit_build(spine, view, at=at, features=features)


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(prog="knownat")
    sub = parser.add_subparsers(dest="command", required=True)

    scan = sub.add_parser("scan", help="Scan a CSV for temporal leakage")
    scan.add_argument("csv")
    scan.add_argument("--event-time", required=True)
    scan.add_argument("--known-time", required=True)
    scan.add_argument("--at", required=True)
    scan.add_argument("--fail-over", type=float, default=None,
                      help="exit 1 if leaked_share is above this")

    build = sub.add_parser("build", help="Build dual-clock features from CSVs")
    build.add_argument("events")
    build.add_argument("spine")
    build.add_argument("--key", required=True)
    build.add_argument("--event-time", required=True)
    build.add_argument("--known-time", required=True)
    build.add_argument("--at", required=True, help="spine column with prediction times")
    build.add_argument("--feature", action="append", required=True,
                       help="name=op:column[:window_days], repeatable")
    build.add_argument("--out", default=None, help="output CSV (default stdout)")

    audit = sub.add_parser("audit", help="Audit counts for a CSV")
    audit.add_argument("csv")
    audit.add_argument("--event-time", required=True)
    audit.add_argument("--known-time", required=True)
    audit.add_argument("--at", required=True)

    doctor = sub.add_parser("doctor", help="Data quality checks for a CSV")
    doctor.add_argument("csv")
    doctor.add_argument("--event-time", required=True)
    doctor.add_argument("--known-time", required=True)

    check = sub.add_parser("check", help="Check a .ka contract file for leakage")
    check.add_argument("file")

    serve = sub.add_parser("serve", help="Serve the dashboard locally")
    serve.add_argument("csv")
    serve.add_argument("--event-time", required=True)
    serve.add_argument("--known-time", required=True)
    serve.add_argument("--at", required=True)
    serve.add_argument("--port", type=int, default=8765)

    dash = sub.add_parser("dashboard", help="Write a single-file HTML dashboard")
    dash.add_argument("csv")
    dash.add_argument("--event-time", required=True)
    dash.add_argument("--known-time", required=True)
    dash.add_argument("--at", required=True)
    dash.add_argument("--out", default="knownat-dashboard.html")

    args = parser.parse_args(argv)
    try:
        if args.command == "scan":
            result = scan_leakage(pd.read_csv(args.csv), args.event_time,
                                  args.known_time, args.at)
            print(json.dumps(result, indent=2))
            if args.fail_over is not None and result["leaked_share"] > args.fail_over:
                return 1
        elif args.command == "build":
            result = build_features(pd.read_csv(args.events), pd.read_csv(args.spine),
                                    args.key, args.event_time, args.known_time,
                                    args.at, args.feature)
            if args.out:
                result.to_csv(args.out, index=False)
            else:
                result.to_csv(sys.stdout, index=False)
        elif args.command == "audit":
            result = scan_leakage(pd.read_csv(args.csv), args.event_time,
                                  args.known_time, args.at)
            for k, v in result.items():
                print(f"{k}: {v}")
        elif args.command == "doctor":
            result = data_quality(pd.read_csv(args.csv), args.event_time,
                                  args.known_time)
            print(json.dumps(result, indent=2, default=str))
        elif args.command == "check":
            try:
                from .lang.__main__ import main as lang_main
            except ImportError:
                print("error: contract language not installed; "
                      "run from the knownAt repo", file=sys.stderr)
                return 2
            return lang_main(["check", args.file])
        elif args.command == "serve":
            return serve_dashboard(args.csv, args.event_time,
                                   args.known_time, args.at, args.port)
        elif args.command == "dashboard":
            page = dashboard_html(pd.read_csv(args.csv), args.event_time,
                                  args.known_time, args.at)
            with open(args.out, "w", encoding="utf-8") as f:
                f.write(page)
            print(args.out)
    except (ValueError, KeyError, FileNotFoundError) as e:
        print(f"error: {e}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())


def serve_dashboard(csv, event_time, known_time, at, port=8765):
    """Serve dashboard_html on localhost, re-reading the CSV each request."""
    from http.server import BaseHTTPRequestHandler, HTTPServer

    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):
            page = dashboard_html(pd.read_csv(csv), event_time, known_time, at)
            body = page.encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, *args):
            pass

    server = HTTPServer(("127.0.0.1", port), Handler)
    print(f"knownat dashboard at http://127.0.0.1:{port}/ (Ctrl+C to stop)")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    return 0
