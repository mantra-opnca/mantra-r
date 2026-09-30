\name{mantra_sir}
\alias{mantra_sir}
\title{Iterative sampling-importance-resampling (SIR) parameter uncertainty}
\usage{
mantra_sir(model, events, fit_result, request = NULL)
}
\arguments{
\item{model}{A \code{mantra_model} or model-package JSON path.}
\item{events}{Canonical-event JSON path used for the fit.}
\item{fit_result}{Path to a MANTRA fit-result JSON document.}
\item{request}{Optional path to a versioned \code{mantra.sir-request/v1alpha1} JSON document. The default is the conventional fitted block covariance proposal with resampling with replacement, no adaptation and a (1000, 200), (1000, 400) schedule.}
}
\description{
Frequentist SIR over the declared \code{LaplaceContinuous} objective, with every proposal source, resampling, adaptation and inflation policy explicit in the request. Returns the SIR report: per-iteration diagnostics (proposal and resample dOFV against chi-square, ESS, weights), candidate-level failure accounting, and \code{$uncertainty}, the final resample as a provider-neutral parameter-uncertainty report.
}
