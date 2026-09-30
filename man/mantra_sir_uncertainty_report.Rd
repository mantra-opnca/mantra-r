\name{mantra_sir_uncertainty_report}
\alias{mantra_sir_uncertainty_report}
\title{Write a SIR result's resample as a parameter-uncertainty report file}
\usage{
mantra_sir_uncertainty_report(sir, path)
}
\arguments{
\item{sir}{The list returned by \code{mantra_sir()}.}
\item{path}{Output JSON path.}
}
\value{
\code{path}, invisibly.
}
\description{
The file can be passed to \code{mantra_simulate_uncertainty()}, which consumes exactly one resampled draw per simulation replicate.
}
