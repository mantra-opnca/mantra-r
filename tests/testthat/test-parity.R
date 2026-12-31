# Issue #43: every R function writes what the `mantra` binary writes for the same arguments.
# The matrix lives in the MANTRA repository (`validation/r_cli_parity/parity.R`) so the on-demand
# evidence and this gate run the same cases.
root <- normalizePath(Sys.getenv("MANTRA_ROOT", unset = file.path("..", "..", "..")), mustWork = FALSE)
cli <- Sys.getenv("MANTRA_CLI", unset = file.path(root, "target", "release", "mantra"))
parity <- file.path(root, "validation", "r_cli_parity", "parity.R")
skip_if_not(file.exists(parity) && file.exists(cli), "needs MANTRA_ROOT and a built MANTRA_CLI")
source(parity, local = TRUE)

test_that("every subcommand's report, written files and run bundle match the binary's", {
  report <- suppressWarnings(run_parity(root, normalizePath(cli)))
  expect_length(report$uncovered_commands, 0L)
  # The matrix compares warnings, a failure report and an error, so it must meet each.
  expect_gt(sum(vapply(report$cases, function(case) sum(case$warnings), 0)), 0)
  expect_setequal(vapply(report$cases, function(case) case$status, ""),
    c("success", "failure", "error"))
  for (case in report$cases) {
    expect_true(case$passed, info = paste(case$id, jsonlite::toJSON(case, auto_unbox = TRUE)))
  }
})

test_that("the comparison fails when the R call is not the CLI call", {
  # A negative control: the same command with a different seed on the R side must be reported
  # as differing, in the report and in the bundle.
  old <- setwd(root)
  on.exit(setwd(old), add = TRUE)
  scratch <- tempfile("mantra-parity-control-")
  on.exit(unlink(scratch, recursive = TRUE), add = TRUE)
  model <- "fixtures/one_compartment_oral.model.json"
  events <- "fixtures/one_compartment_oral.events.json"
  control <- list(
    id = "control", command = "diagnostics",
    r = function(out) mantra::mantra_diagnostics(model, events, npde_replicates = 20, seed = 7,
      bundle = file.path(out, "bundle")),
    cli = function(out) c("diagnostics", model, events, "--npde-replicates", "20", "--seed", "8",
      "--bundle", file.path(out, "bundle")),
    report = "output", files = character(), bundle = TRUE, volatile = NULL
  )
  result <- run_case(control, normalizePath(cli), scratch)
  expect_false(result$report_identical)
  expect_false(result$bundle$manifest_identical)
  expect_false(case_passed(result))
})

test_that("R-native inputs reach the CLI as documents", {
  old <- setwd(root)
  on.exit(setwd(old), add = TRUE)
  # A data frame source is written as CSV.
  source <- utils::read.csv("fixtures/one_compartment_oral.csv", check.names = FALSE)
  events <- mantra_bind_data(source, binding = "fixtures/one_compartment_oral.binding.json")
  expect_identical(events$schema_version, "mantra.events/v1alpha5")
  # A result changed in R is written from the list, not from its stale original bytes.
  fit <- mantra_read_result("validation/basic/reports/simple_population_fit.json", "fit")
  expect_identical(mantra:::result_json(fit), attr(fit, "json"))
  fit$iterations <- 999L
  expect_null(mantra:::result_json(fit))
})
