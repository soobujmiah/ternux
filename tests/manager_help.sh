#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
main_help="$(bash "$ROOT/bin/ternux" -h)"
manager_help="$(bash "$ROOT/bin/ternux" manager -h)"
for command in 'backup' 'ssh' 'cron' 'migrate' 'boot' 'doctor' 'guest' 'job' 'schedule'; do
  grep -q "${command}" <<<"$main_help"
done
for command in 'backup create' 'backup recover' 'backup restore --apply' 'ssh enroll --key' 'ssh start | stop' 'cron enable|disable --job backup-create' 'migrate --apply' \
  'tx manager start | stop | restart' 'tx manager boot enable | disable | status' \
  'tx manager guest start|stop|restart|uninstall NAME PLAN_ID' 'tx manager job status|cancel JOB_ID' 'guest install NAME [--workloads LIST|none] [--passwords-stdin]' 'schedule scripts [approve' 'tx manager schedule list'; do
  grep -Fq "$command" <<<"$manager_help"
done
grep -Fq 'before a managed guest starts' <<<"$manager_help"

# Regression guard: every registered operation must be in `tx manager -h` with
# all of its words (this caught a real 13-of-31-operation gap once), and in the
# `manager` row of `tx -h`; every command must have a row of its own there.
python3 - "$ROOT" "$main_help" "$manager_help" <<'PY'
import re
import sys
from pathlib import Path

root, main_help, manager_help = Path(sys.argv[1]), sys.argv[2], sys.argv[3]
source = (root / "lib/manager.sh").read_text()
operations = sorted(set(re.findall(r"^  \[manager\.([a-z._]+)\]=", source, re.M)))
assert len(operations) >= 86, "the operation registry was not found"
usage = {word for line in manager_help.splitlines() if "tx manager" in line for word in re.findall(r"[a-z]+(?:-[a-z]+)*", line)}
tree = " ".join(line.split("│", 1)[-1] for line in main_help.splitlines())
row = tree[tree.index("[status | guests"):tree.index("[startup | migrate]")]
listed = set(re.findall(r"[a-z]+(?:-[a-z]+)*", row))
missing = []
for operation in operations:
    words = [word.replace("_", "-") for word in operation.split(".")]
    if not set(words) <= usage:
        missing.append(f"tx manager -h: manager.{operation}")
    if not set(words) <= listed:
        missing.append(f"tx -h: manager.{operation}")
rows = set(re.findall(r"^  ([a-z]+) +│", main_help, re.M))
commands = {name for path in (root / "lib").glob("*.sh") for name in re.findall(r"^tnx_cmd_([a-z]+)\(\)", path.read_text(), re.M)}
missing += [f"tx -h: {name}" for name in sorted(commands - rows)]
if missing:
    print("undocumented:", *missing, sep="\n  ", file=sys.stderr)
    sys.exit(1)
PY
printf 'manager help lists current safe operations and recovery commands; every command and every registered operation is in tx -h\n'
