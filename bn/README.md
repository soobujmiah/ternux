<div align="center">

<!-- deterministic-state-bridge: ternux -->

**স্বয়ংক্রিয় সংগ্রহশালা-অবস্থা:** [`.repo/STATUS.md`](../.repo/STATUS.md)—`tools/repo_knowledge` দিয়ে তৈরি।

# ![Ternux](../docs/assets/ternux-wordmark.png)

### এআরএম৬৪ অ্যান্ড্রয়েড ফোনে লিনাক্স ডেস্কটপ — রুট লাগে না

[![Debian · Ubuntu · Kali · Alpine](https://img.shields.io/badge/Guests-Debian%20%7C%20Ubuntu%20%7C%20Kali%20%7C%20Alpine-77e3ad?style=for-the-badge&logo=linux&logoColor=white&labelColor=101816)](../docs/INSTALLATION.md#choosing-a-guest-distribution)
[![Android ARM64](https://img.shields.io/badge/Android-ARM64-38bdf8?style=for-the-badge&logo=android&logoColor=white&labelColor=101816)](../docs/INSTALLATION.md)
[![Root](https://img.shields.io/badge/Root-lage%20na-22c55e?style=for-the-badge&logo=shieldsdotio&logoColor=white&labelColor=101816)](../docs/FAQ.md)
[![লাইসেন্স](https://img.shields.io/badge/License-GPL--3.0--or--later-22c55e?style=for-the-badge&logo=gnu&logoColor=white&labelColor=101816)](../LICENSE)

[![Native GTK Manager](https://img.shields.io/badge/Native%20GTK%20Manager-implemented-55c2ff?style=for-the-badge&logo=gtk&logoColor=white&labelColor=101816)](../docs/project/ALL-FEATURES.md)
[![Typed Manager API](https://img.shields.io/badge/Manager%20API-92%20typed%20ops-c084fc?style=for-the-badge&logo=json&logoColor=white&labelColor=101816)](../docs/project/MANAGER-API-DESIGN.md)
[![Browser Control Center](https://img.shields.io/badge/Control%20Center-loopback%20only-8b9dff?style=for-the-badge&logo=googlechrome&logoColor=white&labelColor=101816)](../docs/project/ALL-FEATURES.md)
[![Argon2id](https://img.shields.io/badge/Password%20KDF-Argon2id-39e68c?style=for-the-badge&logo=letsencrypt&logoColor=white&labelColor=101816)](../docs/project/KDF-MIGRATION-ADR.md)
[![Adreno evidence](https://img.shields.io/badge/GPU-Adreno%20825%20measured-8bf5a6?style=for-the-badge&logo=vulkan&logoColor=white&labelColor=101816)](../docs/BENCHMARKS.md)

[ওয়েবসাইট](https://soobujmiah.github.io/ternux/) · [দ্রুত শুরু](../docs/QUICK-START.md) · [সব নথি](../docs/README.md) · [কমান্ড-লাইন নির্দেশিকা](../docs/CLI.md) · [সব ফিচার](../docs/project/ALL-FEATURES.md) · [English](../README.md) · [উৎস](https://github.com/soobujmiah/ternux)

</div>

## Ternux সম্পর্কে

টার্নাক্স এআরএম৬৪ অ্যান্ড্রয়েড ফোনে রুট ছাড়াই Linux workstation চালায়: native
Termux host-এ PRoot-managed Linux guest চলে, Termux:X11-এ Xfce desktop
দেখায়, PulseAudio guest-এর শব্দ Android-এ পাঠায়। Android-ই kernel, driver ও
power policy-র নিয়ন্ত্রণে থাকে; PRoot user-space পরিবেশ, VM বা security
boundary নয়।

CLI-ই সম্পূর্ণ operational interface। Native GTK Manager (`tx gui`), terminal UI
(`tx tui`) ও loopback-only Browser Control Center (`tx web`) একই `tx` command
চালায় এবং পরিবর্তনের আগে সম্মতি চায়। **Debian, Ubuntu,
Kali Linux ও Alpine** চারটা maintained desktop profile; আরও ১১টা recipe
আছে কিন্তু same evidence-level না। সঠিক support boundary-র জন্য
[বর্তমান সক্ষমতা ও বাস্তবায়নের অবস্থা](../docs/project/IMPLEMENTATION-STATUS.md) এবং
সম্পূর্ণ status index-এর জন্য [সব ফিচার](../docs/project/ALL-FEATURES.md) দেখুন।

## ফিচার সারসংক্ষেপ

| ক্ষেত্র | যা আছে |
|---|---|
| Host ও guest | Root লাগে না এমন Termux host, ৪টা maintained PRoot Linux profile, resumable pinned installer |
| Desktop | Termux:X11 দিয়ে Xfce, PulseAudio, নেটিভ (`tx gui`) ও guest ডেস্কটপে IBus দিয়ে বাংলা (Avro) টাইপিং — Ctrl+Space-এ English/Bangla বদলায়, Green theme, wallpaper gallery |
| Graphics | Zink/Turnip, VirGL ও llvmpipe fallback, device অনুযায়ী auto-detect; Adreno device-এ native desktop (`tx gui`) Zink-এ চলে (স্টক Turnip যে চিপ বাদ দেয় সেগুলোর জন্য TUR থেকে MFAC Mesa ইনস্টল হয়) |
| Dev ও creative | ঐচ্ছিক dev toolchain, Blender, local LLM (CPU+Vulkan), Stable Diffusion preview |
| Manager API/CLI | ৯২টা operation, প্রতিটিই সরাসরি `tx COMMAND`; CLI, GTK, terminal ও browser client একই operation চালায়; CLI একাই কাজ করে |
| Native GTK Manager | `tx gui`: guest lifecycle ও install wizard, backup, schedule, SSH, backend এবং বাকি সব manager operation |
| Terminal UI | `tx tui`: X11 ছাড়াই একই operation, SSH দিয়েও চলে |
| Termux desktop program | `tx app`: browser, Synaptic ও Termux-এর নিজস্ব repository-র আরও ৩৯টা program; installation-এর সময়ও বাছা যায় |
| Browser Control Center | `tx web`: শুধু loopback; cancellable job-সহ guest start/stop এবং বাকি manager operation |
| Backup / SSH / Cron | Config backup/restore, loopback SSH, scheduled backup, health check ও update check job, run history-সহ |
| Android integration | Termux:API দিয়ে camera/mic capture, scoped shared-storage access |
| Security | Pinned/SHA-verified fetch, Argon2id password KDF, PRoot hardening |

সম্পূর্ণ, status-ট্যাগ-করা তালিকার জন্য [সব ফিচার](../docs/project/ALL-FEATURES.md)
দেখুন (implemented / in progress / planned / dropped)।

## ইনস্টল

১. [Termux](https://f-droid.org/packages/com.termux/) ও
   [Termux:X11 nightly](https://github.com/termux/termux-x11/releases/tag/nightly)
   compatible source থেকে ইনস্টল করুন; একবার Termux:X11 খুলুন। ঐচ্ছিক companion app:
   [Termux:Boot](https://f-droid.org/packages/com.termux.boot/) (reboot-এর পর autostart)
   এবং [Termux:API](https://f-droid.org/packages/com.termux.api/)
   (camera/mic ও অন্যান্য Android utility — `pkg install termux-api`-ও চালান)।
   পূর্ণ device requirement ও APK variant-এর জন্য [installation guide](../docs/INSTALLATION.md) দেখুন।
২. Pinned source installer চালান (আগে curl, না হলে wget, শেষে নিজেকে মুছে ফেলে):

```bash
pkg update -y && pkg upgrade -y && pkg install -y curl wget && bash -c '
  s=$(mktemp) &&
  (curl -fsSL https://raw.githubusercontent.com/soobujmiah/ternux/aa586ab53f5ee4d90c06d1d9047d73cc3509bf6c/install.sh -o "$s" ||
   wget -qO "$s" https://raw.githubusercontent.com/soobujmiah/ternux/aa586ab53f5ee4d90c06d1d9047d73cc3509bf6c/install.sh) &&
  bash "$s"; r=$?; rm -f "$s"; exit "$r"
'
```

Installer প্রথমে জিজ্ঞেস করে **password সহ** install করবেন কিনা। "না" বললে
(অথবা installer `--no-password` দিয়ে চালালে) কোনো password ছাড়াই install হয়:
native ও guest shell সরাসরি খোলে এবং guest `sudo` passwordless হয়। পরে
`tx password on` দিয়ে password চালু করা যায়, `tx password off` দিয়ে বন্ধ করা
যায়, আর `tx password status` বর্তমান অবস্থা দেখায়।

ইনস্টল কোনো প্রয়োজনীয় ধাপে থেমে গেলে, একই command আবার চালান — এটা স্বয়ংক্রিয়ভাবে
অসম্পূর্ণ guest resume করে; আগে guest মুছবেন না।

**`pkg install ternux` এখনো চালু নেই** — stable Termux APT channel withdrawn;
দেখুন [package-channel status](../docs/TERMUX-APT.md)। উপরের pinned source
installer-ই এখনকার supported route। Base install-এর জন্য প্রায় ৪–৪.৬ GB storage লাগে।

## ব্যবহার

```bash
source ~/.bashrc
tx start            # guest desktop চালু করুন, Termux:X11-এ দেখুন
tx gui              # নেটিভ টার্মাক্স-হোস্টেড desktop + GTK Manager (guest লাগে না)
tx status           # guest ও নেটিভ (`tx gui`) status
tx distro list      # ইনস্টল করা guest
tx gpu show         # graphics route ও renderer
tx --help           # সম্পূর্ণ command list
```

প্রতিটা command ও workflow বিস্তারিত জানতে [দ্রুত শুরু](../docs/QUICK-START.md)
ও [দৈনন্দিন ব্যবহার](../docs/USAGE.md) দেখুন।

## আরও সহায়তা

- [দ্রুত শুরু](../docs/QUICK-START.md) — প্রথম ইনস্টল, লঞ্চ, renderer check
- [কমান্ড-লাইন নির্দেশিকা](../docs/CLI.md) — প্রতিটা command
- [সব ফিচার](../docs/project/ALL-FEATURES.md) — সম্পূর্ণ status-ট্যাগ-করা ফিচার তালিকা
- [বাস্তবায়নের অবস্থা](../docs/project/IMPLEMENTATION-STATUS.md) — support boundary ও প্রমাণ
- [সমস্যা সমাধান](../docs/TROUBLESHOOTING.md)
- [Benchmark](../docs/BENCHMARKS.md) — পরিমাপকৃত device ফলাফল ও সীমা
- [গভীর নথি index](../docs/README.md) — installation, configuration, workload, architecture
