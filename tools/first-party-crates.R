# The MANTRA crates a source package carries (tools/build_release_packages.sh), one a line: those
# cargo resolves for the bridge and the path dependencies they declare, optional ones included,
# dev-dependencies not.
#
#   Rscript tools/first-party-crates.R BRIDGE_METADATA WORKSPACE_METADATA

args <- commandArgs(trailingOnly = TRUE)
read <- function(path) jsonlite::fromJSON(path, simplifyVector = FALSE)$packages
bridge <- Filter(function(p) is.null(p$source) && p$name != "mantra-r", read(args[[1]]))
workspace <- read(args[[2]])
names(workspace) <- vapply(workspace, function(p) p$name, "")

found <- character()
open <- vapply(bridge, function(p) p$name, "")
while (length(open)) {
  name <- open[[1]]
  open <- open[-1]
  if (name %in% found) next
  stopifnot(name %in% names(workspace))
  found <- c(found, name)
  for (dependency in workspace[[name]]$dependencies) {
    if (is.null(dependency$source) && !identical(dependency$kind, "dev")) {
      open <- c(open, dependency$name)
    }
  }
}
cat(sort(found, method = "radix"), sep = "\n")
