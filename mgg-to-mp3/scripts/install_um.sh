#!/bin/bash
set -euo pipefail

version="0.2.19"
base_url="https://git.um-react.app/um/cli/releases/download/v${version}"

usage() {
  echo "Usage: $0 DESTINATION_DIRECTORY" >&2
}

if [[ $# -ne 1 ]]; then
  usage
  exit 2
fi

destination_dir="$1"
machine="$(uname -m)"

case "$machine" in
  x86_64)
    platform="darwin-amd64"
    expected_sha256="72554e4c30954b01f2273cf495d0be1d511776508bd210640f6f270bda822807"
    ;;
  arm64|aarch64)
    platform="darwin-arm64"
    expected_sha256="e9e4c95492336f4518587fb4855defa813c1c1f5c4f2ba0cb194e5cd6c38e171"
    ;;
  *)
    echo "Unsupported macOS architecture: $machine" >&2
    exit 1
    ;;
esac

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Automatic installation is limited to macOS." >&2
  exit 1
fi

for command_name in curl shasum tar install; do
  command -v "$command_name" >/dev/null 2>&1 || {
    echo "Missing required command: $command_name" >&2
    exit 1
  }
done

mkdir -p "$destination_dir"
destination_dir="$(cd "$destination_dir" && pwd -P)"
destination="$destination_dir/um"
if [[ -e "$destination" ]]; then
  echo "Destination already exists: $destination" >&2
  exit 1
fi

temp_dir="$(mktemp -d "${TMPDIR:-/tmp}/mgg-to-mp3-install.XXXXXX")"
trap 'rm -rf "$temp_dir"' EXIT

archive_name="um-${platform}-v${version}.tar.gz"
archive_path="$temp_dir/$archive_name"
curl --http1.1 -L --fail --retry 8 --retry-all-errors --retry-delay 2 \
  -o "$archive_path" "$base_url/$archive_name"

actual_sha256="$(shasum -a 256 "$archive_path" | awk '{print $1}')"
if [[ "$actual_sha256" != "$expected_sha256" ]]; then
  echo "SHA-256 mismatch for $archive_name" >&2
  echo "Expected: $expected_sha256" >&2
  echo "Actual:   $actual_sha256" >&2
  exit 1
fi

tar -xzf "$archive_path" -C "$temp_dir" um
install -m 0755 "$temp_dir/um" "$destination"
"$destination" --version
echo "Installed: $destination"
