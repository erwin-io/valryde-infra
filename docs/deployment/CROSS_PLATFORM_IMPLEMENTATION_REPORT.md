# Cross-platform implementation report

## Current Windows MVP continuation — 2026-10-21

**CODEX_INFRASTRUCTURE_TAKEOVER_FROM_CLAUDE**: source recovered and safe Windows
installer/read-only-validator defects corrected. See the [current Windows report](WINDOWS_MVP_VALIDATION_REPORT.md)
and [evidence](evidence/windows-mvp-20261021/). Existing ERWIN runtime was verified
read only; no service/config/database/firewall changes. The original PowerShell
hash-identical claim below describes that earlier checkpoint; three original
PowerShell implementations now have reviewed safety changes. All 60 originals
remain recoverable and historical JSON unchanged. Claude's Linux marker/report
fixes remain present. **Linux runtime DEFERRED_FOR_MVP**, fresh Windows install
untested, Vultr not provisioned. The sections below preserve prior implementation history.

Updated: 2026-10-21 02:12 +08:00. Agent: Traccar Infrastructure & Database Setup; infrastructure dependencies for B12–21/F68–71. **READY_FOR_REVIEW** for source organization/implementation; no new checklist completion or Tech Lead acceptance claimed.

## Phase F outcome

Phases A–F source work completed: inventory/checkpoint, shared schema/profiles, organized Windows compatibility surface, native Ubuntu adapter, shared validation/docs, final available offline checks. This is not a runtime deployment or Linux acceptance report. Agent B's next implementation stage remains deferred pending the Tech Lead's cross-platform review checkpoint.

| Required status | Result / scope |
|---|---|
| WINDOWS_EXISTING_DEPLOYMENT_VERIFIED | Historical ERWIN evidence only; runtime not retested or modified this session |
| WINDOWS_REORGANIZATION_STATIC_TESTS_PASSED | Parameters, failure exit propagation, PowerShell syntax and common offline checks passed |
| WINDOWS_FRESH_INSTALL_UNTESTED | No installation/recovery/synthetic script run on ERWIN or another Windows host |
| LINUX_IMPLEMENTATION_COMPLETE | Ubuntu24.04 x86_64 source adapter and operating/recovery guides implemented for review |
| LINUX_STATIC_TESTS_PASSED | Bash syntax, Python AST/unit tests and config checks passed; ShellCheck unavailable; systemd-analyze not executed on Windows |
| LINUX_FRESH_INSTALL_UNTESTED | No Ubuntu system/package/service/database execution |
| VULTR_PRODUCTION_NOT_PROVISIONED | Disabled production-template profile; no VM/network/production secrets created |

## Preservation and organization

- Before changes:60 original files,368,007 bytes. Recoverable copy and SHA256 manifest: backups/workspace-migration/cross-platform-20261021-015049/originals and before.json. Snapshot includes the original archive, docs, scripts, instructions and previous migration records.
- Final verifier:60 originals recoverable with matching hashes; no missing original paths; no historical deployment JSON changes. All 8 original PowerShell implementation files hash-identical: True. AGENTS.md/CLAUDE.md/reporting policy and filestructure.txt were not modified. No runtime installation/data directory moved.
- Seven categorized Windows wrappers expose the original declared parameters and preserve exits. Existing sibling-dependent core remains in scripts by design; no unnecessary installer rewrite. Mapping: evidence/RELOCATION_MAP.json.
- Python synthetic logic now has one shared scripts/validate/traccar_e2e.py core and the original path as a compatibility wrapper. Configured runs use OS-specific secrets and external reports; explicit synthetic-write opt-in. The old wrapper intentionally retains original write behavior.
- Original README, status, Windows/Linux guides and Agent B handoff preserved in the snapshot before updated source links/current-state text. Existing historical JSON/DB/backup evidence is not relabeled as Linux success.
- New config/schema/version examples, platform adapters, tests and guides are indexed in root README. Existing docs/deployment/environments/development.json remains historical ERWIN inventory, not the new schema.

## Actual offline verification

Evidence: [CROSS_PLATFORM_STATIC_CHECKS.json](evidence/CROSS_PLATFORM_STATIC_CHECKS.json).

| Check | Observed result |
|---|---|
| Common security/config/render/socket/restore-guard tests |12 passed |
| Python AST |10 source/test files parsed |
| PowerShell parser |18 implementation/entry-point files,0 errors, using Windows PowerShell5.1 |
| Wrapper contracts |7 parameter blocks matched; temporary stub exit7 propagated unchanged; no real installer invoked |
| Bash syntax |All9 platform .sh files passed using Git Bash5.2.26 |
| ShellCheck |NOT_AVAILABLE; no lint-success claim |
| systemd-analyze / Ubuntu runtime |NOT_RUN; needs supported Linux host |
| JSON/schema |6 config JSON files parsed;4 example profiles passed contract validation; unsafe/secret/config production cases rejected in tests |
| Markdown local links |14 indexed files checked,0 missing links |
| Original-file/evidence verification |60 original hashes recoverable; historical deployment JSON unchanged |

Exact repeatable command on this Windows workspace:

```powershell
python -B scripts/validate/check_repository.py --bash 'C:\Program Files\Git\bin\bash.exe' --report docs/deployment/evidence/CROSS_PLATFORM_STATIC_CHECKS.json
```

An initial wrapper parameter comparison failed solely on CRLF/LF formatting; the comparison now normalizes line endings. A subsequent stub caught incorrect failure-code propagation (7 became1); the wrapper now preserves the delegated exit before generic failure handling and passed. These were source/test failures only. One documentation apply_patch attempt rejected duplicate README operations atomically; no partial edit from that attempt. Both corrected paths are verified.

## Security and operational choices

No installation, UAC, credentials decrypted/copied, database connection, simulator telemetry, service change/restart, firewall operation, old-workspace deletion or Vultr provisioning executed. No Agent A/B source/status/contracts changed and no cross-chat message sent. No Git initialization/commit/PR/push.

Ubuntu uses official signed PGDG packages with an explicit full18.x revision, avoids automatic default-cluster creation on a clean host, refuses package upgrades on existing PostgreSQL hosts, creates only dedicated18/valryde and keeps TCP SCRAM/loopback. Local peer is only the standard postgres OS bootstrap for the new cluster. Traccar uses a separate nologin identity and protected files; verified vendor payload extraction precedes private JDBC/unit rendering/start. No root Traccar service or firewall rule is installed by this adapter.

Windows preserves the verified baseline; unsupported profile customization is rejected rather than ignored. DPAPI remains CurrentUser. Linux private JSON is root-owned0600 restricted storage, not an encrypted vault. Bridge receives service-only credentials under a separate approved identity, never the admin bundle.

Backup helpers use private external custom-format dumps, SHA256/TOC checks, free-space estimates and unused validation targets. No live restore, drop or automatic retention deletion. Linux optional encryption outputs a local .gpg artifact; off-host transport/scheduling/alerting remain approved operator interfaces, not configured cloud integrations. New helpers have offline checks only, not fresh live restore proof.

Final source review also changed Linux backup hashing to bounded-memory streaming,
restricted configured ports to unprivileged1024–65535, and used the documented
createcluster.conf policy file with exact temporary backup/restore rather than
assuming an included drop-in directory. Repeated the available offline suite after
these changes: all checks passed. Source scan found no dump/DPAPI/private-key
artifacts outside preserved source snapshots; no Git directory exists. These are
source findings, not live Ubuntu execution results.

## Outstanding live test matrix / next executable task

1. Tech Lead reviews this source checkpoint and the parity matrix in ../operations/ACCEPTANCE.md before Agent B's next implementation stage.
2. On a separately owner-approved disposable Ubuntu24.04 x86_64 host, confirm resource/clock/disk/identity/ports and execute ../installation/linux/README.md one stage at a time. Do not use ERWIN as an installation test target. Choose an available reviewed PGDG package revision first.
3. Validate signed package provenance and no default/unrelated cluster changes; actual Makeself payload layout/JVM/JDBC; systemd-analyze/hardening; dedicated role/HBA/listeners/SQL/schema; private REST/session/read-only/device scope/socket/new fixes; SQL persistence after deliberate service restart.
4. Prove backup/isolated restore with snapshot-window counts and application queries; test planned host reboot; check memory/disk/logs/recovery failure paths. Install ShellCheck on that approved environment and address lint findings.
5. Separate unlinked-fleet negative case, stale/out-of-order/malformed fixes, session expiry, outage/reconnect/backoff, sustained load and event generation remain unverified. Common basic reconnect is two new handshakes, not full fault-injection/Bridge resilience.
6. Independently perform a fresh Windows install on an approved second computer if full reorganized-install acceptance is required. The old ERWIN evidence remains historical and the eight core PowerShell files are preserved.
7. Agent F/operator later validates exactly two physical devices; no hardware currently installed. Agent B owns Bridge/service-only credential provisioning and accepted application integration. Canonical full system document/checklist and live GitHub contract heads remain external references as previously recorded.
8. Vultr specs/network/TLS/public ingress/retention/off-host backups and production-profile enablement need a separate reviewed implementation/deployment decision. No production readiness certification.

## Added source inventory

- .gitattributes
- .gitignore
- config/linux/development.example.json
- config/linux/vultr.example.json
- config/shared/deployment.example.json
- config/shared/deployment.schema.json
- config/shared/versions.json
- config/windows/development.example.json
- docs/architecture/CONFIGURATION.md
- docs/architecture/CROSS_PLATFORM.md
- docs/deployment/CROSS_PLATFORM_IMPLEMENTATION_REPORT.md
- docs/deployment/evidence/CROSS_PLATFORM_STATIC_CHECKS.json
- docs/deployment/evidence/RELOCATION_MAP.json
- docs/installation/linux/README.md
- docs/installation/linux/VULTR_PREPARATION.md
- docs/installation/windows/README.md
- docs/migration/WINDOWS_TO_LINUX.md
- docs/operations/ACCEPTANCE.md
- docs/operations/BACKUP_RESTORE.md
- docs/operations/SERVICES.md
- docs/security/HARDENING.md
- platforms/linux/backup/backup.sh
- platforms/linux/backup/encrypt-backup.sh
- platforms/linux/backup/restore-check.sh
- platforms/linux/common.sh
- platforms/linux/install/packages.sh
- platforms/linux/install/postgresql.sh
- platforms/linux/install/preflight.sh
- platforms/linux/install/traccar.sh
- platforms/linux/maintenance/runtime.py
- platforms/linux/maintenance/services.sh
- platforms/linux/security/README.md
- platforms/linux/systemd/traccar.service.in
- platforms/linux/systemd/valryde-health.service.in
- platforms/linux/systemd/valryde-health.timer.in
- platforms/linux/templates/README.md
- platforms/windows/backup/Backup-Database.ps1
- platforms/windows/backup/Test-DevelopmentRecovery.ps1
- platforms/windows/install/Get-TraccarPackage.ps1
- platforms/windows/install/Install-DevelopmentPostgreSQL.ps1
- platforms/windows/install/Install-DevelopmentTraccar.ps1
- platforms/windows/install/Test-DeploymentPreflight.ps1
- platforms/windows/install/Test-Prerequisites.ps1
- platforms/windows/maintenance/Manage-Services.ps1
- platforms/windows/maintenance/Start-DevelopmentTraccar.ps1
- platforms/windows/security/README.md
- platforms/windows/services/Set-DevelopmentServiceMetadata.ps1
- scripts/backup/backup.py
- scripts/install/install.py
- scripts/migration/verify_preservation.py
- scripts/validate/check_repository.py
- scripts/validate/configuration.py
- scripts/validate/pgdg_versions.py
- scripts/validate/traccar_e2e.py
- tests/common/test_offline.py
- tests/linux/check-static.sh
- tests/windows/Check-Compatibility.ps1
- tests/windows/Check-Syntax.ps1
