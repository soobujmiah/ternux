#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/home" "$TMP/prefix"
export HOME="$TMP/home" PREFIX="$TMP/prefix" TERNUX_STATE_DIR="$TMP/state" TERNUX_LOG_DIR="$TMP/log"

# Exercise the real guest-login timeout validation as well as the generated
# root setup script, while replacing only the device-facing commands.
. "$ROOT/lib/core.sh"
. "$ROOT/lib/phases.sh"
tnx_distro() { printf '%s\n' debian; }
tnx_distro_profile() { TNX_DP_FAMILY=apt; }
tnx_request_microphone_permission() { return 0; }
tnx_request_camera_permission() { return 0; }
_tnx_configure_pulse_bridge() { _TNX_PULSE_CHANGED=0; return 0; }
_tnx_configure_guest_codex_installer_default() { return 0; }
script_index=0
timeout() {
  [[ "$1" == --signal=TERM && "$2" == --kill-after=1 ]] || return 90
  shift 2
  printf '%s\n' "$1" >> "$TMP/guest-timeouts"
  shift
  "$@"
}
proot-distro() {
  script_index=$((script_index + 1))
  if [[ " $* " == *" bash -c "* ]]; then
    printf '%s\n' "${@: -1}" > "$TMP/guest-${script_index}.sh"
  fi
  return 0
}
tnx_phase_audio_fonts ternux en_US.UTF-8 >/dev/null
[[ -s "$TMP/guest-1.sh" ]] || { echo 'FAIL: generated guest root script was not captured' >&2; exit 1; }
tnx_phase_audio_fonts ternux C.UTF-8 >/dev/null
[[ -s "$TMP/guest-3.sh" ]] || { echo 'FAIL: generated C.UTF-8 guest script was not captured' >&2; exit 1; }
[[ -s "$TMP/guest-4.sh" ]] && grep -Fq "export LANG='C.UTF-8'" "$TMP/guest-4.sh" || {
  echo 'FAIL: C.UTF-8 was not persisted in the guest user shell' >&2; exit 1;
}
grep -Fq "Using glibc's built-in C.UTF-8 locale; skipping locale package configuration." "$TMP/guest-3.sh" || {
  echo 'FAIL: C.UTF-8 default did not bypass locale package configuration' >&2; exit 1;
}
grep -qx 4800 "$TMP/guest-timeouts" || { echo 'FAIL: guest login rejected the audio recovery timeout' >&2; exit 1; }
if tnx_guest_login --_tnx-timeout-seconds 4801 -- true >/dev/null 2>&1; then
  echo 'FAIL: guest login accepted a timeout above its maximum' >&2
  exit 1
fi
bash -n "$TMP/guest-1.sh"

printf '#!%s\n' "$(command -v bash)" > "$TMP/bin/timeout"
cat >> "$TMP/bin/timeout" <<'MOCK'
set -e
while (($#)); do
  case "$1" in
    --signal=*|--kill-after=*) shift ;;
    [0-9]*) shift; break ;;
    *) echo "unexpected timeout argument: $1" >&2; exit 90 ;;
  esac
done
exec "$@"
MOCK
printf '#!%s\n' "$(command -v bash)" > "$TMP/bin/apt-get"
cat >> "$TMP/bin/apt-get" <<'MOCK'
set -e
REPAIR=0
while [[ "${1:-}" == -c ]]; do
  [[ -n "${2:-}" ]] || exit 95
  FIXTURE_APT_CONFIG="$2"
  shift 2
done
if [[ "${1:-}" == -f ]]; then REPAIR=1; shift; fi
if [[ "${1:-}" == check ]]; then
  [[ "${FIXTURE_CHECK_FAIL:-0}" != 1 || "${FIXTURE_RETRY_FAIL:-0}" == 1 ]] || exit 1
  exit 0
fi
if [[ "${1:-}" == update ]]; then : > "$FIXTURE_APT_UPDATE"; exit 0; fi
if [[ "${1:-}" == install ]]; then
  [[ -n "${FIXTURE_APT_CONFIG:-}" && -f "$FIXTURE_APT_CONFIG" ]] || exit 96
  grep -Fqx '#clear DPkg::Pre-Install-Pkgs;' "$FIXTURE_APT_CONFIG" || exit 97
  [[ " $* " == *" -o Dpkg::Use-Pty=0 "* ]] || exit 94
  if [[ "$REPAIR" == 1 ]]; then
    : > "$FIXTURE_APT_REPAIR"
    [[ "${FIXTURE_APT_REPAIR_FAIL:-0}" != 1 ]] || exit 124
    exit 0
  fi
  if [[ "${FIXTURE_STATUS_FD:-0}" == 1 ]]; then
    [[ " $* " == *" -o APT::Status-Fd=3 "* ]] || exit 93
    printf '%s\n' 'pmstatus:libc-bin:arm64:42.0:Unpacking libc-bin' >&3
  fi
  if [[ "${FIXTURE_RETRY_MISSING:-0}" == 1 ]]; then
    if [[ -e "$FIXTURE_FIRST_INSTALL" ]]; then
      [[ ! -e "$FIXTURE_DPKG_PENDING" && -e "$FIXTURE_APT_REPAIR" ]] || exit 1
      : > "$FIXTURE_RETRY_DONE"
      if [[ "${FIXTURE_RETRY_FAIL:-0}" == 1 ]]; then
        : > "$FIXTURE_DPKG_PENDING"
        exit 124
      fi
      exit 0
    fi
    : > "$FIXTURE_FIRST_INSTALL"
  fi
  if [[ "${FIXTURE_APT_INSTALL_RC:-124}" == 0 ]]; then
    [[ ! -e "$FIXTURE_DPKG_PENDING" ]] || { echo "APT ran before dpkg repair" >&2; exit 1; }
    exit 0
  fi
  : > "$FIXTURE_DPKG_PENDING"
  exit 124
fi
echo "unexpected apt-get invocation: $*" >&2
exit 91
MOCK
printf '#!%s\n' "$(command -v bash)" > "$TMP/bin/dpkg"
cat >> "$TMP/bin/dpkg" <<'MOCK'
set -e
for arg in "$@"; do
  if [[ "$arg" == --audit ]]; then
    [[ "${FIXTURE_AUDIT_FAIL:-0}" != 1 ]] || exit 1
    if [[ -e "$FIXTURE_DPKG_PENDING" ]]; then
      printf '%s\n' 'libc6:arm64: package is unpacked but not configured'
    fi
    exit 0
  fi
done
for arg in "$@"; do
  if [[ "$arg" == --configure ]]; then
    [[ "${FIXTURE_CONFIGURE_FAIL:-0}" != 1 ]] || exit 1
    : > "$FIXTURE_DPKG_CONFIGURED"
    rm -f "$FIXTURE_DPKG_PENDING"
    exit 0
  fi
done
echo "unexpected dpkg invocation: $*" >&2
exit 92
MOCK
printf '#!%s\n' "$(command -v bash)" > "$TMP/bin/dpkg-query"
cat >> "$TMP/bin/dpkg-query" <<'MOCK'
if [[ "${FIXTURE_PACKAGES_MISSING:-0}" == 1 || ( "${FIXTURE_RETRY_MISSING:-0}" == 1 && ! -e "$FIXTURE_RETRY_DONE" ) ]]; then
  printf '%s\n' 'not-installed'
else
  printf '%s\n' installed
fi
MOCK
printf '#!%s\n' "$(command -v bash)" > "$TMP/bin/locale-gen"
cat >> "$TMP/bin/locale-gen" <<'MOCK'
exit 0
MOCK
printf '#!%s\n' "$(command -v bash)" > "$TMP/bin/grep"
cat >> "$TMP/bin/grep" <<MOCK
for arg in "\$@"; do
  [[ "\$arg" == /etc/locale.gen ]] && exit 0
done
exec "$(command -v grep)" "\$@"
MOCK
chmod +x "$TMP/bin/"*

export FIXTURE_DPKG_PENDING="$TMP/dpkg-pending" FIXTURE_DPKG_CONFIGURED="$TMP/dpkg-configured" FIXTURE_APT_REPAIR="$TMP/apt-repair" FIXTURE_APT_UPDATE="$TMP/apt-update" FIXTURE_CHECK_FAIL=1
PATH="$TMP/bin:$PATH" bash "$TMP/guest-3.sh" > "$TMP/output-c-utf8.log" 2>&1
grep -Fq 'Using glibc' "$TMP/output-c-utf8.log"
[ ! -e "$FIXTURE_APT_UPDATE" ] || { echo 'FAIL: built-in C.UTF-8 unexpectedly refreshed APT' >&2; exit 1; }
# All packages already installed, clean dpkg and healthy dependencies: no
# repository refresh or install transaction is needed, but locale-gen runs.
FIXTURE_CHECK_FAIL=0 PATH="$TMP/bin:$PATH" bash "$TMP/guest-1.sh" > "$TMP/output-fast.log" 2>&1
[ ! -e "$FIXTURE_APT_UPDATE" ] && grep -Fq 'skipping redundant APT refresh and install' "$TMP/output-fast.log"
grep -Fq 'Region-specific locale setup may take several minutes' "$TMP/output-fast.log"
echo 'PASS: already-installed healthy locale package skip redundant transactions'
# A failed audit must never be accepted as clean, even if it prints nothing.
FIXTURE_AUDIT_FAIL=1 FIXTURE_CHECK_FAIL=0 FIXTURE_APT_INSTALL_RC=0 PATH="$TMP/bin:$PATH" bash "$TMP/guest-1.sh" > "$TMP/output-audit-error.log" 2>&1
[ -e "$FIXTURE_APT_UPDATE" ] && ! grep -Fq 'skipping redundant APT refresh and install' "$TMP/output-audit-error.log"
rm -f "$FIXTURE_APT_UPDATE"
echo 'PASS: an audit command failure never enters the fast path'

PATH="$TMP/bin:$PATH" bash "$TMP/guest-1.sh" > "$TMP/output.log" 2>&1 || {
  cat "$TMP/output.log" >&2
  echo 'FAIL: interrupted locale package setup did not recover automatically' >&2
  exit 1
}
grep -Fq 'automatically completing dpkg configuration' "$TMP/output.log"
grep -Fq 'package configuration was recovered and the locale package is installed; continuing.' "$TMP/output.log"
[[ -e "$FIXTURE_DPKG_CONFIGURED" && -e "$FIXTURE_APT_REPAIR" && ! -e "$FIXTURE_DPKG_PENDING" ]] || {
  echo 'FAIL: dpkg configure and APT dependency repair were not both run' >&2
  exit 1
}
echo 'PASS: interrupted locale APT setup repairs dpkg and continues when packages are complete'
# An APT dependency repair timeout is surfaced separately from the first timeout.
rm -f "$FIXTURE_DPKG_PENDING" "$FIXTURE_APT_REPAIR"
if FIXTURE_APT_REPAIR_FAIL=1 PATH="$TMP/bin:$PATH" bash "$TMP/guest-1.sh" > "$TMP/output-repair-timeout.log" 2>&1; then
  echo 'FAIL: failed dependency repair was ignored' >&2; exit 1
fi
grep -Eq 'APT dependency repair finished in [0-9]+ seconds \(status 124\)' "$TMP/output-repair-timeout.log"
grep -Fq 'APT could not repair the interrupted package transaction' "$TMP/output-repair-timeout.log"
echo 'PASS: dependency repair timeout is reported separately'

# Guest APT status records survive the generated script on fd 3.
rm -f "$FIXTURE_DPKG_PENDING"
FIXTURE_STATUS_FD=1 FIXTURE_APT_INSTALL_RC=0 PATH="$TMP/bin:$PATH" bash "$TMP/guest-1.sh" 3> "$TMP/apt-status.log" > /dev/null 2>&1
grep -Fxq 'pmstatus:libc-bin:arm64:42.0:Unpacking libc-bin' "$TMP/apt-status.log"
echo 'PASS: guest locale APT emits status-fd records'
_tnx_progress_consume_apt_status_fd fixture < "$TMP/apt-status.log"
[[ "$(sed -n '1p' "$TERNUX_LOG_DIR/progress.subtask")" == 'libc-bin:arm64' ]]
[[ "$(sed -n '2p' "$TERNUX_LOG_DIR/progress.subtask")" == 42 ]]
printf '%s\n' 'pmstatus:dpkg-exec:0:Running dpkg' | _tnx_progress_consume_apt_status_fd fixture
[[ "$(sed -n '1p' "$TERNUX_LOG_DIR/progress.subtask")" == 'libc-bin:arm64' ]]
echo 'PASS: multi-arch package progress reaches the dashboard snapshot'

# Scenario 2: dpkg was already interrupted before this phase started (left by
# an earlier phase). The installer must repair it before APT runs, without a
# manual `dpkg --configure -a` inside the guest.
rm -f "$FIXTURE_DPKG_PENDING" "$FIXTURE_DPKG_CONFIGURED" "$FIXTURE_APT_REPAIR"
: > "$FIXTURE_DPKG_PENDING"
FIXTURE_APT_INSTALL_RC=0 PATH="$TMP/bin:$PATH" bash "$TMP/guest-1.sh" > "$TMP/output-prerepair.log" 2>&1 || {
  cat "$TMP/output-prerepair.log" >&2
  echo 'FAIL: pre-existing interrupted dpkg was not repaired before APT install' >&2
  exit 1
}
grep -Fq 'Interrupted dpkg configuration found; automatically completing it before installing locale package' "$TMP/output-prerepair.log"
[[ -e "$FIXTURE_DPKG_CONFIGURED" && ! -e "$FIXTURE_DPKG_PENDING" ]] || {
  echo 'FAIL: pre-repair did not run dpkg --configure -a before APT install' >&2
  exit 1
}
echo 'PASS: pre-existing interrupted dpkg is repaired before APT install without a manual guest step'

# Scenario 3: recovery completes, but the first failed transaction never
# installed all requested packages. Retry installation after dependency repair.
rm -f "$FIXTURE_DPKG_PENDING" "$FIXTURE_DPKG_CONFIGURED" "$FIXTURE_APT_REPAIR"
export FIXTURE_FIRST_INSTALL="$TMP/first-install" FIXTURE_RETRY_DONE="$TMP/retry-done"
FIXTURE_RETRY_MISSING=1 PATH="$TMP/bin:$PATH" bash "$TMP/guest-1.sh" > "$TMP/output-retry.log" 2>&1 || {
  cat "$TMP/output-retry.log" >&2
  echo 'FAIL: missing packages were not retried after dpkg recovery' >&2
  exit 1
}
grep -Fq 'Retrying missing locale packages after dpkg recovery' "$TMP/output-retry.log"
[[ -e "$FIXTURE_RETRY_DONE" && ! -e "$FIXTURE_DPKG_PENDING" ]] || exit 1
echo 'PASS: missing locale package are retried after recovery'

# Retry itself times out after unpacking: recover again, report its actual
# status, and only continue if the requested packages and dpkg state are sound.
rm -f "$FIXTURE_FIRST_INSTALL" "$FIXTURE_RETRY_DONE" "$FIXTURE_DPKG_PENDING" "$FIXTURE_DPKG_CONFIGURED" "$FIXTURE_APT_REPAIR"
FIXTURE_RETRY_MISSING=1 FIXTURE_RETRY_FAIL=1 PATH="$TMP/bin:$PATH" bash "$TMP/guest-1.sh" > "$TMP/output-retry-failure.log" 2>&1 || {
  cat "$TMP/output-retry-failure.log" >&2; exit 1
}
grep -Fq 'APT retry exited with status 124' "$TMP/output-retry-failure.log"
grep -Fq 'Retry left packages unpacked; attempting final dpkg recovery' "$TMP/output-retry-failure.log"
[[ ! -e "$FIXTURE_DPKG_PENDING" ]] || exit 1
echo 'PASS: failed retry reports status and repairs interrupted dpkg'

# Clean dpkg state is not enough: missing requested packages must still fail.
rm -f "$FIXTURE_FIRST_INSTALL" "$FIXTURE_RETRY_DONE" "$FIXTURE_DPKG_PENDING" "$FIXTURE_DPKG_CONFIGURED" "$FIXTURE_APT_REPAIR"
if FIXTURE_RETRY_MISSING=1 FIXTURE_RETRY_FAIL=1 FIXTURE_PACKAGES_MISSING=1 PATH="$TMP/bin:$PATH" bash "$TMP/guest-1.sh" > "$TMP/output-still-missing.log" 2>&1; then
  echo 'FAIL: missing packages were reported as installed after recovery' >&2; exit 1
fi
grep -Fq 'Locale package setup failed' "$TMP/output-still-missing.log"
echo 'PASS: retry recovery does not hide missing packages'

# An actual dpkg configuration failure must stop the phase, not hide errors.
rm -f "$FIXTURE_DPKG_CONFIGURED" "$FIXTURE_APT_REPAIR"
: > "$FIXTURE_DPKG_PENDING"
if FIXTURE_CONFIGURE_FAIL=1 PATH="$TMP/bin:$PATH" bash "$TMP/guest-1.sh" > "$TMP/output-failure.log" 2>&1; then
  echo 'FAIL: unrecoverable dpkg configuration was ignored' >&2
  exit 1
fi
grep -Fq 'dpkg could not configure the interrupted packages' "$TMP/output-failure.log"
echo 'PASS: unrecoverable dpkg errors stop the phase'
