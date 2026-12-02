# Ternux project goal and current scope

**Last reviewed:** 2026-12-02 (superseded the 2026-11-21 numbered-version
rule below per explicit owner decision; see
[REQUIREMENTS-TRACKER.md](../docs/project/REQUIREMENTS-TRACKER.md) open
question 1)
**Repository:** <https://github.com/soobujmiah/ternux>

## Mission

Maintain Ternux as a reliable Android/Termux Linux-workspace project. Keep release
history and current installation/support claims evidence-based.
**Superseded 2026-12-02:** the original rule here — treat future work as
Next Version proposals only, never a numbered release — no longer holds.
`v3.0.0` has shipped as a real, tagged, published GitHub pre-release (see
[RELEASE-STATUS.md](../docs/project/RELEASE-STATUS.md)). Treat future work
*beyond* v3.0.0 under **Next Version / পরবর্তী সংস্করণ** until it, too, is
actually released.

## Current public facts

- The v1.4.0 release and its installation documentation are historical records
  and must remain unchanged.
- **v3.0.0 is the current latest release**, published as a GitHub
  pre-release (not through the full v2.0.0-style 20-gate qualification —
  see `docs/release-gates.json`).
- The v2.0.0 GitHub Release entry was withdrawn; v2.0.1 was published to
  replace it, then v2.0.1's own GitHub Release entry was *also* later
  withdrawn (neither appears in `gh release list` today). Both tags are
  retained solely for provenance; do not imply either is a published or
  supported GitHub Release.
- The stable APT/package channel is unavailable. Do not recommend `pkg install
  ternux` or imply that it currently works. Keep current installation guidance
  pinned to the verified source route and its evidence.
- Preserve the maintained desktop setup references to Debian, Ubuntu, Kali
  Linux, and Alpine. A maintained recipe is not the same as verified support on
  a physical device; state evidence and limitations precisely.
- Preserve APT timeout/dpkg recovery behavior and its regression coverage.

## Change and evidence requirements

1. Audit current source, tests, release evidence, and documentation before
   changing behavior or support claims.
2. Keep future ideas in the bilingual Next Version planning area and clearly
   identify proposals, partial implementation, and acceptance gates.
3. Do not remove existing implementations merely because documentation or
   distribution qualification changes. Preserve recovery paths and regression
   tests unless an explicit owner decision supersedes them.
4. Validate relevant tests, documentation links, formatting, and production
   build after edits. Report any hardware or hosted-service checks that were
   not possible instead of implying they passed.
5. Preserve provenance and historical records without presenting them as
   current installation instructions or release availability.

## Planning entry points

- [Next Version (English)](../docs/next/README.md)
- [পরবর্তী সংস্করণ (বাংলা)](../bn/docs/next/README.md)
- [Release status](../docs/project/RELEASE-STATUS.md)
- [APT/package channel status](../docs/TERMUX-APT.md)
