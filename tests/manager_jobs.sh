#!/usr/bin/env bash
# Background jobs, unattended guest installation, scheduled scripts and run
# cancellation, driven through the real command parser and job store. Only the
# installer itself, cron and the operations a job calls are replaced.
set -uo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
pass=0 fail=0
ok() { pass=$((pass+1)); printf 'ok %d - %s\n' "$((pass+fail))" "$1"; }
not_ok() { fail=$((fail+1)); printf 'not ok %d - %s\n' "$((pass+fail))" "$1"; }

# A ternux command with the parts that would touch a device replaced. The
# background copy starts "$0", so it is this same file.
cat > "$TMP/tx" <<EOF_TX
#!$(command -v bash)
_TNX_LIB_DIR="$ROOT/lib"
. "$ROOT/lib/core.sh"; . "$ROOT/lib/manager.sh"; . "$ROOT/lib/phases.sh"
tnx_install() {
  printf '%s\n' "\$*" >> "\$HOME/install-calls"
  printf '%s|%s|%s\n' "\$TERNUX_STARTUP_PASSWORD" "\$TERNUX_USER_PASSWORD" "\$(env | grep -c PASSWORD)" >> "\$HOME/install-secrets"
  _tnx_manager_job_set_state "\${TNX_INSTALL_JOB_ID:-none}" RUNNING gpu 2>/dev/null
  [ ! -e "\$HOME/slow" ] || sleep 60
  [ ! -e "\$HOME/optional-failed" ] || { TNX_INSTALL_READY_WITHOUT=extras; return 1; }
  [ ! -e "\$HOME/install-fails" ]
}
crontab() { if [ "\${1:-}" = -l ]; then cat "\$HOME/crontab" 2>/dev/null; else cat > "\$HOME/crontab"; fi; }
pgrep() { [ "\$*" = "-x crond" ] || command pgrep "\$@"; }
tnx_has_cmd() { case "\$1" in crontab|crond) return 0 ;; proot-distro) return 1 ;; esac; command -v "\$1" >/dev/null 2>&1; }
backup() { [ ! -e "\$HOME/slow" ] || sleep 60; }
TNX_MANAGER_OPERATION_HANDLER[manager.backup.create]=backup
manager() { tnx_cmd_manager "\$@"; }
guest() { tnx_manager_command_line guest "\$@"; }
"\$@"
EOF_TX
chmod +x "$TMP/tx"
tx() { "$TMP/tx" manager "$@"; }
json() { TERNUX_JSON=1 tx "$@"; }
# field EXPRESSION: evaluates it on the JSON document on standard input as `d`.
field() { python3 -c 'import json,sys; d=json.load(sys.stdin); print(eval(sys.argv[1]))' "$1"; }
code() { json "$@" 2>/dev/null | field 'd["code"]'; }
fresh() {
  export HOME="$TMP/$1/home" PREFIX="$TMP/$1/prefix" TMPDIR="$TMP/$1/tmp"
  export TERNUX_STATE_DIR="$HOME/state" TERNUX_LOG_DIR="$TMP/$1/log"
  mkdir -p "$HOME" "$PREFIX/bin" "$TMPDIR" "$TERNUX_LOG_DIR"
}
job_state() { json job status "$1" | field 'd["result"]["job"]["state"]'; }
# until_state JOB STATE: up to 15 seconds.
until_state() {
  local n
  for n in $(seq 60); do [ "$(job_state "$1")" = "$2" ] && return 0; sleep 0.25; done
  return 1
}

# The real command, nothing replaced: this once ended in "tnx_install: command
# not found", which every test with its own tnx_install missed.
fresh real
out="$(TERNUX_JSON=1 bash "$ROOT/bin/ternux" manager guest install alpine --background </dev/null 2>/dev/null)"; rc=$?
if [ "$rc" -eq 2 ] && [ "$(field 'd["code"]' <<<"$out")" = PASSWORD_REQUIRED ] && [ ! -e "$TERNUX_STATE_DIR/control/jobs" ]; then
  ok 'the real command reaches the installer checks and refuses a new guest without a password before a job exists'
else not_ok 'the real command reaches the installer checks and refuses a new guest without a password before a job exists'; printf '%s %s\n' "$rc" "$out" >&2; fi

if TERNUX_JSON=1 bash "$ROOT/bin/ternux" manager workload list 2>/dev/null | field \
  '[r["id"] for r in d["workloads"] if "apk" in r["families"]] == ["blender"] and all(r["label"] and r["group"] for r in d["workloads"]) and len(d["workloads"]) > 40' | grep -qx True
then ok 'workload list names every installable item and what Alpine can use'; else not_ok 'workload list names every installable item and what Alpine can use'; fi

fresh install
if (
  secret() { printf '%s\n%s\n' "$1" "$2"; }
  refused() { secret a b | json "$@" --passwords-stdin >/dev/null 2>&1; [ $? -eq 2 ]; }
  refused guest install nosuch || exit 1
  refused guest install alpine --workloads gimp || exit 2
  refused guest install debian --workloads git,git || exit 3
  refused guest install debian --workloads 'git;id' || exit 4
  [ ! -e "$HOME/install-calls" ] || exit 5
  job="$(secret 'start up' 'su do' | json guest install debian --workloads git,python --passwords-stdin --background | field 'd["job_id"]')" || exit 6
  until_state "$job" SUCCEEDED || exit 7
  [ "$(cat "$HOME/install-calls")" = "--distro debian --resume --yes --workloads git,python" ] || exit 8
  [ "$(cat "$HOME/install-secrets")" = "start up|su do|0" ] || exit 9
  ! grep -rq "su do" "$TERNUX_STATE_DIR" "$TERNUX_LOG_DIR"
); then ok 'a background install gets its software list, and its passwords only through the pipe'; else not_ok "a background install gets its software list, and its passwords only through the pipe ($?)"; fi

fresh outcome
if (
  start() { printf 'a\nb\n' | json guest install debian --passwords-stdin --background | field 'd["job_id"]'; }
  touch "$HOME/optional-failed"
  until_state "$(start)" SUCCEEDED || exit 1
  rm "$HOME/optional-failed"; touch "$HOME/install-fails"
  until_state "$(start)" FAILED || exit 2
  # The same operation in the foreground, as one document.
  [ "$(printf 'a\nb\n' | json guest install debian --passwords-stdin | field 'd["status"]')" = error ]
); then ok 'a guest that is ready without its optional software is installed, a failed one is not'; else not_ok "a guest that is ready without its optional software is installed, a failed one is not ($?)"; fi

fresh cancel
if (
  touch "$HOME/slow"
  job="$(printf 'a\nb\n' | json guest install debian --passwords-stdin --background | field 'd["job_id"]')" || exit 1
  until_state "$job" RUNNING || exit 2
  # The runner is recorded as soon as it runs; the phase shows it got further.
  for n in $(seq 40); do [ "$(json job status "$job" | field 'd["result"]["job"]["phase"]')" = gpu ] && break; sleep 0.25; done
  before="$(date +%s)"
  json job cancel "$job" >/dev/null || exit 3
  until_state "$job" CANCELLED || exit 4
  [ $(( $(date +%s) - before )) -lt 15 ] || exit 5
  ! command pgrep -f "[g]uest install debian .*--job-id $job" >/dev/null || exit 6
  # Cancelled is cancelled; only a job that ended otherwise is refused.
  json job cancel "$job" >/dev/null || exit 7
  rm "$HOME/slow"
  job="$(printf 'a\nb\n' | json guest install debian --passwords-stdin --background | field 'd["job_id"]')" || exit 8
  until_state "$job" SUCCEEDED && [ "$(code job cancel "$job")" = JOB_NOT_CANCELABLE ] || exit 9
  [ "$(code job cancel 00000000-0000-4000-8000-000000000000)" = NOT_FOUND ]
); then ok 'job cancel ends the installer and its children, once'; else not_ok "job cancel ends the installer and its children, once ($?)"; fi

fresh killed
if (
  touch "$HOME/slow"
  job="$(printf 'a\nb\n' | json guest install debian --passwords-stdin --background | field 'd["job_id"]')" || exit 1
  until_state "$job" RUNNING || exit 2
  sleep 1
  command pkill -KILL -f "[g]uest install debian .*--job-id $job" || exit 3
  until_state "$job" INTERRUPTED
); then ok 'a job whose process was killed is reported as interrupted, not running for ever'; else not_ok "a job whose process was killed is reported as interrupted, not running for ever ($?)"; fi

fresh startup
if (
  mkdir -p "$HOME/.config/ternux"; printf 'record\n' > "$HOME/.config/ternux/startup-password"
  printf '\nsudo\n' | json guest install debian --passwords-stdin >/dev/null || exit 1
  # Kept by the installer phase as well, not only by the check before it.
  "$TMP/tx" tnx_phase_startup_password >/dev/null || exit 2
  [ "$(cat "$HOME/.config/ternux/startup-password")" = record ]
); then ok 'a later guest keeps the shared startup password'; else not_ok "a later guest keeps the shared startup password ($?)"; fi

fresh scripts
if (
  scripts="$HOME/.config/ternux/job-scripts"; mkdir -p "$scripts"
  printf 'printf "%%s:%%s\\n" "$TERNUX_JOB_ID" "${MY_SECRET:-none}"; echo ran >> "%s/ran"\n' "$HOME" > "$scripts/hello.sh"
  digest="$(json schedule scripts | field 'd["scripts"][0]["digest"]')"
  create() { json schedule create --id hello --name H --operation script:hello.sh --schedule "0 3 * * *" --enabled; }
  [ "$(create | field 'd["code"]')" = SCRIPT_NOT_APPROVED ] || exit 1
  [ "$(code schedule scripts approve hello.sh "sha256:$(printf 'a%.0s' $(seq 64))")" = PLAN_STALE ] || exit 2
  json schedule scripts approve ../hello.sh "$digest" >/dev/null 2>&1 && exit 3
  json schedule scripts approve hello.sh "$digest" >/dev/null || exit 4
  create >/dev/null || exit 5
  if [ "$(id -u)" -eq 0 ]; then json schedule run --id hello >/dev/null 2>&1; [ $? -eq 77 ] && exit 0; exit 6; fi
  MY_SECRET=leak json schedule run --id hello >/dev/null || exit 7
  [ "$(cat "$HOME/ran")" = ran ] && grep -qx "hello:none" "$TERNUX_LOG_DIR/cron-hello.log" || exit 8
  # Editing an approved script withdraws it, and its job leaves the crontab.
  echo 'echo more' >> "$scripts/hello.sh"
  json schedule run --id hello >/dev/null 2>&1; [ $? -eq 78 ] || exit 9
  [ "$(cat "$HOME/ran")" = ran ] && ! grep -q ternux "$HOME/crontab" || exit 10
  [ "$(json schedule list | field 'd["jobs"][0]["enabled"]')" = False ] || exit 11
  json schedule scripts approve hello.sh "$(json schedule scripts | field 'd["scripts"][0]["digest"]')" >/dev/null || exit 12
  json schedule scripts revoke hello.sh >/dev/null || exit 13
  json schedule run --id hello >/dev/null 2>&1; [ $? -eq 78 ] || exit 14
  # Somebody else may not be able to change what was approved.
  chmod 0777 "$scripts/hello.sh"; json schedule scripts | field 'd["scripts"][0]["state"]' | grep -qx unusable
); then ok 'only the approved content of a script runs, without the caller environment, and never as root'; else not_ok "only the approved content of a script runs, without the caller environment, and never as root ($?)"; fi

fresh runs
if (
  state() { json schedule history --id "$1" | field 'd["runs"][0]["state"]'; }
  runs() { local n; for n in $(seq 60); do [ "$(state "$1")" = "$2" ] && return 0; sleep 0.25; done; return 1; }
  for id in a b c; do json schedule create --id "$id" --name "$id" --operation manager.backup.create --schedule "0 3 * * *" --enabled >/dev/null || exit 1; done
  [ "$(code schedule cancel --id a)" = NOT_RUNNING ] || exit 2
  touch "$HOME/slow"
  tx schedule run --id a >/dev/null 2>&1 & tx schedule run --id b >/dev/null 2>&1 &
  runs a RUNNING && runs b RUNNING || exit 3
  [ "$(code schedule remove --id a)" = ALREADY_RUNNING ] || exit 4
  # Two jobs at a time: the third waits its turn, and can be taken back.
  tx schedule run --id c >/dev/null 2>&1 &
  runs c QUEUED || exit 5
  json schedule cancel --id c >/dev/null && runs c CANCELLED || exit 6
  tx schedule run --id c >/dev/null 2>&1 &
  runs c QUEUED || exit 7
  rm "$HOME/slow"
  json schedule cancel --id a >/dev/null && runs a CANCELLED && runs c SUCCEEDED || exit 8
  json schedule cancel --id b >/dev/null && runs b CANCELLED || exit 9
  wait
  # The work goes on when only its supervisor was killed, and can be ended.
  touch "$HOME/slow"; tx schedule run --id a >/dev/null 2>&1 &
  runs a RUNNING || exit 10
  command pkill -KILL -f "[t]x manager schedule run --id a" || exit 11
  sleep 1; [ "$(state a)" = RUNNING ] && json schedule cancel --id a >/dev/null && runs a CANCELLED || exit 12
  rm "$HOME/slow"; json schedule run --id a >/dev/null 2>&1 || exit 13
  # The older `cron` verbs leave a changed name and schedule alone.
  json cron enable --job backup-create >/dev/null && json schedule update --id backup-create --name Mine --schedule "5 5 * * *" >/dev/null || exit 14
  json cron disable --job backup-create >/dev/null && json cron enable --job backup-create >/dev/null || exit 15
  grep -q '^5 5 \* \* \* .*--id backup-create' "$HOME/crontab" && json schedule list | grep -q '"name":"Mine"'
) 2>/dev/null; then ok 'schedule runs are limited to two, can be cancelled while waiting or running, and survive a killed supervisor'; else not_ok "schedule runs are limited to two, can be cancelled while waiting or running, and survive a killed supervisor ($?)"; fi

fresh preview
if (
  # next ZONE FROM COUNT CRON
  next() { "$TMP/tx" eval "export TZ=$1; _tnx_schedule_next_runs '$4' $3 \$(date -d '$2' +%s) | while read -r at; do date -d \"@\$at\" '+%F %H:%M'; done" | paste -sd,; }
  [ "$(next Asia/Dhaka '2026-12-23 12:00' 2 '0 3 * * *')" = "2026-12-24 03:00,2026-12-25 03:00" ] || exit 1
  # cron fires a fixed time that the clock jumps over right after the jump, and
  # one that comes twice only once.
  [ "$(next America/New_York '2027-03-13 12:00' 2 '30 2 * * *')" = "2027-03-14 03:00,2027-03-15 02:30" ] || exit 2
  [ "$(next America/New_York '2027-11-06 12:00' 2 '30 1 * * *')" = "2027-11-07 01:30,2027-11-08 01:30" ] || exit 3
  # Either day field is enough when both are given.
  [ "$(next UTC '2026-12-23 12:00' 3 '0 0 1 * 5')" = "2026-12-25 00:00,2027-01-01 00:00,2027-01-08 00:00" ] || exit 4
  [ -z "$(next UTC '2026-12-23 12:00' 1 '0 0 30 2 *')" ] || exit 5
  json schedule preview --schedule '*/5 * * * *' | field 'len(d["runs"])' | grep -qx 5 || exit 6
  ! json schedule preview --schedule '5/10 * * * *' >/dev/null 2>&1
); then ok 'schedule preview gives the times cron will use, across a clock change too'; else not_ok "schedule preview gives the times cron will use, across a clock change too ($?)"; fi

printf '1..%d\n# pass %d\n# fail %d\n' "$((pass+fail))" "$pass" "$fail"
[ "$fail" -eq 0 ]
