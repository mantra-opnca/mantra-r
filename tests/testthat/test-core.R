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
