# =============================================================================
# Ternux native manager snapshots and staged display migration
#
# Copyright (c) 2026 Sobuj Miah (@soobujmiah)
# Licensed under the GNU General Public License v3.0 or later.
# =============================================================================
. "$(dirname "${BASH_SOURCE[0]}")/core.sh"
. "$(dirname "${BASH_SOURCE[0]}")/desktop.sh"
. "$(dirname "${BASH_SOURCE[0]}")/detect.sh"
. "$(dirname "${BASH_SOURCE[0]}")/distro.sh"
. "$(dirname "${BASH_SOURCE[0]}")/doctor.sh"

TNX_MANAGER_GUESTS=()
TNX_MANAGER_DISPLAY_ENTRY_JSON=""
TNX_MANAGER_PLAN_INPUT=""
TNX_MANAGER_PLAN_ID=""
TNX_MANAGER_MOVE_NAMES=()
TNX_MANAGER_BLOCKED_NAMES=()
TNX_MANAGER_PLAN_BLOCKED=false
TNX_MANAGER_IDEMPOTENCY_KEY=""
declare -Ag TNX_MANAGER_MOVE_TO=()
TNX_MANAGER_BACKUP_ITEMS_JSON=""
TNX_MANAGER_BACKUP_FIRST=1
declare -ag TNX_MANAGER_BACKUP_LINES=()

declare -Ag TNX_MANAGER_OPERATION_HANDLER=(
  [manager.adb]=tnx_manager_adb
  [manager.app.install]=tnx_manager_op_app_install
  [manager.app.list]=tnx_manager_op_app_list
  [manager.app.remove]=tnx_manager_op_app_remove
  [manager.backend.detect]=tnx_manager_op_backend_detect
  [manager.backend.set]=tnx_manager_op_backend_set
  [manager.backend.show]=tnx_manager_op_backend_show
  [manager.backend.update]=tnx_manager_op_backend_update
  [manager.backup]=tnx_manager_backup
  [manager.backup.create]=tnx_manager_op_backup_create
  [manager.backup.recover]=tnx_manager_op_backup_recover
  [manager.backup.remove]=tnx_manager_op_backup_remove
  [manager.backup.restore]=tnx_manager_op_backup_restore
  [manager.benchmark]=tnx_manager_op_benchmark
  [manager.blender.eevee_path]=tnx_manager_op_blender_eevee_path
  [manager.blender.mcp_install]=tnx_manager_op_blender_mcp_install
  [manager.blender.status]=tnx_manager_op_blender_status
  [manager.boot.disable]=tnx_manager_op_boot_disable
  [manager.boot.enable]=tnx_manager_op_boot_enable
  [manager.boot.status]=tnx_manager_op_boot_status
  [manager.capabilities]=tnx_manager_capabilities
  [manager.cron]=tnx_manager_cron
  [manager.cron.disable]=tnx_manager_op_cron_disable
  [manager.cron.enable]=tnx_manager_op_cron_enable
  [manager.displays]=tnx_manager_displays
  [manager.distro.image_install]=tnx_manager_op_distro_image_install
  [manager.distro.list]=tnx_manager_op_distro_list
  [manager.distro.search]=tnx_manager_op_distro_search
  [manager.doctor]=tnx_manager_doctor
  [manager.extension.install]=tnx_manager_op_extension_install
  [manager.extension.list]=tnx_manager_op_extension_list
  [manager.extension.remove]=tnx_manager_op_extension_remove
  [manager.extension.repair]=tnx_manager_op_extension_repair
  [manager.gpu.show]=tnx_manager_op_gpu_show
  [manager.guest.install]=tnx_manager_op_guest_install
  [manager.guest.restart]=tnx_manager_op_guest_restart
  [manager.guest.start]=tnx_manager_op_guest_start
  [manager.guest.stop]=tnx_manager_op_guest_stop
  [manager.guest.uninstall]=tnx_manager_op_guest_uninstall
  [manager.guests]=tnx_manager_guests
  [manager.info]=tnx_manager_op_info
  [manager.job.cancel]=tnx_manager_job_cancel
  [manager.job.status]=tnx_manager_job_status
  [manager.logs.clear]=tnx_manager_op_logs_clear
  [manager.logs.list]=tnx_manager_op_logs_list
  [manager.logs.show]=tnx_manager_op_logs_show
  [manager.migrate.apply]=tnx_manager_op_migrate_apply
  [manager.migrate.recover]=tnx_manager_op_migrate_recover
  [manager.profile.compare]=tnx_manager_op_profile_compare
  [manager.profile.list]=tnx_manager_op_profile_list
  [manager.profile.load]=tnx_manager_op_profile_load
  [manager.profile.save]=tnx_manager_op_profile_save
  [manager.profile.show]=tnx_manager_op_profile_show
  [manager.repair]=tnx_manager_op_repair
  [manager.restart]=tnx_manager_op_restart
  [manager.schedule.cancel]=tnx_manager_schedule_cancel
  [manager.schedule.create]=tnx_manager_op_schedule_create
  [manager.schedule.disable]=tnx_manager_op_schedule_disable
  [manager.schedule.enable]=tnx_manager_op_schedule_enable
  [manager.schedule.history]=tnx_manager_op_schedule_history
  [manager.schedule.list]=tnx_manager_schedule_list
  [manager.schedule.preview]=tnx_manager_schedule_preview
  [manager.schedule.remove]=tnx_manager_op_schedule_remove
  [manager.schedule.run]=tnx_manager_op_schedule_run
  [manager.schedule.scripts]=tnx_manager_schedule_scripts
  [manager.schedule.scripts.approve]=tnx_manager_schedule_script_approve
  [manager.schedule.scripts.revoke]=tnx_manager_schedule_script_revoke
  [manager.schedule.update]=tnx_manager_op_schedule_update
  [manager.ssh]=tnx_manager_ssh
  [manager.ssh.enroll]=tnx_manager_op_ssh_enroll
  [manager.ssh.start]=tnx_manager_op_ssh_start
  [manager.ssh.stop]=tnx_manager_op_ssh_stop
  [manager.start]=tnx_manager_op_start
  [manager.state]=tnx_manager_op_state
  [manager.status]=tnx_manager_status
  [manager.stop]=tnx_manager_op_stop
  [manager.storage.grant]=tnx_manager_op_storage_grant
  [manager.storage.list]=tnx_manager_op_storage_list
  [manager.storage.policy]=tnx_manager_op_storage_policy
  [manager.storage.revoke]=tnx_manager_op_storage_revoke
  [manager.storage.status]=tnx_manager_op_storage_status
  [manager.theme.list]=tnx_manager_op_theme_list
  [manager.theme.set]=tnx_manager_op_theme_set
  [manager.theme.show]=tnx_manager_op_theme_show
  [manager.update.check]=tnx_manager_op_update_check
  [manager.update.run]=tnx_manager_op_update_run
  [manager.verify]=tnx_manager_op_verify
  [manager.wallpaper.current]=tnx_manager_op_wallpaper_current
  [manager.wallpaper.list]=tnx_manager_op_wallpaper_list
  [manager.wallpaper.refresh]=tnx_manager_op_wallpaper_refresh
  [manager.wallpaper.set]=tnx_manager_op_wallpaper_set
  [manager.workload.list]=tnx_manager_op_workload_list
)
declare -Ag TNX_MANAGER_OPERATION_DESCRIPTION=(
  [manager.adb]="Read-only, loopback-only ADB server diagnostic; never invokes adb or changes server state."
  [manager.app.install]="Install programs for the Termux desktop from Termux's own repositories; downloads files."
  [manager.app.list]="List the programs offered for the Termux desktop and which of them are installed."
  [manager.app.remove]="Remove one program of the Termux desktop; its settings are kept."
  [manager.backend.detect]="Detect the GPU backend for this device and select it."
  [manager.backend.set]="Select the GPU backend used by guest desktops."
  [manager.backend.show]="Read the selected GPU backend, renderer and Vulkan state."
  [manager.backend.update]="Refresh the validated Turnip GPU driver in managed guests; downloads files."
  [manager.backup]="Read-only inventory of allowlisted configuration state and existing backup archives."
  [manager.backup.create]="Create a configuration backup archive."
  [manager.backup.recover]="Recover an interrupted configuration restore journal."
  [manager.backup.remove]="Permanently delete one backup archive by its exact ID."
  [manager.backup.restore]="Restore a previously inspected backup using its exact manifest digest."
  [manager.benchmark]="Read-only device benchmark summary (same as 'tx benchmark')."
  [manager.blender.eevee_path]="Install the headless EEVEE GPU path (Blender, Xvfb and the ternux-blender-eevee helper) in the selected guest."
  [manager.blender.mcp_install]="Install the custom Blender GPU MCP server in the selected guest and write its client registration snippet."
  [manager.blender.status]="Read Blender, EEVEE GPU path and Blender GPU MCP state in the selected guest."
  [manager.boot.disable]="Disable optional Termux:Boot autostart for the manager service."
  [manager.boot.enable]="Enable optional Termux:Boot autostart for the manager service and, if already installed, cronie's crond."
  [manager.boot.status]="Read optional Termux:Boot autostart state for the manager service."
  [manager.capabilities]="List registered manager operations and declared execution safety features."
  [manager.cron]="Read-only cron daemon and Ternux-owned job registry diagnostic."
  [manager.cron.disable]="Disable the specified Ternux-owned scheduled job."
  [manager.cron.enable]="Enable the specified Ternux-owned scheduled job."
  [manager.displays]="Read current and planned workspace display assignments."
  [manager.distro.image_install]="Add a shell-only guest from an OCI image, registered for uninstall."
  [manager.distro.list]="List every managed desktop profile and its install state."
  [manager.distro.search]="Search the PRoot-Distro image catalog."
  [manager.doctor]="Read-only full diagnostic scan (same checks as 'tx doctor'), categorized by system/host/guest/graphics/extensions."
  [manager.extension.install]="Install one registered Linux extension in the selected guest; downloads files."
  [manager.extension.list]="List registered Linux extensions and whether each is installed in the selected guest."
  [manager.extension.remove]="Remove one installed Linux extension from the selected guest."
  [manager.extension.repair]="Reinstall one registered Linux extension in the selected guest."
  [manager.gpu.show]="Read detected GPU and driver details."
  [manager.guest.install]="Install a new Ternux-managed guest by distro name, resumable; identical to 'tx install --distro NAME --resume --yes'."
  [manager.guest.restart]="Restart a Ternux desktop guest by name; identical to the top-level 'ternux restart' command."
  [manager.guest.start]="Start an installed Ternux desktop guest by name; identical to the top-level 'ternux start' command."
  [manager.guest.stop]="Stop a running Ternux desktop guest by name; identical to the top-level 'ternux stop' command."
  [manager.guest.uninstall]="Permanently remove an installed, Ternux-registered guest and its files; identical to 'tx distro uninstall NAME --yes'."
  [manager.guests]="List installed PRoot guests and their desktop profiles."
  [manager.info]="Read-only device and software summary (same as 'tx info')."
  [manager.job.cancel]="Cancel one queued or running background job."
  [manager.job.status]="Report the durable state of a job recorded by Control Center or another manager client."
  [manager.logs.clear]="Empty the main Ternux log file."
  [manager.logs.list]="List available Ternux log files."
  [manager.logs.show]="Read the last 200 lines of the main Ternux log."
  [manager.migrate.apply]="Apply an exact, current display migration plan."
  [manager.migrate.recover]="Recover interrupted display migration journals."
  [manager.profile.compare]="Compare a saved device profile with the current device."
  [manager.profile.list]="List saved device profiles."
  [manager.profile.load]="Read one saved device profile by name; does not change any setting."
  [manager.profile.save]="Save the detected device profile under a name, replacing a profile with the same name."
  [manager.profile.show]="Read the saved device profile."
  [manager.repair]="Run the bounded host and guest repairs (same as 'tx repair'); may install packages."
  [manager.restart]="Restart the supervised manager service."
  [manager.schedule.cancel]="Stop the current run of one scheduled job."
  [manager.schedule.create]="Create a new named scheduled job referencing an allowlisted schedulable operation."
  [manager.schedule.disable]="Disable the specified scheduled job's crontab trigger, keeping its record."
  [manager.schedule.enable]="Enable the specified scheduled job's crontab trigger."
  [manager.schedule.history]="List the recorded runs of one scheduled job, newest first."
  [manager.schedule.list]="Read-only list of Ternux-owned scheduled jobs and their durable records."
  [manager.schedule.preview]="Show when a cron schedule would next run on this device."
  [manager.schedule.remove]="Permanently remove a scheduled job's crontab trigger and durable record."
  [manager.schedule.run]="Run one scheduled job now; a job never overlaps itself."
  [manager.schedule.scripts]="List the scripts in the Ternux job directory and whether each one is approved."
  [manager.schedule.scripts.approve]="Allow one reviewed script, by its exact content, to run as a scheduled job."
  [manager.schedule.scripts.revoke]="Withdraw the approval of one script."
  [manager.schedule.update]="Update a scheduled job's name, schedule, or timezone."
  [manager.ssh]="Read-only OpenSSH diagnostic; never reads key or credential content."
  [manager.ssh.enroll]="Enroll a validated public SSH key."
  [manager.ssh.start]="Start the loopback-restricted SSH service."
  [manager.ssh.stop]="Stop the managed SSH service."
  [manager.start]="Start the optional manager service under its crash-restart supervisor."
  [manager.state]="Read-only Ternux installation state summary (same as 'tx state')."
  [manager.status]="Read Native Termux manager and desktop status."
  [manager.stop]="Stop the supervised manager service."
  [manager.storage.grant]="Grant managed guests access to one directory below Android shared storage."
  [manager.storage.list]="List the Android storage directories granted to managed guests."
  [manager.storage.policy]="Choose whether future guest sessions see all, none, or only granted Android storage."
  [manager.storage.revoke]="Revoke one granted Android shared-storage directory."
  [manager.storage.status]="Read the shared-storage policy and its granted directories."
  [manager.theme.list]="List available Ternux desktop themes."
  [manager.theme.set]="Set the Ternux desktop theme."
  [manager.theme.show]="Read the active desktop theme."
  [manager.update.check]="Check for a newer stable Ternux release over the network; installs nothing."
  [manager.update.run]="Install the newest stable Ternux release, with rollback on failure; downloads files."
  [manager.verify]="Read-only guest qualification check (same as 'tx verify')."
  [manager.wallpaper.current]="Read the selected wallpaper and its colorway."
  [manager.wallpaper.list]="List available Ternux wallpapers."
  [manager.wallpaper.refresh]="Reapply the selected wallpaper for the active theme."
  [manager.wallpaper.set]="Set the Ternux desktop wallpaper."
  [manager.workload.list]="List the optional software a new guest can be installed with."
)
# "control_center_snapshot" is a promise about the reply, not only a
# permission: the browser snapshot runs every operation carrying it on each
# refresh and rejects the whole snapshot unless the JSON "command" field is the
# operation's own ID. Handlers that reuse a top-level command (manager.info
# replies as "info") must not carry it. tests/manager_api.sh checks this.
#
# Every operation is open to every interactive client. The one exception is the
# manager daemon's own start/stop/restart, which a browser tab must not reach.
declare -Ag TNX_MANAGER_OPERATION_CLIENTS=(
  [manager.adb]="cli,control_center,gtk,tui"
  [manager.app.install]="cli,control_center,gtk,tui"
  [manager.app.list]="cli,control_center,gtk,tui"
  [manager.app.remove]="cli,control_center,gtk,tui"
  [manager.backend.detect]="cli,control_center,gtk,tui"
  [manager.backend.set]="cli,control_center,gtk,tui"
  [manager.backend.show]="cli,control_center,gtk,tui"
  [manager.backend.update]="cli,control_center,gtk,tui"
  [manager.backup]="cli,control_center,gtk,tui"
  [manager.backup.create]="cli,control_center,gtk,tui"
  [manager.backup.recover]="cli,control_center,gtk,tui"
  [manager.backup.remove]="cli,control_center,gtk,tui"
  [manager.backup.restore]="cli,control_center,gtk,tui"
  [manager.benchmark]="cli,control_center,gtk,tui"
  [manager.blender.eevee_path]="cli,control_center,gtk,tui"
  [manager.blender.mcp_install]="cli,control_center,gtk,tui"
  [manager.blender.status]="cli,control_center,gtk,tui"
  [manager.boot.disable]="cli,control_center,gtk,tui"
  [manager.boot.enable]="cli,control_center,gtk,tui"
  [manager.boot.status]="cli,control_center,gtk,tui"
  [manager.capabilities]="cli,control_center,control_center_snapshot,managerd,gtk,tui"
  [manager.cron]="cli,control_center,gtk,tui"
  [manager.cron.disable]="cli,control_center,gtk,tui"
  [manager.cron.enable]="cli,control_center,gtk,tui"
  [manager.displays]="cli,control_center,control_center_snapshot,managerd,gtk,tui"
  [manager.distro.image_install]="cli,control_center,gtk,tui"
  [manager.distro.list]="cli,control_center,gtk,tui"
  [manager.distro.search]="cli,control_center,gtk,tui"
  [manager.doctor]="cli,control_center,gtk,tui"
  [manager.extension.install]="cli,control_center,gtk,tui"
  [manager.extension.list]="cli,control_center,gtk,tui"
  [manager.extension.remove]="cli,control_center,gtk,tui"
  [manager.extension.repair]="cli,control_center,gtk,tui"
  [manager.gpu.show]="cli,control_center,gtk,tui"
  [manager.guest.install]="cli,control_center,gtk,tui"
  [manager.guest.restart]="cli,control_center,gtk,tui"
  [manager.guest.start]="cli,control_center,gtk,tui"
  [manager.guest.stop]="cli,control_center,gtk,tui"
  [manager.guest.uninstall]="cli,control_center,gtk,tui"
  [manager.guests]="cli,control_center,control_center_snapshot,managerd,gtk,tui"
  [manager.info]="cli,control_center,gtk,tui"
  [manager.job.cancel]="cli,control_center,gtk,tui"
  [manager.job.status]="cli,control_center,gtk,tui"
  [manager.logs.clear]="cli,control_center,gtk,tui"
  [manager.logs.list]="cli,control_center,gtk,tui"
  [manager.logs.show]="cli,control_center,gtk,tui"
  [manager.migrate.apply]="cli,control_center,gtk,tui"
  [manager.migrate.recover]="cli,control_center,gtk,tui"
  [manager.profile.compare]="cli,control_center,gtk,tui"
  [manager.profile.list]="cli,control_center,gtk,tui"
  [manager.profile.load]="cli,control_center,gtk,tui"
  [manager.profile.save]="cli,control_center,gtk,tui"
  [manager.profile.show]="cli,control_center,gtk,tui"
  [manager.repair]="cli,control_center,gtk,tui"
  [manager.restart]="cli,gtk,tui"
  [manager.schedule.cancel]="cli,control_center,gtk,tui"
  [manager.schedule.create]="cli,control_center,gtk,tui"
  [manager.schedule.disable]="cli,control_center,gtk,tui"
  [manager.schedule.enable]="cli,control_center,gtk,tui"
  [manager.schedule.history]="cli,control_center,gtk,tui"
  [manager.schedule.list]="cli,control_center,gtk,tui"
  [manager.schedule.preview]="cli,control_center,gtk,tui"
  [manager.schedule.remove]="cli,control_center,gtk,tui"
  [manager.schedule.run]="cli,control_center,gtk,tui"
  [manager.schedule.scripts]="cli,control_center,gtk,tui"
  [manager.schedule.scripts.approve]="cli,control_center,gtk,tui"
  [manager.schedule.scripts.revoke]="cli,control_center,gtk,tui"
  [manager.schedule.update]="cli,control_center,gtk,tui"
  [manager.ssh]="cli,control_center,gtk,tui"
  [manager.ssh.enroll]="cli,control_center,gtk,tui"
  [manager.ssh.start]="cli,control_center,gtk,tui"
  [manager.ssh.stop]="cli,control_center,gtk,tui"
  [manager.start]="cli,gtk,tui"
  [manager.state]="cli,control_center,gtk,tui"
  [manager.status]="cli,control_center,control_center_snapshot,managerd,gtk,tui"
  [manager.stop]="cli,gtk,tui"
  [manager.storage.grant]="cli,control_center,gtk,tui"
  [manager.storage.list]="cli,control_center,gtk,tui"
  [manager.storage.policy]="cli,control_center,gtk,tui"
  [manager.storage.revoke]="cli,control_center,gtk,tui"
  [manager.storage.status]="cli,control_center,gtk,tui"
  [manager.theme.list]="cli,control_center,gtk,tui"
  [manager.theme.set]="cli,control_center,gtk,tui"
  [manager.theme.show]="cli,control_center,gtk,tui"
  [manager.update.check]="cli,control_center,gtk,tui"
  [manager.update.run]="cli,control_center,gtk,tui"
  [manager.verify]="cli,control_center,gtk,tui"
  [manager.wallpaper.current]="cli,control_center,gtk,tui"
  [manager.wallpaper.list]="cli,control_center,gtk,tui"
  [manager.wallpaper.refresh]="cli,control_center,gtk,tui"
  [manager.wallpaper.set]="cli,control_center,gtk,tui"
  [manager.workload.list]="cli,control_center,gtk,tui"
)
declare -Ag TNX_MANAGER_OPERATION_ACCESS=(
  [manager.app.install]="mutating"
  [manager.app.remove]="mutating"
  [manager.backend.detect]="mutating"
  [manager.backend.set]="mutating"
  [manager.backend.update]="mutating"
  [manager.backup.create]="mutating"
  [manager.backup.recover]="mutating"
  [manager.backup.remove]="mutating"
  [manager.backup.restore]="mutating"
  [manager.blender.eevee_path]="mutating"
  [manager.blender.mcp_install]="mutating"
  [manager.boot.disable]="mutating"
  [manager.boot.enable]="mutating"
  [manager.cron.disable]="mutating"
  [manager.cron.enable]="mutating"
  [manager.distro.image_install]="mutating"
  [manager.extension.install]="mutating"
  [manager.extension.remove]="mutating"
  [manager.extension.repair]="mutating"
  [manager.guest.install]="mutating"
  [manager.guest.restart]="mutating"
  [manager.guest.start]="mutating"
  [manager.guest.stop]="mutating"
  [manager.guest.uninstall]="mutating"
  [manager.job.cancel]="mutating"
  [manager.logs.clear]="mutating"
  [manager.migrate.apply]="mutating"
  [manager.migrate.recover]="mutating"
  [manager.profile.save]="mutating"
  [manager.repair]="mutating"
  [manager.restart]="mutating"
  [manager.schedule.cancel]="mutating"
  [manager.schedule.create]="mutating"
  [manager.schedule.disable]="mutating"
  [manager.schedule.enable]="mutating"
  [manager.schedule.remove]="mutating"
  [manager.schedule.run]="mutating"
  [manager.schedule.scripts.approve]="mutating"
  [manager.schedule.scripts.revoke]="mutating"
  [manager.schedule.update]="mutating"
  [manager.ssh.enroll]="mutating"
  [manager.ssh.start]="mutating"
  [manager.ssh.stop]="mutating"
  [manager.start]="mutating"
  [manager.stop]="mutating"
  [manager.storage.grant]="mutating"
  [manager.storage.policy]="mutating"
  [manager.storage.revoke]="mutating"
  [manager.theme.set]="mutating"
  [manager.update.run]="mutating"
  [manager.wallpaper.refresh]="mutating"
  [manager.wallpaper.set]="mutating"
)
declare -Ag TNX_MANAGER_OPERATION_ARGUMENT_COUNT=(
  [manager.app.install]=1
  [manager.app.remove]=1
  [manager.backend.set]=1
  [manager.backup.remove]=1
  [manager.backup.restore]=1
  [manager.cron.disable]=1
  [manager.cron.enable]=1
  [manager.distro.image_install]=2
  [manager.distro.search]=1
  [manager.extension.install]=1
  [manager.extension.remove]=1
  [manager.extension.repair]=1
  [manager.guest.install]=2
  [manager.guest.restart]=2
  [manager.guest.start]=2
  [manager.guest.stop]=2
  [manager.guest.uninstall]=2
  [manager.job.cancel]=1
  [manager.job.status]=1
  [manager.migrate.apply]=1
  [manager.profile.compare]=1
  [manager.profile.load]=1
  [manager.profile.save]=1
  [manager.schedule.cancel]=1
  [manager.schedule.create]=6
  [manager.schedule.disable]=1
  [manager.schedule.enable]=1
  [manager.schedule.history]=1
  [manager.schedule.preview]=1
  [manager.schedule.remove]=1
  [manager.schedule.run]=2
  [manager.schedule.scripts.approve]=2
  [manager.schedule.scripts.revoke]=1
  [manager.schedule.update]=4
  [manager.ssh.enroll]=1
  [manager.storage.grant]=1
  [manager.storage.policy]=1
  [manager.storage.revoke]=1
  [manager.theme.set]=1
  [manager.wallpaper.set]=1
)
declare -Ag TNX_MANAGER_OPERATION_ARGUMENT_KIND=(
  [manager.app.install]="app-list"
  [manager.app.remove]="app-name"
  [manager.backend.set]="backend-name"
  [manager.backup.remove]="backup-id"
  [manager.backup.restore]="sha256-manifest"
  [manager.cron.disable]="cron-job"
  [manager.cron.enable]="cron-job"
  [manager.distro.image_install]="image-reference"
  [manager.distro.search]="search-query"
  [manager.extension.install]="extension-name"
  [manager.extension.remove]="extension-name"
  [manager.extension.repair]="extension-name"
  [manager.guest.install]="guest-install"
  [manager.guest.restart]="guest-name-plan"
  [manager.guest.start]="guest-name-plan"
  [manager.guest.stop]="guest-name-plan"
  [manager.guest.uninstall]="guest-name-plan"
  [manager.job.cancel]="job-id"
  [manager.job.status]="job-id"
  [manager.migrate.apply]="sha256-plan"
  [manager.profile.compare]="profile-name"
  [manager.profile.load]="profile-name"
  [manager.profile.save]="profile-name"
  [manager.schedule.cancel]="schedule-id"
  [manager.schedule.create]="schedule-create"
  [manager.schedule.disable]="schedule-id"
  [manager.schedule.enable]="schedule-id"
  [manager.schedule.history]="schedule-id"
  [manager.schedule.preview]="cron-expression"
  [manager.schedule.remove]="schedule-id"
  [manager.schedule.run]="schedule-run"
  [manager.schedule.scripts.approve]="script-digest"
  [manager.schedule.scripts.revoke]="script-name"
  [manager.schedule.update]="schedule-update"
  [manager.ssh.enroll]="ssh-public-key"
  [manager.storage.grant]="storage-path"
  [manager.storage.policy]="storage-policy"
  [manager.storage.revoke]="storage-path"
  [manager.theme.set]="theme-name"
  [manager.wallpaper.set]="wallpaper-name"
)
. "$(dirname "${BASH_SOURCE[0]}")/manager/adb.sh"
. "$(dirname "${BASH_SOURCE[0]}")/manager/backup.sh"
. "$(dirname "${BASH_SOURCE[0]}")/manager/ssh.sh"
. "$(dirname "${BASH_SOURCE[0]}")/manager/cron.sh"
. "$(dirname "${BASH_SOURCE[0]}")/manager/idempotency.sh"

# Compatibility adapters: every manager mutation is registered above and
# reaches its existing implementation through the same typed dispatcher.
tnx_manager_op_backup_create() { tnx_manager_backup_create; }
tnx_manager_op_backup_recover() { tnx_manager_backup_recover_pending; }
tnx_manager_op_backup_remove() { tnx_manager_backup_remove "$1"; }
tnx_manager_op_backup_restore() { _tnx_manager_idempotent_call manager.backup.restore "$1" -- tnx_manager_backup_restore "$1"; }
tnx_manager_op_boot_disable() { tnx_cmd_manager_boot disable; }
tnx_manager_op_boot_enable() { tnx_cmd_manager_boot enable; }
tnx_manager_op_boot_status() { tnx_cmd_manager_boot status; }
tnx_manager_op_cron_disable() { tnx_manager_cron_disable "$1"; }
tnx_manager_op_cron_enable() { tnx_manager_cron_enable "$1"; }

# ---------------------------------------------------------------------------
# Read-only inspection operations (GUI-005, first batch). These wrap CLI
# commands that already existed but had no typed operation, so no non-CLI
# client could reach them -- `tx info`, `tx state`, `tx backend show` and
# friends were CLI-only by omission, not by design.
#
# Each handler delegates to the exact same tnx_cmd_* function `tx <command>`
# runs, so there is one implementation and one JSON shape per command, not a
# manager-specific fork of it. `tx ...` only sources lib/manager.sh
# (bin/ternux maps the whole manager/web/gui/tui family to it), so each
# handler loads its own library on demand rather than making every manager
# invocation pay for every library up front.
# ---------------------------------------------------------------------------
_tnx_manager_need() {
  local probe="$1" lib="$2"
  declare -F "$probe" >/dev/null 2>&1 && return 0
  local path="${_TNX_LIB_DIR:-$(dirname "${BASH_SOURCE[0]}")}/$lib.sh"
  [ -f "$path" ] || { tnx_manager_error "OPERATION_UNAVAILABLE" "Ternux library '$lib' is missing."; return 69; }
  # shellcheck disable=SC1090
  . "$path" || { tnx_manager_error "OPERATION_UNAVAILABLE" "Could not load Ternux library '$lib'."; return 69; }
}

tnx_manager_op_info()           { _tnx_manager_need tnx_cmd_info info           && tnx_cmd_info; }
tnx_manager_op_state()          { _tnx_manager_need tnx_cmd_state state         && tnx_cmd_state; }
tnx_manager_op_benchmark()      { _tnx_manager_need tnx_cmd_benchmark benchmark && tnx_cmd_benchmark; }
tnx_manager_op_backend_show()   { _tnx_manager_need tnx_cmd_backend backend     && tnx_cmd_backend show; }
tnx_manager_op_gpu_show()       { _tnx_manager_need tnx_cmd_gpu backend         && tnx_cmd_gpu show; }
tnx_manager_op_theme_show()     { _tnx_manager_need tnx_cmd_theme theme         && tnx_cmd_theme show; }
tnx_manager_op_wallpaper_list() { _tnx_manager_need tnx_cmd_wallpaper wallpaper && tnx_cmd_wallpaper list; }
tnx_manager_op_profile_show()   { _tnx_manager_need tnx_cmd_profile profile     && tnx_cmd_profile show; }
tnx_manager_op_logs_list()      { _tnx_manager_need tnx_cmd_logs logs           && tnx_cmd_logs list; }
tnx_manager_op_storage_status() { _tnx_manager_need tnx_cmd_storage storage     && tnx_cmd_storage status; }
tnx_manager_op_storage_list()   { _tnx_manager_need tnx_cmd_storage storage     && tnx_cmd_storage list; }
tnx_manager_op_verify()         { _tnx_manager_need tnx_cmd_verify doctor       && tnx_cmd_verify; }
tnx_manager_op_theme_list()     { _tnx_manager_need tnx_cmd_theme theme         && tnx_cmd_theme list; }
tnx_manager_op_theme_set()      { _tnx_manager_need tnx_cmd_theme theme         && tnx_cmd_theme set "$1"; }
tnx_manager_op_backend_set()    { _tnx_manager_need tnx_cmd_backend backend     && tnx_cmd_backend set "$1"; }
tnx_manager_op_wallpaper_set()  { _tnx_manager_need tnx_cmd_wallpaper wallpaper && tnx_cmd_wallpaper set "$1"; }

# Second batch (GUI-005). A typed call is already the client's decision, so
# these never stop for the interactive confirmation the top-level spelling
# asks for; a client that wants one shows its own.
tnx_manager_op_extension_list()  { _tnx_manager_need tnx_cmd_extension extension && tnx_cmd_extension list; }
tnx_manager_op_update_check()    { _tnx_manager_need tnx_cmd_update update       && tnx_cmd_update check; }
tnx_manager_op_profile_list()    { _tnx_manager_need tnx_cmd_profile profile     && tnx_cmd_profile list; }
tnx_manager_op_profile_load()    { _tnx_manager_need tnx_cmd_profile profile     && tnx_cmd_profile load "$1"; }
tnx_manager_op_profile_save()    { _tnx_manager_need tnx_cmd_profile profile     && _tnx_manager_idempotent_call manager.profile.save "$1" -- tnx_cmd_profile save "$1"; }
tnx_manager_op_logs_clear()      { local TERNUX_YES=1; _tnx_manager_need tnx_cmd_logs logs && _tnx_manager_idempotent_call manager.logs.clear "" -- tnx_cmd_logs clear; }
tnx_manager_op_storage_grant()   { _tnx_manager_need tnx_cmd_storage storage     && _tnx_manager_idempotent_call manager.storage.grant "$1" -- tnx_cmd_storage grant "$1"; }
tnx_manager_op_storage_revoke()  { _tnx_manager_need tnx_cmd_storage storage     && _tnx_manager_idempotent_call manager.storage.revoke "$1" -- tnx_cmd_storage revoke "$1"; }

# Runs a command that only reports as text and, in JSON mode, returns its last
# output as one document. TERNUX_YES because the typed call already is the
# answer: no client of this API has a terminal for the command to ask on.
_tnx_manager_captured() {
  local operation="$1" key="$2" value="$3" output rc TERNUX_YES=1
  shift 4
  if [ "${TERNUX_JSON:-0}" != 1 ]; then "$@"; return $?; fi
  output="$(TERNUX_JSON=0; "$@" 2>&1 </dev/null)"; rc=$?
  output="$(printf '%s' "$output" | tr -d '\r' | sed $'s/\033\\[[0-9;?]*[A-Za-z]//g' | tail -c 8000)"
  if [ "$rc" -eq 0 ]; then tnx_json_object "$operation" ok "$key" "$value" output "$output"
  else tnx_json_object "$operation" error "$key" "$value" reason command_failed exit_code "$rc" message "$(printf '%s\n' "$output" | grep -v '^[[:space:]]*$' | tail -n 1 | sed 's/^\[[^]]*\][[:space:]]*//')" output "$output"; fi
  return "$rc"
}

# Third batch (GUI-005): the remaining top-level verbs.
tnx_manager_op_backend_detect()    { _tnx_manager_need tnx_cmd_backend backend     && tnx_cmd_backend detect; }
tnx_manager_op_backend_update()    { _tnx_manager_need tnx_cmd_backend backend     && _tnx_manager_idempotent_call manager.backend.update "" -- tnx_cmd_backend update; }
tnx_manager_op_distro_list()       { _tnx_manager_need tnx_cmd_distro distro       && tnx_cmd_distro list; }
tnx_manager_op_distro_search()     { _tnx_manager_need tnx_cmd_distro distro       && _tnx_manager_captured manager.distro.search query "$1" -- tnx_cmd_distro search "$1"; }
tnx_manager_op_distro_image_install() {
  _tnx_manager_need tnx_cmd_distro distro || return $?
  local -a args=("$1")
  [ -z "$2" ] || args+=("$2")
  _tnx_manager_idempotent_call manager.distro.image_install "$1 $2" -- \
    _tnx_manager_captured manager.distro.image_install image "$1" -- tnx_cmd_distro image-install "${args[@]}"
}
_tnx_manager_extension_change() {
  _tnx_manager_need tnx_cmd_extension extension &&
    _tnx_manager_idempotent_call "manager.extension.$1" "$2" -- \
      _tnx_manager_captured "manager.extension.$1" extension "$2" -- tnx_cmd_extension "$1" "$2"
}
tnx_manager_op_extension_install() { _tnx_manager_extension_change install "$1"; }
tnx_manager_op_extension_remove()  { _tnx_manager_extension_change remove "$1"; }
tnx_manager_op_extension_repair()  { _tnx_manager_extension_change repair "$1"; }
tnx_manager_op_logs_show()         { _tnx_manager_need tnx_cmd_logs logs           && tnx_cmd_logs show 200; }
tnx_manager_op_profile_compare()   { _tnx_manager_need tnx_cmd_profile profile     && tnx_cmd_profile compare "$1"; }
tnx_manager_op_schedule_history()  { tnx_manager_schedule_history "$1"; }
tnx_manager_op_schedule_run()      { _tnx_manager_idempotent_call manager.schedule.run "$1" -- tnx_manager_schedule_run "$1" "$2"; }
tnx_manager_op_storage_policy()    { _tnx_manager_need tnx_cmd_storage storage     && _tnx_manager_idempotent_call manager.storage.policy "$1" -- tnx_cmd_storage "$1"; }
tnx_manager_op_blender_status()    { _tnx_manager_need tnx_cmd_blender blender && tnx_cmd_blender status; }
tnx_manager_op_blender_eevee_path() { _tnx_manager_need tnx_cmd_blender blender && _tnx_manager_idempotent_call manager.blender.eevee_path "" -- tnx_cmd_blender eevee-path; }
tnx_manager_op_blender_mcp_install() { _tnx_manager_need tnx_cmd_blender blender && _tnx_manager_idempotent_call manager.blender.mcp_install "" -- tnx_cmd_blender mcp-install; }
tnx_manager_op_update_run()        { _tnx_manager_need tnx_cmd_update update       && _tnx_manager_idempotent_call manager.update.run "" -- _tnx_manager_captured manager.update.run previous_version "$TERNUX_VERSION" -- tnx_cmd_update run; }
tnx_manager_op_wallpaper_current() { _tnx_manager_need tnx_cmd_wallpaper wallpaper && tnx_cmd_wallpaper current; }
tnx_manager_op_wallpaper_refresh() { _tnx_manager_need tnx_cmd_wallpaper wallpaper && tnx_cmd_wallpaper refresh; }
tnx_manager_op_repair()          { _tnx_manager_need tnx_cmd_repair repair       && _tnx_manager_idempotent_call manager.repair "" -- tnx_cmd_repair; }

tnx_manager_op_schedule_create() { tnx_manager_schedule_create "$1" "$2" "$3" "$4" "$5" "$6"; }
tnx_manager_op_schedule_disable() { tnx_manager_schedule_disable "$1"; }
tnx_manager_op_schedule_enable() { tnx_manager_schedule_enable "$1"; }
tnx_manager_op_schedule_remove() { tnx_manager_schedule_remove "$1"; }
tnx_manager_op_schedule_update() { tnx_manager_schedule_update "$1" "$2" "$3" "$4"; }
_tnx_manager_op_guest_restart_impl() {
  local distro="$1" rc
  # tnx_cmd_restart is stop-then-start; each emits its own JSON object under
  # TERNUX_JSON=1, which would print two adjacent objects instead of one
  # valid document. Run it in text mode and discard that output, then emit
  # exactly one JSON result for this operation.
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    TERNUX_JSON=0 tnx_cmd_restart "$distro" >/dev/null
    rc=$?
    if [ "$rc" -eq 0 ]; then
      tnx_json_object "restart" "ok" "guest" "$distro"
    else
      tnx_json_object "restart" "error" "guest" "$distro" "reason" "restart_failed"
    fi
    return "$rc"
  fi
  tnx_cmd_restart "$distro"
}
tnx_manager_op_guest_restart() {
  _tnx_manager_guest_idempotent_run manager.guest.restart "$1" "$2" _tnx_manager_op_guest_restart_impl "$1"
}
tnx_manager_op_guest_start() {
  _tnx_manager_guest_idempotent_run manager.guest.start "$1" "$2" tnx_cmd_start "$1"
}
tnx_manager_op_guest_stop() {
  _tnx_manager_guest_idempotent_run manager.guest.stop "$1" "$2" tnx_cmd_stop "$1"
}
# 'tx distro uninstall NAME --yes' already sets TERNUX_YES=1 before calling
# _tnx_uninstall_container, so no separate non-interactive path is needed
# here -- this operation's own plan/confirm/idempotency discipline (the GTK
# wizard's confirmation dialog) is the real confirmation gate; --yes only
# bypasses the CLI's own now-redundant interactive prompt underneath it.
tnx_manager_op_guest_uninstall() {
  _tnx_manager_guest_idempotent_run manager.guest.uninstall "$1" "$2" tnx_cmd_distro uninstall "$1" --yes
}
# Unlike guest start/stop/restart/uninstall, install has no prior
# running-state to go stale over (there's no guest yet), so it skips the
# plan_id/PLAN_STALE contract entirely and uses the plain idempotency-key
# primitive (same one manager.migrate.apply already uses) instead of
# _tnx_manager_guest_idempotent_run. --resume is always passed so a
# retried/background-relaunched call is safe against a partially
# completed prior attempt -- the same safety property --background
# already relies on for the guest-lifecycle operations.
tnx_manager_op_guest_install() {
  local name="$1" workloads="$2" previous password_mode_arg="${TNX_MANAGER_PASSWORD_MODE:-}"
  local -a arguments=(--distro "$1" --resume --yes)
  # An explicit --no-password/--with-password choice for this install (the
  # dispatcher strips it into TNX_MANAGER_PASSWORD_MODE) is forwarded so the
  # installer's password phases match it.
  [ -z "$password_mode_arg" ] || arguments+=(--password-mode "$password_mode_arg")
  _tnx_manager_need tnx_install phases && _tnx_manager_guest_install_check "$name" "$workloads" ${TNX_MANAGER_JOB_ID:+unattended} "$password_mode_arg" || return
  # --resume reads the choices of the last install. For another guest those are
  # somebody else's extra software, so do not inherit them.
  previous="$(tnx_state_get distro 2>/dev/null || true)"
  if [ -z "$workloads" ] && [ -n "$previous" ] && [ "$previous" != "$name" ]; then workloads=none; fi
  [ -z "$workloads" ] || arguments+=(--workloads "$workloads")
  if [ "${TERNUX_JSON:-0}" = 1 ] && [ -z "$TNX_MANAGER_JOB_ID" ]; then
    _tnx_manager_idempotent_call manager.guest.install "$name $workloads $password_mode_arg" -- \
      _tnx_manager_captured manager.guest.install guest "$name" -- _tnx_manager_install_guest "${arguments[@]}"
    return
  fi
  TNX_INSTALL_JOB_ID="$TNX_MANAGER_JOB_ID" _tnx_manager_idempotent_call manager.guest.install "$name $workloads $password_mode_arg" -- _tnx_manager_install_guest "${arguments[@]}"
}

# `tx install` returns an error when only optional software failed. The guest
# is ready then, so an operation that installs a guest has done its work.
_tnx_manager_install_guest() {
  local rc=0 TNX_INSTALL_READY_WITHOUT=""
  tnx_install "$@" || rc=$?
  [ "$rc" -ne 0 ] && [ -n "$TNX_INSTALL_READY_WITHOUT" ] || return "$rc"
  tnx_warn "The guest is ready, but this step had problems: $TNX_INSTALL_READY_WITHOUT."
  return 0
}

# Everything that would stop the install at its first step, checked while the
# caller is still there to read the answer. No client but a person at a
# terminal can be asked for a password later.
_tnx_manager_guest_install_check() {
  local name="$1" workloads="$2" unattended="${3:-}" item seen=","
  local -a items=()
  tnx_distro_known "$name" && tnx_distro_profile "$name" || {
    tnx_manager_error "INVALID_ARGUMENTS" "No desktop profile named '$name'. See 'tx distro list'."
    return 2
  }
  if [ -n "$workloads" ] && [ "$workloads" != none ]; then
    IFS=, read -r -a items <<< "$workloads"
    for item in "${items[@]}"; do
      [[ " ${TNX_OPTIONAL_ITEMS[*]} " == *" $item "* && "$seen" != *",$item,"* ]] || {
        tnx_manager_error "INVALID_ARGUMENTS" "Unknown or repeated optional software '$item'. See 'tx workload list'."
        return 2
      }
      _tnx_manager_workload_fits "$item" "$TNX_DP_FAMILY" || {
        tnx_manager_error "INVALID_ARGUMENTS" "'$item' is not available for $name."
        return 2
      }
      seen+="$item,"
    done
  fi
  # In no-password mode the installer creates neither password, so a manager
  # client (GTK/browser wizard) must not demand them either. The mode may
  # come from this call's explicit --password-mode choice (4th argument) or
  # from the device's saved mode.
  if [ "${4:-}" != none ] && [ "$(tnx_password_mode)" != none ]; then
  if { ! tnx_install_phase_done user_password "$name" || ! tnx_install_phase_done root_password "$name"; } && [ -z "${TERNUX_USER_PASSWORD:-}" ]; then
    _tnx_manager_can_prompt "$unattended" || { tnx_manager_error "PASSWORD_REQUIRED" "A new guest needs a sudo password. Send it on standard input with --passwords-stdin."; return 2; }
  fi
  if ! tnx_install_phase_done startup_password "$name" && [ -z "${TERNUX_STARTUP_PASSWORD:-}" ] && ! tnx_startup_password_exists; then
    _tnx_manager_can_prompt "$unattended" || { tnx_manager_error "PASSWORD_REQUIRED" "No shell startup password is set on this device yet. Send one on standard input with --passwords-stdin."; return 2; }
  fi
  fi
}

_tnx_manager_can_prompt() {
  [ "${TERNUX_JSON:-0}" != 1 ] && [ -z "$1" ] && { [ -t 0 ] || { : <>/dev/tty; } 2>/dev/null; }
}

# The installer has recipes for all optional software on APT guests and for
# Blender on Alpine.
_tnx_manager_workload_fits() { [ "$2" = apt ] || { [ "$2" = apk ] && [ "$1" = blender ]; }; }

tnx_manager_op_workload_list() {
  local index item families list="["
  _tnx_manager_need tnx_install phases || return
  [ "${TERNUX_JSON:-0}" = 1 ] || tnx_header "Optional Software"
  for index in "${!TNX_OPTIONAL_ITEMS[@]}"; do
    item="${TNX_OPTIONAL_ITEMS[index]}"
    if [ "${TERNUX_JSON:-0}" != 1 ]; then tnx_print_two_col "$item" "${TNX_OPTIONAL_LABELS[index]}" "$TNX_CC"; continue; fi
    families='"apt"'; ! _tnx_manager_workload_fits "$item" apk || families+=',"apk"'
    [ "$index" -eq 0 ] || list+=","
    _tnx_json_escape "${TNX_OPTIONAL_LABELS[index]}"
    list+="{\"id\":\"$item\",\"label\":\"$TNX_JSON_ESCAPED\",\"group\":\"${TNX_OPTIONAL_GROUPS[index]}\",\"families\":[$families]}"
  done
  [ "${TERNUX_JSON:-0}" = 1 ] || return 0
  tnx_json_init
  tnx_json_add "schema_version" "1.0.0"
  tnx_json_add "command" "manager.workload.list"
  tnx_json_add "status" "ok"
  tnx_json_add "timestamp" "$( __tnx_ts )"
  tnx_json_add_raw "workloads" "$list]"
  tnx_json_end
}
tnx_manager_op_app_list() { _tnx_manager_need tnx_app_list apps && tnx_app_list; }
tnx_manager_op_app_install() { _tnx_manager_app_change install "$1"; }
tnx_manager_op_app_remove() { _tnx_manager_app_change remove "$1"; }
_tnx_manager_app_change() {
  _tnx_manager_need tnx_app_list apps || return
  # A wrong name is the caller's mistake, not a failed installation.
  [ "$1" != remove ] || [[ "$2" != *,* ]] || { tnx_manager_error "INVALID_ARGUMENTS" "Remove one program at a time."; return 2; }
  TERNUX_JSON=0 tnx_app_check "$2" >/dev/null 2>&1 || { tnx_manager_error "INVALID_ARGUMENTS" "Not a list of different programs that Ternux offers: '$2'. See 'tx app list'."; return 2; }
  _tnx_manager_idempotent_call "manager.app.$1" "$2" -- \
    _tnx_manager_captured "manager.app.$1" apps "$2" -- "tnx_app_$1" "$2"
}
tnx_manager_op_migrate_apply() { _tnx_manager_idempotent_call manager.migrate.apply "$1" -- tnx_manager_migration_apply "$1"; }
tnx_manager_op_migrate_recover() { tnx_manager_migration_recover_locked; }
tnx_manager_op_restart() { tnx_cmd_manager_restart; }
tnx_manager_op_ssh_enroll() { tnx_manager_ssh_enroll "$1"; }
tnx_manager_op_ssh_start() { tnx_cmd_manager_ssh_start; }
tnx_manager_op_ssh_stop() { tnx_cmd_manager_ssh_stop; }
tnx_manager_op_start() { tnx_cmd_manager_start; }
tnx_manager_op_stop() { tnx_cmd_manager_stop; }


tnx_manager_load_guests() {
  local listing="" name
  tnx_has_cmd proot-distro || return 69
  listing="$(proot-distro list --quiet 2>/dev/null)" || return 1
  TNX_MANAGER_GUESTS=()
  while IFS= read -r name; do
    [[ "$name" =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]*$ ]] || continue
    TNX_MANAGER_GUESTS+=("$name")
  done < <(printf '%s\n' "$listing" | LC_ALL=C sort -u)
}

tnx_manager_guest_json() {
  local name="$1" profile=false display=null qualification="no-desktop-profile" running=false plan_id
  if [ -n "${2:-}" ]; then
    local -n running_guest_ref="$2"
    [ "${running_guest_ref[$name]:-0}" = 1 ] && running=true
  fi
  if tnx_distro_known "$name"; then
    profile=true
    display="$(tnx_distro_display "$name" 2>/dev/null || true)"
    [[ "$display" =~ ^[0-9]{1,2}$ ]] || display=null
    if tnx_distro_verified "$name"; then qualification="device-qualified"; else qualification="not-device-qualified"; fi
  fi
  plan_id="$(_tnx_manager_guest_plan_id "$name" "$running")"
  printf '{"name":"%s","state":"installed","desktop_profile":%s,"display":%s,"qualification":"%s","running":%s,"plan_id":"sha256:%s"}' \
    "$name" "$profile" "$display" "$qualification" "$running" "$plan_id"
}

# Deterministic plan_id for the guest lifecycle mutations (manager.guest.*):
# sha256 of a versioned namespace, the guest name and its current running
# state. Stable as long as that guest's running state hasn't changed, and
# recomputed fresh (never trusted from a cached snapshot) by the mutation
# handlers below, mirroring tnx_manager_displays_json_impl's migration
# plan_id pattern.
_tnx_manager_guest_plan_id() {
  local name="$1" running="${2:-false}"
  printf 'ternux-guest-lifecycle-plan-v1\n%s\n%s\n' "$name" "$running" | sha256sum | awk '{print $1}'
}

_tnx_manager_guest_is_running() {
  local name="$1" running_name
  while IFS= read -r running_name; do
    [ "$running_name" = "$name" ] && return 0
  done < <(_tnx_running_guest_sessions)
  return 1
}

# Recomputes the guest's plan_id fresh (not from any cached listing) and
# compares it to the caller-supplied "sha256:..." plan_id. Guards every
# manager.guest.* mutation so a listing fetched before the guest's running
# state changed cannot be replayed against the new state.
_tnx_manager_guest_plan_check() {
  local name="$1" expected="$2" running=false
  _tnx_manager_guest_is_running "$name" && running=true
  [ "sha256:$(_tnx_manager_guest_plan_id "$name" "$running")" = "$expected" ]
}

tnx_manager_display_entry_json() {
  local name="$1" current target socket_present=false lock_present=false server_running=false running=false
  local target_conflict=false migration_required=false occupied=false target_owner=null target_owner_kind=unoccupied
  local migration_action=initialize migration_blockers="[" blocker_first=1 blocker other_active=0 candidate
  local -a blockers=()
  local registry_display=null registry_lifecycle=unregistered registry_rc=0
  local -n running_guest_ref="$2"
  current="$(tnx_distro_state_get "$name" display 2>/dev/null || true)"
  [[ "$current" =~ ^[0-9]{1,2}$ ]] || current=null
  local registry_value
  if registry_value="$(tnx_workspace_registry_get "$name" display 2>/dev/null)"; then
    [[ "$registry_value" =~ ^[0-9]{1,2}$ ]] && registry_display="$registry_value"
    registry_lifecycle="$(tnx_workspace_registry_get "$name" lifecycle 2>/dev/null || echo invalid)"
  else
    registry_rc=$?
    [ "$registry_rc" -eq 2 ] && registry_lifecycle=invalid
  fi
  target="$(tnx_distro_target_display "$name" 2>/dev/null || true)"
  [[ "$target" =~ ^[0-9]{1,2}$ ]] || return 1
  [ "${running_guest_ref[$name]:-0}" = 1 ] && running=true
  if [[ -e "${TMPDIR:-/data/data/com.termux/files/usr/tmp}/.X11-unix/X$target" || -L "${TMPDIR:-/data/data/com.termux/files/usr/tmp}/.X11-unix/X$target" ]]; then
    socket_present=true; occupied=true
  fi
  if [[ -e "${TMPDIR:-/data/data/com.termux/files/usr/tmp}/.X$target-lock" || -L "${TMPDIR:-/data/data/com.termux/files/usr/tmp}/.X$target-lock" ]]; then
    lock_present=true; occupied=true
  fi
  if tnx_x11_server_running_on_display "$target"; then server_running=true; occupied=true; fi
  if [ "$current" = null ]; then migration_action=initialize
  elif [ "$current" = "$target" ]; then migration_action=keep
  else migration_action=move; migration_required=true; fi
  if [ "$occupied" = true ] && ! { [ "$current" = "$target" ] && [ "$running" = true ] && [ "$server_running" = true ]; }; then target_conflict=true; fi
  if [ "$occupied" = true ]; then
    local candidate candidate_display owner_count=0
    local -a owners=()
    for candidate in "${!running_guest_ref[@]}"; do
      candidate_display="$(tnx_distro_state_get "$candidate" display 2>/dev/null || true)"
      [ "$candidate_display" = "$target" ] && owners+=("$candidate")
    done
    owner_count="${#owners[@]}"
    if [ "$owner_count" -gt 1 ]; then target_conflict=true; fi
    if [ "$owner_count" -eq 1 ]; then
      target_owner="\"${owners[0]}\""
      target_owner_kind=active-guest-assignment
    elif [ "$target" = "$TERNUX_NATIVE_DISPLAY" ]; then
      # The reservation is known; this does not claim the native UI owns it.
      target_owner_kind=reserved-native-slot
    else
      target_owner_kind=unidentified
    fi
  fi
  for candidate in "${!running_guest_ref[@]}"; do
    if [ "$candidate" != "$name" ]; then other_active=1; break; fi
  done
  if [ "$migration_action" = move ]; then
    if [ "$running" = true ]; then blockers+=("active-session")
    elif [ "$other_active" -eq 1 ]; then blockers+=("other-active-session"); fi
    if [ "$target_conflict" = true ]; then blockers+=("target-conflict"); fi
    if [ "$registry_lifecycle" = invalid ]; then blockers+=("invalid-registry")
    elif [ "$registry_display" != null ] && [ "$registry_display" != "$current" ]; then blockers+=("registry-mismatch"); fi
    if [ "$registry_lifecycle" != unregistered ] && [ "$registry_lifecycle" != STOPPED ] && [ "$registry_lifecycle" != invalid ]; then blockers+=("lifecycle-not-stopped"); fi
  fi
  for blocker in "${blockers[@]}"; do
    [ "$blocker_first" -eq 1 ] || migration_blockers+=","; blocker_first=0
    migration_blockers+="\"$blocker\""
  done
  migration_blockers+="]"
  TNX_MANAGER_PLAN_INPUT+="$(printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
    "$name" "$current" "$target" "$registry_display" "$registry_lifecycle" "$running" "$target_conflict" "$socket_present" "$lock_present" "$server_running")"
  if [ "$migration_action" = move ]; then
    TNX_MANAGER_MOVE_NAMES+=("$name")
    TNX_MANAGER_MOVE_TO["$name"]="$target"
    [ "${#blockers[@]}" -eq 0 ] || { TNX_MANAGER_BLOCKED_NAMES+=("$name"); TNX_MANAGER_PLAN_BLOCKED=true; }
  fi
  TNX_MANAGER_DISPLAY_ENTRY_JSON="$(printf '{"name":"%s","current_display":%s,"target_display":%s,"registry_display":%s,"registry_lifecycle":"%s","running":%s,"target_socket_present":%s,"target_lock_present":%s,"target_server_running":%s,"target_conflict":%s,"migration_required":%s,"target_owner":%s,"target_owner_kind":"%s","migration_action":"%s","migration_blockers":%s}' \
    "$name" "$current" "$target" "$registry_display" "$registry_lifecycle" "$running" "$socket_present" "$lock_present" "$server_running" "$target_conflict" "$migration_required" "$target_owner" "$target_owner_kind" "$migration_action" "$migration_blockers")"
}

tnx_manager_displays_json_impl() {
  local name first=1 native_socket=false native_lock=false native_server=false native_occupied=false count=0
  local guests_json="[" plan_hash=""
  local -a running_names=()
  local -A running_map=()
  mapfile -t running_names < <(_tnx_running_guest_sessions)
  for name in "${running_names[@]}"; do [[ "$name" =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]*$ ]] && running_map["$name"]=1; done
  TNX_MANAGER_PLAN_INPUT="$(printf 'ternux-display-migration-plan-v1\n')"
  TNX_MANAGER_PLAN_ID=""
  TNX_MANAGER_MOVE_NAMES=()
  TNX_MANAGER_BLOCKED_NAMES=()
  TNX_MANAGER_PLAN_BLOCKED=false
    TNX_MANAGER_MOVE_TO=()
  for name in "${TNX_MANAGER_GUESTS[@]}"; do
    tnx_distro_known "$name" || continue
    [ "$first" -eq 1 ] || guests_json+=","; first=0
    tnx_manager_display_entry_json "$name" running_map || return 1
    guests_json+="$TNX_MANAGER_DISPLAY_ENTRY_JSON"
    count=$((count+1))
  done
  guests_json+="]"
  if ! command -v sha256sum >/dev/null 2>&1; then return 1; fi
  plan_hash="$(printf '%s' "$TNX_MANAGER_PLAN_INPUT" | sha256sum | awk '{print $1}')" || return 1
  [[ "$plan_hash" =~ ^[a-f0-9]{64}$ ]] || return 1
  TNX_MANAGER_PLAN_ID="$plan_hash"
  if [[ -e "${TMPDIR:-/data/data/com.termux/files/usr/tmp}/.X11-unix/X$TERNUX_NATIVE_DISPLAY" || -L "${TMPDIR:-/data/data/com.termux/files/usr/tmp}/.X11-unix/X$TERNUX_NATIVE_DISPLAY" ]]; then native_socket=true; native_occupied=true; fi
  if [[ -e "${TMPDIR:-/data/data/com.termux/files/usr/tmp}/.X$TERNUX_NATIVE_DISPLAY-lock" || -L "${TMPDIR:-/data/data/com.termux/files/usr/tmp}/.X$TERNUX_NATIVE_DISPLAY-lock" ]]; then native_lock=true; native_occupied=true; fi
  if tnx_x11_server_running_on_display "$TERNUX_NATIVE_DISPLAY"; then native_server=true; native_occupied=true; fi
  tnx_json_init
  tnx_json_add "schema_version" "1.3.0"
  tnx_json_add "command" "manager.displays"
  tnx_json_add "status" "ok"
  tnx_json_add "timestamp" "$( __tnx_ts )"
  tnx_json_add_raw "native_display" "$TERNUX_NATIVE_DISPLAY"
  tnx_json_add_raw "native_socket_present" "$native_socket"
  tnx_json_add_raw "native_lock_present" "$native_lock"
  tnx_json_add_raw "native_server_running" "$native_server"
  tnx_json_add_raw "native_occupied" "$native_occupied"
  tnx_json_add_raw "count" "$count"
  tnx_json_add_raw "guests" "$guests_json"
  local plan_ready=false
  [ "${#TNX_MANAGER_MOVE_NAMES[@]}" -gt 0 ] && [ "$TNX_MANAGER_PLAN_BLOCKED" = false ] && plan_ready=true
  tnx_json_add_raw "migration_preview" "{\"status\":\"preview-only\",\"executor_implemented\":true,\"ready_to_execute\":$plan_ready,\"plan_id\":\"sha256:$plan_hash\"}"
  tnx_json_end
}


tnx_manager_displays_json() {
  tnx_display_migration_shared_call tnx_manager_displays_json_impl "$@"
}

tnx_manager_running_json() {
  local name first=1 output="["
  local -a running=()
  while IFS= read -r name; do
    [[ "$name" =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]*$ ]] && running+=("$name")
  done < <(_tnx_running_guest_sessions)
  for name in "${running[@]}"; do
    [ "$first" -eq 1 ] || output+=","; first=0
    output+="\"$name\""
  done
  output+="]"
  printf '%s' "$output"
}

_tnx_manager_action() {
  local action="${1:-}" name guests_json="[" first=1 rc count guest_manager=true running_json
  [ "$#" -ge 1 ] || { tnx_fail "Usage: tx service status | guests | displays | capabilities [--json]"; return 2; }
  shift
  [ "$#" -eq 0 ] || { tnx_fail "Usage: tx service status | guests | displays | capabilities [--json]"; return 2; }
  case "$action" in
    status)
      rc=0
      tnx_manager_load_guests || rc=$?
      if [ "$rc" -eq 69 ]; then guest_manager=false; count=null
      elif [ "$rc" -ne 0 ]; then
        if [ "${TERNUX_JSON:-0}" = 1 ]; then
          tnx_json_init
          tnx_json_add "schema_version" "1.0.0"
          tnx_json_add "command" "manager.status"
          tnx_json_add "status" "error"
          tnx_json_add "timestamp" "$( __tnx_ts )"
          tnx_json_add "code" "GUEST_LIST_FAILED"
          tnx_json_add "message" "Could not read the installed PRoot guest list."
          tnx_json_end
        else tnx_fail "Could not read the installed PRoot guest list."; fi
        return 1
      else count="${#TNX_MANAGER_GUESTS[@]}"; fi
      running_json="$(tnx_manager_running_json)"
      if [ "${TERNUX_JSON:-0}" = 1 ]; then
        tnx_json_init
        tnx_json_add "schema_version" "1.0.0"
        tnx_json_add "command" "manager.status"
        tnx_json_add "status" "available"
        tnx_json_add "timestamp" "$( __tnx_ts )"
        tnx_json_add "version" "$TERNUX_VERSION"
        tnx_json_add "runtime" "termux"
        tnx_json_add "management_mode" "direct-cli"
        tnx_json_add_raw "guest_manager_available" "$guest_manager"
        tnx_json_add_raw "installed_guest_count" "$count"
        tnx_json_add_raw "running_desktops" "$running_json"
        tnx_json_end
      else
        tnx_header "Native Manager"
        local -a running=()
        while IFS= read -r name; do [[ "$name" =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]*$ ]] && running+=("$name"); done < <(_tnx_running_guest_sessions)
        tnx_print_field 'CLI:' 'available (direct mode)'
        tnx_print_field 'Guest manager:' "$([ "$guest_manager" = true ] && echo available || echo unavailable)"
        tnx_print_field 'Installed guests:' "$count"
        tnx_print_field 'Running desktops:' "${running[*]:-none}"
      fi
      ;;
    guests)
      tnx_manager_load_guests || {
        rc=$?
        if [ "${TERNUX_JSON:-0}" = 1 ]; then
          tnx_json_init
          tnx_json_add "schema_version" "1.0.0"
          tnx_json_add "command" "manager.guests"
          tnx_json_add "status" "error"
          tnx_json_add "timestamp" "$( __tnx_ts )"
          if [ "$rc" -eq 69 ]; then
            tnx_json_add "code" "GUEST_MANAGER_UNAVAILABLE"
            tnx_json_add "message" "proot-distro is not installed."
          else
            tnx_json_add "code" "GUEST_LIST_FAILED"
            tnx_json_add "message" "Could not read the installed PRoot guest list."
          fi
          tnx_json_end
        elif [ "$rc" -eq 69 ]; then tnx_fail "proot-distro is not installed."; else tnx_fail "Could not read the installed PRoot guest list."; fi
        return 1
      }
      local -A running_map=()
      local running_name
      while IFS= read -r running_name; do
        [[ "$running_name" =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]*$ ]] && running_map["$running_name"]=1
      done < <(_tnx_running_guest_sessions)
      for name in "${TNX_MANAGER_GUESTS[@]}"; do
        [ "$first" -eq 1 ] || guests_json+=","; first=0
        guests_json+="$(tnx_manager_guest_json "$name" running_map)"
      done
      guests_json+="]"
      if [ "${TERNUX_JSON:-0}" = 1 ]; then
        tnx_json_init
        tnx_json_add "schema_version" "1.0.0"
        tnx_json_add "command" "manager.guests"
        tnx_json_add "status" "ok"
        tnx_json_add "timestamp" "$( __tnx_ts )"
        tnx_json_add_raw "count" "${#TNX_MANAGER_GUESTS[@]}"
        tnx_json_add_raw "guests" "$guests_json"
        tnx_json_end
      else
        tnx_header "Installed Guests"
        if [ "${#TNX_MANAGER_GUESTS[@]}" -eq 0 ]; then printf '  No PRoot guests installed.\n'
        else
          for name in "${TNX_MANAGER_GUESTS[@]}"; do
            if tnx_distro_known "$name"; then tnx_print_two_col "$name" "$([ "${running_map[$name]:-0}" = 1 ] && printf running || printf stopped) · desktop profile · display :$(tnx_distro_display "$name")" "$TNX_CC"
            else tnx_print_two_col "$name" 'shell guest' "$TNX_CC"; fi
          done
        fi
      fi
      ;;
    displays)
      tnx_manager_load_guests || {
        rc=$?
        if [ "${TERNUX_JSON:-0}" = 1 ]; then
          tnx_json_init
          tnx_json_add "schema_version" "1.0.0"
          tnx_json_add "command" "manager.displays"
          tnx_json_add "status" "error"
          tnx_json_add "timestamp" "$( __tnx_ts )"
          if [ "$rc" -eq 69 ]; then
            tnx_json_add "code" "GUEST_MANAGER_UNAVAILABLE"
            tnx_json_add "message" "proot-distro is not installed."
          else
            tnx_json_add "code" "GUEST_LIST_FAILED"
            tnx_json_add "message" "Could not read the installed PRoot guest list."
          fi
          tnx_json_end
        elif [ "$rc" -eq 69 ]; then tnx_fail "proot-distro is not installed."; else tnx_fail "Could not read the installed PRoot guest list."; fi
        return 1
      }
      if [ "${TERNUX_JSON:-0}" = 1 ]; then
        tnx_manager_displays_json
      else
        tnx_header "Workspace Displays"
        tnx_print_field 'Native workspace:' ":$TERNUX_NATIVE_DISPLAY reserved · $(if tnx_x11_server_running_on_display "$TERNUX_NATIVE_DISPLAY" || [[ -e "${TMPDIR:-/data/data/com.termux/files/usr/tmp}/.X11-unix/X$TERNUX_NATIVE_DISPLAY" ]]; then printf occupied; else printf available; fi)"
        printf '\n'
        for name in "${TNX_MANAGER_GUESTS[@]}"; do
          tnx_distro_known "$name" || continue
          local current target status
          current="$(tnx_distro_state_get "$name" display 2>/dev/null || true)"; [[ "$current" =~ ^[0-9]{1,2}$ ]] || current=unset
          target="$(tnx_distro_target_display "$name")"
          status=ready
          if [ "$current" != unset ] && [ "$current" != "$target" ]; then status=migration-required; fi
          if { tnx_x11_server_running_on_display "$target" || [[ -e "${TMPDIR:-/data/data/com.termux/files/usr/tmp}/.X11-unix/X$target" || -e "${TMPDIR:-/data/data/com.termux/files/usr/tmp}/.X$target-lock" ]]; } && [ "$current" != "$target" ]; then status=target-occupied; fi
          tnx_print_two_col "$name" "current=:$current · target=:$target · $status" "$TNX_CC"
        done
      fi
      ;;
    *) tnx_fail "Usage: tx service status | guests | displays | capabilities [--json]"; return 2 ;;
  esac
}

tnx_manager_error() {
  local code="$1" message="$2" status="${3:-2}"
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_init
    tnx_json_add "schema_version" "1.0.0"
    tnx_json_add "command" "manager.error"
    tnx_json_add "status" "error"
    tnx_json_add "timestamp" "$( __tnx_ts )"
    tnx_json_add "code" "$code"
    tnx_json_add "message" "$message"
    tnx_json_end
  else
    tnx_fail "$message"
  fi
  return "$status"
}

tnx_manager_status() { _tnx_manager_action status; }
tnx_manager_guests() { _tnx_manager_action guests; }

tnx_manager_job_cancel() {
  local job_id="$1" script="${_TNX_LIB_DIR}/control_center.py" raw
  if [ ! -f "$script" ] || ! command -v python3 >/dev/null 2>&1; then
    tnx_manager_error "JOB_QUERY_UNAVAILABLE" "The durable job store needs Control Center's Python runtime."
    return 1
  fi
  raw="$(python3 "$script" job-cancel "$job_id")" || {
    tnx_manager_error "JOB_QUERY_FAILED" "Could not cancel the job."
    return 1
  }
  case "$raw" in
    '{"found":false}') tnx_manager_error "NOT_FOUND" "No background job with that ID exists."; return 1 ;;
    '{"found":true,"cancelled":true,'*) ;;
    *) tnx_manager_error "JOB_NOT_CANCELABLE" "The job has already ended, or its process could not be stopped."; return 1 ;;
  esac
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_init
    tnx_json_add "schema_version" "1.0.0"
    tnx_json_add "command" "manager.job.cancel"
    tnx_json_add "status" "ok"
    tnx_json_add "timestamp" "$( __tnx_ts )"
    tnx_json_add_raw "result" "$raw"
    tnx_json_end
  else
    tnx_ok "Job $job_id cancelled. Check the guest before trying again."
  fi
}

tnx_manager_job_status() {
  local job_id="$1" script="${_TNX_LIB_DIR}/control_center.py" raw
  if [ ! -f "$script" ] || ! command -v python3 >/dev/null 2>&1; then
    tnx_manager_error "JOB_QUERY_UNAVAILABLE" "The durable job store needs Control Center's Python runtime."
    return 1
  fi
  raw="$(python3 "$script" job-status "$job_id")" || {
    tnx_manager_error "JOB_QUERY_FAILED" "Could not query the durable job store."
    return 1
  }
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_init
    tnx_json_add "schema_version" "1.0.0"
    tnx_json_add "command" "manager.job.status"
    tnx_json_add "status" "available"
    tnx_json_add "timestamp" "$( __tnx_ts )"
    tnx_json_add_raw "result" "$raw"
    tnx_json_end
    return 0
  fi
  local found state phase guest kind created updated
  IFS=$'\t' read -r found state phase guest kind created updated < <(
    python3 -c '
import json, sys
value = json.loads(sys.argv[1])
job = value.get("job") or {}
fields = [str(bool(value.get("found"))).lower()]
fields += [job.get(key, "") for key in ("state", "phase", "guest", "kind", "created_at", "updated_at")]
print("\t".join(fields))
' "$raw"
  )
  tnx_header "Manager Job"
  if [ "$found" != true ]; then
    tnx_print_field 'Job:' 'not found (unknown or expired)'
    return 0
  fi
  tnx_print_field 'ID:' "$job_id"
  tnx_print_field 'Kind:' "$kind"
  tnx_print_field 'Guest:' "$guest"
  tnx_print_field 'State:' "$state"
  tnx_print_field 'Phase:' "$phase"
  tnx_print_field 'Created:' "$created"
  tnx_print_field 'Updated:' "$updated"
}
tnx_manager_displays() { tnx_display_migration_shared_call _tnx_manager_action displays; }

tnx_manager_doctor() { tnx_cmd_doctor; }

tnx_manager_capabilities() {
  local operation first=1 operations="[" access arg_count clients_json client
  local -a ids=() client_list=()
  mapfile -t ids < <(printf "%s\n" "${!TNX_MANAGER_OPERATION_HANDLER[@]}" | LC_ALL=C sort)
  for operation in "${ids[@]}"; do
    [ "$first" -eq 1 ] || operations+=","; first=0
    access="${TNX_MANAGER_OPERATION_ACCESS[$operation]:-read-only}"
    arg_count="${TNX_MANAGER_OPERATION_ARGUMENT_COUNT[$operation]:-0}"
    [[ "$arg_count" =~ ^(0|[1-9][0-9]*|variable)$ ]] || arg_count=0
    if [ "$arg_count" = "variable" ]; then arg_count='"variable"'; fi
    clients_json="["; client_list=(); IFS=',' read -r -a client_list <<< "${TNX_MANAGER_OPERATION_CLIENTS[$operation]:-cli}"
    local client_first=1
    for client in "${client_list[@]}"; do
      [[ "$client" =~ ^[a-z][a-z0-9_]*$ ]] || continue
      [ "$client_first" -eq 1 ] || clients_json+=","; client_first=0
      clients_json+="\"$client\""
    done
    clients_json+="]"
    operations+="{\"id\":\"$operation\",\"access\":\"$access\",\"argument_count\":${arg_count},\"argument_kind\":\"${TNX_MANAGER_OPERATION_ARGUMENT_KIND[$operation]:-none}\",\"clients\":${clients_json},\"description\":\"${TNX_MANAGER_OPERATION_DESCRIPTION[$operation]}\"}"
  done
  operations+="]"
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_init
    tnx_json_add "schema_version" "1.0.0"
    tnx_json_add "command" "manager.capabilities"
    tnx_json_add "status" "ok"
    tnx_json_add "timestamp" "$( __tnx_ts )"
    tnx_json_add_raw "count" "${#ids[@]}"
    tnx_json_add_raw "operations" "$operations"
    tnx_json_add_raw "features" '["feature.guest_execution.no_shared_storage"]'
    tnx_json_end
  else
    tnx_header "Native Manager Operations"
    for operation in "${ids[@]}"; do tnx_print_two_col "$operation" "${TNX_MANAGER_OPERATION_DESCRIPTION[$operation]}" "$TNX_CC"; done
    tnx_header "Execution Safety Features"
    tnx_print_two_col "feature.guest_execution.no_shared_storage" "tx distro exec supports --no-shared-storage; skips /sdcard and every scoped storage-allowlist bind for that command." "$TNX_CC"
  fi
}

_tnx_manager_client_allowed() {
  [[ "$2" =~ ^[a-z][a-z0-9_]*$ ]] && [[ ",${TNX_MANAGER_OPERATION_CLIENTS[$1]:-cli}," == *",$2,"* ]] && return 0
  tnx_manager_error "CLIENT_NOT_ALLOWED" "Client '$2' cannot invoke '$1'."
  return 2
}

tnx_manager_dispatch() {
  local operation="${1:-}" client="" handler="${TNX_MANAGER_OPERATION_HANDLER[${1:-}]:-}"
  local expected="${TNX_MANAGER_OPERATION_ARGUMENT_COUNT[${1:-}]:-0}"
  local kind="${TNX_MANAGER_OPERATION_ARGUMENT_KIND[${1:-}]:-none}"
  shift || true
  client="${1:-cli}"
  shift || true
  [ -n "$handler" ] || { tnx_manager_error "UNKNOWN_OPERATION" "Unsupported manager operation '${operation:-}'."; return 2; }
  _tnx_manager_client_allowed "$operation" "$client" || return 2
  TNX_MANAGER_IDEMPOTENCY_KEY=""
  TNX_MANAGER_JOB_ID=""
  TNX_MANAGER_PASSWORD_MODE=""
  local _tnx_stripped=1
  while [ "$_tnx_stripped" -eq 1 ] && [ "$#" -ge 2 ]; do
    _tnx_stripped=0
    case "${@: -2:1}" in
      --password-mode)
        # Only guest install takes a password-mode choice (--no-password /
        # --with-password on its command line); it is not one of the
        # operation's positional arguments, so strip it like the key/job id.
        [ "$operation" = manager.guest.install ] || { tnx_manager_error "INVALID_ARGUMENTS" "--password-mode is only supported for manager.guest.install."; return 2; }
        case "${@: -1}" in
          required|none) TNX_MANAGER_PASSWORD_MODE="${@: -1}" ;;
          *) tnx_manager_error "INVALID_ARGUMENTS" "--password-mode must be required or none."; return 2 ;;
        esac
        set -- "${@:1:$#-2}"
        _tnx_stripped=1
        ;;
      --idempotency-key)
        _tnx_manager_idempotency_key_valid "${@: -1}" || { tnx_manager_error "INVALID_ARGUMENTS" "Idempotency key must be 16-128 characters of letters, digits, '.', '_', ':' or '-'."; return 2; }
        TNX_MANAGER_IDEMPOTENCY_KEY="${@: -1}"
        set -- "${@:1:$#-2}"
        _tnx_stripped=1
        ;;
      --job-id)
        local _tnx_job_id_arg="${*: -1}"
        [[ "$_tnx_job_id_arg" =~ ^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$ ]] || { tnx_manager_error "INVALID_ARGUMENTS" "Job ID must be a canonical UUID."; return 2; }
        TNX_MANAGER_JOB_ID="$_tnx_job_id_arg"
        set -- "${@:1:$#-2}"
        _tnx_stripped=1
        ;;
    esac
  done
  if [ -n "$TNX_MANAGER_JOB_ID" ]; then
    case "$operation" in
      manager.guest.start|manager.guest.stop|manager.guest.restart|manager.guest.install) ;;
      *) tnx_manager_error "INVALID_ARGUMENTS" "--job-id is only supported for manager.guest.start, manager.guest.stop, manager.guest.restart, or manager.guest.install."; return 2 ;;
    esac
  fi
  [[ "$expected" =~ ^[0-9]+$ ]] || { tnx_manager_error "INVALID_OPERATION_SCHEMA" "Operation '$operation' has an invalid argument contract."; return 2; }
  [ "$#" -eq "$expected" ] || { tnx_manager_error "INVALID_ARGUMENTS" "Operation '$operation' expects $expected argument(s)."; return 2; }
  case "$kind" in
    none) ;;
    sha256-manifest)
      [[ "$1" =~ ^sha256:[a-f0-9]{64}$ ]] || { tnx_manager_error "INVALID_ARGUMENTS" "Backup manifest identity must be a lowercase SHA-256 digest."; return 2; }
      ;;
    sha256-plan)
      [[ "$1" =~ ^sha256:[a-f0-9]{64}$ ]] || { tnx_manager_error "INVALID_ARGUMENTS" "Migration plan identity must be a lowercase SHA-256 digest."; return 2; }
      ;;
    theme-name)
      # Validated here as a shape check only; lib/theme.sh remains the
      # authority on which theme names actually exist.
      [[ "$1" =~ ^[A-Za-z][A-Za-z0-9._-]{0,63}$ ]] || { tnx_manager_error "INVALID_ARGUMENTS" "Theme name must be a short alphanumeric identifier."; return 2; }
      ;;
    backend-name)
      [[ "$1" =~ ^(auto|zink|virgl)$ ]] || { tnx_manager_error "INVALID_ARGUMENTS" "Backend must be auto, zink or virgl."; return 2; }
      ;;
    wallpaper-name)
      [[ "$1" =~ ^[A-Za-z0-9][A-Za-z0-9._-]{0,127}$ ]] || { tnx_manager_error "INVALID_ARGUMENTS" "Wallpaper name must be a short alphanumeric identifier."; return 2; }
      ;;
    profile-name)
      [[ "$1" =~ ^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$ ]] || { tnx_manager_error "INVALID_ARGUMENTS" "Profile name must be 1-64 letters, numbers, dots, underscores or hyphens, starting with a letter or number."; return 2; }
      ;;
    storage-path)
      # Shape check only; lib/storage.sh resolves the path and remains the
      # authority on whether it really lies below Android shared storage.
      [[ "$1" =~ ^(/sdcard|/storage/emulated/0)/[^/] ]] && [ "${#1}" -le 4096 ] && [[ "$1" != *[[:cntrl:]:]* && "$1/" != */../* && "$1/" != */./* ]] || {
        tnx_manager_error "INVALID_ARGUMENTS" "Storage path must be a directory below /sdcard, without dot segments, colons or control characters."
        return 2
      }
      ;;
    backup-id)
      [[ "$1" =~ ^[A-Za-z0-9][A-Za-z0-9._-]{0,127}$ ]] || { tnx_manager_error "INVALID_ARGUMENTS" "Backup ID must be the exact ID from 'tx backup'."; return 2; }
      ;;
    extension-name)
      [[ "$1" =~ ^[a-z0-9][a-z0-9._-]{0,63}$ ]] || { tnx_manager_error "INVALID_ARGUMENTS" "Extension name must be a registered extension ID."; return 2; }
      ;;
    search-query)
      [[ "$1" =~ ^[A-Za-z0-9][A-Za-z0-9._:/@-]{0,127}$ ]] || { tnx_manager_error "INVALID_ARGUMENTS" "Search text must be one word of letters, digits, '.', '_', ':', '/', '@' or '-'."; return 2; }
      ;;
    image-reference)
      [[ "$1" =~ ^[A-Za-z0-9][A-Za-z0-9._:/@-]{0,255}$ ]] && { [ -z "$2" ] || [[ "$2" =~ ^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$ ]]; } ||
        { tnx_manager_error "INVALID_ARGUMENTS" "Expected an OCI image reference and an optional short guest name."; return 2; }
      ;;
    storage-policy)
      [[ "$1" =~ ^(allow-all|deny-all|scoped-only)$ ]] || { tnx_manager_error "INVALID_ARGUMENTS" "Storage policy must be allow-all, deny-all or scoped-only."; return 2; }
      ;;
    schedule-id|schedule-run)
      _tnx_schedule_validate_id "$1" || { tnx_manager_error "INVALID_ARGUMENTS" "Job id must be lowercase letters, digits and hyphens, starting with a letter."; return 2; }
      [ "$kind" = schedule-id ] || [[ "$2" =~ ^(manual|scheduled)$ ]] || { tnx_manager_error "INVALID_ARGUMENTS" "Run trigger must be manual or scheduled."; return 2; }
      ;;
    # Every field of these two is validated by the scheduler itself.
    schedule-create|schedule-update) ;;
    cron-job)
      [ "$1" = backup-create ] || { tnx_manager_error "INVALID_ARGUMENTS" "Unknown Ternux scheduled job."; return 2; }
      ;;
    guest-install)
      [[ "$1" =~ ^[a-z][a-z0-9._-]{0,63}$ ]] || { tnx_manager_error "INVALID_ARGUMENTS" "Guest name must be a lowercase Ternux distro identifier."; return 2; }
      [[ "$2" =~ ^([a-z0-9][a-z0-9,-]{0,1023})?$ ]] || { tnx_manager_error "INVALID_ARGUMENTS" "Optional software must be a comma-separated list of names, or none."; return 2; }
      ;;
    cron-expression)
      _tnx_schedule_validate_cron_expr "$1" || { tnx_manager_error "INVALID_ARGUMENTS" "Schedule must be a valid five-field cron expression."; return 2; }
      ;;
    script-name|script-digest)
      _tnx_schedule_validate_script_name "$1" || { tnx_manager_error "INVALID_ARGUMENTS" "Script name must be a plain file name ending in .sh."; return 2; }
      [ "$kind" = script-name ] || [[ "$2" =~ ^sha256:[a-f0-9]{64}$ ]] || { tnx_manager_error "INVALID_ARGUMENTS" "Script digest must be the lowercase SHA-256 digest from 'tx schedule scripts'."; return 2; }
      ;;
    guest-name)
      [[ "$1" =~ ^[a-z][a-z0-9._-]{0,63}$ ]] || { tnx_manager_error "INVALID_ARGUMENTS" "Guest name must be a lowercase Ternux distro identifier."; return 2; }
      ;;
    guest-name-plan)
      [[ "$1" =~ ^[a-z][a-z0-9._-]{0,63}$ ]] || { tnx_manager_error "INVALID_ARGUMENTS" "Guest name must be a lowercase Ternux distro identifier."; return 2; }
      [[ "$2" =~ ^sha256:[a-f0-9]{64}$ ]] || { tnx_manager_error "INVALID_ARGUMENTS" "Guest plan identity must be a lowercase SHA-256 digest."; return 2; }
      ;;
    job-id)
      [[ "$1" =~ ^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$ ]] || { tnx_manager_error "INVALID_ARGUMENTS" "Job ID must be a canonical UUID."; return 2; }
      ;;
    ssh-public-key)
      [ -n "$1" ] && [ "${#1}" -le 16384 ] && [[ "$1" != *$'\n'* && "$1" != *$'\r'* ]] || {
        tnx_manager_error "INVALID_ARGUMENTS" "SSH public key input is empty, oversized, or contains a line break."
        return 2
      }
      ;;
    *) tnx_manager_error "INVALID_OPERATION_SCHEMA" "Operation '$operation' has an unsupported argument type."; return 2 ;;
  esac
  if [ -n "$TNX_MANAGER_JOB_ID" ]; then
    local _tnx_job_phase rc
    case "$operation" in
      manager.guest.start) _tnx_job_phase=starting ;;
      manager.guest.stop) _tnx_job_phase=stopping ;;
      manager.guest.restart) _tnx_job_phase=restarting ;;
      # Install reports its own, more specific per-phase progress from
      # inside tnx_install_single's loop (lib/phases.sh, via
      # TNX_INSTALL_JOB_ID) while this call is in flight; "queued" here is
      # only the placeholder phase until the first real one overwrites it.
      manager.guest.install) _tnx_job_phase=queued ;;
    esac
    # The job records this process, so that a cancel request can find it and a
    # job whose process was killed is not reported as running for ever.
    _tnx_manager_job_set_state "$TNX_MANAGER_JOB_ID" RUNNING "$_tnx_job_phase" "" "" "$$" || {
      tnx_manager_error "JOB_CANCELLED" "The job was cancelled before it started."
      return 1
    }
    "$handler" "$@"
    rc=$?
    if [ "$rc" -eq 0 ]; then
      _tnx_manager_job_set_state "$TNX_MANAGER_JOB_ID" SUCCEEDED complete
    else
      _tnx_manager_job_set_state "$TNX_MANAGER_JOB_ID" FAILED error COMMAND_FAILED "The guest action did not complete successfully. Log: $TERNUX_LOG_DIR/manager-job-$TNX_MANAGER_JOB_ID.log"
    fi
    return "$rc"
  fi
  "$handler" "$@"
}

# Best-effort: a CLI-originated job's RUNNING/terminal transitions are
# observability, not a correctness gate -- a failed transition write must
# never change the guest action's own exit code (same reasoning already
# documented on _run_guest_action's own best-effort cancel-flag read).
_tnx_manager_job_set_state() {
  local job_id="$1" state="$2" phase="$3" error_code="${4:-}" error_message="${5:-}" runner="${6:-}"
  local script="${_TNX_LIB_DIR}/control_center.py"
  local -a arguments=(--state "$state" --phase "$phase")
  [ -f "$script" ] && command -v python3 >/dev/null 2>&1 || return 0
  [ -z "$error_code" ] || arguments+=(--error-code "$error_code" --error-message "$error_message")
  [ -z "$runner" ] || arguments+=(--runner-pid "$runner")
  # 3 is the one answer that matters: the job was cancelled meanwhile.
  python3 "$script" job-set-state "$job_id" "${arguments[@]}" >/dev/null 2>&1
  [ "$?" -ne 3 ]
}

# ---------------------------------------------------------------------------
# Manager service supervision (MANAGER-003) and Termux:Boot autostart
# (MANAGER-004). The service itself (managerd.py) stays a required-nothing,
# foreground-only transport per ADR-0001; this layer is strictly opt-in and
# wraps it from the outside with the same setsid+identity-file pattern
# lib/desktop.sh already uses for detached desktop launchers, instead of
# inventing a second one.
# ---------------------------------------------------------------------------

_tnx_manager_control_dir() {
  printf '%s\n' "${PREFIX:-/data/data/com.termux/files/usr}/var/lib/ternux/control"
}

# Prints the live, identity-verified supervisor PID and returns 0, or returns
# 1 with no output if nothing verified is running.
tnx_manager_supervisor_running() {
  local pid_file="$(_tnx_manager_control_dir)/managerd-supervisor.pid"
  local identity_file="$pid_file.identity" pid identity_pid="" identity_start="" identity_pgid=""
  pid="$(cat "$pid_file" 2>/dev/null || true)"
  [[ "$pid" =~ ^[0-9]+$ ]] || return 1
  [ -r "$identity_file" ] && read -r identity_pid identity_start identity_pgid < "$identity_file" || true
  [ "$identity_pid" = "$pid" ] && [ "$identity_pgid" = "$pid" ] && [ -n "$identity_start" ] || return 1
  [ "$(tnx_process_start_identity "$pid" 2>/dev/null || true)" = "$identity_start" ] && tnx_process_is_live "$pid" || return 1
  printf '%s\n' "$pid"
}

tnx_cmd_manager_start() {
  [ "$#" -eq 0 ] || { tnx_fail "Usage: tx service start"; return 2; }
  local control_dir; control_dir="$(_tnx_manager_control_dir)"
  local pid_file="$control_dir/managerd-supervisor.pid"
  local supervisor_script="$control_dir/managerd-supervisor.sh"
  local daemon="${_TNX_LIB_DIR}/managerd.py"
  local log_file="$TERNUX_LOG_DIR/managerd-supervisor.log"
  local existing; existing="$(tnx_manager_supervisor_running)"
  if [ -n "$existing" ]; then
    if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.start" "ok" "already_running" "yes" "pid" "$existing"
    else tnx_ok "Manager service is already running under supervision (pid $existing)."; fi
    return 0
  fi
  [ -f "$daemon" ] || { tnx_fail "Manager service is missing: $daemon"; return 69; }
  if ! command -v python3 >/dev/null 2>&1; then
    tnx_fail "The optional manager service needs Python 3. Install it with: pkg install python"
    return 69
  fi
  mkdir -p "$control_dir" "$TERNUX_LOG_DIR" || { tnx_fail "Could not prepare manager service directories."; return 1; }
  rm -f "$pid_file" "$pid_file.identity"
  cat > "$supervisor_script.tmp" <<'TNXMANAGERDSUPERVISOR'
#!/data/data/com.termux/files/usr/bin/bash
# Generated by `tx service start`. Respawns managerd.py on crash with a
# bounded restart window; stops cleanly (no respawn) once managerd.py exits
# 0, which it only does after a deliberate SIGTERM/SIGINT (tx service stop).
#
# TERM/INT are trapped rather than left at their default disposition: a
# raw process-group signal would hit this script and managerd.py at the
# same instant, and a plain bash with no trap dies from the default
# disposition immediately, possibly before it has reaped the child it
# just signalled -- in a container without a reaping init, that leaves a
# zombie `tx service stop` cannot distinguish from "still running" for an
# indeterminate time. Trapping and explicitly `wait`-ing makes this
# script the one that reaps its own child before it exits, every time.
proc_start_identity() { awk '{ sub(/^.*\) /, ""); print $20 }' "/proc/$1/stat" 2>/dev/null; }
start_id="$(proc_start_identity "$$")"
pgid="$(ps -o pgid= -p "$$" 2>/dev/null | tr -d '[:space:]')"
printf '%s\n' "$$" > "$TNX_PID_FILE" 2>/dev/null || true
if [ -n "$start_id" ] && [ "$pgid" = "$$" ]; then
  printf '%s %s %s\n' "$$" "$start_id" "$pgid" > "${TNX_PID_FILE}.identity.tmp" &&
    mv -f "${TNX_PID_FILE}.identity.tmp" "${TNX_PID_FILE}.identity" || true
fi
child_pid=""
stopping=0
on_stop_signal() {
  stopping=1
  [ -n "$child_pid" ] && kill -TERM "$child_pid" 2>/dev/null
}
trap on_stop_signal TERM INT
run_daemon_once() {
  python3 "$TNX_DAEMON" serve &
  child_pid=$!
  local rc=0
  while :; do
    wait "$child_pid"
    rc=$?
    kill -0 "$child_pid" 2>/dev/null || break
  done
  child_pid=""
  return "$rc"
}
restarts=0
window_start="$(date +%s)"
while :; do
  run_daemon_once
  rc=$?
  [ "$rc" -eq 0 ] && break
  [ "$stopping" -eq 1 ] && break
  now="$(date +%s)"
  if [ "$((now - window_start))" -gt 60 ]; then restarts=0; window_start="$now"; fi
  restarts=$((restarts + 1))
  if [ "$restarts" -gt 5 ]; then
    printf '[%s] managerd crashed %s times within 60s; supervisor giving up\n' "$(date -Iseconds 2>/dev/null || date)" "$restarts"
    break
  fi
  printf '[%s] managerd exited %s; restarting (attempt %s)\n' "$(date -Iseconds 2>/dev/null || date)" "$rc" "$restarts"
  sleep 1
done
rm -f "$TNX_PID_FILE" "${TNX_PID_FILE}.identity"
TNXMANAGERDSUPERVISOR
  chmod 0700 "$supervisor_script.tmp" && mv -f "$supervisor_script.tmp" "$supervisor_script" || {
    tnx_fail "Could not write manager supervisor script."
    rm -f "$supervisor_script.tmp"
    return 1
  }
  setsid env TNX_PID_FILE="$pid_file" TNX_DAEMON="$daemon" nohup bash "$supervisor_script" >>"$log_file" 2>&1 </dev/null &
  disown "$!" 2>/dev/null || true
  local waited=0 pid=""
  while [ "$waited" -lt 50 ]; do
    pid="$(cat "$pid_file" 2>/dev/null || true)"
    [[ "$pid" =~ ^[0-9]+$ ]] && [ -r "$pid_file.identity" ] && break
    sleep 0.1
    waited=$((waited + 1))
  done
  if [[ "$pid" =~ ^[0-9]+$ ]] && tnx_process_is_live "$pid"; then
    if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.start" "ok" "already_running" "no" "pid" "$pid"
    else tnx_ok "Manager service started under supervision (pid $pid); logs: $log_file"; fi
    return 0
  fi
  if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.start" "error" "reason" "supervisor_did_not_start"
  else tnx_fail "Manager service supervisor did not start; check $log_file"; fi
  return 1
}

tnx_cmd_manager_stop() {
  [ "$#" -eq 0 ] || { tnx_fail "Usage: tx service stop"; return 2; }
  local control_dir; control_dir="$(_tnx_manager_control_dir)"
  local pid_file="$control_dir/managerd-supervisor.pid"
  local identity_file="$pid_file.identity"
  local socket_file="$control_dir/manager.sock"
  local pid identity_pid="" identity_start="" identity_pgid="" found=0
  pid="$(cat "$pid_file" 2>/dev/null || true)"
  [ -r "$identity_file" ] && read -r identity_pid identity_start identity_pgid < "$identity_file" || true
  if [[ "$pid" =~ ^[0-9]+$ ]] && [ "$identity_pid" = "$pid" ] && [ "$identity_pgid" = "$pid" ] && [ -n "$identity_start" ] &&
     [ "$(tnx_process_start_identity "$pid" 2>/dev/null || true)" = "$identity_start" ] && tnx_process_is_live "$pid"; then
    tnx_signal_process_group TERM "$pid"
    # Wait on the socket file, not just the supervisor's own liveness: a
    # plain bash supervisor with no SIGTERM trap dies near-instantly on the
    # group signal, but managerd.py's signal handler only sets a flag and can
    # take up to its 0.5s select() timeout plus cleanup to actually exit and
    # remove the socket. Polling the supervisor alone raced ahead of that.
    local waited=0
    while [ "$waited" -lt 50 ] && { [ -e "$socket_file" ] ||
      { [ "$(tnx_process_start_identity "$pid" 2>/dev/null || true)" = "$identity_start" ] && tnx_process_is_live "$pid"; }; }; do
      sleep 0.1
      waited=$((waited + 1))
    done
    if [ -e "$socket_file" ] || { [ "$(tnx_process_start_identity "$pid" 2>/dev/null || true)" = "$identity_start" ] && tnx_process_is_live "$pid"; }; then
      tnx_signal_process_group KILL "$pid"
      waited=0
      while [ "$waited" -lt 20 ] && [ -e "$socket_file" ]; do
        sleep 0.1
        waited=$((waited + 1))
      done
    fi
    found=1
  fi
  rm -f "$pid_file" "$identity_file" "$socket_file"
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_object "manager.stop" "ok" "stopped" "$([ "$found" -eq 1 ] && echo yes || echo no)"
  else
    [ "$found" -eq 1 ] && tnx_ok "Manager service stopped." || tnx_info "Manager service was not running under supervision."
  fi
  return 0
}

tnx_cmd_manager_restart() {
  [ "$#" -eq 0 ] || { tnx_fail "Usage: tx service restart"; return 2; }
  tnx_cmd_manager_stop
  sleep 1
  tnx_cmd_manager_start
}

_tnx_manager_boot_script_path() { printf '%s\n' "$HOME/.termux/boot/10-ternux-manager.sh"; }

tnx_cmd_manager_boot() {
  local action="${1:-}"
  [ "$#" -eq 1 ] && [[ "$action" =~ ^(enable|disable|status)$ ]] || {
    tnx_fail "Usage: tx boot enable|disable|status"
    return 2
  }
  local script; script="$(_tnx_manager_boot_script_path)"
  case "$action" in
    enable)
      mkdir -p "$(dirname "$script")" || { tnx_fail "Could not create $(dirname "$script")."; return 1; }
      cat > "$script.tmp" <<'TNXMANAGERBOOT'
#!/data/data/com.termux/files/usr/bin/bash
# Ternux: optional Termux:Boot autostart for the manager service.
# Generated by `tx boot enable`; removed by `tx boot disable`.
# A safe no-op if the Termux:Boot app is not installed (nothing calls this
# file in that case) or if Ternux is missing/broken (checked explicitly
# below rather than only relying on exec's own failure).
export PREFIX="/data/data/com.termux/files/usr"
export HOME="/data/data/com.termux/files/home"
export PATH="$PREFIX/bin:$PATH"
log_dir="$PREFIX/tmp/ternux"
mkdir -p "$log_dir" 2>/dev/null
# Also start cronie's crond if it is already installed (SCHED-001): any
# scheduled job enabled through `tx cron`/`schedule enable` only
# fires after a reboot if crond itself is running again, and Termux:Boot
# does not restart it on its own. This never installs cronie -- only
# starts the daemon when it is already present, matching
# SCHEDULER-DESIGN.md's "installation and daemon start are explicit
# operations" for a fresh install, while a user who already explicitly
# installed cronie and enabled a job clearly expects it to survive a
# reboot. A safe no-op if cronie was never installed.
if command -v crond >/dev/null 2>&1 && ! pgrep -x crond >/dev/null 2>&1; then
  crond >/dev/null 2>&1
fi
[ -x "$PREFIX/bin/ternux" ] || exit 0
exec "$PREFIX/bin/ternux" service start >>"$log_dir/managerd-boot.log" 2>&1
TNXMANAGERBOOT
      chmod 0700 "$script.tmp" && mv -f "$script.tmp" "$script" || {
        tnx_fail "Could not write boot script."
        rm -f "$script.tmp"
        return 1
      }
      if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.boot" "ok" "action" "enable" "enabled" "yes"
      else tnx_ok "Manager service will start automatically after reboot (requires the Termux:Boot app). Script: $script"; fi
      ;;
    disable)
      rm -f "$script"
      if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.boot" "ok" "action" "disable" "enabled" "no"
      else tnx_ok "Manager service autostart disabled."; fi
      ;;
    status)
      local enabled=no
      [ -x "$script" ] && enabled=yes
      if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.boot" "ok" "action" "status" "enabled" "$enabled"
      elif [ "$enabled" = yes ]; then tnx_ok "Manager service autostart is enabled."
      else tnx_info "Manager service autostart is disabled."; fi
      ;;
  esac
  return 0
}

# `tx web` is the primary name for the browser Control Center -- "control"
# did not say anywhere in the command itself that it opens a web UI, which
# is exactly how it reads next to `tx gui` (the native GTK window). The
# older `tx control` spelling stays a working alias rather than being
# removed: it is already in released documentation and in the pinned
# installer's own docs, so dropping it would break a published command for
# no benefit.
# `tx tui` -- the terminal client of the same Management API. Needs only
# Python 3 (curses is stdlib), no X11 and no browser, so it is the one
# full manager interface that works over a plain SSH session.
tnx_cmd_tui() {
  local script="${_TNX_LIB_DIR}/ternux-tui.py"
  [ "$#" -eq 0 ] || { tnx_fail "Usage: tx tui"; return 2; }
  [ -f "$script" ] || { tnx_fail "Terminal UI is missing: $script"; return 69; }
  if ! command -v python3 >/dev/null 2>&1; then
    tnx_fail "The terminal UI needs Python 3. Install it with: pkg install python"
    return 69
  fi
  if ! python3 -c 'import curses' >/dev/null 2>&1; then
    tnx_fail "The terminal UI needs Python's curses module, which this Python build is missing."
    return 69
  fi
  exec python3 "$script"
}

tnx_cmd_web() {
  local script="${_TNX_LIB_DIR}/control_center.py"
  [ "$#" -le 1 ] || { tnx_fail "Usage: tx web [--no-open]"; return 2; }
  [ "$#" -eq 0 ] || [ "$1" = "--no-open" ] || { tnx_fail "Usage: tx web [--no-open]"; return 2; }
  [ -f "$script" ] || { tnx_fail "Control Center is missing: $script"; return 69; }
  if ! command -v python3 >/dev/null 2>&1; then
    tnx_fail "The Control Center needs Python 3. Install it with: pkg install python"
    return 69
  fi
  exec python3 "$script" serve "$@"
}

tnx_cmd_control() { tnx_cmd_web "$@"; }

# ---------------------------------------------------------------------------
# Native GUI (GUI-001). ADR-0005 reserves display :0 for the native Termux
# workspace: a real native XFCE session (window manager, panel, desktop),
# not just one bare undecorated window, so the Ternux Manager app and other
# installed native GTK apps (Thunar, etc.) can coexist there like a normal
# desktop -- matching how guest desktops work, just without a guest. Starts
# Termux:X11 on :0 (mirroring the guest launcher's tagged-window pattern at
# the smaller scope one reserved slot actually needs), then XFCE itself if
# neither is already running, then opens the Manager window. Each stage is
# idempotent and detached (setsid+nohup, same as the guest launcher), so the
# native desktop outlives this command and `tx gui` run again just reuses it.
# ---------------------------------------------------------------------------
# _tnx_native_track_pid, _tnx_native_pid_file_live, _tnx_native_gui_running,
# _tnx_native_stop_tracked, and tnx_cmd_gui_stop live in lib/desktop.sh
# (sourced above) -- desktop lifecycle (stopping a session, native or guest)
# belongs there, and lib/desktop.sh must not depend on this file to support
# `tx stop native`.

tnx_cmd_gui() {
  if [ "$#" -eq 1 ] && [ "$1" = stop ]; then
    tnx_cmd_gui_stop
    return $?
  fi
  [ "$#" -eq 0 ] || { tnx_fail "Usage: tx gui [stop]"; return 2; }
  local script="${_TNX_LIB_DIR}/ternux-gui.py"
  [ -f "$script" ] || { tnx_fail "Native GUI is missing: $script"; return 69; }
  # GUI-003: these are only installed by the opt-in native_gui install phase
  # (lib/phases.sh's tnx_phase_native_gui), so a default/non-interactive
  # install skips them entirely and `tx gui` would otherwise just fail here
  # every time. Offer to install exactly what's missing, once, instead of
  # only printing a how-to-fix message -- base install size is unaffected
  # for users who never run `tx gui`.
  local -a _tnx_gui_missing_pkgs=()
  mapfile -t _tnx_gui_missing_pkgs < <(tnx_native_gui_missing_packages)
  # A first launch gets the same browser and package manager as the installer
  # sets up. Once the desktop is there, what else is on it is the user's choice.
  local -a _tnx_gui_apps=()
  if [ "${#_tnx_gui_missing_pkgs[@]}" -gt 0 ] && _tnx_manager_need tnx_app_base_missing apps; then
    mapfile -t _tnx_gui_apps < <(tnx_app_base_missing)
  fi
  if [ "${#_tnx_gui_missing_pkgs[@]}" -gt 0 ] &&
     tnx_confirm "tx gui needs ${_tnx_gui_missing_pkgs[*]}.${_tnx_gui_apps[*]:+ It comes with ${_tnx_gui_apps[*]}.} Install now?" yes; then
    # The checks below name whatever is still missing.
    tnx_native_gui_install_packages "${_tnx_gui_missing_pkgs[@]}" || true
    local _tnx_gui_app
    for _tnx_gui_app in "${_tnx_gui_apps[@]}"; do
      tnx_termux_pkg install -y "$_tnx_gui_app" || tnx_warn "Could not install $_tnx_gui_app. Try again later with: tx app install $_tnx_gui_app"
    done
    # Same Bengali-typing setup the installer runs (see lib/phases.sh):
    # a first launch that just installed ibus/cjs must get the engine
    # files too, not only at the next reinstall.
    if tnx_has_cmd ibus-daemon && tnx_has_cmd cjs; then
      tnx_install_host_avro ||
        tnx_warn "Bengali (Avro) typing could not be installed; the desktop still works. Run tx gui again to retry."
      tnx_install_host_ibus_assets ||
        tnx_warn "Bengali typing session helpers could not be installed; tx gui will retry at launch."
    fi
  fi
  if ! command -v python3 >/dev/null 2>&1; then
    tnx_fail "The native GUI needs Python 3. Install it with: pkg install python"
    return 69
  fi
  if ! python3 -c 'import gi; gi.require_version("Gtk", "3.0"); from gi.repository import Gtk' >/dev/null 2>&1; then
    tnx_fail "The native GUI needs GTK3 Python bindings. Install them with: pkg install pygobject gtk3"
    return 69
  fi
  if ! tnx_has_cmd termux-x11; then
    tnx_fail "The native GUI needs the Termux:X11 client. Install it with: pkg install termux-x11-nightly"
    return 69
  fi
  if ! tnx_has_cmd startxfce4 || ! tnx_has_cmd xfwm4 || ! tnx_has_cmd xfdesktop; then
    tnx_fail "The native GUI needs a native XFCE session. Install it with: pkg install xfce4-session xfwm4 xfdesktop"
    return 69
  fi
  if ! tnx_has_cmd xfce4-terminal && ! tnx_has_cmd xterm; then
    tnx_fail "The native desktop needs a terminal app. Install it with: pkg install xfce4-terminal"
    return 69
  fi
  # The native desktop's Terminal entry launches xfce4-terminal -- the
  # same terminal the guest desktops use -- whenever it is installed,
  # and falls back to xterm (provided by aterm) when it is not. The entry
  # is rewritten whenever the preferred terminal changes, so removing
  # the xfce4-terminal package restores the xterm entry next launch.
  local apps_dir="${PREFIX:-/data/data/com.termux/files/usr}/share/applications"
  local term_desktop="$apps_dir/ternux-native-terminal.desktop"
  local term_exec=xterm
  tnx_has_cmd xfce4-terminal && term_exec=xfce4-terminal
  if ! grep -qx "Exec=$term_exec" "$term_desktop" 2>/dev/null; then
    mkdir -p "$apps_dir" 2>/dev/null || true
    cat > "$term_desktop.tmp" <<EOF
[Desktop Entry]
Type=Application
Name=Terminal
Comment=Open a terminal on the native Ternux desktop
Exec=$term_exec
Icon=utilities-terminal
Terminal=false
Categories=System;TerminalEmulator;
EOF
    mv -f "$term_desktop.tmp" "$term_desktop"
  fi

  # Give the Manager window itself a panel/menu launcher too, so closing it
  # doesn't strand the user at a terminal to get it back -- it reopens (or
  # reuses the live one) exactly like running `tx gui` again, since that's
  # literally what this launches.
  local icon_dir="${PREFIX:-/data/data/com.termux/files/usr}/share/icons/hicolor/scalable/apps"
  local icon_src="${_TNX_LIB_DIR}/ternux-assets/icons/Ternux/scalable/apps/ternux.svg"
  if [ -f "$icon_src" ] && [ ! -f "$icon_dir/ternux.svg" ]; then
    mkdir -p "$icon_dir" 2>/dev/null || true
    install -m 0644 "$icon_src" "$icon_dir/ternux.svg" 2>/dev/null || true
    tnx_has_cmd gtk-update-icon-cache && gtk-update-icon-cache -f "${PREFIX:-/data/data/com.termux/files/usr}/share/icons/hicolor" >/dev/null 2>&1 || true
  fi
  local manager_desktop="$apps_dir/ternux-manager.desktop"
  if [ ! -f "$manager_desktop" ]; then
    mkdir -p "$apps_dir" 2>/dev/null || true
    cat > "$manager_desktop.tmp" <<'EOF'
[Desktop Entry]
Type=Application
Name=Ternux Manager
Comment=Manage Ternux guest desktops
Exec=tx gui
Icon=ternux
Terminal=false
Categories=System;
EOF
    mv -f "$manager_desktop.tmp" "$manager_desktop"
    tnx_has_cmd update-desktop-database && update-desktop-database "$apps_dir" >/dev/null 2>&1 || true
  fi

  # Self-healing, silent, idempotent: shadow xfce4-about with the Ternux
  # About dialog so the native desktop's System tab names the real GPU
  # instead of "Unknown" (see tnx_install_native_about in lib/core.sh).
  tnx_install_native_about

  local control_dir; control_dir="$(_tnx_manager_control_dir)"
  local gui_pid_file="$control_dir/gui.pid"
  mkdir -p "$control_dir" 2>/dev/null || true

  # ternux-gui.py has no in-app singleton guard of its own, so re-running
  # `tx gui` while one is already open has to be caught here instead, or
  # every invocation stacks up another duplicate Manager window.
  local existing_pid="" existing_start="" existing_pgid=""
  if [[ "$(cat "$gui_pid_file" 2>/dev/null || true)" =~ ^[0-9]+$ ]] && [ -r "$gui_pid_file.identity" ]; then
    read -r existing_pid existing_start existing_pgid < "$gui_pid_file.identity" || true
    if [ -n "$existing_pid" ] && [ "$(tnx_process_start_identity "$existing_pid" 2>/dev/null || true)" = "$existing_start" ] && tnx_process_is_live "$existing_pid"; then
      tnx_ok "The Ternux Manager window is already open (pid $existing_pid)."
      return 0
    fi
  fi
  rm -f "$gui_pid_file" "$gui_pid_file.identity"

  local tmp="${TMPDIR:-/data/data/com.termux/files/usr/tmp}"
  local display=":$TERNUX_NATIVE_DISPLAY" tag="ternux-gui"
  local socket="$tmp/.X11-unix/X$TERNUX_NATIVE_DISPLAY" lock="$tmp/.X$TERNUX_NATIVE_DISPLAY-lock"
  local display_reused=0
  # A socket/lock can outlive its server (e.g. a killed termux-x11 leaves
  # them behind), so a path check alone is not proof the display is live --
  # same reasoning as the guest desktop launcher's own stale-socket check.
  if [[ -e "$socket" || -L "$socket" || -e "$lock" || -L "$lock" ]] || tnx_x11_server_running_on_display "$TERNUX_NATIVE_DISPLAY"; then
    if { [ -S "$socket" ] || [ -f "$lock" ]; } && tnx_remove_stale_x11_socket "$TERNUX_NATIVE_DISPLAY"; then
      tnx_info "Removed the stale socket and lock for the unused native display."
    elif [ -S "$socket" ] || tnx_x11_server_running_on_display "$TERNUX_NATIVE_DISPLAY"; then
      display_reused=1
    fi
  fi
  if [ "$display_reused" -eq 1 ]; then
    tnx_info "Reusing the already-running native display ($display)."
  else
    tnx_info "Starting Termux:X11 on the native display ($display)..."
    setsid nohup termux-x11 "$display" -tag "$tag" -ac >/dev/null 2>&1 &
    _tnx_native_track_pid "$!" "$control_dir/native-x11.pid"
    local waited=0
    while [ ! -S "$socket" ]; do
      if [ "$waited" -ge 100 ]; then
        tnx_fail "Timed out waiting for the Termux:X11 native display."
        return 1
      fi
      sleep 0.1
      waited=$((waited + 1))
    done
    am start --user 0 -n com.termux.x11/com.termux.x11.MainActivity -d "$tag" >/dev/null 2>&1 || true
  fi

  # Only a complete native (:0) session is reusable. Guest desktops
  # share the host pid namespace on their own displays, so an unscoped
  # `pgrep -x xfwm4` here mistook a running guest for the native
  # desktop and `tx gui` opened just the Manager window on a black
  # root (no panel, no wallpaper) whenever a guest was up. A partial
  # native session (xfwm4 left by a crashed session) is stopped first
  # -- native-display pids only -- so the fresh start below is not
  # blocked by it.
  if _tnx_display_process_running xfwm4 "$display" &&
     _tnx_display_process_running xfdesktop "$display" &&
     _tnx_display_process_running xfce4-session "$display"; then
    tnx_info "Reusing the already-running native desktop."
  else
    local _tnx_stale_pid _tnx_stale_wait=0
    for _tnx_stale_pid in $(_tnx_display_process_pids xfce4-session "$display") \
                         $(_tnx_display_process_pids xfwm4 "$display") \
                         $(_tnx_display_process_pids xfdesktop "$display") \
                         $(_tnx_display_process_pids xfce4-panel "$display"); do
      kill "$_tnx_stale_pid" 2>/dev/null || true
    done
    while [ "$_tnx_stale_wait" -lt 30 ] && _tnx_display_process_running xfwm4 "$display"; do
      sleep 0.1
      _tnx_stale_wait=$((_tnx_stale_wait + 1))
    done
    # Give the native :0 desktop the same GPU route a guest would get
    # (ADR-0005: :0 is a real desktop, not just a window), with the same
    # Zink/VirGL/llvmpipe precedence tnx_gpu_backend_auto applies to guests.
    local backend; backend="$(tnx_canonical_backend "$(tnx_state_get backend 2>/dev/null || true)")"
    if [ -e "${TERNUX_KGSL_DEVICE:-/dev/kgsl-3d0}" ]; then
      # An Adreno device always gets the native Zink route (ADR-0005). The
      # saved "backend" state is the *guest* launcher's / repair's last
      # resolution, not a native-side choice: inheriting a guest's VirGL
      # (or skipping the ICD offer because of it) stranded healthy Adreno
      # phones on VirGL here even with the Freedreno ICD installed.
      backend=zink
    elif [ "$backend" != zink ] && [ "$backend" != virgl ]; then
      backend=virgl
    fi
    # mfac-mesa (tur-repo, https://github.com/lfdevs/mesa-for-android-container)
    # is an unofficial but Termux-native (bionic) Mesa build that tracks newer
    # upstream Freedreno/Turnip hardware support than Termux's own packaged
    # Mesa -- not a required dependency, just used opportunistically when the
    # user has already installed it and it actually works on this chip.
    local mfac_dir="${PREFIX:-/data/data/com.termux/files/usr}/opt/mfac-mesa"
    local mfac_icd="$mfac_dir/share/vulkan/icd.d/freedreno_icd.aarch64.json"
    local mfac_egl="$mfac_dir/share/glvnd/egl_vendor.d/50_mfac.json"
    local use_mfac=0
    if [ "$backend" = zink ]; then
      if [ -f "$mfac_icd" ] && [ -d "$mfac_dir/lib" ]; then
        local mfac_probe
        mfac_probe="$(VK_DRIVER_FILES="$mfac_icd" LD_LIBRARY_PATH="$mfac_dir/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" timeout 10s vulkaninfo --summary 2>&1)"
        tnx_vulkan_probe_has_hardware "$mfac_probe" && use_mfac=1
      fi
      if [ "$use_mfac" -eq 0 ] && [ ! -e "${TERNUX_KGSL_DEVICE:-/dev/kgsl-3d0}" ]; then
        # Non-Adreno devices only: with a KGSL node the choice above is
        # already Zink and stays Zink (Mesa falls back internally if this
        # chip's Turnip build cannot enumerate). The KGSL device node existing only means the kernel driver is present,
        # not that this exact chip's Turnip build actually works -- reuse the
        # same host Vulkan probe tx doctor/tx gpu already trust (lib/detect.sh)
        # instead of a second, weaker check here. But a probe that could not
        # run at all (vulkaninfo missing, rc 127) proves nothing about the
        # GPU: when the host Freedreno ICD is installed, Zink is still the
        # right first try -- only a probe that actually ran and enumerated no
        # hardware is evidence enough to drop to VirGL. (Treating a missing
        # probe as "no GPU" is what put healthy Adreno phones on VirGL here.)
        local vulkan_probe; vulkan_probe="$(tnx_vulkan_probe_host 2>/dev/null || true)"
        if ! tnx_vulkan_probe_has_hardware "$vulkan_probe"; then
          local _tnx_enum_rc _tnx_host_icd=0 _tnx_icd_dir
          _tnx_enum_rc="$(printf '%s\n' "$vulkan_probe" | sed -n 's/^TNX_ENUM_RC=//p' | head -1)"
          for _tnx_icd_dir in "${PREFIX:-/data/data/com.termux/files/usr}/share/vulkan/icd.d" \
                               "${PREFIX:-/data/data/com.termux/files/usr}/lib/vulkan/icd.d"; do
            compgen -G "$_tnx_icd_dir/*freedreno*.json" >/dev/null 2>&1 && _tnx_host_icd=1
          done
          if [ "${_tnx_enum_rc:-127}" = 127 ] && [ "$_tnx_host_icd" -eq 1 ]; then
            tnx_info "Host Vulkan probe unavailable (vulkaninfo missing or failed to start); trying Zink/Turnip, whose Freedreno ICD is installed."
          else
            tnx_warn "This device's native Mesa Zink/Freedreno Vulkan driver cannot enumerate a real GPU; using VirGL for the native desktop instead."
            backend=virgl
          fi
        fi
      fi
      if [ "$use_mfac" -eq 0 ] && [ -e "${TERNUX_KGSL_DEVICE:-/dev/kgsl-3d0}" ]; then
        # Adreno on the stock route: the KGSL node proves the kernel
        # driver, not that this Turnip build accepts the chip. A build
        # that rejects it (chip 44030000-class) silently leaves the
        # native desktop on llvmpipe -- 2D renders fine, GL acceleration
        # is simply gone, and nothing anywhere said so. One bounded
        # probe names it honestly (backend stays zink either way, per
        # the KGSL rule above); mfac-mesa from TUR is the known fix and
        # is picked up automatically above when installed+enumerating.
        local _tnx_kgsl_probe; _tnx_kgsl_probe="$(tnx_vulkan_probe_host 2>/dev/null || true)"
        if ! tnx_vulkan_probe_has_hardware "$_tnx_kgsl_probe"; then
          local _tnx_kgsl_rc; _tnx_kgsl_rc="$(printf '%s\n' "$_tnx_kgsl_probe" | sed -n 's/^TNX_ENUM_RC=//p' | head -1)"
          if [ "${_tnx_kgsl_rc:-127}" != 127 ]; then
            tnx_warn "Stock Termux Turnip cannot enumerate this GPU, so the native desktop is running on Mesa software rendering (llvmpipe) despite the Zink route. For hardware acceleration here: pkg install mfac-mesa (TUR repository) and run tx gui again -- it is used automatically when it enumerates."
          fi
        fi
      fi
    fi
    unset GALLIUM_DRIVER MESA_LOADER_DRIVER_OVERRIDE TU_DEBUG MESA_VK_WSI_DEBUG \
      MESA_GL_VERSION_OVERRIDE MESA_GLES_VERSION_OVERRIDE MESA_NO_ERROR LIBGL_DRI3_DISABLE \
      LIBGL_ALWAYS_SOFTWARE __GLX_VENDOR_LIBRARY_NAME __EGL_VENDOR_LIBRARY_FILENAMES VK_DRIVER_FILES
    if [ "$backend" = zink ] && [ "$use_mfac" -eq 1 ]; then
      export MESA_LOADER_DRIVER_OVERRIDE=kgsl __GLX_VENDOR_LIBRARY_NAME=mfac \
        __EGL_VENDOR_LIBRARY_FILENAMES="$mfac_egl" VK_DRIVER_FILES="$mfac_icd" \
        LD_LIBRARY_PATH="$mfac_dir/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    elif [ "$backend" = zink ]; then
      export MESA_LOADER_DRIVER_OVERRIDE=zink TU_DEBUG=noconform MESA_VK_WSI_DEBUG=sw
    else
      # Termux's own Mesa already defaults the vtest client socket to
      # $PREFIX/tmp/.virgl_test (unlike upstream Mesa's /tmp, which Android
      # does not let this app write to), so virgl_test_server_android needs
      # no proot-style bind-mount here the way the guest launcher does.
      local virgl_socket="${PREFIX:-/data/data/com.termux/files/usr}/tmp/.virgl_test"
      if ! pgrep -x virgl_test_server_android >/dev/null 2>&1 || [ ! -S "$virgl_socket" ]; then
        rm -f "$virgl_socket"
        setsid nohup virgl_test_server_android >/dev/null 2>&1 &
        _tnx_native_track_pid "$!" "$control_dir/native-virgl.pid"
        local virgl_waited=0
        while [ ! -S "$virgl_socket" ]; do
          if [ "$virgl_waited" -ge 30 ]; then
            tnx_warn "VirGL server did not start; using Mesa software rendering (llvmpipe) for the native desktop instead."
            backend=llvmpipe
            break
          fi
          sleep 0.1
          virgl_waited=$((virgl_waited + 1))
        done
      fi
      if [ "$backend" = virgl ]; then
        export GALLIUM_DRIVER=virpipe MESA_GL_VERSION_OVERRIDE=4.3COMPAT \
          MESA_GLES_VERSION_OVERRIDE=3.2 MESA_NO_ERROR=1 LIBGL_DRI3_DISABLE=1
      else
        export GALLIUM_DRIVER=llvmpipe LIBGL_ALWAYS_SOFTWARE=1 MESA_LOADER_DRIVER_OVERRIDE=llvmpipe
      fi
    fi

    # Seed xfwm4 like the guest session does (lib/phases.sh): its
    # persisted vblank "auto" brings this device class up on a black
    # root after a few restarts, and GL compositing through
    # Zink/Turnip is not reliable enough here to leave enabled. One
    # short-lived session bus is enough for xfconf-query to write the
    # channel before startxfce4 reads it.
    if command -v xfconf-query >/dev/null 2>&1 && command -v dbus-run-session >/dev/null 2>&1; then
      DISPLAY="$display" dbus-run-session -- sh -c '
        xfconf-query -c xfwm4 -p /general/use_compositing -s false 2>/dev/null ||
          xfconf-query -c xfwm4 -p /general/use_compositing --create -t bool -s false 2>/dev/null || true
        xfconf-query -c xfwm4 -p /general/vblank_mode -s off 2>/dev/null ||
          xfconf-query -c xfwm4 -p /general/vblank_mode --create -t string -s off 2>/dev/null || true
      ' >/dev/null 2>&1 || true
    fi
    tnx_info "Starting the native XFCE desktop ($display, $backend)..."
    # Bengali typing shares the guest desktops' mechanism: a per-session
    # IBus daemon, Ctrl+Space cycling English <-> Avro through the
    # daemon's own next-engine hotkey plus Ternux's XFCE shortcut. The
    # daemon needs the session bus and the shortcut must be seeded
    # before xfce4-session reads it, so both happen inside a
    # dbus-run-session wrapper that then execs startxfce4. The tracked
    # pid is that session's leader and `tx gui stop` signals its whole
    # group, exactly as with the plain launch. Without the engine
    # (declined at the install offer) the desktop starts as before.
    local _tnx_prefix="${PREFIX:-/data/data/com.termux/files/usr}"
    local _tnx_ibus_init="" _tnx_ibus_next=""
    if tnx_has_cmd ibus-daemon && tnx_has_cmd cjs && tnx_has_cmd dbus-run-session; then
      tnx_install_host_avro >/dev/null 2>&1 ||
        tnx_warn "Bengali (Avro) typing could not be refreshed; Ctrl+Space may not switch. Run tx gui again to retry."
      tnx_install_host_ibus_assets >/dev/null 2>&1 || true
      if [ -x "$_tnx_prefix/bin/ternux-ibus-session-init" ] &&
         [ -x "$_tnx_prefix/bin/ternux-ibus-next-engine" ]; then
        _tnx_ibus_init="$_tnx_prefix/bin/ternux-ibus-session-init"
        _tnx_ibus_next="$_tnx_prefix/bin/ternux-ibus-next-engine"
      fi
    fi
    if [ -n "$_tnx_ibus_init" ]; then
      DISPLAY="$display" GTK_IM_MODULE=ibus QT_IM_MODULE=ibus XMODIFIERS=@im=ibus \
        setsid nohup dbus-run-session -- sh -c '
          mkdir -p "$HOME/.cache/ternux" 2>/dev/null
          "$1" >>"$HOME/.cache/ternux/ibus-session-init.log" 2>&1 &
          command -v xfconf-query >/dev/null 2>&1 &&
            xfconf-query -c xfce4-keyboard-shortcuts -p "/commands/custom/<Primary>space" --create -t string -s "$2" >/dev/null 2>&1 || true
          exec startxfce4
        ' _ "$_tnx_ibus_init" "$_tnx_ibus_next" >/dev/null 2>&1 &
    else
      DISPLAY="$display" setsid nohup startxfce4 >/dev/null 2>&1 &
    fi
    _tnx_native_track_pid "$!" "$control_dir/native-xfce.pid"
    local waited=0
    while ! { _tnx_display_process_running xfwm4 "$display" && _tnx_display_process_running xfdesktop "$display"; }; do
      if [ "$waited" -ge 300 ]; then
        tnx_fail "Timed out waiting for the native XFCE desktop to start."
        return 1
      fi
      sleep 0.1
      waited=$((waited + 1))
    done
  fi

  tnx_info "Opening the Ternux Manager window..."
  # Keep the window's own stderr. Discarding it (the previous >/dev/null
  # 2>&1) meant a Python exception raised inside a GTK signal handler --
  # which PyGObject prints and then swallows, leaving the app running --
  # produced no evidence anywhere, so a button whose handler raised simply
  # looked dead with nothing to diagnose it by.
  mkdir -p "$TERNUX_LOG_DIR" 2>/dev/null || true
  DISPLAY="$display" setsid nohup python3 "$script" >>"$TERNUX_LOG_DIR/gui.log" 2>&1 &
  local _tnx_manager_pid="$!"
  _tnx_native_track_pid "$_tnx_manager_pid" "$gui_pid_file"
  # The Manager is not an XFCE session client and runs in its own session,
  # so logging out of the desktop used to leave its window open on :0 --
  # holding Termux:X11 up -- after the session hosting it had ended. Watch
  # the session from a detached supervisor: if xfce4-session goes away
  # first (logout), close the Manager and the native X server with it. The
  # VirGL server is deliberately left running, as in `tx gui stop`: a guest
  # desktop may share it. If the Manager is closed first, the supervisor
  # just exits and the desktop session stays as it is.
  setsid nohup sh -c '
    mgr_pid=$1; control_dir=$2; gui_pid_file=$3; native_display=$4
    # Only the native session counts: a guest desktop session
    # shares this pid namespace and must not keep the Manager (or the
    # native X server) alive after the native session has ended.
    native_session_alive() {
      for _pid in $(pgrep -x xfce4-session 2>/dev/null || true); do
        [ -r "/proc/$_pid/environ" ] || continue
        _disp=$(tr "\0" "\n" < "/proc/$_pid/environ" 2>/dev/null | sed -n "s/^DISPLAY=//p" | head -n 1 | sed "s/\.[0-9][0-9]*$//")
        [ "$_disp" = "$native_display" ] && return 0
      done
      return 1
    }
    while kill -0 "$mgr_pid" 2>/dev/null && native_session_alive; do sleep 2; done
    native_session_alive && exit 0
    kill "$mgr_pid" 2>/dev/null; sleep 1; kill -9 "$mgr_pid" 2>/dev/null
    [ -r "$control_dir/native-x11.pid" ] && kill "$(cat "$control_dir/native-x11.pid")" 2>/dev/null
    [ "$(cat "$gui_pid_file" 2>/dev/null)" = "$mgr_pid" ] && rm -f "$gui_pid_file" "$gui_pid_file.identity"
  ' _ "$_tnx_manager_pid" "$control_dir" "$gui_pid_file" ":$TERNUX_NATIVE_DISPLAY" >/dev/null 2>&1 &
  tnx_ok "Ternux Manager is open on the native desktop ($display)."
}

# Fallback for a manager command that failed without a JSON result of its own
# (a usage error, or a handler that only called tnx_fail), so a typed client
# always receives one parseable document.
_tnx_manager_command_failed() {
  local code=OPERATION_FAILED
  [ "$2" -ne 2 ] || code=INVALID_ARGUMENTS
  tnx_manager_error "$code" "$1" "$2"
}

# How `tx COMMAND` reaches the typed operations (bin/ternux). The `tx manager`
# spelling of earlier releases goes straight to tnx_cmd_manager and stays valid:
# boot scripts and crontabs written by those releases contain it.
tnx_manager_command_line() {
  local command="$1"; shift
  case "$command:$#:${1:-}" in
    # tx start|stop|restart|status are the desktops; the optional background
    # service of the manager has a name of its own.
    service:0:) set -- status ;;&
    service:*)
      case "${1:-}" in
        status|start|stop|restart|serve) command="$1"; shift ;;
        *) tnx_fail "Usage: tx service [status|start|stop|restart|serve]"; return 2 ;;
      esac
      ;;
    guest:0:|guest:1:list) command=guests; set -- ;;
    workload:0:|schedule:0:) set -- list ;;
    boot:0:) set -- status ;;
    backup:1:list|ssh:1:status|cron:1:list|cron:1:status) set -- ;;
    # Without a plan ID this is a person at a prompt, who gets the ordinary
    # commands with their own questions. A program always has to send the plan.
    guest:2:start|guest:2:stop|guest:2:restart|guest:2:uninstall)
      if [ -z "${TERNUX_MANAGER_CLIENT:-}" ]; then
        if [ "$1" = uninstall ]; then
          _tnx_manager_need tnx_cmd_distro distro && tnx_json_guard _tnx_manager_command_failed tnx_cmd_distro uninstall "$2"
        else tnx_json_guard _tnx_manager_command_failed "tnx_cmd_$1" "$2"; fi
        return
      fi
      ;;
  esac
  tnx_cmd_manager "$command" "$@"
}

tnx_cmd_manager() {
  # `serve` replaces this process, so nothing would run after it.
  if [ "${1:-}" = serve ]; then _tnx_manager_command "$@"; return $?; fi
  tnx_json_guard _tnx_manager_command_failed _tnx_manager_command "$@"
}

_tnx_manager_command() {
  # The GTK, terminal and browser clients say who they are, so the per-client
  # allowlist is enforced here and not only inside each client. It is a
  # declaration, not authentication: anything that can run this command already
  # is the Termux user. Unset, so a process started from here is the CLI again.
  local action="${1:-}" operation="" client="${TERNUX_MANAGER_CLIENT:-cli}"
  unset TERNUX_MANAGER_CLIENT
  [ -n "$action" ] || { tnx_fail "Usage: tx service status | guests | displays | capabilities [--json]"; return 2; }
  shift || true
  case "$action" in
    migrate)
      if [ "$#" -eq 1 ] && [ "$1" = --recover ]; then
        operation=manager.migrate.recover
        shift
      elif { [ "$#" -eq 2 ] || { [ "$#" -eq 4 ] && [ "$3" = "--idempotency-key" ]; }; } && [ "$1" = --apply ]; then
        operation=manager.migrate.apply
        shift
      else
        tnx_fail "Usage: tx migrate --apply sha256:PLAN_ID [--idempotency-key KEY] | --recover"
        return 2
      fi
      ;;
    backup)
      if [ "$#" -eq 0 ]; then operation=manager.backup
      else
        case "$1" in
          recover|create)
            [ "$#" -eq 1 ] || { tnx_fail "Usage: tx backup [create|recover|restore --apply sha256:MANIFEST_HASH]"; return 2; }
            operation="manager.backup.$1"
            shift
            ;;
          restore)
            { [ "$#" -eq 3 ] || { [ "$#" -eq 5 ] && [ "$4" = "--idempotency-key" ]; }; } && [ "$2" = --apply ] || {
              tnx_fail "Usage: tx backup restore --apply sha256:MANIFEST_HASH [--idempotency-key KEY]"
              return 2
            }
            operation=manager.backup.restore
            shift 2
            ;;
          remove)
            [ "$#" -eq 2 ] || { tnx_fail "Usage: tx backup remove BACKUP_ID"; return 2; }
            operation=manager.backup.remove
            shift
            ;;
          *) tnx_fail "Usage: tx backup [create|recover|restore --apply sha256:MANIFEST_HASH|remove BACKUP_ID]"; return 2 ;;
        esac
      fi
      ;;
    ssh)
      if [ "$#" -eq 0 ]; then operation=manager.ssh
      else
        case "$1" in
          start|stop)
            [ "$#" -eq 1 ] || { tnx_fail "Usage: tx ssh [start|stop|enroll --key PUBLIC_KEY]"; return 2; }
            operation="manager.ssh.$1"
            shift
            ;;
          enroll)
            [ "$#" -eq 3 ] && [ "$2" = --key ] || { tnx_fail 'Usage: tx ssh enroll --key "ssh-ed25519 AAAA... [comment]"'; return 2; }
            operation=manager.ssh.enroll
            shift 2
            ;;
          *) tnx_fail 'Usage: tx ssh [start|stop|enroll --key "ssh-ed25519 AAAA... [comment]"]'; return 2 ;;
        esac
      fi
      ;;
    cron)
      if [ "$#" -eq 0 ]; then operation=manager.cron
      else
        case "$1" in
          enable|disable)
            [ "$#" -eq 3 ] && [ "$2" = --job ] || { tnx_fail "Usage: tx cron enable|disable --job backup-create"; return 2; }
            operation="manager.cron.$1"
            shift 2
            ;;
          *) tnx_fail "Usage: tx cron [enable|disable --job backup-create]"; return 2 ;;
        esac
      fi
      ;;
    boot)
      [ "$#" -eq 1 ] && [[ "$1" =~ ^(enable|disable|status)$ ]] || { tnx_fail "Usage: tx boot enable|disable|status"; return 2; }
      operation="manager.boot.$1"
      shift
      ;;
    guest)
      local _tnx_background=0
      if [ "$#" -ge 1 ] && [ "${@: -1}" = "--background" ]; then
        _tnx_background=1
        set -- "${@:1:$#-1}"
      fi
      if [ "${1:-}" = install ]; then
        local _in_usage="Usage: tx guest install NAME [--workloads LIST|none] [--passwords-stdin] [--no-password|--with-password] [--idempotency-key KEY] [--background]"
        local _in_name="${2:-}" _in_workloads="" _in_key="" _in_stdin=0 _in_password_mode=""
        [ "$#" -ge 2 ] || { tnx_fail "$_in_usage"; return 2; }
        shift 2
        while [ "$#" -gt 0 ]; do
          case "$1" in
            --workloads) [ "$#" -ge 2 ] && [ -n "$2" ] || { tnx_fail "$_in_usage"; return 2; }; _in_workloads="$2"; shift 2 ;;
            --idempotency-key) [ "$#" -ge 2 ] || { tnx_fail "$_in_usage"; return 2; }; _in_key="$2"; shift 2 ;;
            --job-id) [ "$#" -eq 2 ] || { tnx_fail "$_in_usage"; return 2; }; break ;;
            --passwords-stdin) _in_stdin=1; shift ;;
            --no-password) _in_password_mode=none; shift ;;
            --with-password) _in_password_mode=required; shift ;;
            --password-mode)
              [ "$#" -ge 2 ] || { tnx_fail "$_in_usage"; return 2; }
              case "$2" in required|none) _in_password_mode="$2" ;; *) tnx_fail "$_in_usage"; return 2 ;; esac
              shift 2 ;;
            *) tnx_fail "$_in_usage"; return 2 ;;
          esac
        done
        # Kept in this shell only: never on a command line, in a log or in a
        # job record, and not in the environment of anything started here.
        export -n TERNUX_STARTUP_PASSWORD TERNUX_USER_PASSWORD 2>/dev/null || true
        if [ "$_in_stdin" -eq 1 ]; then
          IFS= read -r TERNUX_STARTUP_PASSWORD && IFS= read -r TERNUX_USER_PASSWORD || {
            tnx_manager_error "INVALID_ARGUMENTS" "--passwords-stdin expects two lines: the shell startup password (empty to keep the current one) and the guest sudo password."
            return 2
          }
        fi
        if [ "$_in_password_mode" = none ] && { [ -n "${TERNUX_STARTUP_PASSWORD:-}" ] || [ -n "${TERNUX_USER_PASSWORD:-}" ]; }; then
          tnx_manager_error "INVALID_ARGUMENTS" "Passwords were sent on standard input together with --no-password; send empty lines or drop the flag."
          return 2
        fi
        set -- install "$_in_name" "$_in_workloads" ${_in_key:+--idempotency-key "$_in_key"} ${_in_password_mode:+--password-mode "$_in_password_mode"} "$@"
      else
        { [ "$#" -eq 3 ] || { [ "$#" -eq 5 ] && [ "$4" = "--idempotency-key" ]; }; } && [[ "$1" =~ ^(start|stop|restart|uninstall)$ ]] || {
          tnx_fail "Usage: tx guest start|stop|restart|uninstall NAME PLAN_ID [--idempotency-key KEY] [--background] (PLAN_ID from 'tx guests --json')"
          return 2
        }
      fi
      # --background creates a durable job polled via 'tx job
      # status', reserved for start/stop/restart/install (tnx_manager_dispatch's
      # own --job-id allowlist agrees); uninstall is a single bounded call,
      # not multi-minute, so it only ever uses the plain idempotency-key path.
      if [ "$_tnx_background" -eq 1 ] && [ "$1" = uninstall ]; then
        tnx_fail "Usage: tx guest uninstall NAME PLAN_ID [--idempotency-key KEY] (no --background)"
        return 2
      fi
      if [ "$_tnx_background" -eq 1 ]; then
        # The background copy runs as the CLI, so check this caller first.
        _tnx_manager_client_allowed "manager.guest.$1" "$client" || return 2
        local _bg_verb="$1" _bg_name="$2" _bg_script="${_TNX_LIB_DIR}/control_center.py" _bg_create _bg_job
        local -a _bg_args=("${@:3}")
        if [ "$_bg_verb" = install ]; then
          [[ "$_bg_name" =~ ^[a-z][a-z0-9._-]{0,63}$ ]] || { tnx_manager_error "INVALID_ARGUMENTS" "Guest name must be a lowercase Ternux distro identifier."; return 2; }
          _tnx_manager_need tnx_install phases && _tnx_manager_guest_install_check "$_bg_name" "$3" unattended "${_in_password_mode:-}" || return
          _bg_args=(--passwords-stdin "${@:4}")
          [ -z "$3" ] || _bg_args+=(--workloads "$3")
        fi
        [ -f "$_bg_script" ] && command -v python3 >/dev/null 2>&1 || { tnx_fail "The durable job store needs Control Center's Python runtime."; return 69; }
        _bg_create="$(python3 "$_bg_script" job-create --kind "guest.$_bg_verb" --guest "$_bg_name")" || { tnx_fail "Could not create a durable job record."; return 1; }
        _bg_job="$(printf '%s' "$_bg_create" | python3 -c 'import json,sys; print(json.load(sys.stdin)["id"])' 2>/dev/null)"
        [ -n "$_bg_job" ] || { tnx_fail "Could not create a durable job record."; return 1; }
        mkdir -p "$TERNUX_LOG_DIR" 2>/dev/null || true
        # Text output, whatever the caller asked for: this is the job's log.
        # The passwords travel over the pipe on standard input.
        if [ "$_bg_verb" = install ]; then
          setsid env LD_LIBRARY_PATH= TERNUX_JSON=0 nohup "$0" guest install "$_bg_name" "${_bg_args[@]}" --job-id "$_bg_job" >>"$TERNUX_LOG_DIR/manager-job-$_bg_job.log" 2>&1 \
            < <(printf '%s\n%s\n' "${TERNUX_STARTUP_PASSWORD:-}" "${TERNUX_USER_PASSWORD:-}") 9>&- &
        else
          setsid env LD_LIBRARY_PATH= TERNUX_JSON=0 nohup "$0" guest "$_bg_verb" "$_bg_name" "${_bg_args[@]}" --job-id "$_bg_job" >>"$TERNUX_LOG_DIR/manager-job-$_bg_job.log" 2>&1 </dev/null 9>&- &
        fi
        disown 2>/dev/null || true
        if [ "${TERNUX_JSON:-0}" = 1 ]; then
          tnx_json_init
          tnx_json_add "schema_version" "1.0.0"
          tnx_json_add "command" "manager.guest.$_bg_verb"
          tnx_json_add "status" "accepted"
          tnx_json_add "timestamp" "$( __tnx_ts )"
          tnx_json_add "job_id" "$_bg_job"
          tnx_json_end
        else
          tnx_ok "Job $_bg_job accepted; check 'tx job status $_bg_job'."
        fi
        return 0
      fi
      operation="manager.guest.$1"
      shift
      ;;
    job)
      [ "$#" -eq 2 ] && [[ "$1" =~ ^(status|cancel)$ ]] || { tnx_fail "Usage: tx job status|cancel JOB_ID"; return 2; }
      operation="manager.job.$1"
      shift
      ;;
    workload)
      [ "$#" -eq 1 ] && [ "$1" = list ] || { tnx_fail "Usage: tx workload list"; return 2; }
      operation=manager.workload.list
      shift
      ;;
    schedule)
      case "${1:-}" in
        preview)
          [ "$#" -eq 3 ] && [ "$2" = --schedule ] || { tnx_fail 'Usage: tx schedule preview --schedule "CRON"'; return 2; }
          operation=manager.schedule.preview
          shift 2
          ;;
        scripts)
          case "${2:-}:$#" in
            :1) operation=manager.schedule.scripts; shift ;;
            approve:4|revoke:3) operation="manager.schedule.scripts.$2"; shift 2 ;;
            *) tnx_fail "Usage: tx schedule scripts [approve NAME sha256:DIGEST | revoke NAME]"; return 2 ;;
          esac
          ;;
        list)
          [ "$#" -eq 1 ] || { tnx_fail "Usage: tx schedule list"; return 2; }
          operation=manager.schedule.list
          shift
          ;;
        create)
          shift
          local _sid="" _sname="" _sop="" _scron="" _stz="" _senabled=false
          while [ "$#" -gt 0 ]; do
            case "$1" in
              --id) _sid="${2:-}"; shift; [ "$#" -eq 0 ] || shift ;;
              --name) _sname="${2:-}"; shift; [ "$#" -eq 0 ] || shift ;;
              --operation) _sop="${2:-}"; shift; [ "$#" -eq 0 ] || shift ;;
              --schedule) _scron="${2:-}"; shift; [ "$#" -eq 0 ] || shift ;;
              --timezone) _stz="${2:-}"; shift; [ "$#" -eq 0 ] || shift ;;
              --enabled) _senabled=true; shift ;;
              *) tnx_fail 'Usage: tx schedule create --id ID --name NAME --operation OPERATION_ID --schedule "CRON" [--timezone TZ] [--enabled]'; return 2 ;;
            esac
          done
          [ -n "$_sid" ] && [ -n "$_sname" ] && [ -n "$_sop" ] && [ -n "$_scron" ] || {
            tnx_fail 'Usage: tx schedule create --id ID --name NAME --operation OPERATION_ID --schedule "CRON" [--timezone TZ] [--enabled]'
            return 2
          }
          operation=manager.schedule.create
          set -- "$_sid" "$_sname" "$_sop" "$_scron" "$_stz" "$_senabled"
          ;;
        update)
          shift
          local _uid="" _uname="" _ucron="" _utz=""
          while [ "$#" -gt 0 ]; do
            case "$1" in
              --id) _uid="${2:-}"; shift; [ "$#" -eq 0 ] || shift ;;
              --name) _uname="${2:-}"; shift; [ "$#" -eq 0 ] || shift ;;
              --schedule) _ucron="${2:-}"; shift; [ "$#" -eq 0 ] || shift ;;
              --timezone) _utz="${2:-}"; shift; [ "$#" -eq 0 ] || shift ;;
              *) tnx_fail 'Usage: tx schedule update --id ID --name NAME --schedule "CRON" [--timezone TZ]'; return 2 ;;
            esac
          done
          [ -n "$_uid" ] && [ -n "$_uname" ] && [ -n "$_ucron" ] || {
            tnx_fail 'Usage: tx schedule update --id ID --name NAME --schedule "CRON" [--timezone TZ]'
            return 2
          }
          operation=manager.schedule.update
          set -- "$_uid" "$_uname" "$_ucron" "$_utz"
          ;;
        enable|disable)
          [ "$#" -eq 3 ] && [ "$2" = --id ] || { tnx_fail "Usage: tx schedule enable|disable --id ID"; return 2; }
          operation="manager.schedule.$1"
          shift 2
          ;;
        remove|history|cancel)
          [ "$#" -eq 3 ] && [ "$2" = --id ] || { tnx_fail "Usage: tx schedule $1 --id ID"; return 2; }
          operation="manager.schedule.$1"
          shift 2
          ;;
        run)
          # --scheduled is what the managed crontab line passes; the run
          # history keeps cron's runs apart from the ones a person asked for.
          local _rtrigger=manual
          if [ "$#" -ge 4 ] && [ "$4" = --scheduled ]; then _rtrigger=scheduled; set -- "${@:1:3}" "${@:5}"; fi
          { [ "$#" -eq 3 ] || { [ "$#" -eq 5 ] && [ "$4" = --idempotency-key ]; }; } && [ "$2" = --id ] ||
            { tnx_fail "Usage: tx schedule run --id ID [--idempotency-key KEY]"; return 2; }
          operation=manager.schedule.run
          set -- "$3" "$_rtrigger" "${@:4}"
          ;;
        *) tnx_fail "Usage: tx schedule list|preview|create|update|enable|disable|run|cancel|history|remove|scripts"; return 2 ;;
      esac
      ;;
    serve)
      [ "$#" -eq 0 ] || { tnx_fail "Usage: tx service serve"; return 2; }
      local daemon="${_TNX_LIB_DIR}/managerd.py"
      [ -f "$daemon" ] || { tnx_fail "Manager service is missing: $daemon"; return 69; }
      if ! command -v python3 >/dev/null 2>&1; then
        tnx_fail "The optional manager service needs Python 3. Install it with: pkg install python"
        return 69
      fi
      exec python3 "$daemon" serve
      ;;
    app)
      case "${1:-list}" in
        list) [ "$#" -le 1 ] || { tnx_fail "Usage: tx app list"; return 2; }; set -- ;;
        install|remove)
          local _app_verb="$1" _app_names="" _app_key=""
          shift
          if [ "$#" -ge 2 ] && [ "${@: -2:1}" = --idempotency-key ]; then _app_key="${@: -1}"; set -- "${@:1:$#-2}"; fi
          { [ "$#" -ge 1 ] && { [ "$_app_verb" = install ] || [ "$#" -eq 1 ]; }; } ||
            { tnx_fail "Usage: tx app install NAME ... | remove NAME [--idempotency-key KEY]"; return 2; }
          _app_names="$(IFS=,; printf '%s' "$*")"
          operation="manager.app.$_app_verb"
          set -- "$_app_names" ${_app_key:+--idempotency-key "$_app_key"}
          ;;
        *) tnx_fail "Usage: tx app [list|install NAME ...|remove NAME]"; return 2 ;;
      esac
      [ -n "$operation" ] || operation=manager.app.list
      ;;
    start|stop|restart|status|guests|displays|capabilities|adb|doctor)
      operation="manager.$action"
      ;;
    info|state|benchmark|verify|repair)
      # `repair` changes the installation, so it also takes the optional key.
      [ "$#" -eq 0 ] || { [ "$action" = repair ] && [ "$#" -eq 2 ] && [ "$1" = --idempotency-key ]; } ||
        { tnx_fail "Usage: tx $action"; return 2; }
      operation="manager.$action"
      ;;
    backend|distro|extension|gpu|theme|update|wallpaper|profile|logs|storage|blender)
      # Commands that also have their own top-level spelling -- `tx
      # backend show` and `tx backend show` run the same
      # function, so there is one implementation per command rather than
      # a manager-specific fork. Interactive verbs (`logs tail|view`, `distro
      # shell|root|exec`) have no typed form: they need a terminal.
      local _verb="${1:-}" _count=$(($# - 1)) _want=0 _hint="" _keyed=0
      if [ "$#" -ge 3 ] && [ "${@: -2:1}" = --idempotency-key ]; then _count=$((_count - 2)); _keyed=1; fi
      case "$action:$_verb" in
        backend:show|distro:list|extension:list|gpu:show|theme:show|theme:list|update:check|wallpaper:list|wallpaper:current|profile:show|profile:list|logs:list|logs:show|storage:status|storage:list|blender:status) ;;
        backend:detect|wallpaper:refresh) ;;
        backend:update|update:run|logs:clear|blender:eevee-path|blender:mcp-install) _hint=" [--idempotency-key KEY]" ;;
        backend:set|theme:set|wallpaper:set|profile:load|profile:compare) _want=1; _hint=" NAME" ;;
        distro:search) _want=1; _hint=" TEXT" ;;
        profile:save|extension:install|extension:repair|extension:remove) _want=1; _hint=" NAME [--idempotency-key KEY]" ;;
        storage:grant|storage:revoke) _want=1; _hint=" /sdcard/DIRECTORY [--idempotency-key KEY]" ;;
        storage:policy) _want=1; _hint=" allow-all|deny-all|scoped-only [--idempotency-key KEY]" ;;
        distro:image-install)
          _want=2; _hint=" IMAGE [NAME] [--idempotency-key KEY]"
          # The guest name is optional; the operation always takes both.
          if [ "$_count" -eq 1 ]; then set -- "$1" "$2" "" "${@:3}"; _count=2; fi
          ;;
        *)
          tnx_fail "Usage: tx backend show|detect|update|set NAME | distro list|search TEXT|image-install IMAGE [NAME] | extension list|install NAME|repair NAME|remove NAME | gpu show | theme show|list|set NAME | update check|run | wallpaper list|current|refresh|set NAME | profile show|list|load NAME|save NAME|compare NAME | logs list|show|clear | storage status|list|grant DIR|revoke DIR|policy MODE | blender status|eevee-path|mcp-install"
          return 2
          ;;
      esac
      [ "$_count" -eq "$_want" ] && { [ "$_keyed" -eq 0 ] || [[ "$_hint" == *--idempotency-key* ]]; } ||
        { tnx_fail "Usage: tx $action $_verb$_hint"; return 2; }
      operation="manager.$action.${_verb//-/_}"
      shift
      ;;
    *)
      tnx_fail "Unknown manager operation '$action'."
      return 2
      ;;
  esac
  tnx_manager_dispatch "$operation" "$client" "$@"
}

# Journal phase changes use atomic replacement so recovery never observes a
# truncated marker between preparing, applying, and committed.
tnx_manager_journal_status() {
  local journal="$1" status="$2" temp="$1/.status.tmp.$$"
  case "$status" in preparing|applying|committed) ;; *) return 2 ;; esac
  printf '%s\n' "$status" > "$temp" && chmod 0600 "$temp" && mv -f "$temp" "$journal/status" || { rm -f "$temp"; return 1; }
}

# Apply a display plan only when its exact snapshot remains current. Every
# changed file is backed up before the journal enters the applying state.
tnx_manager_migration_restore() {
  local journal="$1" registry name state_dir temp existed count=0
  local -A seen=()
  [ -d "$journal" ] && [ ! -L "$journal" ] || return 1
  if [ ! -e "$journal/status" ]; then
    [ ! -e "$journal/guests" ] && [ ! -e "$journal/registry_existed" ] || return 1
    rm -rf "$journal"
    return $?
  fi
  [ -f "$journal/status" ] && [ ! -L "$journal/status" ] || return 1
  case "$(cat "$journal/status" 2>/dev/null || true)" in
    committed|preparing) rm -rf "$journal"; return $? ;;
    *) ;;
  esac
  [ -f "$journal/guests" ] && [ ! -L "$journal/guests" ] || return 1
  [ -f "$journal/registry_existed" ] && [ ! -L "$journal/registry_existed" ] || return 1
  existed="$(cat "$journal/registry_existed" 2>/dev/null || true)"
  case "$existed" in yes) [ -f "$journal/workspaces.tsv" ] && [ ! -L "$journal/workspaces.tsv" ] || return 1 ;; no) ;; *) return 1 ;; esac
  while IFS= read -r name || [ -n "$name" ]; do
    [[ "$name" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || return 1
    [ -z "${seen[$name]:-}" ] || return 1
    seen["$name"]=1; count=$((count + 1))
    state_dir="$(tnx_distro_state_dir "$name")" || return 1
    [ -d "$state_dir" ] && [ ! -L "$state_dir" ] || return 1
    [ -f "$journal/$name.profile" ] && [ ! -L "$journal/$name.profile" ] || return 1
  done < "$journal/guests"
  [ "$count" -gt 0 ] || return 1
  registry="$(tnx_workspace_registry_path)"
  while IFS= read -r name || [ -n "$name" ]; do
    state_dir="$(tnx_distro_state_dir "$name")"
    temp="$state_dir/.profile.rollback.$$"
    cp -p "$journal/$name.profile" "$temp" && mv -f "$temp" "$state_dir/profile" || { rm -f "$temp"; return 1; }
  done < "$journal/guests"
  if [ "$existed" = yes ]; then
    temp="${registry}.rollback.$$"
    cp -p "$journal/workspaces.tsv" "$temp" && mv -f "$temp" "$registry" || { rm -f "$temp"; return 1; }
  else
    rm -f "$registry" || return 1
  fi
  rm -rf "$journal"
}

tnx_manager_migration_recover_locked() {
  local lock_fd had_pending=no
  tnx_manager_migration_pending && had_pending=yes
  [ ! -L "$TERNUX_STATE_DIR/migrations" ] || { tnx_fail "Migration journal path must not be a symlink."; return 1; }
  mkdir -p "$TERNUX_STATE_DIR/migrations" || return 1
  exec {lock_fd}<"$TERNUX_STATE_DIR" || return 1
  flock -xn "$lock_fd" || { exec {lock_fd}>&-; tnx_fail "A guest start/stop or another migration is in progress; retry recovery after it finishes."; return 1; }
  tnx_manager_migration_recover || { exec {lock_fd}>&-; tnx_fail "Display migration recovery could not restore the journal."; return 1; }
  exec {lock_fd}>&-
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_object "manager.migrate.recover" "ok" "recovered" "$had_pending"
  else
    tnx_ok "Interrupted display migration journals recovered. Review 'tx displays --json'."
  fi
}

tnx_manager_migration_recover() {
  local root="$TERNUX_STATE_DIR/migrations" item
  [ -e "$root" ] || return 0
  [ -d "$root" ] && [ ! -L "$root" ] || return 1
  for item in "$root"/*; do
    { [ -e "$item" ] || [ -L "$item" ]; } || continue
    tnx_manager_migration_restore "$item" || return 1
  done
}

tnx_manager_migration_pending() {
  local item
  [ -d "$TERNUX_STATE_DIR/migrations" ] || return 1
  for item in "$TERNUX_STATE_DIR"/migrations/*; do
    [ -e "$item" ] || continue
    case "$(cat "$item/status" 2>/dev/null || true)" in committed) ;; *) return 0 ;; esac
  done
  return 1
}

tnx_manager_migration_apply() {
  local expected="$1" lock_fd journal registry name state_dir rc=0 current_lifecycle
  local -a names=()
  [[ "$expected" =~ ^sha256:[a-f0-9]{64}$ ]] || { tnx_fail "Usage: tx migrate --apply sha256:PLAN_ID"; return 2; }
  tnx_has_cmd flock || { tnx_fail "Display migration needs flock; install util-linux."; return 69; }
  [ ! -L "$TERNUX_STATE_DIR/migrations" ] || { tnx_fail "Migration journal path must not be a symlink."; return 1; }
  mkdir -p "$TERNUX_STATE_DIR/migrations" || return 1
  exec {lock_fd}<"$TERNUX_STATE_DIR" || return 1
  flock -xn "$lock_fd" || { exec {lock_fd}>&-; tnx_fail "A guest start/stop or another migration is in progress; retry after it finishes."; return 1; }
  tnx_manager_migration_recover || { exec {lock_fd}>&-; tnx_fail "Interrupted migration recovery failed; no new migration was started."; return 1; }
  tnx_manager_load_guests || { rc=$?; exec {lock_fd}>&-; tnx_fail "Could not read installed guests (code $rc)."; return 1; }
  TERNUX_DISPLAY_MIGRATION_LOCK_HELD=1 tnx_manager_displays_json >/dev/null || { exec {lock_fd}>&-; tnx_fail "Could not compute the current migration plan."; return 1; }
  [ "sha256:$TNX_MANAGER_PLAN_ID" = "$expected" ] || { exec {lock_fd}>&-; tnx_fail "Migration plan is stale. Re-run 'tx displays --json' and review the new plan_id."; return 1; }
  [ "${#TNX_MANAGER_MOVE_NAMES[@]}" -gt 0 ] || { exec {lock_fd}>&-; tnx_fail "No saved display assignments need migration."; return 1; }
  [ "${#TNX_MANAGER_BLOCKED_NAMES[@]}" -eq 0 ] || { exec {lock_fd}>&-; tnx_fail "Migration is blocked for: ${TNX_MANAGER_BLOCKED_NAMES[*]}. Stop managed sessions and clear blockers before retrying."; return 1; }
  names=("${TNX_MANAGER_MOVE_NAMES[@]}")
  for name in "${names[@]}"; do
    current_lifecycle="$(tnx_workspace_registry_get "$name" lifecycle 2>/dev/null || true)"
    [ -z "$current_lifecycle" ] || [ "$current_lifecycle" = STOPPED ] || {
      exec {lock_fd}>&-
      tnx_fail "Guest '$name' registry lifecycle is '$current_lifecycle'; only STOPPED or unregistered guests can migrate."
      return 1
    }
  done
  journal="$TERNUX_STATE_DIR/migrations/applying-$(date -u '+%Y%m%dT%H%M%SZ')-$$"
  mkdir -m 700 "$journal" || { exec {lock_fd}>&-; return 1; }
  tnx_manager_journal_status "$journal" preparing || { rm -rf "$journal"; exec {lock_fd}>&-; return 1; }
  registry="$(tnx_workspace_registry_path)"
  if [ -f "$registry" ]; then
    cp -p "$registry" "$journal/workspaces.tsv" || { rm -rf "$journal"; exec {lock_fd}>&-; return 1; }
    printf yes > "$journal/registry_existed" || { rm -rf "$journal"; exec {lock_fd}>&-; return 1; }
  else
    printf no > "$journal/registry_existed" || { rm -rf "$journal"; exec {lock_fd}>&-; return 1; }
  fi
  printf '%s\n' "${names[@]}" > "$journal/guests" || { rm -rf "$journal"; exec {lock_fd}>&-; return 1; }
  for name in "${names[@]}"; do
    state_dir="$(tnx_distro_state_dir "$name")"
    [ -f "$state_dir/profile" ] && cp -p "$state_dir/profile" "$journal/$name.profile" || { rm -rf "$journal"; exec {lock_fd}>&-; return 1; }
  done
  tnx_manager_journal_status "$journal" applying || { rm -rf "$journal"; exec {lock_fd}>&-; return 1; }
  sync
  for name in "${names[@]}"; do
    TERNUX_DISPLAY_MIGRATION_LOCK_HELD=1 tnx_distro_state_set "$name" display "${TNX_MANAGER_MOVE_TO[$name]}" &&
      TERNUX_DISPLAY_MIGRATION_LOCK_HELD=1 tnx_workspace_registry_update "$name" STOPPED "${TNX_MANAGER_MOVE_TO[$name]}" || { rc=1; break; }
  done
  if [ "$rc" -ne 0 ]; then
    if tnx_manager_migration_restore "$journal"; then
      tnx_fail "Migration failed; original profile and registry files were restored."
    else
      tnx_fail "Migration failed and rollback is incomplete. Journal retained at $journal; guest starts must remain blocked until recovery."
    fi
    exec {lock_fd}>&-
    return 1
  fi
  tnx_manager_journal_status "$journal" committed && sync || {
    exec {lock_fd}>&-
    tnx_fail "Assignments were written but commit marker failed. Journal retained for recovery."
    return 1
  }
  rm -rf "$journal"
  exec {lock_fd}>&-
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_object "manager.migrate.apply" "ok" "plan_id" "$expected" "migrated_guest_count" "${#names[@]}"
  else
    tnx_ok "Migrated ${#names[@]} stopped guest assignment(s). Review with 'tx displays --json'."
  fi
}
