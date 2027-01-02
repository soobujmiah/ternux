#!/bin/sh
# Verify that Firefox actually RENDERS page content under the software-GL
# environment the Termux guest desktop session exports -- not merely that
# a window maps on Xvfb. A local page with a distinctive blue block and
# text is loaded headlessly and screenshotted; a stdlib-only PNG decoder
# then requires real blue-block and ink pixels, so a blank white page
# (the hardware-WebRender-in-PRoot failure) fails this probe.
set -eu

browser=${1:?usage: firefox_xvfb_probe.sh <firefox-binary>}
[ -x "$browser" ] || { echo "Browser is not executable: $browser" >&2; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "python3 is required for the probe HTTP server and PNG check." >&2; exit 1; }
command -v curl >/dev/null 2>&1 || { echo "curl is required for the probe server readiness check." >&2; exit 1; }
command -v Xvfb >/dev/null 2>&1 || { echo "Xvfb is required for the probe display." >&2; exit 1; }

probe_dir=$(mktemp -d)
server_pid=
xvfb_pid=
cleanup() {
  [ -z "$server_pid" ] || kill "$server_pid" 2>/dev/null || true
  [ -z "$xvfb_pid" ] || kill "$xvfb_pid" 2>/dev/null || true
  rm -rf -- "$probe_dir"
}
trap cleanup EXIT INT TERM

mkdir -p "$probe_dir/www" "$probe_dir/profile" "$probe_dir/home/.runtime"
chmod 700 "$probe_dir/home/.runtime"
cat > "$probe_dir/www/index.html" <<'HTML'
<!doctype html>
<html><head><title>TernuxProbe</title></head>
<body style="margin:0;background:#ffffff">
<div style="width:240px;height:90px;background:#2244cc"></div>
<h1 style="color:#111111;font-family:sans-serif">TERNUX_PROBE_OK</h1>
</body></html>
HTML

port=18765
python3 -m http.server "$port" --bind 127.0.0.1 --directory "$probe_dir/www" >"$probe_dir/server.log" 2>&1 &
server_pid=$!
ready=0
attempt=0
while [ "$attempt" -lt 50 ]; do
  if curl -fsS "http://127.0.0.1:$port/" >/dev/null 2>&1; then ready=1; break; fi
  attempt=$((attempt + 1))
  sleep 0.2
done
[ "$ready" = 1 ] || { echo "Probe HTTP server did not start." >&2; cat "$probe_dir/server.log" >&2; exit 1; }

Xvfb :99 -screen 0 1280x800x24 >"$probe_dir/xvfb.log" 2>&1 &
xvfb_pid=$!

export DISPLAY=:99
export HOME="$probe_dir/home"
export XDG_RUNTIME_DIR="$probe_dir/home/.runtime"
# Mirror the guest desktop session Firefox environment exactly.
export MOZ_DISABLE_CONTENT_SANDBOX=1
export MOZ_DISABLE_GPU_SANDBOX=1
export MOZ_ENABLE_WAYLAND=0
export LIBGL_ALWAYS_SOFTWARE=1
export GALLIUM_DRIVER=llvmpipe
export MESA_LOADER_DRIVER_OVERRIDE=llvmpipe
unset LD_LIBRARY_PATH LIBGL_DRIVERS_PATH VK_DRIVER_FILES VK_ICD_FILENAMES || true

screenshot="$probe_dir/shot.png"
cd "$probe_dir"
# Firefox builds differ in --screenshot argument parsing: some accept
# --screenshot=<path>, others treat the value as a URL and only honor a
# bare --screenshot (which writes screenshot.png in the cwd). Try the
# explicit path first, then the bare form, and accept either output.
timeout 180 "$browser" --headless --no-remote --profile "$probe_dir/profile" \
  --screenshot="$screenshot" --window-size=1280,800 \
  "http://127.0.0.1:$port/" >"$probe_dir/firefox.log" 2>&1 || true
if [ ! -s "$screenshot" ]; then
  timeout 180 "$browser" --headless --no-remote --profile "$probe_dir/profile" \
    --screenshot --window-size=1280,800 \
    "http://127.0.0.1:$port/" >>"$probe_dir/firefox.log" 2>&1 || true
fi
if [ ! -s "$screenshot" ] && [ -s "$probe_dir/screenshot.png" ]; then
  screenshot="$probe_dir/screenshot.png"
fi
[ -s "$screenshot" ] || {
  echo "Firefox produced no screenshot." >&2
  cat "$probe_dir/firefox.log" >&2
  exit 1
}

python3 - "$screenshot" <<'PY'
import struct
import sys
import zlib

path = sys.argv[1]
with open(path, "rb") as fh:
    data = fh.read()
if data[:8] != b"\x89PNG\r\n\x1a\n":
    raise SystemExit("FAIL: screenshot is not a PNG")
pos = 8
width = height = depth = ctype = None
idat = bytearray()
while pos + 8 <= len(data):
    (length,) = struct.unpack(">I", data[pos:pos + 4])
    kind = data[pos + 4:pos + 8]
    chunk = data[pos + 8:pos + 8 + length]
    if kind == b"IHDR":
        width, height, depth, ctype = struct.unpack(">IIBB", chunk[:10])
    elif kind == b"IDAT":
        idat += chunk
    elif kind == b"IEND":
        break
    pos += 12 + length
if (depth, ctype) not in ((8, 2), (8, 6)):
    raise SystemExit("FAIL: unsupported PNG depth=%s type=%s" % (depth, ctype))
channels = 3 if ctype == 2 else 4
raw = zlib.decompress(bytes(idat))
stride = width * channels
rows = []
prev = bytearray(stride)
off = 0
for _y in range(height):
    filt = raw[off]
    off += 1
    row = bytearray(raw[off:off + stride])
    off += stride
    if filt == 1:
        for i in range(channels, stride):
            row[i] = (row[i] + row[i - channels]) & 0xFF
    elif filt == 2:
        for i in range(stride):
            row[i] = (row[i] + prev[i]) & 0xFF
    elif filt == 3:
        for i in range(stride):
            left = row[i - channels] if i >= channels else 0
            row[i] = (row[i] + ((left + prev[i]) // 2)) & 0xFF
    elif filt == 4:
        for i in range(stride):
            a = row[i - channels] if i >= channels else 0
            b = prev[i]
            c = prev[i - channels] if i >= channels else 0
            p = a + b - c
            pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
            pred = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
            row[i] = (row[i] + pred) & 0xFF
    elif filt != 0:
        raise SystemExit("FAIL: unsupported PNG filter %s" % filt)
    rows.append(row)
    prev = row

blue = ink = 0
for y in range(0, height, 2):
    row = rows[y]
    for x in range(0, width, 2):
        i = x * channels
        r, g, b = row[i], row[i + 1], row[i + 2]
        if abs(r - 0x22) < 24 and abs(g - 0x44) < 24 and abs(b - 0xCC) < 24:
            blue += 1
        if r < 240 or g < 240 or b < 240:
            ink += 1
print("probe PNG %dx%d: blue_samples=%d ink_samples=%d" % (width, height, blue, ink))
if blue < 200:
    raise SystemExit("FAIL: blue probe block did not render (blank page?)")
if ink < 400:
    raise SystemExit("FAIL: probe page text did not render (blank page?)")
print("PASS: probe page content rendered under software GL")
PY

echo "PASS: $browser rendered the probe page under software GL (${TNX_BROWSER_PROFILE:-unknown} profile)"
