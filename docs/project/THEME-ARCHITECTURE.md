---
title: "Ternux theme architecture (current)"
description: "The Green colorway system: the canonical palette source, where it's duplicated and why, and how it's applied at runtime."
lang: "en"
---

## Ternux theme architecture (current)

## One colorway, one canonical source

Ternux ships exactly one colorway, Green. (Crimson was removed, owner
decision 2026-12-23: THEME-002.) The canonical token set lives in
**`tools/ternux_palette.py`**'s `PALETTES` dict (background, base, surface,
surface2, foreground, muted text, accent, accent-dark, border,
selected-foreground). This file exists specifically because, before it
did, the same semantic colors were hand-copied into multiple independent
generators and hand-written style files that happened to agree with no
enforcement — `tests/palette_consistency.py` now checks every hand-written
copy against this one source and fails if any drift.

## Where the palette is necessarily duplicated, and why

`tools/ternux_palette.py` can be imported by **build-time** generators
(`tools/generate_ternux_xfwm.py` for the XFWM window-decoration theme,
wallpaper generators) because those run from a full checkout with `tools/`
present. It **cannot** be imported by code that ships inside the installed
package layout, because that layout is flat
(`$PREFIX/lib/ternux/*.py`, no `tools/` sibling) — `lib/ternux-gui.py` and
`lib/ternux-welcome-gui.py` each therefore keep their own small, literal
`PALETTES` subset inline (now just the single `"green"` entry),
consistency enforced by `tests/palette_consistency.py`'s
`check_inline_palettes` rather than by a shared import.

## Runtime theme application

There is no colorway *detection* step anymore — with only one theme,
`active_colorway()` in both `lib/ternux-welcome-gui.py` and
`lib/ternux-gui.py` is a fixed function returning `"green"`. XFCE's own
`xsettings -p /Net/ThemeName` setting still exists and is still what
`tx theme set` writes (so a user's own XFCE config state is consistent),
but neither GUI app queries it anymore since there is nothing else it
could resolve to.

## `tx theme` (`lib/theme.sh`)

`tx theme list` / `tx theme set Green` is the CLI surface that actually
writes XFCE's `/Net/ThemeName` (and the paired GTK/xfwm4/terminal theme
files). Everything else in this document is downstream of what that
command sets — the GUI apps and generators don't choose a colorway, they
render the one that exists.

## What this document does not cover

- Wallpaper selection (`tx wallpaper`) is a related but separate feature —
  it reads the same `tools/ternux_palette.py` palette for wallpaper
  *generation*, but is not itself part of the theme-application mechanism
  described here.
- The specific XFWM/GTK CSS token mapping (which semantic color maps to
  which literal XFWM `themerc`/GTK CSS property) is implementation detail
  inside the generators, not repeated here.
