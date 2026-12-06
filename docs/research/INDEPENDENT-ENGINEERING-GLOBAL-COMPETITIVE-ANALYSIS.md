# Ternux: Independent Engineering and Global Competitive Analysis

> **Status:** Research draft for maintainer discussion. This document is not a claim that Ternux is objectively the world's best Linux-on-Android project.
>
> **Evidence date:** 2026-12-06. Repository documentation and public GitHub project pages can change; re-check them before using this analysis in a grant, public announcement, or application.

## 1. Purpose and evaluation approach

This report examines Ternux in the context of other public Linux-on-Android projects. It separates three questions that should not be collapsed into one ranking:

1. **Product capability:** what the project implements and documents.
2. **Evidence maturity:** what is reproducibly tested, on which devices, and with what limitations.
3. **Development context:** who maintains the project, how contributions are made, and what constraints shape the work.

Stars, contributor counts, feature lists, and personal development circumstances measure different things. None alone establishes overall technical superiority.

## 2. Ternux's documented scope

The current English README describes Ternux as a rootless ARM64 Android Linux desktop using Termux, PRoot, Termux:X11, Xfce, and PulseAudio. It identifies four desktop setups currently maintained by the project: Debian, Ubuntu, Kali Linux, and Alpine. It also lists twelve additional named distribution recipes that are not covered by the same evidence depth.

The README documents, among other things:

- Per-guest desktop sessions and concurrent guest startup, with separate Android windows when using a compatible Termux:X11 nightly build. Older X11 builds fall back to a shared window.
- Distro-specific Mesa graphics routes, including a validated Debian Trixie Zink + Turnip path on the documented Adreno/KGSL setup, with VirGL as a compatibility route.
- A CLI for guest installation and management, desktop sessions, diagnostics, safe repair, graphics/backend inspection, benchmarks, device profiles, logs, updates, and extensions.
- Optional developer toolchains, Android SDK/NDK tools, local AI runtimes, network utilities, media/graphics and office applications, and Blender.
- Optional llama.cpp CPU + Vulkan and Stable Diffusion CPU + Vulkan preview extensions; a separate experimental, device-specific Hexagon HTP extension.
- Camera and sound-recorder integrations through Termux:API, shared storage, themes, wallpapers, a first-run GTK Welcome Center, and an interactive live log viewer.
- A local Blender GPU MCP workflow intended to let coding agents inspect the render route and run documented Blender scripts/scenes.

The README explicitly distinguishes maintained desktop setups from additional recipes, stable capabilities from preview/experimental work, and a desktop launching from actual hardware-acceleration verification. These distinctions should be preserved in any public comparison.

Primary project evidence:
- [Ternux README](https://github.com/soobujmiah/ternux/blob/main/README.md)
- [Feature matrix](https://github.com/soobujmiah/ternux/blob/main/docs/audit/FEATURE-MATRIX.md)
- [Benchmarks and limitations](https://github.com/soobujmiah/ternux/blob/main/docs/BENCHMARKS.md)
- [Accelerator release plan](https://github.com/soobujmiah/ternux/blob/main/docs/ACCELERATOR-RELEASE-PLAN.md)
- [Workloads](https://github.com/soobujmiah/ternux/blob/main/docs/WORKLOADS.md)
- [Architecture](https://github.com/soobujmiah/ternux/blob/main/docs/ARCHITECTURE.md)

## 3. Maintainer-reported development context

The project maintainer reports that Ternux is developed, operated, tested, documented, and maintained independently, with the complete professional development workflow carried out from an Android phone rather than a conventional desktop or laptop computer.

The maintainer also reports using multiple AI coding/development agents across both native Termux and the PRoot environment, including Claude Code, Codex, Hermes, and PicoClaw, alongside other available agents. This is a maintainer-provided statement and should not be presented as independently audited telemetry. The existing README already refers to coding agents in the context of the local Blender GPU MCP, but does not yet enumerate the full agent workflow.

The maintainer reports four concurrently usable distro desktop windows as tested, and says the architecture can be extended to as many as fifteen recipe-backed guests. The current README documents concurrent startup and four maintained desktop setups; the upper limit of fifteen concurrent desktops should remain a maintainer-reported capability until a reproducible test record documents it.

This development context is relevant to an assessment of independent engineering achievement. It does not, by itself, prove that every Ternux feature is technically superior to every competing implementation.

## 4. Public projects selected for comparison

These projects are useful reference points, not necessarily direct substitutes in every architectural detail:

### DroidDesk
- Repository: https://github.com/orailnoor/DroidDesk
- Relevant overlap: Android-based Linux desktop workflows, multiple distribution options, graphics acceleration, developer tools, Blender and local-AI-related claims in its project documentation.
- Comparison caution: distinguish the standalone app's operating mode from its Termux/PRoot setup. Treat advertised workload support as a project claim unless a comparable reproducible benchmark is available.

### Linux for Android Manager
- Repository: https://github.com/pdev-labs/Linux-For-Android
- Relevant overlap: distribution management, desktop sessions, graphics routes, CLI workflows, diagnostics, backup/restore and multi-distro setup.
- Comparison caution: distribution count is not equivalent to the number of equally qualified desktop profiles. Compare graphics and application workloads by their actual documented support and limitations.

### Tessera Linux
- Repository: https://github.com/daryan044/tessera-linux
- Relevant overlap: Android-hosted Linux applications, Mesa/Turnip/Zink graphics, Vulkan/OpenGL, package/application integration and Android window presentation.
- Comparison caution: its per-application Android-window model is not the same architectural feature as managing multiple independent PRoot distro desktop sessions.

### DroidNative
- Repository: https://github.com/DroidNative/DroidNativeApp
- Relevant overlap: Android-native presentation of Linux applications, Wayland/Xwayland, graphics integration, package formats and Android hardware/service integration.
- Comparison caution: its application-window model and Void-based environment should not be treated as equivalent to a multi-distro, full-desktop guest manager.

## 5. Comparison dimensions

A fair comparison should score or describe each project across separate dimensions:

| Dimension | What must be checked |
|---|---|
| Runtime architecture | PRoot, chroot, container, native app integration, root requirements |
| Distribution support | Maintained desktop profiles vs recipes, shell-only images, experimental ports |
| Desktop/session model | Full desktop sessions, independent guests, per-app windows, simultaneous sessions |
| Graphics | Mesa version, driver/backend, Turnip, Zink, VirGL, Vulkan/OpenGL evidence |
| Workloads | Blender, EEVEE, local LLM, image generation, developer toolchains, security/network tools |
| Android integration | Audio, camera, storage, input, notifications, sensors, window management |
| Management | CLI, GUI, install/update/remove, logs, diagnostics, repair, backup/restore |
| Testing | Device models, clean-install tests, regression checks, benchmarks, repeatability |
| Maintenance | Maintainers, external contributors, release cadence, issue/PR activity |
| Development context | Solo/team, mobile/desktop workflow, infrastructure and resource constraints |

A project may lead in one dimension and trail in another. A single winner label would hide these trade-offs.

## 6. Preliminary comparative assessment

Based on the public project descriptions and the Ternux repository documentation reviewed for this draft:

- **DroidDesk** is a close broad-scope comparator because its documentation combines Android Linux desktop use with graphics and several developer/AI workloads.
- **Linux for Android Manager** is a strong comparator for distribution management, installation workflows, and operational tooling.
- **Tessera Linux** is a strong comparator for graphics integration and Android-native application presentation.
- **DroidNative** is a useful comparator for Wayland/Xwayland and app-level Android integration.

No reviewed public README establishes that one of these projects reproduces the entire documented Ternux feature combination in the same architecture. This is a bounded documentation-level finding, not proof that no such project exists anywhere or that undocumented features are absent.

Likewise, public repository contributor graphs and release credits are only partial evidence of team size. They do not reveal every private contributor, tester, sponsor, or organizational resource. Any numeric contributor comparison must be captured with a date and a clearly stated GitHub counting method before publication.

## 7. What makes the Ternux development story distinctive

The strongest defensible story is not that Ternux is automatically the world's best project. It is that a single independent maintainer has built and tested a technically broad Android-centered Linux workstation workflow while reporting that the entire development lifecycle is performed from a phone.

That story can be presented through verifiable evidence:

- Repository history and release records.
- Maintainer-authored architecture and operational documentation.
- Device-specific benchmark reports and test logs.
- The four maintained distro desktop profiles and their distinct session behavior.
- Reproducible graphics, AI, Blender, Android integration, and recovery tests.
- A clearly labelled account of the mobile-only development process and AI-agent-assisted workflow.

The maintainer's lack of formal academic credentials should not be framed as lack of education or ability. If the maintainer wishes to discuss this personally, the more accurate and respectful framing is **self-taught independent developer without a formal computer-science degree**.

## 8. Documentation recommendation: keep the origin story intact for now

Ternux already has separate bilingual origin-story documents:

- English: [docs/ORIGIN.md](https://github.com/soobujmiah/ternux/blob/main/docs/ORIGIN.md)
- বাংলা: [bn/docs/ORIGIN.md](https://github.com/soobujmiah/ternux/blob/main/bn/docs/ORIGIN.md)

Both documents already cover the long-running mobile-only professional workflow, learning and research on mobile, the move into Linux-on-Android experimentation, programming and AI agents, ADT's origin, and the birth of Ternux.

The current AI section is intentionally broad: it says AI-assisted development and AI agents helped with coding, analysis, research and problem-solving. It does not name Claude Code, Codex, Hermes, PicoClaw, or state that agents are used in both native Termux and PRoot.

**Recommendation for maintainer discussion:** do not rewrite or replace the origin story. Preserve its chronological personal narrative. If the maintainer approves, make a small, parallel update to section 5 in both language versions to add the concrete multi-agent workflow and clarify that development, testing, and project operations remain phone-based. Keep this research report separate as a technical/competitive analysis document; it serves a different purpose from the personal origin story.

No origin-story changes are included in this research draft.

## 9. Evidence gaps before public claims

Before turning this draft into a definitive public comparison or grant attachment:

1. Re-check each competitor's current default-branch README, releases, contributor graph, recent commits, issues and pull requests.
2. Record contributor counts and release contributors with an as-of date; do not infer team size from a single graph.
3. Separate feature claims from reproducible tests and record the exact device, Android build, distro, driver/backend, command, workload and result.
4. Add a Ternux test record for the maximum simultaneous independent desktop sessions, if claiming fifteen concurrent sessions.
5. Add a maintainer-approved inventory of AI agents, their execution locations (native Termux or PRoot), and what has actually been tested. Avoid implying every agent is equally integrated or continuously available.
6. Reconcile all public feature counts and labels against the canonical feature matrix and current release status.

## 10. Conclusion

Ternux has a credible and distinctive independent-engineering story: a broad, multi-distro Linux workstation project developed and maintained from Android, with documented graphics, local-computing, desktop-management and device-integration work. Its solo, phone-based development context is a meaningful achievement and deserves explicit documentation.

The strongest public position is evidence-led: explain what Ternux does, show what has been tested, disclose what remains experimental, and describe the constraints under which it was built. Avoid unsupported claims of being the world's best or of having no equivalent anywhere.
