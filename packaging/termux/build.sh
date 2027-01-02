#!/data/data/com.termux/files/usr/bin/bash
set -euo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
manifest_template="$repo_root/packaging/termux/manifest.json"
artifact_dir="$repo_root/artifacts/ternux-apt"
output_dir="$artifact_dir/debs"
tool="${TERMUX_CREATE_PACKAGE:-termux-create-package}"

package=ternux
version_override=""

usage() {
  cat <<'HELP'
Usage: bash packaging/termux/build.sh [--package NAME] [--version VERSION]

Builds one .deb from packaging/termux/manifest.json into
artifacts/ternux-apt/debs/. The defaults are the stable package
"ternux" at the TERNUX_VERSION read from lib/core.sh. The development
package "ternux-dev" (normally built with a
"<version>+git.<short-sha>" version) conflicts with and replaces
"ternux", so pkg can swap the two channels with a plain install.
HELP
}

while (($#)); do
  case "$1" in
    --package)
      (($# >= 2)) || { printf 'Missing value for --package.\n' >&2; usage >&2; exit 2; }
      package=$2; shift 2 ;;
    --version)
      (($# >= 2)) || { printf 'Missing value for --version.\n' >&2; usage >&2; exit 2; }
      version_override=$2; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) printf 'Unknown option: %s\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
done

case "$package" in
  ternux|ternux-dev) ;;
  *) printf 'Unsupported package name: %s\n' "$package" >&2; exit 2 ;;
esac

if ! command -v "$tool" >/dev/null 2>&1; then
  printf 'Missing %s. In Termux, install it with: pkg install termux-create-package\n' "$tool" >&2
  exit 127
fi

version="${version_override:-$(sed -n 's/^TERNUX_VERSION="\([^"]*\)"$/\1/p' "$repo_root/lib/core.sh" | head -n 1)}"
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+([.+~-][A-Za-z0-9.+~-]+)?$ ]]; then
  printf 'Could not read a valid Ternux version from lib/core.sh.\n' >&2
  exit 1
fi

if [[ -L "$repo_root/artifacts" || -L "$artifact_dir" || -L "$output_dir" ]]; then
  printf 'Refusing to build through a symlinked artifacts directory.\n' >&2
  exit 1
fi
mkdir -p "$output_dir"
expected_output_dir="$(cd -- "$repo_root" && pwd -P)/artifacts/ternux-apt/debs"
actual_output_dir="$(cd -- "$output_dir" && pwd -P)"
if [[ "$actual_output_dir" != "$expected_output_dir" ]]; then
  printf 'Refusing package output outside the project artifacts directory.\n' >&2
  exit 1
fi
manifest="$(mktemp "${TMPDIR:-/tmp}/ternux-manifest.XXXXXX.json")"
trap 'rm -f "$manifest"' EXIT
sed -e "s/@VERSION@/$version/g" \
  -e "s/\"Package\": \"ternux\"/\"Package\": \"$package\"/" \
  "$manifest_template" > "$manifest"
if [[ "$package" == ternux-dev ]]; then
  sed -i '/"Package": "ternux-dev",/a\    "Conflicts": "ternux (>= 0)",\n    "Replaces": "ternux (>= 0)",' "$manifest"
fi

cd "$repo_root"
"$tool" "$manifest"
package_file="$output_dir/${package}_${version}_all.deb"
if [[ ! -s "$package_file" ]]; then
  printf 'Package builder did not create the expected artifact: %s\n' "$package_file" >&2
  exit 1
fi
find "$output_dir" -maxdepth 1 -type f -name "${package}_*_all.deb" \
  ! -name "${package_file##*/}" -delete
printf 'Built Ternux %s package %s in %s\n' "$package" "$version" "$output_dir"
