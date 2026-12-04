#!/usr/bin/env python3
"""Verify narrow workload pages retain complete labels and fit the viewport."""
import os
import re
import subprocess
from pathlib import Path

root = Path(__file__).resolve().parents[1]
script = r'''
. "$1/lib/phases.sh"
_TNX_SELECTED_ITEMS=("${TNX_OPTIONAL_ITEMS[@]}")
_tnx_optional_menu_draw "$2" "$3 $4"
'''
ansi = re.compile(r'\x1b(?:\[[0-?]*[ -/]*[@-~]|[78])')
labels = {20: 'ADT Platform Tools / ADB', 26: 'Stable Diffusion CPU + Vulkan',
          27: 'llama.cpp HTP (experimental)', 43: 'Celestia astronomy simulator'}
for rows, cols in [(15, 32), (16, 32), (24, 44), (30, 100)]:
    for index, expected in labels.items():
        proc = subprocess.run(['bash', '-c', script, '_', str(root), str(index), str(rows), str(cols)],
                              env=dict(os.environ, TERM='dumb', NO_COLOR='1'),
                              text=True, capture_output=True, check=True)
        lines = ansi.sub('', proc.stderr).splitlines()
        assert len(lines) <= rows, (rows, cols, lines)
        assert all(len(line) <= cols - 1 for line in lines), (rows, cols, lines)
        matching = [i for i, line in enumerate(lines) if re.match(r'^> \* %02d ' % (index+1), line)]
        assert len(matching) == 1, lines
        pos = matching[0]
        chunks = [lines[pos][15:].strip()]
        while pos+1 < len(lines) and lines[pos+1].startswith(' ' * 15):
            pos += 1
            chunks.append(lines[pos].strip())
        assert ' '.join(chunks) == expected, (expected, chunks)
        assert '49 selected / 49 available' in '\n'.join(lines)
        assert 'Space/number: toggle' in lines and 'Enter: review | Q: base' in lines
# Every current catalog label must fit the minimum interactive page budget.
all_script = r'''
. "$1/lib/phases.sh"
for label in "${TNX_OPTIONAL_LABELS[@]}"; do
  _tnx_workload_wrap_label "$label" 15
  (( ${#_TNX_WORKLOAD_LINES[@]} <= 3 )) || exit 1
done
'''
subprocess.run(['bash', '-c', all_script, '_', str(root)], check=True)

# Tiny terminals use the scrolling number-list interface instead of a broken UI.
command = f"export TERM=xterm-256color; stty rows 10 cols 24; source '{root}/lib/phases.sh'; tnx_prompt_workloads virgl"
result = subprocess.run(['script', '-qec', f"bash -c {__import__('shlex').quote(command)}", '/dev/null'],
                        input='27\n', text=True, capture_output=True, timeout=20, check=True)
assert result.stdout.rstrip().endswith('stable-diffusion'), result.stdout[-1000:]
assert 'Choose items' in result.stdout
print('PASS: narrow workload labels wrap without overflow; tiny terminal uses scrolling fallback')
