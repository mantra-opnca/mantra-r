spec <- mantra_command_spec()
commands <- Filter(function(entry) entry$name != "schema" && !isTRUE(entry$interactive), spec$commands)
function_name <- function(command) paste0("mantra_", gsub("-", "_", command, fixed = TRUE))

test_that("every CLI subcommand has an R function taking every one of its flags", {
  for (entry in commands) {
    name <- function_name(entry$name)
    expect_true(exists(name, envir = asNamespace("mantra")), info = name)
    formals <- names(formals(get(name, envir = asNamespace("mantra"))))
    ids <- vapply(entry$arguments, function(arg) arg$id, "")
    expect_setequal(setdiff(formals, c("solver", "solver_telemetry", "progress")), ids)
  }
  globals <- setdiff(
    vapply(spec$global, function(arg) arg$id, ""),
    c("solver_telemetry", mantra:::progress_flags)
  )
  expect_setequal(names(formals(mantra_solver)), globals)
})

test_that("arguments become the CLI's argv", {
  root <- Sys.getenv("MANTRA_ROOT", unset = file.path("..", "..", ".."))
  model <- file.path(root, "fixtures", "one_compartment_oral.model.json")
  events <- file.path(root, "fixtures", "one_compartment_oral.events.json")
  skip_if_not(file.exists(model))
  result <- mantra_information(
    model, events,
    kind = "individual_expected_fim_at_eta_zero", seed = 7,
    solver = mantra_solver(generic_ode_rtol = 1e-9, generic_ode_state_atol = c(central = 1e-12))
  )
  argv <- attr(result, "argv")
  expect_identical(argv[1:3], c("information", model, events))
  expect_true(all(c("--seed", "7", "--generic-ode-rtol", "1.0000000000000001e-09") %in% argv))
  expect_true("central=9.9999999999999998e-13" %in% argv)
})

test_that("CLI errors are R conditions and unknown arguments are refused before running", {
  expect_error(mantra_units("m/s", to = "km/h", nonsense = 1))
  expect_error(mantra_run("units", list(from = "m", bogus = TRUE)), "no argument `bogus`")
  expect_error(mantra_run("no-such-command"), "no command")
  error <- tryCatch(mantra_information("missing.json", "missing.json"), error = identity)
  expect_s3_class(error, "mantra_error")
  expect_match(conditionMessage(error), "missing.json")
})

test_that("stdout-only commands return their JSON", {
  units <- mantra_units("mg", to = "ug")
  expect_true(units$commensurable)
  expect_equal(units$factor, 1000)
  catalog <- mantra_optimizers()
  expect_true(any(vapply(catalog, function(entry) identical(entry$name, "rtr"), logical(1))))
  utils::capture.output(help <- mantra_cli_help("fit"))
  expect_match(help, "--optimizer", fixed = TRUE)
})

test_that("the package exposes no interactive command and refuses one by name", {
  interactive <- Filter(function(entry) isTRUE(entry$interactive), spec$commands)
  expect_true(any(vapply(interactive, function(entry) entry$name == "ui", logical(1))))
  for (entry in interactive) {
    expect_false(exists(function_name(entry$name), envir = asNamespace("mantra")), info = entry$name)
  }
  result <- jsonlite::fromJSON(
    mantra:::rust_run(c("mantra", "ui"), mantra:::package_version(), "test", NULL),
    simplifyVector = FALSE
  )
  expect_identical(result$status, "error")
  expect_match(result$error, "interactive")
})
