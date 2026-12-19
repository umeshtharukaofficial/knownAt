validate_feature_specs <- function(features, view, spine_names) {
  if (!is.list(features) || length(features) == 0L) {
    knownat_abort("`features` must be a non-empty named list of feature specifications.")
  }
  feature_names <- names(features)
  if (is.null(feature_names) || anyNA(feature_names) ||
      any(!nzchar(feature_names)) || anyDuplicated(feature_names)) {
    knownat_abort(
      "`features` must have unique, non-empty names.",
      class = "knownat_name_error"
    )
  }
  collisions <- intersect(feature_names, spine_names)
  if (length(collisions)) {
    knownat_abort(
      sprintf(
        "Feature names must not replace spine columns: %s.",
        paste(sprintf("`%s`", collisions), collapse = ", ")
      ),
      class = "knownat_name_error"
    )
  }

  numeric_ops <- c("sum", "mean", "min", "max")
  for (i in seq_along(features)) {
    feature <- features[[i]]
    name <- feature_names[[i]]
    if (!inherits(feature, "pit_feature")) {
      knownat_abort(sprintf("Feature `%s` was not created by a `pit_*()` constructor.", name))
    }
    if (!is.null(feature$column) && !(feature$column %in% names(view$data))) {
      knownat_abort(
        sprintf("Feature `%s` refers to missing source column `%s`.", name, feature$column),
        class = "knownat_name_error"
      )
    }
    if (!is.null(feature$column)) {
      assert_vector_column(
        view$data[[feature$column]],
        sprintf("source column `%s`", feature$column),
        nrow(view$data)
      )
    }
    if (feature$op %in% numeric_ops) {
      values <- view$data[[feature$column]]
      if (!(is.numeric(values) || is.logical(values)) ||
          inherits(values, "Date") || inherits(values, "POSIXct")) {
        knownat_abort(
          sprintf("Feature `%s` requires a numeric or logical source column.", name)
        )
      }
    }
    if (feature$op %in% c("first", "last")) {
      values <- view$data[[feature$column]]
      if (!is.atomic(values) || !is.null(dim(values)) || is.raw(values)) {
        knownat_abort(
          sprintf(
            "Feature `%s` requires a supported one-dimensional atomic source column.",
            name
          )
        )
      }
      tie_name <- feature$tie_by %||% view$row_id
      if (!is.null(tie_name)) {
        if (!(tie_name %in% names(view$data))) {
          knownat_abort(
            sprintf("Feature `%s` refers to missing tie column `%s`.", name, tie_name),
            class = "knownat_name_error"
          )
        }
        if (is.null(key_kind(view$data[[tie_name]]))) {
          knownat_abort(sprintf("Tie column `%s` has an unsupported type.", tie_name))
        }
        assert_vector_column(
          view$data[[tie_name]],
          sprintf("tie column `%s`", tie_name),
          nrow(view$data)
        )
      }
    }
  }
  invisible(TRUE)
}

validate_view_rows <- function(view, strict) {
  data <- view$data
  event <- data[[view$event_time]]
  known <- data[[view$known_time]]

  key_valid <- valid_key_frame(data, view$key)
  event_valid <- check_finite_time(event)
  known_valid <- check_finite_time(known)
  valid <- key_valid & event_valid & known_valid
  invalid_count <- sum(!valid)

  if (invalid_count && strict) {
    knownat_abort(
      sprintf(
        "The event view contains %s row(s) with missing or non-finite keys/clocks.",
        invalid_count
      ),
      class = "knownat_validation_error"
    )
  }
  if (invalid_count && !strict) {
    knownat_warn(
      sprintf("Excluded %s invalid event-view row(s).", invalid_count)
    )
  }

  valid_data <- data[valid, , drop = FALSE]
  if (!is.null(view$row_id)) {
    row_id <- valid_data[[view$row_id]]
    if (anyNA(row_id)) {
      knownat_abort("`row_id` contains missing values.")
    }
    row_key <- canonical_key(row_id)
    entity_key <- canonical_composite_key(valid_data, view$key)
    combined <- paste0(
      nchar(entity_key, type = "bytes"), ":", entity_key,
      nchar(row_key, type = "bytes"), ":", row_key
    )
    if (!isTRUE(view$revisions) && anyDuplicated(combined)) {
      knownat_abort(
        "`row_id` must be unique within each entity key.",
        class = "knownat_validation_error"
      )
    }
  }

  list(
    data = valid_data,
    invalid_count = invalid_count,
    duplicate_count = if (requireNamespace("data.table", quietly = TRUE)) {
      sum(duplicated(data.table::as.data.table(valid_data)))
    } else {
      sum(duplicated(valid_data))
    },
    preknown_count = if (nrow(valid_data)) {
      sum(
        time_to_seconds(valid_data[[view$known_time]]) <
          time_to_seconds(valid_data[[view$event_time]])
      )
    } else {
      0L
    }
  )
}

validate_spine_rows <- function(spine, at_name, by_name, strict) {
  at <- spine[[at_name]]
  key_valid <- valid_key_frame(spine, by_name)
  at_valid <- check_finite_time(at)
  valid <- key_valid & at_valid
  invalid_count <- sum(!valid)
  if (invalid_count && strict) {
    knownat_abort(
      sprintf(
        "The spine contains %s row(s) with missing or non-finite keys/prediction times.",
        invalid_count
      )
    )
  }
  if (invalid_count && !strict) {
    knownat_warn(
      sprintf("Retained %s invalid spine row(s) with empty feature values.", invalid_count)
    )
  }
  list(valid = valid, invalid_count = invalid_count)
}

empty_feature_vector <- function(feature, source, n) {
  switch(
    feature$op,
    count = integer(n),
    sum = numeric(n),
    mean = rep(NA_real_, n),
    median = rep(NA_real_, n),
    sd = rep(NA_real_, n),
    distinct = integer(n),
    recency = rep(NA_real_, n),
    min = rep(NA_real_, n),
    max = rep(NA_real_, n),
    first = typed_missing(source[[feature$column]], n),
    last = typed_missing(source[[feature$column]], n),
    knownat_abort(sprintf("Unknown feature operation `%s`.", feature$op))
  )
}

aggregate_numeric_feature <- function(values, op, na_rm) {
  if (!length(values)) {
    return(if (identical(op, "sum")) 0 else NA_real_)
  }
  if (!na_rm && anyNA(values)) {
    return(NA_real_)
  }
  if (na_rm) {
    values <- values[!is.na(values)]
  }
  if (!length(values)) {
    return(if (identical(op, "sum")) 0 else NA_real_)
  }
  switch(
    op,
    sum = sum(values),
    mean = mean(values),
    min = min(values),
    max = max(values),
    median = stats::median(values),
    sd = if (length(values) < 2L) NA_real_ else stats::sd(values),
    knownat_abort(sprintf("Unknown numeric feature operation `%s`.", op))
  )
}

resolve_ordered_index <- function(indices, feature, view, event_seconds,
                                  known_seconds, feature_name, spine_row) {
  if (!length(indices)) {
    return(NA_integer_)
  }
  values <- view$data[[feature$column]]
  if (feature$na_rm) {
    indices <- indices[!is.na(values[indices])]
    if (!length(indices)) {
      return(NA_integer_)
    }
  }

  is_first <- identical(feature$op, "first")
  extrema <- if (is_first) min else max
  label <- if (is_first) "earliest" else "latest"

  target_event <- extrema(event_seconds[indices])
  indices <- indices[event_seconds[indices] == target_event]
  target_known <- extrema(known_seconds[indices])
  indices <- indices[known_seconds[indices] == target_known]
  if (length(indices) == 1L) {
    return(indices)
  }

  tie_name <- feature$tie_by %||% view$row_id
  if (is.null(tie_name)) {
    knownat_abort(
      sprintf(
        "Feature `%s` has an unresolved %s-row tie at spine row %s; supply `tie_by` or `row_id`.",
        feature_name,
        label,
        spine_row
      ),
      class = "knownat_tie_error"
    )
  }
  tie_values <- deterministic_order_value(view$data[[tie_name]][indices])
  if (anyNA(tie_values)) {
    knownat_abort(
      sprintf(
        "Tie column `%s` is missing for the %s candidates of feature `%s`.",
        tie_name,
        label,
        feature_name
      ),
      class = "knownat_tie_error"
    )
  }
  ordered <- order(tie_values, decreasing = !is_first, method = "radix")
  top <- tie_values[ordered[[1L]]]
  if (sum(tie_values == top) != 1L) {
    knownat_abort(
      sprintf(
        "Tie column `%s` does not uniquely order feature `%s` at spine row %s.",
        tie_name,
        feature_name,
        spine_row
      ),
      class = "knownat_tie_error"
    )
  }
  indices[ordered[[1L]]]
}

new_build_plan <- function(view, at_name, by_name, features,
                           safety_lag_seconds) {
  feature_table <- data.frame(
    feature = names(features),
    operation = vapply(features, `[[`, character(1L), "op"),
    column = vapply(
      features,
      function(x) x$column %||% "<rows>",
      character(1L)
    ),
    window = vapply(
      features,
      function(x) format_duration_seconds(x$window_seconds),
      character(1L)
    ),
    stringsAsFactors = FALSE
  )
  structure(
    list(
      version = "0.1.0",
      view = view$name,
      source_rows = nrow(view$data),
      source_key = view$key,
      spine_key = by_name,
      event_time = view$event_time,
      known_time = view$known_time,
      prediction_time = at_name,
      safety_lag_seconds = safety_lag_seconds,
      interval = "(at - window, at]",
      features = feature_table
    ),
    class = "pit_plan"
  )
}

#' Build point-in-time correct features
#'
#' For each spine row, `pit_build()` includes only source rows whose entity key
#' matches, event time is no later than the prediction time, known time is no
#' later than the prediction time minus `safety_lag`, and event time falls in
#' the feature's optional `(at - window, at]` interval.
#'
#' @param spine A data frame with one row per historical prediction or label.
#' @param view A [pit_view()] object, or a named list of views. With
#'   multiple views, `features` is a named list of feature lists (one per
#'   view) and output columns are prefixed `<view>_<feature>`.
#' @param at Bare prediction-time column name in `spine`, or one string.
#' @param features A named list of specifications created by `pit_sum()`,
#'   `pit_mean()`, `pit_count()`, `pit_min()`, `pit_max()`, `pit_first()`, or
#'   `pit_last()`.
#' @param by Bare entity-key column(s) in `spine`, `c(...)` for composite
#'   keys, or string(s). Defaults to the view's key column name(s). With
#'   multiple views, a named list of per-view `by` values.
#' @param safety_lag Non-negative fixed duration subtracted from each prediction
#'   time before applying the known-time cutoff.
#' @param strict If `TRUE`, fail on missing/non-finite keys or clocks. If
#'   `FALSE`, invalid source rows are excluded and invalid spine rows receive
#'   empty feature values.
#' @return A `pit_result`, which is a data-frame subclass containing all spine
#'   rows in their original order plus the requested features.
#' @export
pit_build <- function(spine, view, at, features, by = NULL, safety_lag = 0,
                      strict = TRUE) {
  if (inherits(view, "pit_view")) {
    at_name <- resolve_data_column(substitute(at), as.data.frame(spine),
                                   "at", parent.frame())
    if (is.null(substitute(by))) {
      return(pit_build_one(spine, view, at_name, features,
                           safety_lag = safety_lag, strict = strict))
    }
    by_names <- resolve_key_columns(substitute(by), as.data.frame(spine),
                                    "by", parent.frame())
    return(pit_build_one(spine, view, at_name, features, by = by_names,
                         safety_lag = safety_lag, strict = strict))
  }
  if (!is.list(view) || !length(view) || is.null(names(view)) ||
      any(!nzchar(names(view))) ||
      !all(vapply(view, inherits, logical(1), "pit_view"))) {
    knownat_abort("`view` must be created by `pit_view()` or a named list of views.")
  }
  assert_data_frame(spine, "spine")
  env <- parent.frame()
  at_name <- resolve_data_column(substitute(at), as.data.frame(spine), "at", env)
  unknown <- setdiff(names(features), names(view))
  if (length(unknown)) {
    knownat_abort(sprintf("Features given for unknown view(s): %s.",
                          paste(unknown, collapse = ", ")))
  }
  result <- spine
  audits <- list()
  plans <- list()
  for (view_name in names(view)) {
    view_features <- features[[view_name]]
    if (!length(view_features)) {
      knownat_abort(sprintf("No features given for view `%s`.", view_name))
    }
    prefixed <- view_features
    names(prefixed) <- paste0(view_name, "_", names(view_features))
    view_by <- if (is.list(by)) by[[view_name]] else by
    if (is.null(view_by)) {
      result <- pit_build_one(result, view[[view_name]], at_name, prefixed,
                              safety_lag = safety_lag, strict = strict)
    } else {
      result <- pit_build_one(result, view[[view_name]], at_name, prefixed,
                              by = view_by, safety_lag = safety_lag,
                              strict = strict)
    }
    audits[[view_name]] <- attr(result, "knownat_audit", exact = TRUE)
    plans[[view_name]] <- attr(result, "knownat_plan", exact = TRUE)
  }
  attr(result, "knownat_audit") <- structure(
    list(views = audits, spine_rows = nrow(spine),
         output_rows = nrow(result), strict = strict),
    class = "pit_audit"
  )
  attr(result, "knownat_plan") <- structure(
    list(views = plans, prediction_time = at_name,
         safety_lag_seconds = parse_duration_seconds(
           safety_lag, arg = "safety_lag", allow_zero = TRUE)),
    class = "pit_plan"
  )
  result
}

pit_build_one <- function(spine, view, at, features, by = NULL,
                          safety_lag = 0, strict = TRUE) {
  assert_data_frame(spine, "spine")
  if (!inherits(view, "pit_view")) {
    knownat_abort("`view` must be created by `pit_view()`.")
  }
  assert_flag(strict, "strict")
  env <- parent.frame()
  spine_copy <- as.data.frame(spine, stringsAsFactors = FALSE, optional = TRUE)
  assert_column_names(spine_copy, "spine")
  at_name <- resolve_data_column(substitute(at), spine_copy, "at", env)

  by_expr <- substitute(by)
  if (is.null(by_expr)) {
    if (!all(view$key %in% names(spine_copy))) {
      knownat_abort(
        sprintf("Spine key `%s` was not found; supply `by`.",
                paste(view$key, collapse = ", ")),
        class = "knownat_name_error"
      )
    }
    by_name <- view$key
  } else {
    by_name <- resolve_key_columns(by_expr, spine_copy, "by", env)
  }
  if (at_name %in% by_name) {
    knownat_abort("`at` and `by` must select different spine columns.")
  }
  if (length(by_name) != length(view$key)) {
    knownat_abort("`by` must have the same number of columns as the view key.")
  }

  assert_vector_column(
    spine_copy[[at_name]], sprintf("`at` column `%s`", at_name), nrow(spine_copy)
  )
  for (col in by_name) {
    assert_vector_column(
      spine_copy[[col]], sprintf("`by` column `%s`", col), nrow(spine_copy)
    )
  }

  at_kind <- time_kind(spine_copy[[at_name]])
  if (is.null(at_kind) || !identical(at_kind, view$time_kind)) {
    knownat_abort(
      "Prediction, event, and known clocks must all be Date or all be POSIXct.",
      class = "knownat_time_error"
    )
  }
  source_key_kind <- vapply(view$key, function(col) {
    key_kind(view$data[[col]]) %||% ""
  }, character(1))
  spine_key_kind <- vapply(by_name, function(col) {
    key_kind(spine_copy[[col]]) %||% ""
  }, character(1))
  if (!identical(unname(source_key_kind), unname(spine_key_kind))) {
    knownat_abort(
      sprintf(
        "Spine key `%s` and source key `%s` have incompatible types.",
        paste(by_name, collapse = ", "),
        paste(view$key, collapse = ", ")
      )
    )
  }

  validate_feature_specs(features, view, names(spine_copy))
  lag_seconds <- parse_duration_seconds(
    safety_lag,
    arg = "safety_lag",
    allow_zero = TRUE
  )
  if (identical(at_kind, "Date")) {
    durations <- c(
      lag_seconds,
      unlist(lapply(features, `[[`, "window_seconds"), use.names = FALSE)
    )
    if (length(durations) && any(durations %% 86400 != 0)) {
      knownat_abort(
        "Date clocks require whole-day windows and safety lags.",
        class = "knownat_window_error"
      )
    }
  }

  prepared <- validate_view_rows(view, strict)
  build_view <- view
  build_view$data <- prepared$data
  spine_validation <- validate_spine_rows(spine_copy, at_name, by_name, strict)

  source <- build_view$data
  source_key <- canonical_composite_key(source, build_view$key)
  spine_key <- canonical_composite_key(spine_copy, by_name)
  groups <- split(seq_len(nrow(source)), source_key, drop = TRUE)
  event_seconds <- time_to_seconds(source[[build_view$event_time]])
  known_seconds <- time_to_seconds(source[[build_view$known_time]])
  at_seconds <- time_to_seconds(spine_copy[[at_name]])

  output <- spine_copy
  feature_output <- lapply(
    features,
    empty_feature_vector,
    source = source,
    n = nrow(spine_copy)
  )
  names(feature_output) <- names(features)

  feature_eligible_pairs <- integer(length(features))
  feature_empty_rows <- integer(length(features))
  candidate_pairs <- 0L
  not_known_pairs <- 0L
  future_event_pairs <- 0L
  unmatched_spine_rows <- 0L

  for (i in seq_len(nrow(spine_copy))) {
    if (!spine_validation$valid[[i]]) {
      feature_empty_rows <- feature_empty_rows + 1L
      next
    }
    candidates <- groups[[spine_key[[i]]]]
    if (is.null(candidates) || !length(candidates)) {
      unmatched_spine_rows <- unmatched_spine_rows + 1L
      feature_empty_rows <- feature_empty_rows + 1L
      next
    }
    candidate_pairs <- candidate_pairs + length(candidates)
    cutoff <- at_seconds[[i]] - lag_seconds
    known_ok <- known_seconds[candidates] <= cutoff
    not_known_pairs <- not_known_pairs + sum(!known_ok)
    candidates <- candidates[known_ok]
    if (!length(candidates)) {
      feature_empty_rows <- feature_empty_rows + 1L
      next
    }
    event_ok <- event_seconds[candidates] <= at_seconds[[i]]
    future_event_pairs <- future_event_pairs + sum(!event_ok)
    base_indices <- candidates[event_ok]
    if (isTRUE(view$revisions) && length(base_indices)) {
      row_ids <- canonical_key(source[[view$row_id]])
      keep <- integer(0)
      for (rid in unique(row_ids[base_indices])) {
        same <- base_indices[row_ids[base_indices] == rid]
        latest <- max(known_seconds[same])
        winners <- same[known_seconds[same] == latest]
        if (length(winners) > 1L) {
          knownat_abort(sprintf(
            "Ambiguous revision tie for row_id %s.", rid))
        }
        keep <- c(keep, winners)
      }
      base_indices <- sort(keep)
    }

    for (j in seq_along(features)) {
      feature <- features[[j]]
      indices <- base_indices
      if (!is.null(feature$window_seconds) && length(indices)) {
        lower <- at_seconds[[i]] - feature$window_seconds
        indices <- indices[event_seconds[indices] > lower]
      }
      if (!is.null(feature$calendar_months) && length(indices)) {
        lower <- subtract_calendar_months(at_seconds[[i]],
                                          feature$calendar_months)
        indices <- indices[event_seconds[indices] > lower]
      }
      feature_eligible_pairs[[j]] <-
        feature_eligible_pairs[[j]] + length(indices)
      if (!length(indices)) {
        feature_empty_rows[[j]] <- feature_empty_rows[[j]] + 1L
        next
      }

      if (identical(feature$op, "count")) {
        feature_output[[j]][[i]] <- length(indices)
      } else if (identical(feature$op, "distinct")) {
        vals <- source[[feature$column]][indices]
        if (feature$na_rm) vals <- vals[!is.na(vals)]
        feature_output[[j]][[i]] <- length(unique(vals))
      } else if (identical(feature$op, "recency")) {
        feature_output[[j]][[i]] <- (at_seconds[[i]] - max(event_seconds[indices])) / 86400
      } else if (feature$op %in% c("sum", "mean", "min", "max", "median", "sd")) {
        feature_output[[j]][[i]] <- aggregate_numeric_feature(
          source[[feature$column]][indices],
          feature$op,
          feature$na_rm
        )
      } else if (feature$op %in% c("first", "last")) {
        selected_index <- resolve_ordered_index(
          indices,
          feature,
          build_view,
          event_seconds,
          known_seconds,
          names(features)[[j]],
          i
        )
        if (!is.na(selected_index)) {
          feature_output[[j]][i] <- source[[feature$column]][selected_index]
        }
      }
    }
  }

  for (name in names(feature_output)) {
    output[[name]] <- feature_output[[name]]
  }

  feature_stats <- data.frame(
    feature = names(features),
    eligible_source_pairs = feature_eligible_pairs,
    empty_spine_rows = feature_empty_rows,
    stringsAsFactors = FALSE
  )
  audit <- new_result_audit(
    source_rows = nrow(view$data),
    valid_source_rows = nrow(source),
    invalid_source_rows = prepared$invalid_count,
    duplicate_source_rows = prepared$duplicate_count,
    preknown_source_rows = prepared$preknown_count,
    spine_rows = nrow(spine_copy),
    invalid_spine_rows = spine_validation$invalid_count,
    output_rows = nrow(output),
    unmatched_spine_rows = unmatched_spine_rows,
    candidate_pairs = candidate_pairs,
    excluded_not_known_pairs = not_known_pairs,
    excluded_future_event_pairs = future_event_pairs,
    feature_stats = feature_stats,
    strict = strict
  )
  plan <- new_build_plan(view, at_name, by_name, features, lag_seconds)

  class(output) <- c("pit_result", "data.frame")
  attr(output, "knownat_plan") <- plan
  attr(output, "knownat_audit") <- audit
  output
}

#' @export
print.pit_result <- function(x, ...) {
  print.data.frame(x, ...)
  cat(sprintf(
    "\n<knownAt> %s spine row(s); use pit_audit() for diagnostics.\n",
    nrow(x)
  ))
  invisible(x)
}

#' @export
`[.pit_result` <- function(x, ...) {
  output <- NextMethod("[")
  if (is.data.frame(output)) {
    attr(output, "knownat_plan") <- NULL
    attr(output, "knownat_audit") <- NULL
    class(output) <- setdiff(class(output), "pit_result")
    if (!length(class(output))) {
      class(output) <- "data.frame"
    }
  }
  output
}

#' Explain the build contract
#'
#' @param x A result returned by \code{pit_build()} or a \code{pit_plan}.
#' @return The \code{pit_plan}, invisibly. A single-view plan is a list with:
#' \describe{
#'   \item{version}{Character scalar identifying the plan format.}
#'   \item{view}{Character scalar naming the source view.}
#'   \item{source_rows}{Integer count of source rows.}
#'   \item{source_key}{Character vector of source key columns.}
#'   \item{spine_key}{Character vector of matching spine key columns.}
#'   \item{event_time}{Character source event-time column name.}
#'   \item{known_time}{Character source availability-time column name.}
#'   \item{prediction_time}{Character spine prediction-time column name.}
#'   \item{safety_lag_seconds}{Numeric lag in seconds.}
#'   \item{interval}{Character description of the window boundaries.}
#'   \item{features}{Data frame of feature, operation, column and window
#'     definitions in build order.}
#' }
#' For multiple views, the plan instead contains \code{views}, a named list of
#' single-view plans, plus \code{prediction_time} and \code{safety_lag_seconds}.
#' @examples
#' events <- data.frame(id = 1L, event = as.Date("2026-01-01"),
#'                      known = as.Date("2026-01-02"))
#' view <- pit_view(events, key = id, event_time = event, known_time = known)
#' result <- pit_build(data.frame(id = 1L, at = as.Date("2026-01-03")),
#'                     view, at = at, features = list(n = pit_count()))
#' pit_explain(result)$features
#' @export
pit_explain <- function(x) {
  plan <- if (inherits(x, "pit_plan")) x else attr(x, "knownat_plan", exact = TRUE)
  if (is.null(plan) || !inherits(plan, "pit_plan")) {
    knownat_abort("`x` must be a result from `pit_build()` or a `pit_plan`.")
  }
  print(plan)
  invisible(plan)
}

#' @export
print.pit_plan <- function(x, ...) {
  cat("<pit_plan> point-in-time feature build\n")
  if (!is.null(x$views)) {
    for (view_name in names(x$views)) {
      cat(sprintf("  view `%s`:\n", view_name))
      print(x$views[[view_name]])
    }
    return(invisible(x))
  }
  cat(sprintf("  view:          %s (%s source row(s))\n", x$view, x$source_rows))
  cat(sprintf("  key:           %s -> %s\n", paste(x$source_key, collapse = ", "), paste(x$spine_key, collapse = ", ")))
  cat(sprintf("  clocks:        %s, %s -> %s\n", x$event_time, x$known_time, x$prediction_time))
  cat(sprintf("  safety lag:    %s\n", format_duration_seconds(x$safety_lag_seconds)))
  cat(sprintf("  window rule:   %s\n", x$interval))
  cat("  features:\n")
  print(x$features, row.names = FALSE)
  invisible(x)
}
