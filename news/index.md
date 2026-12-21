# Changelog

## knownAt (development version)

- Python 0.3.3: contract language in the package (knownat.lang, knownat
  check), knownat serve dashboard, R calendar windows and
  pit_audit_report().

- Add a measured Feast comparison example (closes
  [\#68](https://github.com/umeshtharukaofficial/knownAt/issues/68)).

- Test recency with empty and missing event clocks in R and Python
  (closes
  [\#65](https://github.com/umeshtharukaofficial/knownAt/issues/65)).

- Link the changelog from the README (closes
  [\#103](https://github.com/umeshtharukaofficial/knownAt/issues/103)).

- Test CLI window boundaries (closes
  [\#99](https://github.com/umeshtharukaofficial/knownAt/issues/99)).

- Add a runnable example to the R
  [`pit_recency()`](https://umeshtharukaofficial.github.io/knownAt/reference/pit_recency.md)
  reference.

- Add a FAQ explaining event and known time (closes
  [\#101](https://github.com/umeshtharukaofficial/knownAt/issues/101)).

- Test median features for all-missing windows (closes
  [\#104](https://github.com/umeshtharukaofficial/knownAt/issues/104)).

- Show the doctor command in the README (closes
  [\#105](https://github.com/umeshtharukaofficial/knownAt/issues/105)).

- Add a Python example for backfilled lab results (closes
  [\#64](https://github.com/umeshtharukaofficial/knownAt/issues/64)).

- Document the Python development test setup (closes
  [\#85](https://github.com/umeshtharukaofficial/knownAt/issues/85)).

- Add a runnable DuckDB example (closes
  [\#84](https://github.com/umeshtharukaofficial/knownAt/issues/84)).

- Document the fields returned by pit_explain (closes
  [\#83](https://github.com/umeshtharukaofficial/knownAt/issues/83)).

- Show how safety lag changes quick-start eligibility (closes
  [\#82](https://github.com/umeshtharukaofficial/knownAt/issues/82)).

- Compare knownAt and Featuretools cutoff time handling (closes
  [\#80](https://github.com/umeshtharukaofficial/knownAt/issues/80)).

- Test distinct counts with missing values (closes
  [\#79](https://github.com/umeshtharukaofficial/knownAt/issues/79)).

- Test Python recency with empty and future-only events (closes
  [\#78](https://github.com/umeshtharukaofficial/knownAt/issues/78)).

- Add runnable minimum and maximum quick-start examples (closes
  [\#76](https://github.com/umeshtharukaofficial/knownAt/issues/76)).

- Python terminal tool: `knownat build`, `knownat audit`,
  `knownat doctor`, `knownat dashboard` (single-file HTML),
  `scan --fail-over` exit codes. Python 0.3.2.

- Python data quality checks (closes
  [\#67](https://github.com/umeshtharukaofficial/knownAt/issues/67)).
  Python 0.3.1.

- Real-data replication on UCI Online Retail (research/).

## knownAt 0.3.0

- Python CLI + leakage scanner `knownat scan`. Python 0.3.0.
- Python streaming ingestion `FactStream`. Python 0.2.9.
- Python Polars backend. Python 0.2.8.
- Plot method for `pit_audit` (closes
  [\#17](https://github.com/umeshtharukaofficial/knownAt/issues/17)).
- Python finance example (closes
  [\#34](https://github.com/umeshtharukaofficial/knownAt/issues/34)).
- Python edge/DST tests, py.typed, benchmark script (closes
  [\#18](https://github.com/umeshtharukaofficial/knownAt/issues/18),
  [\#32](https://github.com/umeshtharukaofficial/knownAt/issues/32),
  [\#33](https://github.com/umeshtharukaofficial/knownAt/issues/33),
  [\#35](https://github.com/umeshtharukaofficial/knownAt/issues/35)).
  Python 0.2.7.
- Edge-case and DST tests (closes
  [\#6](https://github.com/umeshtharukaofficial/knownAt/issues/6),
  [\#7](https://github.com/umeshtharukaofficial/knownAt/issues/7),
  [\#8](https://github.com/umeshtharukaofficial/knownAt/issues/8)).
- Finance and healthcare vignettes; pit_audit examples (closes
  [\#3](https://github.com/umeshtharukaofficial/knownAt/issues/3),
  [\#4](https://github.com/umeshtharukaofficial/knownAt/issues/4),
  [\#5](https://github.com/umeshtharukaofficial/knownAt/issues/5)).
- Hex logo (closes
  [\#10](https://github.com/umeshtharukaofficial/knownAt/issues/10)).
- Python: HTML audit report `audit_report_html()`. Python 0.2.6.
- Python: `pit_median`, `pit_sd`, `pit_distinct`, `pit_recency` (closes
  [\#28](https://github.com/umeshtharukaofficial/knownAt/issues/28),
  [\#29](https://github.com/umeshtharukaofficial/knownAt/issues/29),
  [\#30](https://github.com/umeshtharukaofficial/knownAt/issues/30),
  [\#31](https://github.com/umeshtharukaofficial/knownAt/issues/31)).
  Python version 0.2.5.
- New feature specs
  [`pit_median()`](https://umeshtharukaofficial.github.io/knownAt/reference/pit_median.md),
  [`pit_sd()`](https://umeshtharukaofficial.github.io/knownAt/reference/pit_sd.md),
  [`pit_distinct()`](https://umeshtharukaofficial.github.io/knownAt/reference/pit_distinct.md),
  [`pit_recency()`](https://umeshtharukaofficial.github.io/knownAt/reference/pit_recency.md)
  (closes
  [\#11](https://github.com/umeshtharukaofficial/knownAt/issues/11),
  [\#12](https://github.com/umeshtharukaofficial/knownAt/issues/12),
  [\#14](https://github.com/umeshtharukaofficial/knownAt/issues/14),
  [\#15](https://github.com/umeshtharukaofficial/knownAt/issues/15)).
- Example dataset `late_arriving` (closes
  [\#16](https://github.com/umeshtharukaofficial/knownAt/issues/16)).
- R: online
  [`pit_predict_one()`](https://umeshtharukaofficial.github.io/knownAt/reference/pit_predict_one.md),
  matching Python.
- R: revisions support in `pit_view(revisions = TRUE)`, matching Python.
- Python: calendar windows, e.g. window=‘1 calendar month’. Python
  version 0.2.4.
- Python: online single-row API
  [`pit_predict_one()`](https://umeshtharukaofficial.github.io/knownAt/reference/pit_predict_one.md).
  Python version 0.2.3.
- Python: revisions support - `pit_view(..., revisions=True)` keeps only
  the latest known version per `row_id` at each prediction time. Python
  version 0.2.2.
- Python: DuckDB backend `pit_build_duckdb()` computes dual-clock
  features in SQL over DuckDB tables. Python version 0.2.1.

## knownAt 0.2.1

- R: composite entity keys (`key = c(a, b)`) and multiple views in one
  [`pit_build()`](https://umeshtharukaofficial.github.io/knownAt/reference/pit_build.md)
  call, with per-view audit.
- Python: composite entity keys (`key=[...]`) and multiple views in one
  [`pit_build()`](https://umeshtharukaofficial.github.io/knownAt/reference/pit_build.md)
  call, with per-view audit. Python version 0.2.0.
- Python: test fixed-duration windows during the repeated daylight
  saving hour.

## knownAt 0.2.0

- Adds `pit_first(column, window, na_rm, tie_by)` for earliest known
  value features with deterministic tie-breaking matching
  [`pit_last()`](https://umeshtharukaofficial.github.io/knownAt/reference/pit_features.md).
- Much faster builds on large inputs: key canonicalisation is vectorised
  and the duplicate-row audit uses data.table when it is installed. On
  simulated data with 1,000,000 events and 10,000 spine rows,
  [`pit_build()`](https://umeshtharukaofficial.github.io/knownAt/reference/pit_build.md)
  drops from about 47s to about 5s. Results are unchanged.
- Adds `inst/benchmarks/benchmark-build.R` to reproduce the timings.
- Adds a Python port in `python/` (`pip install knownat`), mirroring the
  R semantics for pandas.
- Adds
  [`step_pit_features()`](https://umeshtharukaofficial.github.io/knownAt/reference/step_pit_features.md),
  a tidymodels recipes step that builds dual-clock features inside
  prep/bake workflows, so training and test data follow the same
  known-time rule. Requires the recipes package (in Suggests).

## knownAt 0.1.0

- Adds point-in-time feature construction for one entity key and one
  in-memory event view.
- Supports `sum`, `mean`, `count`, `min`, `max`, and deterministic
  `last` features over fixed-duration lookback windows.
- Enforces both event-time and known-time eligibility.
- Adds strict input validation, a configurable availability safety lag,
  and structured build diagnostics.
- Accepts `Date` and `POSIXct` clocks and preserves every input spine
  row in its original order.
- Rejects ambiguous duplicate names and unsupported matrix, array, list,
  and raw feature columns.
- Removes build provenance when a result is subset, preventing stale
  audit metadata from following a transformed result.
