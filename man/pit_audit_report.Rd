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
