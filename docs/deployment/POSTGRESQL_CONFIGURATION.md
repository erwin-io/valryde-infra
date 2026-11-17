# PostgreSQL configuration

## 2026-10-21 Windows MVP read-only checkpoint

Read-only traccar_svc transaction confirmed PostgreSQL18.6/traccar_db on127.0.0.1:5434,51tables/2devices/12positions/0events,shared_buffers64MB,max_connections20,role connection limit5 and no superuser/createDB/createRole/replication. No DB/config/role changes or cluster restart.

See [current Windows audit](WINDOWS_MVP_VALIDATION_REPORT.md) and [new evidence](evidence/windows-mvp-20261021/). Prior entries below retain their historical scope. No running infrastructure was changed.

Current state: INSTALLED / VERIFIED — DEVELOPMENT ONLY. PostgreSQL 18.6 new service valryde-traccar-postgresql Running/Auto on 127.0.0.1:5434, traccar_db/traccar_svc, 64 MiB shared buffers/max connections 20. Restart and protected backup/isolated restore verified. Earlier blocked/proposed sections are historical, superseded by final evidence below.

Existing 16.3 cluster: data under C:\Program Files\PostgreSQL\16\data; configured port 5432, listen_addresses='*', max_connections=100, shared_buffers=128MB. SCRAM loopback entries plus scoped non-loopback entries for an unrelated database.
Existing 18.6 cluster: data under C:\Program Files\PostgreSQL\18\data; configured port 5433, listen_addresses='*', max_connections=100, shared_buffers=128MB. Observed HBA entries are loopback SCRAM. File inspection is not proof of authenticated active settings; SHOW queries were not run.
No existing database/role inventory was obtained; do not infer that either cluster is empty.

Proposed dedicated instance:
- Reuse verified PostgreSQL 18.6 binaries; no new PostgreSQL binary installer currently needed.
- New data directory C:\ProgramData\VALRYDE\TraccarPostgreSQL\data, outside both existing clusters.
- New Windows service valryde-traccar-postgresql with automatic startup, bounded restart recovery and a restricted service identity; approve local account creation/ACL/service registration.
- Port 5434, listen_addresses='127.0.0.1'; SCRAM-SHA-256; no trust authentication or LAN HBA rules.
- New traccar_db owned by traccar_svc, LOGIN / NOSUPERUSER / NOCREATEDB / NOCREATEROLE / NOREPLICATION. DB/schema ownership permits Traccar schema lifecycle without cluster admin.
- Restrict PUBLIC DB access, allow only required administrative and application roles through loopback HBA. No VALRYDE migrations or PostGIS needed here.
- Initial max_connections=40, shared_buffers=128MB; provisional Traccar pool 10, subject to installed-version validation and measured capacity.
- Fresh admin and service secrets generated privately; protected non-repository storage and restricted JDBC XML ACL. Never emit password values or command-line credentials.
- Inspect binary release/source provenance before reuse; binary version alone does not establish supply-chain authenticity.

After approval: recheck resources/port/path collisions; provision dedicated cluster; inspect HBA/config; authenticate with psql using private secret input; SELECT version(), current_database(), current_user, inet_server_addr(), inet_server_port(); SHOW listen_addresses; verify role flags, dedicated schema and Windows listener. Record results, then controlled restart/persistence.
All those deployment checks: NOT_TESTED.

Sources reviewed 2026-10-20:
- [PostgreSQL 18 connection settings](https://www.postgresql.org/docs/18/runtime-config-connection.html)
- [PostgreSQL 18 HBA](https://www.postgresql.org/docs/18/auth-pg-hba-conf.html)
- [PostgreSQL 18 pg_ctl, including Windows service registration](https://www.postgresql.org/docs/18/app-pg-ctl.html)
- [Official Windows installer guidance](https://www.postgresql.org/download/windows/)

## 2026-10-20 01:49 +08:00 — Follow-up comparison

Read-only on-disk resolution using each version's postgres.exe -D <existing-data> -C <setting> returned: shared_buffers=16384 8-KiB blocks (128 MiB), max_connections=100, work_mem=4096 KiB (4 MiB per operation), maintenance_work_mem=65536 KiB (64 MiB), effective_cache_size=524288 8-KiB blocks (4 GiB planner estimate, not reserved allocation), archive_mode=off, max_wal_size=1024 MiB. Paths resolve to each existing data directory's postgresql.conf and pg_hba.conf. This command prints and exits; no server start or single-user mode occurred. It is on-disk configuration evidence, not SQL verification of live session/role overrides or startup arguments. work_mem can multiply across operations/connections; connection count is a ceiling, not preallocated work_mem times 100.

| Approach | Incremental overhead | Risk/interference | Loopback constraint | Assessment |
|---|---|---|---|---|
| traccar_db in existing PG16:5432 | No extra cluster buffers/background processes; new connection/query costs | Known configured VALRYDE/SeeFix clients share instance restart, I/O, WAL and failure domain | Existing instance listens on all interfaces; cannot certify strict loopback-only without changes or reviewed per-DB HBA alternative | Avoid; it has established application dependencies |
| traccar_db in existing PG18:5433 | Lowest cluster overhead; same new session/query costs | Ownership/catalog/periodic workloads unknown; shared maintenance/failure domain | Existing all-interface listener; changing binding requires separate approval and controlled restart after dependency audit | Preferred resource-saving candidate only if audit proves safe and loopback change is approved; NOT READY |
| Dedicated PG18 cluster:5434 | Additional proposed 128 MiB shared buffers plus background/WAL/session overhead; not a fixed 128 MiB total | No changes/restarts to existing clusters; independent service/schema/recovery; still shares host RAM/disk and PG18 binaries | Can bind only 127.0.0.1 from first start | Lowest interference and cleanest strict-loopback design under current evidence, but ON HOLD for memory/backup/service approval |

Recommendation: keep PG16 untouched. There is no evidence-based basis to declare PG18 unused or authorize its repurposing. Under the current strict loopback-only requirement and prohibition on changing existing instances, a separate 5434 cluster is the clearest isolated design, conditional on sufficient RAM and recovery preparation. Reuse of PG18 may become the lower-overhead final choice after a narrowly scoped authenticated inventory and confirmed absence/compatibility of existing dependencies, followed by approval for loopback binding and restart. Do not select/install either option merely from a small directory or momentary idle sample. No deployment approval requested until these gates are resolved.

## Capacity budget (proposal; not a measured workload forecast)
Latest free disk: 50.58 GiB. Reserve 20 GiB for Windows/other applications. Proposed bounded simulator allowance: 2 GiB package/runtime + 4 GiB DB including indexes + 2 GiB logs + 4 GiB local backup staging + 5 GiB WAL/temp/maintenance/restore headroom = 17 GiB, leaving ~13.58 GiB unallocated beyond reserve. These are operating budgets, not automatic quotas or guarantees; no limit/purge has been applied. Use an off-host backup copy and monitor growth; do not accumulate seven daily/four weekly full dumps blindly on C:.
30-day continuous capacity needs actual device count, reporting rate, bytes per persisted fix/index/WAL, retention, backup compression and restore peak. Illustratively, one device every 10 seconds yields 259,200 fixes/30 days; at an assumed 2 KiB per stored fix, ~0.49 GiB/device before WAL/logs/backups. 100 such devices would approach 49.4 GiB for that assumption alone. No production-size sufficiency claim is possible from free space alone. Confirm installation staging/restore peak before approval.
Memory: latest 1719 MiB available, with observed lows of 467 MiB. Hold new runtime startup; proposed trial gate remains >=4 GiB available across repeated samples under normal foreground workload, then measured Traccar/DB load. This is a local safety budget, not a vendor minimum. No existing app/process termination authorized or performed.

## Specific database checks still gated by authentication
Both initial psql -X -w loopback probes failed with no password supplied; no SQL executed. No default pgpass, inherited PGPASSWORD, PGPASSFILE or PGSERVICE was configured. No password guesses, credential extraction, HBA edits, single-user bypass or elevation attempted. Later direction is Windows-only until a specific approved metadata check requires authentication.

Prepared [POSTGRESQL_READONLY_AUDIT.sql](POSTGRESQL_READONLY_AUDIT.sql) for each instance. It selects database names/sizes, live settings, grouped client activity (no query text), transaction/block/write counters and nonsecret role flags. Run workload counters twice later to calculate rates; one cumulative value does not establish current load. No application tables are selected.

Intended account: temporary infra_audit_ro on each instance, or an existing DBA account executing only this script and returning sanitized results. Minimum requested scope: LOGIN + CONNECT on postgres, normal catalog access, and pg_read_all_stats membership only for cross-role activity/statistics and database-size visibility. No SUPERUSER, CREATEDB, CREATEROLE, REPLICATION, pg_read_all_data, table DML, file/program execution or service privileges. DBA must check inherited/PUBLIC permissions before describing an account as restricted. Use explicit READ ONLY transaction and statement timeout. pg_read_all_stats exposes broader metadata including query text to its holder even though this script omits it; an owner/DBA-run sanitized report avoids granting that visibility to the agent. No role has been created and no credentials are requested in chat.

Without that access: cannot confirm actual database catalog/collisions, role ownership, per-DB size, all live/periodic clients, transactions/autovacuum/query workload, server-applied overrides or connection headroom. Endpoint config proves destinations only. Backup source/coverage also needs operator provenance or a later approved restore comparison. These gaps are material to reusing an existing instance.

[PostgreSQL postgres -C behavior](https://www.postgresql.org/docs/18/app-postgres.html) · [Resource settings](https://www.postgresql.org/docs/18/runtime-config-resource.html) · [Statistics](https://www.postgresql.org/docs/18/monitoring-stats.html) · [Predefined roles](https://www.postgresql.org/docs/18/predefined-roles.html)

## Final topology and execution decision — 2026-10-20 02:07 +08:00
- Option A (dedicated DB in an existing cluster) saves a separate cluster's shared-memory/background-process overhead. PG16 already has configured VALRYDE/SeeFix clients and now three observed pgAdmin loopback connections. PG18 ownership/catalog/workloads remain AUTHENTICATION_REQUIRED. Both listeners are all-interface; sharing one would retain a shared failure/maintenance/I/O domain, and enforcing instance-level loopback would require touching an existing service/configuration. Not selected.
- Option B (NEW cluster using existing PG18.6 binaries on 127.0.0.1:5434) is selected by final owner authorization. It isolates roles/schema/startup/recovery and permits loopback binding without modifying either existing instance. Costs: extra buffer/background/session/WAL overhead and separate backup/maintenance responsibility; same host/disk and shared binary update lifecycle remain common dependencies. It has the lowest interference with existing applications under the approved security constraints.
- Planned names/paths remain valryde-traccar-postgresql and C:\ProgramData\VALRYDE\TraccarPostgreSQL\data. Reserved new database traccar_db; role traccar_svc; credentials generated only during approved bootstrap and stored privately. At preflight the data path, service names and local TCP 5434 were unused; existing data paths will not be reused.
- Conservative proposed new-cluster settings: shared_buffers=128MB, max_connections=30, work_mem=4MB, maintenance_work_mem=32MB; Traccar pool initially 5, JVM cap initially 512 MiB, subject to release/runtime validation. These supersede earlier provisional 40 connections/pool 10. Heap is not total Java RSS; check resident growth and availability after each new stage before starting the next. No settings applied.
- 02:07 preflight: 1634/1641/1646 MiB available, 74% commit; 49.83 GiB disk free and projected 32.83 GiB after 17 GiB development allowance; no port/service collisions. Local 4096 MiB startup safety budget unmet. No service/cluster started. Re-run scripts/Test-DeploymentPreflight.ps1 after headroom and legitimate administrative token are available; do not close other apps automatically.
- Existing database catalog/roles/per-DB size/cross-role activity/workload rates are AUTHENTICATION_REQUIRED. Prepared SQL remains unexecuted; no credential extraction, retry guessing or permissions change. These are existing-instance assessment limitations, not a reason to block the selected independent cluster once its own preflight passes.
- Existing pg18 postgres/initdb/pg_ctl binaries are version 18.6 and Authenticode NotSigned; hashes recorded in test evidence. Existing-binary reuse is explicitly owner-authorized; no claim of publisher-signature verification.


## Actual PostgreSQL deployment — 2026-10-20 02:26 +08:00
POSTGRESQL_READY: new valryde-traccar-postgresql Running/Auto, NetworkService, C:\ProgramData\VALRYDE\TraccarPostgreSQL\data. PostgreSQL 18.6, loopback-only 127.0.0.1:5434, traccar_db owned by restricted traccar_svc (connection limit 5). 64 MiB shared buffers, 20 connections, work_mem 4 MiB, maintenance 32 MiB, SCRAM only. Authenticated role/DB survived controlled new-service restart. Elevated preflight passed; ~6101 MiB available after DB stage. No existing instance/config/data changed. See POSTGRESQL_INSTALLATION.json. Secrets are protected outside documentation; no values recorded.

## Verified final DEVELOPMENT state — 2026-10-20 02:38 +08:00

Actual final dedicated cluster: PG18.6, valryde-traccar-postgresql Running/Auto/NetworkService, only 127.0.0.1:5434. traccar_db owned by traccar_svc (no superuser/createdb/createrole, connection limit5). Applied shared_buffers64MiB/max_connections20/work_mem4MiB/maintenance32MiB; SCRAM-only. New data C:\ProgramData\VALRYDE\TraccarPostgreSQL\data. 51 schema tables and 12 synthetic positions verified after controlled restart. Protected custom dump restored 4/4 snapshot fixes into retained separate traccar_restore_check; source later grew to12. See POSTGRESQL_INSTALLATION.json and RECOVERY_VERIFICATION.json. Off-host/automated backup and production retention remain undecided. Original two clusters untouched.

## Service metadata — 2026-10-21 01:10 +08:00
Dedicated database display name: VALRYDE Traccar - PostgreSQL 18 (Development), internal name valryde-traccar-postgresql. Server display name: VALRYDE Traccar - Server (Development), internal name traccar. Descriptions explain purpose, localhost endpoints, database separation/dependency and development-only scope. Metadata applied/read-back verified through normal UAC; both Running/Auto with same PIDs, no restart. Startup, identity, binary paths, dependency and recovery unchanged; existing PG16/18 untouched. Original metadata in SERVICE_METADATA_BEFORE.json; actual result SERVICE_METADATA.json. Future bootstrap invokes shared metadata helper.

