\name{mantra_uncertainty}
\alias{mantra_uncertainty}
\title{Compute explicitly declared geometry-first parameter uncertainty}
\usage{
mantra_uncertainty(model, events, fit_result, request = NULL)
}
\arguments{
\item{model}{A \code{mantra_model} or model-package JSON path.}
\item{events}{Canonical-event JSON path used for the fit.}
\item{fit_result}{Path to a MANTRA fit-result JSON document.}
\item{request}{Optional path to a versioned parameter-uncertainty request JSON document. The default uses the full observed Laplace Hessian to compute geometric covariance and SE/RSE without draws or dOFV evaluation.}
}
\description{
Returns the provider-neutral parameter-uncertainty report. The default metric is explicitly labeled in the report; draw construction is present only when draws are requested.
}
