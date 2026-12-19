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
    assert "PitFeature('sum'" in compile_feature(feat)


def test_missing_known_time_is_leakage():
    bad = GOOD.replace("  known_time loaded_at\n", "")
    with pytest.raises(LangError, match="leakage"):
        check_feature(parse_feature(bad))


def test_same_clock_rejected():
    bad = GOOD.replace("loaded_at", "occurred_at")
    with pytest.raises(LangError, match="dual-clock"):
        check_feature(parse_feature(bad))
