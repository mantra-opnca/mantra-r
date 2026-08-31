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

#' Compute expected information at eta zero
#' @inheritParams mantra_simulate
#' @export
mantra_information <- function(model, events) {
  jsonlite::fromJSON(rust_information(model_path(model), normalizePath(events)), simplifyVector = FALSE)
}

