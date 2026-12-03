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
    match = re.search(r"\|([#-]{58})\|", ansi.sub("", out))
    assert match, out
    return match.group(1)

assert bar(1, 0).count("#") == 0
assert bar(14, 0).count("#") == 13 * 58 // 14
assert bar(14, 1).count("#") == 58
assert bar(99, 1).count("#") == 58

logo_script = r'''
. "$1/lib/ui.sh"
_TNX_FRAME_COLS=60; _TNX_FRAME_X=2; _TNX_LY_LOGO_ROWS=4
TNX_CC=A; TNX_CG=B; TNX_CB=C; TNX_CM=D; TNX_C0=Z
_TNX_ANIM="$3"
_tnx_frame_paint_logo "$2"
'''
def logo(tick, anim):
    return subprocess.check_output(["bash", "-c", logo_script, "_", str(root), str(tick), str(anim)])
assert logo(0, 1) != logo(1, 1), "animation must change the color wave"
assert logo(0, 0) == logo(1, 0), "no-anim must freeze the color wave"
print("PASS: completed-phase bar is bounded and neon color wave respects no-anim")
