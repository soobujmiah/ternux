---
title: "Ternux Termux APT channel status"
description: "Current status of Ternux package distribution across the signed stable, RC, and development APT channels."
lang: "en"
alt_url: "/bn/docs/TERMUX-APT.html"
---

The historical stable APT distribution was withdrawn on 2026-11-14. The
source tag remains for provenance; those v2.0.0 paths are not an installation
route. Current Ternux releases are distributed through three signed channels
hosted on the project Pages site, each configured once with its own bootstrap
script (see the [installation guide](../README.md)):

- **Stable** (`/apt`, package `ternux`): the latest tagged release.
  `pkg install ternux` installs it after the one-time setup.
- **RC** (`/apt-rc`, package `ternux`): pre-release candidates built from
  `main`, for qualification testing only.
- **Development** (`/apt-dev`, package `ternux-dev`): built from the current
  `main` branch and published automatically whenever a change alters the
  packaged payload, so `pkg install ternux-dev` tracks the same code the
  curl/wget installer downloads. The `ternux-dev` package conflicts with and
  replaces `ternux`; the bootstrap removes the other channel's package before
  installing, so channels can be switched freely.

Publication is owner-controlled where it ships releases: stable can only be
published from the `v<version>` tag matching `TERNUX_VERSION`, by the
repository owner, with an explicit confirmation input, through the protected
`apt-release` and `github-pages` environments. RC and development builds are
signed with the same key. Every website deployment re-verifies each existing
channel's signature and checksums before preserving it; a channel whose
signed index does not verify is never carried into a new deployment.

## Trust fingerprint

Compare the full OpenPGP primary-key fingerprint shown here with the
fingerprint on this GitHub source page before trusting a key downloaded from
the project Pages host. The GitHub repository and Pages-hosted APT repository
are separate endpoints.

```text
E552 7F4D 5B83 037F F77B 65AE 5E89 4BBB 8116 8B1D
```

The key is an RSA 4096 signing key created on 2026-11-06 and expires on
2031-11-05. The protected private key is held in the apt-release GitHub
Actions environment; only the public key will be published with the
repository.

## Historical stable package details

The withdrawn stable repository contained ternux_2.0.0_all.deb, SHA-256
4ef03210c71e3d5671671e9a49fc83f6aebf7cdb5e5a28cb32db61d49e85c89f. These
values are retained for audit and do not provide a current download route.

## RC and development channels

The RC and development bootstraps follow the same rule as stable: a channel
is usable only when its signed `InRelease`, public key, package index,
package checksum and bootstrap have all been verified. Routine website
deployments preserve all three channels under that check, so publishing a
documentation-only change never unpublishes a working package channel.
