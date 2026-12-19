test_that("calendar windows look back whole months", {
  events <- data.frame(
    id = 1L,
    event_time = as.POSIXct(c("2026-01-15", "2026-02-15"), tz = "UTC"),
    known_time = as.POSIXct(c("2026-01-16", "2026-02-16"), tz = "UTC"),
    amount = c(10, 20)
  )
  spine <- data.frame(
    id = 1L,
    at = as.POSIXct("2026-03-01", tz = "UTC")
  )
  view <- pit_view(events, key = id, event_time = event_time,
                   known_time = known_time)
  out <- pit_build(spine, view, at = at, features = list(
    total = pit_sum(amount, "1 calendar month"),
    rows = pit_count("1 calendar quarter")
  ))
  expect_equal(out$total, 20)
  expect_equal(out$rows, 2L)
})

test_that("calendar month subtraction clamps to month end", {
  jan31 <- as.numeric(as.POSIXct("2026-03-31", tz = "UTC"))
  lower <- knownAt:::subtract_calendar_months(jan31, 1L)
  expect_equal(format(as.POSIXct(lower, origin = "1970-01-01", tz = "UTC"),
                      "%Y-%m-%d", tz = "UTC"), "2026-02-28")
})
