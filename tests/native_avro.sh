#!/usr/bin/env bash
# Native-desktop Bengali typing (Avro phonetic under IBus on the host).
#  - tnx_native_gui_missing_packages names ibus and cjs when absent
#  - tnx_install_host_avro installs the checksum-pinned engine snapshot by
#    file copy, regenerates evars.js/component XML with this $PREFIX (no
#    /usr paths survive), writes the ternux-gjs shim, links gjs -> cjs
#    only while nothing owns that name, and compiles the settings schema
#  - a checksum mismatch or a short archive fails loudly and installs
#    nothing; re-runs refresh the generated files instead of skipping
#  - tnx_install_host_ibus_assets copies the shared session helpers
#  - the launcher and installer phase both wire the engine up (source level)
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/home" "$TMP/state" "$TMP/prefix/bin" "$TMP/fakebin" "$TMP/tmp"
export HOME="$TMP/home" TERNUX_STATE_DIR="$TMP/state" TMPDIR="$TMP/tmp" NO_COLOR=1 TERM=dumb
export PREFIX="$TMP/prefix"

TOP="ibus-avro-dd521a139af0b4bb64eaeeca44fef03f5fb770cf"
SRC="$TMP/$TOP"
mkdir -p "$SRC"
for f in autocorrect.js avrodict.js avrolib.js avroregexlib.js \
         database-compiler.js dbsearch.js levenshtein.js suffixdict.js \
         suggestionbuilder.js utf8.js avropref.ui avro-bangla.png \
         LICENSE main-gjs.js pref.js; do
  printf '// fixture %s\n' "$f" > "$SRC/$f"
done
cat > "$SRC/com.omicronlab.avro.gschema.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<schemalist>
  <schema id="com.omicronlab.avro" path="/com/omicronlab/avro/">
    <key name="enabled" type="b"><default>true</default></key>
  </schema>
</schemalist>
EOF
tar -czf "$TMP/avro.tgz" -C "$TMP" "$TOP"
FIXTURE_SHA="$(sha256sum "$TMP/avro.tgz" | awk '{print $1}')"
export AVRO_FIXTURE="$TMP/avro.tgz"

cat > "$TMP/fakebin/cjs" <<'EOF'
#!/bin/sh
echo CJS_RAN "$@"
EOF
cat > "$TMP/fakebin/glib-compile-schemas" <<'EOF'
#!/bin/sh
: > "$1/gschemas.compiled"
EOF
chmod +x "$TMP/fakebin/cjs" "$TMP/fakebin/glib-compile-schemas"
export PATH="$TMP/fakebin:$PATH"

run_case() {
  # $1 = PREFIX to use, $2 = expected sha256 variable value
  PREFIX="$1" bash -c '
    . "$1/lib/core.sh"
    TERNUX_AVRO_SHA256="$3"
    tnx_download() { cp "$AVRO_FIXTURE" "$2"; }
    tnx_install_host_avro
  ' _ "$ROOT" "$1" "$2"
}

# Happy path: full install into a clean prefix.
run_case "$PREFIX" "$FIXTURE_SHA" || { echo "tnx_install_host_avro failed on a clean prefix" >&2; exit 1; }
grep -q "return \"$PREFIX/share/ibus-avro\";" "$PREFIX/share/ibus-avro/evars.js" ||
  { echo "evars.js does not carry this prefix" >&2; cat "$PREFIX/share/ibus-avro/evars.js" >&2; exit 1; }
cmp_xml="$PREFIX/share/ibus/component/ibus-avro.xml"
grep -q "$PREFIX/bin/ternux-gjs" "$cmp_xml" || { echo "component exec does not use ternux-gjs" >&2; exit 1; }
grep -q -- "--include-path=$PREFIX/share/ibus-avro" "$cmp_xml" || { echo "component include-path is wrong" >&2; exit 1; }
grep -q '/usr/bin/env' "$cmp_xml" && { echo "upstream /usr path survived into the component" >&2; exit 1; }
[ -x "$PREFIX/share/ibus-avro/main-gjs.js" ] || { echo "main-gjs.js not executable" >&2; exit 1; }
[ -x "$PREFIX/share/ibus-avro/pref.js" ] || { echo "pref.js not executable" >&2; exit 1; }
[ ! -x "$PREFIX/share/ibus-avro/avrodict.js" ] || { echo "dictionary must install data-only" >&2; exit 1; }
[ -x "$PREFIX/bin/ternux-gjs" ] || { echo "ternux-gjs shim missing" >&2; exit 1; }
grep -q 'exec cjs' "$PREFIX/bin/ternux-gjs" || { echo "ternux-gjs does not exec cjs" >&2; exit 1; }
[ -L "$PREFIX/bin/gjs" ] || { echo "guarded gjs -> cjs link missing" >&2; exit 1; }
[ -f "$PREFIX/share/glib-2.0/schemas/gschemas.compiled" ] || { echo "schema was not compiled" >&2; exit 1; }
[ -f "$PREFIX/share/glib-2.0/schemas/com.omicronlab.avro.gschema.xml" ] || { echo "schema xml missing" >&2; exit 1; }

# Refresh path: damage the generated files, re-run, they must be healed
# without re-downloading the payload (tnx_download would still work here,
# so poison it: any call now fails the case).
printf 'broken\n' > "$PREFIX/share/ibus/component/ibus-avro.xml"
rm -f "$PREFIX/share/ibus-avro/evars.js"
PREFIX="$PREFIX" bash -c '
  . "$1/lib/core.sh"
  TERNUX_AVRO_SHA256="$2"
  tnx_download() { echo "download attempted on refresh path" >&2; return 1; }
  tnx_install_host_avro
' _ "$ROOT" "$FIXTURE_SHA" || { echo "refresh run failed" >&2; exit 1; }
grep -q "$PREFIX/bin/ternux-gjs" "$cmp_xml" || { echo "component XML not regenerated" >&2; exit 1; }
[ -f "$PREFIX/share/ibus-avro/evars.js" ] || { echo "evars.js not regenerated" >&2; exit 1; }

# A pre-existing real gjs binary is never replaced by the link.
mkdir -p "$TMP/prefix2/bin"
printf '#!/bin/sh\necho REAL_GJS\n' > "$TMP/prefix2/bin/gjs"
chmod +x "$TMP/prefix2/bin/gjs"
run_case "$TMP/prefix2" "$FIXTURE_SHA" || { echo "install beside a real gjs failed" >&2; exit 1; }
[ ! -L "$TMP/prefix2/bin/gjs" ] && grep -q REAL_GJS "$TMP/prefix2/bin/gjs" ||
  { echo "real gjs binary was shadowed" >&2; exit 1; }

# Checksum mismatch: loud refusal, nothing installed.
mkdir -p "$TMP/prefix3/bin"
out="$(run_case "$TMP/prefix3" "0000000000000000000000000000000000000000000000000000000000000000" 2>&1)" && rc=0 || rc=$?
[ "$rc" -ne 0 ] || { echo "checksum mismatch was accepted" >&2; exit 1; }
printf '%s' "$out" | grep -q "checksum mismatch" ||
  { echo "checksum failure was not named: $out" >&2; exit 1; }
[ ! -e "$TMP/prefix3/share/ibus-avro/main-gjs.js" ] ||
  { echo "engine installed despite checksum mismatch" >&2; exit 1; }

# Short archive (payload file missing): named failure, nothing installed.
mkdir -p "$TMP/shortsrc/$TOP"
cp "$SRC/main-gjs.js" "$TMP/shortsrc/$TOP/"
tar -czf "$TMP/avro-short.tgz" -C "$TMP/shortsrc" "$TOP"
SHORT_SHA="$(sha256sum "$TMP/avro-short.tgz" | awk '{print $1}')"
mkdir -p "$TMP/prefix4/bin"
out="$(AVRO_FIXTURE="$TMP/avro-short.tgz" run_case "$TMP/prefix4" "$SHORT_SHA" 2>&1)" && rc=0 || rc=$?
[ "$rc" -ne 0 ] || { echo "short archive was accepted" >&2; exit 1; }
printf '%s' "$out" | grep -q "archive is missing" ||
  { echo "missing payload file was not named: $out" >&2; exit 1; }
[ ! -e "$TMP/prefix4/share/ibus-avro/main-gjs.js" ] ||
  { echo "head of a short archive was installed" >&2; exit 1; }

# Missing-package list names ibus and cjs when the commands are absent.
missing="$(bash -c '
  . "$1/lib/core.sh"
  tnx_has_cmd() {
    case "$1" in ibus-daemon|cjs) return 1 ;; *) command -v "$1" >/dev/null 2>&1 ;; esac
  }
  tnx_native_gui_missing_packages
' _ "$ROOT")"
printf '%s\n' "$missing" | grep -Fxq ibus || { echo "ibus not offered when ibus-daemon is absent: $missing" >&2; exit 1; }
printf '%s\n' "$missing" | grep -Fxq cjs || { echo "cjs not offered when cjs is absent: $missing" >&2; exit 1; }
missing="$(bash -c '
  . "$1/lib/core.sh"
  tnx_has_cmd() {
    case "$1" in xfce4-terminal) return 1 ;; *) command -v "$1" >/dev/null 2>&1 ;; esac
  }
  tnx_native_gui_missing_packages
' _ "$ROOT")"
printf '%s\n' "$missing" | grep -Fxq xfce4-terminal || { echo "xfce4-terminal not offered when absent: $missing" >&2; exit 1; }
missing="$(bash -c '
  . "$1/lib/core.sh"
  tnx_has_cmd() {
    case "$1" in dbus-run-session) return 1 ;; *) command -v "$1" >/dev/null 2>&1 ;; esac
  }
  tnx_native_gui_missing_packages
' _ "$ROOT")"
printf '%s\n' "$missing" | grep -Fxq dbus || { echo "dbus not offered when dbus-run-session is absent: $missing" >&2; exit 1; }
grep -q 'term_exec=xfce4-terminal' "$ROOT/lib/manager.sh" ||
  { echo "native Terminal entry does not prefer xfce4-terminal" >&2; exit 1; }

# Session helpers: copied executable, missing source named.
mkdir -p "$TMP/fakelib/ternux-assets/bin"
cp "$ROOT/lib/ternux-assets/bin/ternux-ibus-session-init" "$TMP/fakelib/ternux-assets/bin/"
cp "$ROOT/lib/ternux-assets/bin/ternux-ibus-next-engine" "$TMP/fakelib/ternux-assets/bin/"
cp "$ROOT/lib/ternux-assets/bin/ternux-ibus-session-watch" "$TMP/fakelib/ternux-assets/bin/"
_TNX_LIB_DIR="$TMP/fakelib" bash -c '. "$1/lib/core.sh"; tnx_install_host_ibus_assets' _ "$ROOT" ||
  { echo "host ibus assets install failed" >&2; exit 1; }
[ -x "$PREFIX/bin/ternux-ibus-session-init" ] || { echo "session-init not installed executable" >&2; exit 1; }
[ -x "$PREFIX/bin/ternux-ibus-next-engine" ] || { echo "next-engine not installed executable" >&2; exit 1; }
[ -x "$PREFIX/bin/ternux-ibus-session-watch" ] || { echo "session watch not installed executable" >&2; exit 1; }
autostart_file="$HOME/.config/autostart/ternux-ibus-session-init.desktop"
[ -f "$autostart_file" ] || { echo "XFCE autostart entry for IBus was not written" >&2; exit 1; }
grep -q "^Exec=$PREFIX/bin/ternux-ibus-session-watch\$" "$autostart_file" ||
  { echo "autostart entry does not launch the session init: $(cat "$autostart_file")" >&2; exit 1; }
out="$(_TNX_LIB_DIR="$TMP/nope" bash -c '. "$1/lib/core.sh"; tnx_install_host_ibus_assets' _ "$ROOT" 2>&1)" && rc=0 || rc=$?
[ "$rc" -ne 0 ] || { echo "missing assets source was accepted" >&2; exit 1; }
printf '%s' "$out" | grep -q "ternux-ibus-session-init" ||
  { echo "missing asset was not named: $out" >&2; exit 1; }

# Wiring contracts: the installer phase and the launcher both set the
# engine up, and the desktop starts inside the session bus with the
# Ctrl+Space shortcut seeded before xfce4-session reads it.
grep -q 'tnx_install_host_avro' "$ROOT/lib/phases.sh" ||
  { echo "native_gui phase does not install the Avro engine" >&2; exit 1; }
grep -q 'dbus-run-session' "$ROOT/lib/manager.sh" ||
  { echo "launcher does not run the desktop in a session bus" >&2; exit 1; }
grep -q 'xfce4-keyboard-shortcuts' "$ROOT/lib/manager.sh" ||
  { echo "launcher does not seed the Ctrl+Space shortcut" >&2; exit 1; }
grep -q 'GTK_IM_MODULE=ibus' "$ROOT/lib/manager.sh" ||
  { echo "launcher does not export the IBus input module" >&2; exit 1; }
grep -q 'mkdir -p "$(dirname "$ibus_socket")"' "$ROOT/lib/ternux-assets/bin/ternux-ibus-session-init" ||
  { echo "session-init does not create the socket directory (host has no guest runtime tree)" >&2; exit 1; }
grep -q 'XDG_DATA_DIRS' "$ROOT/lib/ternux-assets/bin/ternux-ibus-session-init" ||
  { echo "session-init does not scan this prefix's IBus components" >&2; exit 1; }
grep -q 'timeout 10 ibus list-engine' "$ROOT/lib/ternux-assets/bin/ternux-ibus-session-init" ||
  { echo "session-init still queries IBus without a timeout (pre-spawn hang)" >&2; exit 1; }
grep -q 'applying IBus settings' "$ROOT/lib/ternux-assets/bin/ternux-ibus-session-init" ||
  { echo "session-init leaves no step markers in its log" >&2; exit 1; }
grep -q 'IBus session ready' "$ROOT/lib/ternux-assets/bin/ternux-ibus-session-init" ||
  { echo "session-init leaves no success evidence in its log" >&2; exit 1; }
grep -q 'XDG_RUNTIME_DIR' "$ROOT/lib/ternux-assets/bin/ternux-ibus-session-init" ||
  { echo "session-init does not provide an XDG runtime directory" >&2; exit 1; }
grep -q 'native_bengali_typing' "$ROOT/lib/doctor.sh" ||
  { echo "tx doctor does not diagnose the Bengali typing chain" >&2; exit 1; }
grep -q 'tries" -lt 120' "$ROOT/lib/ternux-assets/bin/ternux-ibus-session-init" ||
  { echo "session-init socket wait budget shrank back to the mid-load restart" >&2; exit 1; }
grep -q 's/\\.\[0-9\]\[0-9\]\*\$\//' "$ROOT/lib/ternux-assets/bin/ternux-ibus-session-init" ||
  { echo "session-init does not normalize DISPLAY screen (:0.0 vs :0 split-brain daemons)" >&2; exit 1; }
grep -q 'if daemon_healthy; then' "$ROOT/lib/ternux-assets/bin/ternux-ibus-session-init" ||
  { echo "session-init can still kill a healthy daemon before checking it" >&2; exit 1; }
grep -q 'lockd' "$ROOT/lib/ternux-assets/bin/ternux-ibus-session-init" ||
  { echo "session-init lost its single-flight lock (concurrent inits fight)" >&2; exit 1; }
grep -q 's/\\.\[0-9\]\[0-9\]\*\$\//' "$ROOT/lib/ternux-assets/bin/ternux-ibus-session-watch" ||
  { echo "session-watch does not normalize DISPLAY screen" >&2; exit 1; }
grep -q 'ensure_global_engine' "$ROOT/lib/ternux-assets/bin/ternux-ibus-session-init" ||
  { echo "session-init never establishes a global engine (daemon up, input nowhere)" >&2; exit 1; }
grep -Fq '^[[:space:]]*$engine' "$ROOT/lib/ternux-assets/bin/ternux-ibus-session-init" ||
  { echo "session-init engine grep is not indent-aware (list-engine indents its lines)" >&2; exit 1; }
grep -Fq '^[[:space:]]*(ibus-avro|m17n:bn:avro-phonetic)' "$ROOT/lib/ternux-assets/bin/ternux-ibus-session-watch" ||
  { echo "session-watch engine grep is not indent-aware" >&2; exit 1; }
grep -Fq 'timeout 10 ibus engine' "$ROOT/lib/doctor.sh" ||
  { echo "tx doctor does not check for a global engine" >&2; exit 1; }
grep -q -- '--panel-ui-only' "$ROOT/lib/ternux-assets/bin/ternux-ibus-session-init" ||
  { echo "session-init lost its panel-only watchdog mode" >&2; exit 1; }
grep -q 'StartServiceByName' "$ROOT/lib/ternux-assets/bin/ternux-ibus-session-init" ||
  { echo "session-init does not activate the panel UI via D-Bus" >&2; exit 1; }
grep -q 'ensure_panel_ui' "$ROOT/lib/ternux-assets/bin/ternux-ibus-session-init" ||
  { echo "session-init never starts the ibus tray UI (switching works, button invisible)" >&2; exit 1; }
grep -q 'panel-ui-only' "$ROOT/lib/ternux-assets/bin/ternux-ibus-session-watch" ||
  { echo "session-watch does not keep the ibus tray UI alive" >&2; exit 1; }
grep -q '_tnx_display_process_running xfce4-session' "$ROOT/lib/doctor.sh" ||
  { echo "tx doctor skips the live daemon check without DISPLAY in its shell" >&2; exit 1; }
grep -q 'Start the native Ternux desktop' "$ROOT/lib/phases.sh" ||
  { echo "install next-steps guide lost the native GUI command" >&2; exit 1; }
grep -q 'ibus-session-init.log' "$ROOT/lib/manager.sh" ||
  { echo "launcher does not background+log the IBus session init" >&2; exit 1; }
grep -q '"$1" >>"$HOME/.cache/ternux/ibus-session-init.log" 2>&1 &' "$ROOT/lib/manager.sh" ||
  { echo "IBus init still blocks startxfce4 (the tx gui timeout regression)" >&2; exit 1; }

grep -q 'share/ibus-avro' "$ROOT/lib/uninstall.sh" ||
  { echo "host uninstall does not remove the Bengali engine files" >&2; exit 1; }

printf 'native Avro typing checks passed\n'
