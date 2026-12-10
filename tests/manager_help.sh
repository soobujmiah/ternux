#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
main_help="$(bash "$ROOT/bin/ternux" -h)"
manager_help="$(bash "$ROOT/bin/ternux" manager -h)"
for command in 'backup' 'ssh' 'cron' 'migrate'; do
  grep -q "${command}" <<<"$main_help"
done
for command in 'backup create' 'backup recover' 'backup restore --apply' 'ssh enroll --key' 'ssh start | stop' 'cron enable|disable --job backup-create' 'migrate --apply'; do
  grep -Fq "$command" <<<"$manager_help"
done
grep -Fq 'before a managed guest starts' <<<"$manager_help"
printf 'manager help lists current safe operations and recovery commands\n'
