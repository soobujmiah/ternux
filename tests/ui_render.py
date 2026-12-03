#!/usr/bin/env python3
"""
ternux — installer UI render test.

Runs the installer frame inside a real pseudo-terminal, replays every byte it
writes through a small VT100 emulator, and asserts the invariants that keep the
dashboard readable on an Android terminal:

  * the frame borders stay intact (no row overflows the terminal width and no
    log line overwrites a border);
  * the screen is cleared only when it should be (open, resize, close) instead
    of on a timer, which is what makes a log impossible to read;
  * carriage-return progress output (apt/dpkg/curl) collapses onto one row
    instead of flooding the log window;
  * a terminal resize re-fits the frame exactly once;
  * every produced line still reaches the log file.

Usage:
    python3 tests/ui_render.py             # test the working tree, print TAP
    python3 tests/ui_render.py --dump      # also print the final screen
    python3 tests/ui_render.py --lib DIR   # test an alternative lib/ directory
"""

from __future__ import annotations

import argparse
import fcntl
import os
import pty
import re
import select
import shutil
import struct
import subprocess
import sys
import tempfile
import termios
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


# ---------------------------------------------------------------------------
# Minimal VT100 screen
# ---------------------------------------------------------------------------
class Screen:
    def __init__(self, rows: int, cols: int) -> None:
        self.rows = rows
        self.cols = cols
        self.buf = [[" "] * cols for _ in range(rows)]
        self.attr = [[""] * cols for _ in range(rows)]
        self.sgr = ""
        self.r = 0
        self.c = 0
        self.top = 0
        self.bot = rows - 1
        self.saved = (0, 0)
        self.pending_wrap = False
        self.clears = 0          # full-screen erases (CSI 2 J)
        self.region_sets = 0     # DECSTBM with parameters
        self.printed = 0
        self.snapshots: list[tuple[float, str]] = []

    # -- helpers ------------------------------------------------------------
    def resize(self, rows: int, cols: int) -> None:
        self.rows, self.cols = rows, cols
        self.buf = [[" "] * cols for _ in range(rows)]
        self.attr = [[""] * cols for _ in range(rows)]
        self.r = self.c = 0
        self.top, self.bot = 0, rows - 1

    def line(self, r: int) -> str:
        return "".join(self.buf[r]).rstrip()

    def text(self) -> str:
        return "\n".join(self.line(r) for r in range(self.rows))

    def scroll_up(self) -> None:
        del self.buf[self.top]
        self.buf.insert(self.bot, [" "] * self.cols)
        del self.attr[self.top]
        self.attr.insert(self.bot, [""] * self.cols)

    def lf(self) -> None:
        if self.r == self.bot:
            self.scroll_up()
        elif self.r < self.rows - 1:
            self.r += 1

    def put(self, ch: str) -> None:
        if self.pending_wrap:
            self.c = 0
            self.lf()
            self.pending_wrap = False
        if 0 <= self.r < self.rows and 0 <= self.c < self.cols:
            self.buf[self.r][self.c] = ch
            self.attr[self.r][self.c] = self.sgr
            self.printed += 1
        if self.c >= self.cols - 1:
            self.pending_wrap = True
        else:
            self.c += 1

    def html(self, title: str) -> str:
        """Render the current screen as a standalone HTML terminal mock."""
        palette = {
            "1;30": "#6b7280", "1;31": "#ff6b6b", "1;32": "#7ee787",
            "1;33": "#f2cc60", "1;34": "#79c0ff", "1;35": "#d2a8ff",
            "1;36": "#56d4dd", "1;37": "#f0f6fc", "2": "#8b949e",
        }
        out = []
        for r in range(self.rows):
            row = self.line(r)
            if not row and r > 0 and not any(self.line(x) for x in range(r, self.rows)):
                break
            parts = []
            run, run_attr = "", None
            for c in range(len(row)):
                a = self.attr[r][c]
                if a != run_attr:
                    if run:
                        parts.append((run_attr, run))
                    run, run_attr = "", a
                run += self.buf[r][c]
            if run:
                parts.append((run_attr, run))
            line_html = ""
            for attr, txt in parts:
                esc = txt.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
                colour = palette.get(attr or "")
                bold = ";font-weight:600" if (attr or "").startswith("1;") else ""
                line_html += f'<span style="color:{colour}{bold}">{esc}</span>' if colour else esc
            out.append(line_html or "&nbsp;")
        body = "\n".join(out)
        return (
            "<div style=\"background:#0d1117;color:#c9d1d9;padding:18px;"
            "font:13px/1.35 ui-monospace,SFMono-Regular,Menlo,Consolas,monospace;"
            "white-space:pre;overflow:auto;border-radius:10px\">"
            f"{body}</div>"
        )

    # -- parser -------------------------------------------------------------
    CSI = re.compile(r"\[([0-9;?]*)([ -/]*)([@-~])")

    def feed(self, data: str) -> None:
        i = 0
        n = len(data)
        while i < n:
            ch = data[i]
            if ch == "\x1b":
                if i + 1 >= n:
                    return
                nxt = data[i + 1]
                if nxt == "7":
                    self.saved = (self.r, self.c)
                    i += 2
                    continue
                if nxt == "8":
                    self.r, self.c = self.saved
                    self.pending_wrap = False
                    i += 2
                    continue
                m = self.CSI.match(data, i + 1)
                if not m:
                    i += 2
                    continue
                params, _inter, final = m.groups()
                i = m.end()
                self.csi(params, final)
                continue
            if ch == "\r":
                self.c = 0
                self.pending_wrap = False
            elif ch == "\n":
                self.lf()
                self.pending_wrap = False
            elif ch == "\b":
                self.c = max(0, self.c - 1)
            elif ch == "\a":
                pass
            elif ch == "\t":
                self.c = min(self.cols - 1, (self.c // 8 + 1) * 8)
            elif ch >= " ":
                self.put(ch)
            i += 1

    def csi(self, params: str, final: str) -> None:
        priv = params.startswith("?")
        raw = params[1:] if priv else params
        nums = [int(p) if p else 0 for p in raw.split(";")] if raw else []

        def arg(idx: int, default: int = 0) -> int:
            return nums[idx] if idx < len(nums) and nums[idx] else default

        if priv:
            return  # ?25l / ?25h etc.
        if final == "m":
            self.sgr = "" if not raw or raw == "0" else raw
            return
        if final in "Hf":
            self.r = min(self.rows - 1, max(0, arg(0, 1) - 1))
            self.c = min(self.cols - 1, max(0, arg(1, 1) - 1))
            self.pending_wrap = False
        elif final == "J":
            mode = arg(0, 0) if nums else 0
            if mode == 2:
                self.clears += 1
                self.buf = [[" "] * self.cols for _ in range(self.rows)]
                self.attr = [[""] * self.cols for _ in range(self.rows)]
            elif mode == 0:
                for c in range(self.c, self.cols):
                    self.buf[self.r][c] = " "
                for r in range(self.r + 1, self.rows):
                    self.buf[r] = [" "] * self.cols
        elif final == "K":
            mode = arg(0, 0) if nums else 0
            if mode == 0:
                for c in range(self.c, self.cols):
                    self.buf[self.r][c] = " "
            elif mode == 1:
                for c in range(0, self.c + 1):
                    self.buf[self.r][c] = " "
            else:
                self.buf[self.r] = [" "] * self.cols
        elif final == "r":
            if nums:
                self.region_sets += 1
                self.top = max(0, arg(0, 1) - 1)
                self.bot = min(self.rows - 1, arg(1, self.rows) - 1)
            else:
                self.top, self.bot = 0, self.rows - 1
            self.r, self.c = self.top, 0
        elif final == "A":
            self.r = max(self.top, self.r - arg(0, 1))
        elif final == "B":
            self.r = min(self.bot, self.r + arg(0, 1))
        elif final == "C":
            self.c = min(self.cols - 1, self.c + arg(0, 1))
        elif final == "D":
            self.c = max(0, self.c - arg(0, 1))


# ---------------------------------------------------------------------------
# Scenario
# ---------------------------------------------------------------------------
SCRIPT = r"""
set -u
. "$LIBDIR/ui.sh"

feed_phase_one() {
  echo "[TASK] Refreshing Termux package index"
  echo "WARNING: apt does not have a stable CLI interface. Use with caution in scripts."
  echo "Reading package lists..."
  echo "pulseaudio is already the newest version (17.0-5)."
  echo "Hit:1 https://packages.termux.dev/apt/termux-main stable InRelease"
  echo "Get:2 https://packages.termux.dev/apt/termux-x11 x11 InRelease [8,000 B]"
  # Simulate the snapshot lib/core.sh's tnx_progress_emit writes while an
  # apt install's status-fd reports a package's progress, to exercise the
  # dashboard's subtask row without needing a real apt-get.
  printf 'curl\n73\nInstalling curl\n' > "$TERNUX_LOG_DIR/progress.subtask"
  sleep 0.3
  # Carriage-return download progress: one row, updated in place.
  for p in 4 11 19 28 37 46 55 63 72 81 90 97; do
    printf '\rProgress: [%3d%%] downloading base packages...' "$p"
    sleep 0.06
  done
  printf '\rProgress: [100%%] downloading base packages... done\n'
  echo "[ OK ] Package index refreshed"
}

feed_phase_two() {
  echo "[TASK] Unpacking Debian rootfs"
  # A burst: 240 lines as fast as the shell can emit them.
  i=0
  while [ "$i" -lt 240 ]; do
    printf 'Unpacking component-%03d (1.2 MB) into ./usr/share/component-%03d\n' "$i" "$i"
    i=$((i + 1))
  done
  echo "W: Some index files failed to download"
  sleep 0.5
  echo "[ OK ] Rootfs unpacked"
}

feed_phase_three() {
  echo "[TASK] Configuring the graphics stack"
  sleep 0.9
  echo "E: mesa-vulkan-icd-wrapper has no installation candidate"
  echo "[FAIL] GPU driver setup (status 100)"
}

tnx_frame_open 3 zink ternux base "Debian + Xfce"
tnx_frame_phase 1 3 "Base packages (X11, PulseAudio, PRoot)"
feed_phase_one 2>&1 | tnx_frame_stream
tnx_frame_phase 2 3 "Debian container + Xfce4"
feed_phase_two 2>&1 | tnx_frame_stream
tnx_frame_phase 3 3 "GPU driver setup"
feed_phase_three 2>&1 | tnx_frame_stream
tnx_frame_close failed 3 "GPU driver setup"
"""


def run(libdir: str, rows: int, cols: int, resize_to=None, resize_schedule=None):
    """Run the scenario in a PTY; return (Screen, log_text, raw_bytes).

    resize_to: single (rows, cols) applied once at t=1.6s (back-compat).
    resize_schedule: list of (delay_seconds, rows, cols) applied in order,
    each relative to process start — use this for more than one resize
    (rapid-fire drags, keyboard open/close, orientation flips).
    """
    tmp = tempfile.mkdtemp(prefix="ternux-ui-")
    env = dict(os.environ)
    env.update(
        {
            "LIBDIR": libdir,
            "HOME": os.path.join(tmp, "home"),
            "TERNUX_STATE_DIR": os.path.join(tmp, "state"),
            "TERNUX_LOG_DIR": os.path.join(tmp, "log"),
            "TERM": "xterm-256color",
            "LANG": "en_US.UTF-8",
        }
    )
    for stale in ("COLUMNS", "LINES", "NO_COLOR"):
        # This test verifies the interactive colored dashboard; do not inherit
        # the caller's global color opt-out into the isolated PTY fixture.
        env.pop(stale, None)
    os.makedirs(env["HOME"], exist_ok=True)

    def child_setup() -> None:
        # Give the child a controlling terminal, exactly like Termux does, so
        # /dev/tty and SIGWINCH behave the way they do on a real device.
        os.setsid()
        fcntl.ioctl(0, termios.TIOCSCTTY, 0)

    master, slave = pty.openpty()
    fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", rows, cols, 0, 0))
    proc = subprocess.Popen(
        ["bash", "-c", SCRIPT],
        stdin=slave,
        stdout=slave,
        stderr=slave,
        env=env,
        close_fds=True,
        preexec_fn=child_setup,
    )
    os.close(slave)

    schedule = list(resize_schedule) if resize_schedule else []
    if resize_to and not schedule:
        schedule = [(1.6, resize_to[0], resize_to[1])]
    schedule.sort(key=lambda item: item[0])
    fired = 0

    screen = Screen(rows, cols)
    chunks: list[str] = []
    snaps: list[tuple[float, str]] = []
    started = time.time()
    while True:
        r, _, _ = select.select([master], [], [], 0.2)
        if r:
            try:
                data = os.read(master, 65536)
            except OSError:
                break
            if not data:
                break
            text = data.decode("utf-8", "replace")
            chunks.append(text)
            screen.feed(text)
            snaps.append((time.time() - started, screen.text(), screen.html("live")))
        elapsed = time.time() - started
        while fired < len(schedule) and elapsed > schedule[fired][0]:
            _delay, nrows, ncols = schedule[fired]
            fcntl.ioctl(master, termios.TIOCSWINSZ, struct.pack("HHHH", nrows, ncols, 0, 0))
            screen.resize(nrows, ncols)
            os.killpg(os.getpgid(proc.pid), 28)  # SIGWINCH
            fired += 1
        if proc.poll() is not None and not r:
            break
        if time.time() - started > 60:
            break
    try:
        os.close(master)
    except OSError:
        pass
    proc.wait(timeout=10)

    logfile = os.path.join(env["TERNUX_LOG_DIR"], "ternux.log")
    log = open(logfile, encoding="utf-8", errors="replace").read() if os.path.exists(logfile) else ""
    shutil.rmtree(tmp, ignore_errors=True)
    screen.snapshots = snaps
    return screen, log, "".join(chunks)


# ---------------------------------------------------------------------------
# Assertions
# ---------------------------------------------------------------------------
class Tap:
    def __init__(self) -> None:
        self.n = 0
        self.bad = 0

    def check(self, cond: bool, name: str, detail: str = "") -> None:
        self.n += 1
        if cond:
            print(f"ok {self.n} - {name}")
        else:
            self.bad += 1
            print(f"not ok {self.n} - {name}")
            if detail:
                for ln in detail.splitlines():
                    print(f"#   {ln}")

    def done(self) -> int:
        print(f"1..{self.n}")
        print(f"# pass {self.n - self.bad}")
        print(f"# fail {self.bad}")
        return 1 if self.bad else 0


def pre_close_snapshot(screen: Screen, after_time: float) -> str | None:
    """Last rendered snapshot at/after `after_time`, before `tnx_frame_close`
    runs its own independent re-measure-and-redraw (marked by "Stopped at
    phase", text only tnx_frame_close prints). Used to assert that a resize
    was actually honored live, mid-stream — not merely papered over by the
    close-time redraw, which would fit correctly even if live SIGWINCH
    handling were broken.
    """
    chosen = None
    for t, text, _html in screen.snapshots:
        if "Stopped at phase" in text:
            break
        if t >= after_time:
            chosen = text
    return chosen


def assert_live_refit(tap: Tap, screen: Screen, label: str, after_time: float, expect_width: int) -> None:
    snap = pre_close_snapshot(screen, after_time)
    tap.check(snap is not None, f"{label}: a pre-close snapshot exists after the resize", "")
    if snap is None:
        return
    lines = snap.split("\n")
    rule_rows = [i for i, ln in enumerate(lines)
                 if ln.strip().startswith("+") and ln.strip().endswith("+") and len(ln.strip()) > 8]
    tap.check(bool(rule_rows), f"{label}: pre-close snapshot has a frame rule", snap)
    if not rule_rows:
        return
    widths = {len(lines[i]) for i in rule_rows}
    tap.check(
        widths == {expect_width},
        f"{label}: the live stream refits to width {expect_width} before close, not just at close",
        f"widths {sorted(widths)} in:\n{snap}",
    )
    left = len(lines[rule_rows[0]]) - len(lines[rule_rows[0]].lstrip())
    right = left + len(lines[rule_rows[0]].strip()) - 1
    bad = []
    for i in range(rule_rows[0], rule_rows[-1] + 1):
        ln = lines[i]
        if not ln:
            continue
        if right >= len(ln) or ln[left] not in "+|" or ln[right] not in "+|":
            bad.append(f"row {i}: border broken {ln!r}")
    tap.check(not bad, f"{label}: pre-close snapshot keeps its borders intact", "\n".join(bad))


def frame_columns(screen: Screen):
    """Return (left, right) border columns of the drawn frame, or None.

    The frame is inset by a gutter column on each side, so the rule does not
    start at column 0.
    """
    for r in range(screen.rows):
        row = screen.line(r)
        rule = row.strip()
        if rule.startswith("+") and rule.endswith("+") and len(rule) > 8:
            left = len(row) - len(row.lstrip())
            return left, left + len(rule) - 1
    return None


def analyse(tap: Tap, screen: Screen, log: str, raw: str, label: str, expect_clears: int,
            expect_width: int | None = None, has_task_row: bool = True) -> None:
    cols = frame_columns(screen)
    tap.check(cols is not None, f"{label}: frame has a top rule", screen.text())
    visible = screen.text()
    branded_frame = any(
        ("TERNUX" in snapshot or "________________" in snapshot) and "INSTALLING  Debian + Xfce" in snapshot
        for _elapsed, snapshot, _html in screen.snapshots
    )
    tap.check(
        branded_frame,
        f"{label}: redesigned header names Ternux and the selected guest",
        visible,
    )
    tap.check(
        any("Debian" in snapshot for _elapsed, snapshot, _html in screen.snapshots),
        f"{label}: selected guest is visible during installation",
    )
    if cols:
        left, right = cols
        rule_rows = [r for r in range(screen.rows) if screen.line(r).lstrip().startswith("+")]
        bottom = max(rule_rows, default=screen.rows - 1)
        top_rule = min(rule_rows, default=0)
        tap.check(
            left >= 1 and right <= screen.cols - 2,
            f"{label}: the frame keeps a gutter column on both sides",
            f"left={left} right={right} cols={screen.cols}",
        )
        bad_rows = []
        for r in range(top_rule, bottom + 1):
            row = screen.line(r)
            if not row:
                continue
            if len(row) > screen.cols:
                bad_rows.append(f"row {r + 1} overflows: {len(row)} > {screen.cols}")
                continue
            first = screen.buf[r][left]
            last = screen.buf[r][right]
            if first not in "+|" or last not in "+|":
                bad_rows.append(f"row {r + 1} border broken: {row!r}")
        tap.check(not bad_rows, f"{label}: every framed row keeps its borders", "\n".join(bad_rows))

    if expect_width is not None:
        widths = {len(screen.line(r)) for r in range(screen.rows)
                  if screen.line(r).lstrip().startswith("+")}
        tap.check(
            widths == {expect_width},
            f"{label}: the frame is redrawn at the current terminal width",
            f"rule widths {sorted(widths)}, expected {expect_width}",
        )
    tap.check(
        screen.clears <= expect_clears,
        f"{label}: full-screen repaints stay bounded ({screen.clears} <= {expect_clears})",
        f"observed {screen.clears} screen clears",
    )
    tap.check(
        "Unpacking component-239" in log,
        f"{label}: the complete stream reaches the log file",
    )
    tap.check(
        "downloading base packages" in log,
        f"{label}: progress output is recorded once the line completes",
    )
    tap.check(
        "WARNING: apt does not have a stable CLI interface" in log
        and "WARNING: apt does not have a stable CLI interface" not in raw
        and "pulseaudio is already the newest version" in log
        and "pulseaudio is already the newest version" not in raw,
        f"{label}: routine APT chatter stays in the full log without crowding the dashboard",
    )
    progress_rows = sum(1 for r in range(screen.rows) if "downloading base packages" in screen.line(r))
    tap.check(
        progress_rows <= 1,
        f"{label}: carriage-return progress never floods the window",
        f"{progress_rows} rows still show the progress line",
    )
    # Narrow/short terminals fold the phase title into the single progress
    # row (no dedicated task row, same budget constraint as before this
    # change) and never show subtask text — expected, not a regression.
    if has_task_row:
        subtask_seen = any(
            "curl" in snapshot and "73%" in snapshot
            for _elapsed, snapshot, _html in screen.snapshots
        )
        tap.check(
            subtask_seen,
            f"{label}: a live apt subtask (package + percent) appears in the dashboard",
            visible,
        )
    subtask_lingers = any(
        "Debian container + Xfce4" in snapshot and "curl" in snapshot
        for _elapsed, snapshot, _html in screen.snapshots
    )
    tap.check(
        not subtask_lingers,
        f"{label}: the finished phase's subtask never bleeds into the next phase's row",
    )


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--lib", default=os.path.join(ROOT, "lib"))
    ap.add_argument("--dump", action="store_true")
    ap.add_argument("--html", metavar="FILE", help="write an HTML mock of the rendered screens")
    args = ap.parse_args()

    tap = Tap()

    # 1. Phone-sized portrait terminal.
    screen, log, raw = run(args.lib, 34, 58)
    analyse(tap, screen, log, raw, "portrait 58x34", expect_clears=3, expect_width=57)
    tap.check(
        any("[FAIL] " in screen.line(r) or "Stopped at phase" in screen.line(r) for r in range(screen.rows)),
        "portrait 58x34: the failure is visible after close",
        screen.text(),
    )
    if args.dump:
        mid = min(screen.snapshots, key=lambda s: abs(s[0] - 1.0), default=None)
        if mid:
            print(f"\n--- screen during phase 1, t={mid[0]:.2f}s (58x34) ---")
            print(mid[1])
            print("--- end ---")
        print("\n--- final screen (58x34) ---")
        print(screen.text())
        print("--- end ---\n")

    logo = [r"  ________________  _   ____  ___  __",
            r" /_  __/ ____/ __ \/ | / / / / / |/ /",
            r"  / / / __/ / /_/ /  |/ / / / /|   /",
            r" / / / /___/ _, _/ /|  / /_/ //   |",
            r"/_/ /_____/_/ |_/_/ |_/\____//_/|_|"]
    tap.check(
        any(all(line in snap for line in logo) and "~ Workstation In Your Pocket ~" in snap
            and ".-------------------------------------." not in snap
            for _t, snap, _h in screen.snapshots),
        "tall phone: complete unboxed FIGlet and tagline are visible",
        screen.text(),
    )
    positions = {line.index("________________")
                 for _t, snap, _h in screen.snapshots for line in snap.splitlines()
                 if "________________  _   ____  ___  __" in line}
    tap.check(len(positions) >= 2, "tall phone: FIGlet slides horizontally during the install", str(positions))
    badge_min, _log, _raw = run(args.lib, 34, 46)
    tap.check(
        any(all(line in snap for line in logo) for _t, snap, _h in badge_min.snapshots),
        "46-column tall phone: all FIGlet rows fit",
        badge_min.text(),
    )

    # 2. Standard phone terminal keeps the compact guest header and device panel.
    screen2, log2, raw2 = run(args.lib, 24, 80)
    analyse(tap, screen2, log2, raw2, "phone 80x24", expect_clears=3)
    compact_device = any(
        "TERNUX" in snapshot and "INSTALLING  Debian" in snapshot and "Device" in snapshot and "Graphics" in snapshot
        for _elapsed, snapshot, _html in screen2.snapshots
    )
    tap.check(compact_device, "phone 80x24: branded guest header and device details are visible", screen2.text())

    # 3. Compact portrait still shows hardware and backend status.
    screen3, log3, raw3 = run(args.lib, 18, 41)
    analyse(tap, screen3, log3, raw3, "compact phone 41x18", expect_clears=3, has_task_row=False)
    compact_visible = any("Device" in snapshot and "Graphics" in snapshot for _elapsed, snapshot, _html in screen3.snapshots)
    tap.check(compact_visible, "compact phone 41x18: device and graphics remain visible", screen3.text())

    # 4. Small landscape terminal that still fits a dashboard.
    screen4, log4, _ = run(args.lib, 16, 92)
    analyse(tap, screen4, log4, "", "landscape 92x16", expect_clears=3, has_task_row=False)

    # 5. Live resize in the middle of a phase.
    screen5, log5, _ = run(args.lib, 30, 64, resize_to=(22, 46))
    analyse(tap, screen5, log5, "", "resize 64x30 -> 46x22", expect_clears=5, expect_width=45)
    assert_live_refit(tap, screen5, "resize 64x30 -> 46x22", after_time=1.9, expect_width=45)

    if args.dump:
        print("--- final screen after resize (46x22) ---")
        print(screen5.text())
        print("--- end ---")

    # 6. Soft-keyboard open then close: the bottom rows vanish and come back,
    #    which on a real device fires two SIGWINCHes a couple of seconds apart.
    screen6, log6, _ = run(
        args.lib, 34, 58,
        resize_schedule=[(1.2, 20, 58), (2.4, 34, 58)],
    )
    analyse(tap, screen6, log6, "", "keyboard open/close 58x34 -> 58x20 -> 58x34",
            expect_clears=8, expect_width=57)
    assert_live_refit(tap, screen6, "keyboard open/close (keyboard open, 20 rows)", after_time=1.6, expect_width=57)
    assert_live_refit(tap, screen6, "keyboard open/close (keyboard closed again, 34 rows)", after_time=2.4, expect_width=57)

    # 7. Rapid resize: several SIGWINCHes fire well inside one poll interval
    #    (_TNX_RESIZE_MS=1200ms), as happens while a user drags a split-screen
    #    divider. Only the final geometry should matter once things settle.
    screen7, log7, _ = run(
        args.lib, 34, 58,
        resize_schedule=[(1.0, 50, 30), (1.1, 58, 34), (1.2, 46, 22), (1.3, 64, 30)],
    )
    analyse(tap, screen7, log7, "", "rapid resize (4 SIGWINCH in 300ms)",
            expect_clears=10, expect_width=29)
    assert_live_refit(tap, screen7, "rapid resize (4 SIGWINCH in 300ms)", after_time=1.7, expect_width=29)

    # 8. Orientation change: a full portrait<->landscape swap, not just a
    #    magnitude change — exercises the same code path real rotation does.
    #    The initial 34-column geometry is narrower than the compact-layout
    #    threshold (see "compact phone 41x18" above), so no task row is
    #    expected until after the resize to 58 columns.
    screen8, log8, _ = run(args.lib, 58, 34, resize_schedule=[(1.4, 34, 58)])
    analyse(tap, screen8, log8, "", "orientation change 34x58 -> 58x34",
            expect_clears=8, expect_width=57, has_task_row=False)
    assert_live_refit(tap, screen8, "orientation change 34x58 -> 58x34", after_time=1.8, expect_width=57)

    if args.html:
        mid = min(screen.snapshots, key=lambda s: abs(s[0] - 1.1), default=None)
        parts = ["<!doctype html><meta charset='utf-8'><title>ternux installer UI</title>",
                 "<body style=\"background:#010409;color:#c9d1d9;margin:0;padding:24px;"
                 "font-family:ui-sans-serif,system-ui,sans-serif\">"]
        if mid:
            parts.append(f"<h3 style='color:#f0f6fc'>Live, {mid[0]:.1f}s into the install (58x34)</h3>")
            parts.append(mid[2])
        parts.append("<h3 style='color:#f0f6fc'>Final screen after a failed phase (58x34)</h3>")
        parts.append(screen.html("final"))
        parts.append("</body>")
        with open(args.html, "w", encoding="utf-8") as fh:
            fh.write("\n".join(parts))
        print(f"# wrote {args.html}")

    return tap.done()


if __name__ == "__main__":
    sys.exit(main())
