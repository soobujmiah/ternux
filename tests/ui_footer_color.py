#!/usr/bin/env python3
"""Footer URL shares the fixed wordmark's palette and animation contract."""
import os
import re
import subprocess
from pathlib import Path

root = Path(__file__).resolve().parents[1]
script = r'''
. "$1/lib/ui.sh"
_TNX_FRAME_COLS="$2"; _TNX_FRAME_ROWS=34; _TNX_LY_FOOTER=33
_TNX_FRAME_STORAGE=60; _TNX_FRAME_T0=0; _TNX_ANIM="$3"
if [ "$4" = color ]; then TNX_C0=$'\e[0m'; TNX_CG=$'\e[32m'; TNX_CC=$'\e[36m'; TNX_CD=$'\e[2m'; fi
_tnx_brand_color "$5"; printf 'BRAND:%sX\n' "$_TNX_LOGO_COLOR"
_tnx_frame_box_row() { printf 'FOOTER:%s\n' "$2"; }
_tnx_frame_paint_footer "$5"
'''
ansi = re.compile(r'\x1b\[[0-?]*[ -/]*[@-~]')
def render(width, anim, color, tick, term='xterm-256color', colorterm='truecolor'):
    env = {**os.environ, 'TERM': term, 'COLORTERM': colorterm, 'NO_COLOR': '1'}
    out = subprocess.check_output(['bash', '-c', script, '_', str(root), str(width), str(anim), color, str(tick)], env=env, text=True)
    brand, footer = out.splitlines()
    return brand[len('BRAND:'):-1], footer[len('FOOTER:'):]

for width in (25, 35, 60):
    a, footer_a = render(width, 1, 'color', 0)
    b, footer_b = render(width, 1, 'color', 1)
    assert a and b and a != b and a in footer_a and b in footer_b
    assert 'soobujmiah.github.io' in ansi.sub('', footer_a)
    assert ansi.sub('', footer_a).index('soobujmiah.github.io') == ansi.sub('', footer_b).index('soobujmiah.github.io')
    frozen_a, off_a = render(width, 0, 'color', 0)
    frozen_b, off_b = render(width, 0, 'color', 55)
    assert frozen_a == frozen_b and frozen_a in off_a and frozen_b in off_b
    _, plain = render(width, 1, 'plain', 1)
    assert '\x1b[' not in plain
for tick in (0, 1, 8):
    brand, footer = render(60, 1, 'color', tick, colorterm='')
    assert brand.startswith('\x1b[38;5;') and brand in footer
print('PASS: footer link follows stationary logo colours, no-anim and NO_COLOR')
