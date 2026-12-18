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

An empty spine returns zero rows with all requested feature columns.
If a spine row has no eligible events, count is 0 and sum is 0.0.
Mean, min, max, first and last are NaN. This also applies when the view
is empty or each event misses either the event-time or known-time cutoff.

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
