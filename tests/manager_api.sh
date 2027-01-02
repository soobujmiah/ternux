#!/usr/bin/env bash
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
pass=0; fail=0
ok(){ printf 'ok %d - %s\n' "$((pass+fail+1))" "$1"; pass=$((pass+1)); }
not_ok(){ printf 'not ok %d - %s\n' "$((pass+fail+1))" "$1"; fail=$((fail+1)); }
printf 'TAP version 13\n'

if env TERNUX_STATE_DIR="$TMP/state" HOME="$TMP/home" TMPDIR="$TMP/tmp" bash -c '
  . "$1/lib/manager.sh"
  tnx_has_cmd(){ [ "$1" = proot-distro ]; }
  pgrep(){ return 1; }
  proot-distro(){ printf "ubuntu\ndebian\ndebian\nunsafe/name\nalpine\nimage_1\n"; }
  _tnx_running_guest_sessions(){ printf "debian\nalpine\n"; }
  tnx_distro_state_set debian display 0 || exit 1
  tnx_workspace_registry_update debian READY 0 || exit 1
  guests="$(TERNUX_JSON=1 tnx_cmd_manager guests)" || exit 1
  displays="$(TERNUX_JSON=1 tnx_cmd_manager displays)" || exit 1
  status="$(TERNUX_JSON=1 tnx_cmd_manager status)" || exit 1
  capabilities="$(TERNUX_JSON=1 tnx_cmd_manager capabilities)" || exit 1
  if tnx_manager_dispatch manager.status cli extra >/dev/null 2>&1; then exit 1; fi
  if tnx_manager_dispatch manager.not_registered cli >/dev/null 2>&1; then exit 1; fi
  if tnx_manager_dispatch manager.backup.create managerd >/dev/null 2>&1; then exit 1; fi
  if tnx_manager_dispatch manager.cron.enable cli not-a-real-job >/dev/null 2>&1; then exit 1; fi
  [ "$(tnx_distro_state_get debian display)" = 0 ] || exit 1
  [ "$(tnx_workspace_registry_get debian display)" = 0 ] || exit 1
  [ "$(tnx_workspace_registry_get debian lifecycle)" = READY ] || exit 1
  [ ! -e "$TERNUX_STATE_DIR/display-migration.lock" ] || exit 1
  printf "%s\n---DISPLAYS---\n%s\n---STATUS---\n%s\n---CAPS---\n%s\n" "$guests" "$displays" "$status" "$capabilities"
' _ "$ROOT" > "$TMP/output" 2>/dev/null && python3 - "$TMP/output" "$ROOT" <<'PY'
import datetime,json,re,sys
text=open(sys.argv[1]).read(); guests,rest=text.split('\n---DISPLAYS---\n')
display_part,rest=rest.split('\n---STATUS---\n'); status_part,capabilities=rest.split('\n---CAPS---\n')
g=json.loads(guests); d=json.loads(display_part); s=json.loads(status_part); c=json.loads(capabilities); root=sys.argv[2]
status_schema=json.load(open(root+'/docs/next/architecture/schemas/manager-status-v1.schema.json'))
guests_schema=json.load(open(root+'/docs/next/architecture/schemas/manager-guests-v1.schema.json'))
capabilities_schema=json.load(open(root+'/docs/next/architecture/schemas/manager-capabilities-v1.schema.json'))
displays_schema=json.load(open(root+'/docs/next/architecture/schemas/manager-displays-v1.schema.json'))
def validate(value,schema,document):
    if '$ref' in schema:
        return validate(value,document['$defs'][schema['$ref'].split('/')[-1]],document)
    if 'oneOf' in schema:
        matches=0
        for option in schema['oneOf']:
            try: validate(value,option,document); matches+=1
            except AssertionError: pass
        assert matches==1
    if 'type' in schema:
        types=[schema['type']] if isinstance(schema['type'],str) else schema['type']
        matches={'object':lambda x:isinstance(x,dict),'array':lambda x:isinstance(x,list),
                 'string':lambda x:isinstance(x,str),'boolean':lambda x:isinstance(x,bool),
                 'integer':lambda x:isinstance(x,int) and not isinstance(x,bool),
                 'null':lambda x:x is None}
        assert any(matches[t](value) for t in types)
    if 'const' in schema: assert value==schema['const']
    if 'enum' in schema: assert value in schema['enum']
    if 'pattern' in schema: assert re.search(schema['pattern'],value)
    if isinstance(value,int) and not isinstance(value,bool):
        assert value>=schema.get('minimum',value) and value<=schema.get('maximum',value)
    if isinstance(value,dict):
        assert set(schema.get('required',[]))<=value.keys()
        if schema.get('additionalProperties') is False: assert value.keys()<=schema.get('properties',{}).keys()
        for key,item in value.items():
            if key in schema.get('properties',{}): validate(item,schema['properties'][key],document)
    if isinstance(value,list) and 'items' in schema:
        for item in value: validate(item,schema['items'],document)
    if schema.get('format')=='date-time': datetime.datetime.fromisoformat(value.replace('Z','+00:00'))
    for condition in schema.get('allOf',[]):
        if 'if' in condition:
            try: validate(value,condition['if'],document); matched=True
            except AssertionError: matched=False
            validate(value,condition.get('then' if matched else 'else',{}),document)
        else: validate(value,condition,document)
    return True
validate(g,guests_schema,guests_schema); validate(s,status_schema,status_schema)
validate(d,displays_schema,displays_schema)
validate(c,capabilities_schema,capabilities_schema)
assert g['schema_version']=='1.0.0' and g['command']=='manager.guests' and g['status']=='ok'
assert g['count']==4 and [x['name'] for x in g['guests']]==['alpine','debian','image_1','ubuntu']
generic=next(x for x in g['guests'] if x['name']=='image_1')
assert generic['desktop_profile'] is False and generic['display'] is None
assert generic['qualification']=='no-desktop-profile'
assert all(x['state']=='installed' for x in g['guests'])
assert all(re.fullmatch(r'sha256:[a-f0-9]{64}', x['plan_id']) for x in g['guests'])
assert {x['name'] for x in g['guests'] if x['running'] is True}=={'alpine','debian'}
assert d['command']=='manager.displays' and d['schema_version']=='1.3.0' and d['native_display']==0 and d['native_occupied'] is False
assert d['migration_preview']['status']=='preview-only' and d['migration_preview']['executor_implemented'] is True and d['migration_preview']['ready_to_execute'] is False
assert re.fullmatch(r'sha256:[a-f0-9]{64}', d['migration_preview']['plan_id'])
assert d['count']==3 and [x['name'] for x in d['guests']]==['alpine','debian','ubuntu']
assert [(x['name'],x['target_display']) for x in d['guests']]==[('alpine',4),('debian',1),('ubuntu',2)]
assert all(x['current_display'] is None and x['migration_required'] is False for x in d['guests'] if x['name']!='debian')
assert all(x['target_owner'] is None and x['target_owner_kind']=='unoccupied' for x in d['guests'])
debian=next(x for x in d['guests'] if x['name']=='debian')
assert debian['registry_display']==0 and debian['registry_lifecycle']=='READY'
assert debian['current_display']==0 and debian['migration_required'] is True
assert debian['migration_action']=='move' and debian['migration_blockers']==['active-session','lifecycle-not-stopped']
assert all(x['migration_action']=='initialize' for x in d['guests'] if x['name'] in ('alpine','ubuntu'))
assert all(x['registry_display'] is None and x['registry_lifecycle']=='unregistered' for x in d['guests'] if x['name']!='debian')
assert s['management_mode']=='direct-cli' and s['guest_manager_available'] is True
assert s['installed_guest_count']==4 and s['running_desktops']==['debian','alpine']
assert c['command']=='manager.capabilities'
assert [x['id'] for x in c['operations']]==['manager.adb','manager.app.install','manager.app.list','manager.app.remove','manager.backend.detect','manager.backend.set','manager.backend.show','manager.backend.update','manager.backup','manager.backup.create','manager.backup.recover','manager.backup.remove','manager.backup.restore','manager.benchmark','manager.blender.eevee_path','manager.blender.mcp_install','manager.blender.status','manager.boot.disable','manager.boot.enable','manager.boot.status','manager.capabilities','manager.cron','manager.cron.disable','manager.cron.enable','manager.displays','manager.distro.image_install','manager.distro.list','manager.distro.search','manager.doctor','manager.extension.install','manager.extension.list','manager.extension.remove','manager.extension.repair','manager.gpu.show','manager.guest.install','manager.guest.restart','manager.guest.start','manager.guest.stop','manager.guest.uninstall','manager.guests','manager.info','manager.job.cancel','manager.job.status','manager.logs.clear','manager.logs.list','manager.logs.show','manager.migrate.apply','manager.migrate.recover','manager.profile.compare','manager.profile.list','manager.profile.load','manager.profile.save','manager.profile.show','manager.repair','manager.restart','manager.schedule.cancel','manager.schedule.create','manager.schedule.disable','manager.schedule.enable','manager.schedule.history','manager.schedule.list','manager.schedule.preview','manager.schedule.remove','manager.schedule.run','manager.schedule.scripts','manager.schedule.scripts.approve','manager.schedule.scripts.revoke','manager.schedule.update','manager.ssh','manager.ssh.enroll','manager.ssh.start','manager.ssh.stop','manager.start','manager.state','manager.status','manager.stop','manager.storage.grant','manager.storage.list','manager.storage.policy','manager.storage.revoke','manager.storage.status','manager.theme.list','manager.theme.set','manager.theme.show','manager.update.check','manager.update.run','manager.verify','manager.wallpaper.current','manager.wallpaper.list','manager.wallpaper.refresh','manager.wallpaper.set','manager.workload.list']
assert c['count']==len(c['operations']) and len({x['id'] for x in c['operations']})==c['count']
by_id={x['id']:x for x in c['operations']}
assert all(by_id[op]['access']=='read-only' and by_id[op]['argument_count']==0 for op in ('manager.adb','manager.capabilities','manager.displays','manager.guests','manager.status'))
assert by_id['manager.doctor']['access']=='read-only' and by_id['manager.doctor']['argument_count']==0 and by_id['manager.doctor']['clients']==['cli','control_center','gtk','tui']
assert by_id['manager.schedule.list']['access']=='read-only' and by_id['manager.schedule.list']['argument_count']==0 and by_id['manager.schedule.list']['clients']==['cli','control_center','gtk','tui']
assert by_id['manager.schedule.create']['access']=='mutating' and by_id['manager.schedule.create']['argument_count']==6 and by_id['manager.schedule.create']['clients']==['cli','control_center','gtk','tui']
assert by_id['manager.schedule.update']['access']=='mutating' and by_id['manager.schedule.update']['argument_count']==4 and by_id['manager.schedule.update']['clients']==['cli','control_center','gtk','tui']
assert by_id['manager.schedule.enable']['access']=='mutating' and by_id['manager.schedule.enable']['argument_count']==1 and by_id['manager.schedule.enable']['clients']==['cli','control_center','gtk','tui']
assert by_id['manager.schedule.disable']['access']=='mutating' and by_id['manager.schedule.disable']['argument_count']==1 and by_id['manager.schedule.disable']['clients']==['cli','control_center','gtk','tui']
assert by_id['manager.schedule.remove']['access']=='mutating' and by_id['manager.schedule.remove']['argument_count']==1 and by_id['manager.schedule.remove']['clients']==['cli','control_center','gtk','tui']
assert by_id['manager.job.status']['access']=='read-only' and by_id['manager.job.status']['argument_count']==1 and by_id['manager.job.status']['clients']==['cli','control_center','gtk','tui']
assert all(by_id[op]['access']=='read-only' for op in ('manager.schedule.preview','manager.schedule.scripts','manager.workload.list'))
assert all(by_id[op]['access']=='mutating' for op in ('manager.job.cancel','manager.schedule.cancel','manager.schedule.scripts.approve','manager.schedule.scripts.revoke'))
assert by_id['manager.backup']['access']=='read-only' and by_id['manager.backup']['argument_count']==0
assert by_id['manager.cron']['access']=='read-only' and by_id['manager.cron']['argument_count']==0
assert by_id['manager.ssh']['access']=='read-only' and by_id['manager.ssh']['argument_count']==0
assert by_id['manager.backup.create']['access']=='mutating' and by_id['manager.backup.create']['argument_count']==0
assert by_id['manager.backup.recover']['access']=='mutating' and by_id['manager.backup.recover']['argument_count']==0
assert by_id['manager.backup.restore']['access']=='mutating' and by_id['manager.backup.restore']['argument_count']==1
assert by_id['manager.migrate.apply']['access']=='mutating' and by_id['manager.migrate.apply']['argument_count']==1
assert by_id['manager.migrate.recover']['access']=='mutating' and by_id['manager.migrate.recover']['argument_count']==0
assert by_id['manager.cron.enable']['access']=='mutating' and by_id['manager.cron.enable']['argument_count']==1
assert by_id['manager.cron.disable']['access']=='mutating' and by_id['manager.cron.disable']['argument_count']==1
assert by_id['manager.guest.restart']['access']=='mutating' and by_id['manager.guest.restart']['argument_count']==2
assert by_id['manager.guest.start']['access']=='mutating' and by_id['manager.guest.start']['argument_count']==2
assert by_id['manager.guest.stop']['access']=='mutating' and by_id['manager.guest.stop']['argument_count']==2
assert by_id['manager.guest.restart']['clients']==['cli','control_center','gtk','tui']
assert by_id['manager.guest.start']['clients']==['cli','control_center','gtk','tui'] and by_id['manager.guest.stop']['clients']==['cli','control_center','gtk','tui']
assert by_id['manager.guest.uninstall']['access']=='mutating' and by_id['manager.guest.uninstall']['argument_count']==2 and by_id['manager.guest.uninstall']['clients']==['cli','control_center','gtk','tui']
assert by_id['manager.guest.install']['access']=='mutating' and by_id['manager.guest.install']['argument_count']==2 and by_id['manager.guest.install']['clients']==['cli','control_center','gtk','tui']
assert by_id['manager.ssh.enroll']['access']=='mutating' and by_id['manager.ssh.enroll']['argument_count']==1
assert by_id['manager.ssh.start']['access']=='mutating' and by_id['manager.ssh.stop']['access']=='mutating'
assert by_id['manager.boot.enable']['access']=='mutating' and by_id['manager.boot.disable']['access']=='mutating'
assert by_id['manager.boot.status']['access']=='read-only'
assert all(by_id[op]['access']=='read-only' and by_id[op]['argument_count']==0 for op in ('manager.extension.list','manager.profile.list','manager.update.check'))
assert by_id['manager.profile.load']['access']=='read-only' and by_id['manager.profile.load']['argument_count']==1
assert all(by_id[op]['access']=='mutating' and by_id[op]['argument_count']==1 for op in ('manager.profile.save','manager.storage.grant','manager.storage.revoke'))
assert all(by_id[op]['access']=='mutating' and by_id[op]['argument_count']==0 for op in ('manager.logs.clear','manager.repair'))
assert all(by_id[op]['clients']==['cli','control_center','gtk','tui'] for op in ('manager.extension.list','manager.logs.clear','manager.profile.list','manager.profile.load','manager.profile.save','manager.repair','manager.storage.grant','manager.storage.revoke','manager.update.check'))
# Only the service that carries the socket client is kept off the browser.
assert {x['id'] for x in c['operations'] if 'control_center' not in x['clients']}=={'manager.start','manager.stop','manager.restart'}
assert by_id['manager.storage.policy']['argument_kind']=='storage-policy' and all('argument_kind' in x for x in c['operations'] if x['argument_count'])
# The web snapshot reads each of these through _read_manager_command, which
# requires a manager-shaped reply; a plain command view there breaks the page.
assert {x['id'] for x in c['operations'] if 'control_center_snapshot' in x['clients']}=={'manager.capabilities','manager.guests','manager.displays','manager.status'}
assert by_id['manager.status']['clients']==['cli','control_center','control_center_snapshot','managerd','gtk','tui']
assert by_id['manager.backup']['clients']==['cli','control_center','gtk','tui']
assert by_id['manager.backup.create']['clients']==['cli','control_center','gtk','tui']
assert by_id['manager.backup.recover']['clients']==['cli','control_center','gtk','tui']
assert by_id['manager.backup.remove']['clients']==['cli','control_center','gtk','tui']
assert by_id['manager.backup.restore']['clients']==['cli','control_center','gtk','tui']
assert by_id['manager.backup.remove']['access']=='mutating' and by_id['manager.backup.remove']['argument_count']==1
assert by_id['manager.displays']['clients']==['cli','control_center','control_center_snapshot','managerd','gtk','tui']
assert by_id['manager.boot.enable']['clients']==['cli','control_center','gtk','tui'] and by_id['manager.boot.disable']['clients']==['cli','control_center','gtk','tui'] and by_id['manager.boot.status']['clients']==['cli','control_center','gtk','tui']
assert by_id['manager.start']['clients']==['cli','gtk','tui']
assert by_id['manager.restart']['clients']==['cli','gtk','tui']
assert all(by_id[op]['access']=='mutating' and by_id[op]['argument_count']==0 for op in ('manager.start','manager.stop','manager.restart'))
PY
then ok 'manager snapshots validate against schemas; capability list matches dispatch allowlist'; else not_ok 'v1 manager outputs validate against schemas; capability list matches dispatch allowlist'; fi

if env TERNUX_STATE_DIR="$TMP/state-guest-plan-fresh" HOME="$TMP/home-guest-plan-fresh" TMPDIR="$TMP/tmp-guest-plan-fresh" bash -c '
  . "$1/lib/manager.sh"
  tnx_has_cmd(){ [ "$1" = proot-distro ] || command -v "$1" >/dev/null 2>&1; }
  proot-distro(){ printf "debian\n"; }
  tnx_cmd_stop_impl(){ printf "stopped\n" > "$TERNUX_STATE_DIR/stop-called"; }
  _tnx_running_guest_sessions(){ printf "debian\n"; }
  pgrep(){ return 1; }
  plan="$(TERNUX_JSON=1 tnx_cmd_manager guests | python3 -c "import json,sys; print(next(g[\"plan_id\"] for g in json.load(sys.stdin)[\"guests\"] if g[\"name\"]==\"debian\"))")" || exit 1
  tnx_cmd_manager guest stop debian "$plan" >/dev/null || exit 1
  [ -e "$TERNUX_STATE_DIR/stop-called" ]
' _ "$ROOT" >/dev/null 2>&1
then ok 'fresh guest lifecycle plan is accepted and delegates to the real stop'; else not_ok 'fresh guest lifecycle plan is accepted and delegates to the real stop'; fi

if env TERNUX_STATE_DIR="$TMP/state-guest-plan-stale" HOME="$TMP/home-guest-plan-stale" TMPDIR="$TMP/tmp-guest-plan-stale" bash -c '
  . "$1/lib/manager.sh"
  tnx_cmd_stop_impl(){ printf "stopped\n" > "$TERNUX_STATE_DIR/stop-called"; }
  TNX_MANAGER_GUESTS=(debian)
  _tnx_running_guest_sessions(){ printf "debian\n"; }
  pgrep(){ return 1; }
  stale="sha256:$(printf 0 | sha256sum | awk "{print \$1}")"
  output="$(TERNUX_JSON=1 tnx_cmd_manager guest stop debian "$stale" 2>&1)" && exit 1
  [ ! -e "$TERNUX_STATE_DIR/stop-called" ] || exit 1
  printf "%s" "$output" | python3 -c "import json,sys; d=json.load(sys.stdin); assert d[\"code\"]==\"PLAN_STALE\""
' _ "$ROOT" >/dev/null 2>&1
then ok 'stale guest lifecycle plan is rejected with PLAN_STALE and does not call through to stop'; else not_ok 'stale guest lifecycle plan is rejected with PLAN_STALE and does not call through to stop'; fi

if env TERNUX_STATE_DIR="$TMP/state-guest-idempotent-replay" HOME="$TMP/home-guest-idempotent-replay" TMPDIR="$TMP/tmp-guest-idempotent-replay" bash -c '
  . "$1/lib/manager.sh"
  tnx_has_cmd(){ [ "$1" = proot-distro ] || command -v "$1" >/dev/null 2>&1; }
  proot-distro(){ printf "debian\n"; }
  calls="$TERNUX_STATE_DIR/stop-calls"
  tnx_cmd_stop_impl(){ printf x >> "$calls"; printf "stopped\n"; }
  _tnx_running_guest_sessions(){ printf "debian\n"; }
  pgrep(){ return 1; }
  plan="$(TERNUX_JSON=1 tnx_cmd_manager guests | python3 -c "import json,sys; print(next(g[\"plan_id\"] for g in json.load(sys.stdin)[\"guests\"] if g[\"name\"]==\"debian\"))")" || exit 1
  key="aaaaaaaaaaaaaaaaaaaaaaaa"
  first="$(tnx_cmd_manager guest stop debian "$plan" --idempotency-key "$key")" || exit 1
  second="$(tnx_cmd_manager guest stop debian "$plan" --idempotency-key "$key")" || exit 1
  [ "$first" = "$second" ] || exit 1
  [ "$(wc -c < "$calls")" -eq 1 ]
' _ "$ROOT" >/dev/null 2>&1
then ok 'replaying the same guest-lifecycle idempotency key returns the cached result without calling through twice'; else not_ok 'replaying the same guest-lifecycle idempotency key returns the cached result without calling through twice'; fi

if env TERNUX_STATE_DIR="$TMP/state-guest-idempotent-conflict" HOME="$TMP/home-guest-idempotent-conflict" TMPDIR="$TMP/tmp-guest-idempotent-conflict" bash -c '
  . "$1/lib/manager.sh"
  tnx_has_cmd(){ [ "$1" = proot-distro ] || command -v "$1" >/dev/null 2>&1; }
  proot-distro(){ printf "debian\nalpine\n"; }
  calls="$TERNUX_STATE_DIR/stop-calls"
  tnx_cmd_stop_impl(){ printf x >> "$calls"; printf "stopped\n"; }
  _tnx_running_guest_sessions(){ printf "debian\nalpine\n"; }
  pgrep(){ return 1; }
  snapshot="$(TERNUX_JSON=1 tnx_cmd_manager guests)" || exit 1
  plan_debian="$(printf "%s" "$snapshot" | python3 -c "import json,sys; print(next(g[\"plan_id\"] for g in json.load(sys.stdin)[\"guests\"] if g[\"name\"]==\"debian\"))")" || exit 1
  plan_alpine="$(printf "%s" "$snapshot" | python3 -c "import json,sys; print(next(g[\"plan_id\"] for g in json.load(sys.stdin)[\"guests\"] if g[\"name\"]==\"alpine\"))")" || exit 1
  key="aaaaaaaaaaaaaaaaaaaaaaaa"
  tnx_cmd_manager guest stop debian "$plan_debian" --idempotency-key "$key" >/dev/null || exit 1
  output="$(TERNUX_JSON=1 tnx_cmd_manager guest stop alpine "$plan_alpine" --idempotency-key "$key" 2>&1)" && exit 1
  [ "$(wc -c < "$calls")" -eq 1 ] || exit 1
  printf "%s" "$output" | python3 -c "import json,sys; d=json.load(sys.stdin); assert d[\"code\"]==\"IDEMPOTENCY_CONFLICT\""
' _ "$ROOT" >/dev/null 2>&1
then ok 'reusing a guest-lifecycle idempotency key with a different guest is rejected with IDEMPOTENCY_CONFLICT'; else not_ok 'reusing a guest-lifecycle idempotency key with a different guest is rejected with IDEMPOTENCY_CONFLICT'; fi

if env TERNUX_STATE_DIR="$TMP/state-guest-idempotent-poststate" HOME="$TMP/home-guest-idempotent-poststate" TMPDIR="$TMP/tmp-guest-idempotent-poststate" bash -c '
  . "$1/lib/manager.sh"
  tnx_has_cmd(){ [ "$1" = proot-distro ] || command -v "$1" >/dev/null 2>&1; }
  proot-distro(){ printf "debian\n"; }
  calls="$TERNUX_STATE_DIR/stop-calls"
  running_flag="$TERNUX_STATE_DIR/running-flag"
  printf "debian\n" > "$running_flag"
  _tnx_running_guest_sessions(){ [ -s "$running_flag" ] && cat "$running_flag" || true; }
  pgrep(){ return 1; }
  # A real stop flips the guest to not-running, which changes its plan_id --
  # replaying the original key+plan afterward must not re-validate that now-
  # superseded plan (it should return the cached result before ever reaching
  # the plan-staleness check again).
  tnx_cmd_stop_impl(){ printf x >> "$calls"; : > "$running_flag"; printf "stopped\n"; }
  plan="$(TERNUX_JSON=1 tnx_cmd_manager guests | python3 -c "import json,sys; print(next(g[\"plan_id\"] for g in json.load(sys.stdin)[\"guests\"] if g[\"name\"]==\"debian\"))")" || exit 1
  key="aaaaaaaaaaaaaaaaaaaaaaaa"
  first="$(tnx_cmd_manager guest stop debian "$plan" --idempotency-key "$key")" || exit 1
  [ ! -s "$running_flag" ] || exit 1
  second="$(tnx_cmd_manager guest stop debian "$plan" --idempotency-key "$key")" || exit 1
  [ "$first" = "$second" ] || exit 1
  [ "$(wc -c < "$calls")" -eq 1 ]
' _ "$ROOT" >/dev/null 2>&1
then ok 'replaying a guest-lifecycle idempotency key after the operation changed guest state still returns the cached result, not PLAN_STALE'; else not_ok 'replaying a guest-lifecycle idempotency key after the operation changed guest state still returns the cached result, not PLAN_STALE'; fi

if env TERNUX_STATE_DIR="$TMP/state-guest-uninstall" HOME="$TMP/home-guest-uninstall" TMPDIR="$TMP/tmp-guest-uninstall" bash -c '
  . "$1/lib/manager.sh"
  tnx_has_cmd(){ [ "$1" = proot-distro ] || command -v "$1" >/dev/null 2>&1; }
  proot-distro(){
    case "$1" in
      list) printf "debian\n" ;;
      remove) printf x >> "$TERNUX_STATE_DIR/remove-calls"; return 0 ;;
      ps) return 0 ;;
      *) return 1 ;;
    esac
  }
  # _tnx_uninstall_container calls the real tnx_cmd_stop (lib/uninstall.sh
  # lazily re-sources lib/desktop.sh at call time, which would clobber a
  # tnx_cmd_stop_impl override defined before that point anyway) -- with no
  # live managed session in this sandbox it safely no-ops, so this only
  # asserts the parts this slice actually owns: the container is removed
  # and Ternux forgets the guest.
  _tnx_running_guest_sessions(){ :; }
  pgrep(){ return 1; }
  tnx_distro_state_set debian status ready || exit 1
  plan="$(TERNUX_JSON=1 tnx_cmd_manager guests | python3 -c "import json,sys; print(next(g[\"plan_id\"] for g in json.load(sys.stdin)[\"guests\"] if g[\"name\"]==\"debian\"))")" || exit 1
  tnx_cmd_manager guest uninstall debian "$plan" >/dev/null || exit 1
  [ -e "$TERNUX_STATE_DIR/remove-calls" ] || exit 1
  [ "$(tnx_distro_state_get debian status)" = uninstalled ]
' _ "$ROOT" >/dev/null 2>&1
then ok 'guest uninstall removes a registered container and marks its Ternux state uninstalled'; else not_ok 'guest uninstall removes a registered container and marks its Ternux state uninstalled'; fi

if env TERNUX_STATE_DIR="$TMP/state-guest-uninstall-stale" HOME="$TMP/home-guest-uninstall-stale" TMPDIR="$TMP/tmp-guest-uninstall-stale" bash -c '
  . "$1/lib/manager.sh"
  tnx_has_cmd(){ [ "$1" = proot-distro ] || command -v "$1" >/dev/null 2>&1; }
  proot-distro(){ [ "$1" = list ] && printf "debian\n" || return 1; }
  TNX_MANAGER_GUESTS=(debian)
  _tnx_running_guest_sessions(){ :; }
  pgrep(){ return 1; }
  tnx_distro_state_set debian status ready || exit 1
  stale="sha256:$(printf 0 | sha256sum | awk "{print \$1}")"
  output="$(TERNUX_JSON=1 tnx_cmd_manager guest uninstall debian "$stale" 2>&1)" && exit 1
  [ "$(tnx_distro_state_get debian status)" = ready ] || exit 1
  printf "%s" "$output" | python3 -c "import json,sys; d=json.load(sys.stdin); assert d[\"code\"]==\"PLAN_STALE\""
' _ "$ROOT" >/dev/null 2>&1
then ok 'stale plan rejects guest uninstall with PLAN_STALE and leaves the guest untouched'; else not_ok 'stale plan rejects guest uninstall with PLAN_STALE and leaves the guest untouched'; fi

if env TERNUX_STATE_DIR="$TMP/state-guest-uninstall-unregistered" HOME="$TMP/home-guest-uninstall-unregistered" TMPDIR="$TMP/tmp-guest-uninstall-unregistered" bash -c '
  . "$1/lib/manager.sh"
  tnx_has_cmd(){ [ "$1" = proot-distro ] || command -v "$1" >/dev/null 2>&1; }
  proot-distro(){
    case "$1" in
      list) printf "rogue\n" ;;
      remove) printf x >> "$TERNUX_STATE_DIR/remove-calls"; return 0 ;;
      *) return 1 ;;
    esac
  }
  _tnx_running_guest_sessions(){ :; }
  pgrep(){ return 1; }
  plan="$(TERNUX_JSON=1 tnx_cmd_manager guests | python3 -c "import json,sys; print(next(g[\"plan_id\"] for g in json.load(sys.stdin)[\"guests\"] if g[\"name\"]==\"rogue\"))")" || exit 1
  tnx_cmd_manager guest uninstall rogue "$plan" >/dev/null 2>&1 && exit 1
  [ ! -e "$TERNUX_STATE_DIR/remove-calls" ]
' _ "$ROOT" >/dev/null 2>&1
then ok 'guest uninstall refuses an unregistered PRoot guest Ternux never installed'; else not_ok 'guest uninstall refuses an unregistered PRoot guest Ternux never installed'; fi

if env TERNUX_STATE_DIR="$TMP/state-guest-uninstall-replay" HOME="$TMP/home-guest-uninstall-replay" TMPDIR="$TMP/tmp-guest-uninstall-replay" bash -c '
  . "$1/lib/manager.sh"
  tnx_has_cmd(){ [ "$1" = proot-distro ] || command -v "$1" >/dev/null 2>&1; }
  calls="$TERNUX_STATE_DIR/remove-calls"
  removed=0
  proot-distro(){
    case "$1" in
      list) [ "$removed" -eq 1 ] && printf "" || printf "debian\n" ;;
      remove) printf x >> "$calls"; removed=1; return 0 ;;
      ps) return 0 ;;
      *) return 1 ;;
    esac
  }
  _tnx_running_guest_sessions(){ :; }
  pgrep(){ return 1; }
  tnx_distro_state_set debian status ready || exit 1
  plan="$(TERNUX_JSON=1 tnx_cmd_manager guests | python3 -c "import json,sys; print(next(g[\"plan_id\"] for g in json.load(sys.stdin)[\"guests\"] if g[\"name\"]==\"debian\"))")" || exit 1
  key="aaaaaaaaaaaaaaaaaaaaaaaa"
  first="$(tnx_cmd_manager guest uninstall debian "$plan" --idempotency-key "$key")" || exit 1
  second="$(tnx_cmd_manager guest uninstall debian "$plan" --idempotency-key "$key")" || exit 1
  [ "$first" = "$second" ] || exit 1
  [ "$(wc -c < "$calls")" -eq 1 ]
' _ "$ROOT" >/dev/null 2>&1
then ok 'replaying a guest-uninstall idempotency key after the guest is gone still returns the cached result without removing twice'; else not_ok 'replaying a guest-uninstall idempotency key after the guest is gone still returns the cached result without removing twice'; fi

if env TERNUX_STATE_DIR="$TMP/state-guest-install" HOME="$TMP/home-guest-install" TMPDIR="$TMP/tmp-guest-install" bash -c '
  . "$1/lib/manager.sh"
  . "$1/lib/phases.sh"
  calls="$TERNUX_STATE_DIR/install-calls"
  tnx_install(){ printf "%s\n" "$*" >> "$calls"; return 0; }
  printf "start\nsudo\n" | tnx_cmd_manager guest install alpine --passwords-stdin >/dev/null || exit 1
  [ "$(cat "$calls")" = "--distro alpine --resume --yes" ]
' _ "$ROOT" >/dev/null 2>&1
then ok 'guest install wraps tx install --distro NAME --resume --yes'; else not_ok 'guest install wraps tx install --distro NAME --resume --yes'; fi

if env TERNUX_STATE_DIR="$TMP/state-guest-install-invalid" HOME="$TMP/home-guest-install-invalid" TMPDIR="$TMP/tmp-guest-install-invalid" bash -c '
  . "$1/lib/manager.sh"
  tnx_install(){ printf "should not run\n" >> "$TERNUX_STATE_DIR/install-calls"; return 0; }
  if tnx_cmd_manager guest install "Not-Valid" >/dev/null 2>&1; then exit 1; fi
  [ ! -e "$TERNUX_STATE_DIR/install-calls" ]
' _ "$ROOT" >/dev/null 2>&1
then ok 'guest install rejects a malformed distro name before tnx_install ever runs'; else not_ok 'guest install rejects a malformed distro name before tnx_install ever runs'; fi

if env TERNUX_STATE_DIR="$TMP/state-guest-install-replay" HOME="$TMP/home-guest-install-replay" TMPDIR="$TMP/tmp-guest-install-replay" bash -c '
  . "$1/lib/manager.sh"
  . "$1/lib/phases.sh"
  calls="$TERNUX_STATE_DIR/install-calls"
  tnx_install(){ printf x >> "$calls"; return 0; }
  key="bbbbbbbbbbbbbbbbbbbbbbbb"
  first="$(printf "start\nsudo\n" | tnx_cmd_manager guest install alpine --passwords-stdin --idempotency-key "$key")" || exit 1
  second="$(printf "start\nsudo\n" | tnx_cmd_manager guest install alpine --passwords-stdin --idempotency-key "$key")" || exit 1
  [ "$first" = "$second" ] || exit 1
  [ "$(wc -c < "$calls")" -eq 1 ]
' _ "$ROOT" >/dev/null 2>&1
then ok 'replaying a guest-install idempotency key returns the cached result without installing twice'; else not_ok 'replaying a guest-install idempotency key returns the cached result without installing twice'; fi

mkdir -p "$TMP/prefix-install-job-kind"
if env TERNUX_STATE_DIR="$TMP/state-install-job-kind" HOME="$TMP/home-install-job-kind" PREFIX="$TMP/prefix-install-job-kind" TMPDIR="$TMP/tmp-install-job-kind" bash -c '
  job="$(python3 "$1/lib/control_center.py" job-create --kind guest.install --guest alpine | python3 -c "import json,sys; print(json.load(sys.stdin)[\"id\"])")" || exit 1
  status="$(python3 "$1/lib/control_center.py" job-status "$job")" || exit 1
  printf "%s" "$status" | python3 -c "import json,sys; v=json.load(sys.stdin); assert v[\"found\"] and v[\"job\"][\"state\"]==\"QUEUED\" and v[\"job\"][\"kind\"]==\"guest.install\" and v[\"job\"][\"guest\"]==\"alpine\""
' _ "$ROOT"; then ok "the durable job store accepts guest.install as a valid kind"; else not_ok "the durable job store accepts guest.install as a valid kind"; fi
# Note: unlike guest start/stop/restart --background (which relaunches a
# fast, safe-to-fail action), exercising tx manager guest install --background
# end-to-end here would relaunch a real, detached `tx install` subprocess
# that could actually start downloading packages in this test sandbox --
# the job-store/kind-acceptance path above and the direct-wrap test earlier
# already cover what this slice owns without that real-world side effect.

if env TERNUX_STATE_DIR="$TMP/state-guest-idempotent-race" HOME="$TMP/home-guest-idempotent-race" TMPDIR="$TMP/tmp-guest-idempotent-race" bash -c '
  . "$1/lib/manager.sh"
  tnx_has_cmd(){ [ "$1" = proot-distro ] || command -v "$1" >/dev/null 2>&1; }
  proot-distro(){ printf "debian\n"; }
  calls="$TERNUX_STATE_DIR/stop-calls"
  tnx_cmd_stop_impl(){ sleep 0.3; printf x >> "$calls"; printf "stopped\n"; }
  _tnx_running_guest_sessions(){ printf "debian\n"; }
  pgrep(){ return 1; }
  plan="$(TERNUX_JSON=1 tnx_cmd_manager guests | python3 -c "import json,sys; print(next(g[\"plan_id\"] for g in json.load(sys.stdin)[\"guests\"] if g[\"name\"]==\"debian\"))")" || exit 1
  key="aaaaaaaaaaaaaaaaaaaaaaaa"
  out1="$TERNUX_STATE_DIR/out1" out2="$TERNUX_STATE_DIR/out2"
  tnx_cmd_manager guest stop debian "$plan" --idempotency-key "$key" > "$out1" &
  pid1=$!
  tnx_cmd_manager guest stop debian "$plan" --idempotency-key "$key" > "$out2" &
  pid2=$!
  wait "$pid1" "$pid2"
  [ "$(cat "$out1")" = "$(cat "$out2")" ] || exit 1
  [ "$(wc -c < "$calls")" -eq 1 ]
' _ "$ROOT" >/dev/null 2>&1
then ok 'two concurrent requests sharing a guest-lifecycle idempotency key collapse into exactly one real call'; else not_ok 'two concurrent requests sharing a guest-lifecycle idempotency key collapse into exactly one real call'; fi

if env TERNUX_STATE_DIR="$TMP/state-guest-idempotent-record-fail" HOME="$TMP/home-guest-idempotent-record-fail" TMPDIR="$TMP/tmp-guest-idempotent-record-fail" bash -c '
  . "$1/lib/manager.sh"
  tnx_has_cmd(){ [ "$1" = proot-distro ] || command -v "$1" >/dev/null 2>&1; }
  proot-distro(){ printf "debian\n"; }
  calls="$TERNUX_STATE_DIR/stop-calls"
  tnx_cmd_stop_impl(){ printf x >> "$calls"; printf "stopped\n"; }
  _tnx_running_guest_sessions(){ printf "debian\n"; }
  pgrep(){ return 1; }
  # Simulate a storage failure writing the idempotency record after the real
  # operation already succeeded: the call must fail closed with a distinct
  # error instead of reporting the normal success text it cannot actually
  # guarantee a safe replay for.
  _tnx_manager_idempotency_write_record_locked(){ return 1; }
  plan="$(TERNUX_JSON=1 tnx_cmd_manager guests | python3 -c "import json,sys; print(next(g[\"plan_id\"] for g in json.load(sys.stdin)[\"guests\"] if g[\"name\"]==\"debian\"))")" || exit 1
  key="aaaaaaaaaaaaaaaaaaaaaaaa"
  output="$(TERNUX_JSON=1 tnx_cmd_manager guest stop debian "$plan" --idempotency-key "$key" 2>&1)" && exit 1
  [ "$(wc -c < "$calls")" -eq 1 ] || exit 1
  printf "%s" "$output" | python3 -c "import json,sys; d=json.load(sys.stdin); assert d[\"code\"]==\"IDEMPOTENCY_RECORD_FAILED\""
' _ "$ROOT" >/dev/null 2>&1
then ok 'a failed idempotency record write fails closed instead of reporting unguaranteed success'; else not_ok 'a failed idempotency record write fails closed instead of reporting unguaranteed success'; fi

if env TERNUX_STATE_DIR="$TMP/state-plan-id" HOME="$TMP/home-plan-id" TMPDIR="$TMP/tmp-plan-id" bash -c '
  . "$1/lib/manager.sh"
  tnx_distro_state_set debian display 0 || exit 1
  TNX_MANAGER_GUESTS=(debian)
  _tnx_running_guest_sessions(){ :; }
  pgrep(){ return 1; }
  first="$(TERNUX_JSON=1 tnx_manager_displays_json)" || exit 1
  second="$(TERNUX_JSON=1 tnx_manager_displays_json)" || exit 1
  tnx_distro_state_set debian display 4 || exit 1
  changed="$(TERNUX_JSON=1 tnx_manager_displays_json)" || exit 1
  printf "%s\n---SECOND---\n%s\n---CHANGED---\n%s\n" "$first" "$second" "$changed"
' _ "$ROOT" > "$TMP/displays-plan-id" 2>/dev/null && python3 - "$TMP/displays-plan-id" <<'PY2'
import json,sys
first,rest=open(sys.argv[1]).read().split('\n---SECOND---\n')
second,changed=rest.split('\n---CHANGED---\n')
a=json.loads(first)['migration_preview']['plan_id']
b=json.loads(second)['migration_preview']['plan_id']
c=json.loads(changed)['migration_preview']['plan_id']
assert a==b and a!=c
PY2
then ok 'display plan IDs are stable for unchanged state and change when saved assignments change'; else not_ok 'display plan IDs are stable for unchanged state and change when saved assignments change'; fi

if env TERNUX_STATE_DIR="$TMP/state-other-active" HOME="$TMP/home-other-active" TMPDIR="$TMP/tmp-other-active" bash -c '
  . "$1/lib/manager.sh"
  tnx_has_cmd(){ [ "$1" = proot-distro ]; }
  proot-distro(){ printf "debian\nubuntu\n"; }
  _tnx_running_guest_sessions(){ printf "ubuntu\n"; }
  pgrep(){ return 1; }
  tnx_distro_state_set debian display 0 || exit 1
  tnx_distro_state_set ubuntu display 2 || exit 1
  tnx_workspace_registry_update debian STOPPED 0 || exit 1
  tnx_workspace_registry_update ubuntu READY 2 || exit 1
  TERNUX_JSON=1 tnx_cmd_manager displays
' _ "$ROOT" > "$TMP/displays-other-active" 2>/dev/null && python3 - "$TMP/displays-other-active" <<'PY'
import json,sys
obj=json.load(open(sys.argv[1])); guests={item['name']:item for item in obj['guests']}
assert guests['debian']['running'] is False
assert guests['debian']['migration_blockers']==['other-active-session']
assert obj['migration_preview']['ready_to_execute'] is False
PY
then ok 'display migration plan blocks while a different managed desktop retains the shared lock'; else not_ok 'display migration plan blocks while a different managed desktop retains the shared lock'; fi

if env TERNUX_STATE_DIR="$TMP/state-collisions" HOME="$TMP/home-collisions" TMPDIR="$TMP/collision-tmp" bash -c '
  mkdir -p "$TMPDIR/.X11-unix"
  : > "$TMPDIR/.X11-unix/X0"; : > "$TMPDIR/.X11-unix/X1"; : > "$TMPDIR/.X4-lock"
  . "$1/lib/manager.sh"
  tnx_has_cmd(){ [ "$1" = proot-distro ]; }
  proot-distro(){ printf "debian\nubuntu\nalpine\n"; }
  _tnx_running_guest_sessions(){ printf "debian\nubuntu\nalpine\n"; }
  pgrep(){ [[ "${2:-}" == *" :2("* ]]; }
  tnx_distro_state_set debian display 0 || exit
  tnx_distro_state_set ubuntu display 1 || exit
  tnx_distro_state_set alpine display 2 || exit
  TERNUX_JSON=1 tnx_cmd_manager displays
' _ "$ROOT" > "$TMP/displays-collisions" 2>/dev/null && python3 - "$TMP/displays-collisions" <<'PY'
import json,sys
obj=json.load(open(sys.argv[1])); guests={item['name']:item for item in obj['guests']}
assert obj['native_display']==0 and obj['native_occupied'] is True
assert obj['native_lock_present'] is False
assert guests['debian']['current_display']==0 and guests['debian']['target_display']==1
assert guests['debian']['target_socket_present'] is True and guests['debian']['target_conflict'] is True
assert guests['debian']['migration_action']=='move' and guests['debian']['migration_blockers']==['active-session','target-conflict']
assert guests['debian']['target_owner'] == 'ubuntu' and guests['debian']['target_owner_kind'] == 'active-guest-assignment'
assert guests['ubuntu']['target_display']==2 and guests['ubuntu']['target_server_running'] is True
assert guests['ubuntu']['target_conflict'] is True
assert guests['ubuntu']['target_owner'] == 'alpine' and guests['ubuntu']['target_owner_kind'] == 'active-guest-assignment'
assert guests['alpine']['current_display']==2 and guests['alpine']['target_display']==4
assert guests['alpine']['target_lock_present'] is True
assert guests['alpine']['migration_required'] is True and guests['alpine']['target_conflict'] is True
assert guests['alpine']['migration_blockers']==['active-session','target-conflict']
assert guests['alpine']['target_owner'] is None and guests['alpine']['target_owner_kind'] == 'unidentified'
PY
then ok 'display snapshot identifies occupied targets and required migration without changing assignments'; else not_ok 'display snapshot identifies occupied targets and required migration without changing assignments'; fi

if env TERNUX_STATE_DIR="$TMP/state-owner-ambiguous" HOME="$TMP/home-owner-ambiguous" TMPDIR="$TMP/tmp-owner-ambiguous" bash -c '
  mkdir -p "$TMPDIR/.X11-unix"; : > "$TMPDIR/.X11-unix/X1"
  . "$1/lib/manager.sh"
  tnx_has_cmd(){ [ "$1" = proot-distro ]; }
  proot-distro(){ printf "debian\nubuntu\nalpine\n"; }
  _tnx_running_guest_sessions(){ printf "ubuntu\nalpine\n"; }
  pgrep(){ return 1; }
  tnx_distro_state_set debian display 0 || exit
  tnx_distro_state_set ubuntu display 1 || exit
  tnx_distro_state_set alpine display 1 || exit
  TERNUX_JSON=1 tnx_cmd_manager displays
' _ "$ROOT" > "$TMP/displays-owner-ambiguous" 2>/dev/null && python3 - "$TMP/displays-owner-ambiguous" <<'PY'
import json,sys
obj=json.load(open(sys.argv[1])); debian=next(x for x in obj['guests'] if x['name']=='debian')
assert debian['target_conflict'] is True
assert debian['target_owner'] is None and debian['target_owner_kind']=='unidentified'
PY
then ok 'ambiguous display ownership is reported without selecting a guest'; else not_ok 'ambiguous display ownership is reported without selecting a guest'; fi

if env TERNUX_STATE_DIR="$TMP/state-invalid-registry" HOME="$TMP/home-invalid-registry" TMPDIR="$TMP/tmp-invalid-registry" bash -c '
  . "$1/lib/manager.sh"
  tnx_distro_state_set debian display 0 || exit 1
  registry="$(tnx_workspace_registry_path)"
  printf "corrupt\n" > "$registry"
  TNX_MANAGER_GUESTS=(debian)
  _tnx_running_guest_sessions(){ :; }
  pgrep(){ return 1; }
  TERNUX_JSON=1 tnx_manager_displays_json
  [ "$(tnx_distro_state_get debian display)" = 0 ] || exit 1
  [ "$(cat "$registry")" = corrupt ] || exit 1
' _ "$ROOT" > "$TMP/displays-invalid-registry" 2>/dev/null && python3 - "$TMP/displays-invalid-registry" <<'PY'
import json,sys
obj=json.load(open(sys.argv[1])); guest=obj['guests'][0]
assert guest['migration_action']=='move'
assert guest['registry_lifecycle']=='invalid'
assert guest['migration_blockers']==['invalid-registry']
assert obj['migration_preview']['ready_to_execute'] is False
PY
then ok 'migration preview blocks malformed registry without modifying assignments or registry'; else not_ok 'migration preview blocks malformed registry without modifying assignments or registry'; fi

if env TERNUX_STATE_DIR="$TMP/state-registry-mismatch" HOME="$TMP/home-registry-mismatch" TMPDIR="$TMP/tmp-registry-mismatch" bash -c '
  . "$1/lib/manager.sh"
  tnx_distro_state_set debian display 0 || exit 1
  tnx_workspace_registry_update debian STOPPED 1 || exit 1
  TNX_MANAGER_GUESTS=(debian)
  _tnx_running_guest_sessions(){ :; }
  pgrep(){ return 1; }
  TERNUX_JSON=1 tnx_manager_displays_json
  [ "$(tnx_distro_state_get debian display)" = 0 ] || exit 1
  [ "$(tnx_workspace_registry_get debian display)" = 1 ] || exit 1
' _ "$ROOT" > "$TMP/displays-registry-mismatch" 2>/dev/null && python3 - "$TMP/displays-registry-mismatch" <<'PY'
import json,sys
obj=json.load(open(sys.argv[1])); guest=obj['guests'][0]
assert guest['migration_action']=='move'
assert guest['migration_blockers']==['registry-mismatch']
assert guest['current_display']==0 and guest['registry_display']==1
PY
then ok 'migration preview blocks profile/registry mismatch without reconciling either source'; else not_ok 'migration preview blocks profile/registry mismatch without reconciling either source'; fi

if env TERNUX_STATE_DIR="$TMP/state-migration-apply" HOME="$TMP/home-migration-apply" TMPDIR="$TMP/tmp-migration-apply" bash -c '
  . "$1/lib/manager.sh"
  tnx_has_cmd(){ [ "$1" = proot-distro ] || command -v "$1" >/dev/null 2>&1; }
  proot-distro(){ printf "debian\n"; }
  _tnx_running_guest_sessions(){ :; }
  pgrep(){ return 1; }
  tnx_distro_state_set debian display 0 || exit 1
  tnx_workspace_registry_update debian STOPPED 0 || exit 1
  tnx_manager_load_guests || exit 1
  TERNUX_JSON=1 tnx_manager_displays_json >/dev/null || exit 1
  [ "$(tnx_cmd_manager migrate --apply "sha256:$TNX_MANAGER_PLAN_ID")" ] || exit 1
  [ "$(tnx_distro_state_get debian display)" = 1 ] || exit 1
  [ "$(tnx_workspace_registry_get debian display)" = 1 ] || exit 1
  [ "$(tnx_workspace_registry_get debian lifecycle)" = STOPPED ] || exit 1
  [ ! -d "$TERNUX_STATE_DIR/migrations" ] || [ -z "$(ls -A "$TERNUX_STATE_DIR/migrations")" ]
' _ "$ROOT" >/dev/null 2>&1
then ok 'explicit migration apply updates a stopped guest profile and registry together'; else not_ok 'explicit migration apply updates a stopped guest profile and registry together'; fi

if env TERNUX_STATE_DIR="$TMP/state-migration-stale" HOME="$TMP/home-migration-stale" TMPDIR="$TMP/tmp-migration-stale" bash -c '
  . "$1/lib/manager.sh"
  tnx_has_cmd(){ [ "$1" = proot-distro ] || command -v "$1" >/dev/null 2>&1; }
  proot-distro(){ printf "debian\n"; }
  _tnx_running_guest_sessions(){ :; }
  pgrep(){ return 1; }
  tnx_distro_state_set debian display 0 || exit 1
  tnx_manager_load_guests || exit 1
  TERNUX_JSON=1 tnx_manager_displays_json >/dev/null || exit 1
  old="sha256:$TNX_MANAGER_PLAN_ID"
  tnx_distro_state_set debian display 4 || exit 1
  if tnx_cmd_manager migrate --apply "$old"; then exit 1; fi
  [ "$(tnx_distro_state_get debian display)" = 4 ]
' _ "$ROOT" >/dev/null 2>&1
then ok 'stale migration plan is refused without changing the profile'; else not_ok 'stale migration plan is refused without changing the profile'; fi

if env TERNUX_STATE_DIR="$TMP/state-migration-idempotent" HOME="$TMP/home-migration-idempotent" TMPDIR="$TMP/tmp-migration-idempotent" bash -c '
  . "$1/lib/manager.sh"
  tnx_has_cmd(){ [ "$1" = proot-distro ] || command -v "$1" >/dev/null 2>&1; }
  proot-distro(){ printf "debian\n"; }
  _tnx_running_guest_sessions(){ :; }
  pgrep(){ return 1; }
  tnx_distro_state_set debian display 0 || exit 1
  tnx_workspace_registry_update debian STOPPED 0 || exit 1
  tnx_manager_load_guests || exit 1
  TERNUX_JSON=1 tnx_manager_displays_json >/dev/null || exit 1
  plan="sha256:$TNX_MANAGER_PLAN_ID"
  key="aaaaaaaaaaaaaaaaaaaaaaaa"
  first="$(tnx_cmd_manager migrate --apply "$plan" --idempotency-key "$key")" || exit 1
  # A successful apply moves debian onto its new display, which changes the
  # overall migration plan_id -- replaying the original plan afterward must
  # still return the cached result instead of hitting that fresh staleness.
  [ "$(tnx_distro_state_get debian display)" != 0 ] || exit 1
  second="$(tnx_cmd_manager migrate --apply "$plan" --idempotency-key "$key")" || exit 1
  [ "$first" = "$second" ]
' _ "$ROOT" >/dev/null 2>&1
then ok 'replaying a migration idempotency key after a successful apply still returns the cached result, not a fresh staleness error'; else not_ok 'replaying a migration idempotency key after a successful apply still returns the cached result, not a fresh staleness error'; fi

if env TERNUX_STATE_DIR="$TMP/state-migration-conflict" HOME="$TMP/home-migration-conflict" TMPDIR="$TMP/tmp-migration-conflict" bash -c '
  . "$1/lib/manager.sh"
  tnx_has_cmd(){ [ "$1" = proot-distro ] || command -v "$1" >/dev/null 2>&1; }
  proot-distro(){ printf "debian\nalpine\n"; }
  _tnx_running_guest_sessions(){ :; }
  pgrep(){ return 1; }
  tnx_distro_state_set debian display 0 || exit 1
  tnx_distro_state_set alpine display 5 || exit 1
  tnx_workspace_registry_update debian STOPPED 0 || exit 1
  tnx_workspace_registry_update alpine STOPPED 5 || exit 1
  tnx_manager_load_guests || exit 1
  TERNUX_JSON=1 tnx_manager_displays_json >/dev/null || exit 1
  plan="sha256:$TNX_MANAGER_PLAN_ID"
  key="aaaaaaaaaaaaaaaaaaaaaaaa"
  tnx_cmd_manager migrate --apply "$plan" --idempotency-key "$key" >/dev/null || exit 1
  tnx_manager_load_guests || exit 1
  TERNUX_JSON=1 tnx_manager_displays_json >/dev/null || exit 1
  plan2="sha256:$TNX_MANAGER_PLAN_ID"
  [ "$plan" != "$plan2" ] || exit 1
  output="$(TERNUX_JSON=1 tnx_cmd_manager migrate --apply "$plan2" --idempotency-key "$key" 2>&1)" && exit 1
  printf "%s" "$output" | python3 -c "import json,sys; d=json.load(sys.stdin); assert d[\"code\"]==\"IDEMPOTENCY_CONFLICT\""
' _ "$ROOT" >/dev/null 2>&1
then ok 'reusing a migration idempotency key with a different plan is rejected with IDEMPOTENCY_CONFLICT'; else not_ok 'reusing a migration idempotency key with a different plan is rejected with IDEMPOTENCY_CONFLICT'; fi

if env TERNUX_STATE_DIR="$TMP/state-migration-race" HOME="$TMP/home-migration-race" TMPDIR="$TMP/tmp-migration-race" bash -c '
  . "$1/lib/manager.sh"
  tnx_has_cmd(){ [ "$1" = proot-distro ] || command -v "$1" >/dev/null 2>&1; }
  proot-distro(){ printf "debian\n"; }
  _tnx_running_guest_sessions(){ :; }
  pgrep(){ return 1; }
  calls="$TERNUX_STATE_DIR/apply-calls"
  tnx_distro_state_set debian display 0 || exit 1
  tnx_workspace_registry_update debian STOPPED 0 || exit 1
  tnx_manager_load_guests || exit 1
  TERNUX_JSON=1 tnx_manager_displays_json >/dev/null || exit 1
  plan="sha256:$TNX_MANAGER_PLAN_ID"
  key="aaaaaaaaaaaaaaaaaaaaaaaa"
  eval "$(declare -f tnx_workspace_registry_update | sed "1s/.*/_tnx_orig_registry_update()/")"
  tnx_workspace_registry_update(){ sleep 0.3; printf x >> "$calls"; _tnx_orig_registry_update "$@"; }
  out1="$TERNUX_STATE_DIR/out1" out2="$TERNUX_STATE_DIR/out2"
  tnx_cmd_manager migrate --apply "$plan" --idempotency-key "$key" > "$out1" &
  pid1=$!
  tnx_cmd_manager migrate --apply "$plan" --idempotency-key "$key" > "$out2" &
  pid2=$!
  wait "$pid1" "$pid2"
  [ "$(cat "$out1")" = "$(cat "$out2")" ] || exit 1
  [ "$(wc -c < "$calls")" -eq 1 ]
' _ "$ROOT" >/dev/null 2>&1
then ok 'two concurrent requests sharing a migration idempotency key collapse into exactly one real apply'; else not_ok 'two concurrent requests sharing a migration idempotency key collapse into exactly one real apply'; fi

if env TERNUX_STATE_DIR="$TMP/state-migration-lock" HOME="$TMP/home-migration-lock" TMPDIR="$TMP/tmp-migration-lock" bash -c '
  . "$1/lib/manager.sh"
  tnx_has_cmd(){ [ "$1" = proot-distro ] || command -v "$1" >/dev/null 2>&1; }
  proot-distro(){ printf "debian\n"; }
  _tnx_running_guest_sessions(){ :; }
  pgrep(){ return 1; }
  tnx_distro_state_set debian display 0 || exit 1
  tnx_workspace_registry_update debian STOPPED 0 || exit 1
  tnx_manager_load_guests || exit 1
  TERNUX_JSON=1 tnx_manager_displays_json >/dev/null || exit 1
  plan="sha256:$TNX_MANAGER_PLAN_ID"
  exec 8<"$TERNUX_STATE_DIR"
  flock -s 8 || exit 1
  if tnx_cmd_manager migrate --apply "$plan"; then exit 1; fi
  [ "$(tnx_distro_state_get debian display)" = 0 ]
' _ "$ROOT" >/dev/null 2>&1
then ok 'migration fails fast without writes while a managed start/stop holds the shared lock'; else not_ok 'migration fails fast without writes while a managed start/stop holds the shared lock'; fi

if env TERNUX_STATE_DIR="$TMP/state-migration-active" HOME="$TMP/home-migration-active" TMPDIR="$TMP/tmp-migration-active" bash -c '
  . "$1/lib/manager.sh"
  tnx_has_cmd(){ [ "$1" = proot-distro ] || command -v "$1" >/dev/null 2>&1; }
  proot-distro(){ printf "debian\n"; }
  _tnx_running_guest_sessions(){ printf "debian\n"; }
  pgrep(){ return 1; }
  tnx_distro_state_set debian display 0 || exit 1
  tnx_workspace_registry_update debian STOPPED 0 || exit 1
  tnx_manager_load_guests || exit 1
  TERNUX_JSON=1 tnx_manager_displays_json >/dev/null || exit 1
  [ "$TNX_MANAGER_PLAN_BLOCKED" = true ] || exit 1
  [ "${TNX_MANAGER_BLOCKED_NAMES[0]}" = debian ] || exit 1
  if tnx_cmd_manager migrate --apply "sha256:$TNX_MANAGER_PLAN_ID"; then exit 1; fi
  [ "$(tnx_distro_state_get debian display)" = 0 ]
' _ "$ROOT" >/dev/null 2>&1
then ok 'active managed desktop blocks migration and preserves its saved display'; else not_ok 'active managed desktop blocks migration and preserves its saved display'; fi

if env TERNUX_STATE_DIR="$TMP/state-migration-rollback" HOME="$TMP/home-migration-rollback" TMPDIR="$TMP/tmp-migration-rollback" bash -c '
  . "$1/lib/manager.sh"
  tnx_has_cmd(){ [ "$1" = proot-distro ] || command -v "$1" >/dev/null 2>&1; }
  proot-distro(){ printf "debian\n"; }
  _tnx_running_guest_sessions(){ :; }
  pgrep(){ return 1; }
  tnx_distro_state_set debian display 0 || exit 1
  tnx_workspace_registry_update debian STOPPED 0 || exit 1
  tnx_manager_load_guests || exit 1
  TERNUX_JSON=1 tnx_manager_displays_json >/dev/null || exit 1
  plan="sha256:$TNX_MANAGER_PLAN_ID"
  tnx_workspace_registry_update(){ return 1; }
  if tnx_cmd_manager migrate --apply "$plan"; then exit 1; fi
  [ "$(tnx_distro_state_get debian display)" = 0 ] || exit 1
  [ "$(cat "$(tnx_workspace_registry_path)" | tail -n 1 | cut -f3)" = 0 ]
' _ "$ROOT" >/dev/null 2>&1
then ok 'registry write failure rolls the profile back to its original assignment'; else not_ok 'registry write failure rolls the profile back to its original assignment'; fi

if env TERNUX_STATE_DIR="$TMP/state-migration-recovery" HOME="$TMP/home-migration-recovery" TMPDIR="$TMP/tmp-migration-recovery" bash -c '
  . "$1/lib/manager.sh"
  tnx_distro_state_set debian display 0 || exit 1
  tnx_workspace_registry_update debian STOPPED 0 || exit 1
  journal="$TERNUX_STATE_DIR/migrations/applying-interrupted"
  mkdir -p "$journal" || exit 1
  cp "$(tnx_distro_state_dir debian)/profile" "$journal/debian.profile" || exit 1
  cp "$(tnx_workspace_registry_path)" "$journal/workspaces.tsv" || exit 1
  printf yes > "$journal/registry_existed"
  printf "debian\n" > "$journal/guests"
  printf applying > "$journal/status"
  tnx_distro_state_set debian display 1 || exit 1
  tnx_workspace_registry_update debian STOPPED 1 || exit 1
  tnx_cmd_manager migrate --recover >/dev/null || exit 1
  [ "$(tnx_distro_state_get debian display)" = 0 ] || exit 1
  [ "$(tnx_workspace_registry_get debian display)" = 0 ]
' _ "$ROOT" >/dev/null 2>&1
then ok 'interrupted migration journal restores exact profile and registry snapshots'; else not_ok 'interrupted migration journal restores exact profile and registry snapshots'; fi

if env TERNUX_STATE_DIR="$TMP/state-migration-start-guard" HOME="$TMP/home-migration-start-guard" TMPDIR="$TMP/tmp-migration-start-guard" bash -c '
  . "$1/lib/desktop.sh"
  tnx_cmd_start_impl(){ echo launched; }
  mkdir -p "$TERNUX_STATE_DIR/migrations/test"
  printf applying > "$TERNUX_STATE_DIR/migrations/test/status"
  if output="$(tnx_cmd_start debian 2>&1)"; then exit 1; fi
  [[ "$output" == *"tx migrate --recover"* ]]
' _ "$ROOT" >/dev/null 2>&1
then ok 'guest start is blocked while an interrupted migration journal needs recovery'; else not_ok 'guest start is blocked while an interrupted migration journal needs recovery'; fi

if env TERNUX_STATE_DIR="$TMP/state-errors" HOME="$TMP/home-errors" bash -c '
  . "$1/lib/manager.sh"
  run_error(){
    local output="" rc=0
    output="$(TERNUX_JSON=1 tnx_manager_dispatch "$1" cli "${@:2}")" || rc=$?
    [ "$rc" -eq 2 ] || return 1
    printf "%s\n" "$output"
  }
  run_error manager.unknown >"$2/unknown"
  run_error manager.status unexpected >"$2/arguments"
' _ "$ROOT" "$TMP" && python3 - "$TMP/unknown" "$TMP/arguments" <<'PY'
import json,sys
unknown=json.load(open(sys.argv[1])); arguments=json.load(open(sys.argv[2]))
assert unknown['code']=='UNKNOWN_OPERATION' and unknown['command']=='manager.error'
assert arguments['code']=='INVALID_ARGUMENTS' and arguments['status']=='error'
PY
then ok 'manager dispatch denies unknown operations and extra arguments with typed errors'; else not_ok 'manager dispatch denies unknown operations and extra arguments with typed errors'; fi

if env TERNUX_STATE_DIR="$TMP/state-empty" HOME="$TMP/home-empty" TMPDIR="$TMP/empty-tmp" bash -c '
  . "$1/lib/manager.sh"; tnx_has_cmd(){ return 0; }; proot-distro(){ :; }; _tnx_running_guest_sessions(){ :; }; pgrep(){ return 1; }
  output="$(TERNUX_JSON=1 tnx_cmd_manager status)" || exit
  python3 -c '\''import json,sys; x=json.loads(sys.argv[1]); assert x["installed_guest_count"]==0 and x["running_desktops"]==[]'\'' "$output"
  output="$(TERNUX_JSON=1 tnx_cmd_manager guests)" || exit
  python3 -c '\''import json,sys; x=json.loads(sys.argv[1]); assert x["count"]==0 and x["guests"]==[]'\'' "$output"
  output="$(TERNUX_JSON=1 tnx_cmd_manager displays)" || exit
  python3 -c '\''import json,sys; x=json.loads(sys.argv[1]); assert x["count"]==0 and x["guests"]==[] and x["native_display"]==0'\'' "$output"
' _ "$ROOT"; then ok 'status and guest list represent a healthy zero-guest host as empty, not failed'; else not_ok 'status and guest list represent a healthy zero-guest host as empty, not failed'; fi

if env TERNUX_STATE_DIR="$TMP/state-no-manager" HOME="$TMP/home-no-manager" bash -c '
  . "$1/lib/manager.sh"; tnx_has_cmd(){ return 1; }
  output="$(TERNUX_JSON=1 tnx_cmd_manager status)" || exit
  python3 -c '\''import json,sys; x=json.loads(sys.argv[1]); assert x["guest_manager_available"] is False and x["installed_guest_count"] is None'\'' "$output"
  if TERNUX_JSON=1 tnx_cmd_manager guests >"$2/error"; then exit 1; fi
  python3 -c '\''import json,sys; x=json.load(open(sys.argv[1])); assert x["code"]=="GUEST_MANAGER_UNAVAILABLE" and x["status"]=="error" and "timestamp" in x'\'' "$2/error"
  if TERNUX_JSON=1 tnx_cmd_manager displays >"$2/displays-error"; then exit 1; fi
  python3 -c '\''import json,sys; x=json.load(open(sys.argv[1])); assert x["command"]=="manager.displays" and x["code"]=="GUEST_MANAGER_UNAVAILABLE"'\'' "$2/displays-error"
' _ "$ROOT" "$TMP"; then ok 'missing proot-distro is distinguished from an empty guest list'; else not_ok 'missing proot-distro is distinguished from an empty guest list'; fi

if env TERNUX_STATE_DIR="$TMP/state-backup" HOME="$TMP/home-backup" bash -c '
  . "$1/lib/manager.sh"
  mkdir -p "$TERNUX_STATE_DIR/profiles" "$TERNUX_STATE_DIR/distros/debian" "$TERNUX_STATE_DIR/managed-guests"
  printf "backend=zink\n" > "$TERNUX_STATE_DIR/state"
  printf "display=0\n" > "$TERNUX_STATE_DIR/distros/debian/profile"
  printf "name=saved\n" > "$TERNUX_STATE_DIR/profiles/one"
  : > "$TERNUX_STATE_DIR/managed-guests/debian"
  TERNUX_JSON=1 tnx_cmd_manager backup
' _ "$ROOT" > "$TMP/backup-populated" 2>/dev/null && python3 - "$TMP/backup-populated" <<'PY'
import json,sys,hashlib
obj=json.load(open(sys.argv[1]))
assert obj['command']=='manager.backup' and obj['backup_count']==0 and obj['latest_backup'] is None
by_path={x['path']:x for x in obj['config_items']}
assert by_path['state']['present'] is True and by_path['state']['size']==13
assert by_path['state']['sha256']==hashlib.sha256(b'backend=zink\n').hexdigest()
assert by_path['phases']['present'] is False and by_path['phases']['sha256'] is None
assert by_path['storage-policy']['present'] is False and by_path['storage-policy']['sha256'] is None
assert by_path['distros/debian/profile']['present'] is True
assert by_path['profiles/one']['present'] is True
assert by_path['managed-guests/debian']=={'path':'managed-guests/debian','kind':'marker','present':True,'size':0,'sha256':None}
assert 'config-backups' not in by_path
PY
then ok 'backup inventory reports allowlisted config items with integrity hashes, never a backup of backups'; else not_ok 'backup inventory reports allowlisted config items with integrity hashes, never a backup of backups'; fi

if env TERNUX_STATE_DIR="$TMP/state-backup-empty" HOME="$TMP/home-backup-empty" bash -c '
  . "$1/lib/manager.sh"
  TERNUX_JSON=1 tnx_cmd_manager backup
' _ "$ROOT" > "$TMP/backup-empty" 2>/dev/null && python3 - "$TMP/backup-empty" <<'PY'
import json,sys
obj=json.load(open(sys.argv[1]))
assert obj['backup_count']==0 and all(not x['present'] for x in obj['config_items'])
PY
then ok 'backup inventory reports an empty host truthfully instead of failing'; else not_ok 'backup inventory reports an empty host truthfully instead of failing'; fi

if env PREFIX="$TMP/prefix-ssh" HOME="$TMP/home-ssh" bash -c '
  . "$1/lib/manager.sh"
  sshd(){ if [ "${1:-}" = "-T" ]; then printf "Port 2222\nListenAddress 127.0.0.1:2222\n"; else return 1; fi; }
  pgrep(){ return 1; }
  mkdir -p "$HOME/.ssh"
  printf "# comment\n\nssh-ed25519 AAAA... a@b\nssh-rsa AAAA... c@d\n" > "$HOME/.ssh/authorized_keys"
  TERNUX_JSON=1 tnx_manager_ssh
' _ "$ROOT" > "$TMP/ssh-populated" 2>/dev/null && python3 - "$TMP/ssh-populated" <<'PY'
import json,sys
obj=json.load(open(sys.argv[1]))
assert obj['command']=='manager.ssh' and obj['sshd_installed'] is True and obj['sshd_running'] is False
assert obj['config_source']=='sshd-effective' and obj['port']==2222 and obj['listen_addresses']==['127.0.0.1']
assert obj['authorized_keys_present'] is True and obj['authorized_keys_entry_count']==2
assert all(not k['public_key_present'] for k in obj['host_keys'])
assert obj['safety']=={'read_only':True,'credentials_read':False,'service_started_or_stopped':False}
PY
then ok 'ssh diagnostic reports sshd -T effective config and a redacted authorized_keys count'; else not_ok 'ssh diagnostic reports sshd -T effective config and a redacted authorized_keys count'; fi

if env PREFIX="$TMP/prefix-ssh-empty" HOME="$TMP/home-ssh-empty" bash -c '
  . "$1/lib/manager.sh"
  tnx_has_cmd(){ return 1; }
  pgrep(){ return 1; }
  TERNUX_JSON=1 tnx_manager_ssh
' _ "$ROOT" > "$TMP/ssh-empty" 2>/dev/null && python3 - "$TMP/ssh-empty" <<'PY'
import json,sys
obj=json.load(open(sys.argv[1]))
assert obj['sshd_installed'] is False and obj['sshd_running'] is False
assert obj['config_source'] is None and obj['port'] is None and obj['listen_addresses']==[]
assert obj['authorized_keys_present'] is False and obj['authorized_keys_entry_count']==0
assert all(not k['public_key_present'] for k in obj['host_keys'])
PY
then ok 'ssh diagnostic reports an sshd-less host truthfully instead of failing'; else not_ok 'ssh diagnostic reports an sshd-less host truthfully instead of failing'; fi

if env TERNUX_STATE_DIR="$TMP/state-cron" HOME="$TMP/home-cron" bash -c '
  . "$1/lib/manager.sh"
  tnx_has_cmd(){ [ "$1" = crond ] || [ "$1" = crontab ]; }
  pgrep(){ [ "$1" = -x ] && [ "$2" = crond ]; }
  crontab(){ [ "$1" = -l ] && return 0; }
  mkdir -p "$TERNUX_STATE_DIR/schedule/jobs"
  touch "$TERNUX_STATE_DIR/schedule/jobs/job1" "$TERNUX_STATE_DIR/schedule/jobs/job2"
  TERNUX_JSON=1 tnx_manager_cron
' _ "$ROOT" > "$TMP/cron-populated" 2>/dev/null && python3 - "$TMP/cron-populated" <<'PY'
import json,sys
obj=json.load(open(sys.argv[1]))
assert obj['command']=='manager.cron' and obj['cron_installed'] is True and obj['cron_running'] is True
assert obj['registry_job_count']==2 and obj['user_crontab_present'] is True
assert obj['safety']=={'read_only':True,'crontab_content_read':False,'daemon_started_or_stopped':False}
PY
then ok 'cron diagnostic reports installed/running state and a ternux-owned job count'; else not_ok 'cron diagnostic reports installed/running state and a ternux-owned job count'; fi

if env TERNUX_STATE_DIR="$TMP/state-cron-empty" HOME="$TMP/home-cron-empty" bash -c '
  . "$1/lib/manager.sh"
  tnx_has_cmd(){ return 1; }
  pgrep(){ return 1; }
  TERNUX_JSON=1 tnx_manager_cron
' _ "$ROOT" > "$TMP/cron-empty" 2>/dev/null && python3 - "$TMP/cron-empty" <<'PY'
import json,sys
obj=json.load(open(sys.argv[1]))
assert obj['cron_installed'] is False and obj['cron_running'] is False
assert obj['registry_job_count']==0 and obj['user_crontab_present'] is False
PY
then ok 'cron diagnostic reports a cron-less host truthfully instead of failing'; else not_ok 'cron diagnostic reports a cron-less host truthfully instead of failing'; fi

if env TERNUX_STATE_DIR="$TMP/state-backup-rt" HOME="$TMP/home-backup-rt" bash -c '
  . "$1/lib/manager.sh"
  mkdir -p "$TERNUX_STATE_DIR/profiles" "$TERNUX_STATE_DIR/distros/debian" "$TERNUX_STATE_DIR/distros/ubuntu" "$TERNUX_STATE_DIR/managed-guests"
  printf "backend=zink\n" > "$TERNUX_STATE_DIR/state"
  printf "core\n" > "$TERNUX_STATE_DIR/phases"
  printf "scoped\n" > "$TERNUX_STATE_DIR/storage-policy"
  printf "display=1\nstatus=ready\n" > "$TERNUX_STATE_DIR/distros/debian/profile"
  printf "display=2\n" > "$TERNUX_STATE_DIR/distros/ubuntu/profile"
  printf "name=saved\n" > "$TERNUX_STATE_DIR/profiles/one"
  : > "$TERNUX_STATE_DIR/managed-guests/debian"
  create="$(TERNUX_JSON=1 tnx_cmd_manager backup create)" || exit 1
  hash="$(printf "%s" "$create" | python3 -c "import json,sys; print(json.load(sys.stdin)[\"manifest_hash\"])")"
  # Simulate drift after the backup, including removing a guest entirely --
  # the restore must not recreate a guest that no longer exists.
  printf "backend=virgl\ncorrupted=yes\n" > "$TERNUX_STATE_DIR/state"
  printf "none\n" > "$TERNUX_STATE_DIR/storage-policy"
  printf "display=9\nstatus=broken\n" > "$TERNUX_STATE_DIR/distros/ubuntu/profile"
  rm -f "$TERNUX_STATE_DIR/profiles/one"
  rm -rf "$TERNUX_STATE_DIR/distros/debian"
  restore="$(TERNUX_JSON=1 tnx_cmd_manager backup restore --apply "$hash")" || exit 1
  printf "%s\n---STATE---\n%s\n---RESTORE---\n%s\n" "$create" "$(cat "$TERNUX_STATE_DIR/state")" "$restore"
  printf "%s" "$(cat "$TERNUX_STATE_DIR/profiles/one" 2>/dev/null)" > "$2/restored-profile-one"
  printf "%s" "$(cat "$TERNUX_STATE_DIR/storage-policy" 2>/dev/null)" > "$2/restored-storage-policy"
  ls "$TERNUX_STATE_DIR/distros" > "$2/distros-after"
' _ "$ROOT" "$TMP" > "$TMP/backup-roundtrip" 2>/dev/null && python3 - "$TMP/backup-roundtrip" "$TMP/restored-profile-one" "$TMP/distros-after" "$TMP/restored-storage-policy" <<'PY'
import sys
create,rest=open(sys.argv[1]).read().split('\n---STATE---\n')
state,restore=rest.split('\n---RESTORE---\n')
import json
create=json.loads(create); restore=json.loads(restore)
assert state.strip()=='backend=zink'
assert open(sys.argv[2]).read()=='name=saved'
assert open(sys.argv[4]).read()=='scoped'
distros=open(sys.argv[3]).read().split()
assert 'debian' not in distros and 'ubuntu' in distros
assert restore['backup_id']==create['backup_id']
assert restore['skipped_items']==['distros/debian/profile']
PY
then ok 'backup restore round-trips drifted config back exactly, skipping a guest removed since the backup'; else not_ok 'backup restore round-trips drifted config back exactly, skipping a guest removed since the backup'; fi

if env TERNUX_STATE_DIR="$TMP/state-backup-block" HOME="$TMP/home-backup-block" bash -c '
  . "$1/lib/manager.sh"
  mkdir -p "$TERNUX_STATE_DIR/distros/debian"
  printf "display=1\n" > "$TERNUX_STATE_DIR/distros/debian/profile"
  create="$(TERNUX_JSON=1 tnx_cmd_manager backup create)" || exit 1
  hash="$(printf "%s" "$create" | python3 -c "import json,sys; print(json.load(sys.stdin)[\"manifest_hash\"])")"
  printf "ternux-workspace-registry-v1\\ndebian\\tdebian\\t1\\t1\\tREADY\\t2026-12-09T12:00:00Z\\n" > "$TERNUX_STATE_DIR/workspaces.tsv"
  # The helper reads and validates the persisted registry rather than trusting a shell mock.
  if tnx_cmd_manager backup restore --apply "$hash" >"$2/restore-block-err" 2>&1; then exit 1; fi
' _ "$ROOT" "$TMP"; then
  grep -q "Restore blocked for guests with active manager lifecycle: debian" "$TMP/restore-block-err" && ok 'backup restore refuses to overwrite a running guest profile' || not_ok 'backup restore refuses to overwrite a running guest profile'
else not_ok 'backup restore refuses to overwrite a running guest profile'; fi

if env TERNUX_STATE_DIR="$TMP/state-backup-stale" HOME="$TMP/home-backup-stale" bash -c '
  . "$1/lib/manager.sh"
  mkdir -p "$TERNUX_STATE_DIR/distros/debian"
  printf "display=1\n" > "$TERNUX_STATE_DIR/distros/debian/profile"
  TERNUX_JSON=1 tnx_cmd_manager backup create >/dev/null || exit 1
  if tnx_cmd_manager backup restore --apply "sha256:0000000000000000000000000000000000000000000000000000000000000000" >"$2/restore-stale-err" 2>&1; then exit 1; fi
' _ "$ROOT" "$TMP"; then
  grep -q "No backup matches that manifest hash" "$TMP/restore-stale-err" && ok 'backup restore refuses a manifest hash that matches no existing backup' || not_ok 'backup restore refuses a manifest hash that matches no existing backup'
else not_ok 'backup restore refuses a manifest hash that matches no existing backup'; fi

if env TERNUX_STATE_DIR="$TMP/state-backup-idempotent" HOME="$TMP/home-backup-idempotent" TMPDIR="$TMP/tmp-backup-idempotent" bash -c '
  . "$1/lib/manager.sh"
  calls="$TERNUX_STATE_DIR/restore-calls"
  real_python3="$(command -v python3)"
  python3(){
    case "$*" in *backup_restore.py*) sleep 0.2; printf x >> "'"$TMP"'/state-backup-idempotent/restore-calls" ;; esac
    "$real_python3" "$@"
  }
  mkdir -p "$TERNUX_STATE_DIR/distros/debian"
  printf "display=1\n" > "$TERNUX_STATE_DIR/distros/debian/profile"
  create="$(TERNUX_JSON=1 tnx_cmd_manager backup create)" || exit 1
  hash="$(printf "%s" "$create" | python3 -c "import json,sys; print(json.load(sys.stdin)[\"manifest_hash\"])")" || exit 1
  key="aaaaaaaaaaaaaaaaaaaaaaaa"
  first="$(TERNUX_JSON=1 tnx_cmd_manager backup restore --apply "$hash" --idempotency-key "$key")" || exit 1
  second="$(TERNUX_JSON=1 tnx_cmd_manager backup restore --apply "$hash" --idempotency-key "$key")" || exit 1
  [ "$first" = "$second" ] || exit 1
  [ "$(wc -c < "$calls")" -eq 1 ]
' _ "$ROOT" >/dev/null 2>&1
then ok 'replaying a backup-restore idempotency key returns the cached result without restoring twice'; else not_ok 'replaying a backup-restore idempotency key returns the cached result without restoring twice'; fi

if env TERNUX_STATE_DIR="$TMP/state-backup-conflict" HOME="$TMP/home-backup-conflict" TMPDIR="$TMP/tmp-backup-conflict" bash -c '
  . "$1/lib/manager.sh"
  mkdir -p "$TERNUX_STATE_DIR/distros/debian"
  printf "display=1\n" > "$TERNUX_STATE_DIR/distros/debian/profile"
  create1="$(TERNUX_JSON=1 tnx_cmd_manager backup create)" || exit 1
  hash1="$(printf "%s" "$create1" | python3 -c "import json,sys; print(json.load(sys.stdin)[\"manifest_hash\"])")" || exit 1
  printf "display=2\n" > "$TERNUX_STATE_DIR/distros/debian/profile"
  sleep 1
  create2="$(TERNUX_JSON=1 tnx_cmd_manager backup create)" || exit 1
  hash2="$(printf "%s" "$create2" | python3 -c "import json,sys; print(json.load(sys.stdin)[\"manifest_hash\"])")" || exit 1
  [ "$hash1" != "$hash2" ] || exit 1
  key="aaaaaaaaaaaaaaaaaaaaaaaa"
  tnx_cmd_manager backup restore --apply "$hash1" --idempotency-key "$key" >/dev/null || exit 1
  output="$(TERNUX_JSON=1 tnx_cmd_manager backup restore --apply "$hash2" --idempotency-key "$key" 2>&1)" && exit 1
  printf "%s" "$output" | python3 -c "import json,sys; d=json.load(sys.stdin); assert d[\"code\"]==\"IDEMPOTENCY_CONFLICT\""
' _ "$ROOT" >/dev/null 2>&1
then ok 'reusing a backup-restore idempotency key with a different manifest hash is rejected with IDEMPOTENCY_CONFLICT'; else not_ok 'reusing a backup-restore idempotency key with a different manifest hash is rejected with IDEMPOTENCY_CONFLICT'; fi

if env TERNUX_STATE_DIR="$TMP/state-backup-race" HOME="$TMP/home-backup-race" TMPDIR="$TMP/tmp-backup-race" bash -c '
  . "$1/lib/manager.sh"
  calls="$TERNUX_STATE_DIR/restore-calls"
  real_python3="$(command -v python3)"
  python3(){
    case "$*" in *backup_restore.py*) sleep 0.3; printf x >> "'"$TMP"'/state-backup-race/restore-calls" ;; esac
    "$real_python3" "$@"
  }
  mkdir -p "$TERNUX_STATE_DIR/distros/debian"
  printf "display=1\n" > "$TERNUX_STATE_DIR/distros/debian/profile"
  create="$(TERNUX_JSON=1 tnx_cmd_manager backup create)" || exit 1
  hash="$(printf "%s" "$create" | python3 -c "import json,sys; print(json.load(sys.stdin)[\"manifest_hash\"])")" || exit 1
  key="aaaaaaaaaaaaaaaaaaaaaaaa"
  out1="$TERNUX_STATE_DIR/out1" out2="$TERNUX_STATE_DIR/out2"
  tnx_cmd_manager backup restore --apply "$hash" --idempotency-key "$key" > "$out1" &
  pid1=$!
  tnx_cmd_manager backup restore --apply "$hash" --idempotency-key "$key" > "$out2" &
  pid2=$!
  wait "$pid1" "$pid2"
  [ "$(cat "$out1")" = "$(cat "$out2")" ] || exit 1
  [ "$(wc -c < "$calls")" -eq 1 ]
' _ "$ROOT" >/dev/null 2>&1
then ok 'two concurrent requests sharing a backup-restore idempotency key collapse into exactly one real restore'; else not_ok 'two concurrent requests sharing a backup-restore idempotency key collapse into exactly one real restore'; fi

if env HOME="$TMP/home-ssh-enroll" bash -c '
  . "$1/lib/manager.sh"
  key="ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIExample testuser@host"
  TERNUX_JSON=1 tnx_manager_ssh_enroll "$key" >/dev/null || exit 1
  first="$(cat "$HOME/.ssh/authorized_keys")"
  dirmode="$(stat -c %a "$HOME/.ssh")"
  filemode="$(stat -c %a "$HOME/.ssh/authorized_keys")"
  second="$(TERNUX_JSON=1 tnx_manager_ssh_enroll "$key")" || exit 1
  linecount="$(wc -l < "$HOME/.ssh/authorized_keys")"
  if tnx_manager_ssh_enroll "not a real key" >/dev/null 2>&1; then exit 1; fi
  if tnx_manager_ssh_enroll "$(printf "ssh-ed25519 AAAA\nssh-rsa BBBB")" >/dev/null 2>&1; then exit 1; fi
  printf "%s\n---DIR---\n%s\n---FILE---\n%s\n---SECOND---\n%s\n---LINES---\n%s\n" "$first" "$dirmode" "$filemode" "$second" "$linecount"
' _ "$ROOT" > "$TMP/ssh-enroll-result" 2>/dev/null; then
  python3 - "$TMP/ssh-enroll-result" <<'PY'
import sys, json
text = open(sys.argv[1]).read()
first, rest = text.split('\n---DIR---\n')
dirmode, rest = rest.split('\n---FILE---\n')
filemode, rest = rest.split('\n---SECOND---\n')
second, linecount = rest.split('\n---LINES---\n')
assert first.strip() == 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIExample testuser@host'
assert dirmode.strip() == '700' and filemode.strip() == '600'
assert json.loads(second)['already_present'] == 'yes'
assert linecount.strip() == '1'
PY
  [ $? -eq 0 ] && ok 'ssh enroll appends a valid key idempotently and rejects malformed/multi-line input' || not_ok 'ssh enroll appends a valid key idempotently and rejects malformed/multi-line input'
else not_ok 'ssh enroll appends a valid key idempotently and rejects malformed/multi-line input'; fi

TMP_SSHBIN="$TMP/fake-sshd-bin"
mkdir -p "$TMP_SSHBIN"
# The shebang must resolve on whichever host runs this suite -- Termux's bash
# lives under $PREFIX, not at Ubuntu CI's /usr/bin/bash or vice versa -- so
# it's generated from the current environment's own `bash`, not hardcoded.
printf '#!%s\n' "$(command -v bash)" > "$TMP_SSHBIN/sshd"
cat >> "$TMP_SSHBIN/sshd" <<'FAKESSHD'
exec sleep 300
FAKESSHD
chmod +x "$TMP_SSHBIN/sshd"

if env PATH="$TMP_SSHBIN:$PATH" PREFIX="$TMP/prefix-ssh-lifecycle" HOME="$TMP/home-ssh-lifecycle" TMPDIR="$TMP/tmp-ssh-lifecycle" bash -c '
  . "$1/lib/manager.sh"
  first="$(TERNUX_JSON=1 tnx_cmd_manager ssh start)" || exit 1
  pid1="$(printf "%s" "$first" | python3 -c "import json,sys; print(json.load(sys.stdin)[\"pid\"])")"
  kill -0 "$pid1" 2>/dev/null || { echo "pid not alive after start" >&2; exit 1; }
  again="$(TERNUX_JSON=1 tnx_cmd_manager_ssh_start)" || exit 1
  stop="$(TERNUX_JSON=1 tnx_cmd_manager ssh stop)" || exit 1
  sleep 0.3
  if kill -0 "$pid1" 2>/dev/null; then echo "pid still alive after stop" >&2; exit 1; fi
  stop_again="$(TERNUX_JSON=1 tnx_cmd_manager_ssh_stop)" || exit 1
  printf "%s\n---AGAIN---\n%s\n---STOP---\n%s\n---STOPAGAIN---\n%s\n" "$first" "$again" "$stop" "$stop_again"
' _ "$ROOT" > "$TMP/ssh-lifecycle-result" 2>"$TMP/ssh-lifecycle-stderr"; then
  if python3 - "$TMP/ssh-lifecycle-result" <<'PY'
import sys, json
text = open(sys.argv[1]).read()
first, rest = text.split('\n---AGAIN---\n')
again, rest = rest.split('\n---STOP---\n')
stop, stop_again = rest.split('\n---STOPAGAIN---\n')
first = json.loads(first); again = json.loads(again); stop = json.loads(stop); stop_again = json.loads(stop_again)
assert first['already_running'] == 'no' and first['listen_address'] == '127.0.0.1'
assert again['already_running'] == 'yes' and again['pid'] == first['pid']
assert stop['found'] == 'yes'
assert stop_again['found'] == 'no'
PY
  then
    ok 'ssh start/stop tracks a loopback-restricted process by identity and is idempotent'
  else
    cat "$TMP/ssh-lifecycle-stderr" >&2
    cat "$TMP/ssh-lifecycle-result" >&2
    not_ok 'ssh start/stop tracks a loopback-restricted process by identity and is idempotent'
  fi
else
  cat "$TMP/ssh-lifecycle-stderr" >&2
  not_ok 'ssh start/stop tracks a loopback-restricted process by identity and is idempotent'
fi

TMP_CRONBIN="$TMP/fake-crontab-bin"
mkdir -p "$TMP_CRONBIN"
CRONSTORE="$TMP/cron-store"
printf "0 0 * * * /some/unrelated/script.sh\n" > "$CRONSTORE"
# Same portable-shebang reasoning as the fake sshd stub above.
printf '#!%s\n' "$(command -v bash)" > "$TMP_CRONBIN/crontab"
cat >> "$TMP_CRONBIN/crontab" <<FAKECRONTAB
if [ "\$1" = "-l" ]; then
  [ -s "$CRONSTORE" ] && cat "$CRONSTORE" || { echo "no crontab" >&2; exit 1; }
elif [ "\$1" = "-" ]; then
  cat > "$CRONSTORE"
fi
FAKECRONTAB
chmod +x "$TMP_CRONBIN/crontab"

if env PATH="$TMP_CRONBIN:$PATH" TERNUX_STATE_DIR="$TMP/state-cron-enable" HOME="$TMP/home-cron-enable" PREFIX="$TMP/prefix-cron-enable" bash -c '
  . "$1/lib/manager.sh"
  enable1="$(TERNUX_JSON=1 tnx_cmd_manager cron enable --job backup-create)" || exit 1
  after_enable="$(crontab -l)"
  record_after_enable="$(cat "$TERNUX_STATE_DIR/schedule/jobs/backup-create" 2>/dev/null)"
  enable2="$(TERNUX_JSON=1 tnx_manager_cron_enable backup-create)" || exit 1
  disable1="$(TERNUX_JSON=1 tnx_cmd_manager cron disable --job backup-create)" || exit 1
  after_disable="$(crontab -l)"
  record_after_disable="$(cat "$TERNUX_STATE_DIR/schedule/jobs/backup-create" 2>/dev/null)"
  disable2="$(TERNUX_JSON=1 tnx_manager_cron_disable backup-create)" || exit 1
  if tnx_cmd_manager cron enable --job not-a-real-job >/dev/null 2>&1; then exit 1; fi
  printf "%s\n---AE---\n%s\n---RAE---\n%s\n---E2---\n%s\n---D1---\n%s\n---AD---\n%s\n---RAD---\n%s\n---D2---\n%s\n" \
    "$enable1" "$after_enable" "$record_after_enable" "$enable2" "$disable1" "$after_disable" "$record_after_disable" "$disable2"
' _ "$ROOT" > "$TMP/cron-mutation-result" 2>/dev/null; then
  python3 - "$TMP/cron-mutation-result" <<'PY'
import sys, json
text = open(sys.argv[1]).read()
enable1, rest = text.split('\n---AE---\n')
after_enable, rest = rest.split('\n---RAE---\n')
record_after_enable, rest = rest.split('\n---E2---\n')
enable2, rest = rest.split('\n---D1---\n')
disable1, rest = rest.split('\n---AD---\n')
after_disable, rest = rest.split('\n---RAD---\n')
record_after_disable, disable2 = rest.split('\n---D2---\n')
enable1 = json.loads(enable1); enable2 = json.loads(enable2)
disable1 = json.loads(disable1); disable2 = json.loads(disable2)
assert enable1['already_enabled'] == 'no'
assert '/some/unrelated/script.sh' in after_enable
assert '# ternux:cron:backup-create' in after_enable
enable_fields = record_after_enable.strip().split('\t')
assert enable_fields[0:6] == ['1', 'backup-create', 'Scheduled configuration backup', 'manager.backup.create', '0 3 * * *', enable_fields[5]]
assert enable_fields[6] == 'true'
assert enable2['already_enabled'] == 'yes'
assert disable1['was_enabled'] == 'yes'
assert after_disable.strip() == '0 0 * * * /some/unrelated/script.sh'
assert 'ternux:cron' not in after_disable
disable_fields = record_after_disable.strip().split('\t')
assert disable_fields[6] == 'false'
assert disable_fields[7] == enable_fields[7]  # created_at is preserved, not reset
assert disable2['was_enabled'] == 'no'
PY
  [ $? -eq 0 ] && ok 'cron enable/disable manages a marked crontab line idempotently without touching unrelated entries' || not_ok 'cron enable/disable manages a marked crontab line idempotently without touching unrelated entries'
else not_ok 'cron enable/disable manages a marked crontab line idempotently without touching unrelated entries'; fi

if env TERNUX_STATE_DIR="$TMP/state-backup-recover-cli" HOME="$TMP/home-backup-recover-cli" bash -c '
  . "$1/lib/manager.sh"
  mkdir -p "$TERNUX_STATE_DIR/config-backups/.restoring-interrupted/before"
  printf "state\n" > "$TERNUX_STATE_DIR/config-backups/.restoring-interrupted/entries"
  : > "$TERNUX_STATE_DIR/config-backups/.restoring-interrupted/absent"
  printf "previous\n" > "$TERNUX_STATE_DIR/config-backups/.restoring-interrupted/before/state"
  printf "partial\n" > "$TERNUX_STATE_DIR/state"
  printf "applying\n" > "$TERNUX_STATE_DIR/config-backups/.restoring-interrupted/status"
  output="$(TERNUX_JSON=1 tnx_cmd_manager backup recover)" || exit 1
  python3 -c "import json,sys; assert json.loads(sys.argv[1])[\"recovered\"] is True" "$output"
  [ "$(cat "$TERNUX_STATE_DIR/state")" = previous ]
' _ "$ROOT"; then ok 'explicit backup recovery restores an interrupted journal without requiring a backup hash'; else not_ok 'explicit backup recovery restores an interrupted journal without requiring a backup hash'; fi

if env TERNUX_STATE_DIR="$TMP/state-backup-start-guard" HOME="$TMP/home-backup-start-guard" bash -c '
  . "$1/lib/core.sh"
  . "$1/lib/desktop.sh"
  mkdir -p "$TERNUX_STATE_DIR/config-backups/.restoring-active/before/distros/debian" "$TERNUX_STATE_DIR/distros/debian"
  printf "ternux-workspace-registry-v1\\ndebian\\tdebian\\t1\\t1\\tREADY\\t2026-12-10T00:00:00Z\\n" > "$TERNUX_STATE_DIR/workspaces.tsv"
  printf "distros/debian/profile\\n" > "$TERNUX_STATE_DIR/config-backups/.restoring-active/entries"
  : > "$TERNUX_STATE_DIR/config-backups/.restoring-active/absent"
  printf "old\\n" > "$TERNUX_STATE_DIR/config-backups/.restoring-active/before/distros/debian/profile"
  printf "partial\\n" > "$TERNUX_STATE_DIR/distros/debian/profile"
  printf "applying\\n" > "$TERNUX_STATE_DIR/config-backups/.restoring-active/status"
  if tnx_cmd_start debian >"$2/start-output" 2>&1; then exit 1; fi
  grep -q "active manager lifecycle" "$2/start-output"
  [ "$(cat "$TERNUX_STATE_DIR/distros/debian/profile")" = partial ]
  [ -d "$TERNUX_STATE_DIR/config-backups/.restoring-active" ]
' _ "$ROOT" "$TMP"; then ok 'guest start is blocked when interrupted restore recovery would rewrite an active profile'; else not_ok 'guest start is blocked when interrupted restore recovery would rewrite an active profile'; fi

mkdir -p "$TMP/prefix-job-id-dispatch"
if env TERNUX_STATE_DIR="$TMP/state-job-id-dispatch" HOME="$TMP/home-job-id-dispatch" PREFIX="$TMP/prefix-job-id-dispatch" bash -c '
  _TNX_LIB_DIR="$1/lib"
  . "$1/lib/manager.sh"
  plan="sha256:$(printf "a%.0s" $(seq 1 64))"
  job="$(python3 "$1/lib/control_center.py" job-create --kind guest.start --guest debian | python3 -c "import json,sys; print(json.load(sys.stdin)[\"id\"])")" || exit 1
  TNX_MANAGER_OPERATION_HANDLER[manager.guest.start]=tnx_fake_guest_handler_ok
  tnx_fake_guest_handler_ok(){ return 0; }
  tnx_manager_dispatch manager.guest.start cli debian "$plan" --job-id "$job" >/dev/null || exit 1
  status="$(python3 "$1/lib/control_center.py" job-status "$job")" || exit 1
  printf "%s" "$status" | python3 -c "import json,sys; v=json.load(sys.stdin); assert v[\"found\"] and v[\"job\"][\"state\"]==\"SUCCEEDED\" and v[\"job\"][\"phase\"]==\"complete\""
' _ "$ROOT"; then ok 'a job-id threaded through a successful guest dispatch transitions RUNNING then SUCCEEDED'; else not_ok 'a job-id threaded through a successful guest dispatch transitions RUNNING then SUCCEEDED'; fi

mkdir -p "$TMP/prefix-job-id-dispatch-fail"
if env TERNUX_STATE_DIR="$TMP/state-job-id-dispatch-fail" HOME="$TMP/home-job-id-dispatch-fail" PREFIX="$TMP/prefix-job-id-dispatch-fail" bash -c '
  _TNX_LIB_DIR="$1/lib"
  . "$1/lib/manager.sh"
  plan="sha256:$(printf "a%.0s" $(seq 1 64))"
  job="$(python3 "$1/lib/control_center.py" job-create --kind guest.stop --guest debian | python3 -c "import json,sys; print(json.load(sys.stdin)[\"id\"])")" || exit 1
  TNX_MANAGER_OPERATION_HANDLER[manager.guest.stop]=tnx_fake_guest_handler_fail
  tnx_fake_guest_handler_fail(){ return 1; }
  if tnx_manager_dispatch manager.guest.stop cli debian "$plan" --job-id "$job" >/dev/null; then exit 1; fi
  status="$(python3 "$1/lib/control_center.py" job-status "$job")" || exit 1
  printf "%s" "$status" | python3 -c "import json,sys; v=json.load(sys.stdin); assert v[\"found\"] and v[\"job\"][\"state\"]==\"FAILED\" and v[\"job\"][\"phase\"]==\"error\" and v[\"job\"][\"error\"][\"code\"]==\"COMMAND_FAILED\""
' _ "$ROOT"; then ok 'a job-id threaded through a failing guest dispatch transitions RUNNING then FAILED with an error'; else not_ok 'a job-id threaded through a failing guest dispatch transitions RUNNING then FAILED with an error'; fi

if env TERNUX_STATE_DIR="$TMP/state-job-id-malformed" HOME="$TMP/home-job-id-malformed" PREFIX="$TMP/prefix-job-id-malformed" bash -c '
  _TNX_LIB_DIR="$1/lib"
  . "$1/lib/manager.sh"
  plan="sha256:$(printf "a%.0s" $(seq 1 64))"
  if tnx_manager_dispatch manager.guest.start cli debian "$plan" --job-id not-a-uuid >/dev/null 2>&1; then exit 1; fi
' _ "$ROOT"; then ok 'a malformed --job-id is rejected before the handler ever runs'; else not_ok 'a malformed --job-id is rejected before the handler ever runs'; fi

mkdir -p "$TMP/prefix-job-id-wrong-op"
if env TERNUX_STATE_DIR="$TMP/state-job-id-wrong-op" HOME="$TMP/home-job-id-wrong-op" PREFIX="$TMP/prefix-job-id-wrong-op" bash -c '
  _TNX_LIB_DIR="$1/lib"
  . "$1/lib/manager.sh"
  job="$(python3 "$1/lib/control_center.py" job-create --kind guest.start --guest debian | python3 -c "import json,sys; print(json.load(sys.stdin)[\"id\"])")" || exit 1
  if tnx_manager_dispatch manager.status cli --job-id "$job" >/dev/null 2>&1; then exit 1; fi
' _ "$ROOT"; then ok '--job-id is refused for an operation other than guest start/stop/restart'; else not_ok '--job-id is refused for an operation other than guest start/stop/restart'; fi

mkdir -p "$TMP/prefix-background-launch" "$TMP/tmp-background-launch"
if env TERNUX_STATE_DIR="$TMP/state-background-launch" HOME="$TMP/home-background-launch" PREFIX="$TMP/prefix-background-launch" TMPDIR="$TMP/tmp-background-launch" bash -c '
  . "$1/lib/core.sh"
  _TNX_LIB_DIR="$1/lib"
  . "$1/lib/manager.sh"
  tnx_has_cmd(){ [ "$1" = proot-distro ] || command -v "$1" >/dev/null 2>&1; }
  proot-distro(){ printf "debian\n"; }
  _tnx_running_guest_sessions(){ :; }
  pgrep(){ return 1; }
  plan="$(TERNUX_JSON=1 tnx_cmd_manager guests | python3 -c "import json,sys; print(next(g[\"plan_id\"] for g in json.load(sys.stdin)[\"guests\"] if g[\"name\"]==\"debian\"))")" || exit 1
  out="$(TERNUX_JSON=1 tnx_cmd_manager guest stop debian "$plan" --background)" || exit 1
  job="$(printf "%s" "$out" | python3 -c "import json,sys; v=json.load(sys.stdin); assert v[\"status\"]==\"accepted\"; print(v[\"job_id\"])")" || exit 1
  status="$(python3 "$1/lib/control_center.py" job-status "$job")" || exit 1
  printf "%s" "$status" | python3 -c "import json,sys; v=json.load(sys.stdin); assert v[\"found\"] and v[\"job\"][\"state\"]==\"QUEUED\" and v[\"job\"][\"kind\"]==\"guest.stop\" and v[\"job\"][\"guest\"]==\"debian\""
' _ "$ROOT"; then ok 'tx manager guest ... --background creates a durable job and returns immediately'; else not_ok 'tx manager guest ... --background creates a durable job and returns immediately'; fi

if env TERNUX_STATE_DIR="$TMP/state-doctor" HOME="$TMP/home-doctor" bash -c '
  _TNX_LIB_DIR="$1/lib"
  . "$1/lib/manager.sh"
  tnx_cmd_doctor(){ [ "${TERNUX_JSON:-0}" = 1 ] && printf "%s" "{\"schema_version\":2,\"command\":\"doctor\",\"status\":\"ok\",\"summary\":{\"ok\":1,\"warn\":0,\"fail\":0,\"info\":0}}"; }
  out="$(TERNUX_JSON=1 tnx_cmd_manager doctor)" || exit 1
  printf "%s" "$out" | python3 -c "import json,sys; v=json.load(sys.stdin); assert v[\"command\"]==\"doctor\" and v[\"schema_version\"]==2 and \"summary\" in v and \"status\" in v"
  if tnx_manager_dispatch manager.doctor cli extra-arg >/dev/null 2>&1; then exit 1; fi
' _ "$ROOT"; then ok 'tx manager doctor dispatches to the real diagnostic scan and rejects extra arguments'; else not_ok 'tx manager doctor dispatches to the real diagnostic scan and rejects extra arguments'; fi

mkdir -p "$TMP/prefix-schedule"
if env TERNUX_STATE_DIR="$TMP/state-schedule-empty" HOME="$TMP/home-schedule-empty" PREFIX="$TMP/prefix-schedule" bash -c '
  _TNX_LIB_DIR="$1/lib"
  . "$1/lib/manager.sh"
  out="$(TERNUX_JSON=1 tnx_cmd_manager schedule list)" || exit 1
  printf "%s" "$out" | python3 -c "import json,sys; v=json.load(sys.stdin); assert v[\"command\"]==\"manager.schedule.list\" and v[\"jobs\"]==[]"
  if tnx_manager_dispatch manager.schedule.list cli extra-arg >/dev/null 2>&1; then exit 1; fi
' _ "$ROOT"; then ok 'manager.schedule.list reports an empty list before anything is enabled and rejects extra arguments'; else not_ok 'manager.schedule.list reports an empty list before anything is enabled and rejects extra arguments'; fi

if env TERNUX_STATE_DIR="$TMP/state-schedule-enabled" HOME="$TMP/home-schedule-enabled" PREFIX="$TMP/prefix-schedule" bash -c '
  _TNX_LIB_DIR="$1/lib"
  . "$1/lib/manager.sh"
  crontab() { if [ "$1" = "-l" ]; then cat "$TERNUX_STATE_DIR/fake-crontab" 2>/dev/null; else cat > "$TERNUX_STATE_DIR/fake-crontab"; fi; }
  pgrep() { return 0; }
  tnx_has_cmd() { [ "$1" = crontab ] && return 0; [ "$1" = crond ] && return 0; return 1; }
  tnx_cmd_manager cron enable --job backup-create >/dev/null || exit 1
  out="$(TERNUX_JSON=1 tnx_cmd_manager schedule list)" || exit 1
  printf "%s" "$out"
' _ "$ROOT" | python3 -c '
import json, sys
v = json.load(sys.stdin)
assert v["command"] == "manager.schedule.list"
assert len(v["jobs"]) == 1
job = v["jobs"][0]
assert job["id"] == "backup-create"
assert job["operation_id"] == "manager.backup.create"
assert job["schedule"] == "0 3 * * *"
assert job["enabled"] is True
assert job["created_at"] == job["updated_at"]
'; then ok 'manager.schedule.list reports the enabled backup-create job with the correct shape'; else not_ok 'manager.schedule.list reports the enabled backup-create job with the correct shape'; fi

mkdir -p "$TMP/schedule-outside"
if env TERNUX_STATE_DIR="$TMP/state-schedule-symlink" HOME="$TMP/home-schedule-symlink" PREFIX="$TMP/prefix-schedule" bash -c '
  _TNX_LIB_DIR="$1/lib"
  . "$1/lib/manager.sh"
  crontab() { if [ "$1" = "-l" ]; then cat "$TERNUX_STATE_DIR/fake-crontab" 2>/dev/null; else cat > "$TERNUX_STATE_DIR/fake-crontab"; fi; }
  pgrep() { return 0; }
  tnx_has_cmd() { [ "$1" = crontab ] && return 0; [ "$1" = crond ] && return 0; return 1; }
  mkdir -p "$TERNUX_STATE_DIR/schedule"
  ln -s "$2" "$TERNUX_STATE_DIR/schedule/jobs"
  if tnx_cmd_manager cron enable --job backup-create >/dev/null 2>&1; then exit 1; fi
  if tnx_cmd_manager schedule list >/dev/null 2>&1; then exit 1; fi
  [ -z "$(ls -A "$2" 2>/dev/null)" ] || exit 1
' _ "$ROOT" "$TMP/schedule-outside"; then ok 'a symlinked schedule jobs directory is refused on both enable and list, writing nothing through it'; else not_ok 'a symlinked schedule jobs directory is refused on both enable and list, writing nothing through it'; fi

if env TERNUX_STATE_DIR="$TMP/state-schedule-malformed" HOME="$TMP/home-schedule-malformed" PREFIX="$TMP/prefix-schedule" bash -c '
  _TNX_LIB_DIR="$1/lib"
  . "$1/lib/manager.sh"
  mkdir -p "$TERNUX_STATE_DIR/schedule/jobs"
  printf "not a valid record\n" > "$TERNUX_STATE_DIR/schedule/jobs/backup-create"
  out="$(TERNUX_JSON=1 tnx_cmd_manager schedule list)" || exit 1
  printf "%s" "$out" | python3 -c "import json,sys; v=json.load(sys.stdin); assert v[\"jobs\"]==[]"
' _ "$ROOT"; then ok 'manager.schedule.list skips a malformed job record instead of crashing or trusting it'; else not_ok 'manager.schedule.list skips a malformed job record instead of crashing or trusting it'; fi

TMP_SCHEDBIN="$TMP/fake-schedule-crontab-bin"
mkdir -p "$TMP_SCHEDBIN"
SCHEDCRONSTORE="$TMP/schedule-cron-store"
printf "0 0 * * * /some/unrelated/schedule-script.sh\n" > "$SCHEDCRONSTORE"
printf '#!%s\n' "$(command -v bash)" > "$TMP_SCHEDBIN/crontab"
cat >> "$TMP_SCHEDBIN/crontab" <<FAKESCHEDCRONTAB
if [ "\$1" = "-l" ]; then
  [ -s "$SCHEDCRONSTORE" ] && cat "$SCHEDCRONSTORE" || { echo "no crontab" >&2; exit 1; }
elif [ "\$1" = "-" ]; then
  cat > "$SCHEDCRONSTORE"
fi
FAKESCHEDCRONTAB
chmod +x "$TMP_SCHEDBIN/crontab"

if env PATH="$TMP_SCHEDBIN:$PATH" TERNUX_STATE_DIR="$TMP/state-schedule-crud" HOME="$TMP/home-schedule-crud" PREFIX="$TMP/prefix-schedule-crud" bash -c '
  . "$1/lib/manager.sh"
  if tnx_cmd_manager schedule create --id Bad_ID --name x --operation manager.backup.create --schedule "0 4 * * *" >/dev/null 2>&1; then exit 1; fi
  if tnx_cmd_manager schedule create --id weekly-report --name x --operation manager.not.allowed --schedule "0 4 * * *" >/dev/null 2>&1; then exit 1; fi
  if tnx_cmd_manager schedule create --id weekly-report --name x --operation manager.backup.create --schedule "99 4 * * *" >/dev/null 2>&1; then exit 1; fi
  create1="$(TERNUX_JSON=1 tnx_cmd_manager schedule create --id weekly-report --name "Weekly report" --operation manager.backup.create --schedule "0 4 * * 1" --timezone UTC)" || exit 1
  if tnx_cmd_manager schedule create --id weekly-report --name y --operation manager.backup.create --schedule "0 5 * * 1" >/dev/null 2>&1; then exit 1; fi
  list1="$(TERNUX_JSON=1 tnx_cmd_manager schedule list)" || exit 1
  update1="$(TERNUX_JSON=1 tnx_cmd_manager schedule update --id weekly-report --name "Weekly report v2" --schedule "30 5 * * 1")" || exit 1
  enable1="$(TERNUX_JSON=1 tnx_cmd_manager schedule enable --id weekly-report)" || exit 1
  after_enable="$(crontab -l)"
  if tnx_cmd_manager schedule enable --id does-not-exist >/dev/null 2>&1; then exit 1; fi
  disable1="$(TERNUX_JSON=1 tnx_cmd_manager schedule disable --id weekly-report)" || exit 1
  after_disable="$(crontab -l)"
  remove1="$(TERNUX_JSON=1 tnx_cmd_manager schedule remove --id weekly-report)" || exit 1
  if tnx_cmd_manager schedule remove --id weekly-report >/dev/null 2>&1; then exit 1; fi
  list2="$(TERNUX_JSON=1 tnx_cmd_manager schedule list)" || exit 1
  printf "%s\n---L1---\n%s\n---U1---\n%s\n---E1---\n%s\n---AE---\n%s\n---D1---\n%s\n---AD---\n%s\n---R1---\n%s\n---L2---\n%s\n" \
    "$create1" "$list1" "$update1" "$enable1" "$after_enable" "$disable1" "$after_disable" "$remove1" "$list2"
' _ "$ROOT" > "$TMP/schedule-crud-result" 2>/dev/null; then
  python3 - "$TMP/schedule-crud-result" <<'PY'
import sys, json
text = open(sys.argv[1]).read()
create1, rest = text.split('\n---L1---\n')
list1, rest = rest.split('\n---U1---\n')
update1, rest = rest.split('\n---E1---\n')
enable1, rest = rest.split('\n---AE---\n')
after_enable, rest = rest.split('\n---D1---\n')
disable1, rest = rest.split('\n---AD---\n')
after_disable, rest = rest.split('\n---R1---\n')
remove1, list2 = rest.split('\n---L2---\n')
create1 = json.loads(create1); list1 = json.loads(list1); update1 = json.loads(update1)
enable1 = json.loads(enable1); disable1 = json.loads(disable1); remove1 = json.loads(remove1)
list2 = json.loads(list2)
assert create1['id'] == 'weekly-report' and create1['enabled'] == 'false'
assert [j['id'] for j in list1['jobs']] == ['weekly-report']
job = list1['jobs'][0]
assert job['schedule'] == '0 4 * * 1' and job['timezone'] == 'UTC' and job['enabled'] is False
assert update1['schedule'] == '30 5 * * 1' and update1['timezone'] == 'UTC'
assert enable1['id'] == 'weekly-report'
assert '/some/unrelated/schedule-script.sh' in after_enable
assert '# ternux:cron:weekly-report' in after_enable
assert '30 5 * * 1' in after_enable
assert disable1['id'] == 'weekly-report'
assert after_disable.strip() == '0 0 * * * /some/unrelated/schedule-script.sh'
assert 'ternux:cron' not in after_disable
assert remove1['id'] == 'weekly-report'
assert list2['jobs'] == []
PY
  [ $? -eq 0 ] && ok 'schedule create/update/enable/disable/remove manage a general job record and crontab line without touching unrelated entries' || not_ok 'schedule create/update/enable/disable/remove manage a general job record and crontab line without touching unrelated entries'
else not_ok 'schedule create/update/enable/disable/remove manage a general job record and crontab line without touching unrelated entries'; fi

if env TERNUX_STATE_DIR="$TMP/state-schedule-cron-expr" HOME="$TMP/home-schedule-cron-expr" bash -c '
  . "$1/lib/manager.sh"
  _tnx_schedule_validate_cron_expr "0 3 * * *" || exit 1
  _tnx_schedule_validate_cron_expr "*/15 * * * *" || exit 1
  _tnx_schedule_validate_cron_expr "0,30 8-17 1-15 1,6,12 0-5" || exit 1
  if _tnx_schedule_validate_cron_expr "60 3 * * *" 2>/dev/null; then exit 1; fi
  if _tnx_schedule_validate_cron_expr "0 24 * * *" 2>/dev/null; then exit 1; fi
  if _tnx_schedule_validate_cron_expr "0 3 32 * *" 2>/dev/null; then exit 1; fi
  if _tnx_schedule_validate_cron_expr "0 3 * 13 *" 2>/dev/null; then exit 1; fi
  if _tnx_schedule_validate_cron_expr "0 3 * * 8" 2>/dev/null; then exit 1; fi
  if _tnx_schedule_validate_cron_expr "0 3 * *" 2>/dev/null; then exit 1; fi
  if _tnx_schedule_validate_cron_expr "0 3 * * * *" 2>/dev/null; then exit 1; fi
  if _tnx_schedule_validate_cron_expr "@daily" 2>/dev/null; then exit 1; fi
' _ "$ROOT"; then ok 'the five-field cron grammar validator accepts documented syntax and rejects out-of-range or malformed expressions'; else not_ok 'the five-field cron grammar validator accepts documented syntax and rejects out-of-range or malformed expressions'; fi

if env TERNUX_STATE_DIR="$TMP/state-boot-crond" HOME="$TMP/home-boot-crond" bash -c '
  . "$1/lib/manager.sh"
  tnx_cmd_manager_boot enable >/dev/null || exit 1
  script="$(_tnx_manager_boot_script_path)"
  grep -q "command -v crond" "$script" || exit 1
  grep -q "pgrep -x crond" "$script" || exit 1
  grep -n "crond >/dev/null 2>&1\$" "$script" | grep -q "." || exit 1
  grep -n "crond >/dev/null 2>&1\$" "$script" | cut -d: -f1 > "$2/crond-line"
  grep -n "exec .*service start" "$script" | cut -d: -f1 > "$2/exec-line"
  [ "$(cat "$2/crond-line")" -lt "$(cat "$2/exec-line")" ] || exit 1
' _ "$ROOT" "$TMP"; then ok 'tx manager boot enable also starts crond on reboot if cronie is already installed, before starting the manager service'; else not_ok 'tx manager boot enable also starts crond on reboot if cronie is already installed, before starting the manager service'; fi

if env TERNUX_STATE_DIR="$TMP/state-backup-remove" HOME="$TMP/home-backup-remove" bash -c '
  . "$1/lib/manager.sh"
  if tnx_cmd_manager backup remove "not-a-valid-id" >/dev/null 2>&1; then exit 1; fi
  if tnx_cmd_manager backup remove "../../etc" >/dev/null 2>&1; then exit 1; fi
  if tnx_cmd_manager backup remove "20261223T000000Z-1" >/dev/null 2>&1; then exit 1; fi
  create1="$(TERNUX_JSON=1 tnx_cmd_manager backup create)" || exit 1
  bid="$(printf "%s" "$create1" | python3 -c "import json,sys; print(json.load(sys.stdin)[\"backup_id\"])")" || exit 1
  list1="$(TERNUX_JSON=1 tnx_cmd_manager backup)" || exit 1
  printf "%s" "$list1" | python3 -c "import json,sys; v=json.load(sys.stdin); assert v[\"backup_count\"]==1"
  remove1="$(TERNUX_JSON=1 tnx_cmd_manager backup remove "$bid")" || exit 1
  printf "%s" "$remove1" | python3 -c "import json,sys; v=json.load(sys.stdin); assert v[\"backup_id\"]==\"$bid\""
  list2="$(TERNUX_JSON=1 tnx_cmd_manager backup)" || exit 1
  printf "%s" "$list2" | python3 -c "import json,sys; v=json.load(sys.stdin); assert v[\"backup_count\"]==0"
  if tnx_cmd_manager backup remove "$bid" >/dev/null 2>&1; then exit 1; fi
' _ "$ROOT"; then ok 'manager.backup.remove deletes exactly the named backup, rejects malformed/path-traversal/nonexistent ids, and refuses a repeat removal'; else not_ok 'manager.backup.remove deletes exactly the named backup, rejects malformed/path-traversal/nonexistent ids, and refuses a repeat removal'; fi

if env TERNUX_STATE_DIR="$TMP/state-readonly-ops" HOME="$TMP/home-readonly-ops" bash -c '
  . "$1/lib/manager.sh"
  # Argument-kind validation must reject bad input before any handler runs.
  if tnx_cmd_manager backend set bogus-backend >/dev/null 2>&1; then exit 1; fi
  if tnx_cmd_manager theme set "bad name" >/dev/null 2>&1; then exit 1; fi
  if tnx_cmd_manager wallpaper set "../escape" >/dev/null 2>&1; then exit 1; fi
  # Arity is enforced for both the zero-argument and one-argument forms.
  if tnx_cmd_manager info extra >/dev/null 2>&1; then exit 1; fi
  if tnx_cmd_manager backend set >/dev/null 2>&1; then exit 1; fi
  if tnx_cmd_manager backend show extra >/dev/null 2>&1; then exit 1; fi
  # An unregistered verb of a registered command family is still refused.
  if tnx_cmd_manager logs tail >/dev/null 2>&1; then exit 1; fi
  if tnx_cmd_manager storage allow-all >/dev/null 2>&1; then exit 1; fi
  if tnx_cmd_manager extension install ../x >/dev/null 2>&1; then exit 1; fi
  if tnx_cmd_manager extension uninstall llama-vulkan >/dev/null 2>&1; then exit 1; fi
  if tnx_cmd_manager storage policy open >/dev/null 2>&1; then exit 1; fi
  if tnx_cmd_manager distro shell debian >/dev/null 2>&1; then exit 1; fi
  if tnx_cmd_manager update self >/dev/null 2>&1; then exit 1; fi
  for bad in /sdcard /sdcard/../x /data/x /sdcard/a:b "/sdcard/a
b"; do
    if tnx_cmd_manager storage grant "$bad" >/dev/null 2>&1; then exit 1; fi
  done
  for bad in ../x "a b" ""; do
    if tnx_cmd_manager profile save "$bad" >/dev/null 2>&1; then exit 1; fi
  done
  if tnx_cmd_manager backend set llvmpipe >/dev/null 2>&1; then exit 1; fi
' _ "$ROOT"; then ok 'read-only/mutating command operations enforce their argument kinds, arity, and reject unregistered verbs'; else not_ok 'read-only/mutating command operations enforce their argument kinds, arity, and reject unregistered verbs'; fi

# Every --json failure must be one parseable document that carries the reason,
# and the flag parser must leave everything after `--` to the guest command.
if TMP="$TMP" ROOT="$ROOT" python3 - <<'PY'
import json,os,pathlib,subprocess
tmp=pathlib.Path(os.environ["TMP"])/"json-guard"; root=os.environ["ROOT"]
for d in ("home","tmp","state","bin"): (tmp/d).mkdir(parents=True)
env={**os.environ,"HOME":str(tmp/"home"),"TMPDIR":str(tmp/"tmp"),"TERNUX_STATE_DIR":str(tmp/"state")}
env.pop("TERNUX_JSON",None)
def tx(*args,**extra):
    r=subprocess.run(["bash",root+"/bin/ternux",*args],env={**env,**extra},capture_output=True,text=True,timeout=60,stdin=subprocess.DEVNULL)
    return r.returncode,json.loads(r.stdout)
def failed(args,code,text):
    rc,out=tx("manager",*args,"--json")
    assert rc and out["command"]=="manager.error" and out["code"]==code and text in out["message"],(args,rc,out)
failed(("backend","set","llvmpipe"),"INVALID_ARGUMENTS","auto, zink or virgl")
failed(("theme","set","Nope"),"OPERATION_FAILED","Unknown theme")
failed(("profile","load","nope"),"OPERATION_FAILED","Profile not found: nope")
failed(("repair","extra"),"INVALID_ARGUMENTS","Usage:")
failed(("schedule","create","--id"),"INVALID_ARGUMENTS","Usage:")
rc,out=tx("profile","load","nope","--json"); assert rc and out["command"]=="error" and "nope" in out["message"]
rc,out=tx("backend","set","bad","--json"); assert rc and "bad" in out["message"]
rc,out=tx("manager","update","check","--json",TERNUX_UPDATE_RELEASE_API="http://127.0.0.1:9/x")
assert rc==1 and out["status"]=="unknown" and out["error"]=="release_metadata_unavailable",out
rc,out=tx("manager","extension","list","--json"); assert rc==0 and out["count"]==len(out["extensions"])>0
key=("--idempotency-key","abcdefgh12345678","--json")
assert tx("manager","profile","save","p1",*key)[1]["status"]=="saved"
assert tx("manager","profile","save","p2",*key)[1]["code"]=="IDEMPOTENCY_CONFLICT"
assert tx("manager","profile","list","--json")[1]["profiles"]=="p1"
log=subprocess.run(["bash","-c",'. "$0/lib/core.sh"; printf %s "$TERNUX_LOG_FILE"',root],env=env,capture_output=True,text=True,check=True).stdout
raw='a "q" \\ \x1b[1mb\nline2\tz'
pathlib.Path(log).parent.mkdir(parents=True,exist_ok=True); pathlib.Path(log).write_text(raw+"\n")
assert tx("logs","show","--json")[1]["content"]==raw
assert tx("manager","logs","clear","--json")[1]["changed"]=="yes" and pathlib.Path(log).read_text()==""
assert not list((tmp/"tmp").glob(".ternux-json.*"))
PY
then ok 'every --json failure is one parseable document carrying its reason'; else not_ok 'every --json failure is one parseable document carrying its reason'; fi

# A schedule must never claim to be enabled when cron did not take the change.
if env TERNUX_STATE_DIR="$TMP/state-sched-honest" HOME="$TMP/home-sched-honest" bash -c '
  mkdir -p "$HOME"; . "$1/lib/manager.sh"; . "$1/lib/manager/cron.sh"
  tnx_detect_timezone() { echo Asia/Dhaka; }
  have=0; store="$TERNUX_STATE_DIR.crontab"; refuse=0
  tnx_has_cmd() { [ "$1" != crontab ] || [ "$have" = 1 ]; }
  _tnx_manager_cron_ensure_daemon() { return 0; }
  crontab() { if [ "$1" = -l ]; then cat "$store" 2>/dev/null; elif [ "$refuse" = 1 ]; then cat >/dev/null; return 1; else cat > "$store"; fi; }
  export TERNUX_JSON=1
  field() { _tnx_schedule_read_job "$1" || return 1; echo "${_TNX_SCHEDULE_JOB_FIELDS[6]}"; }
  mk() { tnx_cmd_manager schedule create --id "$1" --name N --operation manager.backup.create --schedule "0 4 * * *" "${@:2}"; }
  mk nocron --enabled >/dev/null 2>&1; [ "$?" = 69 ] || exit 1
  field nocron >/dev/null && exit 1
  have=1
  mk far --timezone UTC | grep -q "\"timezone_applied\":\"\?false" || exit 1
  mk near | grep -q "\"timezone_applied\":\"\?true" || exit 1
  tnx_cmd_manager schedule enable --id near >/dev/null && [ "$(field near)" = true ] || exit 1
  refuse=1
  tnx_cmd_manager schedule disable --id near >/dev/null 2>&1 && exit 1
  [ "$(field near)" = true ] || exit 1
  tnx_cmd_manager schedule enable --id far >/dev/null 2>&1 && exit 1
  [ "$(field far)" = false ]
' _ "$ROOT"; then ok 'schedule records never claim a crontab change that did not happen'; else not_ok 'schedule records never claim a crontab change that did not happen'; fi

# The per-client allowlist holds in the manager itself, whatever the client does.
if env TERNUX_STATE_DIR="$TMP/state-client" HOME="$TMP/home-client" PREFIX="$TMP/prefix-client" bash -c '
  mkdir -p "$HOME"; . "$1/lib/manager.sh"; export TERNUX_JSON=1
  for client in control_center gtk tui; do
    TERNUX_MANAGER_CLIENT=$client tnx_cmd_manager theme list | grep -q "\"active\"" || exit 1
  done
  out="$(TERNUX_MANAGER_CLIENT=control_center tnx_cmd_manager stop)" && exit 1
  printf "%s" "$out" | grep -q CLIENT_NOT_ALLOWED || exit 1
  TERNUX_MANAGER_CLIENT=nobody tnx_cmd_manager theme list >/dev/null 2>&1 && exit 1
  # Checked before a durable job is created, not by the job itself.
  out="$(TERNUX_MANAGER_CLIENT=managerd tnx_cmd_manager guest install debian --background)" && exit 1
  printf "%s" "$out" | grep -q CLIENT_NOT_ALLOWED || exit 1
  TERNUX_MANAGER_CLIENT=gtk; tnx_cmd_manager theme list >/dev/null; [ -z "${TERNUX_MANAGER_CLIENT:-}" ]
' _ "$ROOT"; then ok 'TERNUX_MANAGER_CLIENT is held to the registry allowlist, before any background job'; else not_ok 'TERNUX_MANAGER_CLIENT is held to the registry allowlist, before any background job'; fi

# Commands with a text form only still answer a typed client with one document.
if env TERNUX_STATE_DIR="$TMP/state-typed" HOME="$TMP/home-typed" PREFIX="$TMP/prefix-typed" TMPDIR="$TMP" bash -c '
  mkdir -p "$HOME" "$PREFIX/tmp"; . "$1/lib/manager.sh"; export TERNUX_JSON=1
  tnx_has_cmd() { [ "$1" != proot-distro ] && command -v "$1" >/dev/null; }
  tnx_cmd_manager storage policy deny-all && echo && tnx_cmd_manager storage status && echo &&
    tnx_cmd_manager distro list && echo && tnx_cmd_manager profile save sample && echo && tnx_cmd_manager profile compare sample && echo &&
    tnx_cmd_manager wallpaper current && echo && tnx_cmd_manager logs show
' _ "$ROOT" > "$TMP/typed-result" 2>/dev/null && python3 - "$TMP/typed-result" <<'PY'
import json, sys
policy, status, distros, saved, compared, wallpaper, logs = [json.loads(line) for line in open(sys.argv[1]) if line.strip()]
assert status["policy"] == "none"
assert {"debian", "alpine"} <= {row["name"] for row in distros["profiles"]} and distros["images"] == []
assert all(isinstance(row["installed"], bool) and isinstance(row["display"], int) for row in distros["profiles"])
assert compared["difference_count"] == 0 and all(row["same"] is True for row in compared["properties"]) and len(compared["properties"]) == 8
assert all(isinstance(reply, dict) and reply["command"] for reply in (policy, saved, wallpaper, logs))
PY
then ok 'the typed storage, distro, profile, wallpaper and logs operations each answer with one JSON document'; else not_ok 'the typed storage, distro, profile, wallpaper and logs operations each answer with one JSON document'; fi

# Runs: every trigger takes the same lock and leaves a record behind.
if env TERNUX_STATE_DIR="$TMP/state-runs" HOME="$TMP/home-runs" PREFIX="$TMP/prefix-runs" TERNUX_LOG_DIR="$TMP/runs-log" bash -c '
  mkdir -p "$HOME"; . "$1/lib/manager.sh"; . "$1/lib/manager/cron.sh"; export TERNUX_JSON=1
  store="$HOME/crontab"
  tnx_has_cmd() { [ "$1" = crontab ] || command -v "$1" >/dev/null; }
  _tnx_manager_cron_ensure_daemon() { return 0; }
  crontab() { if [ "$1" = -l ]; then cat "$store" 2>/dev/null; else cat > "$store"; fi; }
  states() { tnx_cmd_manager schedule history --id job | python3 -c "import json,sys; print(*[r[\"trigger\"]+\":\"+r[\"state\"] for r in json.load(sys.stdin)[\"runs\"]])"; }
  tnx_cmd_manager schedule create --id job --name N --operation manager.backup.create --schedule "0 4 * * *" --timezone Etc/GMT+5 --enabled >/dev/null || exit 1
  grep -q "/bin/ternux schedule run --id job --scheduled >>" "$store" || exit 1
  [ -z "$(states)" ] || exit 1
  handler() { [ ! -e "$HOME/fail" ]; }
  TNX_MANAGER_OPERATION_HANDLER[manager.backup.create]=handler
  tnx_cmd_manager schedule run --id job --scheduled | grep -q "\"state\":\"SUCCEEDED\"" || exit 1
  touch "$HOME/fail"; sleep 1
  tnx_cmd_manager schedule run --id job >/dev/null 2>&1 && exit 1
  [ "$(states)" = "manual:FAILED scheduled:SUCCEEDED" ] || exit 1
  # A held lock is another run of the same job.
  dir="$TERNUX_STATE_DIR/schedule/runs/job"; sleep 1
  exec {held}>"$dir/.lock"; flock -xn "$held" || exit 1
  (exec {held}>&-; tnx_cmd_manager schedule run --id job --scheduled) | grep -q ALREADY_RUNNING || exit 1
  exec {held}>&-
  [ "$(states)" = "scheduled:SKIPPED manual:FAILED scheduled:SUCCEEDED" ] || exit 1
  # Nobody holds the lock, so a run left RUNNING was killed. Only 50 are kept.
  for n in $(seq 100 160); do printf "1\t20200101T000$n-1\tmanual\tRUNNING\t-\t-\t-\n" > "$dir/20200101T000$n-1"; done
  rm "$HOME/fail"; sleep 1
  tnx_cmd_manager schedule run --id job >/dev/null || exit 1
  all="$(states)"; [ "$(wc -w <<<"$all")" = 50 ] || exit 1
  [[ "$all" == "manual:SUCCEEDED scheduled:SKIPPED manual:FAILED scheduled:SUCCEEDED manual:INTERRUPTED"* && "$all" != *RUNNING* ]] || exit 1
  tnx_cmd_manager schedule run --id absent >/dev/null 2>&1 && exit 1
  tnx_cmd_manager schedule remove --id job >/dev/null && [ ! -e "$dir" ] || exit 1
  # A line from a version without run history is rewritten when enabled again.
  printf "%s\n%s\n" "$(_tnx_manager_cron_marker backup-create)" "0 3 * * * $PREFIX/bin/ternux manager backup create >>x 2>&1" > "$store"
  printf "5 5 * * * mine\n" >> "$store"
  tnx_cmd_manager cron enable --job backup-create | grep -q "\"already_enabled\":\"yes\"" || exit 1
  [ "$(grep -c "schedule run --id backup-create --scheduled" "$store")" = 1 ] && ! grep -q "manager backup create" "$store" && grep -qx "5 5 \* \* \* mine" "$store"
' _ "$ROOT"; then ok 'schedule run records every trigger, skips an overlap, marks a killed run and keeps 50'; else not_ok 'schedule run records every trigger, skips an overlap, marks a killed run and keeps 50'; fi

# An update that cannot save its record puts the previous cron line back.
if env TERNUX_STATE_DIR="$TMP/state-upd" HOME="$TMP/home-upd" PREFIX="$TMP/prefix-upd" bash -c '
  mkdir -p "$HOME"; . "$1/lib/manager.sh"; . "$1/lib/manager/cron.sh"; export TERNUX_JSON=1
  store="$HOME/crontab"; tnx_has_cmd() { return 0; }; _tnx_manager_cron_ensure_daemon() { return 0; }
  crontab() { if [ "$1" = -l ]; then cat "$store" 2>/dev/null; else cat > "$store"; fi; }
  tnx_cmd_manager schedule create --id job --name N --operation manager.doctor --schedule "0 4 * * *" --enabled >/dev/null || exit 1
  _tnx_schedule_write_job() { return 1; }
  tnx_cmd_manager schedule update --id job --name N --schedule "0 5 * * *" >/dev/null 2>&1 && exit 1
  grep -q "^0 4 \* \* \* " "$store" && ! grep -q "^0 5" "$store"
' _ "$ROOT"; then ok 'a failed schedule update leaves the previous cron line in place'; else not_ok 'a failed schedule update leaves the previous cron line in place'; fi

printf '1..%d\n# pass %d\n# fail %d\n' "$((pass+fail))" "$pass" "$fail"
[ "$fail" -eq 0 ]
