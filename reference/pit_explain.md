# Explain the build contract

Explain the build contract

## Usage

``` r
pit_explain(x)
```

## Arguments

- x:

  A result returned by
  [`pit_build()`](https://umeshtharukaofficial.github.io/knownAt/reference/pit_build.md)
  or a `pit_plan`.

## Value

The `pit_plan`, invisibly. A single-view plan is a list with:

- version:

  Character scalar identifying the plan format.

- view:

  Character scalar naming the source view.

- source_rows:

  Integer count of source rows.

- source_key:

  Character vector of source key columns.

- spine_key:

  Character vector of matching spine key columns.

- event_time:

  Character source event-time column name.

- known_time:

  Character source availability-time column name.

- prediction_time:

  Character spine prediction-time column name.

- safety_lag_seconds:

  Numeric lag in seconds.

- interval:

  Character description of the window boundaries.

- features:

  Data frame of feature, operation, column and window definitions in
  build order.

For multiple views, the plan instead contains `views`, a named list of
single-view plans, plus `prediction_time` and `safety_lag_seconds`.

## Examples

``` r
events <- data.frame(id = 1L, event = as.Date("2026-01-01"),
                     known = as.Date("2026-01-02"))
view <- pit_view(events, key = id, event_time = event, known_time = known)
result <- pit_build(data.frame(id = 1L, at = as.Date("2026-01-03")),
                    view, at = at, features = list(n = pit_count()))
pit_explain(result)$features
#> <pit_plan> point-in-time feature build
#>   view:          events (1 source row(s))
#>   key:           id -> id
#>   clocks:        event, known -> at
#>   safety lag:    0 seconds
#>   window rule:   (at - window, at]
#>   features:
#>  feature operation column    window
#>        n     count <rows> unbounded
#>   feature operation column    window
#> n       n     count <rows> unbounded
```
