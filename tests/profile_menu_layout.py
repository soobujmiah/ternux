#!/usr/bin/env python3
"""Verify the guest-profile picker wraps complete text within its viewport."""
import os
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = r'''
. "$1/lib/phases.sh"
_TNX_SELECTED_DISTROS=(debian ubuntu kali alpine archlinux fedora opensuse void artix chimera deepin manjaro pardus rockylinux adelie)
_tnx_profile_menu_draw 0 "$2 $3"
'''
ANSI = re.compile(r"\x1b(?:\[[0-?]*[ -/]*[@-~]|[78])")
for rows, cols in [(20, 32), (24, 40), (30, 80)]:
    result = subprocess.run(
        ["bash", "-c", SCRIPT, "_", str(ROOT), str(rows), str(cols)],
        env=dict(os.environ, TERM="dumb", NO_COLOR="1"), text=True,
        capture_output=True, check=True,
    )
    lines = ANSI.sub("", result.stderr).splitlines()
    assert len(lines) <= rows, (rows, cols, lines)
    assert all(len(line) <= cols for line in lines), (rows, cols, lines)
    rendered = "\n".join(lines)
    flattened = " ".join(rendered.split())
    assert "remaining recipes unverified" in flattened
    assert "Selected: debian, ubuntu, kali, alpine," in flattened
    assert "archlinux, fedora, opensuse, void, artix, chimera, deepin, manjaro," in flattened
    assert "pardus, rockylinux, adelie" in flattened
    if cols >= 44:
        assert "UP/DOWN or J/K move | SPACE/number toggle" in flattened
        assert "ENTER continue | Q keeps default" in flattened
    else:
        assert "J/K move | Space toggle" in flattened
        assert "Enter select | Q default" in flattened
    assert "TERNUX DESKTOP PROFILES" in flattened
print("PASS: guest-profile picker wraps full labels, selected summary, and controls without overflow")
