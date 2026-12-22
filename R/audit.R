audit_check <- function(check, status, violations, detail) {
  data.frame(
    check = check,
    status = status,
    violations = as.integer(violations),
    detail = detail,
    stringsAsFactors = FALSE
  )
}

status_for_count <- function(count, zero_status = "pass", nonzero_status = "warn") {
  if (count == 0L) zero_status else nonzero_status
}

new_result_audit <- function(source_rows, valid_source_rows,
                             invalid_source_rows, duplicate_source_rows,
                             preknown_source_rows, spine_rows,
                             invalid_spine_rows, output_rows,
                             unmatched_spine_rows, candidate_pairs,
                             excluded_not_known_pairs,
                             excluded_future_event_pairs, feature_stats,
                             strict) {
  checks <- do.call(
    rbind,
    list(
      audit_check(
        "event_time_cutoff",
        "pass",
        0L,
        "Every used row satisfied event_time <= prediction time."
      ),
      audit_check(
        "known_time_cutoff",
        "pass",
        0L,
        "Every used row satisfied known_time <= prediction time - safety lag."
      ),
      audit_check(
        "spine_row_preservation",
        status_for_count(abs(output_rows - spine_rows), nonzero_status = "fail"),
        abs(output_rows - spine_rows),
        sprintf("Input spine rows: %s; output rows: %s.", spine_rows, output_rows)
      ),
      audit_check(
        "invalid_source_rows",
        status_for_count(invalid_source_rows),
        invalid_source_rows,
        "Rows with missing/non-finite keys or clocks are invalid."
      ),
      audit_check(
        "invalid_spine_rows",
        status_for_count(invalid_spine_rows),
        invalid_spine_rows,
        "Invalid spine rows are retained only when strict = FALSE."
      ),
      audit_check(
        "possible_duplicate_source_rows",
        status_for_count(duplicate_source_rows),
        duplicate_source_rows,
        "Exact duplicate physical rows are not silently deduplicated."
      ),
      audit_check(
        "preknown_source_rows",
        status_for_count(
          preknown_source_rows,
          zero_status = "pass",
          nonzero_status = "info"
        ),
        preknown_source_rows,
        "Rows known before their event time remain protected by the event-time cutoff."
      ),
      audit_check(
        "unmatched_spine_keys",
        status_for_count(unmatched_spine_rows),
        unmatched_spine_rows,
        "Spine rows with no matching source key receive empty feature values."
      )
    )
  )

  structure(
    list(
      checks = checks,
      build = list(
        strict = strict,
        source_rows = source_rows,
        valid_source_rows = valid_source_rows,
        spine_rows = spine_rows,
        output_rows = output_rows,
        candidate_pairs = candidate_pairs,
        excluded_not_known_pairs = excluded_not_known_pairs,
        excluded_future_event_pairs = excluded_future_event_pairs
      ),
      features = feature_stats
    ),
    class = "pit_audit"
  )
}

#' Inspect knownAt validation and eligibility diagnostics
#'
#' `pit_audit()` reports checks performed by a knownAt build. It is an
#' eligibility and validation diagnostic, not proof that every part of an
#' arbitrary modelling pipeline is leakage-free.
#'
#' @param x A [pit_view()] or the result of [pit_build()].
#' @param ... Reserved for future methods.
#' @return A `pit_audit` object containing a check table and supporting counts.
#' @export
pit_audit <- function(x, ...) {
  UseMethod("pit_audit")
}

#' @export
pit_audit.pit_result <- function(x, ...) {
  audit <- attr(x, "knownat_audit", exact = TRUE)
  if (is.null(audit) || !inherits(audit, "pit_audit")) {
    knownat_abort(
      "The build diagnostics are unavailable, possibly because attributes were removed."
    )
  }
  audit
}

#' @export
pit_audit.pit_view <- function(x, ...) {
  data <- x$data
  key_valid <- valid_key_frame(data, x$key)
  event_valid <- check_finite_time(data[[x$event_time]])
  known_valid <- check_finite_time(data[[x$known_time]])
  invalid <- sum(!(key_valid & event_valid & known_valid))
  complete <- key_valid & event_valid & known_valid
  duplicate_count <- sum(duplicated(data[complete, , drop = FALSE]))
  preknown <- if (any(complete)) {
    sum(
      time_to_seconds(data[[x$known_time]][complete]) <
        time_to_seconds(data[[x$event_time]][complete])
    )
  } else {
    0L
  }

  row_id_issues <- 0L
  if (!is.null(x$row_id)) {
    ids <- data[[x$row_id]][complete]
    if (anyNA(ids)) {
      row_id_issues <- row_id_issues + sum(is.na(ids))
    }
    if (length(ids)) {
      encoded_ids <- canonical_key(ids)
      encoded_keys <- canonical_composite_key(data[complete, , drop = FALSE], x$key)
      pairs <- paste0(
        nchar(encoded_keys, type = "bytes"), ":", encoded_keys,
        nchar(encoded_ids, type = "bytes"), ":", encoded_ids
      )
      row_id_issues <- row_id_issues + sum(duplicated(pairs))
    }
  }

  checks <- do.call(
    rbind,
    list(
      audit_check(
        "valid_keys_and_clocks",
        status_for_count(invalid),
        invalid,
        "Keys and both clocks should be present and finite."
      ),
      audit_check(
        "possible_duplicate_source_rows",
        status_for_count(duplicate_count),
        duplicate_count,
        "Exact duplicate rows remain separate facts in version 0.1."
      ),
      audit_check(
        "row_id_contract",
        status_for_count(row_id_issues, zero_status = "pass"),
        row_id_issues,
        if (is.null(x$row_id)) {
          "No row_id was declared; pit_last() may need tie_by."
        } else {
          "Declared row identifiers must be present and unique within entity."
        }
      ),
      audit_check(
        "preknown_source_rows",
        status_for_count(preknown, zero_status = "pass", nonzero_status = "info"),
        preknown,
        "Pre-known future events are excluded until their event time."
      )
    )
  )
  structure(
    list(
      checks = checks,
      build = list(source_rows = nrow(data)),
      features = NULL
    ),
    class = "pit_audit"
  )
}

pit_audit.default <- function(x, ...) {
  knownat_abort("`x` must be a `pit_view` or a result from `pit_build()`.")
}

#' @export
print.pit_audit <- function(x, ...) {
  cat("<pit_audit> validation and eligibility diagnostics\n")
  print(x$checks, row.names = FALSE, right = FALSE)
  if (!is.null(x$build$candidate_pairs)) {
    cat("\nBuild counts:\n")
    counts <- data.frame(
      metric = c(
        "source_rows", "valid_source_rows", "spine_rows", "output_rows",
        "candidate_pairs", "excluded_not_known_pairs",
        "excluded_future_event_pairs"
      ),
      value = unlist(x$build[c(
        "source_rows", "valid_source_rows", "spine_rows", "output_rows",
        "candidate_pairs", "excluded_not_known_pairs",
        "excluded_future_event_pairs"
      )], use.names = FALSE),
      stringsAsFactors = FALSE
    )
    print(counts, row.names = FALSE, right = FALSE)
  }
  if (!is.null(x$features)) {
    cat("\nFeature coverage:\n")
    print(x$features, row.names = FALSE, right = FALSE)
  }
  invisible(x)
}

#' Plot method for pit_audit results
#' @param x A `pit_audit` object.
#' @param ... Passed to [graphics::barplot()].
#' @return Invisibly, the check table.
#' @export
plot.pit_audit <- function(x, ...) {
  checks <- x$checks
  counts <- checks$violations
  names(counts) <- checks$check
  graphics::barplot(counts, las = 2, main = "knownAt audit checks",
                    ylab = "count", ...)
  invisible(checks)
}

html_escape <- function(x) {
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  x <- gsub(">", "&gt;", x, fixed = TRUE)
  x
}

#' Write a single-file HTML audit report
#'
#' @param x A `pit_audit` object, or a result of [pit_build()].
#' @param file Output HTML file path.
#' @param title Report title.
#' @return Invisibly, the file path.
#' @examples
#' events <- data.frame(id = 1L, event = as.Date("2026-01-01"),
#'                      known = as.Date("2026-01-02"))
#' view <- pit_view(events, id, event, known)
#' report <- tempfile(fileext = ".html")
#' pit_audit_report(view, report)
#' file.exists(report)
#' unlink(report)
#' @export
pit_audit_report <- function(x, file, title = "knownAt audit report") {
  audit <- if (inherits(x, "pit_audit")) x else pit_audit(x)
  checks <- audit$checks
  rows <- paste0(
    "<tr><td>", html_escape(checks$check), "</td><td>",
    html_escape(checks$status), "</td><td>", checks$violations,
    "</td><td>", html_escape(checks$detail), "</td></tr>",
    collapse = "\n"
  )
  counts <- ""
  if (!is.null(audit$build$candidate_pairs)) {
    metrics <- c("source_rows", "valid_source_rows", "spine_rows",
                 "output_rows", "candidate_pairs",
                 "excluded_not_known_pairs", "excluded_future_event_pairs")
    counts <- paste0(
      "<h2>Build counts</h2><table>",
      paste0("<tr><td>", metrics, "</td><td>",
             unlist(audit$build[metrics], use.names = FALSE), "</td></tr>",
             collapse = "\n"),
      "</table>"
    )
  }
  html <- paste0(
    "<!DOCTYPE html>\n<html lang=\"en\"><head><meta charset=\"utf-8\">\n",
    "<title>", html_escape(title), "</title>\n",
    "<style>body{font-family:system-ui,sans-serif;margin:2rem}",
    "table{border-collapse:collapse}td,th{border:1px solid #ccc;",
    "padding:.4rem .8rem}</style></head><body>\n",
    "<h1>", html_escape(title), "</h1>\n",
    "<p>Dual-clock eligibility: event_time &lt;= at and ",
    "known_time &lt;= at.</p>\n",
    "<table><tr><th>check</th><th>status</th><th>violations</th>",
    "<th>detail</th></tr>\n", rows, "\n</table>\n", counts,
    "\n<p>Generated by knownAt.</p>\n</body></html>\n"
  )
  writeLines(html, file)
  invisible(file)
}
