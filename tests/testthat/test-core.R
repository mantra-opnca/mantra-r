root <- Sys.getenv("MANTRA_ROOT", unset = file.path("..", "..", ".."))
skip_if_not(file.exists(file.path(root, "fixtures", "one_compartment_oral.model.json")))
model <- file.path(root, "fixtures", "one_compartment_oral.model.json")
events <- file.path(root, "fixtures", "one_compartment_oral.events.json")

test_that("model package and simulation are available", {
  object <- mantra_model(model)
  expect_s3_class(object, "mantra_model")
  simulated <- mantra_simulate(object, events)
  expect_equal(nrow(simulated), 12L)
})

test_that("population objective and information are typed", {
  object <- mantra_model(model)
  objective <- mantra_evaluate_population(object, events)
  expect_identical(objective$objective_name, "LaplaceContinuous")
  info <- mantra_information(object, events)
  expect_identical(info$kind, "individual_expected_fim_at_eta_zero")
})

test_that("explicit uncertainty reports and their simulation consumer are typed", {
  uncertainty_root <- file.path(root, "validation", "geometric_uncertainty")
  uncertainty_model <- file.path(uncertainty_root, "fixtures", "positive_initial.model.json")
  uncertainty_events <- file.path(uncertainty_root, "fixtures", "population.events.json")
  uncertainty_fit <- file.path(uncertainty_root, "reports", "positive_fit.json")
  skip_if_not(all(file.exists(c(
    uncertainty_model, uncertainty_events, uncertainty_fit
  ))))

  report <- mantra_uncertainty(
    mantra_model(uncertainty_model), uncertainty_events, uncertainty_fit
  )
  expect_identical(report$schema_version, "mantra.parameter-uncertainty-report/v1alpha1")
  expect_true(report$qualification$qualified)
  expect_identical(report$counts$requested, 0L)
  expect_null(report$qualification$d_ofv)

  source_report <- file.path(
    root, "validation", "simulation", "reports", "parameter_uncertainty_source.json"
  )
  simulation_config <- file.path(
    root, "validation", "simulation", "fixtures",
    "parameter_uncertainty.simulation-config.json"
  )
  simulation <- mantra_simulate_uncertainty(
    mantra_model(uncertainty_model), events, source_report, simulation_config
  )
  expect_identical(
    simulation$schema_version,
    "mantra.simulation-report-with-parameter-uncertainty/v1alpha2"
  )
  expect_length(simulation$consumed_draws, 20L)
})

test_that("SIR returns candidate-level accounting and a resample simulation can consume", {
  uncertainty_root <- file.path(root, "validation", "geometric_uncertainty")
  uncertainty_model <- file.path(uncertainty_root, "fixtures", "positive_initial.model.json")
  uncertainty_events <- file.path(uncertainty_root, "fixtures", "population.events.json")
  uncertainty_fit <- file.path(uncertainty_root, "reports", "positive_fit.json")
  skip_if_not(all(file.exists(c(
    uncertainty_model, uncertainty_events, uncertainty_fit
  ))))

  request <- tempfile(fileext = ".json")
  writeLines(paste0(
    '{"schema_version":"mantra.sir-request/v1alpha1",',
    '"schedule":[{"candidates":60,"resamples":20},{"candidates":60,"resamples":30}]}'
  ), request)
  on.exit(unlink(request), add = TRUE)
  sir <- mantra_sir(mantra_model(uncertainty_model), uncertainty_events, uncertainty_fit, request)
  expect_identical(sir$schema_version, "mantra.sir-report/v1alpha1")
  expect_identical(sir$candidate_counts$requested, 120L)
  expect_identical(sir$uncertainty$request$provider, "sir")
  expect_length(sir$uncertainty$draws, 30L)

  report_path <- tempfile(fileext = ".json")
  config_path <- tempfile(fileext = ".json")
  on.exit(unlink(c(report_path, config_path)), add = TRUE)
  mantra_sir_uncertainty_report(sir, report_path)
  writeLines('{"seed":20260901,"replicates":30}', config_path)
  simulation <- mantra_simulate_uncertainty(
    mantra_model(uncertainty_model), uncertainty_events, report_path, config_path,
    allow_unqualified = TRUE
  )
  expect_length(simulation$consumed_draws, 30L)
})

test_that("output traces read declared quantities at requested times", {
  request <- tempfile(fileext = ".json")
  on.exit(unlink(request), add = TRUE)
  writeLines(
    '{"schema_version":"mantra.output-trace-request/v1alpha1",
      "context":{"kind":"typical_for_subject"},
      "schedule":{"kind":"times","values":[2.0],"event_side":"after"},
      "row_quantities":[{"id":"conc","source":{"kind":"endpoint_prediction","endpoint":"DV"}}]}',
    request
  )
  report <- mantra_outputs(model, events, request, threads = 2L)
  expect_identical(report$schema_version, "mantra.output-trace-report/v1alpha1")
  expect_identical(report$failed_rows, 0L)
  expect_identical(report$model_hash, mantra_model(model)$semantic_hash)
  single <- mantra_outputs(model, events, request, threads = 1L)
  expect_identical(report$rows, single$rows)

  # A fitted-mode context needs the evaluation, which is verified against model and events.
  modes <- tempfile(fileext = ".json")
  evaluation <- tempfile(fileext = ".json")
  on.exit(unlink(c(modes, evaluation)), add = TRUE)
  writeLines(
    sub("{\"kind\":\"typical_for_subject\"}", "{\"kind\":\"conditional_modes\",\"source\":\"population_evaluation\"}", paste(readLines(request), collapse = " "), fixed = TRUE),
    modes
  )
  expect_error(mantra_outputs(model, events, modes), "conditional_modes")
  jsonlite::write_json(
    mantra_evaluate_population(model, events), evaluation, auto_unbox = TRUE, null = "null"
  )
  fitted <- mantra_outputs(model, events, modes, evaluation = evaluation)
  expect_identical(fitted$provenance$context, "conditional_modes")
})
