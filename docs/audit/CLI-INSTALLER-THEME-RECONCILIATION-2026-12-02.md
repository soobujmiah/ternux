# CLI / Installer / Theme Reconciliation — 2026-12-02

Read-only audit against working clone `~/ternux-audit/repo`, branch `main`,
commit `f562beb` (post v3.0.0, PR #358 merged). Purpose: re-verify a set of
pre-V3 "known findings" against current source, since those findings were
written without knowledge that PRs #326-358 (V3, tag `v3.0.0`) had already
shipped theme switching, the wallpaper gallery, the installer dashboard, the
log viewer, and the CLI color-token/wrap system.

---

## 1. "Green is currently the default fallback theme" — REFUTED as stated / CONFIRMED as a gap

The claim that Green is *currently* the default is accurate, but the
directive's framing implies this is an open bug needing investigation. It
isn't ambiguous — it's a deliberate, consistently-coded default that nothing
in V3 changed.

Evidence:
- `lib/theme.sh:76-77` — `_tnx_theme_active()`: `[ -n "$theme" ] || theme="Green"` (runtime fallback when no xfconf/state value is found).
- `lib/theme.sh:36` — `TNX_THEMES="Green Crimson"` (Green listed first; no explicit default marker exists beyond ordering/fallback).
- `lib/phases.sh:495-496` — install-time GTK override staging reads `ternux-assets/themes/Green/...` unconditionally.
- `lib/phases.sh:2020` — `export GTK_THEME=Green` (set during the desktop-session bootstrap phase).
- `lib/phases.sh:2088,2090` — `xfconf-query -c xsettings -p /Net/ThemeName --create -t string -s Green` and the matching `xfwm4 general/theme` write, both hardcoded to `Green` at install time.

**Verdict: CONFIRMED (the old finding is still true).** No commit in #326-358
touched the default; V3 added Crimson as a *selectable* theme alongside
Green but never flipped the default. The owner's explicit requirement
(Crimson default) is **not yet implemented** anywhere in the codebase.

**Remaining work:** change the four sites above (`lib/theme.sh:76-77`,
`lib/phases.sh:495-496, 2020, 2088, 2090`) plus any matching wallpaper
default-colorway fallback (`lib/wallpaper.sh:66`, `_tnx_wallpaper_colorway_for_theme` fallback at `lib/wallpaper.sh:73`) from `Green`/`green` to `Crimson`/`crimson`, and verify the Crimson asset
directories (`lib/ternux-assets/themes/Crimson/...`) are complete install-time
sources (they already exist per `lib/phases.sh:658-659` and the preflight
check at `lib/phases.sh:482`).

**Resolved 2026-12-02, no longer remaining work:** owner decided Green
stays the default after reviewing this finding — the original directive's
Crimson-default requirement is rescinded. See `THEME-001` in
[REQUIREMENTS-TRACKER.md](../project/REQUIREMENTS-TRACKER.md). None of the
sites above need to change.

---

## 2. "Desktop Settings wallpaper gallery does not expose Crimson colorways" — ALREADY_FIXED

Evidence:
- `lib/ternux-assets/wallpapers-v3/manifest.json` — all 15 concepts (`01-infinite-computing` … `15-beyond-the-horizon`) each carry both `crimson` and `green` keys under `colorways`.
- Filesystem check: each concept directory (e.g. `lib/ternux-assets/wallpapers-v3/01-infinite-computing/`) contains `crimson.webp`, `crimson-preview.webp`, `crimson-source.png`, `green.webp`, `green-preview.webp`, `green-source.png` — full parity, no concept missing a colorway.
- `lib/wallpaper.sh:77-110` (`_tnx_wallpaper_list`) reads colorways straight from the manifest per wallpaper and prints `colorways: crimson, green` for every entry — nothing filters Crimson out of `ternux wallpaper list`.
- `lib/phases.sh:699` — `cp -a "$asset_stage/wallpapers-v3/." /usr/share/backgrounds/ternux-v3/` copies the *entire* concept tree (both colorways, all 15 concepts) into the guest's background directory, so the native XFCE "Desktop Settings" picker (which scans `/usr/share/backgrounds/`) also has every Crimson file physically present, not just the CLI.

**Verdict: ALREADY_FIXED.** Both the `ternux wallpaper` CLI and the on-disk
assets backing the native XFCE Desktop Settings dialog expose all 30
(15 concept × 2 colorway) wallpapers today. No code change needed here. (One
nuance: the colorway *applied as the active desktop background* follows the
currently-set theme — `_tnx_wallpaper_colorway_for_theme`, `lib/wallpaper.sh:70-75`
— so a user has to either run `ternux theme set Crimson` or pick a wallpaper
explicitly to see the Crimson-colorway file actually render; this is
selection behavior, not a listing gap, and is consistent with the module's
documented design.)

---

## 3. Installer UI: terminal dashboard, graffiti branding, FIGlet typography, persistent progress, log viewer — ALREADY_FIXED (with one naming mismatch)

Evidence for what exists:
- `lib/ui.sh:1369-1399` (`tnx_brand_banner`) — one-time brand wordmark, block-letter "TERNUX" built from `_|`-style glyphs (classic large-block ASCII font), centered, with a 5-row cyan→blue→magenta gradient (`shade=("$TNX_CC" "$TNX_CC" "$TNX_CB" "$TNX_CM" "$TNX_CM")`), falling back to a plain `T E R N U X` one-liner on narrow terminals (`width < logo_width + 4`, i.e. < 69 cols). Called at `lib/phases.sh:4256`.
- `lib/ui.sh:814-938` — `tnx_frame_open`/`tnx_frame_phase`/`tnx_frame_draw_dashboard` implement a fixed-row installer dashboard: live device info, CPU sample, per-phase progress bar, a scrolling log-line region, and a footer — this is the "live apt subtask progress" dashboard.
- `lib/ui.sh:1090-1153` (`tnx_frame_stream`, `tnx_frame_restore_terminal`, `tnx_frame_close`) — persistent/streaming progress handling with clean terminal restore on exit/interrupt.
- `lib/ui.sh:1401-1424` (`tnx_celebrate`) — a second ASCII-art banner (checkmark/flag glyph in green) for install completion, separate from the brand banner.
- `lib/logs.sh:141-357` — `_tnx_logs_view` plus `_tnx_logs_view_draw`, `_tnx_logs_view_read_line`, `_tnx_logs_view_search`, `_tnx_logs_view_jump_match`, `_tnx_logs_view_export`: a full interactive pager with search and jump-to-match and export-to-file, invoked via `ternux logs view` (`lib/logs.sh:22`).
- `CHANGELOG.md:54-59, 78-88` — documents the graffiti/bubble-letter wordmark work (PR-era entries matching #353/#354 era) and the later dashboard-header/gradient-wordmark integration.

**Naming mismatch to flag, not a functional gap:** the in-code comment at
`lib/ui.sh:1365` and the CHANGELOG (`CHANGELOG.md:54`) both still describe
this as a "graffiti-style" banner with a "bubble-letter 'T' monogram ...
spray-stencil texture," but the function actually shipped (`tnx_brand_banner`,
`lib/ui.sh:1369-1399`) renders the full word "TERNUX" in a plain block/FIGlet-style
font with a linear color gradient — there is no stencil/spray texture and no
separate bubble-letter "T" monogram glyph drawn by this function. The
graffiti/bubble-letter/stencil treatment described in the CHANGELOG appears
to live only in the icon/branding *asset* work (SVG monogram icon replacing
the placeholder), not in the terminal UI. This is a documentation-vs-code
drift, not a missing feature — the terminal banner, dashboard, and log viewer
the directive's wishlist describes are functionally present.

**Verdict: ALREADY_FIXED** for the installer dashboard, persistent progress,
and advanced log viewer. **Cosmetic drift, not a gap**, between how the
terminal brand banner is described in comments/CHANGELOG ("graffiti ...
spray-stencil") and what it actually renders (gradient block-letter
wordmark). If the directive's wishlist specifically wants true graffiti/3D
drop-shadow shading in the *terminal* banner (as opposed to the icon asset),
that is the one piece of remaining visual work; everything else listed is
done.

---

## 4. CLI architecture: width-aware presentation, no overlap at mobile widths — PARTIALLY_FIXED

What's correctly centralized:
- `lib/core.sh:66-100` — `tnx_print_two_col()` computes `left_width` responsively (24/16/10 cols by terminal width) and wraps the right-hand text with `fold -s -w "$right_width"`, never truncating silently.
- `lib/core.sh:102-109` — `tnx_print_centered()` also wraps via `fold` before centering each line, so long text doesn't overflow when centered.
- `lib/core.sh:51-64` — `tnx_terminal_width()` is the single shared width source (`tput cols`, clamped 32-180) that both wrappers and the dashboard code call.
- `lib/core.sh:601-605` — color tokens (`TNX_C0/CG/CC/CY/CR/CM/CB/CW/CD`) are defined once and reused everywhere, with a no-color blank-string fallback path (`lib/core.sh:601` under presumably `TERM=dumb`/`NO_COLOR` detection) — this is the "CLI design/color-token system."
- `lib/ui.sh:190-199` — Unicode cell-width table (`_TNX_CW`) feeding the wrap/clip helpers, so emoji/CJK/box-drawing glyphs don't miscount column width.

What still bypasses the shared wrapper, confirmed by grep (`printf.*\033\|printf.*\$TNX_C` outside `lib/ui.sh`): 51 raw ANSI `printf` call sites across `bin/ternux` (2), `lib/core.sh` (1), `lib/doctor.sh` (1), `lib/extension.sh` (3), `lib/help.sh` (7), `lib/logs.sh` (6), `lib/phases.sh` (30), `lib/theme.sh` (1).
- The two in `bin/ternux:195,204` are short fixed section headers ("QUICK START", "REFERENCE GUIDES") — safe at any width, not a real risk.
- The 30 in `lib/phases.sh` are concentrated in the **interactive full-screen pickers** — the guest-profile picker (`lib/phases.sh:3451-3607`) and the optional-software picker (`lib/phases.sh:3816-3987`). These compute their own `cols`/`rows` via `tput` (`lib/phases.sh:3451-3453, 3816-3817`, clamped 24-200/20-200) **independently of `tnx_terminal_width()`**, and instead of wrapping, they hard-truncate with slice syntax like `"${info:0:cols-2}"` (`lib/phases.sh:3475,3848,3850,3852,3876`) or `"${title:0:cols-2}"`. On a genuinely narrow mobile terminal (e.g. ~40-45 cols in a split-screen Termux session), this cuts text off mid-sentence rather than wrapping it onto a second line — it won't visually *overlap*, but it does silently drop information that the directive's "readable at narrow mobile widths" goal implies should still be visible.

**Verdict: PARTIALLY_FIXED.** The non-interactive CLI surface (`ternux theme`,
`ternux wallpaper`, `ternux logs show/tail`, help text, status output) is
fully routed through the width-aware wrap helpers and the shared color-token
system — no overlap risk there. The two large interactive TUI pickers in
`lib/phases.sh` (profile selection, optional-software selection) use a
separate, truncation-based width-handling path that was never converted to
`tnx_print_two_col`/`tnx_print_centered`. **Remaining work:** either route
`lib/phases.sh:3451-3987`'s picker rendering through the shared wrap helpers,
or at minimum switch their truncation to `fold`-based wrapping so narrow
terminals lose no information.

---

## 5. Install performance: `tnx_phase_audio_fonts()` — CONFIRMED (slow step identified, root-caused)

Function: `lib/phases.sh:1644-1784`.

Sequence, strictly serial within one phase (no parallelism in this codebase
— phases run one after another per `lib/phases.sh:4264`: `... gpu
audio_fonts launcher aliases extras phantom verify`):

1. `tnx_request_microphone_permission` / `tnx_request_camera_permission` (fast, local).
2. `_tnx_configure_pulse_bridge` (fast, local config write).
3. **Root-login APT block** (`lib/phases.sh:1663-1754`), all inside one `tnx_guest_login --_tnx-timeout-seconds 4800 ... --user root` call:
   - `apt-get update` with a **300-second** bounded timeout (`lib/phases.sh:1672`).
   - optional `dpkg --configure -a` repair pass, up to **600 seconds** (`lib/phases.sh:1683`), only if an interrupted dpkg state is detected.
   - `apt-get install -y locales wget fonts-symbola fonts-noto-color-emoji fonts-font-awesome fonts-powerline` with a **900-second (15-minute)** bounded timeout (`lib/phases.sh:1691`) — this is the single largest timeout budget in the function.
   - on failure, a full retry cycle: another dpkg repair (600s) + `apt-get -f install` (600s) + a second `apt-get install` retry (900s) (`lib/phases.sh:1696-1724`) — worst case this one phase can legitimately run for over 30 minutes of bounded-but-sequential APT work before even reaching locale generation.
   - `locale-gen` with a 90-second timeout (`lib/phases.sh:1734`).
4. **Separate user-login block** (`lib/phases.sh:1759-1778`): conditional (marker-file gated) download of the JetBrainsMono Nerd Font archive via `wget` (180s timeout, `lib/phases.sh:1768`), sha256 verification, `tar -xJf` extraction, then `fc-cache -f` (60s timeout, `lib/phases.sh:1772`).

**Structurally heaviest / most sequential-blocking sub-step: the `apt-get
install` of locale + font packages** (`lib/phases.sh:1691`, 900s budget,
potentially re-run up to twice more on failure per step 3 above). It is
strictly gated behind `apt-get update` completing first (also sequential,
300s budget) and strictly gates everything after it — `locale-gen`, the user
font download, and every later phase (`launcher`, `aliases`, `extras`,
`phantom`, `verify`) — because phases run linearly with no concurrency. The
Nerd Font download/extraction/`fc-cache` step is smaller in absolute timeout
(180s+60s) and runs only once ever (guarded by the
`.ternux-nerdfont-v3.5.1-installed` marker), so on any run after the first it
contributes nothing; the APT install step has no such caching and runs in
full on every invocation of this phase.

**Verdict: CONFIRMED.** The claim that this step is slow is accurate and the
code explains why: it is an unconditionally re-run, network-and-package-manager-bound
APT transaction installing five packages (including the relatively large
`fonts-noto-color-emoji`) with up to three sequential attempt cycles, gating
the rest of the install pipeline. No live timing run was performed (static
read-through only, per instructions); the 900s/600s/300s timeout constants
themselves are strong structural evidence of where the time budget is spent
even without an instrumented run.

**Remaining work (not yet done, suggested, not executed):** (a) cache the
`apt-get update` index between phases if an earlier phase already refreshed
it in the same install run; (b) consider moving the Nerd Font
download/extraction to run in the background/in parallel with the APT
install rather than strictly after it, since the two are independent; (c) the
dpkg-repair retry path (steps producing up to 3x the 900s budget) could emit
a progress signal to the dashboard rather than appearing as one opaque
`apt-get install` line for up to 30+ minutes.
