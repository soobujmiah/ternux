---
title: "Ternux release and package status"
description: "Current release records and the unavailable package channel."
lang: "en"
alt_url: "/bn/docs/project/RELEASE-STATUS.html"
---

## Current status

- **Latest GitHub Release:** v3.0.0, published as a pre-release (not put
  through the same multi-day, 20-gate physical-device qualification process
  used for v2.0.0; see `docs/release-gates.json`). See the
  [full changelog](../../CHANGELOG.html) for what it ships.
- **Prior releases:** v1.4.0 remains a published GitHub Release; keep its
  artifacts and documentation unchanged. v2.0.0's GitHub Release entry was
  removed after a withdrawal; v2.0.1 was then published to replace it, and
  v2.0.1's own GitHub Release entry was *also* later withdrawn (neither
  appears in `gh release list` today). Both source tags remain in Git
  history for provenance only, not as available GitHub Releases.
- **APT/package channel:** unavailable. `pkg install ternux` is not a working
  installation route. See [package-channel status](../TERMUX-APT.md).
- **Maintained desktop setups:** Debian, Ubuntu, Kali Linux, and Alpine. The
  setup recipes and device-verification evidence are distinct; consult the
  [feature matrix](../audit/FEATURE-MATRIX.md) and
  [device verification record](../audit/DEVICE-VERIFICATION.md).
- **Current install guidance:** use the pinned source installation route in the
  [installation guide](../INSTALLATION.md).

The historical release reports retain dated evidence and provenance. They are
not current installation or package availability instructions: [release
archive](../release/README.md).
