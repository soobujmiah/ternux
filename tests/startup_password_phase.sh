#!/usr/bin/env bash
# Fresh-install startup password phase: byte cap and Argon2id record.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
command -v argon2 >/dev/null 2>&1 || { echo "argon2 CLI is required; CI installs the Ubuntu package" >&2; exit 1; }

run_phase() {
  HOME="$1" TERNUX_STARTUP_PASSWORD="$2" NO_COLOR=1 bash -c '
    . "$1/lib/core.sh"; . "$1/lib/phases.sh"; . "$1/lib/auth.sh"
    tnx_distro_installed_managed_list() { :; }
    tnx_phase_startup_password
  ' _ "$ROOT"
}

mkdir -p "$TMP/over"
if run_phase "$TMP/over" "$(printf 'x%.0s' $(seq 1025))" >/dev/null 2>&1; then
  echo "FAIL: install phase accepted a startup password over 1024 bytes" >&2; exit 1
fi
[ ! -e "$TMP/over/.config/ternux/startup-password" ] || { echo "FAIL: over-limit password was persisted" >&2; exit 1; }

mkdir -p "$TMP/fresh"
run_phase "$TMP/fresh" "fresh-install-pass" >/dev/null
record="$(cat "$TMP/fresh/.config/ternux/startup-password")"
[[ "$record" == "v2 \$argon2id\$v=19\$m=32768,t=3,p=1\$"* ]] || { echo "FAIL: fresh install did not write an Argon2id record" >&2; exit 1; }
HOME="$TMP/fresh" bash -c '. "$1/lib/core.sh"; . "$1/lib/auth.sh"; _tnx_auth_verify_record fresh-install-pass "$HOME/.config/ternux/startup-password"' _ "$ROOT" ||
  { echo "FAIL: fresh Argon2id record does not verify" >&2; exit 1; }
echo "PASS: install-time startup password is capped and stored as Argon2id"
