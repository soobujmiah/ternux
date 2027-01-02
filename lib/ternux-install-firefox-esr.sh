#!/usr/bin/env bash
# Install the official Mozilla Firefox ESR tarball on Ubuntu guests where
# Ubuntu's `firefox` package is a Snap shim and snapd is intentionally disabled.
set -euo pipefail

arch="$(dpkg --print-architecture)"
case "$arch" in
  arm64) os=linux64-aarch64 ;;
  amd64) os=linux64 ;;
  *) echo "Mozilla Firefox ESR has no configured Linux build for $arch." >&2; exit 2 ;;
esac

work="$(mktemp -d "${TMPDIR:-/tmp}/ternux-firefox-esr.XXXXXX")"
trap 'rm -rf -- "$work"' EXIT
archive="$work/firefox-esr.tar.xz"
alias_url="https://download.mozilla.org/?product=firefox-esr-latest&os=$os&lang=en-US"
# curl's native transfer path is substantially faster than Python's urllib in
# PRoot on Android. Keep the same HTTPS-only redirect policy and hard size cap.
command -v curl >/dev/null 2>&1 || {
  echo "Firefox ESR setup requires curl; install it in the guest first." >&2
  exit 2
}

# The "-latest" alias has no digest of its own. Deliberately do NOT pin a
# fixed Firefox version+hash here (unlike the source-code pins elsewhere in
# this project) -- freezing a browser version forever would mean guests stay
# on a known-vulnerable build until someone manually refreshes the pin.
# Instead: resolve the alias to its actual release path, then independently
# verify the download against Mozilla's own published SHA256SUMS manifest
# for that exact release, so every auto-tracked version is still verified.
resolved_url="$(curl -fsSL --head --proto '=https' --proto-redir '=https' \
  --connect-timeout 30 --max-time 30 -o /dev/null -w '%{url_effective}' "$alias_url")"
case "$resolved_url" in
  https://*.mozilla.net/pub/firefox/releases/*/linux-*/en-US/firefox-*.tar.xz) ;;
  *)
    echo "Firefox ESR download resolved to an unexpected location: $resolved_url" >&2
    exit 2
    ;;
esac
full_path="${resolved_url#*/pub/firefox/releases/}"
version="${full_path%%/*}"
rel_path="${full_path#"$version"/}"
sums_url="https://ftp.mozilla.org/pub/firefox/releases/$version/SHA256SUMS"
sums_file="$work/SHA256SUMS"
curl -fsSL --proto '=https' --proto-redir '=https' \
  --connect-timeout 30 --max-time 60 --output "$sums_file" "$sums_url"
expected_sha256="$(awk -v p="$rel_path" '$2 == p {print $1; found=1} END {exit !found}' "$sums_file")" || {
  echo "Firefox ESR release $version is not listed in Mozilla's SHA256SUMS." >&2
  exit 2
}

curl --fail --location --show-error --progress-bar \
  --proto '=https' --proto-redir '=https' \
  --connect-timeout 30 --max-time 1800 --max-filesize 250000000 \
  --retry 3 --retry-delay 2 --retry-all-errors \
  --output "$archive" "$resolved_url"
test -s "$archive"
printf '%s  %s\n' "$expected_sha256" "$archive" | sha256sum --check --status || {
  echo "Downloaded Firefox ESR archive failed its Mozilla-published SHA-256 check." >&2
  exit 2
}
tar -tJf "$archive" | grep -F -x 'firefox/firefox' >/dev/null
# Reject archive members that could escape the staging directory via an
# absolute path, a `..` traversal, or a symlink pointing outside the tree --
# the same class of check lib/extension.sh already applies to its archives.
if tar -tJf "$archive" | grep -qE '^/|(^|/)\.\.(/|$)'; then
  echo "Firefox ESR archive contains unsafe member paths." >&2
  exit 2
fi
if tar -tJvf "$archive" | awk '$1 ~ /^l/ {print $NF}' | grep -qE '^/|(^|/)\.\.(/|$)'; then
  echo "Firefox ESR archive contains an unsafe symlink target." >&2
  exit 2
fi

install -d -m 0755 /opt/ternux
stage="$(mktemp -d /opt/ternux/.firefox-esr-stage.XXXXXX)"
backup="/opt/ternux/.firefox-esr-backup.$$"
trap 'rm -rf -- "$work" "$stage"' EXIT
tar -xJf "$archive" -C "$stage" --no-same-owner
test -x "$stage/firefox/firefox"
destination=/opt/ternux/firefox-esr
if [ -e "$destination" ]; then mv "$destination" "$backup"; fi
if mv "$stage/firefox" "$destination"; then
  rm -rf -- "$stage" "$backup"
else
  [ ! -e "$backup" ] || mv "$backup" "$destination"
  exit 1
fi

cat > /usr/local/bin/firefox-esr <<'WRAPPER'
#!/bin/sh
# Android seccomp denies the clone(CLONE_NEWUSER|CLONE_NEWNS) Firefox's
# content sandbox needs, and PRoot guests run under the Termux app UID, so
# with the sandbox enabled every content process dies and no page loads.
# PRoot is not a kernel isolation boundary anyway; disable only this layer.
# Software GL only: the hardware WebRender path (Zink/Turnip under
# PRoot) dies in its GPU process and leaves blank pages while the
# browser chrome still draws, and the desktop session's Mesa overlay
# env must not leak into the browser either.
exec env -u LD_LIBRARY_PATH -u LIBGL_DRIVERS_PATH -u VK_DRIVER_FILES \
  -u VK_ICD_FILENAMES -u MESA_LOADER_DRIVER_OVERRIDE \
  MOZ_DISABLE_CONTENT_SANDBOX=1 MOZ_DISABLE_GPU_SANDBOX=1 MOZ_ENABLE_WAYLAND=0 \
  LIBGL_ALWAYS_SOFTWARE=1 GALLIUM_DRIVER=llvmpipe \
  /opt/ternux/firefox-esr/firefox --no-remote "$@"
WRAPPER
ln -sfn firefox-esr /usr/local/bin/firefox
chmod 0755 /usr/local/bin/firefox-esr
install -d -m 0755 /usr/local/share/applications
cat > /usr/local/share/applications/firefox-esr.desktop <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=Firefox ESR
Comment=Browse the web with Mozilla Firefox Extended Support Release
Exec=/usr/local/bin/firefox-esr %u
Icon=firefox-esr
Terminal=false
Categories=Network;WebBrowser;
StartupNotify=true
DESKTOP
chmod 0644 /usr/local/share/applications/firefox-esr.desktop
update-desktop-database /usr/local/share/applications >/dev/null 2>&1 || true
desktop-file-validate /usr/local/share/applications/firefox-esr.desktop
