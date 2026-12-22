\name{pit_audit_report}
\alias{pit_audit_report}
\title{Write a single-file HTML audit report}
\usage{
pit_audit_report(x, file, title = "knownAt audit report")
}
\arguments{
\item{x}{A \code{pit_audit} object, or a result of \code{\link[=pit_build]{pit_build()}}.}

\item{file}{Output HTML file path.}

\item{title}{Report title.}
}
\value{
Invisibly, the file path.
}
\description{
Write a single-file HTML audit report
}
\examples{
events <- data.frame(id = 1L, event = as.Date("2026-01-01"),
                     known = as.Date("2026-01-02"))
view <- pit_view(events, id, event, known)
report <- tempfile(fileext = ".html")
pit_audit_report(view, report)
file.exists(report)
unlink(report)
}
