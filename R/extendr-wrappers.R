# Generated interface; kept explicit so source check does not require rextendr.
#' @useDynLib mantra, .registration = TRUE
NULL
rust_inspect_model <- function(model_path) .Call(wrap__rust_inspect_model, model_path)
rust_simulate <- function(model_path, events_path) .Call(wrap__rust_simulate, model_path, events_path)
rust_evaluate_population <- function(model_path, events_path) .Call(wrap__rust_evaluate_population, model_path, events_path)
rust_outputs <- function(model_path, events_path, request_path, evaluation_path, threads) .Call(wrap__rust_outputs, model_path, events_path, request_path, evaluation_path, threads)
rust_information <- function(model_path, events_path) .Call(wrap__rust_information, model_path, events_path)
rust_uncertainty <- function(model_path, events_path, fit_result_path, request_path) .Call(wrap__rust_uncertainty, model_path, events_path, fit_result_path, request_path)
rust_sir <- function(model_path, events_path, fit_result_path, request_path) .Call(wrap__rust_sir, model_path, events_path, fit_result_path, request_path)
rust_simulate_uncertainty <- function(model_path, events_path, uncertainty_report_path, simulation_config_path, allow_unqualified) .Call(wrap__rust_simulate_uncertainty, model_path, events_path, uncertainty_report_path, simulation_config_path, allow_unqualified)
