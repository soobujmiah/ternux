#!/usr/bin/env python3
"""Exercise drawing-mode arguments for both managed X11 startup routes."""
from pathlib import Path
import os
import subprocess

root = Path(__file__).resolve().parents[1]
source = (root / 'lib/phases.sh').read_text()
start = source.index('case "${TERNUX_X11_DRAWING:-auto}" in')
end = source.index('echo "Termux:X11 drawing mode:', start)
selector = source[start:end]
commands = [line.strip().removesuffix(' &') for line in source[end:].splitlines()
            if line.strip().startswith('termux-x11 "$TNX_DISPLAY"')][:2]
assert len(commands) == 2
for value, expected in ((None, []), ('auto', []), ('legacy', ['-legacy-drawing'])):
    for cmd in commands:
        env = os.environ.copy()
        env.pop('TERNUX_X11_DRAWING', None)
        if value is not None:
            env['TERNUX_X11_DRAWING'] = value
        script = 'TNX_DISPLAY=:1; TNX_TAG=ternux-debian\ntermux-x11() { printf "<%s>\\n" "$@"; }\n' + selector + cmd
        result = subprocess.run(['bash', '-c', script], env=env, text=True, capture_output=True, check=True)
        args = [x[1:-1] for x in result.stdout.splitlines()]
        assert args[0] == ':1' and args[-1] == '-ac'
        assert ('-legacy-drawing' in args) == bool(expected), (value, args)
invalid = subprocess.run(['bash', '-c', selector], env={**os.environ, 'TERNUX_X11_DRAWING': 'bad'}, text=True, capture_output=True)
assert invalid.returncode != 0 and 'auto or legacy' in invalid.stdout
print('PASS: tagged and shared routes use automatic drawing or explicit legacy mode')
