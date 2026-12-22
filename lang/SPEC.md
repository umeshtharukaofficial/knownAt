# knownAt language - spec v0.1

A small contract language for ML features. The checker proves a feature
cannot read facts that were not known at prediction time, before any data
is touched.

## Syntax

```
feature total_30d {
  source transactions
  key customer_id
  event_time occurred_at
  known_time loaded_at
  at prediction_time
  sum amount window "30 days"
}
```

Rules the checker enforces:
- event_time and known_time are both required. A feature without
  known_time is rejected: that is the leakage this language exists to stop.
- known_time must differ from event_time.
- window must be a positive duration or calendar window.
- op is one of sum, mean, count, min, max, median, sd, distinct, recency,
  first, last.
- column is required except for count and recency.

## Compile target
A checked feature compiles to knownat PitFeature code. The runtime then
enforces the same dual-clock rule on real data.

## Run it (v0.2)

`run_feature(text, source, spine)` parses, checks and executes a
feature on pandas DataFrames through pit_build. `compile_feature`
emits the same thing as runnable knownat code: pit_view with both
clocks, then pit_build. The source name is the DataFrame variable
name and prediction rows live in a variable named `spine`.

For example, with pandas DataFrames `transactions` and `spine`:
    
```python
import pandas as pd
from lang import run_feature

transactions = pd.DataFrame({
    "customer_id": [1], "occurred_at": pd.to_datetime(["2026-01-05"]),
    "loaded_at": pd.to_datetime(["2026-01-12"]), "amount": [100.0],
})
spine = pd.DataFrame({
    "customer_id": [1], "prediction_time": pd.to_datetime(["2026-01-10"]),
})
text = '''feature total_30d {
  source transactions
  key customer_id
  event_time occurred_at
  known_time loaded_at
  at prediction_time
  sum amount window "30 days"
}'''
result = run_feature(text, transactions, spine)
assert result["total_30d"].iloc[0] == 0
```

The result adds a feature column to the spine. Invalid contracts raise
`LangError` before execution; missing data columns can also raise an error
during execution.
