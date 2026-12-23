---
title: "Historical release records"
description: "Archived provenance and current release-channel status."
lang: "en"
alt_url: "/bn/docs/project/RELEASE-STATUS.html"
---

## Current release

The current release is [v3.6.0](https://github.com/soobujmiah/ternux/releases/tag/v3.6.0).
Its page has the install command for exactly that version, and `tx update`
brings an existing installation to it. It replaces v1.4.0 as the latest
published GitHub release.

## Package channel

The stable Termux APT channel is not yet available. The owner has approved
republishing it, and the release workflow has an owner-gated stable
publication mode, now set to v3.6.0. That workflow has not been run to publish the stable
channel. Until the signed v3.6.0 repository is deployed and independently
verified, the pinned source installer remains the supported installation
route; see the [installation guide](../INSTALLATION.html).

## Historical records

Ternux release artifacts, source tags and dated qualification notes are
retained for provenance. They are historical records, not the current
capability map and not proof that a package channel is available.

For current implementation and support scope, use:

- [Capability implementation status](IMPLEMENTATION-STATUS.html)
- [Current project direction](PROJECT-ROADMAP.html)
- [Known limitations](KNOWN-LIMITATIONS.html)
- [Benchmarks and device evidence](../BENCHMARKS.html)

The historical release archive remains under docs/release/ and the source
changelog. It is intentionally not used as the main product navigation or
homepage narrative.
