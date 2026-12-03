#!/usr/bin/env python3
"""Exercise the generated guest launcher's X11 wait without Android hardware."""
import os
import subprocess
import tempfile
from pathlib import Path

root = Path(__file__).resolve().parents[1]
source = (root / 'lib/phases.sh').read_text()
start = source.index('  # A socket or cursor alone does not prove')
end = source.index('  echo "[TIMING] X11 ready after ${SECONDS}s"', start)
end = source.index('\n', end) + 1
block = source[start:end]
fixture = r'''
set -u
DISPLAY=:1
attempt=0
timeout() {
  [ "$1" = 3s ] && [ "$2" = xdpyinfo ] && [ "$3" = -display ] && [ "$4" = :1 ] || exit 97
  attempt=$((attempt+1)); printf '%s\n' "$attempt" > "$COUNT_FILE"
  [ "$MODE" = success ] && [ "$attempt" -ge 3 ]
}
sleep() { [ "$1" = 2 ] || exit 98; }
''' + block + '\nprintf "XFCE-WOULD-START\\n"\n'
with tempfile.TemporaryDirectory() as tmp:
    for mode, expected_rc, expected_count in [('success', 0, '3'), ('failure', 1, '12')]:
        count = Path(tmp) / mode
        proc = subprocess.run(['bash', '-c', fixture], env=dict(os.environ, MODE=mode, COUNT_FILE=str(count)),
                              text=True, capture_output=True, timeout=10)
        assert proc.returncode == expected_rc, (mode, proc.returncode, proc.stdout, proc.stderr)
        assert count.read_text().strip() == expected_count
        if mode == 'failure':
            assert 'Guest X11 query failed or timed out after 12 attempts' in proc.stderr
            assert 'XFCE-WOULD-START' not in proc.stdout
        else:
            assert '[TIMING] X11 ready' in proc.stdout and 'XFCE-WOULD-START' in proc.stdout
print('PASS: guest X11 readiness probes retry, time out and report failure before XFCE')
