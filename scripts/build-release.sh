#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: scripts/build-release.sh <version-label> [output-directory]

Build a deterministic source archive from RELEASE_REF (default: HEAD):
  <output-directory>/awesome-agent-rules-<version-label>.tar.gz
  <output-directory>/SHA256SUMS

The version label is normally the Git tag, for example v1.0.0.
The archive is created with git archive and gzip -n; no generated or ignored
working-tree files are included. Existing files in the output directory with
the same names are replaced.
EOF
}

die() {
  printf 'Error: %s\n' "$1" >&2
  exit 1
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

if (( $# < 1 || $# > 2 )); then
  usage >&2
  exit 2
fi

version_label="$1"
output_dir="${2:-dist}"
[[ "$version_label" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || die "Version label may contain only letters, digits, dots, underscores, and hyphens."

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
release_ref="${RELEASE_REF:-HEAD}"
commit="$(git -C "$repo_root" rev-parse --verify "${release_ref}^{commit}" 2>/dev/null)" || die "Cannot resolve Git ref '$release_ref'."

archive_name="awesome-agent-rules-${version_label}.tar.gz"
archive_prefix="awesome-agent-rules-${version_label}/"
mkdir -p "$output_dir"
output_dir="$(cd "$output_dir" && pwd)"
tmp_dir="$(mktemp -d "${TMPDIR:-/tmp}/awesome-agent-rules-release.XXXXXX")"
cleanup() {
  rm -rf "$tmp_dir"
}
trap cleanup EXIT

git -C "$repo_root" archive --format=tar --prefix="$archive_prefix" "$commit" | gzip -n > "$tmp_dir/$archive_name"
[[ -s "$tmp_dir/$archive_name" ]] || die "Git archive did not produce an archive."

if command -v sha256sum >/dev/null 2>&1; then
  ( cd "$tmp_dir" && sha256sum "$archive_name" ) > "$tmp_dir/SHA256SUMS"
elif command -v shasum >/dev/null 2>&1; then
  ( cd "$tmp_dir" && shasum -a 256 "$archive_name" ) > "$tmp_dir/SHA256SUMS"
else
  die "sha256sum or shasum is required to create SHA256SUMS."
fi

mv "$tmp_dir/$archive_name" "$output_dir/$archive_name"
mv "$tmp_dir/SHA256SUMS" "$output_dir/SHA256SUMS"

printf 'Built %s from %s (%s)\n' "$output_dir/$archive_name" "$release_ref" "$commit"
printf 'Wrote %s\n' "$output_dir/SHA256SUMS"
