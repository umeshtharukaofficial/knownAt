import pytest
from lang import parse_feature, check_feature, compile_feature, LangError

GOOD = """
feature total_30d {
  source transactions
  key customer_id
  event_time occurred_at
  known_time loaded_at
  at prediction_time
  sum amount window "30 days"
}
"""


def test_good_feature_compiles():
    feat = check_feature(parse_feature(GOOD))
    assert feat.op == "sum" and feat.window == "30 days"
    assert "pit_sum('amount'" in compile_feature(feat)


def test_missing_known_time_is_leakage():
    bad = GOOD.replace("  known_time loaded_at\n", "")
    with pytest.raises(LangError, match="leakage"):
        check_feature(parse_feature(bad))


def test_same_clock_rejected():
    bad = GOOD.replace("loaded_at", "occurred_at")
    with pytest.raises(LangError, match="dual-clock"):
        check_feature(parse_feature(bad))


def test_compiled_code_actually_runs():
    # Regression: v0.1 emitted PitFeature(..., window=...) which the
    # real PitFeature rejects. Compiled code must run as-is.
    import pandas as pd
    transactions = pd.DataFrame({
        "customer_id": [1, 1],
        "occurred_at": pd.to_datetime(["2026-01-05", "2026-01-06"]),
        "loaded_at": pd.to_datetime(["2026-01-12", "2026-01-07"]),
        "amount": [100.0, 50.0],
    })
    spine = pd.DataFrame({
        "customer_id": [1, 1],
        "prediction_time": pd.to_datetime(["2026-01-10", "2026-01-25"]),
    })
    code = compile_feature(check_feature(parse_feature(GOOD)))
    ns = {"transactions": transactions, "spine": spine}
    exec(code, ns)
    # Jan 10: the 100 was not known yet, only 50 counts.
    # Jan 25: both known, total 150.
    assert list(ns["result"]["total_30d"]) == [50.0, 150.0]


def test_run_feature_matches_compiled():
    import pandas as pd
    from lang import run_feature
    transactions = pd.DataFrame({
        "customer_id": [1],
        "occurred_at": pd.to_datetime(["2026-01-05"]),
        "loaded_at": pd.to_datetime(["2026-01-12"]),
        "amount": [100.0],
    })
    spine = pd.DataFrame({
        "customer_id": [1, 1],
        "prediction_time": pd.to_datetime(["2026-01-10", "2026-01-25"]),
    })
    out = run_feature(GOOD, transactions, spine)
    assert list(out["total_30d"]) == [0.0, 100.0]


def test_cli_check(tmp_path):
    from lang.__main__ import main
    good = tmp_path / "good.ka"
    good.write_text(GOOD)
    assert main(["check", str(good)]) == 0
    bad = tmp_path / "bad.ka"
    bad.write_text(GOOD.replace("  known_time loaded_at\n", ""))
    assert main(["check", str(bad)]) == 1


def test_package_lang_import():
    from knownat.lang import check_feature, parse_feature
    assert check_feature(parse_feature(GOOD)).name == "total_30d"


def test_unknown_contract_line_is_reported():
    bad = GOOD.replace("  key customer_id", "  mystery customer_id")
    with pytest.raises(LangError, match="unknown line: 'mystery customer_id'"):
        parse_feature(bad)
