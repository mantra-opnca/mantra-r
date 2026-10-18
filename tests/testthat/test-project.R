# Issue #288: a project the CLI built reopens in R, a project R built reopens in the CLI, and
# the R authoring path records the same revisions the CLI records (the same model digests and
# derivations; a content id also carries who recorded it and when).
root <- normalizePath(Sys.getenv("MANTRA_ROOT", unset = file.path("..", "..", "..")), mustWork = FALSE)
cli <- Sys.getenv("MANTRA_CLI", unset = file.path(root, "target", "release", "mantra"))
model <- file.path(root, "validation", "basic", "fixtures", "simple_initial.model.json")
events <- file.path(root, "validation", "basic", "fixtures", "simple_population.events.json")
skip_if_not(file.exists(cli) && file.exists(model), "needs MANTRA_ROOT and a built MANTRA_CLI")

run_cli <- function(...) {
  text <- system2(cli, shQuote(c(...)), stdout = TRUE, stderr = FALSE)
  status <- attr(text, "status")
  if (!is.null(status) && status != 0L) stop("mantra ", paste(c(...), collapse = " "), " failed")
  jsonlite::fromJSON(paste(text, collapse = "\n"), simplifyVector = FALSE)
}

edit_clearance <- function(path, value) {
  package <- jsonlite::fromJSON(path, simplifyVector = FALSE)
  package$scientific_model$parameters[[1]]$value <- value
  out <- tempfile(fileext = ".json")
  writeLines(jsonlite::toJSON(package, auto_unbox = TRUE, digits = NA, null = "null", pretty = TRUE), out)
  out
}

test_that("a project the CLI built reopens in R", {
  dir <- tempfile("mantra-project-cli-")
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  run_cli("project", "init", dir, "--name", "from-cli")
  revision <- run_cli("project", "add-model", "--project", dir, model, "--name", "base")
  run_cli("project", "add-data", "--project", dir, events, "--name", "trial")

  listing <- mantra_project_ls(project = dir)
  expect_s3_class(listing, "mantra_project_ls")
  expect_identical(listing$project$name, "from-cli")
  expect_identical(listing$refs$refs$base$id, revision$revision_id)
  expect_length(listing$revisions, 1L)
  shown <- mantra_project_show(project = dir, id = "base")
  expect_identical(shown$revision_id, revision$revision_id)
  expect_identical(shown$model$digest$hex, revision$model$digest$hex)
  verification <- mantra_project_verify(project = dir)
  expect_true(verification$valid)
})

test_that("a project R built reopens in the CLI and records what the CLI records", {
  r_dir <- tempfile("mantra-project-r-")
  cli_dir <- tempfile("mantra-project-cli-")
  on.exit(unlink(c(r_dir, cli_dir), recursive = TRUE), add = TRUE)

  # The R authoring chain: a root, a transform of it, the data and a step.
  project <- mantra_project_init(dir = r_dir, name = "from-r")
  expect_match(project$project_id, "^proj-")
  base <- mantra_project_add_model(project = r_dir, model = model, name = "base")
  expect_identical(base$agent$frontend, "mantra-r")
  edited <- edit_clearance(model, 1.5)
  child <- mantra_project_add_model(project = r_dir, model = edited, from = "base", note = "CL 1.5")
  expect_identical(child$derivation$kind, "transformed_from")
  expect_identical(child$derivation$source, base$revision_id)
  expect_identical(child$capture, "asserted")
  data <- mantra_project_add_data(project = r_dir, events = events, name = "trial")
  expect_identical(data$view$selection$kind, "whole")

  # The same chain through the binary records the same digests and derivations.
  run_cli("project", "init", cli_dir, "--name", "from-cli")
  cli_base <- run_cli("project", "add-model", "--project", cli_dir, model, "--name", "base")
  cli_child <- run_cli("project", "add-model", "--project", cli_dir, edited, "--from", "base", "--note", "CL 1.5")
  expect_identical(cli_base$model$digest, base$model$digest)
  expect_identical(cli_child$model$digest, child$model$digest)
  expect_identical(cli_child$derivation$kind, child$derivation$kind)
  expect_identical(cli_base$model$semantic_hash, base$model$semantic_hash)
  # A content id also names who recorded it: the two frontends are two revisions.
  expect_false(identical(cli_base$revision_id, base$revision_id))

  # The CLI reads what R wrote.
  shown <- run_cli("project", "show", "--project", r_dir, "base")
  expect_identical(shown$revision_id, base$revision_id)
  verification <- run_cli("project", "verify", "--project", r_dir)
  expect_true(verification$valid)

  # A step made and submitted from R runs the binary as a job and records the attempt.
  step <- mantra_project_new_step(
    project = r_dir, name = "s1", revision = "base", view = "trial", command = "fit",
    args = c("--max-iterations", "1")
  )
  expect_true(file.exists(file.path(step$step, "source", "step.json")))
  # `submit` starts the `mantra` executable named by MANTRA_CLI (which this test needs anyway)
  # as a detached supervisor; `wait = TRUE` returns the attempt its registrar recorded.
  receipt <- mantra_project_submit(step = file.path(r_dir, "steps", "s1"))
  expect_match(receipt$attempt_id, "^fit-")
  expect_true(file.exists(file.path(receipt$job_dir, "request.json")))
  waited <- mantra_job_attach(job = receipt$job_dir)
  expect_true(waited$state %in% c("completed", "partial"))
  attempt <- mantra_project_submit(step = file.path(r_dir, "steps", "s1"), wait = TRUE)
  expect_identical(attempt$execution$state, "completed")
  expect_match(attempt$run_id, "^run-fit-")
  expect_identical(run_cli("project", "show", "--project", r_dir, attempt$attempt_id)$attempt_id, attempt$attempt_id)
  listing <- run_cli("project", "ls", "--project", r_dir, "--kind", "runs")
  expect_length(listing$runs, 2L)
})
