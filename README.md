# mantra R bindings

This private package is the R frontend for MANTRA. Each R function runs the `mantra` command
line's own parser and command in process (the `mantra-cli` library the binary is built from).
Its reports are therefore the bytes `mantra <command> --output` writes, and its run bundles the
ones `--bundle` writes. Numerical work executes in the Rust engine; R owns workflow composition
and presentation.

```r
library(mantra)
model <- mantra_model("fixtures/one_compartment_oral.model.json")
fit <- mantra_fit(model, "fixtures/one_compartment_oral.events.json",
                  optimizer = "rtr", bundle = "runs/fit-1")
uncertainty <- mantra_uncertainty(model, "fixtures/one_compartment_oral.events.json",
                                  fit_result = fit, draws = 200)
mantra_verify_bundle("runs/fit-1")
```

- **One function per CLI subcommand.** Each subcommand except `schema` has a function named
  `mantra_<command>`, with dashes as underscores. Its arguments are the CLI's flags, using clap's
  snake_case ids. An argument left `NULL` keeps the CLI's default, and the help page states it.
  `mantra_cli_help("fit")` prints the CLI's own help.
- **Inputs.** A document argument takes a path or an R object:
  - A MANTRA result (a fit, an uncertainty report, an evaluation) is passed back as the exact
    JSON it was read from.
  - An R list is written as JSON.
  - A `mantra_model` is its file.
  - The `source` of `mantra_bind_data()` may be a data frame.
- **Keyed flags.** `NAMESPACE=PATH` and `STATE=ATOL` flags take a named vector.
- **Solver settings.** The global `--generic-ode-*` solver flags are `solver = mantra_solver(...)`.
- **Results.** A result is a `mantra_result` list:
  - attribute `json` is the report's exact text;
  - attribute `argv` is the equivalent CLI arguments;
  - attribute `bundle` is the bundle's manifest, when a bundle was written.

  A bundle written from R records the argv it ran and a `frontend` entry naming `mantra-r` and
  the R call.
- **Output files.** A command that writes an image or another file (`mantra_plot_render()`,
  `mantra_project_export_figure()`) returns its record of it. `mantra_project_artifact()` returns a
  JSON artifact as a list and any other as its text.
- **Generated populations.** `mantra_generate_events()` writes the events of a population no dataset
  drives, from a declared request, and `mantra_population_covariates()` reads its report as a table.
- **Warnings.** CLI warnings are R warnings, and CLI errors are `mantra_error` conditions.

## Development

`R/commands.R` is generated from the CLI's parser (`mantra_command_spec()`), so a flag added to
the CLI reaches R without being written down twice:

```sh
R CMD INSTALL bindings/r                                  # from the MANTRA root
cd bindings/r && Rscript tools/generate-commands.R        # regenerate R/commands.R
Rscript -e 'roxygen2::roxygenise()' && R CMD INSTALL .    # regenerate man/ and NAMESPACE
```

`just check-r` from the MANTRA root is the gate. It builds the binary, installs the package,
checks that `R/commands.R` is current, and runs the tests. Those include the parity tests that
compare every function's report and bundle with the binary's.

The bridge (`src/rust/Cargo.toml`) takes `mantra-cli` and `mantra-api` as path dependencies on
the parent MANTRA workspace.
