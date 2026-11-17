# VALRYDE — Agent B Traccar Connectivity Handoff

## Secure delivery and real Bridge validation — 2026-10-21 17:21+ +08

**TRACCAR_INFRA_DPAPI_PROVISIONED**: owner approval executed; external service-only
CurrentUser-DPAPI artifact `%LOCALAPPDATA%\VALRYDE\Bridge\.env.bridge.dpapi` provisioned
for Erwin, explicit protected Erwin/SYSTEM file+directory ACL, exactly2runtime keys
TRACCAR_EMAIL/TRACCAR_PASSWORD, authorized decryption/reparse verification passed.
No bootstrap/admin/DB fields delivered to B. Prior pending-approval statements below
are historical. [Current plan/results](AGENT_B_WINDOWS_BRIDGE_VALIDATION_PLAN.md)
and [evidence](../deployment/evidence/dpapi-provisioning-20261021/).

CREDENTIAL_CONSUMPTION_VERIFIED and LIVE_BRIDGE_TEST_PASSED are separate B-owned
passes: real keepalive, one client-only reconnect/REST catchup, loopback health,
controlled client watchdog and graceful shutdown at testedf8722b1. No telemetry
injection/fresh-GPS/native event/durable13b/hardware claim. Postflight services/PIDs,
DBcounts2/12/0/privatebindings unchanged; no BridgeNode or8091listener remains;
artifact/privateACL retained and evidence log privacy scan passed. Actual different-user
logon/decryption NOT_RUN without approved second identity; CurrentUser/DACL checks
are not same-user or privileged-admin isolation. No permanent service/auto merge.


## Current Agent B support release — 2026-10-21

**TRACCAR_INFRA_AGENT_B_INTEGRATION_READY: provider verified; credential delivery pending owner method approval.**
Windows source audit accepted for its documented scope. Revalidation evidence in
[agent-b-support-20261021-104331](../deployment/evidence/agent-b-support-20261021-104331/):
unchanged services/private listeners; restricted account sees only2synthetic devices,
2latest positions,6history rows/device,empty events;two authenticated socket handshakes.
No account/device/history changes. Optional8091was free;firewall inspection denied.

The [current Bridge plan](AGENT_B_WINDOWS_BRIDGE_VALIDATION_PLAN.md) proposes only
`C:\Users\Erwin\AppData\Local\VALRYDE\Bridge\.env.bridge.dpapi`, containing2service
fields with Erwin/SYSTEM ACL, outside both repos. Source provisioner is PLAN_ONLY
by default, tested without private files; actual -Apply/provisioning awaits owner
approval. B must never open the full bootstrap bundle or treat the DPAPI blob as
a dotenv file. No credential delivery occurred. Existing account needs no mutation.
No added PR-merge gate for the owner-authorized bounded test; persistent service
requires implementation/live evidence acceptance. Prior historical handoff follows.


**Infrastructure readiness:** READY_FOR_AGENT_B_INTEGRATION — DEVELOPMENT/TESTING ONLY.  
**Server outcome:** SERVER_READY; PHYSICAL_GPS_PENDING.  
**Updated:** 2026-10-20 02:40 +08:00 (Asia/Singapore).  
**Canonical workspace:** C:\Development\valryde\valryde-infra.  
**Scope:** ERWIN laptop, exactly two expected initial physical GPS devices; currently zero installed hardware and two explicitly synthetic fixtures. No production fleet/public traffic or production capacity certification.

## 1. Observed environment

### 2026-10-21 Windows MVP read-only revalidation

Both services Running/Automatic, NetworkService; same service PIDs 14512/38452.
Dedicated listeners remain 127.0.0.1:5434/8082/5055. PostgreSQL 18.6 service-role
READ ONLY transaction confirmed 51 tables, 2 devices, 12 positions, 0 events.
The existing non-admin readonly/deviceReadonly/limitCommands integration account
sees only the two synthetic fixtures, 2 latest positions, 6 historical rows each
and empty JSON event arrays. Two authenticated socket handshakes passed. No
fresh pushes, keepalive, telemetry writes, account change or restart this session.
Current preflight RAM 1952–2035 MiB and about 45.01 GiB free disk supersede the
historical resource snapshot below. Fresh installation remains blocked/untested.

See [new evidence](../deployment/evidence/windows-mvp-20261021/),
[Windows audit](../deployment/WINDOWS_MVP_VALIDATION_REPORT.md) and
[Bridge 13a coordination plan](AGENT_B_WINDOWS_BRIDGE_VALIDATION_PLAN.md).
Agent B confirmed PR10 head dee206d, opt-in bounded native socket/keepalive test,
Node >=22.12 and health disabled by default. Provider checks do not certify B's
Bridge. No credentials delivered; existing service account is sufficient for
current fixtures, while any account change requires operator approval. Linux
runtime is deferred for MVP.

| Field | Actual value / evidence |
|---|---|
| Windows | ERWIN; Windows 11 Home Single Language x64, build 26200 |
| PostgreSQL | 18.6; new dedicated service valryde-traccar-postgresql, Running/Auto, NetworkService |
| Dedicated DB | traccar_db; restricted traccar_svc, NOSUPERUSER/NOCREATEDB/NOCREATEROLE, connection limit 5 |
| PostgreSQL endpoint | 127.0.0.1:5434 only; SCRAM; new C:\ProgramData\VALRYDE\TraccarPostgreSQL\data |
| PostgreSQL sizing | 64 MiB shared buffers, max connections 20; development settings only |
| Traccar | 6.16.0; Running/Auto service traccar as NetworkService; depends on dedicated PG service |
| Traccar install | C:\Program Files\Traccar; bundled Temurin 25.0.4.1; postgresql-42.7.13.jar |
| JDBC | org.postgresql.Driver; jdbc:postgresql://127.0.0.1:5434/traccar_db?sslmode=disable; protected config, no secret values here |
| Resource caps | Java Xms64m/Xmx512m, ActiveProcessorCount=2, DB pool 3, Netty boss 1/worker 2 |
| Clock | Singapore Standard Time, UTC+08; REST timestamps use ISO UTC |
| Final resource snapshot | 5908 MiB RAM available, 49.11 GiB disk free; laptop test conditions only |
| Existing PG16/18 | Preserved unchanged on broad 5432/5433 listeners; unrelated data untouched |

## 2. Verified private connection contract

All checks ran from the actual same Windows host planned for the Bridge. The existing Agent B adapter/long-running Bridge itself was NOT executed or deployed; these are real provider tests with an independent local test client.

| Field/check | Observed result |
|---|---|
| TRACCAR_BASE_URL | http://127.0.0.1:8082 — PASS |
| HTTP UI origin | HTTP200 at loopback origin; interactive browser login NOT_TESTED, REST login verified |
| POST /api/session | Form-encoded private credentials; authenticated user JSON — PASS |
| JSESSIONID | Cookie name/presence verified, value intentionally never logged — PASS |
| Service account | Non-admin, readonly=true, deviceReadonly=true, limitCommands=true; access to two synthetic fixtures — PASS |
| GET /api/devices | Both linked synthetic devices visible — PASS |
| GET /api/positions | Latest valid synthetic fixes and bounded historical queries — PASS |
| GET /api/reports/events | Accept application/json, HTTP200 JSON arrays; zero events observed — PASS for endpoint only |
| Socket URL | ws://127.0.0.1:8082/api/socket |
| Authenticated socket | Cookie-authenticated HTTP101 plus valid Sec-WebSocket-Accept — PASS |
| Socket pushes | Fresh position IDs above pre-run IDs for both fixtures, not cached initial messages — PASS |
| Auth boundary | Unauthenticated devices request rejected HTTP401 |
| Readonly write denial | POST /api/devices rejected HTTP400 with explicit permission SecurityException; forbidden fixture absent. Do not assume every permission denial is HTTP403 on this version |
| Restart recovery | Only new PG/Traccar restarted; fresh REST session/socket and persisted device/user/history plus new fixes verified — PASS |
| UI/API exposure | API 127.0.0.1:8082 and OsmAnd 127.0.0.1:5055 only; no public/LAN exposure configured |
| Remote TLS/VPN | NOT_CONFIGURED; loopback HTTP is development-only |
| Session expiry/backoff/load | NOT_TESTED by this infrastructure check; Agent B code owns bounded refresh/reconnect behavior |

### Secret provisioning boundary
Never copy passwords/cookies or the complete private store into this document, Git or client apps. Local bootstrap secrets are ACL-restricted and user-bound DPAPI at C:\ProgramData\VALRYDE\secrets\development.dpapi. The test tools decrypt only within the authorized local user context and never output values. This store also contains admin secrets: do NOT grant the future Bridge access to the entire store. Owner/Agent B must provision only the read-only service-account email/password into its approved private runtime environment (TRACCAR_EMAIL/TRACCAR_PASSWORD) for the actual Bridge identity. Credentials have NOT been delivered and no other chat was messaged. DPAPI does not migrate to Linux.

## 3. Synthetic GPS recipe and real evidence

Verified against installed Traccar 6.16.0: release OsmAndProtocol/decoder tests accept HTTP GET with id, lat, lon, timestamp, speed, bearing and hdop. Only OsmAnd is enabled locally; port 5055 is explicitly configured and observed, not inferred from a tracker model. speed is interpreted in protocol units (knots). This does not select a physical tracker protocol.

- Fixtures: VALRYDE-SIM-0001 (provider device ID 1) and VALRYDE-SIM-0002 (ID 2), named SIMULATED DEVELOPMENT. These provider IDs are evidence only, never a competing application mapping.
- Deterministic Cebu-area synthetic base: latitude 10.3157 / longitude 123.8854; second fixture offset +0.0005; moving step +0.0001. Runtime UTC epoch seconds; stationary speed 0, moving speed 10, bearing 90, hdop 1.
- Reproduce only against this isolated development installation: python scripts/Test-TraccarDevelopment.py --phase after-restart from workspace. The tool uses the existing protected local secret store; never pass secrets on CLI. This invocation sends more synthetic fixes and checks current persistence; it does NOT itself restart Windows services.
- Stationary/moving ingest, valid latest REST, historical retrieval and fresh socket push: PASS for both fixtures. Latest verified IDs 11/12 versus pre-run 7/8; two fresh fixes per fixture in that run. SQL independently confirmed 12 total positions, 2 synthetic devices and 0 events. No unauthorized fixture created.
- Malformed/stale/out-of-order, physical disconnect/cellular behavior and sustained load: NOT_TESTED. No GPS installation/mapping/vehicle activation records created in VALRYDE.
- Physical GPS/IMEI/SIM/APN/firmware/public device reachability: OPERATOR_GATED; no hardware installed.

## 4. Persistence, backup and operations

Both new services are automatic with bounded failure restart actions; actual controlled restarts passed. Windows host reboot, lid/power-loss and unattended host recovery remain NOT_TESTED. Do not restart unrelated existing services.

A protected local custom-format dump was created outside workspace: C:\ProgramData\VALRYDE\backups\traccar-development-20261020-023108.dump (91,168 bytes). SHA-256 b30f053461245010d2ed0dfcf44d4740935c7a9b758d21e46394e15989daedc1. It was restored into retained traccar_restore_check in the NEW cluster; 4/4 synthetic snapshot positions matched. Later simulation increased source to 12; that is expected and not backup inconsistency. Original DB was not overwritten. No database dump or secret is in this workspace. Off-host copy, automated schedule/retention and production recovery objectives remain undecided.

Sources: POSTGRESQL_INSTALLATION.json; TRACCAR_INSTALLATION.json; TRACCAR_RECOVERY.json; TRACCAR_SIMULATOR_baseline.json; TRACCAR_SIMULATOR_after_restart.json; RECOVERY_VERIFICATION.json; FINAL_SERVER_VERIFICATION.json under ../deployment/.

## 5. Ownership and frozen contract boundaries

Agent A auth/fleet/GPS approval mappings and effective-route resolution stay frozen. Agent B owns Bridge code/schema/latest-state/normalization/reconnect and client realtime; infrastructure testing did not change any API/application schema or deploy a Bridge. Provider uniqueId remains the mapping identity; approved active device/jeepney and Agent A workflow must govern real tracking. Use TransitService.resolveEffectiveRouteDirection(); no route-precedence or freshness/compliance/Pusher contract changes.

Historical Agent A PR1 and Agent B REST PR4 acceptance references in the original handoff were not reverified on GitHub during this server deployment. Verify the actual accepted code/contract head before code integration. Infrastructure SERVER_READY is not Tech Lead acceptance of all B checklist IDs 12–21 or F hardware IDs 68–71.

## 6. Evidence chronology and remaining actions

- 01:39–01:49 +08:00: real Windows/PG/config/firewall/resource discovery; initial Traccar state unverified, existing SQL AUTHENTICATION_REQUIRED.
- 01:53–01:56: workspace migrated/hash-verified, subsequently owner-accepted; original workspace preserved because full no-active-reference cleanup condition remains unproven.
- 02:07: resource/admin preflight blocked; verified official release staged.
- 02:21–02:25: owner manually closed unused apps; normal UAC verified admin token; preflight passed; dedicated PostgreSQL/role/restart passed.
- 02:27–02:29: Traccar/JDBC/schema installed; restricted identity override-directory ACL error corrected only in new install; private service verified.
- 02:29–02:33: actual session/REST/socket and two synthetic fixtures; backup/restore and new-service restart; HTTP400 permission-denial test assumption corrected; freshness checks strengthened; corrected real post-restart tests passed.
- Final: SERVER_READY for local DEVELOPMENT, PHYSICAL_GPS_PENDING; no production capacity certification, public traffic, hardware activation or Bridge deployment.

Next: Agent B reviews this private interface and provisions service-only runtime secrets; test its accepted adapter/Bridge from this host. Agent F/operator later benches exactly two real devices. Future production is Vultr Shared CPU VM/Linux preferred, specifications/network/retention/backups undecided; see ../deployment/LINUX_VULTR_MIGRATION_HANDOFF.md. No Vultr provision performed.

Service metadata update 2026-10-21 01:10 +08:00: Windows display names are now VALRYDE Traccar - PostgreSQL 18 (Development) and VALRYDE Traccar - Server (Development). Internal names valryde-traccar-postgresql / traccar, endpoints, accounts and runtime remain unchanged; no restart. See SERVICE_METADATA.json for before/after proof.

## Cross-platform source organization — 2026-10-21

The existing ERWIN endpoint/authentication/ownership contract above is unchanged.
New OS source profiles live under config/windows and config/linux; categorized
entry points live under platforms/windows and platforms/linux. Shared configuration
and REST/socket/synthetic checks live under scripts/validate. See
[architecture/configuration](../architecture/CONFIGURATION.md) and
[cross-platform implementation evidence](../deployment/CROSS_PLATFORM_IMPLEMENTATION_REPORT.md).

Ubuntu24.04 x86_64 implementation has offline checks only; no Ubuntu server, Vultr
resource, new credentials or Bridge runtime was provisioned. Linux observations must
be collected on an approved test host before replacing any observed Windows values.
TRACCAR_BASE_URL/TRACCAR_EMAIL/TRACCAR_PASSWORD and private session/socket behavior
remain the existing Agent B interface. Bridge secrets must be separately provisioned
for its runtime identity; never grant it the complete admin bootstrap bundle.
Agent B's next implementation stage is deferred until the cross-platform review
checkpoint is accepted by the Tech Lead. No Agent B source/status/contract changed.

