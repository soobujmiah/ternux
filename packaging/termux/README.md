# Ternux Termux APT package

This package installs the Ternux host CLI and its shell modules. It does not
run the desktop/container installer during `pkg install`; it provides both
`tx` and `ternux` commands. After installing the package, explicitly start
provisioning with `tx install`.

## Build a package

Run this in native Termux from a clean checkout:

```bash
apt update && apt full-upgrade -y
apt install termux-create-package -y
bash packaging/termux/build.sh
```

The generated `.deb` is written to `artifacts/ternux-apt/debs/`. Its version comes
from `lib/core.sh`; the package architecture is `all` because the package
contains shell scripts only. The manifest lists the installed files explicitly
so a new CLI module must be added to `manifest.json` when introduced.

## Build and verify the APT repository tree

```bash
apt install termux-apt-repo -y
bash packaging/termux/build-repository.sh
```

The unsigned tree is written to `artifacts/ternux-apt/repository/` for local
install testing only. Each build recreates this generated directory and checks
the package identity, architecture, filename, and SHA-256 in the APT index.
Never publish an unsigned tree or configure clients with `trusted=yes`.

To sign with a key already available in the current GnuPG home, inspect its full
fingerprint first, then run:

```bash
gpg --list-secret-keys --fingerprint
TERNUX_APT_SIGNING_FINGERPRINT='<full fingerprint>' \
  bash packaging/termux/build-repository.sh --sign
```

The script writes `Origin`/`Label` metadata, signs `InRelease` with that exact
full fingerprint, verifies the signature, and exports only
`ternux-archive-key.asc` (the public key). It does not create, import, copy, or
export a private key. For a passphrase protected key, read the passphrase without
echo and pass it through the environment; the script forwards it to GnuPG on
stdin, not in a command argument or file:

```bash
read -r -s -p 'Signing key passphrase: ' TERNUX_APT_SIGNING_PASSPHRASE
printf '\n'
export TERNUX_APT_SIGNING_PASSPHRASE
TERNUX_APT_SIGNING_FINGERPRINT='<full signing fingerprint>' \
  bash packaging/termux/build-repository.sh --sign
unset TERNUX_APT_SIGNING_PASSPHRASE
```

Keep private signing material in an owner-managed secure signing environment;
never put it in the repository, package artifacts, website, or shared storage.

## Release workflow

The release GitHub Actions workflow `termux-apt-release.yml` publishes the
signed channels. It accepts manual runs and, for development builds, pushes
to `main` that change the packaged payload:

- `verify-signing` validates signing setup without deployment.
- `publish-dev` builds the `ternux-dev` package (`<version>+git.<short-sha>`)
  from `main` and publishes it under `/apt-dev/`, preserving the stable and
  RC trees. Pushes to `main` run this mode automatically.
- `publish-rc` publishes the `ternux` candidate built from `main` under the
  isolated `/apt-rc/` path, preserving the other channels.
- `publish-stable` replaces `/apt/` with the `ternux` package for the
  current `TERNUX_VERSION`, preserving the other channels. It only runs from
  the matching `v<version>` tag, by the repository owner, with the explicit
  confirmation input, through the protected environments.

Configure the protected `apt-release` environment with the armored private
signing key and optional passphrase secrets, plus the full primary-key
fingerprint variable. The workflow publishes only the public key and never
includes private signing material in the Pages artifact.

The v2 primary-key fingerprint is published independently from GitHub Pages
in [`docs/TERMUX-APT.md`](../../docs/TERMUX-APT.md):
`E5527F4D5B83037FF77B65AE5E894BBB81168B1D`. The workflow publishes the public
key at `apt/ternux-archive-key.asc`; it never publishes private signing
material. Publishing RC or stable requires an explicit workflow dispatch
after the relevant candidate checks pass; development builds publish
automatically from `main`.

## Install from a published repository

The signed repository bootstrap is conditional on an explicitly published
channel. Three channels exist: stable (`/apt/`, package `ternux`, latest
tagged release), RC (`/apt-rc/`, package `ternux`, candidates from `main`),
and development (`/apt-dev/`, package `ternux-dev`, current `main` builds,
published automatically). The historical v2 stable repository remains
withdrawn and is not republished. A channel is only presented as a working
`pkg install` route after its signed index, package metadata and a clean
Termux install have been verified.

When a channel is published, its bootstrap verifies the pinned primary-key
fingerprint, writes a `signed-by` source for that channel, refreshes APT,
removes the sibling channel's package (`ternux` and `ternux-dev` conflict),
and installs the channel's package. It
must never use `[trusted=yes]`. See the paired
[English](../../docs/TERMUX-APT.md) and
[Bengali](../../bn/docs/TERMUX-APT.md) user guide for current availability.
