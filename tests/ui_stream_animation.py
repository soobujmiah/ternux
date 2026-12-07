#!/usr/bin/env python3
"""Animated header continues to repaint under a steady stream of output."""
import os
import subprocess
from pathlib import Path

root = Path(__file__).resolve().parents[1]
script = r'''
. "$1/lib/ui.sh"
_TNX_FRAME_MODE=dashboard; _TNX_FRAME_TICK=0; _TNX_ANIM="$2"; _TNX_LY_DEV_ON=0
_TNX_READ_TIMEOUT=0.12; _TNX_ANIM_MS=180; _TNX_RESIZE_MS=999999
_tnx_frame_layout() { :; }; _tnx_stream_commit() { :; }; _tnx_flush_skipped() { :; }
_tnx_frame_paint_header() { printf 'tick\n' >&2; }
_tnx_frame_paint_progress() { :; }; _tnx_frame_paint_footer() { :; }; _tnx_frame_subtask_poll() { :; }
for ((i=0; i<50; i++)); do echo line; sleep .025; done | tnx_frame_stream
'''
for animated in ('1', '0'):
    result = subprocess.run(['bash', '-c', script, '_', str(root), animated],
                            env=dict(os.environ, TERM='xterm-256color'), capture_output=True, text=True, timeout=15, check=True)
    ticks = result.stderr.splitlines().count('tick')
    assert ticks >= 3 if animated == '1' else ticks == 0, (animated, ticks, result.stderr)
print('PASS: colour refresh continues during output and stops when animation is disabled')
