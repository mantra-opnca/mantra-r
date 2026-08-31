# Generated interface; kept explicit so source check does not require rextendr.
#' @useDynLib mantra, .registration = TRUE
NULL
rust_inspect_model <- function(model_path) .Call(wrap__rust_inspect_model, model_path)
rust_simulate <- function(model_path, events_path) .Call(wrap__rust_simulate, model_path, events_path)
rust_evaluate_population <- function(model_path, events_path) .Call(wrap__rust_evaluate_population, model_path, events_path)
rust_information <- function(model_path, events_path) .Call(wrap__rust_information, model_path, events_path)

