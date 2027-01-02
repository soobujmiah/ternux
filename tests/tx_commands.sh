#!/usr/bin/env bash
# `tx COMMAND` is the whole command line: every typed operation is reachable
# without a word in between, the older `tx manager COMMAND` still works, and the
# desktop commands keep their meaning. Also the parts of `tx info` that were
# slow or wrong on a phone, and the programs of the native Termux desktop.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export HOME="$TMP/home" PREFIX="$TMP/data/com.termux/files/usr" TMPDIR="$TMP/tmp"
export TERNUX_STATE_DIR="$HOME/state" TERNUX_LOG_DIR="$TMP/log"
mkdir -p "$HOME" "$PREFIX/bin" "$TMPDIR" "$TERNUX_LOG_DIR" "$TERNUX_STATE_DIR"
unset TERNUX_MANAGER_CLIENT
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

# A copy whose operations and commands only say that they were reached.
cp -r "$ROOT/lib" "$TMP/lib"
mkdir -p "$TMP/bin"; cp "$ROOT/bin/ternux" "$TMP/bin/ternux"
cat >> "$TMP/lib/manager.sh" <<'STUB'
tnx_manager_dispatch() { printf 'op %s\n' "$*"; }
tnx_cmd_manager_start() { echo service; }
STUB
for module in desktop:start,stop,restart,status distro:distro theme:theme storage:storage info:info update:update blender:blender; do
  for name in $(tr , ' ' <<<"${module#*:}"); do printf 'tnx_cmd_%s() { printf "cmd %s %%s\\n" "$*"; }\n' "$name" "$name" >> "$TMP/lib/${module%%:*}.sh"; done
done
tx() { TERNUX_LIB_DIR="$TMP/lib" TERNUX_FORCE_LIB_DIR=1 bash "$TMP/bin/ternux" "$@" 2>&1; }
is() { local want="$1" got; shift; got="$(tx "$@")"; [ "$got" = "$want" ] || fail "tx $*: got '$got', want '$want'"; }
K=0123456789abcdef0123456789abcdef P="sha256:$(printf 'a%.0s' $(seq 64))"

is "op manager.guests cli" guests
is "op manager.guests cli" guest list
is "op manager.backup.create cli" backup create
is "op manager.backup cli" backup list
is "op manager.ssh cli" ssh status
is "op manager.schedule.list cli" schedule
is "op manager.workload.list cli" workload
is "op manager.boot.status cli" boot
is "op manager.migrate.recover cli" migrate --recover
is "op manager.app.list cli" app
is "op manager.app.install cli gimp,vlc-qt" app install gimp vlc-qt
is "op manager.app.install cli gimp --idempotency-key $K" app install gimp --idempotency-key $K
is "op manager.guest.stop cli debian $P" guest stop debian "$P"
# The service has a name of its own; start and stop are the desktops.
is "op manager.status cli" service
is "op manager.start cli" service start
is "cmd start debian" start debian
is "cmd status " status
# A person needs no plan ID and gets the ordinary command.
is "cmd start debian" guest start debian
is "cmd distro uninstall debian" guest uninstall debian
[[ "$(TERNUX_MANAGER_CLIENT=gtk tx guest start debian)" == *Usage* ]] || fail "a client started a guest without a plan"
# One command, two ways in.
is "cmd theme set Green" theme set Green
is "op manager.storage.policy cli deny-all" storage policy deny-all
is "op manager.storage.grant cli /sdcard/A --idempotency-key $K" storage grant /sdcard/A --idempotency-key $K
is "op manager.blender.eevee_path cli --idempotency-key $K" blender eevee-path --idempotency-key $K
is "op manager.blender.mcp_install cli --idempotency-key $K" blender mcp-install --idempotency-key $K
[ "$(TERNUX_MANAGER_CLIENT=tui tx blender status)" = "op manager.blender.status tui" ] || fail "a client's call skipped the operation registry"
[ "$(TERNUX_MANAGER_CLIENT=tui tx theme set Green)" = "op manager.theme.set tui Green" ] || fail "a client's call skipped the operation registry"
is "cmd distro exec debian -- tool --idempotency-key x" distro exec debian -- tool --idempotency-key x
# What boot scripts, crontabs and habits of earlier releases contain.
is "op manager.start cli" manager start
is "op manager.schedule.run cli a scheduled" manager schedule run --id a --scheduled
is "op manager.info cli" manager info

# Tab completion knows each command `tx -h` lists.
. "$ROOT/share/ternux-completion.bash"
COMP_WORDS=(tx "") COMP_CWORD=1; _ternux_completions
for name in $(bash "$ROOT/bin/ternux" -h | sed -nE '/Complete command tree/,/Command aliases/s/^  ([a-z]+) +│.*/\1/p'); do
  [[ " ${COMPREPLY[*]} " == *" $name "* ]] || fail "completion does not know tx $name"
done
COMP_WORDS=(tx backup cr) COMP_CWORD=2; _ternux_completions
[ "${COMPREPLY[*]}" = create ] || fail "completion of tx backup cr gave '${COMPREPLY[*]}'"

# Every row of the clients' table reaches its own operation as `tx ...`.
PYTHONPATH="$ROOT/lib" PYTHONDONTWRITEBYTECODE=1 python3 - > "$TMP/rows" <<'PY'
import manager_actions as m
values = {"path": "/sdcard/A", "mode": "deny-all", "plan": "sha256:" + "a" * 64, "manifest": "sha256:" + "a" * 64}
for action in m.ACTIONS:
    print(action.id, *m.build_argv(action, {p.name: "yes" if p.source == "flag" else values.get(p.name, "x") for p in action.params
                                            if p.source != "secret"}), sep="\t")
PY
while IFS=$'\t' read -r id line; do
  IFS=$'\t' read -r -a words <<<"$line"
  # A --no-password install must not also receive passwords on stdin.
  if [[ " ${words[*]} " == *" --no-password "* ]]; then
    got="$(printf '\n\n' | TERNUX_MANAGER_CLIENT=gtk tx "${words[@]}")"
  else
    got="$(TERNUX_MANAGER_CLIENT=gtk tx "${words[@]}")"
  fi
  [[ "$got" == "op $id gtk"* ]] || fail "$id: tx ${words[*]} gave '$got'"
done < "$TMP/rows"

# Nothing we show or run puts the word back.
if grep -rnE '(tx|ternux) manager [a-z]' "$ROOT/lib" "$ROOT/bin" "$ROOT/share" "$ROOT/install.sh" | grep -v 'earlier releases\|tx manager COMMAND'; then
  fail "an old spelling is still shown"
fi

# --- Companion apps --------------------------------------------------------
. "$ROOT/lib/core.sh"; . "$ROOT/lib/detect.sh"; . "$ROOT/lib/info.sh"
state() { unset _TNX_ANDROID_APP_LISTED; tnx_android_app_state "$1"; }
tnx_has_cmd() { [ "$1" = cmd ] || { [ "$1" != pm ] && command -v "$1" >/dev/null 2>&1; }; }
_tnx_android_query() { echo asked >> "$TMP/asked"; [ "$*" != "${ANSWER_FOR:-}" ] || printf '%s' "$ANSWER"; }
mkdir "$TMP/data/com.termux.api"
[ "$(state com.termux.api)" = installed ] && [ ! -e "$TMP/asked" ] || fail "an app that shares Termux's user ID needs no question"
ANSWER_FOR="cmd package list packages --user $(($(id -u) / 100000)) com.termux" ANSWER=$'package:com.termux\r\npackage:com.termux.boot\r\n'
[ "$(state com.termux.boot)" = installed ] || fail "the package listing was not read"
[ "$(state com.termux.styling)" = "not installed" ] || fail "an app missing from a good listing is not installed"
ANSWER=$'package:com.termux.x11\n'
[ "$(state com.termux.styling)" = unknown ] || fail "a listing without Termux itself proves nothing"
ANSWER=""
[ "$(state com.termux.boot)" = unknown ] || fail "no answer was reported as not installed"
rm -f "$TMP/asked"; unset _TNX_ANDROID_APP_LISTED
tnx_android_app_listing_load; tnx_android_app_listing_load
[ "$(wc -l < "$TMP/asked")" -eq 1 ] || fail "the listing was read more than once"

# --- Remembered graphics answers -------------------------------------------
rootfs="$PREFIX/var/lib/proot-distro/containers/debian/rootfs"
mkdir -p "$rootfs/var/lib/dpkg" "$rootfs/etc/ternux"
[ -z "$(_tnx_graphics_key debian zink || true)" ] || fail "a guest without a package database got a key"
echo one > "$rootfs/var/lib/dpkg/status"
tnx_detect_vulkan_state() { echo probe >> "$TMP/probes"; echo "$ANSWER"; }
key="$(_tnx_graphics_key debian zink)"
ANSWER=VULKAN_READY
[ "$(_tnx_info_vulkan "$key" 0)$(_tnx_info_vulkan "$key" 0)" = VULKAN_READYVULKAN_READY ] && [ "$(wc -l < "$TMP/probes")" -eq 1 ] || fail "the graphics answer was not kept"
_tnx_info_vulkan "$key" 1 >/dev/null; [ "$(wc -l < "$TMP/probes")" -eq 2 ] || fail "--refresh did not probe"
echo two2 > "$rootfs/var/lib/dpkg/status"
[ "$(_tnx_graphics_key debian zink)" != "$key" ] && [ "$(_tnx_graphics_key debian virgl)" != "$key" ] || fail "a package or route change kept the old answer"
sed -i "2s/.*/$(($(date +%s) - 90000))/" "$TERNUX_STATE_DIR/cache/graphics-vulkan"
_tnx_info_vulkan "$key" 0 >/dev/null; [ "$(wc -l < "$TMP/probes")" -eq 3 ] || fail "a day-old answer was used"
rm -r "$TERNUX_STATE_DIR/cache"; ANSWER=DEVICE_ENUMERATION_FAILED
_tnx_info_vulkan "$key" 0 >/dev/null; [ ! -e "$TERNUX_STATE_DIR/cache/graphics-vulkan" ] || fail "a failed probe was kept"

# --- Programs of the Termux desktop ----------------------------------------
. "$ROOT/lib/phases.sh"
[ "${#TNX_APP_ITEMS[@]}" -eq "${#TNX_APP_GROUPS[@]}" ] && [ "${#TNX_APP_ITEMS[@]}" -eq "${#TNX_APP_LABELS[@]}" ] || fail "the three lists differ in length"
tnx_native_gui_missing_packages() { :; }
HAVE=""
tnx_app_installed() { local name; for name in "$@"; do [[ " $HAVE " != *" $name "* ]] || echo "$name"; done; }
tnx_termux_pkg() { echo "$*" >> "$TMP/pkg"; [ "$*" != "install -y ${BROKEN:-none}" ]; }
phase() { : > "$TMP/pkg"; TERNUX_NATIVE_APPS="$1" tnx_phase_native_gui 1 >/dev/null 2>&1; }
phase none || fail "the desktop phase failed"
[ "$(cat "$TMP/pkg")" = $'install -y x11-repo\ninstall -y synaptic\ninstall -y firefox' ] || fail "a new desktop did not get a browser and Synaptic"
phase chromium,gimp; ! grep -q firefox "$TMP/pkg" && grep -q gimp "$TMP/pkg" || fail "the chosen browser did not replace Firefox"
HAVE="epiphany synaptic"; phase none; [ ! -s "$TMP/pkg" ] || fail "programs the user already has were installed again"
HAVE=""; BROKEN=krita; ! phase krita,gimp && grep -q gimp "$TMP/pkg" || fail "one broken program cost the others"
tnx_app_check gimp,gimp >/dev/null 2>&1 && fail "a program named twice was accepted"
tnx_app_check 'gimp;id' >/dev/null 2>&1 && fail "an unknown program was accepted"
[[ "$(TERNUX_JSON=1 tnx_app_list | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["command"], len(d["apps"]))')" == "manager.app.list ${#TNX_APP_ITEMS[@]}" ]] || fail "the JSON list is not valid"
# The checklist offers what the desktop does not bring along by itself, and
# leaves the guest's own list alone.
before="${TNX_OPTIONAL_ITEMS[*]}"
tnx_prompt_workloads() { printf '%s|%s\n' "${#TNX_OPTIONAL_ITEMS[@]}" "$_TNX_CHECKLIST_TITLE"; }
[ "$(tnx_prompt_native_apps)" = "$((${#TNX_APP_ITEMS[@]} - 2))|TERMUX DESKTOP PROGRAMS" ] && [ "${TNX_OPTIONAL_ITEMS[*]}" = "$before" ] || fail "the program checklist is wrong"
# Several guests: asked once, before the first one.
tnx_install_single() { printf '%s\n' "$*" >> "$TMP/single"; }
tnx_prompt_native_gui() { echo asked >> "$TMP/asked-gui"; echo 1; }
tnx_prompt_native_apps() { echo gimp; }
tnx_prompt_shell() { echo bash; }; tnx_prompt_username() { echo me; }
tnx_prompt_startup_password() { TERNUX_STARTUP_PASSWORD=x; }; tnx_prompt_user_password() { TERNUX_USER_PASSWORD=y; }
tnx_confirm() { return 0; }
tnx_prompt_workloads() { :; }
tnx_install --distros debian,ubuntu >/dev/null 2>&1
[ "$(wc -l < "$TMP/asked-gui")" -eq 1 ] && [ "$(grep -c -- '--native-apps gimp' "$TMP/single")" -eq 2 ] || fail "a multi-guest install did not ask once for the Termux desktop"
printf 'every operation is a plain tx command; old spellings, companion apps, remembered graphics answers and Termux programs checked\n'
