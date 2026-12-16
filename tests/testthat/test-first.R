test_that("pit_first selects the earliest eligible value across windows and clocks", {
  events <- data.frame(
    id = rep("A", 4),
    row_id = 1:4,
    event_at = utc_time(c(
      "2026-01-01 00:00:00",
      "2026-01-02 00:00:00",
      "2026-01-03 00:00:00",
      "2026-01-04 00:00:00"
    )),
    known_at = utc_time(c(
      "2026-01-04 00:00:00",
      "2026-01-02 00:00:00",
      "2026-01-03 00:00:00",
      "2026-01-04 00:00:00"
    )),
    channel = c("web", "store", "phone", "agent")
  )
  spine <- data.frame(
    id = rep("A", 2),
    prediction_at = utc_time(c("2026-01-03 00:00:00", "2026-01-04 00:00:00"))
  )

  out <- pit_build(
    spine,
    pit_view(events, id, event_at, known_at, row_id = row_id),
    prediction_at,
    features = list(
      first_all = pit_first(channel),
      first_2d = pit_first(channel, window = "2 days")
    )
  )
  expect_equal(out$first_all, c("store", "web"))
  expect_equal(out$first_2d, c("store", "phone"))

  date_events <- data.frame(
    id = c("A", "A"),
    event_at = as.Date(c("2026-01-01", "2026-01-03")),
    known_at = as.Date(c("2026-01-01", "2026-01-03")),
    amount = c(10, 20)
  )
  date_spine <- data.frame(id = "A", prediction_at = as.Date("2026-01-04"))
  date_out <- pit_build(
    date_spine,
    pit_view(date_events, id, event_at, known_at),
    prediction_at,
    features = list(first_amount = pit_first(amount))
  )
  expect_equal(date_out$first_amount, 10)
})

test_that("earliest-value ties break by known_time, tie_by, row_id, and fail when unresolved", {
  events <- data.frame(
    id = c("A", "A"),
    event_at = rep(utc_time("2026-01-01 00:00:00"), 2),
    known_at = rep(utc_time("2026-01-01 01:00:00"), 2),
    value = c("x", "y")
  )
  spine <- data.frame(
    id = "A",
    prediction_at = utc_time("2026-01-02 00:00:00")
  )
  expect_error(
    pit_build(
      spine,
      pit_view(events, id, event_at, known_at),
      prediction_at,
      features = list(earliest = pit_first(value))
    ),
    class = "knownat_tie_error"
  )

  events_known <- events
  events_known$known_at <- utc_time(c("2026-01-01 02:00:00", "2026-01-01 01:00:00"))
  out_known <- pit_build(
    spine,
    pit_view(events_known, id, event_at, known_at),
    prediction_at,
    features = list(earliest = pit_first(value))
  )
  expect_equal(out_known$earliest, "y")

  events_seq <- cbind(events, sequence = c(1, 2))
  build_seq <- function(x) {
    pit_build(
      spine,
      pit_view(x, id, event_at, known_at),
      prediction_at,
      features = list(earliest = pit_first(value, tie_by = sequence))
    )
  }
  expect_equal(build_seq(events_seq)$earliest, "x")
  expect_equal(build_seq(events_seq[2:1, ])$earliest, "x")

  events_row_id <- cbind(events, row_id = c(10L, 20L))
  out_row_id <- pit_build(
    spine,
    pit_view(events_row_id, id, event_at, known_at, row_id = row_id),
    prediction_at,
    features = list(earliest = pit_first(value))
  )
  expect_equal(out_row_id$earliest, "x")

  events_na_tie <- cbind(events, sequence = c(1, NA_real_))
  expect_error(
    pit_build(
      spine,
      pit_view(events_na_tie, id, event_at, known_at),
      prediction_at,
      features = list(earliest = pit_first(value, tie_by = sequence))
    ),
    class = "knownat_tie_error"
  )

  events_dup_tie <- cbind(events, sequence = c(1, 1))
  expect_error(
    pit_build(
      spine,
      pit_view(events_dup_tie, id, event_at, known_at),
      prediction_at,
      features = list(earliest = pit_first(value, tie_by = sequence))
    ),
    class = "knownat_tie_error"
  )
})

test_that("pit_first NA handling and empty windows preserve typed missing values", {
  events <- data.frame(
    id = c("A", "A", "B", "B"),
    row_id = 1:4,
    event_at = utc_time(c(
      "2026-01-01 00:00:00",
      "2026-01-02 00:00:00",
      "2026-01-01 00:00:00",
      "2026-01-02 00:00:00"
    )),
    known_at = utc_time(c(
      "2026-01-01 00:00:00",
      "2026-01-02 00:00:00",
      "2026-01-01 00:00:00",
      "2026-01-02 00:00:00"
    )),
    value = c(NA_real_, 5, NA_real_, NA_real_),
    count_col = c(NA_integer_, 7L, NA_integer_, NA_integer_),
    label = c(NA_character_, "ok", NA_character_, NA_character_),
    stringsAsFactors = FALSE
  )
  spine <- data.frame(
    id = c("A", "B", "C", "A"),
    prediction_at = utc_time(c(
      "2026-01-03 00:00:00",
      "2026-01-03 00:00:00",
      "2026-01-03 00:00:00",
      "2025-12-31 00:00:00"
    ))
  )

  out <- pit_build(
    spine,
    pit_view(events, id, event_at, known_at, row_id = row_id),
    prediction_at,
    features = list(
      first_keep = pit_first(value),
      first_drop = pit_first(value, na_rm = TRUE),
      count_drop = pit_first(count_col, na_rm = TRUE),
      label_drop = pit_first(label, na_rm = TRUE)
    )
  )

  expect_true(is.na(out$first_keep[[1L]]))
  expect_equal(out$first_drop, c(5, NA_real_, NA_real_, NA_real_))
  expect_equal(out$count_drop, c(7L, NA_integer_, NA_integer_, NA_integer_))
  expect_equal(out$label_drop, c("ok", NA_character_, NA_character_, NA_character_))
  expect_type(out$count_drop, "integer")
  expect_type(out$label_drop, "character")
})

test_that("pit_first validates columns and prints clearly", {
  events <- data.frame(
    id = "A",
    event_at = utc_time("2026-01-01 00:00:00"),
    known_at = utc_time("2026-01-01 00:00:00"),
    value = "a",
    raw_value = as.raw(1)
  )
  spine <- data.frame(id = "A", prediction_at = utc_time("2026-01-02 00:00:00"))

  expect_error(
    pit_build(
      spine,
      pit_view(events, id, event_at, known_at),
      prediction_at,
      features = list(earliest = pit_first(raw_value))
    )
  )
  expect_error(
    pit_build(
      spine,
      pit_view(events, id, event_at, known_at),
      prediction_at,
      features = list(earliest = pit_first(value, tie_by = missing_col))
    ),
    class = "knownat_name_error"
  )
  expect_output(
    print(pit_first(amount, "7 days")),
    "<pit_feature> first of `amount` over 1 week"
  )
})
