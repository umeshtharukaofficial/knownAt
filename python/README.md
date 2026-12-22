# knownat

Dual-clock point-in-time feature engineering for pandas. A source row
contributes to a prediction row only when the fact had **occurred**
(`event_time <= at`) and was **known** (`known_time <= at - safety_lag`)
at prediction time. Event-time-only joins silently leak late-arriving
records into training features; knownat makes the known-time clock
explicit.

Python port of the knownAt R package in this same repository,
backed by the published study
[Quantifying Hidden Temporal Leakage in Machine Learning](https://doi.org/10.5281/zenodo.24012991):
event-time-only filtering changed 43.9% to 47.5% of prediction rows
versus dual-clock filtering across 36 datasets.

## Install

```bash
pip install knownat
```

## Example

```python
import pandas as pd
from knownat import pit_view, pit_build, pit_sum, pit_count, pit_last

events = pd.DataFrame({
    "id": [1, 1, 1],
    "event_time": pd.to_datetime(["2026-01-01", "2026-01-05", "2026-01-20"]),
    "known_time": pd.to_datetime(["2026-01-02", "2026-01-12", "2026-01-21"]),
    "amount": [10.0, 20.0, 30.0],
})
view = pit_view(events, key="id", event_time="event_time",
                known_time="known_time")

spine = pd.DataFrame({"id": [1], "at": pd.to_datetime(["2026-01-10"])})
result = pit_build(spine, view, at="at", features={
    "total_30d": pit_sum("amount", window="30 days"),
    "n_30d": pit_count(window="30 days"),
    "last_amount": pit_last("amount"),
})
# total_30d is 10, not 30: the Jan 5 event was only known on Jan 12.
print(result)
print(result.audit)
```

## Features

`pit_sum`, `pit_mean`, `pit_count`, `pit_min`, `pit_max`, `pit_first`,
`pit_last`,
each with an optional lookback `window` (`"30 days"`, seconds, or
`pd.Timedelta`). `pit_build` also takes `safety_lag` and `strict`, and
the result carries `.audit` diagnostics: candidate pairs, pairs excluded
as not-yet-known, pairs excluded as future events, and per-feature
eligible/empty counts.

With timezone-aware timestamps, both clocks compare instants. A window
of `"1 day"` covers exactly 86,400 seconds, excluding the lower boundary.
For example, at 01:15 EST after the New York fall transition, the window
starts at 02:15 EDT the previous day. The first 01:45 (EDT) has already
passed, while the second 01:45 (EST) is still in the future.

## Licence

MIT. Author: Umesh Tharuka Malaviarachchi
([ORCID 0009-0005-6314-9528](https://orcid.org/0009-0005-6314-9528)).

## Composite keys and multiple views

```python
view = pit_view(events, key=["customer", "product"],
                event_time="occurred", known_time="loaded")

out = pit_build(spine, {"tx": tx_view, "tickets": ticket_view}, at="at",
                features={"tx": {"total": pit_sum("amount")},
                          "tickets": {"n": pit_count()}})
# columns: tx_total, tickets_n; audit under out.audit["views"]
```

## Finance example: late-arriving transactions

```python
import pandas as pd
from knownat import pit_view, pit_build, pit_sum, pit_count

tx = pd.DataFrame({
    "customer": [1, 1],
    "occurred": pd.to_datetime(["2026-01-01", "2026-01-05"]),
    "loaded": pd.to_datetime(["2026-01-02", "2026-01-12"]),
    "amount": [10.0, 50.0],
})
spine = pd.DataFrame({"customer": [1],
                      "at": pd.to_datetime(["2026-01-10"])})
view = pit_view(tx, key="customer", event_time="occurred",
                known_time="loaded")
out = pit_build(spine, view, at="at",
                features={"total": pit_sum("amount"), "n": pit_count()})
# total is 10.0, not 60.0: the late-arriving 50 was not known on Jan 10.
```

## Backfilled lab results

A lab measurement can occur before a prediction but arrive afterward.
Use its collection time as event time and its arrival time as known time:

```python
import pandas as pd
from knownat import pit_build, pit_last, pit_view

labs = pd.DataFrame({
    "patient": [1, 1],
    "collected": pd.to_datetime(["2026-01-01", "2026-01-03"]),
    "arrived": pd.to_datetime(["2026-01-02", "2026-01-12"]),
    "value": [10, 20],
})
predictions = pd.DataFrame({
    "patient": [1, 1],
    "at": pd.to_datetime(["2026-01-10", "2026-01-13"]),
})
view = pit_view(labs, key="patient", event_time="collected", known_time="arrived")
result = pit_build(predictions, view, at="at", features={"lab": pit_last("value")})
print(result["lab"].tolist())  # [10, 20]
```

The January 3 result is unavailable on January 10, so only the earlier
measurement is used for that prediction.
## Streaming example: records arriving one at a time

When records arrive one at a time, append each one and rebuild the features. A late record updates the features only for prediction times at or after its `known_time`:

```python
import pandas as pd
from knownat import pit_view, pit_build, pit_sum, pit_count

rows = []
for record in [
    {"id": 1, "event_time": "2026-01-01", "known_time": "2026-01-02", "amount": 10.0},
    {"id": 1, "event_time": "2026-01-05", "known_time": "2026-01-12", "amount": 20.0},
]:
    rows.append(record)  # one record arrives
    events = pd.DataFrame(rows)
    events[["event_time", "known_time"]] = events[["event_time", "known_time"]].apply(pd.to_datetime)
    view = pit_view(events, key="id", event_time="event_time", known_time="known_time")
    spine = pd.DataFrame({"id": [1, 1], "at": pd.to_datetime(["2026-01-10", "2026-01-12"])})
    result = pit_build(spine, view, at="at", features={
        "total": pit_sum("amount"),
        "n": pit_count(),
    })
    print(result[["at", "total", "n"]])
# After the first record: total is 10 on both dates.
# After the late record arrives: total stays 10 on Jan 10 and becomes 30 on Jan 12.
```

## DuckDB

Install the optional backend with `pip install 'knownat[duckdb]'`.
This example keeps events and prediction rows in DuckDB:

    import duckdb
    from knownat import pit_sum
    from knownat.duckdb_backend import pit_build_duckdb

    with duckdb.connect() as con:
        con.execute("CREATE TABLE events AS SELECT * FROM (VALUES "
                    "(1, DATE '2026-01-01', DATE '2026-01-02', 10), "
                    "(1, DATE '2026-01-03', DATE '2026-01-12', 20)"
                    ") AS t(id, event_time, known_time, amount)")
        con.execute("CREATE TABLE spine AS SELECT 1 AS id, DATE '2026-01-10' AS at")
        result = pit_build_duckdb(con, "spine", "events", key="id",
                                  event_time="event_time", known_time="known_time",
                                  at="at", features={"total": pit_sum("amount")})
        print(result["total"].iloc[0])  # 10

The second event is excluded because it was not known on January 10.
