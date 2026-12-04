---
title: "Ternux next actions"
description: "Maintenance, evidence, and proposal-review priorities."
lang: "en"
alt_url: "/bn/docs/project/NEXT-ACTIONS.html"
---

## Priorities

1. Keep release, installation, and package-channel statements aligned with
   available evidence. The current APT/package channel is unavailable; do not
   advertise `pkg install ternux`.
2. Preserve APT timeout/dpkg recovery behavior and continue running its
   regression tests.
3. Keep Debian, Ubuntu, Kali Linux, and Alpine setup recipes documented while
   clearly distinguishing them from physical-device qualification.
4. Review Next Version proposals in small, testable slices; do not imply a
   proposal is shipped or a release commitment.
5. Keep English and Bengali user-facing guidance aligned and check links/builds
   after documentation edits.
6. v3.0.0 shipped as a pre-release without the full v2.0.0-style 20-gate
   physical-device qualification (`docs/release-gates.json`). Remaining work
   carried forward from the deleted V3 handoff record:
   - Fresh physical-device installs across all four profiles (Debian,
     Ubuntu, Kali Linux, Alpine), not just the one profile checked this
     release.
   - Sustained-use device testing: desktop lifecycle (start/stop/crash
     recovery), audio, storage, and the new theme/wallpaper/log-viewer/
     Welcome Center features under real multi-hour use, not just a fresh
     install.
   - APT-channel qualification for v3.0.0 (the stable channel is currently
     withdrawn; decide whether/how to republish for v3 before promoting
     this pre-release to a full release).
   - `tests/update_transaction.sh`-style update-transaction verification
     against a real v2.0.1-to-v3.0.0 upgrade on a physical device, not
     only the local transaction fixture.
   - A full bn/en documentation A-Z pass, including the long-deferred
     `docs/audit/` and `docs/project/` Bengali-mirror scope question (ask
     the owner, don't invent).

For current state see [release status](RELEASE-STATUS.md),
[implementation status](IMPLEMENTATION-STATUS.md), and
[known limitations](KNOWN-LIMITATIONS.md). Preserve dated release evidence in
the [release archive](../release/README.md).
