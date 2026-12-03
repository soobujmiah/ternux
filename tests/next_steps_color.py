#!/usr/bin/env python3
"""Check highlighted command spans survive wrapping and monochrome output."""
import os
import re
import subprocess
from pathlib import Path

root = Path(__file__).resolve().parents[1]
script = r'''
. "$1/lib/ui.sh"
if [ "$2" = color ]; then TNX_CY=$'\033[1;33m'; TNX_CC=$'\033[1;36m'; TNX_C0=$'\033[0m'; fi
begin=$'\001'; end=$'\002'
tnx_next_steps "Start: ${begin}ternux distro shell debian${end}; then continue" "Shortcuts: ${begin}db${end} and ${begin}dbroot${end}"
'''
env = dict(os.environ, TERM='dumb', NO_COLOR='1', COLUMNS='24')
def render(mode):
    return subprocess.check_output(['bash', '-c', script, '_', str(root), mode], env=env, text=True)
ansi = re.compile(r'\x1b\[[0-?]*[ -/]*[@-~]')
colored = render('color')
plain = render('plain')
assert ansi.sub('', colored) == plain
assert '\x01' not in colored and '\x02' not in colored
assert all(len(line) <= 24 for line in plain.splitlines())
assert '\x1b[1;33mdb\x1b[0m' in colored and '\x1b[1;33mdbroot\x1b[0m' in colored
# A command that crosses a wrapped row resumes in the highlight color.
assert re.search(r'\x1b\[1;33mternux\s*\x1b\[0m\n\s+\x1b\[1;33mdistro shell', colored), repr(colored)
assert not ansi.search(plain)
print('PASS: command colours survive wrapping and NO_COLOR output remains clean')
