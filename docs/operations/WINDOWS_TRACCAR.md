# VALRYDE Windows Traccar runbook

## Verified setup

On 2026-12-17 the existing `traccar` and `valryde-traccar-postgresql` services were both Running and configured for automatic startup. Traccar 6.16.0 returned HTTP 200 on `127.0.0.1:8082/api/server`. Its JDBC configuration pointed to dedicated loopback PostgreSQL 18.6 on port `5434`. An authenticated `SELECT 1` with read-only transactions passed using Traccar's configured role. No service was installed, restarted, reconfigured, or duplicated to perform these checks.

The installed live Traccar configuration is under `C:\Program Files\Traccar\conf\traccar.xml`. Neither the real XML nor PostgreSQL's data directory belongs here. Keep credentials, service-account material, private configuration, backup archives, and raw logs outside Git.

## Operate the same services

- If both services are running, leave them running. Do not start a second Traccar or PostgreSQL process.
- If a service is intentionally stopped and you are authorized to bring the deployment up, use Windows Services. Start `valryde-traccar-postgresql` first, wait until it is running, then start `traccar`. Do not substitute a different PostgreSQL service.
- Run `Test-DevelopmentServices.ps1` from this repo afterward. If it reports unhealthy, inspect the local service status and logs before changing anything. A healthy local endpoint is not proof of live GPS ingestion, app persistence, or access from the public internet.

## Recovery limits

The checked-in Windows JSON is a template with provisioning disabled. Use the original archive for historical installer/backup guidance only. Before a rebuild, confirm versions, package hashes, service identities, private configuration, and fresh backups. Restore and validate a backup into an isolated database before any cutover; do not test restore on the running database. No fresh-host reinstall or restore drill was performed for this recovery.

## Realtime boundary

Traccar's authenticated WebSocket and REST interfaces are private inputs to the
standalone Tracking Bridge. Keep the worker on a separately managed host and give
it only the provider scope and application database write permissions it needs.
The worker commits tracking state before the separate VALRYDE API WebSocket
gateway can detect a new revision. All app clients use the VALRYDE gateway and
REST snapshots; never expose the Traccar socket or service credentials to them.
This runbook does not configure or certify a hosted client gateway.
