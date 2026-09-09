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
