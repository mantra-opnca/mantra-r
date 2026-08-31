# mantra R bindings

This private package is the thin R frontend for MANTRA. Numerical work executes
inside the shared Rust `mantra-api`; R owns workflow composition and presentation.

During monorepo development the bridge uses a path dependency on the parent MANTRA
workspace. Before standalone release, `tools/pin-core.sh` replaces it with the exact
private Git revision and records that revision in the package metadata.

