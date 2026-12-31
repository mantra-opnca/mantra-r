# Licence records of the third-party crates a staged source package carries
# (tools/build_release_packages.sh): inst/AUTHORS names each crate's authors, licence and
# repository, inst/licenses/THIRD_PARTY_LICENSES.txt holds the licence files the crates ship, and
# DESCRIPTION names their authors as copyright holders. Read from the vendored tree, offline.
#
#   Rscript tools/vendor-licenses.R STAGED_PACKAGE TSV_OUTPUT

args <- commandArgs(trailingOnly = TRUE)
stage <- normalizePath(args[[1]], mustWork = TRUE)
rust <- file.path(stage, "src", "rust")
config <- c(
  "source.crates-io.replace-with=\"vendored-sources\"",
  sprintf("source.vendored-sources.directory=\"%s\"", file.path(rust, "vendor"))
)
json <- system2("cargo", c(
  "metadata", "--format-version", "1", "--locked", "--offline",
  "--manifest-path", shQuote(file.path(rust, "Cargo.toml")),
  unlist(lapply(config, function(value) c("--config", shQuote(value))))
), stdout = TRUE)
if (!is.null(attr(json, "status"))) stop("`cargo metadata` failed on the staged sources")
packages <- jsonlite::fromJSON(paste(json, collapse = "\n"), simplifyVector = FALSE)$packages
packages <- Filter(function(p) !is.null(p$source), packages)
if (!length(packages)) stop("no third-party crates found")
packages <- packages[order(
  vapply(packages, function(p) p$name, ""), vapply(packages, function(p) p$version, "")
)]

field <- function(value, otherwise) if (is.null(value) || !nzchar(value)) otherwise else value
table <- do.call(rbind, lapply(packages, function(p) {
  authors <- trimws(sub("<[^>]*>", "", unlist(p$authors)))
  data.frame(
    name = p$name, version = p$version,
    license = field(p$license, "see the crate's licence file"),
    authors = if (length(authors)) paste(authors, collapse = ", ") else "not listed by the crate",
    repository = field(p$repository, sprintf("https://crates.io/crates/%s", p$name))
  )
}))
utils::write.table(table[c("name", "version", "license", "repository")], args[[2]],
  sep = "\t", quote = FALSE, row.names = FALSE)
writeLines(c(
  "Authors of the Rust crates vendored in this package (src/rust/vendor.tar.xz),",
  "with each crate's licence and repository. The licence files are in",
  "licenses/THIRD_PARTY_LICENSES.txt.",
  "",
  sprintf(" - %s %s (%s): %s. %s", table$name, table$version, table$license, table$authors,
    table$repository)
), file.path(stage, "inst", "AUTHORS"), useBytes = TRUE)

texts <- unlist(lapply(packages, function(p) {
  directory <- dirname(p$manifest_path)
  files <- sort(list.files(directory, pattern = "^(LICEN[CS]E|COPYING|NOTICE|UNLICENSE)",
    ignore.case = TRUE, full.names = TRUE))
  files <- files[!dir.exists(files)]
  c(
    "", strrep("=", 80), sprintf("%s %s (%s)", p$name, p$version,
      field(p$license, "licence file only")),
    if (length(files)) {
      unlist(lapply(files, function(file) {
        c("", paste("---", basename(file)), readLines(file, warn = FALSE, encoding = "UTF-8"))
      }))
    } else {
      "The crate ships no licence file; its declared licence is above."
    }
  )
}))
writeLines(c("Licence files of the vendored crates.", texts),
  file.path(stage, "inst", "licenses", "THIRD_PARTY_LICENSES.txt"), useBytes = TRUE)

description <- readLines(file.path(stage, "DESCRIPTION"), warn = FALSE)
authors <- grep("^Authors@R:", description)
stopifnot(length(authors) == 1L)
description[authors] <- paste0(
  "Authors@R: c(person(\"John\", \"Prybylski\", email = \"jprybylski@gmail.com\", ",
  "role = c(\"aut\", \"cre\", \"cph\")), person(\"Authors of the dependency Rust crates\", ",
  "role = \"cph\", comment = \"vendored Rust crates, see inst/AUTHORS\"))"
)
writeLines(description[!grepl("^(Author|Maintainer):", description)], file.path(stage, "DESCRIPTION"))
cat(sprintf("licence records of %d vendored crates written\n", length(packages)))
