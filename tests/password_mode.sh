#!/usr/bin/env bash
# Password mode (with-password vs no-password) and the native-GUI Zink
# prerequisites. Covers, without needing a device or a guest:
#  - tnx_password_mode resolution (env > saved state > required default)
#  - the canonical sudoers rule per mode, and the install password phases
#    honouring "none" (NOPASSWD + cleared passwords, no startup verifier)
#  - silent startup auth when no verifier exists (native and guest helper)
#  - tx password status|off bookkeeping
#  - the install-time password-mode prompt and --no-password parsing
#  - tnx_vulkan_probe_has_hardware recognising the Adreno/Freedreno stack
#  - mesa-vulkan-icd-freedreno joining the native GUI missing-packages list
#    exactly when an Adreno device has no host ICD and backend is not virgl
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/home" "$TMP/state" "$TMP/prefix" "$TMP/tmp"
export HOME="$TMP/home" TERNUX_STATE_DIR="$TMP/state" PREFIX="$TMP/prefix" TMPDIR="$TMP/tmp"
export NO_COLOR=1

fail() { printf 'not ok - %s\n' "$1" >&2; exit 1; }
pass() { printf 'ok - %s\n' "$1"; }

. "$ROOT/lib/core.sh"
. "$ROOT/lib/detect.sh"
. "$ROOT/lib/phases.sh"
. "$ROOT/lib/auth.sh"
. "$ROOT/lib/password.sh"
tnx_state_set user alice

# --- tnx_password_mode resolution -------------------------------------------
unset TERNUX_PASSWORD_MODE
[ "$(tnx_password_mode)" = required ] || fail "default password mode must be required"
tnx_state_set password_mode none
[ "$(tnx_password_mode)" = none ] || fail "saved password_mode none must win over the default"
TERNUX_PASSWORD_MODE=required [ "$(TERNUX_PASSWORD_MODE=required tnx_password_mode)" = required ] || fail "env TERNUX_PASSWORD_MODE must override saved state"
[ "$(TERNUX_PASSWORD_MODE=bogus tnx_password_mode)" = none ] || fail "bogus env mode must fall back to saved state"
unset TERNUX_PASSWORD_MODE
pass "tnx_password_mode resolution (env > state > required)"

# --- canonical sudoers rule ---------------------------------------------------
[ "$(tnx_sudoers_rule alice required)" = "alice ALL=(ALL:ALL) ALL" ] || fail "required sudoers rule"
[ "$(tnx_sudoers_rule alice none)" = "alice ALL=(ALL:ALL) NOPASSWD: ALL" ] || fail "none sudoers rule"
pass "tnx_sudoers_rule spells both modes canonically"

# --- Vulkan probe recognises Adreno/Freedreno without a deviceType line -----
freedreno_only='GPU0:
deviceName = Adreno (TM) 825
driverName = freedreno'
tnx_vulkan_probe_has_hardware "$freedreno_only" || fail "freedreno driverName alone must count as hardware"
adreno_name='GPU0:
deviceName = Adreno (TM) 730
driverName = somethingelse'
tnx_vulkan_probe_has_hardware "$adreno_name" || fail "Adreno deviceName must count as hardware"
llvmpipe_only='GPU0:
deviceType = PHYSICAL_DEVICE_TYPE_INTEGRATED_GPU
deviceName = llvmpipe
driverName = llvmpipe'
if tnx_vulkan_probe_has_hardware "$llvmpipe_only"; then fail "llvmpipe must never count as hardware"; fi
if tnx_vulkan_probe_has_hardware ""; then fail "empty probe must not count as hardware"; fi
pass "tnx_vulkan_probe_has_hardware Adreno/Freedreno recognition"

# --- native GUI missing packages: host ICD for Zink on Adreno ----------------
: > "$TMP/kgsl-3d0"
tnx_state_set backend ""
missing="$(TERNUX_KGSL_DEVICE="$TMP/kgsl-3d0" tnx_native_gui_missing_packages)"
printf '%s\n' "$missing" | grep -qx mesa-vulkan-icd-freedreno ||
  fail "Adreno device without host ICD must list mesa-vulkan-icd-freedreno, got: $missing"
mkdir -p "$PREFIX/share/vulkan/icd.d"
: > "$PREFIX/share/vulkan/icd.d/freedreno_icd.aarch64.json"
missing="$(TERNUX_KGSL_DEVICE="$TMP/kgsl-3d0" tnx_native_gui_missing_packages)"
if printf '%s\n' "$missing" | grep -qx mesa-vulkan-icd-freedreno; then
  fail "host ICD present must not re-list mesa-vulkan-icd-freedreno"
fi
rm -f "$PREFIX/share/vulkan/icd.d/freedreno_icd.aarch64.json"
# The saved backend is the guest launcher's last resolution; a guest VirGL
# resolution must not suppress the ICD offer or force the native desktop
# onto VirGL on an Adreno device (device evidence: kept setting VirGL).
tnx_state_set backend virgl
missing="$(TERNUX_KGSL_DEVICE="$TMP/kgsl-3d0" tnx_native_gui_missing_packages)"
printf '%s\n' "$missing" | grep -qx mesa-vulkan-icd-freedreno ||
  fail "a saved guest virgl backend must not suppress the Zink ICD offer on Adreno, got: $missing"
tnx_state_set backend ""
pass "native GUI missing-package list gates the Freedreno ICD on KGSL"

# --- install password phases in none mode (mocked guest login) ----------------
guest_calls="$TMP/guest-calls"; guest_stdin="$TMP/guest-stdin"; : > "$guest_calls"; : > "$guest_stdin"
tnx_guest_login() {
  printf '%s\n' "$*" >> "$guest_calls"
  cat >> "$guest_stdin" 2>/dev/null || true
  return 0
}
export TERNUX_PASSWORD_MODE=none
TERNUX_USER_PASSWORD="" tnx_phase_user_password alice || fail "none-mode user phase must succeed without a password"
grep -Fq "alice ALL=(ALL:ALL) NOPASSWD: ALL" "$guest_calls" || fail "none-mode user phase must install the NOPASSWD rule"
grep -Fxq "alice:" "$guest_stdin" || fail "none-mode user phase must clear the user password"
: > "$guest_calls"; : > "$guest_stdin"
TERNUX_USER_PASSWORD="" tnx_phase_root_password || fail "none-mode root phase must succeed without a password"
grep -Fxq "root:" "$guest_stdin" || fail "none-mode root phase must clear the root password"
unset TERNUX_PASSWORD_MODE
pass "install password phases honour no-password mode"

# --- Debian pam_unix refuses an empty root password (device evidence) -------
# chpasswd answers "No password has been supplied" and pam_chauthtok fails
# for root only; the phase must lock the account instead of failing.
tnx_guest_login() {
  printf '%s\n' "$*" >> "$guest_calls"
  case "$*" in
    *chpasswd*)
      local data; data="$(cat)"
      printf '%s\n' "$data" >> "$guest_stdin"
      [ "$data" = "root:" ] && return 1 ;;
  esac
  return 0
}
: > "$guest_calls"; : > "$guest_stdin"
TERNUX_PASSWORD_MODE=none TERNUX_USER_PASSWORD="" tnx_phase_root_password ||
  fail "root phase must fall back to locking when PAM refuses an empty root password"
grep -Fq "usermod -L" "$guest_calls" ||
  fail "root phase must fall back to usermod -L, got calls: $(cat "$guest_calls")"
grep -Fxq "root:" "$guest_stdin" || fail "root phase must try the empty password first"
pass "root password falls back to account lock when PAM refuses an empty password"

# --- install password phases in required mode (regression) --------------------
: > "$guest_calls"; : > "$guest_stdin"
TERNUX_PASSWORD_MODE=required TERNUX_USER_PASSWORD=s3cret tnx_phase_user_password alice || fail "required-mode user phase"
grep -Fq "alice ALL=(ALL:ALL) ALL" "$guest_calls" || fail "required-mode user phase must install the password rule"
if grep -Fq NOPASSWD "$guest_calls"; then fail "required mode must not write NOPASSWD"; fi
grep -Fxq "alice:s3cret" "$guest_stdin" || fail "required-mode user phase must set the given password"
: > "$guest_calls"; : > "$guest_stdin"
TERNUX_PASSWORD_MODE=required TERNUX_USER_PASSWORD=s3cret tnx_phase_root_password || fail "required-mode root phase"
grep -Fxq "root:s3cret" "$guest_stdin" || fail "required-mode root phase must reuse the sudo password"
pass "install password phases unchanged in required mode"

# --- startup phase in none mode creates no verifier ---------------------------
mkdir -p "$TMP/home-none"
( HOME="$TMP/home-none" TERNUX_PASSWORD_MODE=none TERNUX_STARTUP_PASSWORD="" bash -c '
    . "$1/lib/core.sh"; . "$1/lib/phases.sh"; . "$1/lib/auth.sh"
    tnx_phase_startup_password
  ' _ "$ROOT" >/dev/null 2>&1 ) || fail "none-mode startup phase must succeed with no password"
[ ! -e "$TMP/home-none/.config/ternux/startup-password" ] || fail "none-mode startup phase must not create a verifier"
pass "none-mode startup phase installs no startup password"

# --- native startup auth is silent when no verifier exists --------------------
mkdir -p "$HOME/.config/ternux"
out="$(tnx_cmd_auth startup 2>&1)" || fail "tx auth startup with no verifier must succeed"
[ -z "$out" ] || fail "tx auth startup with no verifier must be silent, got: $out"
pass "native shells open silently in no-password mode"

# --- guest authenticate helper: absent passes, symlink fails closed ----------
helper="$TMP/ternux-authenticate"
sed "s#/run/ternux/startup-password#$TMP/auth-file#" "$ROOT/lib/ternux-assets/bin/ternux-authenticate" > "$helper"
rm -f "$TMP/auth-file"
sh "$helper" </dev/null >/dev/null 2>&1 || fail "guest helper must pass when no verifier is bound (none mode)"
: > "$TMP/auth-target"
ln -s "$TMP/auth-target" "$TMP/auth-file"
if sh "$helper" </dev/null >/dev/null 2>&1; then fail "guest helper must fail closed on a symlinked verifier"; fi
rm -f "$TMP/auth-file"
pass "guest authenticate helper treats a missing verifier as off, symlink as unsafe"

# --- tx password status + off --------------------------------------------------
_tnx_password_guests() { printf 'debian\n'; }
_tnx_password_guest_sudo_mode() { printf 'none'; }
tnx_state_set password_mode none
out="$(tnx_cmd_password status)" || fail "tx password status"
printf '%s\n' "$out" | grep -Fq "Startup password: off" || fail "status must report startup off, got: $out"
printf '%s\n' "$out" | grep -Fq "debian: passwordless sudo" || fail "status must report guest sudo mode, got: $out"
printf '%s\n' "$out" | grep -Fq "Password mode: none" || fail "status must report stored mode, got: $out"

apply_calls="$TMP/apply-calls"; : > "$apply_calls"
_tnx_password_apply_guest() { printf '%s %s %s\n' "$1" "$2" "$3" >> "$apply_calls"; return 0; }
tnx_confirm() { return 0; }
printf 'v2 dummy\n' > "$HOME/.config/ternux/startup-password"; chmod 600 "$HOME/.config/ternux/startup-password"
tnx_cmd_password off >/dev/null || fail "tx password off"
[ ! -e "$HOME/.config/ternux/startup-password" ] || fail "tx password off must remove the startup verifier"
grep -Eq '^debian [a-z_][a-z0-9_-]* none$' "$apply_calls" || fail "tx password off must apply none mode to installed guests, got: $(cat "$apply_calls")"
[ "$(tnx_state_get password_mode)" = none ] || fail "tx password off must save password_mode=none"
out="$(tnx_cmd_password bogus 2>&1)"; [ $? -eq 2 ] || fail "tx password bogus must be a usage error"
printf '%s\n' "$out" | grep -Fq "startup | sudo | on | off | status" || fail "usage must list on/off/status, got: $out"
pass "tx password status/off and usage"

# --- password-mode prompt -------------------------------------------------------
tnx_confirm() { return 1; }
[ "$(tnx_prompt_password_mode)" = none ] || fail "answering no at the password prompt must give mode none"
tnx_confirm() { return 0; }
[ "$(tnx_prompt_password_mode)" = required ] || fail "answering yes at the password prompt must give mode required"
tnx_state_set password_mode none
# Simulate pressing Enter: tnx_confirm then answers with its default.
tnx_confirm() { [ "${2:-yes}" = yes ]; }
[ "$(tnx_prompt_password_mode)" = none ] || fail "on a no-password device the prompt must default to no"
tnx_state_set password_mode required
pass "install-time password-mode prompt (explicit answer and stored default)"

# --- --no-password parsing reaches validation without asking for passwords ----
run_single() {
  HOME="$TMP/home-single" TERNUX_STATE_DIR="$TMP/state-single" PREFIX="$TMP/prefix" TMPDIR="$TMP/tmp" \
  bash -c '. "$1/lib/core.sh"; . "$1/lib/phases.sh"; . "$1/lib/auth.sh"; ROOT="$1"; shift; tnx_install_single "$@"' _ "$ROOT" "$@" </dev/null 2>&1
}
mkdir -p "$TMP/home-single" "$TMP/state-single"
out="$(run_single --no-password --yes --backend bogus)"; rc=$?
[ $rc -eq 2 ] || fail "--no-password --backend bogus must fail validation rc=2, got rc=$rc: $out"
printf '%s\n' "$out" | grep -Fq -- "--backend must be auto, zink or virgl" || fail "expected backend validation error, got: $out"
if printf '%s\n' "$out" | grep -Fqi "password"; then fail "--no-password install must not mention password prompts here, got: $out"; fi
out="$(run_single --password-mode bogus --yes)"; rc=$?
[ $rc -eq 2 ] || fail "--password-mode bogus must fail rc=2, got rc=$rc: $out"
printf '%s\n' "$out" | grep -Fq -- "--password-mode must be required or none" || fail "expected password-mode validation error, got: $out"
pass "install_single parses --no-password / --password-mode and skips password prompts"

printf 'PASS: password mode (install choice, phases, on/off/status, Zink prerequisites)\n'
