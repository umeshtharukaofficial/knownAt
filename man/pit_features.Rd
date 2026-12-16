\name{pit_features}
\alias{pit_sum}
\alias{pit_mean}
\alias{pit_count}
\alias{pit_min}
\alias{pit_max}
\alias{pit_first}
\alias{pit_last}
\title{Define Historical Feature Specifications}
\usage{
pit_sum(column, window = NULL, na_rm = TRUE)

pit_mean(column, window = NULL, na_rm = TRUE)

pit_count(window = NULL)

pit_min(column, window = NULL, na_rm = TRUE)

pit_max(column, window = NULL, na_rm = TRUE)

pit_first(column, window = NULL, na_rm = FALSE, tie_by = NULL)

pit_last(column, window = NULL, na_rm = FALSE, tie_by = NULL)
}
\arguments{
  \item{column}{Bare source-column name or one column-name string.}
  \item{window}{Optional positive fixed duration. Supply seconds, a \code{difftime}, or a string using seconds, minutes, hours, days, or weeks. \code{NULL} uses all eligible history.}
  \item{na_rm}{Whether missing source values are removed.}
  \item{tie_by}{Optional source column that totally orders earliest- or latest-row clock ties. A \code{row_id} declared in \code{pit_view()} is used when omitted.}
}
\value{A \code{pit_feature} specification for \code{pit_build()}.}
\description{
Creates immutable aggregation specifications. Bounded windows use the interval
\code{(at - window, at]}. Count and sum return zero when no rows are eligible;
mean, minimum, maximum, first, and last return a typed missing value.
}
\details{
Numeric operations initially accept one-dimensional numeric and logical
columns. Earliest- and latest-value features accept one-dimensional atomic
columns except raw vectors, and fail on an unresolved clock tie rather than
depending on source row order. Matrix, array, list, and raw columns are not
supported. Months and years are intentionally not accepted because they are
calendar periods rather than fixed durations.
}
\examples{
pit_sum(amount, "30 days")
pit_count("7 days")
pit_first(channel, tie_by = transaction_id)
pit_last(channel, tie_by = transaction_id)
}
