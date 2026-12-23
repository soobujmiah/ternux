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
  'tx manager guest start|stop|restart|uninstall NAME PLAN_ID' 'tx manager job status JOB_ID' 'tx manager schedule list'; do
  grep -Fq "$command" <<<"$manager_help"
done
grep -Fq 'before a managed guest starts' <<<"$manager_help"

# Regression guard: every registered manager.* operation must have at least
# one word of its CLI-facing name mentioned in `tx manager -h`'s help text,
# so a newly registered operation can't silently go undocumented again (this
# caught a real 13-of-31-operation gap, fixed alongside this test).
mapfile -t ops < <(grep -oP '(?<=\[manager\.)[a-z.]+(?=\]=)' "$ROOT/lib/manager.sh" | sort -u)
missing=()
for op in "${ops[@]}"; do
  keyword="${op##*.}"
  [ "$keyword" = "$op" ] && keyword="${op%%.*}"
  grep -qi "$keyword" <<<"$manager_help" || missing+=("manager.$op")
done
if [ "${#missing[@]}" -gt 0 ]; then
  printf 'undocumented manager operations: %s\n' "${missing[*]}" >&2
  exit 1
fi
printf 'manager help lists current safe operations, recovery commands, and every registered operation\n'
