#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
for mode in single batch multi; do
  mkdir -p "$TMP/$mode/home" "$TMP/$mode/prefix"
  env HOME="$TMP/$mode/home" PREFIX="$TMP/$mode/prefix" TERNUX_STATE_DIR="$TMP/$mode/state" TERNUX_LOG_DIR="$TMP/$mode/log" TERNUX_UI=off TERNUX_USER_PASSWORD=test TERNUX_STARTUP_PASSWORD=test NO_COLOR=1 TERM=dumb COLUMNS=48 MODE="$mode" bash -c '
    . "$1/lib/phases.sh"
    tnx_require_termux(){ :; }; tnx_confirm(){ :; }
    tnx_install_reset_missing_guest_state(){ :; }
    tnx_brand_banner(){ :; }
    for phase in preflight packages cli debian root_password user_password startup_password gpu audio_fonts launcher aliases extras phantom verify; do
      eval "tnx_phase_${phase}(){ :; }"
    done
    case "$MODE" in
      single) tnx_install --distro debian --yes ;;
      batch) tnx_install --distros debian --yes ;;
      multi) tnx_install --distros debian,ubuntu --yes ;;
    esac
  ' _ "$ROOT" > "$TMP/$mode/output" 2>&1
  output="$TMP/$mode/output"
  [[ $(grep -c '^Next steps' "$output") == 1 ]] || { cat "$output"; echo "wrong next-step count: $mode" >&2; exit 1; }
  grep -q 'db (user), dbroot' "$output"
  grep -q '(root)' "$output"
  grep -q 'tx -h' "$output"
  if [[ $mode == multi ]]; then
    grep -q 'ub (user), ubroot' "$output"
    grep -q 'Multi-guest installation complete' "$output"
  else
    ! grep -q 'Multi-guest installation complete' "$output"
    grep -q 'Install Complete' "$output"
  fi
  # No recap line is clipped with the dashboard's truncation sentinel.
  ! grep -q '^.*~ *|$' "$output"
done
for width in 24 36 48 80; do
  COLUMNS="$width" NO_COLOR=1 TERM=dumb bash -c '. "$1/lib/ui.sh"; tnx_next_steps "Open the Debian user shell: db" "Open the Debian root shell: dbroot" "More commands: tx -h"' _ "$ROOT" > "$TMP/width"
  awk -v width="$width" 'length($0) > width { exit 1 }' "$TMP/width" || { echo "Next-step output exceeded $width columns" >&2; exit 1; }
  grep -q dbroot "$TMP/width"
done
echo 'PASS: single and multi-guest installs have one scrollback recap and usable shortcuts'
