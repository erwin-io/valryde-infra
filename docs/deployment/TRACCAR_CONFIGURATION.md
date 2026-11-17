# Traccar configuration

## 2026-10-21 Windows MVP read-only checkpoint

Live6.16.0; restricted existing service account and2synthetic devices confirmed,2latest positions,6history rows/device,empty events,two authenticated socket handshakes. No admin login/account modification,telemetry or restart. Bridge13a not executed; Linux runtime deferred for MVP.

See [current Windows audit](WINDOWS_MVP_VALIDATION_REPORT.md) and [new evidence](evidence/windows-mvp-20261021/). Prior entries below retain their historical scope. No running infrastructure was changed.

Current state: INSTALLED / VERIFIED — DEVELOPMENT ONLY. Traccar 6.16.0 running on loopback 8082/5055, JDBC 42.7.13/PG18.6, 512 MiB heap cap/pool 3. REST/socket/fresh synthetic telemetry, controlled restart and DB persistence verified. Earlier installation holds are historical.
Standing authorization was executed through actual elevated helpers after resource gates passed. Current installed/verified state above supersedes earlier blocked/proposed evidence.
Official download page checked 2026-10-20 lists Windows x64 Traccar 6.16.0. Proposed package: traccar-windows-64-6.16.0.zip from official download link. Verify release asset, hash/provenance and actual bundled Java/JDBC driver before installation. System JDK selection is not assumed.

Proposed installation: official Windows package, anticipated C:\Program Files\Traccar; confirm installer-selected paths before configuration. Do not start with default broadly enabled listeners; inspect installer/service behavior and ensure private configuration before first intentional start. If installer cannot avoid unsafe automatic startup, resolve before execution.

Proposed JDBC values (no secret):
- database.driver = org.postgresql.Driver
- database.url = jdbc:postgresql://127.0.0.1:5434/traccar_db
- database.user = traccar_svc
- database.password = privately provisioned, never in this document
- Private UI/API target http://127.0.0.1:8082; validate actual web binding key in 6.16.0.
- Enable only the chosen simulator protocol on loopback; disable unused protocol listeners with version-verified configuration. Simulator protocol/port not selected yet.
- Verify schema initialization and active DB identity; do not mistake service start for DB readiness.
- Automatic startup, recovery actions, dependency on dedicated PostgreSQL service and bounded startup behavior; validate service identity and permissions.
- Before startup obtain memory headroom; initial safety target >=4 GiB available is an operational proposal, not a vendor minimum or capacity certification.

Ordered validation: dedicated DB -> JDBC/schema -> service/restart persistence -> dedicated restricted REST user -> authenticated /api/socket -> isolated synthetic ingestion with REST/history/socket proof.
Session credentials/cookies must remain in memory or approved protected storage; no raw logs containing authentication headers.
No bridge application code is deployed by this plan.

[Windows installation](https://www.traccar.org/windows/) · [Official download](https://www.traccar.org/download/) · [PostgreSQL JDBC guidance](https://www.traccar.org/postgresql/)
Release-tag source lookup attempted at v6.16.0/pom.xml returned no usable content; release-specific runtime/protocol verification remains pending. No simulator-port success is inferred.

## Package and release source verified — 2026-10-20
- Official release API: https://api.github.com/repos/traccar/traccar/releases/tags/v6.16.0 ; asset traccar-windows-64-6.16.0.zip, 187,725,152 bytes. Downloaded from the official traccar/traccar GitHub release link.
- ZIP SHA-256 c7b3a495767fe027dcaaf50133eade6565e63070fb2c139420a99543c3f41c95 matches the API's published digest.
- Extracted installer version 6.16.0; SHA-256 23092f77462a3f0dedacb8923ba2210158bfe3d6629b67403584822c026f4cf9; Authenticode NotSigned. Verified official asset digest does not imply a publisher signature. Installer not executed.
- Staged outside workspace at C:\Users\Erwin\AppData\Local\VALRYDE\staging\traccar-6.16.0. Reproducible scripts/Get-TraccarPackage.ps1 succeeded; result is TRACCAR_PACKAGE_VERIFICATION.json. No packages/secrets/dumps placed in a Git-tracked directory.
- Release-tag setup/traccar.iss inspected at https://raw.githubusercontent.com/traccar/traccar/v6.16.0/setup/traccar.iss : installer copies out/ tree and invokes bundled jre/bin/java.exe -jar tracker-server.jar --install .\conf\traccar.xml; no explicit firewall rule or service-start action in this source. Actual wrapper/service behavior remains to be checked before execution; don't infer no side effects from this file alone.
- Release setup/traccar.xml is H2 by default; it must be replaced with protected dedicated PostgreSQL JDBC config before deliberate service start. Source build.gradle pins PostgreSQL JDBC 42.7.13; packaged JAR/runtime contents not inspected yet because installer is not run/extracted as an application.
- Release OsmAndProtocol.java uses HTTP request decoding and response encoding over TrackerServer(..., false), supporting an HTTP simulator candidate. Port, decoder parameter format, enable/address keys and actual receiver behavior still need verification before a test sender is configured. No telemetry sent or protocol success claimed.

## Verified final DEVELOPMENT state — 2026-10-20 02:38 +08:00

Actual Traccar6.16.0: C:\Program Files\Traccar, new automatic NetworkService service traccar depending on dedicated PG. Temurin25.0.4.1, JDBC42.7.13, Xms64m/Xmx512m/ActiveProcessorCount2, pool3, Netty1/2. Only web127.0.0.1:8082 and enabled OsmAnd HTTP127.0.0.1:5055. JDBC credentials protected in config; bootstrap secrets outside workspace. Initial override-directory AccessDeniedException corrected by directory-specific service ACL and bounded new-service retry, without root-wide write grant. Private session, non-admin readonly service account, devices/latest/history/events JSON, authenticated socket and fresh stationary/moving fixes passed after restart. No browser-interactive login claim, no event-generation claim (zeroevents). See TRACCAR_INSTALLATION.json/TRACCAR_RECOVERY.json and simulator reports. Development for two expected physical devices, none installed.

## Service metadata — 2026-10-21 01:10 +08:00
Dedicated database display name: VALRYDE Traccar - PostgreSQL 18 (Development), internal name valryde-traccar-postgresql. Server display name: VALRYDE Traccar - Server (Development), internal name traccar. Descriptions explain purpose, localhost endpoints, database separation/dependency and development-only scope. Metadata applied/read-back verified through normal UAC; both Running/Auto with same PIDs, no restart. Startup, identity, binary paths, dependency and recovery unchanged; existing PG16/18 untouched. Original metadata in SERVICE_METADATA_BEFORE.json; actual result SERVICE_METADATA.json. Future bootstrap invokes shared metadata helper.

