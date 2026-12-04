---
title: "Ternux project roadmap"
description: "Current project status and the proposal-only Next Version planning boundary."
lang: "en"
alt_url: "/bn/docs/project/PROJECT-ROADMAP.html"
---

## Current direction

Keep the current source and user-facing support claims evidence-based.
**v3.0.0 has shipped** as a tagged, published GitHub pre-release — the
earlier "do not present a numbered future version as a release" rule
applied to it before it shipped and is now superseded for it; it still
applies to anything *beyond* v3.0.0. Future architecture and feature
proposals beyond v3.0.0 belong under **Next Version / পরবর্তী সংস্করণ**.

### Current facts

- v1.4.0 release artifacts and documentation remain unchanged.
- **v3.0.0 is the current latest release**, published as a GitHub
  pre-release (not through the full v2.0.0-style 20-gate qualification).
  See the [changelog](../../CHANGELOG.html) for what it ships and
  [release status](RELEASE-STATUS.md) for the current evidence record.
- v2.0.0's GitHub Release entry was withdrawn; v2.0.1 was published to
  replace it, then v2.0.1's own entry was *also* later withdrawn. Both
  source tags remain in Git for provenance only.
- The Termux APT/package channel is unavailable; `pkg install ternux` does not
  currently work. Use the pinned source route documented in
  [installation](../INSTALLATION.md).
- Debian, Ubuntu, Kali Linux, and Alpine remain the named desktop setup targets.
  Report recipe availability separately from physical-device qualification.
- Preserve APT timeout/dpkg recovery behavior and its tests.

### Next Version planning

The bilingual [Next Version index](../next/README.md) collects proposals,
architecture notes, and acceptance gates. These materials do not promise a
release, package channel, or device support. See also the
[implementation status](IMPLEMENTATION-STATUS.md),
[known limitations](KNOWN-LIMITATIONS.md), and
[release status](RELEASE-STATUS.md).

Dated historical evidence and source-tag provenance remain in the
[release archive](../release/README.md).
