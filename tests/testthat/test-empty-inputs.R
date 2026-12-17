test_that("empty spine returns zero-row pit_result with typed feature columns and clean audit", {
  events <- data.frame(
    id = c("A", "A"),
    row_id = 1:2,
    event_at = utc_time(c("2026-01-01 00:00:00", "2026-01-02 00:00:00")),
    known_at = utc_time(c("2026-01-01 00:00:00", "2026-01-02 00:00:00")),
    amount = c(10, 20),
    channel = c("web", "store"),
    tier = factor(c("a", "b"), levels = c("a", "b")),
    stringsAsFactors = FALSE
  )
  spine <- data.frame(
    id = character(0),
    prediction_at = utc_time(character(0)),
    stringsAsFactors = FALSE
  )

  out <- pit_build(
    spine,
    pit_view(events, id, event_at, known_at, row_id = row_id),
    prediction_at,
    features = list(
      n = pit_count(),
      total = pit_sum(amount),
      avg = pit_mean(amount),
      low = pit_min(amount),
      high = pit_max(amount),
      first_ch = pit_first(channel),
      last_ch = pit_last(channel),
      first_tier = pit_first(tier),
      last_tier = pit_last(tier)
    )
  )

  expect_s3_class(out, "pit_result")
  expect_equal(nrow(out), 0L)
  expect_equal(
    names(out),
    c(
      "id", "prediction_at", "n", "total", "avg", "low", "high",
      "first_ch", "last_ch", "first_tier", "last_tier"
    )
  )
  expect_type(out$n, "integer")
  expect_type(out$total, "double")
  expect_type(out$avg, "double")
  expect_type(out$low, "double")
  expect_type(out$high, "double")
  expect_type(out$first_ch, "character")
  expect_type(out$last_ch, "character")
  expect_s3_class(out$first_tier, "factor")
  expect_s3_class(out$last_tier, "factor")
  expect_equal(levels(out$first_tier), c("a", "b"))
  expect_equal(levels(out$last_tier), c("a", "b"))

  audit <- pit_audit(out)
  expect_equal(audit$build$spine_rows, 0L)
  expect_equal(audit$build$output_rows, 0L)
  expect_equal(audit$build$candidate_pairs, 0L)
  expect_equal(
    audit$checks$violations[audit$checks$check == "unmatched_spine_keys"],
    0L
  )
})

test_that("empty event view returns zero for count and sum and typed NA for other features", {
  events <- data.frame(
    id = character(0),
    row_id = integer(0),
    event_at = utc_time(character(0)),
    known_at = utc_time(character(0)),
    amount = numeric(0),
    channel = character(0),
    tier = factor(character(0), levels = c("a", "b")),
    stringsAsFactors = FALSE
  )
  spine <- data.frame(
    id = c("A", "B"),
    prediction_at = rep(utc_time("2026-01-03 00:00:00"), 2),
    stringsAsFactors = FALSE
  )

  view <- pit_view(events, id, event_at, known_at, row_id = row_id)
  expect_s3_class(pit_audit(view), "pit_audit")

  out <- pit_build(
    spine,
    view,
    prediction_at,
    features = list(
      n = pit_count(),
      total = pit_sum(amount),
      avg = pit_mean(amount),
      low = pit_min(amount),
      high = pit_max(amount),
      first_ch = pit_first(channel),
      last_ch = pit_last(channel),
      first_tier = pit_first(tier),
      last_tier = pit_last(tier)
    )
  )

  expect_equal(nrow(out), 2L)
  expect_equal(out$n, c(0L, 0L))
  expect_equal(out$total, c(0, 0))
  expect_identical(out$avg, c(NA_real_, NA_real_))
  expect_identical(out$low, c(NA_real_, NA_real_))
  expect_identical(out$high, c(NA_real_, NA_real_))
  expect_identical(out$first_ch, c(NA_character_, NA_character_))
  expect_identical(out$last_ch, c(NA_character_, NA_character_))
  expect_s3_class(out$first_tier, "factor")
  expect_s3_class(out$last_tier, "factor")
  expect_equal(levels(out$first_tier), c("a", "b"))
  expect_equal(levels(out$last_tier), c("a", "b"))
  expect_true(all(is.na(out$first_tier)))
  expect_true(all(is.na(out$last_tier)))

  audit <- pit_audit(out)
  expect_equal(audit$build$source_rows, 0L)
  expect_equal(
    audit$checks$violations[audit$checks$check == "unmatched_spine_keys"],
    2L
  )
  expect_true(all(audit$features$empty_spine_rows == 2L))
})

test_that("both empty spine and empty event view return zero-row pit_result without error", {
  events <- data.frame(
    id = character(0),
    event_at = utc_time(character(0)),
    known_at = utc_time(character(0)),
    amount = numeric(0),
    channel = character(0),
    stringsAsFactors = FALSE
  )
  spine <- data.frame(
    id = character(0),
    prediction_at = utc_time(character(0)),
    stringsAsFactors = FALSE
  )

  out <- pit_build(
    spine,
    pit_view(events, id, event_at, known_at),
    prediction_at,
    features = list(
      n = pit_count(),
      total = pit_sum(amount),
      avg = pit_mean(amount),
      first_ch = pit_first(channel),
      last_ch = pit_last(channel)
    )
  )

  expect_s3_class(out, "pit_result")
  expect_equal(nrow(out), 0L)
  expect_type(out$n, "integer")
  expect_type(out$total, "double")
  expect_type(out$avg, "double")
  expect_type(out$first_ch, "character")
  expect_type(out$last_ch, "character")
})

test_that("spine keys with no matching records receive empty values without affecting matched keys", {
  events <- data.frame(
    id = c("A", "A"),
    row_id = 1:2,
    event_at = utc_time(c("2026-01-01 00:00:00", "2026-01-02 00:00:00")),
    known_at = utc_time(c("2026-01-01 00:00:00", "2026-01-02 00:00:00")),
    amount = c(10, 20),
    channel = c("web", "store"),
    stringsAsFactors = FALSE
  )
  view <- pit_view(events, id, event_at, known_at, row_id = row_id)
  features <- list(
    n = pit_count(),
    total = pit_sum(amount),
    avg = pit_mean(amount),
    low = pit_min(amount),
    high = pit_max(amount),
    first_ch = pit_first(channel),
    last_ch = pit_last(channel)
  )

  mixed_spine <- data.frame(
    id = c("missing_1", "A", "missing_2"),
    prediction_at = rep(utc_time("2026-01-03 00:00:00"), 3),
    stringsAsFactors = FALSE
  )
  mixed_out <- pit_build(mixed_spine, view, prediction_at, features = features)

  expect_equal(mixed_out$id, c("missing_1", "A", "missing_2"))
  expect_equal(mixed_out$n, c(0L, 2L, 0L))
  expect_equal(mixed_out$total, c(0, 30, 0))
  expect_equal(mixed_out$avg, c(NA_real_, 15, NA_real_))
  expect_equal(mixed_out$low, c(NA_real_, 10, NA_real_))
  expect_equal(mixed_out$high, c(NA_real_, 20, NA_real_))
  expect_equal(mixed_out$first_ch, c(NA_character_, "web", NA_character_))
  expect_equal(mixed_out$last_ch, c(NA_character_, "store", NA_character_))

  mixed_audit <- pit_audit(mixed_out)
  expect_equal(
    mixed_audit$checks$violations[mixed_audit$checks$check == "unmatched_spine_keys"],
    2L
  )

  unmatched_spine <- data.frame(
    id = c("missing_1", "missing_2"),
    prediction_at = rep(utc_time("2026-01-03 00:00:00"), 2),
    stringsAsFactors = FALSE
  )
  unmatched_out <- pit_build(unmatched_spine, view, prediction_at, features = features)
  expect_equal(unmatched_out$n, c(0L, 0L))
  expect_equal(unmatched_out$total, c(0, 0))
  expect_true(all(is.na(unmatched_out$avg)))
  expect_true(all(is.na(unmatched_out$first_ch)))
  expect_equal(
    pit_audit(unmatched_out)$checks$violations[
      pit_audit(unmatched_out)$checks$check == "unmatched_spine_keys"
    ],
    2L
  )
})
