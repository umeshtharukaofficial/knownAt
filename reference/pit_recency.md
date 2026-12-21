# Define a recency feature (days since last eligible event)

Define a recency feature (days since last eligible event)

## Usage

``` r
pit_recency(window = NULL)
```

## Arguments

- window:

  Optional fixed lookback duration.

## Value

A feature specification for
[`pit_build`](https://umeshtharukaofficial.github.io/knownAt/reference/pit_build.md).

## Examples

``` r
events <- data.frame(id = 1L, event = as.Date(c("2026-01-01", "2026-01-03")),
                     known = as.Date(c("2026-01-01", "2026-01-03")))
view <- pit_view(events, key = id, event_time = event, known_time = known)
spine <- data.frame(id = 1L, at = as.Date(c("2026-01-02", "2026-01-06")))
pit_build(spine, view, at = at, features = list(days = pit_recency()))$days
#> [1] 1 3
# 1 3
```
