# mantra (development version)

* `mantra_project_export_figure()` takes `format = "spec"` and `format = "theme"`: the specification
  and the theme a recorded figure was drawn from. `mantra_plot_render()` draws them again.

# mantra 0.1.0

First public version of the R frontend for MANTRA.

* One function per `mantra` command, generated from the command line's parser, run in process.
  A report and a run bundle are the ones the command line writes.
* The release carries a standalone source package with MANTRA's crates and every third-party
  crate. It installs offline and needs Cargo and rustc 1.98.0 or newer.
* `mantra_update_check()` asks once whether a newer MANTRA release is published.
* `mantra_project_add_build()` records the builds of a `.mantra` document in a project.
* `mantra_simulate()` takes the covariate experiment of a FREM model (`experiment`).
