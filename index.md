# knownAt

[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.24012991.svg)](https://doi.org/10.5281/zenodo.24012991)
[![License:
MIT](https://img.shields.io/badge/license-MIT-blue.svg)](https://umeshtharukaofficial.github.io/knownAt/LICENSE)
[![R \>=
4.1](https://img.shields.io/badge/R-%3E%3D%204.1-276DC3.svg)](https://www.r-project.org/)
[![R-CMD-check](https://github.com/umeshtharukaofficial/knownAt/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/umeshtharukaofficial/knownAt/actions/workflows/R-CMD-check.yaml)
[![pkgdown](https://github.com/umeshtharukaofficial/knownAt/actions/workflows/pkgdown.yaml/badge.svg)](https://umeshtharukaofficial.github.io/knownAt/)
[![PyPI](https://img.shields.io/pypi/v/knownat.svg)](https://pypi.org/project/knownat/)
[![Python](https://github.com/umeshtharukaofficial/knownAt/actions/workflows/python-ci.yml/badge.svg)](https://github.com/umeshtharukaofficial/knownAt/actions/workflows/python-ci.yml)

[Changelog](https://umeshtharukaofficial.github.io/knownAt/NEWS.md)

**Your offline metrics are lying to you if your features use facts that
had not arrived yet.**

`knownAt` builds leakage-resistant historical features for
machine-learning training data. It keeps two clocks separate:

- **event time** - when a fact happened;
- **known time** - when that fact became available to the modelling
  system.

A feature row is eligible for a prediction made at time `t` only when:

    entity keys match
    event_time <= t
    known_time <= t - safety_lag
    event_time > t - window       # when a window is supplied

The bounded interval is therefore `(t - window, t]`. Durations are
fixed: one day means exactly 86,400 seconds for `POSIXct` data.

![knownAt demo](reference/figures/demo.gif)

knownAt demo

[Feast
comparison](https://umeshtharukaofficial.github.io/knownAt/vignettes/feast-comparison.md)

## Why two clocks matter

A transaction may happen on Monday but arrive in the warehouse on
Thursday. A model prediction made on Tuesday must not use it, even
though its event date is Monday. Joining on event time alone silently
leaks information from the future.

|  | Event-time-only | Dual-clock (`knownAt`) |
|----|----|----|
| Eligibility check | `event_time <= t` (plus entity key and window) | `event_time <= t` **and** `known_time <= t - safety_lag` (plus entity key and window) |
| What it asks | Did the fact happen by prediction time `t`? | Did the fact happen by `t`, and had it actually arrived by `t`? |
| What leaks | Facts that happened before `t` but only became available after `t` | Nothing on either clock: late-arriving facts are excluded until they are known |
| When they disagree | A fact with `event_time <= t` but `known_time > t - safety_lag` is included | The same fact is excluded from the row at `t` and becomes eligible only for later prediction times |

### Comparing with Featuretools

|  | knownAt | Featuretools `cutoff_time` |
|----|----|----|
| Time filtering | Requires both event time and known time to meet the prediction cutoff, with optional safety lag. | Filters by the configured time index at the cutoff; `include_cutoff_time` controls whether the boundary is included. |
| Late arrivals | Explicitly excludes rows not yet known at prediction time. | Configure time indexes and availability rules to reflect when data is available; a cutoff alone on event time does not enforce a separate known-time condition. |
| Use when | Historical event and arrival timestamps both matter. | Building features across related tables with Featuretools and its time index semantics. |

See [Featuretools time
handling](https://featuretools.alteryx.com/en/stable/getting_started/handling_time.html).

## FAQ

**How do event time and known time differ?** Event time is when
something happened; known time is when the system received it. A Monday
transaction loaded Thursday cannot contribute to a Tuesday prediction.
knownAt checks both clocks to exclude that late record.

## Install

From GitHub:

``` r

# install.packages("remotes")
remotes::install_github("umeshtharukaofficial/knownAt")
```

Python users get the same semantics for pandas:

``` bash
pip install knownat
```

knownAt 0.3.0 requires R 4.1 or newer and has no required runtime
package dependencies. Optional integrations (data.table, tidymodels
recipes) are in Suggests and activate only when installed. A CRAN
submission (0.2.1) is in manual review.

## Quick start

``` r

library(knownAt)

transactions <- data.frame(
  customer_id = c("A", "A", "A", "B"),
  occurred_at = as.POSIXct(c(
    "2026-01-01 09:00:00", "2026-01-03 09:00:00",
    "2026-01-04 09:00:00", "2026-01-02 09:00:00"
  ), tz = "UTC"),
  loaded_at = as.POSIXct(c(
    "2026-01-01 09:05:00", "2026-01-05 09:00:00",
    "2026-01-04 09:05:00", "2026-01-02 09:05:00"
  ), tz = "UTC"),
  amount = c(10, 1000, 30, 7)
)

labels <- data.frame(
  customer_id = c("A", "A", "B"),
  prediction_time = as.POSIXct(c(
    "2026-01-04 12:00:00", "2026-01-06 12:00:00",
    "2026-01-03 12:00:00"
  ), tz = "UTC")
)

tx <- pit_view(
  transactions,
  key = customer_id,
  event_time = occurred_at,
  known_time = loaded_at
)

training <- pit_build(
  labels,
  view = tx,
  at = prediction_time,
  features = list(
    spend_30d = pit_sum(amount, "30 days"),
    orders_7d = pit_count("7 days"),
    last_amount = pit_last(amount)
  )
)

training
pit_audit(training)
pit_explain(training)
```

The `1000` transaction is excluded from the first label row because it
was not known until January 5. It becomes eligible for the second label
row.

### Allow for processing delay

A safety lag moves the known-time cutoff back from the prediction time.
Using the tables above, a two-day lag excludes the January 4 transaction
from the first prediction even though it was loaded that morning:

``` r

lagged <- pit_build(labels, tx, at = prediction_time, safety_lag = "2 days",
                    features = list(spend = pit_sum(amount)))
lagged$spend
# [1] 10 40  0
```

This leaves time for records to reach the modelling system. To get the
smallest and largest eligible amounts per customer, use
[`pit_min()`](https://umeshtharukaofficial.github.io/knownAt/reference/pit_features.md)
and
[`pit_max()`](https://umeshtharukaofficial.github.io/knownAt/reference/pit_features.md)
with the tables above:

``` r

ranges <- pit_build(labels, tx, at = prediction_time, features = list(
  smallest = pit_min(amount),
  largest = pit_max(amount)
))
ranges[c("smallest", "largest")]
#   smallest largest
# 1       10      30
# 2       10    1000
# 3        7       7
```

The minimum shows the lowest observed amount; the maximum highlights
peaks.

## What is in 0.3.0

- **Feature specs**: `pit_sum`, `pit_mean`, `pit_count`, `pit_min`,
  `pit_max`, `pit_first` and `pit_last` over fixed-duration windows
  (seconds to weeks), with deterministic tie-breaking for first/last and
  explicit NA handling.
- **Audit diagnostics**: every build carries
  [`pit_audit()`](https://umeshtharukaofficial.github.io/knownAt/reference/pit_audit.md)
  counts (candidate pairs, rows excluded as not-yet-known or
  future-event, per-feature eligible and empty rows) and
  [`pit_explain()`](https://umeshtharukaofficial.github.io/knownAt/reference/pit_explain.md)
  for the plan, so leakage decisions are inspectable, not silent.
- **tidymodels**:
  [`step_pit_features()`](https://umeshtharukaofficial.github.io/knownAt/reference/step_pit_features.md)
  builds dual-clock features inside recipes prep/bake, so training and
  test data follow the same known-time rule.
- **Performance**: vectorised key canonicalisation; on simulated data
  with 1,000,000 events and 10,000 spine rows,
  [`pit_build()`](https://umeshtharukaofficial.github.io/knownAt/reference/pit_build.md)
  runs in about 5 seconds (benchmark script in
  `inst/benchmarks/benchmark-build.R`).
- **More features**: `pit_median`, `pit_sd`, `pit_distinct` and
  `pit_recency`, plus an example dataset (`late_arriving`) and
  [`plot()`](https://rdrr.io/r/graphics/plot.default.html) for audit
  results.
- **Revisions and online**: corrected facts supersede earlier versions,
  and
  [`pit_predict_one()`](https://umeshtharukaofficial.github.io/knownAt/reference/pit_predict_one.md)
  builds features for a single prediction row.
- **Python**: `pip install knownat` mirrors the R semantics for pandas,
  with DuckDB and Polars backends, streaming, an HTML audit report, data
  quality checks and a terminal tool: `knownat scan`, `build`, `audit`,
  `doctor` and `dashboard`.

``` bash
pip install knownat
knownat scan events.csv --event-time occurred_at --known-time loaded_at --at 2026-01-10
knownat doctor events.csv --event-time occurred_at --known-time loaded_at
knownat dashboard events.csv --event-time occurred_at --known-time loaded_at --at 2026-01-10
```

The doctor reports missing timestamps, rows known before they occurred,
and the median and maximum reporting delays in days. Inspect these
counts before using the file to build features.

The dashboard is one offline HTML file: the share of rows an
event-time-only join would leak, the reporting-delay distribution, and
the audit counts.

Scope: in-memory `data.frame`-compatible inputs, compound entity keys
and multiple views. A `data.table` is accepted without being modified by
reference; the result is returned as a data-frame subclass.

The plan and audit describe the complete build result. Subsetting a
`pit_result` therefore returns an ordinary data frame and removes those
diagnostic attributes; rebuild after downstream transformations when new
diagnostics are required.

R calendar windows (`"1 calendar month"`, `"1 calendar quarter"`) match
the Python package, and
[`pit_audit_report()`](https://umeshtharukaofficial.github.io/knownAt/reference/pit_audit_report.md)
writes the HTML audit report from R too. SQL compilation beyond DuckDB
is a planned extension.

## Contract language

Features can also be written as contracts in `lang/`. The checker
rejects a feature without `known_time` before any data is touched,
because that is exactly how temporal leakage gets in:

    feature total_30d {
      source transactions
      key customer_id
      event_time occurred_at
      known_time loaded_at
      at prediction_time
      sum amount window "30 days"
    }

See `lang/SPEC.md`.

## The research behind it

knownAt comes with a published empirical study, *Quantifying Hidden
Temporal Leakage in Machine Learning: An Empirical Evaluation of
Dual-Clock Point-in-Time Feature Engineering* (open access, CC BY 4.0,
[DOI 10.5281/zenodo.24012991](https://doi.org/10.5281/zenodo.24012991),
indexed on Google Scholar).

Across 36 simulated datasets in finance, healthcare and retail (12
replications per domain, three model families):

| Finding | Result |
|----|----|
| Prediction rows changed by event-time-only filtering vs dual-clock | 43.9% to 47.5% |
| Mean offline AUROC optimism from the leakage | about 0.011 |
| Logistic regression AUROC gap, finance | 0.0086 |
| Logistic regression AUROC gap, healthcare | 0.0195 |
| Logistic regression AUROC gap, retail | 0.0058 |

Every 95% interval excluded zero. Filtering on event time alone is not a
rounding error - it changes nearly half your training rows and inflates
the score you report.

## Citation

If knownAt or the study helps your work, please cite the paper. GitHub
shows a ready-made citation under **Cite this repository**, or use the
DOI: [10.5281/zenodo.24012991](https://doi.org/10.5281/zenodo.24012991).

A star helps other ML practitioners find this before their next model
ships with leaked features.

## Development

``` r

devtools::test()
devtools::check()
```

CI runs R-CMD-check on macOS, Windows and Ubuntu (R devel, release and
oldrel-1), pkgdown, and Python 3.10-3.13. `R CMD check --as-cran` on the
CRAN submission (0.2.1): 0 errors, 0 warnings, 1 NOTE (new submission).

## Contributing

Contributions are welcome - start with a [good first
issue](https://github.com/umeshtharukaofficial/knownAt/labels/good%20first%20issue)
and see
[CONTRIBUTING.md](https://github.com/umeshtharukaofficial/knownAt/blob/main/CONTRIBUTING.md).
Questions go in
[Discussions](https://github.com/umeshtharukaofficial/knownAt/discussions).
Documentation lives at
[umeshtharukaofficial.github.io/knownAt](https://umeshtharukaofficial.github.io/knownAt/).

## Contributors

[![knownAt
contributors](https://contrib.rocks/image?repo=umeshtharukaofficial/knownAt)](https://github.com/umeshtharukaofficial/knownAt/graphs/contributors)

## Python

A Python port lives in
[`python/`](https://github.com/umeshtharukaofficial/knownAt/tree/main/python)
in this repository:

``` bash
pip install knownat
```

It mirrors the R semantics: `pit_view`, `pit_build`, `pit_sum`,
`pit_mean`, `pit_count`, `pit_min`, `pit_max`, `pit_first` and
`pit_last` for pandas, with the same dual-clock eligibility rule and
audit diagnostics.
