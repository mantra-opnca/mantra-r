# mantra for R

The R frontend for [MANTRA](https://github.com/mantra-opnca/mantra), population pharmacokinetic and
nonlinear mixed-effects analysis from one portable model file.

[![R-CMD-check](https://github.com/mantra-opnca/mantra-r/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/mantra-opnca/mantra-r/actions/workflows/R-CMD-check.yaml)

[Website](https://mantra.tools) · [Book](https://book.mantra.tools) ·
[Releases](https://github.com/mantra-opnca/mantra-r/releases) ·
[mantralite](https://github.com/mantra-opnca/mantralite)

**MANTRA is still under development. Installation is not recommended.**

MANTRA is research software. It has not been validated for clinical, diagnostic, regulatory or
production decisions. Verify any result you rely on independently. It does not claim NONMEM or
FOCEI compatibility.

## Install

The package contains MANTRA itself, so it is compiled on your machine. It needs R 4.2 or newer,
[Cargo and rustc](https://rustup.rs) 1.98.0 or newer and, on Windows, Rtools and the
`x86_64-pc-windows-gnu` Rust target. The first build takes several minutes.

Each [release](https://github.com/mantra-opnca/mantra-r/releases) has a source package with every
Rust crate it needs, so the build downloads nothing. Install the R dependencies, then the file.

```r
install.packages(c("cli", "jsonlite"))
install.packages("mantra_0.1.0.tar.gz", repos = NULL, type = "source")
```

Check the download against `SHA256SUMS`. There are no prebuilt R binaries and the package is not
on CRAN. `remotes::install_github()` does not work, because this repository holds the bridge and
not MANTRA's crates. To build from a checkout, see [Development](#development).

[mantralite](https://github.com/mantra-opnca/mantralite) offers the same functions on top of an
installed `mantra` executable and needs no Rust toolchain.

## A first analysis

The [one-compartment oral example](https://github.com/mantra-opnca/mantra/tree/main/examples/models/one-compartment-oral)
has synthetic concentrations from 24 subjects who each received 100 mg. Download `model.json` and
`events.json` into the working directory.

```r
library(mantra)

model <- mantra_model("model.json")
fit <- mantra_fit(model, "events.json", bundle = "fit-bundle")

fit$converged
fit$objective

uncertainty <- mantra_uncertainty(model, "events.json", fit_result = fit)
uncertainty$status
mantra_verify_bundle("fit-bundle")$valid
```

The fit converged with a `LaplaceContinuous` objective of about 50.6, `uncertainty$status` is
`"ok"` and the bundle verifies.

`fit` holds the report that `mantra fit` writes, as a list. `as.character(fit)` returns the JSON
text. The bundle records the inputs, the result and the R call, and `mantra verify-bundle`
checks it from the command line.

## How the functions map to the command line

- Each command has a function, `mantra_<command>`, with spaces and dashes as underscores. Its
  arguments are the command's flags in snake case. `mantra_model_show()` runs `mantra model show`.
- `?mantra_run` describes arguments, defaults, R objects as inputs, output files, warnings and
  errors. `mantra_cli_help("fit")` prints the command line help.
- Commands run in the R process, through the parser and code of the command line. A report has the
  bytes `mantra <command> --output` writes, and the package's tests compare the two.
- Solver settings are `solver = mantra_solver(...)`. Status display is `progress =
  mantra_progress()`.
- `mantra_update_check()` asks GitHub once whether a newer MANTRA release is published. No other
  function looks for updates.

## Experimental features and limits

- Methods marked as research in MANTRA are research here too. Examples are the sparse library
  effect proposals, the variational bounds and the model discrimination studies. The help of a
  function and the MANTRA documentation state what a method supports.
- `mantra ui` and `mantra dsl` have no R function. `schema` is a build tool and has none either.
- The package has no GPU back end and no compiled kernel programs, so `device = "cuda"` is refused.
  Use the command line or mantralite for device runs.
- The parity tests run on Linux and macOS. On Windows the package and the `mantra` executable use
  different C math libraries, and their results can differ in the last bits.
- A release is built against one MANTRA commit, recorded in `src/rust/UPSTREAM` in the tarball. A
  package built from the tarball reports its build commit as `unknown`.

## Development

Put this repository at `bindings/r` of a MANTRA checkout, where the MANTRA repository expects its
submodule. `src/rust/Cargo.toml` depends on the crates around it.

```sh
R CMD INSTALL bindings/r                                  # from the MANTRA root
cd bindings/r && Rscript tools/generate-commands.R        # regenerate R/commands.R
Rscript -e 'roxygen2::roxygenise()' && R CMD INSTALL .    # regenerate man/ and NAMESPACE
```

`R/commands.R` is generated from the command line's parser. `just check-r` from the MANTRA root
builds both, checks that the generated file is current and runs the tests, parity included.

`tools/build_release_packages.sh` writes the standalone tarball to `dist/`. `tools/MANTRA_PIN`
names the MANTRA commit that GitHub Actions builds against. Update it, `R/commands.R` and `man/`
together.

## License and credit

[Apache License 2.0](LICENSE). The release tarball lists the authors and licences of the
third-party crates in `inst/AUTHORS` and `inst/licenses/`. `mantra_references()` gives the credit
for the published methods MANTRA implements.
