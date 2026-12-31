#!/usr/bin/env bash
# Builds the standalone source tarball of the package without touching the working tree (issue #5,
# after opnca's tools/build_release_packages.sh):
#
#   mantra_<version>.tar.gz   the R package, MANTRA's own crates (src/rust/mantra.tar.xz), every
#                             third-party crate (src/rust/vendor.tar.xz) and their licence
#                             records (inst/AUTHORS, inst/licenses/). It installs with no
#                             network and an empty Cargo home; it needs cargo, rustc and R.
#   THIRD-PARTY-CRATES.tsv    name, version, licence and repository of the vendored crates
#   SHA256SUMS
#
# Usage: tools/build_release_packages.sh [OUT_DIR]          (default: ./dist)
#   MANTRA_ROOT   the MANTRA checkout the package is built against (default: ../..)
#
# MANTRA's crates and the package's tracked files are taken as they are in the two working trees.
set -euo pipefail

PKG_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_DIR="${1:-${PKG_ROOT}/dist}"
ROOT="$(cd "${MANTRA_ROOT:-${PKG_ROOT}/../..}" && pwd)"
die() { echo "ERROR: $*" >&2; exit 1; }
[ -f "${ROOT}/crates/mantra-cli/Cargo.toml" ] || die "no MANTRA checkout at ${ROOT} (set MANTRA_ROOT)"

PKG="$(sed -n 's/^Package: *//p' "${PKG_ROOT}/DESCRIPTION")"
VERSION="$(sed -n 's/^Version: *//p' "${PKG_ROOT}/DESCRIPTION")"
[ -n "${PKG}" ] && [ -n "${VERSION}" ] || die "DESCRIPTION names no package or version"
TARBALL="${PKG}_${VERSION}.tar.gz"

mkdir -p "${OUT_DIR}"
OUT_DIR="$(cd "${OUT_DIR}" && pwd)"
# A scratch directory, left behind for the caller's temporary directory to reclaim on failure.
WORK="$(mktemp -d "${TMPDIR:-/tmp}/mantra-r-release.XXXXXX")"
trap 'rm -rf "${WORK:?}"' EXIT
STAGE="${WORK}/${PKG}"

# The tracked files of the repository $1 under the pathspecs that follow, copied into $2.
copy_tracked() {
  local repo="$1" dest="$2"
  shift 2
  mkdir -p "${dest}"
  (cd "${repo}" && git ls-files -z --cached -- "$@" | tar --null -T - -cf -) | tar -xf - -C "${dest}"
}

# GNU tar writes a reproducible archive; bsdtar (macOS) cannot sort.
TAR_FLAGS=()
if tar --version 2>/dev/null | grep -q 'GNU tar'; then
  TAR_FLAGS=(--sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner)
fi
export COPYFILE_DISABLE=1

echo "[1/4] Staging the package and MANTRA's crates ..."
copy_tracked "${PKG_ROOT}" "${STAGE}" .

# The first-party crates the bridge links, as cargo resolves them, and every path dependency they
# declare outside dev-dependencies: cargo reads an optional one's manifest even where it is never
# built (the code generator and the device back end).
cargo metadata --locked --format-version 1 --manifest-path "${PKG_ROOT}/src/rust/Cargo.toml" \
  > "${WORK}/bridge.json"
cargo metadata --no-deps --format-version 1 --manifest-path "${ROOT}/Cargo.toml" \
  > "${WORK}/workspace.json"
CRATES="$(Rscript "${PKG_ROOT}/tools/first-party-crates.R" "${WORK}/bridge.json" "${WORK}/workspace.json")"
[ -n "${CRATES}" ] || die "no first-party crates found"

# The crates without their tests, the files they include from outside their own directory
# (docs/references), and a workspace that lists those crates only.
UPSTREAM="${WORK}/upstream/mantra"
paths=(docs/references/bibliography.json docs/references/methods.json)
for crate in ${CRATES}; do
  paths+=("crates/${crate}" ":(exclude)crates/${crate}/tests" ":(exclude)crates/${crate}/benches")
done
copy_tracked "${ROOT}" "${UPSTREAM}" "${paths[@]}"
Rscript "${PKG_ROOT}/tools/stage-manifests.R" "${ROOT}/Cargo.toml" "${UPSTREAM}/Cargo.toml" \
  "${STAGE}/src/rust/Cargo.toml" ${CRATES}

echo "[2/4] Vendoring the third-party crates ..."
(
  cd "${STAGE}/src/rust"
  cp -R "${UPSTREAM}" mantra
  cargo vendor --locked vendor > "${WORK}/vendor-config.log" 2> "${WORK}/cargo-vendor.log" ||
    { cat "${WORK}/cargo-vendor.log" >&2; die "cargo vendor --locked failed"; }
  cmp -s Cargo.lock "${PKG_ROOT}/src/rust/Cargo.lock" || die "Cargo.lock changed while vendoring"
)
cat > "${STAGE}/src/rust/vendor-config.toml" <<'CONFIG'
[source.crates-io]
replace-with = "vendored-sources"

[source.vendored-sources]
directory = "rust/vendor"
CONFIG

# Licence records of everything the package carries.
mkdir -p "${STAGE}/inst/licenses"
for file in LICENSE NOTICE THIRD_PARTY_NOTICES.md licenses/UCUM-LICENSE-1.1.md \
  crates/mantra-plot-render/fonts/LICENSE_DEJAVU; do
  cp "${ROOT}/${file}" "${STAGE}/inst/licenses/"
done
Rscript "${PKG_ROOT}/tools/vendor-licenses.R" "${STAGE}" "${OUT_DIR}/THIRD-PARTY-CRATES.tsv"

{
  echo "mantra: $(git -C "${ROOT}" rev-parse HEAD)"
  if [ -z "$(git -C "${ROOT}" status --porcelain -- Cargo.toml crates docs/references)" ]; then
    echo "mantra-tree: clean"
  else
    echo "mantra-tree: modified"
  fi
  echo "mantra-r: $(git -C "${PKG_ROOT}" rev-parse HEAD)"
} > "${STAGE}/src/rust/UPSTREAM"

# The unpacked trees are moved aside, not into the package.
(
  cd "${STAGE}/src/rust"
  tar ${TAR_FLAGS[@]+"${TAR_FLAGS[@]}"} -cf - vendor | xz -T1 -9 > vendor.tar.xz
  tar ${TAR_FLAGS[@]+"${TAR_FLAGS[@]}"} -cf - mantra | xz -T1 -9 > mantra.tar.xz
  mv vendor "${WORK}/vendor.unpacked"
  mv mantra "${WORK}/mantra.unpacked"
)

echo "[3/4] R CMD build ..."
(cd "${WORK}" && R CMD build "${PKG}" > "${WORK}/build.log" 2>&1) ||
  { cat "${WORK}/build.log" >&2; die "R CMD build failed"; }
mv -f "${WORK}/${TARBALL}" "${OUT_DIR}/${TARBALL}"

echo "[4/4] Checking the archive ..."
listing="$(tar -tzf "${OUT_DIR}/${TARBALL}")"
if grep -Eq '(^|/)(target|\.cargo|\.git)(/|$)|\.(o|so|dll|dylib|a|rlib)$' <<< "${listing}"; then
  die "the tarball contains build output"
fi
for file in src/rust/vendor.tar.xz src/rust/mantra.tar.xz src/rust/vendor-config.toml \
  src/rust/Cargo.lock src/rust/UPSTREAM inst/AUTHORS inst/licenses/LICENSE \
  inst/licenses/THIRD_PARTY_LICENSES.txt inst/licenses/UCUM-LICENSE-1.1.md; do
  grep -qx "${PKG}/${file}" <<< "${listing}" || die "${file} is missing from the tarball"
done
(
  cd "${OUT_DIR}"
  if command -v sha256sum > /dev/null; then
    sha256sum "${TARBALL}" THIRD-PARTY-CRATES.tsv
  else
    shasum -a 256 "${TARBALL}" THIRD-PARTY-CRATES.tsv
  fi > SHA256SUMS
)
ls -l "${OUT_DIR}/${TARBALL}"
