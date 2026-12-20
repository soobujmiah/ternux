---
title: "FAQ"
description: "Straight answers about ternux: root, safety, the Play Store Termux, storage, battery, gaming, privacy and everything people actually ask."
lang: "en"
alt_url: "/bn/docs/FAQ.html"

---

---

## Is root required? Why not just root my phone?

No — and deliberately not. Root-based setups may require bootloader/device
changes, can affect verified-boot, banking or DRM behavior, and grant a much
larger blast radius to mistakes or untrusted code. The exact consequences vary
by device and vendor.

ternux uses **PRoot**, which emulates a root-like filesystem and identity in
userspace without granting Android root. This limits privileged-system impact,
but PRoot is not a security boundary: code can access paths available to Termux
or explicitly bound into Debian. Review commands and back up valuable data.

## Will this damage or "brick" my phone?

The installer does not modify the bootloader or Android system partitions and
does not require root, so a normal install failure is not expected to brick the
phone. It does change Termux packages/configuration, shell files and the Debian
container; bugs, untrusted commands or manual system-setting changes can still
cause data loss or disruption. Back up the container and important shared files.

## Why can't I use the Termux from the Play Store?

Google Play currently carries a separate experimental Android 11+ branch with
known missing functionality and bugs. This guide follows the main releases from
[F-Droid](https://f-droid.org/en/packages/com.termux/) or
[GitHub](https://github.com/termux/termux-app/releases). Whichever source you
choose, install Termux and every plugin from that same source so the signing
keys match.

## How much storage will it really use?

The corrected approximate **installed footprint** is **4–4.6 GB for the base
installation** and **10.5–12.5 GB for a complete `--all` installation**. Actual use
varies with Debian package versions, filesystem accounting, optional tools and
cache retention. Models and your own projects are additional.

Installed size is not the same as free space needed while installing. Downloads,
package caches, extraction and build trees temporarily coexist, so start with
roughly **6 GB free for base** or **14 GB free for `--all`** when possible. Check
rather than guessing:

```bash
df -h "$HOME"
du -sh "$PREFIX/var/lib/proot-distro/installed-rootfs/debian" 2>/dev/null
```

## Why does `ternux` exist in both Termux and the Debian desktop?

They are environment-aware entry points. In Termux, `$PREFIX/bin/ternux` is the
full host control plane and can start, stop, repair, update or uninstall ternux.
In an Xfce/Debian terminal, `/usr/local/bin/ternux` provides safe guest-local
`status`, `info`, `doctor` and `env` commands. It rejects host lifecycle commands
to avoid starting a nested PRoot session; run those commands back in Termux.

The installer executes both installed entry points and checks their version
responses. A file merely existing at either path is not treated as success.

## Does it work on non-Qualcomm phones?

They can use the **VirGL** compatibility route, but support, features and speed
vary by GPU, Android build and renderer package. Do not assume that an open
desktop is accelerated: run `glxinfo -B`. `llvmpipe` means CPU rendering.
Ternux's submitted measurements cover one Adreno/Zink/Turnip device, not all
non-Qualcomm devices.

## Why is my renderer `llvmpipe`? Is that bad?

`llvmpipe` is Mesa's software renderer: the desktop runs, but every GL app
renders on the CPU — slow and battery-hungry. It means the accelerated path
is not active. See
[Troubleshooting → renderer says llvmpipe](TROUBLESHOOTING.html#renderer-says-llvmpipe).

## Can I play PC games with this?

Not the way you might hope. ternux is a desktop environment on phone
hardware, not a compatibility layer for Windows games. Light native Linux/GL
games and emulators can run; AAA PC titles cannot — that is an x86 + Windows
problem, not a display problem.

## Can I run Windows or macOS apps?

No. ternux runs **arm64 Linux** binaries. Windows `.exe` and macOS apps need
their own OS (or heavy emulators this is not). Android apps also keep running
in Android — they are not "inside" the desktop.

## Why does my desktop die when the screen locks or after a while?

Common causes include Android child-process policy, memory pressure, and OEM
battery management. Set Termux and Termux:X11 battery use to *Unrestricted*,
reduce excessive build parallelism, and follow the evidence-led checks in
[Troubleshooting](TROUBLESHOOTING.html#the-desktop-dies-silently) before
changing any system-wide Android safeguard.

## Is this safe from a security/privacy point of view?

The design choices that matter:

- **No root** — no privileged Android access is requested; PRoot remains within
  Termux's app permissions and is not a separate security boundary. Android shared storage is **not mounted by default** in managed guests, even when Termux already has permission. Grant only a required subdirectory with `ternux storage grant /sdcard/DIRECTORY`; `ternux storage scoped-only` applies saved grants. Use `ternux storage allow-all` only when the full `/sdcard` tree is deliberately required, or `ternux storage deny-all` to disable every bind without deleting saved grants. Run `termux-setup-storage` only when enabling Android storage access. The desktop and guest commands keep Termux HOME isolated; shared storage is ordinary user data, not a PRoot security boundary.
  They keep Termux HOME isolated and share `/tmp` only when requested. A direct, manually invoked
  `proot-distro login` still follows PRoot-Distro's own defaults. Guest code
  runs under the same Termux Android app identity; do not use
  it to sandbox untrusted programs. Grant Termux only the Android storage
  permissions you want Ternux programs to use.
- **Loopback-only defaults/examples** — the audio bridge and documented model
  servers use `127.0.0.1`, keeping them off the LAN. Other same-device clients
  may still reach loopback listeners, so do not treat anonymous services as authenticated.
- **Validated driver extraction** — the Turnip archive is checked for unsafe
  paths, the two selected members must be regular files, and only those two
  members are staged and installed. Other legitimate archive symlinks are not
  extracted.
- **Auditable installer** — one plain-text file, GPL-3.0-or-later licensed; read it before
  you run it.

The usual rules still apply: don't run untrusted binaries as root inside the
container, and never paste credentials into issues or logs.

### Why does `su` ask me for a password?

`su` inside a guest asks for that guest's root password. Ternux sets it to the
same password used by the guest's sudo user, so installation asks only once per
guest. A shared startup password is collected separately. It is checked by
interactive native Termux shells and managed guest shells; change it with
`tx password startup`. Change the selected guest's sudo and root passwords
together with `tx password sudo`; `passwd` inside that guest changes only the
user's password. Interactive root shells also
run the startup prompt. The startup check is a convenience gate: the Termux app
owner can bypass shell startup files and access guest files. On the native
Termux host, `su` means Android root and requires a rooted device.

## How do I make everything bilingual?

Core guides exist in English and Bangla; the full benchmark evidence archive is currently in English.
Inside the desktop:

```bash
bash install.sh --locale bn_BD.UTF-8
sudo dpkg-reconfigure locales
```

## What happens when I update Android or the Termux apps?

- **Android OS updates:** the container is files — it survives. Re-check the
  phantom-killer setting afterwards (`ternux doctor`).
- **Termux app updates:** normally fine. Use `ternux doctor`/`ternux verify`
  afterwards; `--resume` skips recorded-successful phases and restores the saved
  optional workload set, but it is not a general repair mechanism.
- **Debian updates:** safe, except see the held-Mesa note in
  [Configuration](CONFIGURATION.html#held-mesa-packages-zink-route).

## Is ternux really free?

Yes. GPL-3.0-or-later licensed — code and documentation. Built and maintained by
[Sobuj Miah (@soobujmiah)](https://github.com/soobujmiah). Contributions welcome.

## What is it NOT for?

- Sustained heavy 3D rendering, mining or large simulations
- Models whose weights, context and runtime allocations do not fit available
  shared memory
- Anything that requires `systemd`, kernel modules, monitor mode or unrestricted
  USB/radio access

It is for an ARM64 Linux desktop and selected development/graphics workloads in
Android's app sandbox. No-root substantially limits blast radius; it does not
make arbitrary downloaded code risk-free or eliminate heat, battery wear and
data-loss risks.

---

*ternux — Copyright (c) 2026 Sobuj Miah ([@soobujmiah](https://github.com/soobujmiah)) · GPL-3.0-or-later*
