---
title: "Ternux Termux APT channel status"
description: "Current status of Ternux package distribution and the owner-gated v3.1.0 publication workflow."
lang: "en"
alt_url: "/bn/docs/TERMUX-APT.html"
---

The historical stable APT distribution was withdrawn on 2026-11-14. The
source tag remains for provenance. The public /apt bootstrap, key, index and
package paths are not yet a working installation route; existing
installations are unaffected.

The owner decided on 2026-12-16 to republish the APT channel and reaffirmed
that decision for Ternux v3.1.0. The release workflow has been updated to
build and verify a v3.1.0 signed candidate and to support three manual modes:

- verify-signing: build and verify the signed candidate without deploying it.
- publish-rc: publish the candidate under the isolated /apt-rc path while
  preserving any existing stable repository.
- publish-stable: replace /apt with the signed v3.1.0 repository while
  preserving the RC channel. This mode is restricted to the repository owner,
  requires an explicit confirmation input, and passes through the protected
  apt-release and github-pages environments.

This workflow change prepares the publication path; it does not publish
anything. RC candidates can be published from main. Stable publication can
only be triggered from the immutable v3.1.0 tag by the repository owner with
explicit confirmation and protected environment approval. No stable
publication has been triggered as part of this change.
Rechecked on 2026-11-16, the stable APT bootstrap/key/index and the RC signed
index return HTTP 404. The RC bootstrap and signing key return HTTP 200, but
neither hosted repository can currently install `ternux` with `pkg install`.
The owner decided on 2026-12-16 to republish the stable APT channel, and
reaffirmed that decision for v3.1.0. This is an implementation decision, not
evidence that the repository is already live.
Until the owner explicitly runs and approves the stable workflow and the
published key, signed index, package metadata and URLs are verified, stable
APT remains unavailable. Do not use pkg install ternux yet. The pinned source
installer remains the supported installation route; see the
[main installation guide](../README.md).

Current implementation and release evidence are summarized in the
[project roadmap](project/PROJECT-ROADMAP.html) and
[requirements tracker](project/REQUIREMENTS-TRACKER.html).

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

## RC channel

The RC bootstrap and key URLs may be reachable independently of the signed
index. A candidate channel is not usable until its signed InRelease, public
key, package index, package checksum and bootstrap have all been verified.
Routine website deployments must preserve only repositories that pass the
signature and checksum checks.
