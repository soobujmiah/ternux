# Android permission helpers exposed through the shared tx/ternux command core.
. "$(dirname "${BASH_SOURCE[0]}")/core.sh"
# shellcheck source=lib/detect.sh
. "$(dirname "${BASH_SOURCE[0]}")/detect.sh"

tnx_termux_api_app_installed() { tnx_detect_android_app_installed com.termux.api; }

# granted | missing | unavailable, for mic or cam. Termux:API checks the Android
# permission before it looks at a request, so a status query (mic) and a photo
# request without a file name (cam) answer the question without recording or
# taking a picture. When the permission is missing, Termux:API replies at once
# and leaves Android's own dialog on the screen.
_tnx_android_permission_probe() {
  local api="${PREFIX:-/data/data/com.termux/files/usr}/libexec/termux-api" answer="" granted=""
  local -a request=()
  case "$1" in
    mic) request=(MicRecorder -a info); granted='"isRecording"' ;;
    cam) request=(CameraPhoto --es camera 0); granted='File path not passed' ;;
    *) return 2 ;;
  esac
  if [ -x "$api" ] && tnx_has_cmd timeout; then
    answer="$(timeout 10 "$api" "${request[@]}" 2>/dev/null </dev/null || true)"
  fi
  case "$answer" in
    *"grant the following permission"*) echo missing ;;
    *"$granted"*) echo granted ;;
    *) echo unavailable ;;
  esac
}

# Wait (bounded by TERNUX_PERMISSION_WAIT, default 60s) while Android's own
# dialog is on the screen. Returns 0 when the permission shows up granted,
# 1 when the person pressed Enter here (caller re-checks at once), 2 when
# the bound expired. Polling the probe is the point: tapping Allow on
# Android is enough and the wait ends by itself -- nobody has to find this
# terminal and press Enter. Android cannot be bypassed: no app may grant
# itself a runtime permission, so the tap is always the person's. The poll
# interval stays above the shortest waits callers set, so a short bounded
# wait still probes no more than it asked for.
_tnx_permission_wait_answer() {
  local item="$1" tty_fd="$2" wait_s="${TERNUX_PERMISSION_WAIT:-60}" deadline last_poll
  case "$wait_s" in *[!0-9]*|'') wait_s=60 ;; esac
  deadline=$((SECONDS + wait_s))
  last_poll=$SECONDS
  while [ "$SECONDS" -lt "$deadline" ]; do
    IFS= read -r -t 1 -u "$tty_fd" _
    if [ "$?" -le 1 ]; then
      # 0: Enter pressed. 1: the terminal went away; either way the caller
      # re-checks now instead of spinning on a dead descriptor.
      printf '\n' >&"$tty_fd"
      return 1
    fi
    if [ $((SECONDS - last_poll)) -ge 3 ]; then
      last_poll=$SECONDS
      if [ "$(_tnx_android_permission_probe "$item")" = granted ]; then
        printf '\n' >&"$tty_fd"
        return 0
      fi
    fi
  done
  printf '\n' >&"$tty_fd"
  return 2
}

# Ask Android for one permission and wait, for a bounded time, until the person
# has answered. _TNX_PERMISSION_RESULT: granted, denied, unanswered,
# interactive_required (no terminal to wait on) or unavailable.
tnx_android_permission_request() {
  local item="$1" label="Microphone" attempt tty_fd="" wait_rc=0
  [ "$item" != cam ] || label="Camera"
  _TNX_PERMISSION_RESULT=unavailable
  for attempt in 1 2 3; do
    case "$(_tnx_android_permission_probe "$item")" in
      granted) _TNX_PERMISSION_RESULT=granted; break ;;
      missing) ;;
      *) break ;;
    esac
    # Android shows no dialog after two refusals, so there is nothing to wait for.
    [ "$attempt" -lt 3 ] || { _TNX_PERMISSION_RESULT=denied; break; }
    if [ -z "$tty_fd" ]; then
      if { exec {tty_fd}<>/dev/tty; } 2>/dev/null; then :
      else tty_fd=""; _TNX_PERMISSION_RESULT=interactive_required; break; fi
    fi
    # Say it where it cannot be missed: a full info line in the scrollback
    # and the log, not only the no-newline tty prompt (which the installer
    # frame and Android's own dialog easily hide). Tapping Allow on Android
    # ends the wait by itself; Enter here is the manual way to re-check.
    if [ "$attempt" -eq 1 ]; then
      tnx_info "Android is asking whether Termux:API may use the $label. Tap Allow in Android's dialog; this continues by itself as soon as you do -- or press Enter here to check now."
      printf '%s?%s Waiting for Android'\''s answer about the %s: tap Allow there, or press Enter here to check now: ' "$TNX_CC" "$TNX_C0" "$label" >&"$tty_fd"
    else
      tnx_info "$label is still not allowed. Tap Allow in Android's dialog if it asks again; this continues by itself then -- or press Enter here to check now."
      printf '%s?%s Still waiting for the %s: tap Allow there, or press Enter here to check now: ' "$TNX_CC" "$TNX_C0" "$label" >&"$tty_fd"
    fi
    _tnx_permission_wait_answer "$item" "$tty_fd"; wait_rc=$?
    case "$wait_rc" in
      0) _TNX_PERMISSION_RESULT=granted; break ;;
      2) _TNX_PERMISSION_RESULT=unanswered; break ;;
    esac
  done
  [ -z "$tty_fd" ] || exec {tty_fd}>&-
  return 0
}

# Every Android permission an installation needs, asked before its first phase.
# Nobody is there to answer in an unattended run, so that asks nothing. A
# refusal never stops the installation.
tnx_install_android_permissions() {
  local api="${PREFIX:-/data/data/com.termux/files/usr}/libexec/termux-api" item
  if [ "${TERNUX_YES:-0}" = 1 ] || [ "${TERNUX_JSON:-0}" = 1 ] || [ -n "${TERNUX_MANAGER_CLIENT:-}" ] || ! { : </dev/tty; } 2>/dev/null; then
    tnx_info "Unattended installation: microphone and camera permission are not requested. Use tx mic and tx cam later."
    return 0
  fi
  if [ "$(tnx_android_app_state com.termux.api)" = "not installed" ]; then
    tnx_info "The Termux:API app is not installed, so microphone and camera permission cannot be requested. After installing it, use tx mic and tx cam."
    return 0
  fi
  tnx_step "Android permissions"
  if [ ! -x "$api" ]; then
    # Normally part of the package phase; here it is needed a little earlier.
    tnx_info "Installing the small termux-api package that asks for them..."
    tnx_termux_pkg install -y termux-api </dev/null >/dev/null 2>&1 || true
  fi
  for item in mic cam; do
    tnx_android_permission_request "$item"
    [ "$item" = mic ] && set -- Microphone || set -- Camera
    case "$_TNX_PERMISSION_RESULT" in
      granted) tnx_ok "$1 permission is granted." ;;
      denied|unanswered) tnx_warn "$1 permission is not granted; the installation continues. Use tx $item when you want it." ;;
      *) tnx_info "Termux:API did not answer about the ${1,,}; the installation continues. Use tx $item later." ;;
    esac
  done
  tnx_state_set android_permissions_asked 1
}

tnx_permission_result() {
  local command="$1" status="$2" message="$3"
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_init
    tnx_json_add "command" "$command"
    tnx_json_add "status" "$status"
    tnx_json_add "message" "$message"
    tnx_json_add "timestamp" "$(__tnx_ts)"
    tnx_json_add "version" "$TERNUX_VERSION"
    tnx_json_end
  else
    case "$status" in
      granted) tnx_ok "$message" ;;
      prompted) tnx_info "$message" ;;
      *) tnx_fail "$message" ;;
    esac
  fi
}

tnx_request_host_mic_permission() {
  local sources source rc=1
  tnx_has_cmd pactl && tnx_has_cmd parec && tnx_has_cmd timeout || return 1
  sources="$(pactl list sources short 2>/dev/null)" || return 1
  source="$(printf '%s\n' "$sources" | awk '$2 == "Ternux_Microphone" {print $2; exit}')"
  [ -n "$source" ] || return 1
  tnx_info "Termux:API is unavailable. Opening the built-in desktop microphone for up to 3 seconds; audio is discarded. Allow Android's Termux microphone prompt if it appears."
  timeout 3 parec --device "$source" --file-format=raw /dev/null >/dev/null 2>&1 && rc=0 || rc=$?
  case "$rc" in
    0|124) return 0 ;;
    *) return 1 ;;
  esac
}

tnx_cmd_mic() {
  [ "$#" -eq 0 ] || { tnx_fail "Usage: tx mic"; return 2; }
  if tnx_termux_api_app_installed; then
    tnx_android_permission_request mic
    case "$_TNX_PERMISSION_RESULT" in
      granted)
        tnx_permission_result mic granted "Termux:API may use the microphone. Nothing was recorded."; return 0 ;;
      interactive_required)
        tnx_permission_result mic interactive_required "Android is asking for the microphone permission. Answer it on the screen, then run tx mic again."; return 2 ;;
      denied|unanswered)
        tnx_permission_result mic denied "Termux:API may not use the microphone. Allow Microphone for Termux:API in Android's settings, then run tx mic again."; return 1 ;;
    esac
  fi
  if tnx_request_host_mic_permission; then
    tnx_permission_result mic prompted "Termux:API is not available; the built-in OpenSL microphone path was opened briefly. Allow Termux's Android microphone prompt if shown, then use the desktop mic normally."; return 0
  fi
  tnx_permission_result mic unavailable "No Termux:API recorder or active OpenSL microphone source was found. Desktop audio and GUI still work; install the Termux:API companion plus pkg package for API recording, or start the desktop and allow Termux microphone access when a guest app first captures."; return 1
}

tnx_cmd_cam() {
  [ "$#" -eq 0 ] || { tnx_fail "Usage: tx cam"; return 2; }
  _TNX_PERMISSION_RESULT=unavailable
  ! tnx_termux_api_app_installed || tnx_android_permission_request cam
  case "$_TNX_PERMISSION_RESULT" in
    granted)
      tnx_permission_result cam granted "Termux:API may use the camera. No photo was taken."; return 0 ;;
    interactive_required)
      tnx_permission_result cam interactive_required "Android is asking for the camera permission. Answer it on the screen, then run tx cam again."; return 2 ;;
    denied|unanswered)
      tnx_permission_result cam denied "Termux:API may not use the camera. Allow Camera for Termux:API in Android's settings, then run tx cam again."; return 1 ;;
    *)
      tnx_permission_result cam unavailable "Termux:API camera is unavailable. Install the Termux:API companion and pkg package to request camera permission; without it, use Android Camera and open the photo from the guest file manager. The Ternux desktop remains usable."; return 1 ;;
  esac
}
