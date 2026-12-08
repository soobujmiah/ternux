#!/data/data/com.termux/files/usr/bin/bash
# =============================================================================
#  ternux — clean removal script
#
#  Usage
#    curl -fsSL https://soobujmiah.github.io/ternux/uninstall.sh | bash
#    bash uninstall.sh [session|launcher|state|container|all] [--yes]
#    bash uninstall.sh [1|2|3|4|5] [--yes]
#
#  Copyright (c) 2026 Sobuj Miah (@soobujmiah)
#  Licensed under the GNU General Public License v3.0 or later.
#  https://github.com/soobujmiah/ternux
# =============================================================================
set -u

# Detect and delegate to ternux CLI if available
for _try in \
  "${TERNUX_HOST_PREFIX:-/data/data/com.termux/files/usr}/bin/ternux" \
  "${PREFIX:-}/bin/ternux" \
  "$HOME/.local/bin/ternux" \
  "$(cd "$(dirname "$0")" && pwd)/bin/ternux"; do
  if [ -x "$_try" ]; then
    exec "$_try" uninstall "$@"
  fi
done

# Local checkout fallback: run the same scoped implementation directly.
_root="$(cd "$(dirname "$0")" && pwd)"
if [ -f "$_root/lib/core.sh" ] && [ -f "$_root/lib/uninstall.sh" ]; then
  # shellcheck source=lib/core.sh
  . "$_root/lib/core.sh"
  # shellcheck source=lib/uninstall.sh
  . "$_root/lib/uninstall.sh"
  tnx_cmd_uninstall "$@"
  exit $?
fi

# Direct-pipe fallback: fetch the same scoped implementation used by the CLI.
# Download one pinned, SHA-256-verified source archive (same commit/digest
# pair install.sh and lib/core.sh carry) rather than three individual files
# from the mutable `main` branch, so this published curl route cannot be
# pointed at arbitrary future (or attacker-controlled) history. Keep this
# pin aligned with install.sh/lib/core.sh; refresh all three together after
# reviewing the archive and verifying its digest.
_TNX_BOOTSTRAP_COMMIT="f67e54c80669ad35a1c265b5b46e1c7e84eaf2e4"
_TNX_BOOTSTRAP_SHA256="b235b5415fcc1ae6798e05f0c9c8c03ce09faebbe30bb1ca9101aa925d666129"
_TNX_REMOTE_LOADED=0
_tnx_load_remote_uninstaller() {
  local url="https://codeload.github.com/soobujmiah/ternux/tar.gz/${_TNX_BOOTSTRAP_COMMIT}"
  local tmpdir="" archive="" listing="" root_name="" root="" file=""

  command -v tar >/dev/null 2>&1 || return 1
  command -v sha256sum >/dev/null 2>&1 || return 1
  tmpdir="$(mktemp -d "${TMPDIR:-/tmp}/ternux-uninstall.XXXXXX")" || return 1
  archive="$tmpdir/ternux.tar.gz"
  listing="$tmpdir/archive.list"

  if command -v curl >/dev/null 2>&1; then
    curl -fsSL --max-time 60 "$url" -o "$archive" 2>/dev/null || { rm -rf "$tmpdir"; return 1; }
  elif command -v wget >/dev/null 2>&1; then
    wget -q --timeout=60 "$url" -O "$archive" 2>/dev/null || { rm -rf "$tmpdir"; return 1; }
  else
    rm -rf "$tmpdir"
    return 1
  fi

  printf "%s  %s\n" "$_TNX_BOOTSTRAP_SHA256" "$archive" | sha256sum --check --status || {
    rm -rf "$tmpdir"; return 1;
  }

  if ! tar -tzf "$archive" > "$listing" 2>/dev/null ||
     grep -qE '^/|(^|/)\.\.(/|$)' "$listing"; then
    rm -rf "$tmpdir"; return 1;
  fi
  root_name="$(sed -n '1{s#/.*##;p;}' "$listing")"
  case "$root_name" in ternux-*) ;; *) root_name="" ;; esac
  if [ -z "$root_name" ] || grep -qv "^${root_name}/" "$listing" ||
     ! tar -xzf "$archive" -C "$tmpdir"; then
    rm -rf "$tmpdir"; return 1;
  fi
  root="$tmpdir/$root_name"

  for file in core.sh desktop.sh uninstall.sh; do
    [ -f "$root/lib/$file" ] && bash -n "$root/lib/$file" 2>/dev/null || {
      rm -rf "$tmpdir"; return 1;
    }
  done

  # shellcheck disable=SC1090
  . "$root/lib/core.sh" || { rm -rf "$tmpdir"; return 1; }
  # lib/uninstall.sh locates these downloaded modules beside itself.
  . "$root/lib/desktop.sh" || { rm -rf "$tmpdir"; return 1; }
  # shellcheck disable=SC1090
  . "$root/lib/uninstall.sh" || { rm -rf "$tmpdir"; return 1; }
  rm -rf "$tmpdir"
  _TNX_REMOTE_LOADED=1
  tnx_cmd_uninstall "$@"
}

_tnx_load_remote_uninstaller "$@"
_tnx_rc=$?
[ "$_TNX_REMOTE_LOADED" = "1" ] && exit "$_tnx_rc"

cat >&2 << 'EOF'
[FATAL] Could not load the scoped ternux uninstaller.

Preferred recovery:
  git clone https://github.com/soobujmiah/ternux.git
  cd ternux
  bash uninstall.sh

If the ternux CLI is installed, run:
  ternux uninstall

No components were removed by this fallback.
EOF
exit "$_tnx_rc"
