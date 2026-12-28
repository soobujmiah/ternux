#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$BASH_SOURCE")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export HOME="$TMP/home" PREFIX="$TMP/prefix" TERNUX_STATE_DIR="$TMP/state" NO_COLOR=1 TERM=dumb
mkdir -p "$HOME" "$PREFIX" "$TERNUX_STATE_DIR"
. "$ROOT/lib/phases.sh"

mode=pkg-failure
smoke_count=0
LOG="$TMP/commands"
: > "$LOG"

tnx_spin_run() {
  local label="$1"; shift
  [ "$label" != "Install the Termux:X11 client" ] || { printf 'x11-client\n' >> "$LOG"; return 0; }
  "$@"
}
tnx_termux_pkg() {
  printf 'pkg:%s\n' "$*" >> "$LOG"
  case "$mode:$1" in
    pkg-failure:update|pkg-failure:upgrade) return 1 ;;
    *) return 0 ;;
  esac
}
tnx_termux_apt_get() {
  printf 'apt:%s\n' "$*" >> "$LOG"
  return 0
}
tnx_has_cmd() { return 0; }
_tnx_host_download_tools_smoke() {
  smoke_count=$((smoke_count + 1))
  printf 'smoke:%s\n' "$smoke_count" >> "$LOG"
  if [ "$mode" = smoke-failure ] && [ "$smoke_count" -eq 1 ]; then return 1; fi
  return 0
}
proot-distro() { return 0; }
termux-x11() { return 0; }
pulseaudio() { return 0; }
setsid() { return 0; }

tnx_phase_packages auto
grep -q '^pkg:update ' "$LOG"
grep -q '^apt:update ' "$LOG"
grep -q '^apt:full-upgrade ' "$LOG"
grep -q '^smoke:1$' "$LOG"
! grep -q '^pkg:upgrade ' "$LOG"

# A successful pkg upgrade can still leave a new curl/libcurl with mismatched
# libraries. Detect that before issuing any more pkg commands.
mode=upgrade-breaks-curl
curl_state=working
smoke_count=0
: > "$LOG"
tnx_termux_pkg() {
  printf 'pkg:%s\n' "$*" >> "$LOG"
  case "$1" in
    update) return 0 ;;
    upgrade) curl_state=broken; return 0 ;;
    install) [ "$curl_state" = working ] ;;
  esac
}
tnx_termux_apt_get() {
  printf 'apt:%s\n' "$*" >> "$LOG"
  case "$1" in full-upgrade) curl_state=working ;; esac
  return 0
}
_tnx_host_curl_smoke() {
  printf 'curl-smoke:%s\n' "$curl_state" >> "$LOG"
  [ "$curl_state" = working ]
}
_tnx_host_download_tools_smoke() { printf 'smoke\n' >> "$LOG"; return 0; }
tnx_phase_packages auto
upgrade_line="$(grep -n '^pkg:upgrade ' "$LOG" | head -1 | cut -d: -f1)"
repair_line="$(grep -n '^apt:full-upgrade ' "$LOG" | head -1 | cut -d: -f1)"
next_pkg_line="$(grep -n '^pkg:install ' "$LOG" | head -1 | cut -d: -f1)"
test -n "$upgrade_line" && test -n "$repair_line" && test -n "$next_pkg_line"
test "$upgrade_line" -lt "$repair_line" && test "$repair_line" -lt "$next_pkg_line"
grep -q '^curl-smoke:broken$' "$LOG"
grep -q '^curl-smoke:working$' "$LOG"

mode=smoke-failure
smoke_count=0
: > "$LOG"
tnx_termux_pkg() { printf 'pkg:%s\n' "$*" >> "$LOG"; return 0; }
_tnx_host_download_tools_smoke() {
  smoke_count=$((smoke_count + 1))
  printf 'smoke:%s\n' "$smoke_count" >> "$LOG"
  if [ "$mode" = smoke-failure ] && [ "$smoke_count" -eq 1 ]; then return 1; fi
  return 0
}
tnx_phase_packages auto
grep -q '^apt:update ' "$LOG"
grep -q '^apt:full-upgrade ' "$LOG"
grep -q '^smoke:2$' "$LOG"
echo 'PASS: Termux package failures and curl/library mismatches recover through apt-get before further pkg operations'

# TUR is optional: a down TUR mirror must neither take x11-repo down with
# it in one bundled transaction nor fail a phase whose required packages
# all landed. It warns and the phase succeeds.
: > "$LOG"
tnx_termux_pkg() {
  printf 'pkg:%s\n' "$*" >> "$LOG"
  case "$*" in *tur-repo*) return 1 ;; esac
  return 0
}
_tnx_host_download_tools_smoke() { return 0; }
tnx_phase_packages auto > "$TMP/tur-out" 2>&1
grep -q 'continuing without it' "$TMP/tur-out"
if grep '^pkg:install .*tur-repo' "$LOG" | grep -q 'x11-repo'; then
  echo 'tur-repo is still bundled into the x11-repo transaction' >&2; exit 1
fi
grep -q '^pkg:install .*x11-repo' "$LOG"
printf 'PASS: an unavailable TUR repository warns but does not fail the packages phase\n'

# An early step that fails but is healed by later steps is judged by the
# final verification -- and named, never silent. Here both X11 clients
# fail, yet every required binary works afterwards.
: > "$LOG"
tnx_termux_pkg() {
  printf 'pkg:%s\n' "$*" >> "$LOG"
  case "$*" in
    *termux-x11-nightly*) return 1 ;;
    *' termux-x11'*) return 1 ;;
  esac
  return 0
}
tnx_phase_packages auto > "$TMP/healed-out" 2>&1
grep -q 'needed repair (Termux:X11 client)' "$TMP/healed-out"
grep -q 'Base packages installed and verified' "$TMP/healed-out"
printf 'PASS: a healed package step warns by name and the phase succeeds on final verification\n'

# A mirror that answers the probe but fails the real update (HTTP 429):
# the phase switches mirrors by itself and carries on -- the user must
# never need termux-change-repo, let alone a VPN, to install.
: > "$LOG"
mkdir -p "$PREFIX/etc/apt"
printf 'deb https://mirror-a.example/termux-main stable main\n' > "$PREFIX/etc/apt/sources.list"
_tnx_switch_mirror() {
  printf 'switch\n' >> "$LOG"
  printf 'deb https://mirror-b.example/termux-main stable main\n' > "$PREFIX/etc/apt/sources.list"
}
sleep() { :; }
tnx_termux_pkg() {
  printf 'pkg:%s\n' "$*" >> "$LOG"
  case "$1" in
    update)
      if grep -q 'mirror-a' "$PREFIX/etc/apt/sources.list"; then return 1; fi
      return 0 ;;
  esac
  return 0
}
_tnx_host_download_tools_smoke() { return 0; }
tnx_phase_packages auto > "$TMP/mirror-out" 2>&1
grep -q '^switch$' "$LOG"
grep -q 'Switched to the next Termux mirror' "$TMP/mirror-out"
grep -q 'mirror-b' "$PREFIX/etc/apt/sources.list"
printf 'PASS: a rate-limited mirror is switched away from automatically and the update then succeeds\n'

# apt aborts the WHOLE bulk transaction when one package cannot be
# fetched, so every bulk retry fails together and nothing lands -- the
# device shape behind "Still missing after install: proot-distro
# pulseaudio". The installer must fall back to one-by-one installs:
# mesa-demos stays unavailable (named, not fatal) while the essentials
# land and the phase succeeds.
: > "$LOG"
mkdir -p "$TMP/fakebin"
export PATH="$TMP/fakebin:$PATH"
printf '#!/bin/sh\nexit 1\n' > "$TMP/fakebin/apt-get"
chmod +x "$TMP/fakebin/apt-get"
unset -f pulseaudio proot-distro setsid
hash -r
_tnx_switch_mirror() { return 1; }
_tnx_package_available() { return 0; }
dpkg() { return 0; }
_tnx_host_download_tools_smoke() { return 0; }
tnx_termux_pkg() {
  printf 'pkg:%s\n' "$*" >> "$LOG"
  case "$1" in
    install)
      case " $* " in *" pulseaudio "*" proot-distro "*) return 1 ;; esac
      case " $* " in *" mesa-demos "*) return 1 ;; esac
      local last="${@: -1}"
      printf '#!/bin/sh\nexit 0\n' > "$TMP/fakebin/$last"
      chmod +x "$TMP/fakebin/$last"
      case "$last" in
        util-linux) cp "$TMP/fakebin/$last" "$TMP/fakebin/setsid" ;;
        termux-x11-nightly) cp "$TMP/fakebin/$last" "$TMP/fakebin/termux-x11" ;;
      esac
      return 0 ;;
  esac
  return 0
}
tnx_phase_packages auto > "$TMP/per-package-out" 2>&1
grep -q 'installing Termux packages one by one' "$TMP/per-package-out"
grep -q 'could not be installed:.*mesa-demos' "$TMP/per-package-out"
grep -q '^pkg:install .*virglrenderer-android' "$LOG"
grep -Eq '^pkg:install .* pulseaudio$' "$LOG"
grep -Eq '^pkg:install .* proot-distro$' "$LOG"
grep -q 'Base packages installed and verified' "$TMP/per-package-out"
printf 'PASS: one unfetchable package no longer blocks the core set; essentials install one by one and the unavailable one is named\n'

# Even when every transaction reports success a required binary can be
# absent afterwards. The final verification installs exactly the missing
# tools one by one before it is allowed to fail the phase.
: > "$LOG"
rm -f "$TMP/fakebin/pulseaudio" "$TMP/fakebin/proot-distro" "$TMP/fakebin/setsid" "$TMP/fakebin/util-linux"
hash -r
tnx_termux_pkg() {
  printf 'pkg:%s\n' "$*" >> "$LOG"
  case "$1" in
    install)
      case " $* " in
        *" pulseaudio "*" proot-distro "*) return 0 ;;
      esac
      local last="${@: -1}"
      case "$last" in
        pulseaudio|proot-distro)
          printf '#!/bin/sh\nexit 0\n' > "$TMP/fakebin/$last"; chmod +x "$TMP/fakebin/$last" ;;
        util-linux)
          printf '#!/bin/sh\nexit 0\n' > "$TMP/fakebin/setsid"; chmod +x "$TMP/fakebin/setsid" ;;
        termux-x11-nightly)
          printf '#!/bin/sh\nexit 0\n' > "$TMP/fakebin/termux-x11"; chmod +x "$TMP/fakebin/termux-x11" ;;
      esac
      return 0 ;;
  esac
  return 0
}
tnx_phase_packages auto > "$TMP/heal-out" 2>&1
grep -q 'installing them one by one' "$TMP/heal-out"
grep -q 'Missing required tools installed on individual retry' "$TMP/heal-out"
grep -Eq '^pkg:install .* pulseaudio$' "$LOG"
grep -q 'Base packages installed and verified' "$TMP/heal-out"
printf 'PASS: a required binary missing after successful transactions is installed by the final verification retry\n'

# A package name that no repository carries fails identically on every
# mirror, so switching mirrors over it is pure waste (a device log showed
# four mirror switches burned on 'mesa-utils', which Termux does not
# publish at all). Unavailable names are detected from the index up
# front, named, and skipped -- with zero mirror-switch attempts.
: > "$LOG"
_tnx_switch_mirror() { printf 'switch\n' >> "$LOG"; return 1; }
_tnx_package_available() { [ "$1" != mesa-demos ]; }
tnx_termux_pkg() {
  printf 'pkg:%s\n' "$*" >> "$LOG"
  return 0
}
tnx_phase_packages auto > "$TMP/filter-out" 2>&1
grep -q 'Not available in the Termux repositories, skipping: mesa-demos' "$TMP/filter-out"
! grep -q '^switch$' "$LOG"
! grep -Eq '^pkg:install .* mesa-demos' "$LOG"
grep -q 'Base packages installed and verified' "$TMP/filter-out"
printf 'PASS: a package missing from every index is skipped by name without mirror-switch churn\n'

# A user with an already-installed Ternux host CLI must be able to repair the
# exact curl/OpenSSL mismatch without first relying on the broken curl binary.
. "$ROOT/lib/repair.sh"
repair_curl=broken
: > "$LOG"
tnx_has_cmd() { [ "$1" = curl ]; }
curl() { [ "$repair_curl" = working ]; }
tnx_termux_apt_get() {
  printf 'repair-apt:%s\n' "$*" >> "$LOG"
  case "$*" in
    *full-upgrade*) repair_curl=working ;;
  esac
  return 0
}
tnx_ok() { :; }
tnx_warn() { :; }
tnx_fail() { printf '%s\n' "$*" >> "$LOG"; }
_TNX_REPAIR_CHANGED=0
_tnx_repair_curl
test "$_TNX_REPAIR_CHANGED" = 1
grep -q '^repair-apt:update -y -o Dpkg::Options::=--force-confold -o Dpkg::Options::=--force-confdef$' "$LOG"
grep -q '^repair-apt:full-upgrade -y -o Dpkg::Options::=--force-confold -o Dpkg::Options::=--force-confdef$' "$LOG"
! grep -q '^pkg:' "$LOG"
printf 'PASS: curl repair recovers a broken Termux host from apt-get without invoking broken pkg/curl paths\n'
