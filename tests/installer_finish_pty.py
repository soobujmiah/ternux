#!/usr/bin/env python3
"""Completion output must leave the dashboard before showing the full recap."""
import fcntl
import os
import pty
import select
import struct
import subprocess
import tempfile
import termios
import time
from pathlib import Path

root = Path(__file__).resolve().parents[1]
script = r'''
. "$1/lib/phases.sh"
tnx_require_termux(){ :; }; tnx_confirm(){ :; }
tnx_install_reset_missing_guest_state(){ :; }; tnx_brand_banner(){ :; }
for phase in preflight packages cli debian root_password user_password startup_password gpu audio_fonts launcher aliases extras phantom verify; do
  eval "tnx_phase_${phase}(){ :; }"
done
tnx_install --distros debian --yes
'''
with tempfile.TemporaryDirectory() as tmp:
    env = dict(os.environ, HOME=tmp, PREFIX=tmp + '/prefix', TERNUX_STATE_DIR=tmp + '/state',
               TERNUX_LOG_DIR=tmp + '/log', TERNUX_UI='dashboard', TERNUX_NO_ANIM='1',
               TERNUX_USER_PASSWORD='test', TERNUX_STARTUP_PASSWORD='test', TERM='xterm-256color')
    env.pop('NO_COLOR', None)
    master, slave = pty.openpty()
    fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack('HHHH', 40, 60, 0, 0))
    proc = subprocess.Popen(['bash', '-c', script, '_', str(root)], stdin=slave, stdout=slave, stderr=slave, env=env)
    os.close(slave)
    output = bytearray()
    deadline = time.monotonic() + 30
    while time.monotonic() < deadline:
        ready, _, _ = select.select([master], [], [], .2)
        if ready:
            try:
                chunk = os.read(master, 65536)
            except OSError:
                break
            if not chunk:
                break
            output.extend(chunk)
        if proc.poll() is not None and not ready:
            break
    if proc.poll() is None:
        proc.kill()
        raise AssertionError('installer fixture timed out')
    assert proc.wait() == 0, output[-3000:]
    os.close(master)
    data = bytes(output)
    assert data.count(b'Next steps') == 1, data[-5000:]
    close = data.rfind(b'\x1b[r\x1b[?25h')
    assert close >= 0, 'dashboard did not restore terminal'
    recap = data[close:]
    assert b'Install Complete' in recap and b'dbroot' in recap and b'tx -h' in recap, recap[-3000:]
    # Command spans, not the surrounding prose, use the dedicated yellow.
    for command in (b'db', b'dbroot', b'tx -h', b'tx status'):
        assert b'\x1b[1;33m' + command + b'\x1b[0m' in recap, (command, recap[-5000:])
    assert b'\x01' not in recap and b'\x02' not in recap
    assert b'Multi-guest installation complete' not in recap
    assert b'Install Complete  ~' not in recap
print('PASS: dashboard restores the terminal before a single unclipped completion recap')
