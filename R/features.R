new_pit_feature <- function(op, column = NULL, window = NULL, na_rm = TRUE,
                            tie_by = NULL) {
  assert_flag(na_rm, "na_rm")
  structure(
    list(
      op = op,
      column = column,
      window_seconds = if (is.null(parse_calendar_months(window))) {
        parse_duration_seconds(window, arg = "window", allow_null = TRUE)
      } else {
        NULL
      },
      calendar_months = parse_calendar_months(window),
      na_rm = na_rm,
      tie_by = tie_by
    ),
    class = "pit_feature"
  )
}

#' Define a historical sum feature
#'
#' @param column Bare source-column name or a single column-name string.
#' @param window Optional fixed lookback duration. Use a positive number of
#'   seconds, a `difftime`, or a string such as `"30 days"`. `NULL` uses all
#'   eligible history.
#' @param na_rm Whether missing values are removed.
#' @return A feature specification for [pit_build()].
#' @export
pit_sum <- function(column, window = NULL, na_rm = TRUE) {
  new_pit_feature(
    "sum",
    capture_feature_column(substitute(column), "column"),
    window,
    na_rm
  )
}

#' Define a historical mean feature
#'
#' @inheritParams pit_sum
#' @return A feature specification for [pit_build()].
#' @export
pit_mean <- function(column, window = NULL, na_rm = TRUE) {
  new_pit_feature(
    "mean",
    capture_feature_column(substitute(column), "column"),
    window,
    na_rm
  )
}

#' Define a historical row-count feature
#'
#' @param window Optional fixed lookback duration. `NULL` uses all eligible
#'   history.
#' @return A feature specification for [pit_build()].
#' @export
pit_count <- function(window = NULL) {
  new_pit_feature("count", window = window)
}

#' Define a historical minimum feature
#'
#' @inheritParams pit_sum
#' @return A feature specification for [pit_build()].
#' @export
pit_min <- function(column, window = NULL, na_rm = TRUE) {
  new_pit_feature(
    "min",
    capture_feature_column(substitute(column), "column"),
    window,
    na_rm
  )
}

#' Define a historical maximum feature
#'
#' @inheritParams pit_sum
#' @return A feature specification for [pit_build()].
#' @export
pit_max <- function(column, window = NULL, na_rm = TRUE) {
  new_pit_feature(
    "max",
    capture_feature_column(substitute(column), "column"),
    window,
    na_rm
  )
}

#' Define a latest-known historical feature
#'
#' Chooses the eligible row with the greatest event time, then known time, then
#' `tie_by`. If the greatest event and known times are tied without a usable
#' tie-break column, the build fails instead of depending on input row order.
#'
#' @inheritParams pit_sum
#' @param tie_by Optional source column that totally orders clock ties. A
#'   `row_id` supplied to [pit_view()] is used when `tie_by` is omitted.
#' @return A feature specification for [pit_build()].
#' @export
pit_last <- function(column, window = NULL, na_rm = FALSE, tie_by = NULL) {
  tie_expr <- substitute(tie_by)
  tie_name <- if (is.null(tie_expr)) {
    NULL
  } else {
    capture_feature_column(tie_expr, "tie_by", allow_null = TRUE)
  }
  new_pit_feature(
    "last",
    capture_feature_column(substitute(column), "column"),
    window,
    na_rm,
    tie_name
  )
}

#' Define an earliest-known historical feature
#'
#' Chooses the eligible row with the smallest event time, then known time, then
#' `tie_by`. If the earliest event and known times are tied without a usable
#' tie-break column, the build fails instead of depending on input row order.
#'
#' @inheritParams pit_last
#' @return A feature specification for [pit_build()].
#' @examples
#' pit_first(channel, tie_by = transaction_id)
#' @export
pit_first <- function(column, window = NULL, na_rm = FALSE, tie_by = NULL) {
  tie_expr <- substitute(tie_by)
  tie_name <- if (is.null(tie_expr)) {
    NULL
  } else {
    capture_feature_column(tie_expr, "tie_by", allow_null = TRUE)
  }
  new_pit_feature(
    "first",
    capture_feature_column(substitute(column), "column"),
    window,
    na_rm,
    tie_name
  )
}

#' @export
print.pit_feature <- function(x, ...) {
  label <- if (identical(x$op, "count")) {
    "rows"
  } else {
    sprintf("`%s`", x$column)
  }
  cat(
    sprintf(
      "<pit_feature> %s of %s over %s\n",
      x$op,
      label,
      format_duration_seconds(x$window_seconds)
    )
  )
  invisible(x)
}


#' Define a historical median feature
#' @inheritParams pit_sum
#' @return A feature specification for [pit_build()].
#' @export
pit_median <- function(column, window = NULL, na_rm = TRUE) {
  new_pit_feature("median", capture_feature_column(substitute(column), "column"), window, na_rm)
}

#' Define a historical standard deviation feature
#' @inheritParams pit_sum
#' @return A feature specification for [pit_build()].
#' @export
pit_sd <- function(column, window = NULL, na_rm = TRUE) {
  new_pit_feature("sd", capture_feature_column(substitute(column), "column"), window, na_rm)
}

#' Define a historical distinct-count feature
#' @inheritParams pit_sum
#' @return A feature specification for [pit_build()].
#' @export
pit_distinct <- function(column, window = NULL, na_rm = TRUE) {
  new_pit_feature("distinct", capture_feature_column(substitute(column), "column"), window, na_rm)
}

#' Define a recency feature (days since last eligible event)
#' @param window Optional fixed lookback duration.
#' @return A feature specification for [pit_build()].
#' @export
pit_recency <- function(window = NULL) {
  new_pit_feature("recency", window = window)
}
