# Owner amendments to the Ternux master assignment

**Last updated:** 2026-12-02
**Authority:** Owner instructions in this work session.

## Documentation naming and release boundaries

- **Superseded 2026-12-02** (see
  [REQUIREMENTS-TRACKER.md](../docs/project/REQUIREMENTS-TRACKER.md) open
  question 1): the 2026-11-21 rule below no longer holds. `v3.0.0` has
  shipped as a real, tagged, published GitHub pre-release — it is not a
  Next Version proposal and does not need to avoid being labeled a
  numbered release. ~~Keep future architecture, capability, and
  implementation planning under **Next Version / পরবর্তী সংস্করণ**. Do not
  label future work as a numbered Ternux major version or imply it has
  shipped.~~ Apply this rule to work *beyond* v3.0.0 instead.
- Preserve the historical release record and immutable tag provenance where needed for audit. Keep the v1.4.0 release artifacts and documentation unchanged.
- The v2.0.0 GitHub Release entry was withdrawn; v2.0.1 was published to
  replace it, then v2.0.1's own entry was *also* later withdrawn (neither
  exists today). Both source tags remain only as provenance. Do not
  describe the Termux package channel as usable: the repository is
  unavailable and `pkg install ternux` is not an installation route.
- Keep the four maintained desktop setups explicit: Debian, Ubuntu, Kali Linux, and Alpine. Distinguish recipes from device-verified support and document evidence limits.
- Preserve APT timeout/dpkg recovery implementation and regression tests; do not remove or reverse existing recovery work.

The bilingual [Next Version index](../docs/next/README.md) is the entry point for future planning. The historical release and audit documents are not current installation instructions.
