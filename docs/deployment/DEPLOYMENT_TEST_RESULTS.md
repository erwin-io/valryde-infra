# Deployment test results

## 2026-10-21 restricted DPAPI provisioning and bounded Bridge validation

PROVISIONED/authorizeddecryption/CREDENTIAL_CONSUMPTION_VERIFIED/LIVE_BRIDGE_TEST_PASSED separately passed. B real keepalive and controlledclient reconnect/health/watchdog/shutdown evidence recorded; Infra postflight4services/PIDs andDB2/12/0 unchanged. No telemetry/newnativeevents/hardware/durable13b claims; wrongidentity actual logon NOT_RUN.

See [Bridge evidence and lifecycle](../integration/AGENT_B_WINDOWS_BRIDGE_VALIDATION_PLAN.md). Earlier records below are historical.


## 2026-10-21 Windows MVP read-only checkpoint

New live read-only evidence confirms provider SQL/REST/history/events/socket connectivity; no simulator writes,restart,restore or physical-device tests. Offline14Python tests,15guard assertions,19PS files,7wrappers,18Markdown links,6JSON/4profiles,Bash/preservation passed. Fresh reorganized Windows installation and Linux runtime remain untested.

See [current Windows audit](WINDOWS_MVP_VALIDATION_REPORT.md) and [new evidence](evidence/windows-mvp-20261021/). Prior entries below retain their historical scope. No running infrastructure was changed.


Current readiness: SERVER_READY for DEVELOPMENT/TESTING only as of 2026-10-20 02:40 +08:00. Final DEPLOYMENT_VALIDATION.json governs; historical preflight/discovery below is retained. Physical GPS pending, future Vultr/Linux not provisioned.

Evidence window: 2026-10-20 01:38–01:41 +08:00; host ERWIN; real local PowerShell, non-elevated.

| Check / exact command or command family | Result | Observed outcome |
|---|---|---|
| WindowsIdentity/GetCurrent; WindowsPrincipal.IsInRole(Administrator) | PASS | ERWIN execution confirmed; token not elevated |
| Get-CimInstance Win32_OperatingSystem/ComputerSystem/Processor/LogicalDisk | PASS | Inventory recorded; 15.69 GiB total RAM, 50.82 GiB free disk |
| FreePhysicalMemory via Win32_OperatingSystem | FAIL (capacity gate) | Only 0.90 GiB available; no new runtime started |
| Win32_Service; uninstall registry; Test-Path common Traccar directories | PASS (discovery only) | Two running PostgreSQL services; no Traccar found in checked surfaces |
| PostgreSQL 16/18 bin\\postgres.exe --version | PASS | 16.3 and 18.6 binaries observed; not authenticated server-version queries |
| PostgreSQL 18 bin\\pg_ctl.exe --version; initdb.exe --version | PASS | Both 18.6 available |
| Get-NetTCPConnection -State Listen; Get-NetUDPEndpoint | PASS (discovery only) | Existing broad DB bindings; proposed 5434/8082 TCP free at observation |
| Select-String selected nonsecret postgresql.conf/auto.conf settings; redacted pg_hba.conf lines | PASS (file inspection only) | '*', ports 5432/5433; SCRAM rules; unrelated DB preserved |
| Get-NetFirewallProfile/Rule and port/address filters | PASS (inspection only) | Profiles on; scoped PostgreSQL rule |
| Get-Service / Get-ScheduledTask backup-name filter | NOT_TESTED (backup readiness) | No demonstrated DB backup; built-in tasks are not DB backup proof |
| Get-Acl existing data directories | PASS (inspection only) | Current user FullControl present |
| sc.exe qfailure postgresql-x64-16 / postgresql-x64-18 | PASS (query only) | No listed recovery actions |
| powercfg /getactivescheme; /query SCHEME_CURRENT SUB_SLEEP STANDBYIDLE | PASS (query only) | Balanced, AC/DC sleep timers 0 |
| powercfg /query SCHEME_CURRENT SUB_BUTTONS LIDACTION | NOT_TESTED | Returned plan heading only; lid behavior unverified |
| git rev-parse --show-toplevel in intake folder | NOT_APPLICABLE | Not a Git repository |
| First combined follow-up PowerShell probe | FAIL | Parse error (missing closing brace); no statements executed; corrected simpler read-only probe succeeded |
| Dedicated DB/role authenticated psql + schema | NOT_TESTED | New cluster not provisioned |
| Traccar startup / JDBC / restart persistence | NOT_TESTED | Awaiting permission and execution prerequisites |
| POST /api/session and devices/positions/events | NOT_TESTED | No service/account |
| Authenticated /api/socket handshake / push | NOT_TESTED | No service |
| Stationary/moving/disconnect/malformed/stale/out-of-order simulator tests | NOT_TESTED | No protocol selected or telemetry sent |
| Backup restore | NOT_TESTED | Destination/schedule and restore exercise pending |
| Physical GPS/SIM/APN | OPERATOR_GATED | No device installed, by owner statement |
| Agent B live adapter / GitHub PR merge state | NOT_TESTED | No integration applied; historical handoff claims not reverified |

This is actual host discovery, not mock-test evidence. No software test suite was run for documentation-only work.

## Follow-up evidence: 2026-10-20 01:45–01:49 +08:00
| Command/check | Outcome |
|---|---|
| WindowsPrincipal.IsInRole(Administrator) | False; no elevation attempted |
| CIM memory counters, 3 timed samples plus follow-ups; Win32_PageFileUsage | PASS for observation; 467–1719 MiB available across follow-up, 73–74% committed; startup capacity NOT VERIFIED |
| Get-Process grouped private/working-set counters | PASS; Chrome/ChatGPT/Code largest observed consumers |
| sc.exe qc; service dependency enumeration; postmaster.pid selected fields | PASS; exact cluster paths, identities, ports and PIDs mapped |
| Get-NetTCPConnection local/remote port 5432/5433 | No established clients in instant sampled; listeners present; periodic workloads unknown |
| Get-CimInstance Win32_Process parent PID mapping + Get-Process CPU deltas over 5.02 seconds | PASS; both stable PID trees measured 0 CPU-second delta; not proof of sustained idleness |
| postgres.exe -D <existing-data> -C <allowlisted setting>, versions 16 and 18 | Exit 0; on-disk settings resolved, no startup; active runtime overrides unverified |
| Initial psql -X -w -h 127.0.0.1 -p 5432/5433 -U postgres -d postgres, read-only options | Both failed: no password supplied; no SQL executed; no retry/credential extraction/bypass |
| Configuration parsing of already identified app .env files, output endpoint metadata only | Confirmed configured PG16 clients for valrydedb/seefixdb; SeeFix API points remote; secrets not output or copied |
| Bounded rg backup/config path search in Development/Documents/Downloads | Found SeeFix archives; not exhaustive host/remote-backup proof |
| pg_restore.exe --list on four nonempty SeeFix .dump files | All exit 0; object/data content not output; restore NOT_TESTED. Three other files zero-byte |
| pg_dump.exe --version; pg_basebackup.exe --version for 16 and 18 | Tools available 16.3/18.6; no backup command executed |
| Scheduled-task names/actions filtered for backup tools | Built-in tasks only in observed matches; no directly identified PostgreSQL backup task |
| Get-NetFirewallProfile -PolicyStore ActiveStore | All profiles enabled; effective default inbound Block / outbound Allow |
| Full Get-NetFirewallPortFilter (ActiveStore and default) | Access denied; inspection incomplete, no elevation attempted |
| First combined backup/config metadata command | PowerShell parse error; no statements executed; corrected command succeeded |
| POSTGRESQL_READONLY_AUDIT.sql | Prepared only; NOT EXECUTED; no new account/role created |

No runtime, existing configuration, database, Windows security setting or firewall mutation occurred. Documentation only.


## Workspace migration verification — 2026-10-20 01:55 +08:00
Ten source files copied with matching SHA-256 before intentional path edits; original source remains hash-identical. Overlapping destination pointer archived and hash-verified. Existing policy unchanged; externally changing filestructure.txt retained. Destination access/read-only PostgreSQL refresh succeeded. Final manifests are under backups/workspace-migration/20261020-015350. No deployment tests or service changes performed.


Final migration verification: all source/rollback hashes remain unchanged and all destination files are present. The broad credential scan flagged one pre-existing illustrative XML value SET_PRIVATELY_NOT_IN_GIT in the infrastructure handoff; reviewed as a placeholder, not a secret. No actual credential found. An intermediate inspection command had a PowerShell parse error and was corrected; no statements executed in that attempt. Final stable-file manifest excludes externally changing filestructure.txt. No Git repository was present/initialized.

## Final owner authorization / preflight session — 2026-10-20 02:03–02:08 +08:00
| Check | Actual result |
|---|---|
| Session cwd and privileges | New canonical workspace; non-elevated Windows token |
| scripts/Test-DeploymentPreflight.ps1 | Executed successfully; returned BLOCKED (administrator token required and available memory below local 4096 MiB safety budget) |
| Memory samples | 1634/1641/1646 MiB available, 74% commit, PageReads/sec 0/3/11; earlier 2266–2295 MiB, 72% commit |
| Disk/ports/services/new path | 49.83 GiB free; projected 32.83 GiB after 17 GiB budget; no 5434/8082/5055 listener/service name conflict; new data path absent |
| Existing service/listener/client inspection | PG16/18 Running/Auto unchanged; pgAdmin PID 7992 owns 3 Established loopback connections to PG16:5432 |
| Existing catalog/workload SQL | AUTHENTICATION_REQUIRED; no approved session/account configured, no retries/extraction/permission changes; prepared SQL not executed |
| Official GitHub release API and Windows asset | ZIP 187,725,152 bytes; SHA-256 c7b3a495767fe027dcaaf50133eade6565e63070fb2c139420a99543c3f41c95 matches published release digest |
| scripts/Get-TraccarPackage.ps1 | Executed successfully; existing ZIP/extracted EXE verified without running installer; report TRACCAR_PACKAGE_VERIFICATION.json |
| Extracted installer | Version 6.16.0; SHA-256 23092f77462a3f0dedacb8923ba2210158bfe3d6629b67403584822c026f4cf9; Authenticode NotSigned; official digest is integrity/provenance evidence, not publisher signature |
| Release setup/traccar.iss and setup/traccar.xml | Inspected at actual v6.16.0 tag; service registration in [Run], no explicit firewall or service-start command; default H2 must be replaced before deliberate start |
| Release build.gradle / OsmAndProtocol.java | PostgreSQL JDBC 42.7.13 source pin; HTTP decoder supports simulator candidate, actual packaged runtime/port/ingestion NOT_TESTED |
| Existing PG18 binary signatures/hashes | postgres.exe / initdb.exe / pg_ctl.exe all NotSigned; hashes below; no binary replaced |
| New cluster / role / service / Traccar install | NOT_RUN — mandatory preflight blocked before privileged stages |
| REST / authenticated socket / simulator / restart persistence | NOT_TESTED — no new runtime |
| Old workspace cleanup | PRESERVED; exact target resolved, 10 originals archived/hash-verified; no unique old files; no-reference gate incomplete due inaccessible sandbox-service details and limited session coverage |
| Git | No repository initialized, commit, push or PR |

Existing PG18 binary SHA-256: postgres.exe 8b8bf5d400487159e3e117053d3f5a89fad0c740b310a3ac69e5720ce4f818e1; initdb.exe d59423ea6106821670ea7289b6d5476feb8741d5fdc8537de25f22dda1f13532; pg_ctl.exe 329daca106cab8f02abe15b3a2ea9d833c60f94995d57a54161c218a940f9193. Versions 18.6 previously verified. Hashes fingerprint current binaries; no independent vendor digest comparison asserted.

One initial preflight command used mixed PowerShell table formatting and did not show all fields; structured JSON rerun resolved observation visibility. No runtime mutation occurred. All subsequent verification reports are structured JSON. No elevated process, installer, initdb, new role/database, service change or firewall operation executed.


## Preflight recovery check — 2026-10-20 02:20 +08:00
Available RAM 2114/2127/2100 MiB, 73% commit; target stays 4096 MiB. Chrome/ChatGPT/VS Code summed working sets ~4149/1480/1037 MiB. No app terminated; owner asked to save work and close unused Chrome then VS Code windows. Token non-elevated; UAC enabled; RunAs supported. Microsoft documents Start-Process -Verb RunAs for legitimate Windows elevation. Await owner action before memory recheck/UAC. See PREFLIGHT_RECOVERY.json. No runtime changes.
One documentation command failed at PowerShell parsing before execution; corrected command succeeded.


## Actual PostgreSQL deployment — 2026-10-20 02:26 +08:00
POSTGRESQL_READY: new valryde-traccar-postgresql Running/Auto, NetworkService, C:\ProgramData\VALRYDE\TraccarPostgreSQL\data. PostgreSQL 18.6, loopback-only 127.0.0.1:5434, traccar_db owned by restricted traccar_svc (connection limit 5). 64 MiB shared buffers, 20 connections, work_mem 4 MiB, maintenance 32 MiB, SCRAM only. Authenticated role/DB survived controlled new-service restart. Elevated preflight passed; ~6101 MiB available after DB stage. No existing instance/config/data changed. See POSTGRESQL_INSTALLATION.json. Secrets are protected outside documentation; no values recorded.

## Verified final DEVELOPMENT state — 2026-10-20 02:38 +08:00

Real final test outcomes: DB service/role/schema/restart PASS; REST form session/JSESSIONID/devices/latest/history/events JSON PASS (0events); unauthenticated REST401; readonly device write400 permission SecurityException and no forbidden fixture; authenticated socket101/accept plus fresh push PASS. Post-restart final IDs11/12 exceeded pre-run7/8; 2 fresh stationary/moving fixes perfixture, 12 total SQL positions/2 synthetic devices. Initial override-directory ACL startup failure fixed in new directory only. Initial negative-test 401/403 assumption corrected after actual400 denial classification; cached-initial-frame risk fixed with fresh-ID/latest/history assertions and corrected real test passed. Failed diagnostic module import corrected via importlib. Protected dump91,168bytes restored to separate DB with4/4 snapshot fixes; source later grew12. New services Running/Auto, loopback bindings verified; final5589MiB RAM/49.11GiB disk. Evidence JSON reports retain actual timestamps/failures/corrections. No physical GPS, Bridge code/runtime, session-expiry/load, stale/out-of-order matrix or host reboot proof. This is SERVER_READY for DEVELOPMENT ONLY, not production capacity certification.

Final artifact/security check 2026-10-20 02:40 +08:00: UI HTTP200 and registration disabled; all expected old/new services running; 0 live generated passwords in workspace and 0 dump/DPAPI files. Latest memory5908MiB, disk49.11GiB. No production, hardware, Bridge runtime or interactive browser-login certification. See DEPLOYMENT_VALIDATION.json.


## Service metadata — 2026-10-21 01:10 +08:00
Dedicated database display name: VALRYDE Traccar - PostgreSQL 18 (Development), internal name valryde-traccar-postgresql. Server display name: VALRYDE Traccar - Server (Development), internal name traccar. Descriptions explain purpose, localhost endpoints, database separation/dependency and development-only scope. Metadata applied/read-back verified through normal UAC; both Running/Auto with same PIDs, no restart. Startup, identity, binary paths, dependency and recovery unchanged; existing PG16/18 untouched. Original metadata in SERVICE_METADATA_BEFORE.json; actual result SERVICE_METADATA.json. Future bootstrap invokes shared metadata helper.

