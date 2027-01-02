#!/usr/bin/env bash
# Blender EEVEE GPU path and custom Blender GPU MCP management for guests.
#
# The measured route (docs/BLENDER-MCP.md, tools/blender-gpu-mcp/server.py) is
# headless: Xvfb on :9 plus GALLIUM_DRIVER=zink, so EEVEE Next uses the Adreno
# GPU through Zink/Turnip instead of dying with EGL_BAD_MATCH (no display) or
# llvmpipe (no Zink). `tx blender eevee-path` installs that helper in the
# guest; `tx blender mcp-install` installs the custom stdio MCP server beside
# it for an agent running in the guest. Both are the same operations the
# GTK Manager, terminal UI and browser Control Center expose.

_tnx_blender_error() {
  _tnx_json_guard_note "$1"
  printf '%s\n' "$1" >&2
}

_tnx_blender_result() {
  local action="$1" changed="$2" message="$3"
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_object "blender" "ok" "action" "$action" "changed" "$changed" "message" "$message"
  else
    printf '%s\n' "$message"
  fi
}

_tnx_blender_guest_ready() {
  local distro="$1"
  tnx_proot_container_installed "$distro" || {
    _tnx_blender_error "Guest '$distro' is not installed. Run 'tx install --with-blender' first."
    return 1
  }
}

# Parse KEY=value marker lines emitted by a guest probe/install script.
_tnx_blender_parse() {
  local text="$1" key value
  _TNX_BLENDER_CHANGED=no
  _TNX_BLENDER_RENDERER=""
  _TNX_BLENDER_VERSION=""
  _TNX_BLENDER_PATH=""
  _TNX_BLENDER_XVFB=""
  _TNX_BLENDER_EEVEE="missing"
  _TNX_BLENDER_MCP="missing"
  _TNX_BLENDER_MCP_CLAUDE="not-registered"
  _TNX_BLENDER_MCP_SNIPPET="missing"
  while IFS='=' read -r key value; do
    case "$key" in
      changed) _TNX_BLENDER_CHANGED="$value" ;;
      renderer) _TNX_BLENDER_RENDERER="$value" ;;
      blender_version) _TNX_BLENDER_VERSION="$value" ;;
      blender_path) _TNX_BLENDER_PATH="$value" ;;
      xvfb_path) _TNX_BLENDER_XVFB="$value" ;;
      eevee_helper) _TNX_BLENDER_EEVEE="$value" ;;
      mcp_server) _TNX_BLENDER_MCP="$value" ;;
      mcp_claude) _TNX_BLENDER_MCP_CLAUDE="$value" ;;
      mcp_snippet) _TNX_BLENDER_MCP_SNIPPET="$value" ;;
    esac
  done <<< "$text"
}

tnx_cmd_blender() {
  local action="${1:-status}" distro probe server_b64 server_src lib_dir guest_user
  distro="$(tnx_distro)"
  case "$action" in
    status)
      shift || true
      [ "$#" -eq 0 ] || { tnx_help_blender; return 2; }
      if ! tnx_proot_container_installed "$distro"; then
        if [ "${TERNUX_JSON:-0}" = 1 ]; then
          tnx_json_object "blender" "ok" "action" "status" "guest" "$distro" "installed" "no" \
            "blender_version" "" "eevee_helper" "unknown" "mcp_server" "unknown" "mcp_claude" "unknown"
        else
          printf 'Blender: guest %s is not installed.\nInstall it with: tx install --with-blender\n' "$distro"
        fi
        return 0
      fi
      probe="$(tnx_guest_login --no-shared-storage --user "$(tnx_distro_user "$distro")" -- bash -s <<'TNX_BLENDER_PROBE'
printf 'blender_path=%s\n' "$(command -v blender 2>/dev/null || true)"
blender --version 2>/dev/null | head -n 1 | sed 's/^/blender_version=/'
printf 'xvfb_path=%s\n' "$(command -v Xvfb 2>/dev/null || true)"
if [ -x /usr/local/bin/ternux-blender-eevee ]; then echo 'eevee_helper=present'; else echo 'eevee_helper=missing'; fi
if [ -f /usr/local/lib/ternux/blender-gpu-mcp/server.py ]; then echo 'mcp_server=present'; else echo 'mcp_server=missing'; fi
guest_home="$(getent passwd "$(id -un)" | cut -d: -f6)"
if [ -n "$guest_home" ] && [ -f "$guest_home/.claude.json" ] && grep -Fq '/usr/local/lib/ternux/blender-gpu-mcp/server.py' "$guest_home/.claude.json"; then
  echo 'mcp_claude=registered'
else
  echo 'mcp_claude=not-registered'
fi
if [ -n "$guest_home" ] && [ -f "$guest_home/.config/ternux/blender-gpu-mcp.json" ]; then echo 'mcp_snippet=present'; else echo 'mcp_snippet=missing'; fi
TNX_BLENDER_PROBE
)" || { _tnx_blender_error "Could not probe Blender inside guest '$distro'."; return 1; }
      _tnx_blender_parse "$probe"
      if [ "${TERNUX_JSON:-0}" = 1 ]; then
        tnx_json_object "blender" "ok" "action" "status" "guest" "$distro" "installed" "yes" \
          "blender" "${_TNX_BLENDER_PATH:-missing}" "blender_version" "$_TNX_BLENDER_VERSION" \
          "xvfb" "$([ -n "$_TNX_BLENDER_XVFB" ] && printf present || printf missing)" \
          "eevee_helper" "$_TNX_BLENDER_EEVEE" "mcp_server" "$_TNX_BLENDER_MCP" \
          "mcp_claude" "$_TNX_BLENDER_MCP_CLAUDE" "mcp_snippet" "$_TNX_BLENDER_MCP_SNIPPET"
        return 0
      fi
      printf 'Blender in guest %s:\n' "$distro"
      if [ -n "$_TNX_BLENDER_PATH" ]; then
        printf '  Blender:          %s (%s)\n' "$_TNX_BLENDER_PATH" "${_TNX_BLENDER_VERSION:-unknown version}"
      else
        printf '  Blender:          missing (install: tx install --with-blender, or tx blender eevee-path)\n'
      fi
      printf '  Xvfb:             %s\n' "$([ -n "$_TNX_BLENDER_XVFB" ] && printf present || printf missing)"
      printf '  EEVEE GPU path:   %s (/usr/local/bin/ternux-blender-eevee)\n' "$_TNX_BLENDER_EEVEE"
      printf '  Blender GPU MCP:  server %s, Claude Code %s, snippet %s\n' "$_TNX_BLENDER_MCP" "$_TNX_BLENDER_MCP_CLAUDE" "$_TNX_BLENDER_MCP_SNIPPET"
      ;;
    eevee-path)
      shift || true
      [ "$#" -eq 0 ] || { tnx_help_blender; return 2; }
      _tnx_blender_guest_ready "$distro" || return 1
      probe="$(tnx_guest_login --no-shared-storage --_tnx-timeout-seconds 1800 --user root -- bash -s <<'TNX_BLENDER_EEVEE'
set -eu
. /etc/os-release 2>/dev/null || true
case " ${ID:-} ${ID_LIKE:-} " in
  *" debian "*|*" ubuntu "*|*" kali "*) family=apt ;;
  *" alpine "*) family=apk ;;
  *) echo "Unsupported guest family for the Blender EEVEE path; use tx install --with-blender." >&2; exit 2 ;;
esac
if ! command -v blender >/dev/null 2>&1 || ! command -v Xvfb >/dev/null 2>&1; then
  if [ "$family" = apt ]; then
    export DEBIAN_FRONTEND=noninteractive
    apt-get update -y -o Acquire::http::Timeout=30 -o Acquire::Retries=2 >&2
    apt-get install -y --no-install-recommends -o Acquire::http::Timeout=30 -o Acquire::Retries=2 blender xvfb >&2
  else
    apk add --no-cache blender xvfb >&2
  fi
fi
command -v blender >/dev/null 2>&1 || { echo "blender is still missing after install." >&2; exit 1; }
command -v Xvfb >/dev/null 2>&1 || { echo "Xvfb is still missing after install." >&2; exit 1; }
helper_tmp="$(mktemp)"
cat > "$helper_tmp" <<'TNX_EEVEE_HELPER'
#!/bin/sh
# Ternux headless EEVEE GPU path: Xvfb on :9 + Zink/Turnip (the measured
# route behind tools/blender-gpu-mcp). Managed by: tx blender eevee-path.
set -u
display="${TERNUX_BLENDER_DISPLAY:-:9}"
screen="${TERNUX_BLENDER_SCREEN:-1280x720x24}"
driver="${TERNUX_BLENDER_GALLIUM:-zink}"
socket="/tmp/.X11-unix/X${display#:}"
ensure_display() {
  [ -S "$socket" ] && return 0
  command -v Xvfb >/dev/null 2>&1 || { echo "Xvfb missing: run tx blender eevee-path" >&2; exit 1; }
  Xvfb "$display" -screen 0 "$screen" >/dev/null 2>&1 &
  i=0
  while [ ! -S "$socket" ] && [ "$i" -lt 100 ]; do sleep 0.1; i=$((i + 1)); done
  [ -S "$socket" ]
}
if [ "${1:-}" = "--check" ]; then
  command -v blender >/dev/null 2>&1 || { echo "blender: missing" >&2; exit 1; }
  blender --version 2>/dev/null | head -n 1
  ensure_display || { echo "display: Xvfb on $display did not start" >&2; exit 1; }
  if command -v glxinfo >/dev/null 2>&1; then
    DISPLAY="$display" GALLIUM_DRIVER="$driver" glxinfo -B 2>/dev/null | grep -E "^OpenGL (vendor|renderer) string:" || true
  else
    echo "glxinfo: missing (renderer unverified)"
  fi
  exit 0
fi
ensure_display || { echo "Xvfb on $display did not start" >&2; exit 1; }
exec env DISPLAY="$display" GALLIUM_DRIVER="$driver" blender -b --factory-startup "$@"
TNX_EEVEE_HELPER
if [ -f /usr/local/bin/ternux-blender-eevee ] && cmp -s "$helper_tmp" /usr/local/bin/ternux-blender-eevee; then
  rm -f "$helper_tmp"
  echo 'changed=no'
else
  install -m 0755 "$helper_tmp" /usr/local/bin/ternux-blender-eevee
  rm -f "$helper_tmp"
  echo 'changed=yes'
fi
check_out="$(/usr/local/bin/ternux-blender-eevee --check 2>/dev/null || true)"
[ -n "$check_out" ] || { echo "EEVEE helper check produced no output." >&2; exit 1; }
printf '%s\n' "$check_out" | head -n 1 | sed 's/^/blender_version=/'
printf '%s\n' "$check_out" | grep -E "^OpenGL renderer string:" | head -n 1 | sed 's/^OpenGL renderer string:[[:space:]]*/renderer=/' || true
TNX_BLENDER_EEVEE
)" || { _tnx_blender_error "Could not install the EEVEE GPU path in guest '$distro'."; return 1; }
      _tnx_blender_parse "$probe"
      _tnx_blender_result eevee-path "$_TNX_BLENDER_CHANGED" \
        "EEVEE GPU path ready in guest '$distro' (ternux-blender-eevee${_TNX_BLENDER_VERSION:+ $_TNX_BLENDER_VERSION}${_TNX_BLENDER_RENDERER:+, renderer: $_TNX_BLENDER_RENDERER}). Headless render inside the guest: ternux-blender-eevee -b scene.blend -o render -f"
      ;;
    mcp-install)
      shift || true
      [ "$#" -eq 0 ] || { tnx_help_blender; return 2; }
      _tnx_blender_guest_ready "$distro" || return 1
      lib_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
      server_src=""
      for server_src in "$lib_dir/blender-gpu-mcp/server.py" "$lib_dir/../tools/blender-gpu-mcp/server.py"; do
        [ -f "$server_src" ] && break
        server_src=""
      done
      [ -n "$server_src" ] || { _tnx_blender_error "Blender GPU MCP server source not found beside the Ternux CLI; reinstall ternux."; return 1; }
      server_b64="$(base64 < "$server_src" | tr -d '\n')"
      guest_user="$(tnx_distro_user "$distro")"
      probe="$(tnx_guest_login --no-shared-storage --user root -- bash -s -- "$guest_user" "$server_b64" <<'TNX_BLENDER_MCP'
set -eu
guest_user="$1"
server_b64="$2"
target_dir=/usr/local/lib/ternux/blender-gpu-mcp
target="$target_dir/server.py"
guest_home="$(getent passwd "$guest_user" | cut -d: -f6)"
[ -n "$guest_home" ] && [ -d "$guest_home" ] || { echo "Guest user home not found for $guest_user." >&2; exit 1; }
install -d -m 0755 "$target_dir"
server_tmp="$(mktemp)"
printf '%s' "$server_b64" | base64 -d > "$server_tmp"
if [ -f "$target" ] && cmp -s "$server_tmp" "$target"; then
  rm -f "$server_tmp"
  echo 'changed=no'
else
  install -m 0755 "$server_tmp" "$target"
  rm -f "$server_tmp"
  echo 'changed=yes'
fi
python3 -c 'import ast,sys; ast.parse(open(sys.argv[1]).read())' "$target" 2>/dev/null || { echo "Installed MCP server does not parse as Python." >&2; exit 1; }
install -d -o "$guest_user" -g "$(id -gn "$guest_user")" -m 0755 "$guest_home/.config/ternux"
cat > "$guest_home/.config/ternux/blender-gpu-mcp.json" <<'TNX_MCP_SNIPPET'
{"mcpServers":{"blender-gpu":{"command":"python3","args":["/usr/local/lib/ternux/blender-gpu-mcp/server.py"]}}}
TNX_MCP_SNIPPET
chown "$guest_user:$(id -gn "$guest_user")" "$guest_home/.config/ternux/blender-gpu-mcp.json"
TNX_BLENDER_MCP
)" || { _tnx_blender_error "Could not install the Blender GPU MCP server in guest '$distro'."; return 1; }
      _tnx_blender_parse "$probe"
      _tnx_blender_result mcp-install "$_TNX_BLENDER_CHANGED" \
        "Blender GPU MCP installed in guest '$distro' (/usr/local/lib/ternux/blender-gpu-mcp/server.py; snippet ~/.config/ternux/blender-gpu-mcp.json). Register it inside the guest with: claude mcp add --scope user blender-gpu -- python3 /usr/local/lib/ternux/blender-gpu-mcp/server.py"
      ;;
    *)
      tnx_help_blender
      return 2
      ;;
  esac
}
