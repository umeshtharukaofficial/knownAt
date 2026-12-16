# knownAt

[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.24012991.svg)](https://doi.org/10.5281/zenodo.24012991)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![R >= 4.1](https://img.shields.io/badge/R-%3E%3D%204.1-276DC3.svg)](https://www.r-project.org/)
[![R-CMD-check](https://github.com/umeshtharukaofficial/knownAt/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/umeshtharukaofficial/knownAt/actions/workflows/R-CMD-check.yaml)
[![pkgdown](https://github.com/umeshtharukaofficial/knownAt/actions/workflows/pkgdown.yaml/badge.svg)](https://umeshtharukaofficial.github.io/knownAt/)

**Your offline metrics are lying to you if your features use facts that had
not arrived yet.**

`knownAt` builds leakage-resistant historical features for machine-learning
training data. It keeps two clocks separate:

* **event time** - when a fact happened;
* **known time** - when that fact became available to the modelling system.

A feature row is eligible for a prediction made at time `t` only when:

```
entity keys match
event_time <= t
known_time <= t - safety_lag
event_time > t - window       # when a window is supplied
```

The bounded interval is therefore `(t - window, t]`. Durations are fixed:
one day means exactly 86,400 seconds for `POSIXct` data.

## Why two clocks matter

A transaction may happen on Monday but arrive in the warehouse on Thursday.
A model prediction made on Tuesday must not use it, even though its event date
is Monday. Joining on event time alone silently leaks information from the
future.

| | Event-time-only | Dual-clock (`knownAt`) |
| --- | --- | --- |
| Eligibility check | `event_time <= t` (plus entity key and window) | `event_time <= t` **and** `known_time <= t - safety_lag` (plus entity key and window) |
| What it asks | Did the fact happen by prediction time `t`? | Did the fact happen by `t`, and had it actually arrived by `t`? |
| What leaks | Facts that happened before `t` but only became available after `t` | Nothing on either clock: late-arriving facts are excluded until they are known |
| When they disagree | A fact with `event_time <= t` but `known_time > t - safety_lag` is included | The same fact is excluded from the row at `t` and becomes eligible only for later prediction times |

## Install

From GitHub:

```r
# install.packages("remotes")
remotes::install_github("umeshtharukaofficial/knownAt")
```

Or install the source archive:

```r
install.packages(
  "knownAt_0.1.0.tar.gz",
  repos = NULL,
  type = "source"
)
```

Version 0.1 requires R 4.1 or newer and has no required runtime package
dependencies.

## Quick start

```r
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

The `1000` transaction is excluded from the first label row because it was not
known until January 5. It becomes eligible for the second label row.

## Version 0.1 scope

Version 0.1 deliberately supports one event view, one entity key, in-memory
`data.frame`-compatible inputs, immutable fact rows, and fixed duration windows
in seconds, minutes, hours, days, or weeks. A `data.table` is accepted without
being modified by reference; the result is returned as a data-frame subclass.

The plan and audit describe the complete build result. Subsetting a
`pit_result` therefore returns an ordinary data frame and removes those
diagnostic attributes; rebuild after downstream transformations when new
diagnostics are required.

Corrections/revisions, multiple views, compound entity keys, calendar-month
windows, SQL compilation, DuckDB, and online serving are planned extensions,
not implied by the 0.1 API.

## The research behind it

knownAt comes with a published empirical study, *Quantifying Hidden Temporal
Leakage in Machine Learning: An Empirical Evaluation of Dual-Clock
Point-in-Time Feature Engineering* (open access, CC BY 4.0,
[DOI 10.5281/zenodo.24012991](https://doi.org/10.5281/zenodo.24012991),
indexed on Google Scholar).

Across 36 simulated datasets in finance, healthcare and retail
(12 replications per domain, three model families):

| Finding | Result |
| --- | --- |
| Prediction rows changed by event-time-only filtering vs dual-clock | 43.9% to 47.5% |
| Mean offline AUROC optimism from the leakage | about 0.011 |
| Logistic regression AUROC gap, finance | 0.0086 |
| Logistic regression AUROC gap, healthcare | 0.0195 |
| Logistic regression AUROC gap, retail | 0.0058 |

Every 95% interval excluded zero. Filtering on event time alone is not a
rounding error - it changes nearly half your training rows and inflates the
score you report.

## Citation

If knownAt or the study helps your work, please cite the paper. GitHub shows
a ready-made citation under **Cite this repository**, or use the DOI:
[10.5281/zenodo.24012991](https://doi.org/10.5281/zenodo.24012991).

A star helps other ML practitioners find this before their next model ships
with leaked features.

## Development

```r
devtools::test()
devtools::check()
```

The delivered implementation passed a base-R integration run plus 35 test
blocks and 134 expectations in R 4.3.0. A native `R CMD check --as-cran` is
still required on standard R installations before submission.

Before publishing, ensure `R CMD check --as-cran` passes cleanly.

## Contributing

Contributions are welcome - start with a
[good first issue](https://github.com/umeshtharukaofficial/knownAt/labels/good%20first%20issue)
and see [CONTRIBUTING.md](CONTRIBUTING.md). Questions go in
[Discussions](https://github.com/umeshtharukaofficial/knownAt/discussions).
Documentation lives at
[umeshtharukaofficial.github.io/knownAt](https://umeshtharukaofficial.github.io/knownAt/).

## Contributors

<a href="https://github.com/umeshtharukaofficial/knownAt/graphs/contributors">
  <img src="https://contrib.rocks/image?repo=umeshtharukaofficial/knownAt" alt="knownAt contributors" />
</a>
