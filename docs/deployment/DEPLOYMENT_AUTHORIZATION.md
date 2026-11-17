# Development deployment authorization

Owner authorization received 2026-10-20 (+08:00), titled "FINAL OWNER DEPLOYMENT AUTHORIZATION". This supersedes the prior deployment-approval hold. Topology is final: a NEW independent PostgreSQL 18.6 cluster on ERWIN, 127.0.0.1:5434 only, traccar_db and a restricted database role, plus compatible official Traccar as a managed Windows service. Existing PostgreSQL 16/18 clusters and VALRYDE application DB remain untouched.

Standing authorized scope: dedicated directories, package download/verification, isolated database/role/configuration, new services with automatic startup, start/restart only new services, private REST/socket tests, synthetic devices/telemetry, non-destructive recovery tests, verification scripts and documentation. Do not ask again for routine steps within this scope after OS privileges are legitimately granted.

Mandatory resource preflight: sufficient RAM/commit headroom, >=20 GiB remaining after projected install/test storage, free 5434, distinct data paths and unique service names, stage-specific rollback. No unrelated process termination. Stop installation if unsafe. Administrative execution must be legitimately granted; authorization does not elevate the current token or permit bypassing UAC.

Forbidden: public/LAN service exposure, existing PostgreSQL changes/restarts, permission/authentication bypass, production deployment, application DB changes, destructive resets or cluster deletion. No secrets in Git/docs; future generated development secrets belong in restricted local storage outside this workspace. Physical GPS remains OPERATOR_GATED.

Actual result at 02:07 +08:00: BLOCKED at preflight. Minimum sampled available RAM 1634 MiB versus previously documented 4096 MiB local safety budget; non-elevated token. Free disk 49.83 GiB, projected remainder 32.83 GiB after 17 GiB allowance, ports/service names available and dedicated data path absent. No installer or initdb/service registration executed. The 4 GiB threshold is a conservative local operational budget, not a PostgreSQL/Traccar vendor minimum. No apps were closed and no elevation attempted while the capacity gate failed.

Safe preparatory work completed: official release package staged/verified; release installer source reviewed; preflight and package verification scripts executed. Current blockers require resource headroom and legitimate Windows administrative execution, not another topology or routine deployment approval. Existing catalog inspection is AUTHENTICATION_REQUIRED, but existing-cluster login is not needed to create the separately authorized new cluster with newly generated credentials.

Preflight recovery directive accepted 2026-10-20 02:20 +08:00: retain 4096 MiB target; owner manually closes unused apps; agent rechecks, then uses normal RunAs/UAC for specific reviewed installation helper and verifies actual elevation. Standing deployment authorization remains granted.


Execution checkpoint 2026-10-20 02:37 +08:00: resource/UAC gates passed, dedicated PG18.6 and Traccar6.16.0 installed and verified through real REST/socket/simulator/restart/backup-restore tests. Outcome SERVER_READY for DEVELOPMENT ONLY; PHYSICAL_GPS_PENDING. Production distinction and future Linux/Vultr handoff recorded; no production authorization inferred.

