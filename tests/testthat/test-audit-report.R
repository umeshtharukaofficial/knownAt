test_that("pit_audit_report writes a single HTML file", {
  out <- pit_build(canonical_spine(), canonical_view(), at = prediction_at,
                   features = list(total = pit_sum(amount)))
  f <- tempfile(fileext = ".html")
  pit_audit_report(out, f)
  html <- paste(readLines(f), collapse = "\n")
  expect_match(html, "knownAt audit report", fixed = TRUE)
  expect_match(html, "event_time_cutoff", fixed = TRUE)
  expect_match(html, "candidate_pairs", fixed = TRUE)
})
