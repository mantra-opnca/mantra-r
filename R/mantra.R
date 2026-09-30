#' Read a MANTRA model package
#'
#' @param path Path to a model-package JSON file.
#' @return An object of class `mantra_model` retaining the source and semantic hash.
#' @export
mantra_model <- function(path) {
  stopifnot(length(path) == 1L, file.exists(path))
  result <- jsonlite::fromJSON(rust_inspect_model(normalizePath(path)), simplifyVector = FALSE)
  result$path <- normalizePath(path)
  class(result) <- "mantra_model"
  result
}

#' @export
print.mantra_model <- function(x, ...) {
  cat("<mantra_model>", x$scientific_model, "\n")
  cat("  schema:", x$schema_version, "\n")
  cat("  hash:  ", x$semantic_hash, "\n")
  invisible(x)
}

model_path <- function(model) {
  if (inherits(model, "mantra_model")) model$path else normalizePath(model)
}

#' Simulate a MANTRA model at eta zero
#' @param model A `mantra_model` or model-package JSON path.
#' @param events Canonical-event JSON path.
#' @export
mantra_simulate <- function(model, events) {
  jsonlite::fromJSON(rust_simulate(model_path(model), normalizePath(events)))
}

#' Evaluate the declared LaplaceContinuous population objective
#' @inheritParams mantra_simulate
#' @export
mantra_evaluate_population <- function(model, events) {
  jsonlite::fromJSON(rust_evaluate_population(model_path(model), normalizePath(events)), simplifyVector = FALSE)
}

#' Read declared model outputs at selected events and times
#'
#' Evaluates a `mantra.output-trace-request/v1alpha1` document (state amounts, endpoint
#' predictions, parameters, latent values, record log-likelihoods and closed expressions at source
#' records or arbitrary times, with explicit before/after sides) and returns the
#' `mantra.output-trace-report/v1alpha1` report. The request is separate from the model, so changing
#' it never changes the model hash or the event fingerprint.
#' @inheritParams mantra_simulate
#' @param request Path to an output-trace request JSON document.
#' @param evaluation Optional path to an evaluation JSON written from [mantra_evaluate_population()]
#'   (via `jsonlite::write_json(..., auto_unbox = TRUE)`); required by the `conditional_modes`
#'   context and by subject/run objective quantities, and verified against the model and events.
#' @param threads Number of threads; the report is identical for every value.
#' @export
mantra_outputs <- function(model, events, request, evaluation = NULL, threads = 1L) {
  jsonlite::fromJSON(
    rust_outputs(
      model_path(model),
      normalizePath(events),
      normalizePath(request),
      if (is.null(evaluation)) "" else normalizePath(evaluation),
      as.integer(threads)
    ),
    simplifyVector = FALSE
  )
}

#' Compute expected information at eta zero
#' @inheritParams mantra_simulate
#' @export
mantra_information <- function(model, events) {
  jsonlite::fromJSON(rust_information(model_path(model), normalizePath(events)), simplifyVector = FALSE)
}

#' Compute explicitly declared geometry-first parameter uncertainty
#' @inheritParams mantra_simulate
#' @param fit_result Path to a MANTRA fit-result JSON document.
#' @param request Optional path to a versioned parameter-uncertainty request JSON document.
#'   The default uses the full observed Laplace Hessian to compute geometric covariance and
#'   SE/RSE without draws or dOFV evaluation.
#' @export
mantra_uncertainty <- function(model, events, fit_result, request = NULL) {
  if (is.null(request)) {
    request <- tempfile(fileext = ".json")
    writeLines(
      '{"schema_version":"mantra.parameter-uncertainty-request/v1alpha1"}',
      request
    )
    on.exit(unlink(request), add = TRUE)
  }
  jsonlite::fromJSON(
    rust_uncertainty(
      model_path(model),
      normalizePath(events),
      normalizePath(fit_result),
      normalizePath(request)
    ),
    simplifyVector = FALSE
  )
}

#' Iterative sampling-importance-resampling (SIR) parameter uncertainty
#'
#' Frequentist SIR over the declared `LaplaceContinuous` objective, with every proposal source,
#' resampling, adaptation and inflation policy explicit in the request. Returns the SIR report:
#' per-iteration diagnostics (proposal and resample dOFV against chi-square, ESS, weights),
#' candidate-level failure accounting, and `$uncertainty`, the final resample as a
#' provider-neutral parameter-uncertainty report.
#' @inheritParams mantra_simulate
#' @param fit_result Path to a MANTRA fit-result JSON document.
#' @param request Optional path to a versioned `mantra.sir-request/v1alpha1` JSON document.
#'   The default is the conventional fitted block covariance proposal with resampling with
#'   replacement, no adaptation and a (1000, 200), (1000, 400) schedule.
#' @export
mantra_sir <- function(model, events, fit_result, request = NULL) {
  jsonlite::fromJSON(
    rust_sir(
      model_path(model),
      normalizePath(events),
      normalizePath(fit_result),
      if (is.null(request)) "" else normalizePath(request)
    ),
    simplifyVector = FALSE
  )
}

#' Write a SIR result's resample as a parameter-uncertainty report file
#'
#' The file can be passed to [mantra_simulate_uncertainty()], which consumes exactly one
#' resampled draw per simulation replicate.
#' @param sir The list returned by [mantra_sir()].
#' @param path Output JSON path.
#' @return `path`, invisibly.
#' @export
mantra_sir_uncertainty_report <- function(sir, path) {
  writeLines(jsonlite::toJSON(sir$uncertainty, auto_unbox = TRUE, digits = NA), path)
  invisible(path)
}

#' Simulate with one parameter-uncertainty draw per replicate
#' @inheritParams mantra_simulate
#' @param uncertainty_report Path to a versioned parameter-uncertainty report JSON document.
#' @param simulation_config Path to a versioned simulation configuration JSON document.
#' @param allow_unqualified Explicitly accept a report that failed its declared qualification.
#' @export
mantra_simulate_uncertainty <- function(model, events, uncertainty_report,
                                        simulation_config,
                                        allow_unqualified = FALSE) {
  jsonlite::fromJSON(
    rust_simulate_uncertainty(
      model_path(model),
      normalizePath(events),
      normalizePath(uncertainty_report),
      normalizePath(simulation_config),
      isTRUE(allow_unqualified)
    ),
    simplifyVector = FALSE
  )
}
