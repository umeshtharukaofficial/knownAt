# knownAt (development version)

* Adds `pit_first(column, window, na_rm, tie_by)` for earliest known value
  features with deterministic tie-breaking matching `pit_last()`.
* Much faster builds on large inputs: key canonicalisation is vectorised and
  the duplicate-row audit uses data.table when it is installed. On simulated
  data with 1,000,000 events and 10,000 spine rows, `pit_build()` drops from
  about 47s to about 5s. Results are unchanged.
* Adds `inst/benchmarks/benchmark-build.R` to reproduce the timings.
* Adds `step_pit_features()`, a tidymodels recipes step that builds
  dual-clock features inside prep/bake workflows, so training and test
  data follow the same known-time rule. Requires the recipes package
  (in Suggests).

# knownAt 0.1.0

* Adds point-in-time feature construction for one entity key and one in-memory
  event view.
* Supports `sum`, `mean`, `count`, `min`, `max`, and deterministic `last`
  features over fixed-duration lookback windows.
* Enforces both event-time and known-time eligibility.
* Adds strict input validation, a configurable availability safety lag, and
  structured build diagnostics.
* Accepts `Date` and `POSIXct` clocks and preserves every input spine row in its
  original order.
* Rejects ambiguous duplicate names and unsupported matrix, array, list, and
  raw feature columns.
* Removes build provenance when a result is subset, preventing stale audit
  metadata from following a transformed result.
