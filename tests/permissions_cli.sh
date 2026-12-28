#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# A stand-in for Termux:API's own program: it answers a request only when the
# permission is there, and otherwise replies with an error at once.
mkdir -p "$TMP/prefix/libexec" "$TMP/bin" "$TMP/home"
cat > "$TMP/prefix/libexec/termux-api" <<'API'
#!/bin/sh
printf '%s\n' "$*" >> "$API_LOG"
case "$1" in MicRecorder) item=mic ;; *) item=cam ;; esac
if [ ! -e "$API_STATE/$item" ]; then
  [ ! -e "$API_STATE/mute" ] || exit 0
  printf '{"error":"Please grant the following permission to use this command: android.permission.X"}\n'
elif [ "$item" = mic ]; then printf '{"isRecording":false}\n'
else echo 'ERROR: File path not passed'; fi
API
chmod 0755 "$TMP/prefix/libexec/termux-api"
export PREFIX="$TMP/prefix" HOME="$TMP/home" API_LOG="$TMP/api.log" API_STATE="$TMP/api" TERNUX_STATE_DIR="$TMP/state"
mkdir -p "$API_STATE"

in_terminal() { # keys, script
  printf '%s' "$1" | TERNUX_PERMISSION_WAIT=2 timeout 60 script -qec "bash -c '. \"$ROOT/lib/permissions.sh\"; tnx_android_app_state(){ echo installed; }; $2'" /dev/null
}

# Granted already: one status query each, no recording, no photo, no question.
: > "$API_STATE/mic"; : > "$API_STATE/cam"; : > "$API_LOG"
in_terminal '' 'tnx_cmd_mic; tnx_cmd_cam; tnx_install_android_permissions' > "$TMP/granted"
grep -q 'Nothing was recorded' "$TMP/granted"
grep -q 'No photo was taken' "$TMP/granted"
grep -q 'Microphone permission is granted' "$TMP/granted"
grep -q 'Camera permission is granted' "$TMP/granted"
if grep -q 'press Enter' "$TMP/granted"; then echo 'asked although the permission was there' >&2; exit 1; fi
if grep -Evx 'MicRecorder -a info|CameraPhoto --es camera 0' "$API_LOG"; then echo 'a permission check recorded or took a photo' >&2; exit 1; fi

# Missing: Android's dialog is up, so wait for Enter, then look again.
rm -f "$API_STATE/mic" "$API_STATE/cam"; : > "$API_LOG"
in_terminal $'\n\n\n\n' 'tnx_install_android_permissions; echo CONTINUES' > "$TMP/denied"
[ "$(grep -c '^MicRecorder' "$API_LOG")" -eq 3 ]
[ "$(grep -c '^CameraPhoto' "$API_LOG")" -eq 3 ]
grep -q 'Microphone permission is not granted; the installation continues' "$TMP/denied"
grep -q 'CONTINUES' "$TMP/denied"

# Nobody answers: a bounded wait, no second dialog for the same permission.
: > "$API_LOG"
sleep 8 | TERNUX_PERMISSION_WAIT=1 timeout 60 script -qec "bash -c '. \"$ROOT/lib/permissions.sh\"; tnx_android_app_state(){ echo installed; }; tnx_install_android_permissions; echo CONTINUES'" /dev/null > "$TMP/unanswered"
[ "$(wc -l < "$API_LOG")" -eq 2 ]
grep -q 'CONTINUES' "$TMP/unanswered"

# Without a terminal nothing can be answered, so an installation asks nothing.
: > "$API_LOG"
setsid -w bash -c '. "$1/lib/permissions.sh"; tnx_android_app_state(){ echo installed; }; tnx_install_android_permissions; TERNUX_JSON=1; tnx_cmd_cam || true' _ "$ROOT" </dev/null > "$TMP/no-terminal"
grep -q 'Unattended installation' "$TMP/no-terminal"
grep -Fq '"status":"interactive_required"' "$TMP/no-terminal"
[ "$(wc -l < "$API_LOG")" -eq 1 ]
: > "$API_LOG"
in_terminal '' 'TERNUX_YES=1 tnx_install_android_permissions; TERNUX_MANAGER_CLIENT=web tnx_install_android_permissions' > "$TMP/yes"
[ ! -s "$API_LOG" ]

# Allowed on Android during the wait: nobody presses Enter here, yet the
# installer notices by itself and continues. The instruction must also be
# visible in the output, not only on the tty prompt line.
rm -f "$API_STATE/mic"; : > "$API_STATE/cam"; : > "$API_LOG"
sleep 25 | TERNUX_PERMISSION_WAIT=20 timeout 90 script -qec "bash -c '. \"$ROOT/lib/permissions.sh\"; tnx_android_app_state(){ echo installed; }; (sleep 4; : > \"$API_STATE/mic\") & tnx_install_android_permissions; echo CONTINUES'" /dev/null > "$TMP/poll-granted"
grep -q 'Tap Allow' "$TMP/poll-granted"
grep -q 'Microphone permission is granted' "$TMP/poll-granted"
grep -q 'CONTINUES' "$TMP/poll-granted"
rm -f "$API_STATE/mic"

# A Termux:API that never answers is reported as such, not as a refusal.
: > "$API_STATE/mute"
in_terminal '' 'tnx_install_android_permissions' > "$TMP/mute"
grep -q 'did not answer about the microphone' "$TMP/mute"
rm -f "$API_STATE/mute"

env TERNUX_STATE_DIR="$TMP/state-no-api" HOME="$TMP/home-no-api" bash -c '
  . "$1/lib/permissions.sh"
  tnx_termux_api_app_installed(){ return 1; }
  tnx_request_host_mic_permission(){ return 1; }
  tnx_has_cmd(){ return 1; }
  TERNUX_JSON=1
  mic="$(tnx_cmd_mic)" && exit 1
  cam="$(tnx_cmd_cam)" && exit 1
  grep -Fq "\"status\":\"unavailable\"" <<<"$mic"
  grep -Fq "\"status\":\"unavailable\"" <<<"$cam"
  grep -Fiq "desktop" <<<"$mic"
  grep -Fq "Android Camera" <<<"$cam"
' _ "$ROOT"

# From its first phase to its last an installation asks nothing: no question, no
# Android permission and no sudo of the guest user, who would need a password.
python3 - "$ROOT" <<'PY'
import re, sys
text = open(sys.argv[1] + "/lib/phases.sh").read()
functions = dict(re.findall(r"^(\w+)\(\) \{\n(.*?)^\}", text, re.M | re.S))
phases = {name: body for name, body in functions.items() if name.startswith("tnx_phase_")}
assert len(phases) >= 14, sorted(phases)
for name, body in phases.items():
    code = "\n".join(line for line in body.splitlines() if not line.lstrip().startswith("#"))
    for word in ("tnx_confirm", "tnx_prompt_", "tnx_android_permission", "tnx_cmd_mic", "tnx_cmd_cam"):
        assert word not in code, f"{name} asks something: {word}"
    assert not re.search(r"(-l?c '|&& *|^\s*|--kill-after=\d+ \d+ )sudo (?!-n )", code, re.M), f"{name} needs the sudo password"
single = functions["tnx_install_single"]
assert single.index("Plan ready") < single.index("tnx_install_android_permissions") < single.index("for phase in $phases")
batch = functions["tnx_install"]
assert batch.index("Start the complete") < batch.index("tnx_install_android_permissions") < batch.index('tnx_install_single "${batch_args')
PY

printf 'permission CLI checks passed\n'
