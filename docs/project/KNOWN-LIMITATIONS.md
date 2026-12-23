---
title: "Ternux known limitations"
description: "Current support, packaging, device-verification and workload boundaries."
lang: "en"
alt_url: "/bn/docs/project/KNOWN-LIMITATIONS.html"
---

## Known limitations

- The stable Termux APT/package channel is unavailable. <code>pkg install ternux</code> is not a supported or working installation method; use the pinned source installer.
- Debian, Ubuntu, Kali Linux and Alpine are the four maintained desktop profiles. Eleven additional named recipes are available to try, but do not share the same maintenance and qualification status. Generic OCI guests may be shell-only.
- Physical-device evidence is concentrated on a configured Redmi Turbo 4 Pro / SM8735 / Adreno 825 running Android 16. Behavior is not universal across Android versions, SoCs, GPUs or vendor builds.
- PRoot provides a user-space Linux environment; it is not a security boundary, privileged container or virtual machine. Android retains control of the kernel and hardware.
- Graphics acceleration is device- and guest-dependent. Zink/Turnip, VirGL and llvmpipe are different routes; a working desktop does not prove that hardware acceleration is active.
- Android background limits, battery optimisation, memory pressure and vendor thermal policy can interrupt long-running sessions and workloads.
- The managed Hexagon HTP extension is disabled because the public extension package lacks its broker/launcher. HTP/QNN remains experimental research; operator coverage, numerical correctness, safe lifecycle and thermal qualification are incomplete. A local soak showed probable thermal decline under uncontrolled concurrent workloads. It is not supported NPU acceleration.
- Stable Diffusion is a constrained CPU/Vulkan preview with bounded output evidence, not a general model-coverage or image-quality guarantee.
- The native GTK Manager, `tx tui` and `tx web` offer every `tx manager` operation, but none of the three has been exercised end to end on the reference device since the Operations views were added. The GTK install wizard lists four maintained distros and has no workload picker.
- The browser Control Center is loopback-only and cannot start or stop the manager service. Only guest start, stop and restart have durable, cancellable jobs; other browser runs are tracked in memory and lost when the server closes. It is not a LAN or remote administration service.
- `tx uninstall`, `tx password`, `tx auth`, `tx mic`, `tx cam`, `tx logs tail` and the interactive guest shells have no manager operation and stay in the CLI.
- The optional manager socket is a separate supervised Unix-socket service with four read-only operations. It is not the broader CLI manager interface.
- Configuration backup excludes guest root filesystems. SSH is loopback-only. Scheduled jobs can run three operations: a backup, a health check and an update check. They cannot run your own commands, a running one cannot be cancelled, missed runs are skipped, and cron uses the device's timezone.
- Managed guests do not mount Android shared storage by default, even when Termux storage permission is granted. Use `tx storage grant /sdcard/DIRECTORY` for an explicit subdirectory, `tx storage scoped-only` to apply saved grants, and `tx storage allow-all` only when the full `/sdcard` tree is deliberately required. `tx storage deny-all` disables all binds for future sessions while retaining saved grants.
- Camera integration uses Termux:API for on-demand still-photo capture. It is not a continuous V4L2 webcam stream.
- ADT build-to-device is validated on the shared Termux/PRoot host; using that workflow from inside the Xfce guest is not formally qualified.

See [implementation status](IMPLEMENTATION-STATUS.html), [service architecture](SERVICE-ARCHITECTURE.html), [benchmarks](../BENCHMARKS.html) and [installation guide](../INSTALLATION.html) for current details.
