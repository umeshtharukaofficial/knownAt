import numpy as np
import pandas as pd
import pytest

from knownat import (KnownAtError, pit_build, pit_count, pit_first, pit_last,
                     pit_max, pit_mean, pit_min, pit_sum, pit_view)


def make():
    events = pd.DataFrame({
        "id": [1, 1, 1, 2],
        "event_time": pd.to_datetime(
            ["2026-01-01", "2026-01-05", "2026-01-20", "2026-01-03"]),
        "known_time": pd.to_datetime(
            ["2026-01-02", "2026-01-12", "2026-01-21", "2026-01-04"]),
        "amount": [10.0, 20.0, 30.0, 5.0],
    })
    view = pit_view(events, key="id", event_time="event_time",
                    known_time="known_time")
    spine = pd.DataFrame({
        "id": [1, 1, 2, 99],
        "at": pd.to_datetime(
            ["2026-01-10", "2026-01-25", "2026-01-10", "2026-01-10"]),
    })
    return view, spine


def all_features():
    return {"n": pit_count(), "total": pit_sum("amount"),
            "avg": pit_mean("amount"), "low": pit_min("amount"),
            "high": pit_max("amount"), "first": pit_first("amount"),
            "last": pit_last("amount")}


def test_empty_spine_retains_feature_columns():
    view, spine = make()
    features = all_features()
    res = pit_build(spine.iloc[:0], view, at="at", features=features)
    assert len(res) == 0
    assert list(res.columns) == [*spine.columns, *features]
    assert res.audit["candidate_pairs"] == 0


@pytest.mark.parametrize("empty_source", [True, False])
def test_no_eligible_events(empty_source):
    events = pd.DataFrame({
        "id": [1, 1],
        "event": pd.to_datetime(["2026-01-01", "2026-01-12"]),
        "known": pd.to_datetime(["2026-01-12", "2026-01-01"]),
        "amount": [10.0, 20.0],
    })
    view = pit_view(events.iloc[:0] if empty_source else events,
                    key="id", event_time="event", known_time="known")
    spine = pd.DataFrame({"id": [1], "at": pd.to_datetime(["2026-01-10"])})
    res = pit_build(spine, view, at="at", features=all_features())
    assert res["n"].tolist() == [0]
    assert res["total"].tolist() == [0.0]
    assert res[["avg", "low", "high", "first", "last"]].isna().all().all()
    excluded = 0 if empty_source else 1
    assert res.audit["excluded_not_known_pairs"] == excluded
    assert res.audit["excluded_future_event_pairs"] == excluded


def test_dual_clock_excludes_late_arriving():
    view, spine = make()
    res = pit_build(spine, view, at="at", features={
        "total": pit_sum("amount"), "n": pit_count(),
        "avg": pit_mean("amount")})
    # Jan 5 event known only Jan 12: excluded at Jan 10.
    assert res["total"].tolist() == [10.0, 60.0, 5.0, 0.0]
    assert res["n"].tolist() == [1, 3, 1, 0]
    assert res["avg"].iloc[0] == 10.0
    assert np.isnan(res["avg"].iloc[3])
    assert res.audit["excluded_not_known_pairs"] >= 1
    assert res.audit["unmatched_spine_rows"] == 1


def test_window_and_last():
    view, spine = make()
    res = pit_build(spine, view, at="at", features={
        "total_7d": pit_sum("amount", window="7 days"),
        "last_amt": pit_last("amount")})
    assert res["total_7d"].iloc[1] == 30.0
    assert res["last_amt"].iloc[1] == 30.0


def test_fall_back_uses_elapsed_time_for_both_clocks_and_window():
    def local(*times):
        return pd.to_datetime(list(times), utc=True).tz_convert("America/New_York")

    # At 01:15 EST, 01:45 EDT has already happened, but 01:45 EST has not.
    spine = pd.DataFrame({"id": [1], "at": local("2026-11-01 06:15")})
    boundary, inside, earlier, later = local(
        "2026-10-31 06:15", "2026-10-31 06:16",
        "2026-11-01 05:45", "2026-11-01 06:45")
    events = pd.DataFrame({
        "id": [1] * 5,
        "event": [boundary, inside, earlier, earlier, later],
        "known": [boundary, inside, earlier, later, earlier],
        "value": [1, 2, 4, 8, 16],
    })
    view = pit_view(events, key="id", event_time="event", known_time="known")
    res = pit_build(spine, view, at="at", features={
        "total": pit_sum("value", window="1 day"),
        "all_time": pit_sum("value"),
    })
    assert res["total"].tolist() == [6]
    assert res["all_time"].tolist() == [7]
    assert res.audit["excluded_not_known_pairs"] == 1
    assert res.audit["excluded_future_event_pairs"] == 1


def test_safety_lag():
    view, spine = make()
    res = pit_build(spine, view, at="at", safety_lag="10 days",
                    features={"total": pit_sum("amount")})
    assert res["total"].iloc[1] == 30.0


def test_tie_requires_tiebreak():
    events = pd.DataFrame({
        "id": [1, 1],
        "event_time": pd.to_datetime(["2026-01-01", "2026-01-01"]),
        "known_time": pd.to_datetime(["2026-01-02", "2026-01-02"]),
        "amount": [1.0, 2.0],
    })
    view = pit_view(events, key="id", event_time="event_time",
                    known_time="known_time")
    spine = pd.DataFrame({"id": [1],
                          "at": pd.to_datetime(["2026-01-10"])})
    with pytest.raises(KnownAtError):
        pit_build(spine, view, at="at",
                  features={"last_amt": pit_last("amount")})


def test_pit_first():
    view, spine = make()
    res = pit_build(spine, view, at="at", features={
        "first_amt": pit_first("amount")})
    assert res["first_amt"].iloc[0] == 10.0
    assert res["first_amt"].iloc[1] == 10.0
    assert np.isnan(res["first_amt"].iloc[3])


def test_composite_key():
    events = pd.DataFrame({
        "customer": ["A", "A", "A"],
        "product": ["x", "y", "x"],
        "occurred": pd.to_datetime(["2026-01-01", "2026-01-02", "2026-01-03"]),
        "loaded": pd.to_datetime(["2026-01-01", "2026-01-02", "2026-01-10"]),
        "amount": [10.0, 100.0, 30.0],
    })
    spine = pd.DataFrame({
        "customer": ["A"], "product": ["x"],
        "at": pd.to_datetime(["2026-01-05"]),
    })
    view = pit_view(events, key=["customer", "product"],
                    event_time="occurred", known_time="loaded")
    out = pit_build(spine, view, at="at",
                    features={"total": pit_sum("amount")})
    assert out["total"].iloc[0] == 10.0


def test_multiple_views():
    tx = pd.DataFrame({
        "customer": ["A", "A"],
        "occurred": pd.to_datetime(["2026-01-01", "2026-01-03"]),
        "loaded": pd.to_datetime(["2026-01-01", "2026-01-12"]),
        "amount": [10.0, 50.0],
    })
    tickets = pd.DataFrame({
        "customer": ["A"],
        "occurred": pd.to_datetime(["2026-01-02"]),
        "loaded": pd.to_datetime(["2026-01-02"]),
    })
    spine = pd.DataFrame({"customer": ["A"],
                          "at": pd.to_datetime(["2026-01-10"])})
    out = pit_build(
        spine,
        {"tx": pit_view(tx, key="customer", event_time="occurred",
                        known_time="loaded"),
         "tickets": pit_view(tickets, key="customer",
                             event_time="occurred", known_time="loaded")},
        at="at",
        features={"tx": {"total": pit_sum("amount")},
                  "tickets": {"n": pit_count()}},
    )
    assert out["tx_total"].iloc[0] == 10.0
    assert out["tickets_n"].iloc[0] == 1
    assert set(out.audit["views"]) == {"tx", "tickets"}


def test_duckdb_backend():
    duckdb = pytest.importorskip("duckdb")
    from knownat.duckdb_backend import pit_build_duckdb
    con = duckdb.connect()
    con.execute("CREATE TABLE events AS SELECT * FROM (VALUES "
                "('A', TIMESTAMP '2026-01-01', TIMESTAMP '2026-01-01', 10.0),"
                "('A', TIMESTAMP '2026-01-05', TIMESTAMP '2026-01-12', 50.0),"
                "('A', TIMESTAMP '2026-01-03', TIMESTAMP '2026-01-03', 5.0)"
                ") t(customer, occurred, loaded, amount)")
    con.execute("CREATE TABLE spine AS SELECT * FROM (VALUES "
                "('A', TIMESTAMP '2026-01-10')) t(customer, at_time)")
    out = pit_build_duckdb(con, "spine", "events", key="customer",
                           event_time="occurred", known_time="loaded",
                           at="at_time",
                           features={"total": pit_sum("amount"),
                                     "n": pit_count(),
                                     "last_amount": pit_last("amount")})
    assert out["total"].iloc[0] == 15.0
    assert out["n"].iloc[0] == 2
    assert out["last_amount"].iloc[0] == 5.0


def test_revisions_latest_known_version_wins():
    events = pd.DataFrame({
        "id": [1, 1, 1],
        "row_id": ["r1", "r1", "r2"],
        "event_time": pd.to_datetime(["2026-01-01"] * 3),
        "known_time": pd.to_datetime(
            ["2026-01-02", "2026-01-08", "2026-01-02"]),
        "amount": [10.0, 99.0, 5.0],
    })
    spine = pd.DataFrame({
        "id": [1, 1],
        "at": pd.to_datetime(["2026-01-05", "2026-01-10"]),
    })
    view = pit_view(events, key="id", event_time="event_time",
                    known_time="known_time", row_id="row_id",
                    revisions=True)
    out = pit_build(spine, view, at="at",
                    features={"total": pit_sum("amount"),
                              "n": pit_count()})
    assert list(out["total"]) == [15.0, 104.0]
    assert list(out["n"]) == [2, 2]


def test_property_no_future_knowledge_leaks():
    rng = np.random.default_rng(42)
    for trial in range(50):
        n = 40
        event = pd.Timestamp("2026-01-01") + pd.to_timedelta(
            rng.integers(0, 60, n), unit="D")
        known = event + pd.to_timedelta(rng.integers(0, 20, n), unit="D")
        events = pd.DataFrame({
            "id": rng.integers(1, 4, n), "event_time": event,
            "known_time": known, "amount": rng.normal(0, 10, n),
        })
        spine = pd.DataFrame({
            "id": rng.integers(1, 4, 10),
            "at_time": pd.Timestamp("2026-01-01") + pd.to_timedelta(
                rng.integers(0, 80, 10), unit="D"),
        })
        view = pit_view(events, key="id", event_time="event_time",
                        known_time="known_time")
        out = pit_build(spine, view, at="at_time",
                        features={"total": pit_sum("amount"),
                                  "n": pit_count()})
        for i, row in spine.iterrows():
            eligible = events[
                (events.id == row.id)
                & (events.event_time <= row["at_time"])
                & (events.known_time <= row["at_time"])]
            assert out.loc[i, "n"] == len(eligible)
            assert out.loc[i, "total"] == pytest.approx(
                eligible.amount.sum())
        # Adding a future-known row must never change earlier predictions.
        poisoned = pd.concat([events, pd.DataFrame({
            "id": [1], "event_time": [pd.Timestamp("2026-01-01")],
            "known_time": [pd.Timestamp("2027-01-01")],
            "amount": [1e9],
        })], ignore_index=True)
        out2 = pit_build(spine, pit_view(
            poisoned, key="id", event_time="event_time",
            known_time="known_time"), at="at_time",
            features={"total": pit_sum("amount"), "n": pit_count()})
        assert list(out2["total"]) == list(out["total"])


def test_predict_one_online():
    from knownat import pit_predict_one
    view, spine = make()
    out = pit_predict_one(view, {"id": 1}, at="2026-01-10",
                          features={"total": pit_sum("amount"),
                                    "n": pit_count()})
    assert out == {"total": 10.0, "n": 1}


def test_calendar_window():
    events = pd.DataFrame({
        "id": [1, 1, 1],
        "event_time": pd.to_datetime(
            ["2026-01-31", "2026-02-01", "2026-02-15"]),
        "known_time": pd.to_datetime(
            ["2026-01-31", "2026-02-01", "2026-02-15"]),
        "amount": [100.0, 10.0, 5.0],
    })
    spine = pd.DataFrame({"id": [1],
                          "at": pd.to_datetime(["2026-02-28"])})
    view = pit_view(events, key="id", event_time="event_time",
                    known_time="known_time")
    out = pit_build(spine, view, at="at", features={
        "cal": pit_sum("amount", window="1 calendar month"),
        "fixed": pit_sum("amount", window="30 days")})
    # Calendar: after Jan 28, all three. Fixed 30d: after Jan 29, all three.
    assert out["cal"].iloc[0] == 115.0
    spine2 = pd.DataFrame({"id": [1],
                           "at": pd.to_datetime(["2026-03-31"])})
    out2 = pit_build(spine2, view, at="at", features={
        "cal": pit_sum("amount", window="1 calendar month")})
    assert out2["cal"].iloc[0] == 0.0


def test_median_sd_distinct_recency():
    from knownat import pit_distinct, pit_median, pit_recency, pit_sd
    events = pd.DataFrame({
        "id": [1, 1, 1], "channel": ["a", "b", "a"],
        "event_time": pd.to_datetime(
            ["2026-01-01", "2026-01-03", "2026-01-05"]),
        "known_time": pd.to_datetime(
            ["2026-01-01", "2026-01-03", "2026-01-12"]),
        "amount": [10.0, 20.0, 30.0],
    })
    spine = pd.DataFrame({"id": [1],
                          "at": pd.to_datetime(["2026-01-10"])})
    view = pit_view(events, key="id", event_time="event_time",
                    known_time="known_time")
    out = pit_build(spine, view, at="at", features={
        "med": pit_median("amount"), "s": pit_sd("amount"),
        "d": pit_distinct("channel"), "r": pit_recency()})
    assert out["med"].iloc[0] == 15.0
    assert out["d"].iloc[0] == 2
    assert out["r"].iloc[0] == 7.0


def test_audit_report_html():
    from knownat.report import audit_report_html
    view, spine = make()
    out = pit_build(spine, view, at="at",
                    features={"total": pit_sum("amount")})
    page = audit_report_html(out)
    assert "<html" in page and "knownAt audit" in page


def test_python_edge_and_dst():
    view, spine = make()
    empty = pit_build(spine.iloc[0:0], view, at="at",
                      features={"total": pit_sum("amount")})
    assert len(empty) == 0
    events = pd.DataFrame({
        "id": [1, 1],
        "event_time": pd.to_datetime(
            ["2026-03-07 12:00", "2026-03-09 12:00"]).tz_localize("America/New_York"),
        "known_time": pd.to_datetime(
            ["2026-03-07 13:00", "2026-03-20 12:00"]).tz_localize("America/New_York"),
        "amount": [10.0, 50.0],
    })
    spine2 = pd.DataFrame({"id": [1], "at": pd.to_datetime(
        ["2026-03-10 12:00"]).tz_localize("America/New_York")})
    out = pit_build(spine2, pit_view(events, key="id", event_time="event_time",
                                     known_time="known_time"),
                    at="at", features={"total": pit_sum("amount")})
    assert out["total"].iloc[0] == 10.0


def test_polars_backend():
    pl = pytest.importorskip("polars")
    from knownat.polars_backend import pit_build_polars
    events = pl.DataFrame({
        "id": [1, 1],
        "event_time": [pd.Timestamp("2026-01-01"), pd.Timestamp("2026-01-05")],
        "known_time": [pd.Timestamp("2026-01-02"), pd.Timestamp("2026-01-12")],
        "amount": [10.0, 50.0],
    })
    spine = pl.DataFrame({"id": [1], "at": [pd.Timestamp("2026-01-10")]})
    out = pit_build_polars(spine, events, key="id", event_time="event_time",
                           known_time="known_time", at="at",
                           features={"total": pit_sum("amount")})
    assert out["total"][0] == 10.0


def test_fact_stream_stamps_known_time():
    from knownat.streaming import FactStream
    stream = FactStream()
    stream.add({"id": 1, "event_time": pd.Timestamp("2026-01-01"),
                "amount": 10.0},
               known_time=pd.Timestamp("2026-01-02"))
    stream.add({"id": 1, "event_time": pd.Timestamp("2026-01-05"),
                "amount": 50.0})
    frame = stream.to_frame()
    assert len(stream) == 2
    assert frame["known_time"].notna().all()


def test_scan_leakage():
    from knownat.cli import scan_leakage
    events = pd.DataFrame({
        "event_time": ["2026-01-01", "2026-01-05"],
        "known_time": ["2026-01-02", "2026-01-12"],
    })
    result = scan_leakage(events, "event_time", "known_time", "2026-01-10")
    assert result["leaked_rows"] == 1
    assert result["dual_clock"] == 1


def test_data_quality():
    from knownat.quality import data_quality
    events = pd.DataFrame({
        "event_time": ["2026-01-01", "2026-01-05"],
        "known_time": ["2026-01-02", "2026-01-03"],
    })
    result = data_quality(events, "event_time", "known_time")
    assert result["known_before_event"] == 1
    assert result["rows"] == 2
