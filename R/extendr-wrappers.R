# Generated interface; kept explicit so source check does not require rextendr.
#' @useDynLib mantra, .registration = TRUE
NULL
rust_run <- function(args, version, call, progress = NULL) .Call(wrap__rust_run, args, version, call, progress)
rust_command_spec <- function() .Call(wrap__rust_command_spec)
rust_c_runtime_math_mismatches <- function() .Call(wrap__rust_c_runtime_math_mismatches)
