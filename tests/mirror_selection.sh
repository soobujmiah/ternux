#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export HOME="$TMP/home" PREFIX="$TMP/prefix" TMPDIR="$TMP/tmp" TERNUX_STATE_DIR="$TMP/state" NO_COLOR=1
mkdir -p "$HOME" "$TMPDIR" "$PREFIX/etc/apt" "$PREFIX/etc/termux/mirrors/asia" "$PREFIX/etc/termux/mirrors/europe"
. "$ROOT/lib/phases.sh"
printf '%s\n' 'deb https://old.example/termux-main stable main' 'deb https://other.example/extra stable main' > "$PREFIX/etc/apt/sources.list"
printf '%s\n' 'MAIN="https://fast.example/termux-main"' > "$PREFIX/etc/termux/mirrors/europe/fast"
printf '%s\n' 'MAIN="https://broken.example/termux-main"' > "$PREFIX/etc/termux/mirrors/asia/broken"
curl() {
  case "$*" in
    *broken.example*) printf '200 999999'; return 28 ;;
    *fast.example*) printf '206 50000' ;;
    *old.example*) printf '200 1000' ;;
    *) return 1 ;;
  esac
}
_tnx_select_fastest_mirror >/dev/null
grep -Fxq 'deb https://fast.example/termux-main stable main' "$PREFIX/etc/apt/sources.list"
grep -Fxq 'deb https://other.example/extra stable main' "$PREFIX/etc/apt/sources.list"
printf '%s\n' 'deb https://other.example/extra unstable extra' > "$PREFIX/etc/apt/sources.list"
! _tnx_select_fastest_mirror >/dev/null
[ "$(cat "$PREFIX/etc/apt/sources.list")" = 'deb https://other.example/extra unstable extra' ]
echo 'PASS: mirror probes cover all regions, reject failed transfers and preserve unrelated sources'
