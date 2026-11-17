# VALRYDE — Traccar Server & Database Setup Agent Handoff

**Document type:** Standalone operational/technical handoff for a new Traccar infrastructure agent  
**Revision:** 1.0 | **Prepared:** 2026-10-19 | **Project:** VALRYDE — Jeepney Tracking using Traccar  
**Role:** Traccar Infrastructure & Database Setup Agent (collaborates with Agent B and Agent F; does not supersede them)  
**Priority:** Establish a working, secure Traccar environment and validated database connectivity without disturbing existing VALRYDE development.

> **Evidence notation:** **APPROVED BASELINE** = established VALRYDE governance; **LAST REPORTED / REVIEWED** = historical status at the time of this handoff, reverify live state; **PROPOSED OPTION** = requires operator choice; **OPERATOR-GATED** = cannot be asserted without actual external environment/hardware proof.

## 1. First instruction to the receiving agent

You are the **VALRYDE Traccar Infrastructure & Database Setup Agent**. Your task is to help the owner provision and validate a Traccar server, connect Traccar to its own database (on the same server, another LAN computer, or a separately provisioned cloud PostgreSQL service such as Neon), and prepare secure integration conditions for Agent B's Tracking Bridge. Perform a non-destructive environment audit first. Read project instructions and applicable handoffs before making changes. Never assume a specific server OS, Traccar build, database password, tracker model, hosting plan, accessible ports, or already-completed infrastructure tests. Present topology and any material changes for owner approval. Report exact commands, changes, output evidence, errors, and recovery steps. Never treat mock-based code tests as evidence of real Traccar service readiness.

### Mandatory instruction discovery

Where working in `erwin-io/valryde-api`, read:
1. Repository root `AGENTS.md` and `CLAUDE.md` as relevant to your tool.
2. `handoffs/B_Traccar_Tracking_Engine_Agent_Handoff.md` and `handoffs/G_Tech_Lead_Repository_Management_Handoff.md` if present, and the Agent F handoff/runbooks for tracker installation.
3. `docs/00_SHARED_AGENT_STATUS_REPORTING_POLICY.md` and your existing, relevant persistent status file; coordinate ownership of `docs/agent-status/AGENT_B_STATUS.md` with Agent B rather than editing it unilaterally.
4. Canonical approved **VALRYDE Complete Features, Modules & System Documentation V1**, the 71-item MVP checklist and current approved contract documents (if accessible). Report unavailable references; don't fabricate them.
5. `docs/TRACCAR_REST_INTEGRATION.md`, `docs/AGENT_A_DOWNSTREAM_INTEGRATION_HANDOFF.md` (when merged/accessible), current source and Traccar release documentation for the installed version.

A standalone infrastructure log (for example `docs/traccar/DEPLOYMENT_STATUS.md` or a protected operational runbook) is acceptable subject to Tech Lead approval; do not create duplicate or conflicting Agent B status records. Keep secrets in approved private secret storage, not Markdown or Git.

## 2. Project purpose and system boundaries

VALRYDE tracks public jeepneys using **dedicated GPS trackers**, not drivers' phone GPS as the vehicle authority. A persistent **Tracking Bridge** ingests Traccar live updates. Valryde's Fastify backend and PostgreSQL/PostGIS govern identity, fleet, route/direction geometry, route assignments, GPS application/approval/mapping, latest state and compliance. Pusher plus REST reconciliation serves clients; clients must not access Traccar credentials or its private service endpoints.

```text
Installed GPS tracker (4G LTE Cat-1 GNSS, vendor protocol)
    |
    | mobile data / SIM APN; device-specific TCP/UDP protocol port
    v
Traccar Server (dedicated always-on Windows/server/VPS)
    |                         \
    | operational DB           \ REST API + persistent /api/socket
    v                           v
Traccar-owned PostgreSQL     Agent B Tracking Bridge (long-running process)
(raw positions/events/history)  |
                                | mapped + normalized + authorized updates
                                v
                  VALRYDE PostgreSQL/PostGIS (may be Neon)
                  (business state + ONE latest row per jeepney,
                   approved route geometry, compliance events)
                                |
                                v
                     Pusher Channels + Fastify REST
                                |
                                v
                  Commuter / Driver-Operator / Admin clients
```

**Do not confuse the two databases.** Traccar may use PostgreSQL, but its schema/history and migrations belong to Traccar. VALRYDE business tables/migrations 001–005 are separate and must not be run on Traccar's database. Hosting both on one PostgreSQL instance is possible with separate databases, service users, and privileges; independent instances are preferable if isolation/operations require it. Never assume existing VALRYDE `valrydedb` is an appropriate Traccar database.

## 3. Approved baseline versus deployment choices

**APPROVED MVP BASELINE** from Tech Lead governance: local/always-on server laptop runs Traccar, **Traccar's own PostgreSQL on the same host**, and the persistent Tracking Bridge. The VALRYDE application database can use Neon PostgreSQL/PostGIS for the cloud MVP, with Fastify API/Admin hosted separately. Long-term hosting can migrate to an always-on VPS.

**PROPOSED OPTIONS** that the owner is currently evaluating:

| Option | Where Traccar runs | Where *Traccar* DB runs | Key issues | Status |
|---|---|---|---|---|
| A — same host | Dedicated Windows server / laptop | PostgreSQL on same host | simplest setup, low DB latency, coordinated backup/uptime | Preferred approved MVP baseline |
| B — another machine | Dedicated server | Separate computer on trusted LAN | LAN stability, private routing, restricted PostgreSQL listen/firewall, backups | Owner decision required |
| C — cloud PostgreSQL | Dedicated server | Dedicated PostgreSQL DB on Neon (or other cloud provider) | network latency/outage, SSL/TLS, connection lifecycle, storage/retention, provider limits/cost, ingress policy | Owner decision + compatibility/load test required |

Cloud use is not prohibited, but **do not recommend Traccar's raw high-write telemetry database on a serverless/free cloud plan for production without testing** connection behavior, resource limits, persistent connections, retention and costs. A stable dedicated database is often the more predictable operational choice. The free-plan viability of Neon is **unverified**. Keep remote DB traffic encrypted and secure; never expose a LAN database publicly just to make setup easier.

**First owner decision:** choose A, B or C and identify the actual server OS/version and database target. Do not install/reconfigure or migrate a live database before owner approval.

## 4. Established engineering state and dependencies

### Agent A — completed foundation

- **LAST CONFIRMED / REVIEWED:** `erwin-io/valryde-api` Agent A Checklist IDs **1–11** were **ACCEPTED** and merged from PR #1 into `main` at `711f4c45967e192be155e05e72714b99645ecc7d`.
- **Downstream documentation:** PR #2 (`https://github.com/erwin-io/valryde-api/pull/2`) contained `docs/AGENT_A_DOWNSTREAM_INTEGRATION_HANDOFF.md` and updated Agent A status, and was Tech Lead **ACCEPTED** but was still unmerged at last review. Recheck current state before reading from `main`.
- Key runtime contracts: Fastify/TypeScript, PostgreSQL/PostGIS, `dbo,public` search path in Valryde DB; auth/RBAC, fleet/jeepney assignment, approved vehicle application → GPS setup/install/verification → device uniqueId mapping.
- Device mapping uses `traccar_unique_id` (provider unique ID), not a persisted numeric Traccar device ID. Approved installed/verified GPS + ACTIVE device/jeepney eligibility checks are authoritative.
- **Frozen route resolution:** direct active jeepney route overrides groups; absent direct assignment, zero inherited active routes => none, exactly one => use it, multiple => `ROUTE_ASSIGNMENT_CONFLICT`. Consumers use `TransitService.resolveEffectiveRouteDirection()` or authorized `GET /api/jeepneys/{jeepneyId}/effective-route`. Never duplicate this precedence logic.

### Agent B — first tracking REST slice

- **LAST CONFIRMED / REVIEWED:** PR #4 (`https://github.com/erwin-io/valryde-api/pull/4`), branch `feat/12-traccar-rest-adapter`, HEAD `a4062c800944457f11f6f8e97848b15c18d507b4`, was Tech Lead **ACCEPTED for initial internal REST foundation only**, but still **open/unmerged** at last review. Recheck current head/status/merge before basing new work on it.
- Scope: initial implementation for IDs **12, 14, 17, 18**; **not** acceptance of all IDs 12–21.
- Internal modules under `src/tracking/`: `TraccarClient`, `loadTraccarConfig`, `PgTrackingMappingRepository`, `TrackingHistoryService` (verify actual current repository paths).
- Traccar session approach: `POST /api/session` form-encoded credentials; private `JSESSIONID` cookie, `GET /api/devices`, `/api/positions`, `/api/reports/events`; bounded retries/timeouts, session refresh, role-scoped history and provider ID isolation.
- Verification at submission: reported 15 test files / 80 passing tests with local PostgreSQL/PostGIS; GitHub API CI subsequently passed. These tests used mocks for Traccar, **not live host connectivity**.
- The first slice has **no public tracking endpoints, no bridge/socket runtime, no latest-state storage, no compliance service, and no Pusher integration**.
- Later B milestone: persistent `/api/socket` Tracking Bridge, concurrent safe latest-state, device events, PostGIS compliance, Pusher and REST fallback. It must run continuously beside Traccar, not inside Vercel serverless functions.

### Agent F / operator responsibilities

Checklist IDs **68–71** govern tracker configuration guide, connectivity verification and GPS deployment/operations runbooks. Physical verification needs real model, firmware/protocol, IMEI/uniqueId, SIM/APN, assigned server address/port and actual reports. Do not mark any physical GPS check complete based only on an emulator or mock.

## 5. Required server and database discovery

Collect and document **without secrets**:

- **Server:** Windows edition/build or Linux distro; CPU/RAM/storage; disk free space; power, restart policy, 24/7 availability; service account; current installed Traccar version/service status and install path; JVM requirements of installed release; log and config locations; firewall; public IP/CGNAT and DNS/tunnel/reverse proxy situation.
- **Network:** whether devices will connect via a publicly reachable protocol port, which specific tracker protocol and port, whether the web/API will be private/VPN/TLS, and whether NAT/router port forwarding is permitted. Avoid exposing Traccar's web admin/API or PostgreSQL to the internet by default.
- **Database:** PostgreSQL version, local/LAN/cloud location, DB name, restricted role, backups, SSL mode/trust, network allowlist, latency, available storage, connection ceilings, retention policy and recovery from outages.
- **Traccar:** current configuration format/driver support for installed release; service authentication mode; port binding; database driver, schema initialization/upgrade behavior; device and admin account setup; installed version compatibility.
- **VALRYDE:** whether API deployment and database are live; whether Traccar and Bridge can securely reach the Valryde database/service; DNS and TLS expectations; whether Agent B PR #4 has been merged.
- **Known missing owner inputs:** actual machine details, real server/host, live Traccar user and service credentials, database choice, access method and approved GPS model are not established by the project handoff; request only what is necessary and don't guess.

## 6. Safe implementation sequence (approval gates)

### Phase S0 — Baseline and topology approval (no changes)

1. Read handoffs and inspect services, current config, installed software, DB inventory and backup status.
2. Record the chosen topology and environment-specific diagram (A/B/C); label it owner-approved.
3. Draft a change plan: installation steps, ports, allowed source IPs, firewall rules, storage/backups, rollback, and change window if server is in use.
4. Protect unrelated services, Traccar existing operational data, and VALRYDE database.

**Gate:** owner confirms machine, database option, allowed ports/network, and backup strategy.

### Phase S1 — Database provision

1. Provision a **dedicated Traccar-owned DB and least-privileged database account**; use vendor-recommended privileges for first schema initialization, then constrain where possible.
2. For local Postgres, use loopback only where Traccar is local. For LAN Postgres, private connectivity and narrow `pg_hba.conf`/firewall rules. For cloud, use provider-approved direct TLS connection and CA validation when supported.
3. Confirm DNS, port reachability, TLS validation, role/database privileges and schema initialization rights.
4. Capture version and connectivity evidence with password-redacted commands. Back up existing data prior to any migration/repointing.
5. Do not run VALRYDE SQL migrations against Traccar's database.

**Gate:** authenticated TLS/network connection from Traccar machine to Traccar DB succeeds, without granting public unrestricted access.

### Phase S2 — Traccar installation/configuration

1. Download/install the **official Traccar release** compatible with the actual OS, or inspect an existing installed Traccar service. Verify the release/download source.
2. Back up original Traccar config and DB if changing a running deployment. Identify correct installed `traccar.xml` path; **do not assume Windows/Linux path**.
3. Configure database driver/URL/username/password according to the **installed Traccar version's official docs**. PostgreSQL commonly uses the JDBC driver `org.postgresql.Driver` and `jdbc:postgresql://HOST:5432/DBNAME` URL; verify whether bundled driver exists and accepted SSL parameters for this release.
4. Ensure credentials are stored with restricted filesystem permissions or suitable secret management; never paste live values into PRs, shared status, screenshots or chat logs.
5. Start/restart Traccar through its actual service manager; verify process starts, initial schema creation and log output. Address errors before proceeding. Check service auto-start and failure/restart behavior.
6. Configure web/API access separately from GPS protocol ports; require TLS or trusted VPN/reverse proxy for remote administration.

**Gate:** Traccar starts reliably, initializes/uses its **dedicated** database and exposes a locally reachable authenticated UI/API without persistent DB errors.

### Phase S3 — Connectivity smoke test (no GPS needed)

1. Test browser/UI login using a securely initialized admin (no sample/default shared passwords).
2. Create a **least-privileged Traccar service account** for Valryde if supported by installed version and required device permissions; coordinate with Agent B.
3. From trusted server code or a temporary local secret-bearing environment, test `POST /api/session` and check that a `JSESSIONID` cookie is returned; then test authorized `GET /api/devices` and latest positions. Never log actual cookie or credentials.
4. Confirm Traccar database persists new test metadata across an ordinary service restart; prove there is no accidental H2/other fallback or connection to VALRYDE DB.
5. If connecting Agent B's adapter, use `TRACCAR_BASE_URL`, `TRACCAR_EMAIL`, `TRACCAR_PASSWORD` and bounded retry settings in a **private** server environment. Current Agent B adapter permits plain HTTP only for loopback origin; remote hosts must use HTTPS.
6. Verify error handling for unreachable DB/Traccar, expired service session, TLS failure, and restart (in a test environment or approved window).

**Gate:** capture redacted authenticated REST evidence, restart persistence, and service health; classify any inaccessible provider configuration as OPERATOR-GATED.

### Phase S4 — Controlled GPS or simulator test

1. Coordinate with Agent F to select actual Traccar-supported tracker protocol and network port; not all devices use the same port.
2. If no physical tracker exists, use an approved compatible GPS simulation/test device, document clearly **SIMULATED** results, and do not mark hardware verification complete.
3. For hardware, confirm SIM, APN, power, GNSS reception, protocol port, device `uniqueId` (often IMEI, verify per protocol) and actual persisted positions/events in Traccar.
4. Link a verified device through Agent A's Admin-controlled GPS workflow when authorized. Keep a physical GPS device unactivated until approved installation evidence exists.
5. Monitor ingress, position timestamps and frequency. Expected procurement target is about **10 s moving / 60 s stationary**; these are proposed device settings, not a claim about current hardware.

**Gate:** Traccar ingest evidence and mapping correctness. Hardware acceptance requires real device proof.

### Phase S5 — Agent B integration readiness

1. Verify current Agent B code was merged or work from a deliberately coordinated dependency branch (never assume PR #4 is on `main`).
2. Validate internal TraccarClient using sanitized test mode and host-specific connection values; do not expose Traccar direct to clients.
3. Supply Agent B only non-secret endpoints, network constraints, session/host-version observations and the mechanism to access credentials securely.
4. Define Traccar host startup order, health/readiness, restart policy, backup/retention, monitoring and networking needed by the Tracking Bridge.
5. Do **not** create latest-state or compliance schemas, modify effective-route precedence, or publish Pusher contracts without the relevant Agent B/Tech Lead-approved development slice.

**Gate:** Agent B accepts the documented infrastructure integration interface; owner/operator approves subsequent live hardware/production tests.

## 7. Traccar database configuration skeleton (illustrative only)

The exact config keys/path and support must be verified against the installed Traccar release. Do not copy placeholder text to a live file as-is.

```xml
<!-- Example, not verified for the installed server -->
<entry key='database.driver'>org.postgresql.Driver</entry>
<entry key='database.url'>jdbc:postgresql://DB_HOST:5432/TRACCAR_DB?sslmode=require</entry>
<entry key='database.user'>TRACCAR_DB_USER</entry>
<entry key='database.password'>SET_PRIVATELY_NOT_IN_GIT</entry>
```

- **Same-host:** `DB_HOST=127.0.0.1`; use locally suitable SSL policy and restrictions.
- **LAN remote host:** use trusted private IP/DNS and scoped PostgreSQL authentication/firewall; encrypt traffic as required.
- **Neon/cloud:** use the provider's confirmed *direct* PostgreSQL hostname, correct database, TLS settings and certificate validation; test persistent connection behavior and storage/cost. The exact Neon endpoint is **not known**. Do not use a pooled endpoint without verified Traccar compatibility.
- **Avoid config copy/paste mishaps:** secrets with XML-reserved characters must be encoded/handled correctly, and file ACLs must restrict access.

## 8. Failure, recovery and acceptance test matrix

| Test | Minimum evidence | Status at handoff |
|---|---|---|
| Traccar installed, service auto-starting | Service name/version, restart log, healthy UI | NOT VERIFIED |
| Traccar dedicated Postgres connectivity | Successful authenticated DB connection from same server | NOT VERIFIED |
| DB persistence/restart | Test device/user metadata remains after controlled restart | NOT VERIFIED |
| PostgreSQL network controls | Private/allowlisted DB access, port checks, no open DB exposure | NOT VERIFIED |
| HTTPS/session/API | Authenticated REST call, redacted response and error codes | NOT VERIFIED |
| Agent B adapter with live host | Session + devices/positions/events in safe test context | NOT VERIFIED |
| GPS simulator reports | Explicitly labeled synthetic position/event evidence | NOT VERIFIED |
| Real tracker sends location | Real hardware/IMEI/GNSS reports and timestamps | OPERATOR-GATED |
| Valryde approved uniqueId mapping | Admin-approved installed/verified mapping and test | OPERATOR-GATED |
| Traccar raw history retention and backup | Demonstrated scheduled backups/restore plan, 30-day MVP target | NOT VERIFIED |
| Tracking Bridge `/api/socket` | Separate, future Agent B implementation and live test | NOT YET IMPLEMENTED at last handoff |
| Pusher/REST client realtime | Separate future code and operator test | NOT YET IMPLEMENTED at last handoff |

Record **PASS / FAIL / BLOCKED / OPERATOR-GATED**, timestamp, machine/context, exact commands with secrets redacted, relevant log extract, and remediation steps. Never write 'passed' for tests not executed.

## 9. Locked downstream operational rules

- Traccar owns raw GPS history. VALRYDE owns one latest vehicle state per jeepney (later Agent B slice).
- Valid commuter-available vehicle requires ACTIVE jeepney, online GPS tracker, last valid fix **≤ 30 s old**, effective active route direction, and ON_ROUTE. Stopped vehicles may remain available.
- Admin owns canonical PostGIS route geometry (WGS84 longitude/latitude), route direction and corridor, default **100 m**.
- OFF_ROUTE after **30 seconds outside OR three consecutive valid outside fixes**; ON_ROUTE re-entry after **two consecutive valid inside fixes**; missing/stale/invalid data => UNKNOWN.
- Traccar event history and Valryde-generated route compliance events are distinct.
- Never put Traccar passwords/session cookies, private DB credentials, GPS SIM credentials, Google tokens or Pusher secrets into mobile applications or public APIs.
- Production GPS location/security/private history must remain RBAC-scoped; COMMUTER does not get private Driver/Operator history or identity fields.

## 10. Governance, review and change control

- New Traccar infrastructure agent is an **operational collaborator**. It may document and execute **owner-approved non-destructive infrastructure steps**, not override Agent B's code ownership or Agent F's physical-device runbook role.
- For source-code, migrations, API, DTO, auth/session, shared mappings, route geometry or realtime contract changes, coordinate with Tech Lead and owning agent first; use normal branch → tests → PR → review. Do not directly push unreviewed changes to protected `main` or merge PRs.
- No automation should rotate credentials, open public firewall ports, delete databases, modify a live service or change DNS without explicit approval and rollback plan.
- Owner-only gates include production Traccar credentials and host access, production SMTP/Google and permanent Admin (Agent A dependencies), and physical GPS installation/mapping. These gates should not be falsely presented as software defects.
- Do not touch unrelated files, notably `filestructure.txt`, or overwrite concurrently maintained Agent B status files.
- Any request to change the approved baseline from same-host Traccar PostgreSQL to LAN/cloud should be recorded as a topology decision and reviewed for reliability, security and deployment cost.

## 11. Deliverables expected from the setup agent

1. **Environment inventory** (Windows/server, Traccar version, Postgres target, network/public IP, ports, accessible access controls) without secrets.
2. **Owner-approved topology**, showing Traccar host, DB host, Bridge, VALRYDE DB (Neon if selected), DNS/TLS and private boundaries.
3. **Exact installation/configuration instructions** tailored to the detected OS and Traccar release, with backup/rollback and sanitized config templates.
4. **Execution log** with commands run, tests, errors and recovery, and a persistent state record compliant with VALRYDE instructions.
5. **Traccar-to-database connectivity evidence**, service restart persistence, access controls, REST authenticated smoke checks and logs with secrets removed.
6. **Agent B integration readiness handoff**, including internal endpoint origins, service startup/health, observed Traccar API compatibility, remaining problems and live test prerequisites.
7. **Next-step hardware plan**, if physical GPS tracker is not yet provisioned; simulations clearly labeled.

### Recommended reporting template

```text
VALRYDE Traccar Infrastructure Setup — Session Update
Topology: A / B / C (APPROVED or PROPOSED)
OS / Traccar release / PostgreSQL release: ...
Actions performed: ...
Configuration files changed: ... (no secrets)
Connectivity: PASS / FAIL / NOT TESTED
Database persistence: PASS / FAIL / NOT TESTED
REST login + devices: PASS / FAIL / NOT TESTED
Simulated GPS: PASS / FAIL / NOT TESTED
Real GPS: OPERATOR-GATED / VERIFIED
Security/firewall/SSL review: ...
Evidence (redacted): ...
Rollback point: ...
Blockers requiring owner input: ...
Next exact action: ...
```

## 12. First message to owner (ask before making material changes)

> I am taking over VALRYDE Traccar infrastructure setup. I will preserve the existing Agent A/Fastify and Agent B contracts. Please confirm: **(1)** is the Traccar host Windows or Linux and is Traccar already installed? **(2)** Should Traccar PostgreSQL be on the same server (recommended MVP), another trusted LAN computer, or a dedicated Neon cloud database? **(3)** Is this a clean development installation or an existing Traccar server with data to preserve? **(4)** Can we access the machine and relevant network configuration for a read-only inventory first? No credentials need to be pasted into chat.

## 13. Source references / authoritative next checks

- VALRYDE `G_Tech_Lead_Repository_Management_Handoff` — architecture, checklist, Agent B/F boundaries, project acceptance and operator gates.
- VALRYDE `CODEX_PROJECT_HANDOFF_MASTER` — architecture and operational background.
- VALRYDE Complete Features/Modules/System Documentation V1 and 71-item MVP checklist — request canonical copies if not present in setup workspace.
- GitHub `erwin-io/valryde-api` PR #1 (Agent A merged), PR #2 (Agent A docs, last reported accepted/open), PR #4 (Agent B REST, last reported accepted/open), issue #3 (tracking REST).
- `docs/TRACCAR_REST_INTEGRATION.md` and `docs/agent-status/AGENT_B_STATUS.md` from Agent B.
- Traccar official user/API/installation documentation and release-specific PostgreSQL guidance: https://www.traccar.org/documentation/ and https://www.traccar.org/traccar-api/
- PostgreSQL secure client and server documentation; Neon official connection documentation if the owner chooses Neon. Always verify current terms/version/features instead of assuming them.

**Handoff finish line:** A reproducible and observable Traccar server with a secure working dedicated database, authenticated service access, documented networking and restart behavior, and a clear integration interface for the next Agent B Tracking Bridge milestone. Hardware activation and full realtime remain separate gates.

---

## 15. APPROVED TOPOLOGY OVERRIDE — 2026-10-20 (supersedes alternative-selection language above)

**Owner approval:** Deploy Traccar Server and a dedicated PostgreSQL instance/database on **the same dedicated Windows Traccar server**, with local-only PostgreSQL access. No separate LAN database computer and no Neon database for Traccar operational data in this stage. This supersedes Sections 1 and any sections above requesting a selection among same-host, LAN, and Neon topologies. The agent must not repeatedly request topology selection.

- Connect Traccar to its database over `127.0.0.1` (port verified during discovery; `5432` is only the default). Keep PostgreSQL bound to loopback and prevent inbound network access to its port. Do not disable localhost connections needed for service processes.
- Provision an isolated `traccar_db` (name conditional on discovered collisions) and a dedicated database role. Do not use or change VALRYDE's separate application/PostGIS database, historically planned on Neon.
- Run the planned persistent Tracking Bridge beside Traccar on the same machine. Bridge code/schema contracts are owned by Agent B; this infrastructure agent owns installation/service/connectivity only.
- **Physical GPS hardware is not yet configured or installed.** This is intentional and does not block local server, database, REST, socket, or simulated GPS tests. Never classify synthetic telemetry as hardware-verified or real vehicle activation.
- Read-only server assessment is immediately authorized. The owner has approved the topology, **not** unrestricted admin rights or destructive operations. Request approval for elevated installs, host firewall exposure, service replacement, production credential changes, or destructive database modifications.
- Do not assume ChatGPT Work or chat has Windows host access. Agent execution requires actual verified local CLI or approved remote execution capability. Never claim installation occurred without command/test evidence.

### Updated ordered execution procedure

1. **Access + read-only discovery:** Confirm machine identity, Windows version, free disk/RAM, network, installed services, existing PostgreSQL/Traccar installs, service and port conflicts, and admin/elevation situation. Record timestamp and actual outputs in sanitized form. Back up existing config before any authorized edit.
2. **PostgreSQL:** Upon approval for any necessary installation/elevation, install or reuse a compatible PostgreSQL server; verify local-only listen configuration and `pg_hba.conf`; create dedicated DB/role without affecting other DBs; verify authenticated `psql` access and persistence. Keep credentials in non-repo protected storage.
3. **Traccar:** Install or reuse compatible Traccar release, preserve `traccar.xml`, verify JDBC configuration matching installed version (`org.postgresql.Driver` and `jdbc:postgresql://127.0.0.1:<verified-port>/<traccar-db>`), start service and verify database schema initialization from logs and actual DB queries. Verify restart/persistence, service recovery and appropriate Windows startup mode.
4. **REST + socket:** Verify Traccar UI and REST session with a dedicated least-privilege service account; inspect `/api/devices`, `/api/positions`, `/api/reports/events` and authenticated `/api/socket` behavior (record real responses without credentials or session cookies). Avoid assuming REST success proves WebSocket reception.
5. **Simulation (not hardware):** Set up a synthetic test device `uniqueId` and a Traccar-compatible test sender/port after verifying the selected Traccar protocol. Send stationary and moving fixes; verify DB persistence, REST position query and live socket delivery. Keep test data isolated and labeled. Do not create approved GPS installation records or activate production fleet from simulation.
6. **Security + operations:** Review firewall and LAN exposure; obtain explicit approval before opening device-ingestion ports beyond loopback. Provide restart/backups/recovery runbook, sanitized configuration inventory and test evidence.
7. **Agent B handoff:** Fill `docs/integration/AGENT_B_TRACCAR_CONNECTIVITY_HANDOFF.md` with **observed** data and clearly identify UNVERIFIED / OPERATOR-GATED parts. Do not alter Agent B source files or its status file.

### Persistent artifact ownership

The infrastructure agent automatically creates and reuses within its approved `C:\Development\valryde\valryde-infra` workspace:

- `docs/agent-status/TRACCAR_INFRASTRUCTURE_STATUS.md` — persistent activity log, state, actual verification and next action.
- `docs/deployment/SERVER_INVENTORY.md`, `POSTGRESQL_CONFIGURATION.md`, `TRACCAR_CONFIGURATION.md`, `NETWORK_SECURITY.md`, `DEPLOYMENT_TEST_RESULTS.md`, `RECOVERY_RUNBOOK.md` — create as stages produce evidence; update in place.
- `docs/integration/AGENT_B_TRACCAR_CONNECTIVITY_HANDOFF.md` — handoff to Agent B, initially unverified and filled stage by stage.

No new status/handoff file should be created for every task or response. Existing `AGENTS.md`/`CLAUDE.md` and `docs/00_SHARED_AGENT_STATUS_REPORTING_POLICY.md` govern reporting where applicable. No passwords, tokens, session cookies, public IPs that should be protected, real IMEIs or sensitive network details in public repos.

### Coordination and review state (historical, reverify GitHub)

Agent A checklist IDs 1–11 were accepted and PR #1 merged to `main` at `711f4c45967e192be155e05e72714b99645ecc7d`. Agent A's docs-only PR #2 was accepted in Tech Lead review but **not yet known merged** at last review. Agent B's REST slice IDs 12/14/17/18 PR #4, HEAD `a4062c800944457f11f6f8e97848b15c18d507b4`, was Tech Lead ACCEPTED with GitHub API CI passing, but **not yet known merged** at last review. IDs 13–16 Tracking Bridge schema/interface proposal remains subject to Tech Lead approval before database changes; do not silently approve proposed migration `006_vehicle_latest_state.sql` or invent freshness/mapping-generation rules.

**Source of truth:** Re-check live PR state and approved contract documents before applying Agent B integration. Synthetic tests can certify *simulated-server-ready* only, not physical GPS readiness, cellular behavior, real SIM/APN, or production-grade TLS/network operations.

## 16. APPROVED WORKSPACE MIGRATION — 2026-10-20

The owner-approved canonical workspace is now `C:\Development\valryde\valryde-infra`. This supersedes earlier workspace-location directions. The former folder remains an unchanged rollback copy; all subsequent status, deployment evidence and integration handoff updates belong here. No Traccar/PostgreSQL runtime directory, service, database, firewall or credential changes are authorized by this migration. Deployment remains on hold pending the existing resource, recovery and owner-approval gates.

## 17. FINAL OWNER DEVELOPMENT DEPLOYMENT AUTHORIZATION — 2026-10-20

Owner now authorizes autonomous development deployment of a NEW isolated cluster using existing PG18.6 binaries on ERWIN, 127.0.0.1:5434, dedicated traccar_db/restricted role, official compatible Traccar and managed new services. This supersedes earlier deployment-approval holds and alternative-selection language. See docs/deployment/DEPLOYMENT_AUTHORIZATION.md for recorded scope and preflight results.

Routine new-service setup, generated private credentials, REST/socket, synthetic device/telemetry, non-destructive restart/reconnection and documentation may proceed after resource safety and legitimately granted OS privilege checks. Never modify/restart existing clusters/services, expose ports externally, bypass authentication/UAC, extract credentials, terminate unrelated apps, delete clusters or touch application data. If privileged execution/resource safety is blocked, complete safe checks/staging/docs and record the exact remaining action; do not repeatedly request routine approval. Current preflight is BLOCKED, not SERVER_READY. Physical GPS stays pending separately.

## 18. OWNER ENVIRONMENT SPLIT / VERIFIED DEVELOPMENT DEPLOYMENT — 2026-10-20 02:37 +08:00
ERWIN Windows laptop is DEVELOPMENT/TESTING ONLY for exactly two expected initial physical GPS devices (none installed; two synthetic fixtures). Dedicated PG18.6 at 127.0.0.1:5434 plus Traccar6.16.0 are now installed/verified; actual server evidence and sanitized Agent B handoff govern. Future production target is Vultr Shared CPU VM/Linux preferred, specifications/network/retention/backups undecided; do not provision Vultr or equate laptop tests to production certification. Preserve Agent A/B ownership; actual Bridge deployment remains Agent B-owned. See docs/deployment/LINUX_VULTR_MIGRATION_HANDOFF.md.

