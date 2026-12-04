#!/usr/bin/env python3
"""Check completed-phase progress and animation's no-anim contract."""
import os
import re
import subprocess
from pathlib import Path

root = Path(__file__).resolve().parents[1]
script = r'''
. "$1/lib/ui.sh"
_TNX_FRAME_COLS=60; _TNX_FRAME_X=2; _TNX_LY_PROG=2; _TNX_LY_BAR=3; _TNX_LY_TASK=4
_TNX_FRAME_TOTAL=14; _TNX_FRAME_CUR="$2"; _TNX_FRAME_FINISHED="$3"
_TNX_FRAME_TITLE=testing
_tnx_frame_paint_progress
'''
ansi = re.compile(r"\x1b(?:\[[0-?]*[ -/]*[@-~]|[78])")
def bar(current, finished):
    env = dict(os.environ, NO_COLOR="1")
    out = subprocess.check_output(["bash", "-c", script, "_", str(root), str(current), str(finished)], env=env, text=True)
    match = re.search(r"\|([=.]{58})\|", ansi.sub("", out))
    assert match, out
    return match.group(1)

assert bar(1, 0).count("=") == 0
assert bar(14, 0).count("=") == 13 * 58 // 14
assert bar(14, 1).count("=") == 58
assert bar(99, 1).count("=") == 58


# Total color must follow completed phases, independently of the logo animation.
progress_color_script = script.replace('_tnx_frame_paint_progress', 'TNX_C0=X; _tnx_frame_paint_progress')
def progress_rgb(current, finished):
    env = dict(os.environ, TERM="xterm-256color", COLORTERM="truecolor")
    out = subprocess.check_output(["bash", "-c", progress_color_script, "_", str(root), str(current), str(finished)], env=env, text=True)
    match = re.search(r"\x1b\[38;2;(\d+);(\d+);55m", out)
    assert match, out
    return tuple(map(int, match.groups()))
early = progress_rgb(1, 0)
late = progress_rgb(14, 1)
assert early[0] > early[1] and late[1] > late[0]

logo_script = r'''
. "$1/lib/ui.sh"
_TNX_FRAME_COLS=60; _TNX_FRAME_X=2; _TNX_LY_LOGO_ROWS=5
TNX_CC=A; TNX_CG=B; TNX_CB=C; TNX_CM=D; TNX_C0=Z
_TNX_ANIM="$3"
_tnx_frame_paint_logo "$2"
'''
def logo(tick, anim):
    return subprocess.check_output(["bash", "-c", logo_script, "_", str(root), str(tick), str(anim)], env=dict(os.environ, TERM="xterm-256color"))
assert logo(0, 1) != logo(1, 1), "animation must change the color wave"
assert logo(0, 0) == logo(1, 0), "no-anim must freeze the color wave"

# The complete wordmark stays still while its colour cycles.
plain = ansi.sub("", logo(0, 1).decode())
assert "________________" in plain and "/_____" in plain and "-------------------------------------" not in plain
assert ansi.sub("", logo(0, 1).decode()) == ansi.sub("", logo(1, 1).decode()), "animation must not move the wordmark"
plain_script = r'''
. "$1/lib/ui.sh"
_TNX_FRAME_COLS=44; _TNX_FRAME_X=2; _TNX_LY_LOGO_ROWS=5
_TNX_ANIM=1; _tnx_frame_paint_logo 3
'''
plain_output = subprocess.check_output(["bash", "-c", plain_script, "_", str(root)],
                                       env=dict(os.environ, TERM="xterm-256color", NO_COLOR="1"))
assert b"\x1b[38;5;" not in plain_output, "NO_COLOR must not emit palette escapes"
# True-colour terminals interpolate between nearby RGB values.
def truecolor(tick):
    env = dict(os.environ, TERM="xterm-256color", COLORTERM="truecolor")
    return subprocess.check_output(["bash", "-c", logo_script, "_", str(root), str(tick), "1"], env=env, text=True)
rgb0 = re.search(r"\x1b\[38;2;(\d+);(\d+);(\d+)m", truecolor(0))
rgb1 = re.search(r"\x1b\[38;2;(\d+);(\d+);(\d+)m", truecolor(1))
assert rgb0 and rgb1 and rgb0.groups() != rgb1.groups()
assert max(abs(int(a)-int(b)) for a,b in zip(rgb0.groups(),rgb1.groups())) <= 12
print("PASS: stationary FIGlet, smooth colour animation and completed-phase bar")
