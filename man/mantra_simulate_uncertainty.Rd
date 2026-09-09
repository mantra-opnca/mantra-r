\name{mantra_simulate_uncertainty}
\alias{mantra_simulate_uncertainty}
\title{Simulate with parameter-uncertainty draws}
\usage{
mantra_simulate_uncertainty(model, events, uncertainty_report,
  simulation_config, allow_unqualified = FALSE)
}
\arguments{
\item{model}{A \code{mantra_model} or model-package JSON path.}
\item{events}{Canonical-event JSON path to simulate.}
\item{uncertainty_report}{Path to a versioned parameter-uncertainty report JSON document.}
\item{simulation_config}{Path to a simulation configuration JSON document.}
\item{allow_unqualified}{Whether to explicitly accept a report that failed qualification.}
}
\description{
Consumes exactly one successful population-parameter draw for every requested replicate, without resampling.
}
