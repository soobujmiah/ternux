---
title: "Ternux theme architecture (current)"
description: "The Green/Crimson colorway system: the canonical palette source, where it's duplicated and why, and how the active theme is detected at runtime."
lang: "en"
---

## Ternux theme architecture (current)

## Two colorways, one canonical source

Ternux ships exactly two colorways, Green (default) and Crimson. The
canonical token set lives in **`tools/ternux_palette.py`**'s `PALETTES`
dict (background, base, surface, surface2, foreground, muted text, accent,
accent-dark, border, selected-foreground). This file exists specifically
because, before it did, the same semantic colors were hand-copied into
multiple independent generators and hand-written style files that happened
to agree with no enforcement — `tests/palette_consistency.py` now checks
every hand-written copy against this one source and fails if any drift.

## Where the palette is necessarily duplicated, and why

`tools/ternux_palette.py` can be imported by **build-time** generators
(`tools/generate_ternux_xfwm.py` for the XFWM window-decoration theme,
wallpaper generators) because those run from a full checkout with `tools/`
present. It **cannot** be imported by code that ships inside the installed
package layout, because that layout is flat
(`$PREFIX/lib/ternux/*.py`, no `tools/` sibling) — `lib/ternux-gui.py` and
`lib/ternux-welcome-gui.py` each therefore keep their own small, literal
`PALETTES` subset inline, consistency enforced by
`tests/palette_consistency.py`'s `check_inline_palettes` rather than by a
shared import. This was the actual bug this session found and fixed:
`lib/ternux-gui.py`'s inline copy existed correctly, but the code never
read the active colorway from it — it was hardcoded to always use
`PALETTES["green"]` regardless of the user's actual theme setting.

## Runtime active-theme detection

There is no ternux-specific config file recording "which colorway is
active" — the source of truth is XFCE's own setting, read via
`xfconf-query -c xsettings -p /Net/ThemeName`. Both
`lib/ternux-welcome-gui.py` and `lib/ternux-gui.py` implement the same
`active_colorway()` function: run that query (bounded 3-second timeout,
tolerate it failing entirely — no XFCE session, `xfconf-query` not
installed, etc.), lowercase the result, and treat anything other than the
literal string `"crimson"` as Green. Green is therefore the universal
fallback, not an arbitrary default — matching `tx theme`'s own default.

## `tx theme` (`lib/theme.sh`)

`tx theme list` / `tx theme set Green|Crimson` is the CLI surface that
actually changes XFCE's `/Net/ThemeName` (and the paired GTK/xfwm4/
terminal theme files) for a given colorway. Everything else in this
document is downstream of what that command sets — the GUI apps and
generators don't choose a colorway, they only *read* whichever one is
currently active.

## What this document does not cover

- Wallpaper selection (`tx wallpaper`) is a related but separate feature —
  it reads the same `tools/ternux_palette.py` palette for wallpaper
  *generation*, but is not itself part of the colorway-detection mechanism
  described here.
- The specific XFWM/GTK CSS token mapping (which semantic color maps to
  which literal XFWM `themerc`/GTK CSS property) is implementation detail
  inside the generators, not repeated here.
