# Rewrites the two manifests of the staged source package (tools/build_release_packages.sh):
# MANTRA's workspace manifest lists the staged crates only, and the bridge finds its path
# dependencies beside itself, under `mantra/`.
#
#   Rscript tools/stage-manifests.R WORKSPACE_IN WORKSPACE_OUT BRIDGE_MANIFEST CRATE...

args <- commandArgs(trailingOnly = TRUE)
workspace <- readLines(args[[1]], warn = FALSE)
start <- which(workspace == "members = [")
stopifnot(length(start) == 1L)
end <- start + which(workspace[-seq_len(start)] == "]")[[1]]
crates <- args[-(1:3)]
members <- sprintf("  \"crates/%s\",", crates)
writeLines(c(workspace[seq_len(start)], members, workspace[end:length(workspace)]), args[[2]])

# A workspace member's dev-dependencies are loaded with it, and some are crates the package does
# not carry (the reference oracles). No target that uses them is built here, so they are dropped.
for (crate in crates) {
  path <- file.path(dirname(args[[2]]), "crates", crate, "Cargo.toml")
  manifest <- readLines(path, warn = FALSE)
  headers <- grepl("^\\[", manifest)
  dev <- grepl("^\\[(target\\..*\\.)?dev-dependencies([.].*)?\\]", manifest[headers])
  section <- cumsum(headers)
  writeLines(manifest[!section %in% which(dev)], path)
}

bridge <- readLines(args[[3]], warn = FALSE)
moved <- gsub("\"../../../../crates/", "\"mantra/crates/", bridge, fixed = TRUE)
stopifnot(sum(moved != bridge) >= 1L, !any(grepl("../..", moved, fixed = TRUE)))
# Path dependencies below a workspace root count as its members: `mantra/` is its own workspace.
root <- which(moved == "[workspace]")
stopifnot(length(root) == 1L)
writeLines(append(moved, "exclude = [\"mantra\"]", after = root), args[[3]])
