# Server inventory

## 2026-10-21 Windows MVP read-only checkpoint

Services Running/Auto/NetworkService, dedicated service PIDs14512/38452 unchanged; private ports5434/8082/5055. Preflight available RAM1952–2035MiB,82%commit; approximately45.01GiB disk free. Old PG16/18 and wildcard5432/5433 preserved; unrelated databases not accessed.

See [current Windows audit](WINDOWS_MVP_VALIDATION_REPORT.md) and [new evidence](evidence/windows-mvp-20261021/). Prior entries below retain their historical scope. No running infrastructure was changed.


Current readiness: SERVER_READY for DEVELOPMENT/TESTING only as of 2026-10-20 02:40 +08:00. Final DEPLOYMENT_VALIDATION.json governs; historical preflight/discovery below is retained. Physical GPS pending, future Vultr/Linux not provisioned.

Latest follow-up: 2026-10-20 01:45–01:49 +08:00. Initial inventory below is retained as historical evidence; the follow-up section supersedes conflicting capacity/dependency statements.
Latest deployment preflight: 2026-10-20 02:07 +08:00; see DEPLOYMENT_PREFLIGHT.json and the appended update below.
Observed 2026-10-20 01:39–01:41 +08:00 (Asia/Singapore).

| Item | Observed evidence |
|---|---|
| Execution | Local PowerShell on ERWIN as ERWIN\\Erwin; non-elevated Windows token |
| Intended target | Owner explicitly confirmed ERWIN in chat |
| OS | Windows 11 Home Single Language, 64-bit, 10.0.26200 / build 26200 |
| Hardware | Dell Inspiron 15 3530; Intel i7-1355U; 10 cores / 12 logical processors |
| Memory | 15.69 GiB installed; 0.90 GiB available on follow-up; startup capacity gate pending |
| Disk | C: NTFS, 452.57 GiB total, 50.82 GiB free |
| Last boot | 2026-10-15 20:24:40 +08:00 |
| PostgreSQL 16 | Running, automatic; postgresql-x64-16; binary 16.3; C:\Program Files\PostgreSQL\16 |
| PostgreSQL 18 | Running, automatic; postgresql-x64-18; binary/pg_ctl/initdb 18.6; C:\Program Files\PostgreSQL\18 |
| Existing service identities | Both PostgreSQL services use NT AUTHORITY\\NetworkService |
| PostgreSQL listeners | TCP 5432 and 5433 bound to 0.0.0.0 and ::; owning processes named postgres |
| Traccar | No matching service, uninstall record, or standard installation path found; portable/custom locations not exhaustively excluded |
| Java | Registry: JDK 21.0.6 and 17.0.10; Traccar bundled runtime not yet installed |
| Other listeners | TCP 80, 4899, 5040, 7070 and other system/development ports; UDP 5050 in candidate GPS range belongs to svchost |
| Proposed ports | No current TCP listeners on 5434, 8082 or 5055; recheck immediately before provisioning |
| Network | Wi-Fi with private IPv4/gateway; Public network category; sensitive addresses omitted |
| Firewall | Domain/Private/Public enabled; named PostgreSQL inbound allow exists, scoped to Private profile / TCP 5432 / restricted remote scope |
| Power | Balanced plan; sleep-after AC/DC = 0 (never); lid, hibernation, power loss, UPS and unattended recovery not verified |
| Recovery | sc.exe qfailure for both existing PostgreSQL services showed no listed failure actions |
| Backup | Standard Windows backup-related services stopped/manual; only built-in named backup tasks found; no application/DB backup or successful restore demonstrated |
| Permissions | Existing data directories readable by current user, whose ACL includes FullControl; this is existing state, not least-privilege certification |
| Git | Intake folder is not a Git repository; no branch/HEAD or PR created |

Sources: Get-CimInstance (OS/computer/CPU/disks/services), registry uninstall records, Get-Command, Get-NetTCPConnection, Get-NetUDPEndpoint, Get-NetIPConfiguration, Get-NetConnectionProfile, Get-NetFirewallProfile/Rule and port/address filters, Get-Service, Get-ScheduledTask, Get-Acl, postgres/pg_ctl/initdb --version, sc.exe qfailure, powercfg queries.
No database login, service stop/restart, installer, firewall change or credentials inspection occurred.
Unavailable in intake: canonical complete-system DOCX and independent canonical 71-item checklist. The sibling Tech Lead handoff includes a 71-item matrix; authoritative complete-system document was not found in the bounded local search. Sibling B/Tech Lead handoffs were inspected for ownership constraints. Live GitHub state remains unverified; no integration applied.

## Follow-up: existing-instance dependencies and workloads

| Evidence | PostgreSQL 16.3 | PostgreSQL 18.6 |
|---|---|---|
| Service | postgresql-x64-16; automatic; NetworkService | postgresql-x64-18; automatic; NetworkService |
| Service executable | C:\Program Files\PostgreSQL\16\bin\pg_ctl.exe | C:\Program Files\PostgreSQL\18\bin\pg_ctl.exe |
| Startup parameters | runservice -N postgresql-x64-16 -D "C:\Program Files\PostgreSQL\16\data" -w | runservice -N postgresql-x64-18 -D "C:\Program Files\PostgreSQL\18\data" -w |
| Service dependencies | RPCSS; no registered dependent Windows services | RPCSS; no registered dependent Windows services |
| Postmaster PID / actual port | 7232 / 5432, confirmed by postmaster.pid and listener | 1328 / 5433, confirmed by postmaster.pid and listener |
| Data-directory bytes | 365,000,019 (~348.1 MiB) | 58,741,834 (~56.0 MiB) |
| Logs / WAL on disk | ~7.25 MiB / 80 MiB | ~8.9 KiB / 32 MiB |
| Process tree snapshot | 10 postgres processes; 86.95 MiB summed working set; 40.07 MiB private bytes | 10 postgres processes; 21.02 MiB summed working set; 31.86 MiB private bytes |
| 5.02-second CPU sample | 0.0000 CPU-second measured delta across stable observed PIDs | 0.0000 CPU-second measured delta across stable observed PIDs |
| Observed client sockets | No established clients in instantaneous TCP sample | No established clients in instantaneous TCP sample |
| Configured application clients | VALRYDE API -> loopback:5432/valrydedb; SeeFix agents -> loopback:5432/seefixdb | No application client established by inspected configs |
| Database catalog / SQL workload | Authentication unavailable; NOT VERIFIED | Authentication unavailable; NOT VERIFIED |

Sources for configured dependencies: nonsecret endpoint fields only from C:\Development\valryde\valryde-api\.env and C:\Development\seefixmanagement\seefix-agents\.env. SeeFix API configuration targets remote seefixdb, not proof of a local-instance dependency. No connection strings, passwords, usernames or application data were copied into documentation. These configurations prove intended destinations, not current successful connections. No service dependency, short CPU inactivity, small directory or absent client socket establishes that an instance is unused. Intermittent, remote, interactive and scheduled clients remain unknown.

## Follow-up: memory and storage
- Available memory samples: 1001 / 1046 / 907 MiB, later 467 MiB, latest 1719 MiB. Installed memory remains 15.69 GiB. Significant fluctuating pressure; not an adequate startup margin.
- Commit: initial 31.37–31.50 billion bytes (~29.2–29.3 GiB) / 42.13 billion bytes (~39.24 GiB), 74%; latest ~28.65 GiB, 73% counter value. Not commit exhaustion.
- PagesInput/sec 1468 / 312 / 10039 and PageReads/sec 229 / 75 / 1891 in initial short samples; latest both zero. These include hard faults from mapped files as well as paging; they do not independently prove sustained pagefile thrashing.
- Pagefile: 24,108 MiB allocated; 2,880 MiB current use; 6,039 MiB peak.
- Largest observed consumers by summed private bytes: Chrome 6194.4 MiB (working set 4874.8); ChatGPT 2225.2 MiB (1731.5); VS Code 1767.4 MiB (1749.7). Aggregate working sets can double-count shared pages; private bytes are committed address space, not resident RAM. PostgreSQL measurements above do not include all kernel/cache costs and should not be subtracted from RAM as exact savings.
- Latest free C: space: 50.58 GiB, down from initial 50.82. No additional fixed disk available in inventory. A bounded simulator trial is feasible within the proposed budget in POSTGRESQL_CONFIGURATION.md; sustained telemetry/retention/backups are not capacity-certified.
- No process was terminated, memory setting changed or service restarted.

## Follow-up: backup evidence
- pg_dump and pg_basebackup binaries available for 16.3 and 18.6.
- C:\Development\seefixmanagement\seefix-db contains seven matching dump files: three zero-byte files (not usable backups) and four nonempty archives, 325,485–377,869 bytes, dated October 16–17, 2026.
- All four nonempty archives passed pg_restore --list with exit 0. Latest: prod-backup-20261017-000107.dump; header says seefixdb, CUSTOM, 470 TOC entries, source/dumper version 18.6. No object names/data output. Header/version do not establish which host supplied the backup or whether local 16/18 is covered. Restore/integrity and off-host copy remain NOT VERIFIED.
- A 2024 SQL backup for an unrelated application exists in Downloads; it is not evidence of PostgreSQL coverage.
- Scheduled-task action inspection found built-in Windows tasks only, no directly identified pg_dump/pg_basebackup action. Scripts, external schedulers, other paths or remote backups were not exhaustively excluded.
- archive_mode resolves off in each on-disk configuration; no explicit archive_command found. A live data directory is not a backup; absence of backup_label/manifest in it is not proof that no external backup exists.


## Workspace migration and resumed read-only check — 2026-10-20
Canonical location is now C:\Development\valryde\valryde-infra; prior operational root is retained unchanged as rollback-only. Actual commands/read access verified from new location after copy/hash checks. Both PostgreSQL services remain Running/Auto; listeners retain PIDs 7232/1328 on broad 5432/5433; no listener on 5434/8082. Snapshot at 01:54 +08:00: 1658 MiB available, 31,264,428,032 committed bytes / 42,129,068,032 limit (74% counter), PageReads/sec 1058, C: 50.58 GiB free. No service/data/config changes or database authentication. These short samples do not close memory, backup or catalog-workload gates.

## Accepted migration; successful new-workspace assessment session; authorized deployment preflight
- Migration ACCEPTED by Tech Lead. Entire current assessment executed from the new canonical workspace. Existing PG16/18 remain Running/Auto with original service paths/identities and listeners; no Traccar installation/service found.
- At 02:03 there were three Established IPv6-loopback connections to port 5432 owned by PID 7992, confirmed as PostgreSQL 16 pgAdmin 4's Python runtime. This is observed client evidence beyond intended .env targets. Database/user/query identities still require approved DB authentication; pgAdmin process existence does not authorize session/cookie extraction or UI access.
- At 02:04 existing PG16 tree: 10 processes, ~39.97 MiB private / 87.12 MiB summed working set. PG18 tree: 10 processes, ~31.86 MiB private / 21.01 MiB summed working set. Summed working sets can double-count shared pages. Earlier short idle CPU sample remains historical; active workload is not certified.
- Available RAM initially 2266–2295 MiB, 72% commit; package-stage preflight later 1634–1646 MiB, 74% commit, PageReads/sec 0/3/11. No sustained-load conclusion from short samples; startup budget unmet. No unrelated processes terminated.
- Disk after staging ZIP (~179 MiB) and extracted EXE (~180 MiB): 49.83 GiB free. Projected remaining after additional conservative 17 GiB development budget: 32.83 GiB, exceeding required 20 GiB reserve. Sustained telemetry/restore capacity still needs measurement.
- Existing default pgpass/PGPASSWORD/PGPASSFILE/PGSERVICE not available. Catalog/workload SQL marked AUTHENTICATION_REQUIRED and not retried. No production credentials extracted.
- Exact cleanup target resolved to C:\VALRYDE-INFRA. Original 10 files remain unchanged and now also have exact SHA-256-verified source-originals backups under backups/workspace-migration/20261020-015350. No unique original content found solely in old folder. No old-path service/task/selected config/readable agent-command references found except the probe itself; app listing showed current active chat at C:\Development\valryde and no old-workspace cwd among 30 listed chats. One active codex-windows-sandbox-service.exe command line is inaccessible and application/session coverage is incomplete. Full no-active-reference condition cannot be certified; old directory PRESERVED, not deleted. No elevation to inspect it.

## Preflight recovery check — 2026-10-20 02:20 +08:00
Available RAM 2114/2127/2100 MiB, 73% commit; target stays 4096 MiB. Chrome/ChatGPT/VS Code summed working sets ~4149/1480/1037 MiB. No app terminated; owner asked to save work and close unused Chrome then VS Code windows. Token non-elevated; UAC enabled; RunAs supported. Microsoft documents Start-Process -Verb RunAs for legitimate Windows elevation. Await owner action before memory recheck/UAC. See PREFLIGHT_RECOVERY.json. No runtime changes.


## Actual PostgreSQL deployment — 2026-10-20 02:26 +08:00
POSTGRESQL_READY: new valryde-traccar-postgresql Running/Auto, NetworkService, C:\ProgramData\VALRYDE\TraccarPostgreSQL\data. PostgreSQL 18.6, loopback-only 127.0.0.1:5434, traccar_db owned by restricted traccar_svc (connection limit 5). 64 MiB shared buffers, 20 connections, work_mem 4 MiB, maintenance 32 MiB, SCRAM only. Authenticated role/DB survived controlled new-service restart. Elevated preflight passed; ~6101 MiB available after DB stage. No existing instance/config/data changed. See POSTGRESQL_INSTALLATION.json. Secrets are protected outside documentation; no values recorded.

## Verified final DEVELOPMENT state — 2026-10-20 02:38 +08:00

Current verified DEVELOPMENT state (2026-10-20 02:38 +08:00): PG18.6 and Traccar6.16.0 Running/Auto as NetworkService, only 127.0.0.1 ports 5434/8082/5055. Bundled Temurin25.0.4.1, JDBC42.7.13; 51 tables, 2 synthetic fixtures, 12 positions, 0 events. Final memory 5589 MiB available and disk 49.11 GiB free. Existing PG16/18 remain unchanged. Exactly two physical devices expected initially, zero installed. Production Vultr Shared CPU/Linux is planning-only, no capacity claim. See FINAL_SERVER_VERIFICATION.json and LINUX_VULTR_MIGRATION_HANDOFF.md.

## Service metadata — 2026-10-21 01:10 +08:00
Dedicated database display name: VALRYDE Traccar - PostgreSQL 18 (Development), internal name valryde-traccar-postgresql. Server display name: VALRYDE Traccar - Server (Development), internal name traccar. Descriptions explain purpose, localhost endpoints, database separation/dependency and development-only scope. Metadata applied/read-back verified through normal UAC; both Running/Auto with same PIDs, no restart. Startup, identity, binary paths, dependency and recovery unchanged; existing PG16/18 untouched. Original metadata in SERVICE_METADATA_BEFORE.json; actual result SERVICE_METADATA.json. Future bootstrap invokes shared metadata helper.

