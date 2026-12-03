#!/usr/bin/env python3
"""Completion wordmark is centered, complete and readable at phone widths."""
import os
import subprocess
from pathlib import Path

root = Path(__file__).resolve().parents[1]
script = '. "$1/lib/ui.sh"; tnx_celebrate "$2"'
for width in (24, 38, 39, 48, 66, 67, 80):
    env = dict(os.environ, COLUMNS=str(width), TERM='dumb', NO_COLOR='1')
    out = subprocess.check_output(['bash', '-c', script, '_', str(root), 'success'], env=env, text=True)
    lines = out.splitlines()
    assert all(len(line) <= width for line in lines), (width, lines)
    assert sum('INSTALL COMPLETE' in line for line in lines) == 1
    assert not any('gggggggg' in line for line in lines)
    if width < 39:
        assert any('T E R N U X' in line for line in lines)
    elif width < 67:
        logo = next(i for i, line in enumerate(lines) if '________________  _   ____' in line)
        assert '/_/ /_____/_/ |_/_/ |_/\\____//_/|_|' in lines[logo+4], (width, lines)
    else:
        logo = next(i for i, line in enumerate(lines) if '_|_|_|_|_|' in line)
        assert len(lines[logo:logo+5]) == 5 and all('_|' in line for line in lines[logo:logo+5])
    warning = subprocess.check_output(['bash', '-c', script, '_', str(root), 'warning'], env=env, text=True)
    assert 'BASE DESKTOP READY' in warning and 'INSTALL COMPLETE' not in warning
    assert all(len(line) <= width for line in warning.splitlines())
print('PASS: centered completion wordmarks and warning layouts fit phone widths')
