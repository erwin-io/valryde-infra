# Windows MVP infrastructure validation release

Updated: 2026-10-21, Asia/Singapore. Executor: Codex. Infrastructure dependencies B12–21/F68–71.

**WINDOWS_MVP_INFRASTRUCTURE_VALIDATION_READY** means this audit and operational handoff are ready for Tech Lead review. It does not accept PR #10, certify a fresh installation, authorize redeployment, or certify production capacity.

## Takeover and preservation

Recovered the existing Codex and Claude histories, Windows/Linux setup, profiles, installers, validators, service and backup/recovery sources. Claude's PostgreSQL marker guard, timestamped Linux service reports and Linux runtime plan are present. No discrepancy found in those three claims. Linux runtime is now **DEFERRED_FOR_MVP**, superseding the earlier proposed next Ubuntu milestone. Linux source is retained; no VM or Vultr was provisioned.

All 60 original workspace files remain recoverable from the existing hash-verified snapshot. Historical deployment JSON is unchanged. The statement in the earlier implementation report that eight PowerShell originals were unchanged describes its earlier checkpoint: this release deliberately changes three original implementations, with compatibility preserved. Controlled instructions, old workspace, archive, Agent A worktrees and untracked files are preserved. No Git initialization, API repository edits, commit, push or Infrastructure PR.

## Current read-only evidence

Evidence directory: [windows-mvp-20261021](evidence/windows-mvp-20261021/).

| Check | Observed result |
|---|---|
| Dedicated services | `traccar`, `valryde-traccar-postgresql`: Running/Automatic, NetworkService; service PIDs 38452/14512 unchanged before/after checks |
| Dependencies/recovery | Traccar depends on dedicated PG; restart delays 5/15/60 seconds, failure-count reset 86400 seconds; read only |
| Listeners | Only 127.0.0.1:5434, :8082, :5055 for this stack |
| Other PostgreSQL services | PG16/5432 and PG18/5433 remain running, existing wildcard listeners unchanged; no authentication to those clusters |
| REST version | 6.16.0 |
| Dedicated DB | Service-role login to traccar_db, PostgreSQL 18.6, READ ONLY transaction, 51 public tables, 2 devices, 12 positions, 0 events |
| DB role/resources | Non-superuser, no create DB/role or replication, connection limit 5; shared_buffers 64MB, max_connections 20 |
| Service-account REST | administrator=false, readonly/deviceReadonly/limitCommands=true; exactly synthetic fixtures 1 and 2, two latest positions, 6 historical positions per device; events arrays empty |
| Authenticated sockets | Two successful cookie-authenticated upgrade/accept handshakes; no fresh pushes or 55-second keepalive tested in this session |
| Resource headroom | Preflight RAM 2035/1999/1952 MiB; 82% committed, page reads 0 during samples; approximately 45.01 GiB disk free |
| Install preflight | BLOCKED as expected: non-elevated, RAM below unchanged 4096 MiB target, existing service/data/ports. This is an install collision check, not a failed running-server health check |
| Firewall | Enumeration denied to current token; effective rules NOT_VERIFIED. No elevation or rule changes |
| Backup | Existing protected 91,168-byte archive hash matches historical digest; pg_restore --list readable. No new backup/restore |

Only service credentials were consumed: deployed JDBC service password for read-only SQL, and selected Traccar service fields from the current-user DPAPI adapter. No administrator authentication or administrative credential field use. Secret values, session cookies, coordinates and application contents are absent from reports. REST session creation/logout are ephemeral authentication operations; business data was not changed. The DPAPI bundle remains private and must never be delivered wholesale to Agent B.

## Source audit and changes

| Area | Finding and disposition |
|---|---|
| Existing install / reruns | **Fixed**: both legacy installers used to record BLOCKED over fixed historical installation JSON when rerun. `Assert-FreshWindowsInstallation` now runs outside their report/catch path, before secrets, ACLs, executables or evidence writes. Existing services, dedicated cluster root, bootstrap secret or Traccar directory refuse fresh bootstrap |
| Target isolation | **Fixed**: direct legacy parameters could select paths inconsistent with fixed preflight/ports. Standard Windows paths are now enforced; existing reparse ancestors rejected. Traccar verifies dedicated PG executable, data path, identity and Running state before credentials |
| Version checks | **Fixed**: substring matching could accept 18.60. Exact 18.6 boundary is required in bootstrap and prerequisite check |
| Read-only evidence | **Fixed**: unconfigured shared E2E ignored --report and could overwrite historical simulator JSON. Connectivity mode now requires a new report path, never overwrites it, selects only service credentials, validates scope/flags, reads bounded history/events, opens/closes two sockets, and logs out |
| New safe health helper | `platforms/windows/maintenance/Test-ReadOnlyDeployment.ps1`: explicit new evidence path, service/port/resource snapshot, read-only service-role SQL, backup hash/list and staged installer check. No restart, account change or simulator |
| PowerShell/prerequisites | Windows PowerShell 5.1 parser passed. Python and existing vendor PG18.6 binaries required; prerequisites are not downloaded/installed automatically. Windows 11 x64 is the current supported profile; Windows Server/Windows10 are not runtime-certified profiles |
| Package trust | Official Traccar release ZIP SHA256 matches pinned manifest for Windows/Linux; staged Windows EXE SHA256 matches reviewed extracted installer. GitHub digest is provenance/integrity evidence, not an Authenticode publisher guarantee |
| Configuration/service security | Source generates loopback JDBC/UI/OsmAnd, SCRAM restricted HBA, dedicated role, small pool/JVM, NetworkService identity, private secret/config ACLs, dependency and recovery. No firewall exposure stage |
| Failure/rollback | Partial installation is retained and blocks retries; no automatic reset/drop/delete/uninstall. Recover manually after diagnosis and approval. Fresh-host installer may register/start its new service before the script stops it for JDBC configuration; observe this explicitly in isolated testing |
| Backup/restore | Standalone helper restricts output path, validates archive hash/name/free space, rejects existing/live restore target, uses transaction and retains target. It uses dedicated-cluster administrator, not the service read-only account. Source-reviewed, not executed this session |
| Backup path safety | **Fixed**: backup adapter previously checked the archive itself but not backup-directory ancestors. The shared ancestor guard now rejects existing or dangling reparse ancestors before credentials/output ACL changes. Fresh-host execution still needs actual private ACL/path verification |
| Cleanup | No unattended uninstall/data cleanup supplied. Old workspace retention gate remains unmet; nothing deleted |

Changed sources: `scripts/Development-Common.ps1`, both `scripts/Install-Development*.ps1`, `platforms/windows/install/Test-Prerequisites.ps1`, `platforms/windows/backup/Backup-Database.ps1`, shared E2E and offline runner; new read-only helper and Windows guard tests; common regression tests extended. Exact source paths and SHA256 are in the release manifest. Existing declared installer parameters and seven compatibility wrappers remain intact.

Line-level review locations in the final sources: PostgreSQL early guard `scripts/Install-DevelopmentPostgreSQL.ps1:10` and version check `:52`; Traccar early guard `scripts/Install-DevelopmentTraccar.ps1:12`; shared target guards `scripts/Development-Common.ps1:1` and `:16`; prerequisite version check `platforms/windows/install/Test-Prerequisites.ps1:12`; backup ancestor guard `platforms/windows/backup/Backup-Database.ps1:18`; read-only request flow `scripts/validate/traccar_e2e.py:152`, report selection `:367`, report collision refusal `:373`, selected credential fields `:382`.

## Tests and proof boundaries

Commands from the canonical workspace:

```powershell
python -B scripts/validate/check_repository.py --bash 'C:\Program Files\Git\bin\bash.exe' --report NEW_STATIC_REPORT.json
.\scripts\Test-DeploymentPreflight.ps1
.\platforms\windows\maintenance\Test-ReadOnlyDeployment.ps1 -ReportPath NEW_RUNTIME_REPORT.json
python -B scripts/validate/traccar_e2e.py --connectivity-only --report NEW_CONNECTIVITY_REPORT.json
```

The offline suite includes 14 Python tests, PowerShell parsing, seven wrapper contracts including delegated exit 7, 15 isolated installer/backup/version guard assertions, Bash syntax, six JSON/four profiles, documentation links and original-file preservation. Guard tests replace OS discovery with fixtures; no live installer runs on ERWIN. The connectivity regression allows only GET and ephemeral POST/DELETE session requests. ShellCheck/systemd runtime are unavailable/not run. See final static report for counts after documentation completion.

Actual server/SQL/authenticated REST/socket checks are separate from mock tests. Earlier simulator/restart/isolated-restore proof remains historical; no new telemetry, restart, restore or reboot test. No fresh Windows install or Linux runtime success claimed.

## Recovery and next milestone

Historical recovery restored the protected snapshot into retained `traccar_restore_check` and matched 4/4 snapshot positions. The current source has 12 positions because subsequent historical simulations added data. Today's hash/TOC check supports archive integrity, not a new recoverability claim. Automatic backups, encrypted off-host recovery, RPO/RTO, retention, reboot/power-loss tests remain unconfigured/unverified. No named VALRYDE/Traccar scheduled task was found in a bounded name search; that is not an exhaustive system backup audit.

Recommend retaining ERWIN as-is (option A) and validating fresh installation on a disposable Windows 11 x64 host (option B). Direct ERWIN reinstall (option C) is unauthorized and unnecessary. Follow the [fresh-host plan](../installation/windows/FRESH_HOST_VALIDATION_PLAN.md) after owner names and approves a test host. Given present RAM pressure, do not host that VM on ERWIN now. Optional unused Chrome/Claude/browser windows may be closed manually after saving work; no process is terminated by Infrastructure.

Agent B coordination completed; see [Windows Bridge plan](../integration/AGENT_B_WINDOWS_BRIDGE_VALIDATION_PLAN.md). Existing restricted account meets observed read requirements; no new account is necessary for the current two fixtures. New account creation, changed permissions/device links or password rotation require exact operator approval. B must receive only service-specific credentials through approved local private configuration. Bridge test, health/process lifecycle and acceptance remain separate gates. Persistent Windows service installation is forbidden until PR #10 and authenticated integration evidence are accepted.

Next milestone: Tech Lead reviews this source/evidence release; owner approves a separate disposable Windows host, then performs a staged clean install and recovery trial. In parallel, approve the precise Bridge live-test head and service-only local credential delivery. No topology decision or routine ERWIN deployment reauthorization is requested.
