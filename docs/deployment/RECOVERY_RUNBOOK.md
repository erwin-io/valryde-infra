# Recovery runbook

## 2026-10-21 restricted DPAPI provisioning and bounded Bridge validation

Retain newly approved encrypted service-only artifact/privateACL after bounded test. No automatic deletion or password rotation. Manual exact-file revocation/replacement and future account rotation need specifically approved workflow; fresh-only provisioner is not a rotation tool. Existing backup digest/list stillmatch; no newrestore/restart. See current Bridge plan for exact lifecycle.

See [Bridge evidence and lifecycle](../integration/AGENT_B_WINDOWS_BRIDGE_VALIDATION_PLAN.md). Earlier records below are historical.


## 2026-10-21 Windows MVP read-only checkpoint

Existing91168-byte protected archive retains historical SHA256 and readable TOC. No new backup/restore/restart performed. Historical4/4snapshot restore proof remains valid only for its original snapshot; source now12positions. New standalone helper source-reviewed and ancestor guard added, execution untested. No scheduled/offhost recovery/reboot proof; retain old workspace and all existing DBs.

See [current Windows audit](WINDOWS_MVP_VALIDATION_REPORT.md) and [new evidence](evidence/windows-mvp-20261021/). Prior entries below retain their historical scope. No running infrastructure was changed.

Current state: DEVELOPMENT BACKUP/RESTORE AND NEW-SERVICE RESTART VERIFIED. Protected local backup restored to separate new-cluster database, 4/4 snapshot synthetic positions matched; fresh REST/socket/simulation passed after restart. Earlier untested stage plans are historical. Host reboot/off-host/automated production recovery remain unverified.
Final development authorization was executed after memory/UAC verification. Current verified dedicated runtime and restore evidence supersede earlier pre-install blockers below. No existing clusters were modified.

Baseline: preserve existing PostgreSQL 16/18 services, clusters, HBA, firewall and all VALRYDE data. Read-only discovery created no service/config rollback obligation. Documentation changes are under C:\Development\valryde\valryde-infra with the full integration handoff restored here and the prior pointer archived under backups/workspace-migration.

Before approved deployment:
1. Verify memory headroom, disk, proposed port/service/data-path collisions and package provenance.
2. Create restricted runtime/secret locations outside documentation. Record only paths/ACL summaries here.
3. Preserve any installer-created Traccar config before editing; existing configuration backup must be private because it can contain secrets.
4. Set dedicated PostgreSQL auto-start/recovery, then Traccar startup dependency; test controlled restarts only for new services.
5. Establish proposed daily custom-format pg_dump for traccar_db plus protected role/config backup; approve destination, schedule, encrypted off-host copy and retention first. Local dumps alone are not disaster recovery. Proposed retention: 7 daily and 4 weekly copies, capacity review required. No deletion/retention task enabled.
6. Restore into a separate temporary database/port, inspect schema/counts and synthetic history, then test Traccar against restore in isolation. Never overwrite a live DB as a restore test.

On failure after installation: retain sanitized diagnostic evidence; stop only the newly introduced services if authorized by deployment scope; restore prior new-service config from protected backup. Keep dedicated cluster/data intact pending diagnosis. Unregistering services, deleting data or uninstalling shared PostgreSQL binaries requires explicit review/permission.
For secrets compromise: owner-approved rotation through protected storage, then controlled new-service restart; never paste secrets into chat.
Loss of host: recover matching PostgreSQL/Traccar versions and protected config/roles, restore dump on isolated host, verify DB -> REST -> socket -> synthetic telemetry before reconnecting any production source.
30-day raw telemetry target is architectural guidance; automatic purging is not configured or approved here.

Open operational gates: backup destination/retention approval, restore proof, UPS/power/lid/reboot behavior, disk growth/alerts, memory headroom, full unattended startup and off-host recovery.

## 2026-10-20 follow-up: pre-install rollback decision
Read-only evidence now finds four nonempty SeeFix custom archives whose TOCs are readable, plus three zero-byte failed attempts. No archive is yet attributable to either local instance, no VALRYDE backup was identified in the bounded search, and no restore or off-host availability was verified. Do not treat those files as authorization to change an existing cluster. See SERVER_INVENTORY.md for exact scope.

Before any future approved existing-instance change: owner/DBA identifies affected databases and backup provenance; creates/verifies suitable fresh database/role/config backups privately; approves a restore target and maintenance window. An explicit loopback-listener change requires dependency review, protected copies of the original config/HBA/service settings, an exact inverse edit and a controlled restart plan. This session authorizes none of those writes/restarts.

For a future dedicated-cluster deployment, rollback can avoid both existing clusters: stop only the newly created Traccar and dedicated PostgreSQL services, restore only their protected configuration snapshots, preserve the new data directory for diagnosis, and leave shared PostgreSQL binaries installed. If rollback needs uninstall/unregister/delete or affects an existing service, obtain separate permission. If setup fails before first start, retain newly created files and report them rather than silently deleting evidence.

For a future shared-instance deployment, stop only new Traccar first; retain traccar_db and its role pending review. Dropping the new database/role, changing shared HBA or reverting a shared listener is not an automatic cleanup step. Revert only individually approved changes with backups and dependency checks; never restore the entire shared cluster over current application data.

No backup, restore, deletion or rollback has actually run. Fresh backup/restore coverage and a destination remain pre-install gates. See [PostgreSQL backup guidance](https://www.postgresql.org/docs/18/backup.html).


Workspace rollback: C:\VALRYDE-INFRA is preserved unchanged. To return operational documentation to it requires an explicit canonical-location decision and reconciliation of any new edits; do not silently split the status history. Migration manifests and the former destination pointer are in backups/workspace-migration/20261020-015350. No runtime rollback is needed because services/data/configuration did not change.

## Authorized-development stage rollback plan
1. Package staging (completed): official ZIP/installer are in LocalAppData/VALRYDE/staging, version-pinned with recorded hashes. If invalid, stop and preserve the file; do not execute or silently replace it. Leaving staged files requires no service rollback.
2. New PostgreSQL bootstrap (not started): inspect unique path/service and preflight first, generate secrets privately, retain protected initial configuration snapshot. If init/service setup fails, keep dedicated data and sanitized failure evidence; stop only the newly introduced service where needed. Do not reset/delete a cluster or remove shared binaries.
3. Traccar install/JDBC (not started): preserve installer-created config privately before editing. Verify installer wrapper/service behavior, set loopback UI/protocol and dedicated JDBC before first deliberate start. On failure stop only new Traccar, retain config/data and restore only a protected known-good new-service config if applicable; never repoint to an existing app database or delete data.
4. Service restart and simulator (not started): use synthetic-only data, snapshot dedicated config and create a protected dedicated-DB dump before restart/recovery tests. If test fails, collect sanitized errors and retry bounded new-service fixes. No destructive reset. Off-host destination and restore proof remain outstanding; do not mislabel local dump/TOC checks as recovery validation.

Cleanup decision after a successful assessment session from new workspace: conditional authorization to delete exactly C:\VALRYDE-INFRA is recorded, but deletion was NOT executed. All ten original files are also hash-verified under backups/workspace-migration/20261020-015350/source-originals. Readable service/task/config/agent metadata showed no runtime dependency; an active sandbox service has inaccessible process details and session inspection coverage is limited. Preserve the old directory until the no-active-reference condition can be positively verified. No need to request deletion authorization again if the stated conditions later pass.

## Verified final DEVELOPMENT state — 2026-10-20 02:38 +08:00

Actual protected backup: C:\ProgramData\VALRYDE\backups\traccar-development-20261020-023108.dump,91,168bytes, SHA256 b30f053461245010d2ed0dfcf44d4740935c7a9b758d21e46394e15989daedc1. TOC verified and restored into retained traccar_restore_check in NEW cluster with4/4 snapshot synthetic fixes; originalDB notoverwritten. Source subsequently12fixes from further tests. Only new Traccar/PG stopped/restarted in dependency order; fresh session/socket/history/telemetry afterrestart PASS. No auto/off-host backup or fullhost reboot/power-loss proof. Keep restoreDB and source; no destructive resets. Bootstrap scripts refuse existing paths; recovery script refuses overwriting restore-checkDB. Roll back only specifically introduced service/config changes, retain data; never reset oldclusters. Oldworkspace preserved pending no-active-reference proof. See RECOVERY_VERIFICATION.json; Linux/Vultr handoff covers future cutover/rollback, no provisioning.

## Windows Services operations and descriptions

Refresh Services (services.msc) using F5 after display-name changes. The friendly names are labels; all scripts/dependencies continue to use stable internal names.

| Friendly name | Internal service name | Purpose |
|---|---|---|
| VALRYDE Traccar - PostgreSQL 18 (Development) | valryde-traccar-postgresql | Dedicated local traccar_db on 127.0.0.1:5434; separate from application PostgreSQL |
| VALRYDE Traccar - Server (Development) | traccar | Local Traccar UI/API on 8082; synthetic OsmAnd receiver on 5055; depends on dedicated PG |

Both remain Automatic; Traccar depends on the dedicated PostgreSQL service. Existing recovery actions are restart delays 5,15,60 seconds and failure-count reset after86400seconds; Windows repeats the last configured action for subsequent failures, so this is backoff, not a finite three-attempt cap. Investigate recurring failures and stop only the dedicated development service deliberately if needed; do not repeatedly reset/delete data. No recovery policy was changed in the metadata task. Non-crash failure-action flag remains false.

Normal use: boot Windows, allow automatic services to start, open http://127.0.0.1:8082. If stopped and manual start is needed, first check >=4096MiB available memory, then start the dedicated PG service followed by Traccar. Leave existing PostgreSQL16/18 services alone. Keep laptop powered/awake for testing. Windows reboot/power-loss recovery is not certified by a configured Auto value alone.

Metadata-only rollback: run scripts/Set-DevelopmentServiceMetadata.ps1 -RestorePreviousMetadata through a legitimately elevated PowerShell. It restores only original labels/descriptions from SERVICE_METADATA_BEFORE.json, without changing internal names or restarting services. Do not rerun installation/bootstrap scripts just to start a service.
