# Isolated Windows fresh-host validation plan

Status: PREPARED / OWNER_GATED. Not executed. Linux/Vultr runtime deferred for MVP.

Retain ERWIN unchanged. Use a disposable, licensed Windows 11 x64 VM on another capable host, or separate Windows computer. Windows 11 Home is compatible with the existing runtime; its native Hyper-V host role is not available, so do not assume it supplies a VM platform. A Windows Server image needs a separately reviewed OS prerequisite profile; the current scripts explicitly require the Windows 11 build baseline.

Allocate at least 8 GiB RAM, 2 vCPU, 60 GiB disk, and require **4096 MiB actually available** at installation/start gates, plus 17 GiB deployment allowance and 20 GiB remaining reserve. Recommend 16 GiB RAM for a comfortable development workstation. Snapshots and guest licensing must be supported by the chosen platform. Current ERWIN memory pressure makes a local VM unsuitable now. These are conservative test-host budgets, not vendor minima or production sizing.

## Approval and preparation

1. Owner approves named isolated host/VM, provisioning/licensing, vendor dependency acquisition and elevated installation on that host. This plan does not authorize ERWIN reinstall.
2. Capture clean host snapshot. Copy only source/config/docs/tests, including hidden repository policy files; do not copy live DPAPI, credentials, private XML or database backups into source. Keep ERWIN evidence identifiable as historical, outside new-host report destinations; preserve rather than overwrite it.
3. Inspect workspace instructions and [standard guide](../../deployment/WINDOWS_STANDARD_SETUP_GUIDE.md). Acquire official, version-verified PostgreSQL 18.6 Windows x64 binaries at `C:\Program Files\PostgreSQL\18\bin` using a reviewed vendor package. Binary acquisition is a manual prerequisite; this repository is not an unattended PostgreSQL package installer. Inspect vendor setup options so no existing cluster is replaced. Record package source/hash and any separate default cluster. Use Python 3.10+ and Windows PowerShell 5.1; Traccar supplies Java.
4. Use a local bootstrap identity with legitimate UAC administrator approval; all DPAPI-dependent stages use the same Windows identity. Do not weaken execution policy globally or bypass UAC. Inspect script trust/policy before approved execution.
5. Use `config/windows/development.example.json`, dedicated `valryde-traccar-postgresql`, loopback 5434, traccar_db/traccar_svc, Traccar 6.16.0 ports 8082/5055. Standard C: paths only; custom paths/OS require coordinated profile work. No production profile or remote firewall exposure.

## Ordered test stages

Run one command at a time from the copied workspace, inspect outcome and archive sanitized new-host evidence outside source after each stage:

```powershell
python -B scripts/validate/configuration.py config/windows/development.example.json --provisioning
.\platforms\windows\install\Test-Prerequisites.ps1
.\platforms\windows\install\Test-DeploymentPreflight.ps1
.\platforms\windows\install\Get-TraccarPackage.ps1
.\platforms\windows\install\Install-DevelopmentPostgreSQL.ps1
.\platforms\windows\install\Install-DevelopmentTraccar.ps1
```

Require PREFLIGHT_PASSED_ONLY, not just exit 0. Require reviewed ZIP/EXE digests; never execute on a mismatch. After PG stage, verify 18.6, dedicated data path/service, NetworkService, restricted role, SCRAM HBA and only 127.0.0.1:5434. Snapshot before Traccar stage. Observe installer-created service startup behavior; confirm protected JDBC is configured before deliberate startup, bundled Java/driver, dependency, recovery, loopback-only UI/OsmAnd and registration disabled.

Use the installation script reports but archive new-host copies outside source. The initial reports have fixed historical filenames; remove no source originals—prepare an evidence-free source copy before trial rather than overwriting ERWIN evidence. Any occupied installation path/service/secret blocks bootstrap. Run the offline guard suite; a failed fresh install must not be retried by deleting data or clearing guards.

With explicit synthetic-write scope on this disposable development host:

```powershell
python -B scripts/validate/traccar_e2e.py --config config/windows/development.example.json --allow-synthetic-writes --report C:\ProgramData\VALRYDE\evidence\fresh-simulator.json
.\platforms\windows\backup\Backup-Database.ps1 -Action Backup
```

Prepare the external evidence directory privately before validation. Capture two labeled fixtures, stationary/moving ingestion, new position IDs, REST/socket matching and history. This synthetic baseline can create accounts/links; it is not a read-only test. Obtain approval for those disposable-host account changes as part of the trial scope.

Inspect backup-directory ancestry/ACLs; reject junctions/reparse paths. Check the trusted archive SHA sidecar, then execute `Backup-Database.ps1 -Action RestoreCheck -Archive ACTUAL_PROTECTED_ARCHIVE -RestoreDatabase valryde_restore_first`. Never target traccar_db or an existing database. Compare schema/changelog, users/devices and snapshot-window position counts, not the later changing source. Retain restore DB and archive. The legacy combined recovery script deliberately restarts services and sends more telemetry: execute only if included in this isolated-host approval, never as a health probe.

With a protected backup and explicit disposable-host restart scope, test PG/Traccar dependency restart, persistence, authentication and socket reconnection. Separately approve guest reboot to prove unattended startup; save before/after evidence. Test new telemetry after restart and distinguish it from cached latest positions. Do not apply the same operations to ERWIN.

## Failure and rollback

Stop the trial at any mismatch; preserve sanitized errors, files, data and evidence. Snapshot restore on the disposable VM is preferred after evidence export and owner-confirmed target identity. On a separate PC, stop only newly introduced services if authorized; retain cluster/data and private config for diagnosis. No automatic service removal, database drop, uninstall, password reset or filesystem deletion. Shared PostgreSQL binaries and unrelated clusters stay untouched. Never copy DPAPI ciphertext as portable credentials; re-provision privately on the target identity.

Accept fresh-host validation only after install, strict rerun refusal, real synthetic flow, controlled persistence, isolated restore and reboot proof. Record failures and new-host fingerprints. Production capacity, public networking, physical GPS and Linux acceptance remain separate.
