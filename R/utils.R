`%||%` <- function(x, y) {
  if (is.null(x)) y else x
}

knownat_abort <- function(message, class = "knownat_validation_error") {
  condition <- structure(
    list(message = message, call = NULL),
    class = c(class, "knownat_error", "error", "condition")
  )
  stop(condition)
}

knownat_warn <- function(message, class = "knownat_validation_warning") {
  condition <- structure(
    list(message = message, call = NULL),
    class = c(class, "knownat_warning", "warning", "condition")
  )
  warning(condition)
}

assert_data_frame <- function(x, arg) {
  if (!is.data.frame(x)) {
    knownat_abort(
      sprintf("`%s` must be a data.frame or a data.frame subclass.", arg)
    )
  }
  invisible(TRUE)
}

assert_column_names <- function(x, arg) {
  column_names <- names(x)
  if (is.null(column_names) || anyNA(column_names) ||
      any(!nzchar(column_names)) || anyDuplicated(column_names)) {
    knownat_abort(
      sprintf("`%s` must have unique, non-empty, non-missing column names.", arg),
      class = "knownat_name_error"
    )
  }
  invisible(TRUE)
}

assert_vector_column <- function(x, arg, n, allow_raw = FALSE) {
  valid <- is.atomic(x) && is.null(dim(x)) && length(x) == n
  if (!allow_raw && is.raw(x)) {
    valid <- FALSE
  }
  if (!valid) {
    knownat_abort(
      sprintf("`%s` must be a one-dimensional atomic vector column.", arg),
      class = "knownat_validation_error"
    )
  }
  invisible(TRUE)
}

assert_flag <- function(x, arg) {
  if (!is.logical(x) || length(x) != 1L || is.na(x)) {
    knownat_abort(sprintf("`%s` must be TRUE or FALSE.", arg))
  }
  invisible(TRUE)
}

assert_nonempty_string <- function(x, arg) {
  if (!is.character(x) || length(x) != 1L || is.na(x) || !nzchar(x)) {
    knownat_abort(sprintf("`%s` must be one non-empty string.", arg))
  }
  invisible(TRUE)
}

resolve_data_column <- function(expr, data, arg, env) {
  if (is.character(expr) && length(expr) == 1L && !is.na(expr)) {
    name <- expr
  } else if (is.name(expr)) {
    candidate <- as.character(expr)
    if (candidate %in% names(data)) {
      name <- candidate
    } else {
      value <- try(eval(expr, envir = env), silent = TRUE)
      if (inherits(value, "try-error") || !is.character(value) ||
          length(value) != 1L || is.na(value)) {
        knownat_abort(
          sprintf("`%s` must identify one column in the supplied data.", arg),
          class = "knownat_name_error"
        )
      }
      name <- value
    }
  } else {
    value <- try(eval(expr, envir = env), silent = TRUE)
    if (inherits(value, "try-error") || !is.character(value) ||
        length(value) != 1L || is.na(value)) {
      knownat_abort(
        sprintf("`%s` must be a bare column name or one column-name string.", arg),
        class = "knownat_name_error"
      )
    }
    name <- value
  }

  if (!nzchar(name) || !(name %in% names(data))) {
    knownat_abort(
      sprintf("Column `%s` selected by `%s` was not found.", name, arg),
      class = "knownat_name_error"
    )
  }
  name
}

capture_feature_column <- function(expr, arg, allow_null = FALSE) {
  if (allow_null && is.null(expr)) {
    return(NULL)
  }
  if (is.name(expr)) {
    name <- as.character(expr)
  } else if (is.character(expr) && length(expr) == 1L && !is.na(expr)) {
    name <- expr
  } else {
    knownat_abort(
      sprintf("`%s` must be a bare source-column name or one string.", arg),
      class = "knownat_name_error"
    )
  }
  assert_nonempty_string(name, arg)
  name
}

time_kind <- function(x) {
  if (inherits(x, "Date")) {
    return("Date")
  }
  if (inherits(x, "POSIXct")) {
    return("POSIXct")
  }
  NULL
}

time_to_seconds <- function(x) {
  kind <- time_kind(x)
  if (identical(kind, "Date")) {
    return(as.numeric(x) * 86400)
  }
  if (identical(kind, "POSIXct")) {
    return(as.numeric(x))
  }
  knownat_abort(
    "Time columns must inherit from Date or POSIXct.",
    class = "knownat_time_error"
  )
}

parse_duration_seconds <- function(x, arg, allow_null = FALSE,
                                   allow_zero = FALSE) {
  if (is.null(x)) {
    if (allow_null) {
      return(NULL)
    }
    knownat_abort(
      sprintf("`%s` cannot be NULL.", arg),
      class = "knownat_window_error"
    )
  }

  if (inherits(x, "difftime")) {
    value <- as.numeric(x, units = "secs")
  } else if (is.numeric(x) && length(x) == 1L) {
    value <- as.numeric(x)
  } else if (is.character(x) && length(x) == 1L && !is.na(x)) {
    text <- tolower(trimws(x))
    match <- regexec(
      "^([0-9]+(?:\\.[0-9]+)?)\\s*([[:alpha:]]+)$",
      text,
      perl = TRUE
    )
    parts <- regmatches(text, match)[[1L]]
    if (length(parts) != 3L) {
      knownat_abort(
        sprintf(
          "`%s` must use seconds, minutes, hours, days, or weeks.",
          arg
        ),
        class = "knownat_window_error"
      )
    }
    multiplier <- switch(
      parts[[3L]],
      s =, sec =, secs =, second =, seconds = 1,
      m =, min =, mins =, minute =, minutes = 60,
      h =, hr =, hrs =, hour =, hours = 3600,
      d =, day =, days = 86400,
      w =, week =, weeks = 604800,
      NA_real_
    )
    value <- as.numeric(parts[[2L]]) * multiplier
  } else {
    knownat_abort(
      sprintf(
        "`%s` must be a fixed-duration string, a number of seconds, or difftime.",
        arg
      ),
      class = "knownat_window_error"
    )
  }

  valid_lower <- if (allow_zero) value >= 0 else value > 0
  if (length(value) != 1L || is.na(value) || !is.finite(value) ||
      !valid_lower) {
    qualifier <- if (allow_zero) "non-negative" else "positive"
    knownat_abort(
      sprintf("`%s` must be one finite, %s duration.", arg, qualifier),
      class = "knownat_window_error"
    )
  }
  value
}

format_duration_seconds <- function(x) {
  if (is.null(x)) {
    return("unbounded")
  }
  if (identical(as.numeric(x), 0)) {
    return("0 seconds")
  }
  units <- c(week = 604800, day = 86400, hour = 3600, minute = 60)
  for (unit in names(units)) {
    size <- units[[unit]]
    if (x %% size == 0) {
      amount <- x / size
      suffix <- if (amount == 1) unit else paste0(unit, "s")
      return(sprintf("%s %s", format(amount, trim = TRUE), suffix))
    }
  }
  sprintf("%s seconds", format(x, trim = TRUE))
}

key_kind <- function(x) {
  if (inherits(x, "Date")) {
    return("Date")
  }
  if (inherits(x, "POSIXct")) {
    return("POSIXct")
  }
  if (is.factor(x) || is.character(x)) {
    return("character")
  }
  if (is.integer(x) || is.numeric(x)) {
    return("numeric")
  }
  if (is.logical(x)) {
    return("logical")
  }
  NULL
}

valid_key_values <- function(x) {
  kind <- key_kind(x)
  if (is.null(kind)) {
    knownat_abort(
      "Entity keys must be character, factor, numeric, logical, Date, or POSIXct vectors."
    )
  }
  valid <- !is.na(x)
  if (identical(kind, "numeric")) {
    valid <- valid & is.finite(x)
  } else if (kind %in% c("Date", "POSIXct")) {
    valid <- valid & is.finite(time_to_seconds(x))
  }
  valid
}

canonical_key <- function(x) {
  kind <- key_kind(x)
  if (is.null(kind)) {
    knownat_abort(
      "Entity keys must be atomic character, factor, numeric, logical, Date, or POSIXct vectors.",
      class = "knownat_validation_error"
    )
  }
  if (identical(kind, "numeric") || kind %in% c("Date", "POSIXct")) {
    values <- if (identical(kind, "numeric")) {
      as.numeric(x)
    } else {
      time_to_seconds(x)
    }
    out <- formatC(values, format = "g", digits = 17L)
    out[is.na(values)] <- "<NA>"
    return(out)
  }
  values <- as.character(x)
  values[is.na(x)] <- "<NA>"
  paste0(nchar(values, type = "bytes"), ":", values)
}

check_finite_time <- function(x) {
  values <- time_to_seconds(x)
  !is.na(values) & is.finite(values)
}

typed_missing <- function(x, n) {
  x[rep(NA_integer_, n)]
}

deterministic_order_value <- function(x) {
  if (inherits(x, "Date") || inherits(x, "POSIXct")) {
    return(time_to_seconds(x))
  }
  if (is.factor(x)) {
    return(as.character(x))
  }
  if (is.atomic(x)) {
    return(x)
  }
  knownat_abort(
    "Tie-break columns must be atomic vectors.",
    class = "knownat_validation_error"
  )
}

resolve_key_columns <- function(expr, data, arg, env) {
  if (is.call(expr) && identical(expr[[1L]], as.name("c"))) {
    parts <- as.list(expr)[-1L]
    names_out <- vapply(parts, function(part) {
      resolve_data_column(part, data, arg, env)
    }, character(1))
  } else {
    value <- try(eval(expr, envir = env), silent = TRUE)
    if (!inherits(value, "try-error") && is.character(value) &&
        length(value) > 1L && !anyNA(value)) {
      names_out <- value
    } else {
      names_out <- resolve_data_column(expr, data, arg, env)
    }
  }
  if (!length(names_out) || anyDuplicated(names_out) ||
      !all(names_out %in% names(data))) {
    knownat_abort(
      sprintf("`%s` must identify column(s) in the supplied data.", arg),
      class = "knownat_name_error"
    )
  }
  names_out
}

valid_key_frame <- function(data, cols) {
  Reduce(`&`, lapply(cols, function(col) valid_key_values(data[[col]])))
}

canonical_composite_key <- function(data, cols) {
  parts <- lapply(cols, function(col) canonical_key(data[[col]]))
  do.call(paste, c(parts, sep = "\x1f"))
}

parse_calendar_months <- function(x) {
  if (!is.character(x) || length(x) != 1L || is.na(x)) {
    return(NULL)
  }
  text <- tolower(trimws(x))
  match <- regexec("^([0-9]+)\\s+calendar\\s+(month|months|quarter|quarters|year|years)$",
                   text, perl = TRUE)
  parts <- regmatches(text, match)[[1L]]
  if (length(parts) != 3L) {
    return(NULL)
  }
  n <- as.integer(parts[[2L]])
  if (is.na(n) || n <= 0L) {
    knownat_abort("`window` calendar count must be positive.",
                  class = "knownat_window_error")
  }
  unit <- parts[[3L]]
  if (unit %in% c("quarter", "quarters")) n <- n * 3L
  if (unit %in% c("year", "years")) n <- n * 12L
  n
}

subtract_calendar_months <- function(at_seconds, months) {
  at <- as.POSIXct(at_seconds, origin = "1970-01-01", tz = "UTC")
  lt <- as.POSIXlt(at, tz = "UTC")
  total <- (lt$year * 12L + lt$mon) - months
  year <- total %/% 12L
  mon <- total %% 12L
  day <- lt$mday
  # clamp to the last day of the target month (Jan 31 minus 1 month is Dec 31,
  # Mar 31 minus 1 month is Feb 28/29)
  first_next <- as.POSIXct(sprintf("%04d-%02d-01", year + 1900L + (mon == 11L),
                                   if (mon == 11L) 1L else mon + 2L),
                           tz = "UTC")
  last_day <- as.integer(format(first_next - 86400, "%d", tz = "UTC"))
  day <- min(day, last_day)
  out <- as.POSIXct(sprintf("%04d-%02d-%02d %02d:%02d:%02d",
                            year + 1900L, mon + 1L, day,
                            lt$hour, lt$min, as.integer(lt$sec)),
                    tz = "UTC")
  as.numeric(out)
}
