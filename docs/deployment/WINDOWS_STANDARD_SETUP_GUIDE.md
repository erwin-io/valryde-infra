# VALRYDE: standard Windows Traccar development setup

Cross-platform organization update: start from the [Windows platform index](../installation/windows/README.md)
for categorized entry points. The original commands below remain compatible.
Ubuntu has a separate [native setup guide](../installation/linux/README.md); do not
run Windows commands on Linux or treat copied ERWIN evidence as Linux validation.

Prepared 2026-10-21. Purpose: reproduce the ERWIN development setup on another clean Windows computer using this workspace's scripts. This is a project standard, not an unmodified vendor installer walkthrough. Do not run fresh-install commands on an already configured server.

The original ERWIN deployment passed real PostgreSQL, REST, authenticated WebSocket, synthetic GPS, controlled restart and isolated restore checks. This guide was reviewed against those scripts and official documentation; a second clean computer has not yet been tested. New-machine results must be collected separately. Existing ERWIN evidence is historical, not proof for another host.

## 1. Know what you are building

One Windows computer hosts an independent PostgreSQL cluster and Traccar. A future persistent Tracking Bridge runs beside them; Agent B owns its deployment. VALRYDE's application PostgreSQL/PostGIS database remains separate.

| Component | Standard setting |
|---|---|
| Purpose | Development/testing; exactly two initial physical devices planned; synthetic fixtures first |
| Tested versions | PostgreSQL 18.6 x64; official Traccar 6.16.0 Windows x64 |
| Workspace | C:\Development\valryde\valryde-infra |
| PostgreSQL binaries | C:\Program Files\PostgreSQL\18\bin |
| Dedicated cluster data | C:\ProgramData\VALRYDE\TraccarPostgreSQL\data |
| Database / application role | traccar_db / traccar_svc |
| Database endpoint | 127.0.0.1:5434 |
| Traccar installation | C:\Program Files\Traccar |
| Browser and REST | http://127.0.0.1:8082 |
| Authenticated socket | ws://127.0.0.1:8082/api/socket |
| Development simulator | OsmAnd HTTP on 127.0.0.1:5055 |
| Private credentials | C:\ProgramData\VALRYDE\secrets\development.dpapi |
| Private local backups | C:\ProgramData\VALRYDE\backups |

These addresses work on the server itself. Another computer's 127.0.0.1 refers to that other computer. No router forwarding, public PostgreSQL access or inbound firewall opening is needed for this local setup. Physical tracker access is a later, separately reviewed network change.

Versions are pinned for reproducibility, not asserted to be the latest security releases. The package and database scripts intentionally reject different versions. Review releases, compatibility and script checks together before changing the baseline; never remove integrity checks to force a newer or older package through.

## 2. Prepare the computer and workspace

1. Use supported, updated 64-bit Windows and an account permitted to approve normal administrator/UAC prompts. ERWIN was tested on Windows 11; other Windows versions require their own validation.
2. Save work and close unused applications manually until at least **4096 MiB of RAM is available**. This is available memory, not installed RAM, and is the project's local startup safety budget rather than a vendor minimum. Leave it unchanged. Plan at least **37 GiB free on C:** before the full preflight: 17 GiB deployment allowance plus 20 GiB remaining reserve. Growth, retention and backup requirements can need more.
3. Copy the sanitized infrastructure workspace to the standard workspace above. Include scripts, instructions and documentation. Preserve existing destination files after comparing differences. Do not copy a live data directory, credential bundle, secret-bearing XML or database dump into the workspace. Do not initialize Git just for setup.
4. On a new computer, archive the copied ERWIN reports/status as historical evidence before generating local reports. In particular, move copied generated deployment JSON reports, including `SERVICE_METADATA_BEFORE.json`, into a clearly named historical evidence folder so that metadata backup is captured from the new computer. Record the new host and dates in the same local deployment documents and update `environments/development.json`; do not present ERWIN's SERVER_READY flag or old JSON reports as a successful new run. The scripts overwrite their named report files, except that the original metadata backup is intentionally written only once.
5. Use the **same Windows account** to stage packages, run the elevated installation and later retrieve credentials. If UAC asks for a different administrator's username, stop and arrange one consistent bootstrap identity: this setup uses user-bound Windows DPAPI. An administrator token alone does not make another user's credential blob decryptable.
6. Inventory existing services, PostgreSQL installations, ports and data first. If this computer already has Traccar, the target data folder, the private credential file, the service names or any target port, stop and investigate. This procedure deliberately refuses an in-place reinstall; never delete existing data to clear a guard.

## 3. Install prerequisites without creating an extra PostgreSQL cluster

The deployment scripts create the dedicated database cluster, but **do not install the PostgreSQL binaries themselves**.

1. Open the [official PostgreSQL Windows download page](https://www.postgresql.org/download/windows/). Follow its EDB binary ZIP link. Obtain the approved **18.6 Windows x64 binary archive** from the official distribution. Record its origin/version and validate publisher-provided integrity evidence where available; a self-computed hash alone is only a transfer fingerprint. If that pinned release is unavailable, resolve the version baseline before proceeding.
2. Extract the complete PostgreSQL binary distribution so that its `bin`, `lib`, `share` and other supplied runtime folders are under `C:\Program Files\PostgreSQL\18`. The archive may contain a parent `pgsql` directory; the required final executable location is `C:\Program Files\PostgreSQL\18\bin\postgres.exe`. Preserve the archive's structure beneath that root. Do not overwrite a pre-existing installation. Use normal administrator authorization to copy into Program Files.
3. This binary-only route avoids having the graphical PostgreSQL installer create a second, unnecessary default cluster. If valid 18.6 binaries already exist, inspect and reuse them; do not change their existing services or data.
4. In PowerShell check the binaries. Each command should execute without missing-library errors. Install any required runtime dependency only from its official supplier and retry if Windows reports one missing.

```powershell
& 'C:\Program Files\PostgreSQL\18\bin\postgres.exe' --version
```

```powershell
& 'C:\Program Files\PostgreSQL\18\bin\initdb.exe' --version
```

```powershell
& 'C:\Program Files\PostgreSQL\18\bin\pg_dump.exe' --version
```

5. Install a supported Python 3 interpreter from [python.org](https://www.python.org/downloads/windows/), if missing. Python is for the provided validation tool; Traccar itself uses its bundled Java. The validation tool uses only Python's standard library. Record the real full path to `python.exe`; Python 3.10 was used on ERWIN, and a different supported version needs validation on the new host. Do not assume ERWIN's Python path exists elsewhere.
6. Optionally install [pgAdmin](https://www.pgadmin.org/download/pgadmin-4-windows/) for visual database access. It is a client, not a required additional PostgreSQL service. PostGIS and StackBuilder add-ons are not required for this Traccar database.

## 4. Open an administrator PowerShell window

Open Start, search **Windows PowerShell**, right-click **Run as administrator**, and accept the normal Windows UAC prompt. Use the same bootstrap Windows account throughout. Do not bypass UAC or change machine execution policy to force scripts to run. If policy blocks reviewed local scripts, resolve it through the computer's approved policy process.

Navigate to the workspace:

```powershell
Set-Location -LiteralPath 'C:\Development\valryde\valryde-infra'
```

Verify the actual token; the result must be `True`:

```powershell
([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
```

Record your Python executable once in this window. Replace the example with its real path:

```powershell
$PythonExecutable = 'C:\Path\To\Python\python.exe'
```

```powershell
& $PythonExecutable --version
```

The following commands are separate steps. Read each result before continuing; do not paste the whole guide as one automatic batch.

## 5. Run the fresh-install safety check

```powershell
.\scripts\Test-DeploymentPreflight.ps1
```

Continue only when JSON shows `Outcome: PREFLIGHT_PASSED_ONLY`, `Elevated: true`, no blockers, sufficient memory/disk and unused target ports/services/data path. **This script can exit normally while reporting BLOCKED; read the JSON, not just the process exit code.** It is a fresh-install preflight, not an installed-server health check. It intentionally blocks on an existing ERWIN-style installation.

Close unused apps manually and repeat if memory is low. Never stop unrelated PostgreSQL services or change ports merely to make this check pass. The current baseline checks the standard C: paths and ports; custom deployment layouts require a coordinated script review, not just changing one path parameter.

## 6. Stage and verify official Traccar

```powershell
.\scripts\Get-TraccarPackage.ps1
```

Require `Version: 6.16.0`, `OfficialDigestMatched: true` and `Installed: false`. This downloads the official Windows release, verifies its published SHA-256 and the reviewed extracted installer hash, and stages it beneath this user's `%LOCALAPPDATA%\VALRYDE\staging\traccar-6.16.0`.

The reviewed package was not Authenticode-signed: the trust evidence is the official release asset digest, not a claimed publisher signature. A digest mismatch is a stop condition. Do not manually launch the installer now; the project helper configures PostgreSQL/JDBC and permissions before deliberate service startup. See [official Windows installation](https://www.traccar.org/windows/) and the [pinned release](https://github.com/traccar/traccar/releases/tag/v6.16.0).

## 7. Create the isolated PostgreSQL service and database

```powershell
.\scripts\Install-DevelopmentPostgreSQL.ps1
```

Read `docs\deployment\POSTGRESQL_INSTALLATION.json`; require `Outcome: POSTGRESQL_READY`. A partially completed or blocked run needs investigation before another attempt. The script refuses to overwrite an existing cluster or credential bundle.

The helper performs initialization, SCRAM authentication, fresh generated passwords, restricted storage permissions, and only the new automatic Windows service. It creates `traccar_db` owned by `traccar_svc` and verifies authenticated access after restarting only the new service. The role is not a PostgreSQL superuser and cannot create roles or databases. A separate `valryde_pg_admin` account administers this new cluster.

Development settings are 64 MiB shared buffers, 20 maximum connections, service role connection limit 5, work memory 4 MiB and maintenance memory 32 MiB. The database listens only on `127.0.0.1:5434`. Host authentication allows the service role into its dedicated database and the new cluster administrator locally; other host connections are rejected. Existing clusters are not modified.

## 8. Install and configure Traccar as a Windows service

```powershell
.\scripts\Install-DevelopmentTraccar.ps1
```

Require `Outcome: TRACCAR_STARTED` in `docs\deployment\TRACCAR_INSTALLATION.json`, and `Outcome: VERIFIED` in `SERVICE_METADATA.json`.

The helper installs the verified package, uses its bundled Java/JDBC driver, writes protected PostgreSQL configuration, prepares writable `logs`, `data` and `override` directories, sets the service account/dependency/recovery settings, then deliberately starts Traccar and checks its private API and database schema. Do not add a separate Java install just for this package.

The JDBC target is `jdbc:postgresql://127.0.0.1:5434/traccar_db?sslmode=disable`, with `org.postgresql.Driver` and the dedicated database role. This local-only configuration is not a remote database TLS policy. The password is rendered privately into ACL-restricted `conf\traccar.xml`; do not copy that file into Git or Markdown. The [official PostgreSQL integration documentation](https://www.traccar.org/postgresql/) explains these driver/URL/user/password settings.

Development caps: Java initial heap 64 MiB, maximum heap 512 MiB, processor count 2, database pool 3 and limited Netty threads. Only OsmAnd is enabled for local simulation. Physical tracker protocols must be selected from the real device documentation later.

### Expected service setup and descriptions

Open Start, run `services.msc`, and press F5:

| Display name | Internal name | Startup / dependency |
|---|---|---|
| VALRYDE Traccar - PostgreSQL 18 (Development) | valryde-traccar-postgresql | Automatic; dedicated cluster |
| VALRYDE Traccar - Server (Development) | traccar | Automatic; depends on the dedicated PostgreSQL service |

Both have descriptions explaining their purpose, private endpoints and development scope. Both run as NetworkService in this baseline. This built-in identity is shared by other services using it; separate clusters do not create OS-account isolation. A production Linux deployment should use reviewed separate runtime identities.

Recovery actions restart after 5, 15 and 60 seconds, resetting the failure count after 24 hours. Windows repeats the final configured action for later failures: this is not a three-attempt limit. Investigate repeated crashes rather than relying on recovery indefinitely. The installer applies metadata automatically; the separate `Set-DevelopmentServiceMetadata.ps1` helper is for reviewed metadata repair, not a required extra installation step.

## 9. Bootstrap private users and verify simulated GPS end to end

Before creating accounts manually in the web UI, run the first bootstrap validation on this empty development deployment:

```powershell
& $PythonExecutable .\scripts\Test-TraccarDevelopment.py --phase baseline
```

Require `outcome: SIMULATOR_VERIFIED` in `TRACCAR_SIMULATOR_baseline.json`. It creates the private local admin and a non-admin read-only service account, links two clearly named synthetic devices, sends stationary/moving fixes and verifies REST authentication, history/latest positions, authenticated socket handshake and fresh socket pushes. It also checks unauthenticated access rejection and service-account write denial. It intentionally writes synthetic records into this development database.

The [OsmAnd protocol](https://www.traccar.org/osmand/) supports the HTTP parameters used here; this configuration explicitly uses port 5055. This does not establish the protocol/port for a future physical tracker. An events endpoint returning an empty array proves endpoint access, not event generation. Simulator proof is not hardware, cellular, GNSS or fleet-capacity certification.

## 10. Prove backup, restore and restart recovery

This next step creates a private local backup, restores it into a separate test database, and deliberately restarts only the two new services. Run it before other users depend on this development installation:

```powershell
.\scripts\Test-DevelopmentRecovery.ps1 -PythonExecutable $PythonExecutable
```

Require `Outcome: RECOVERY_VERIFIED` in `RECOVERY_VERIFICATION.json` and `outcome: RESTART_SIMULATOR_VERIFIED` in `TRACCAR_SIMULATOR_after_restart.json`. Confirm source snapshot/restore counts match, both new services recover, listeners remain loopback-only, and fresh REST/socket fixes are received after restart. This script retains `traccar_restore_check`; it refuses to overwrite/drop that database on a later run. Do not delete it just to rerun the script. A repeated restore exercise needs a separately reviewed unused target name.

The validation Python phase named `after-restart` does not restart services itself; the PowerShell recovery helper performs the actual restart. A successful service restart is not a Windows reboot test. Perform a planned reboot separately after saving work, then verify services and connections before relying on unattended startup.

## 11. Open Traccar and connect pgAdmin

Open **http://127.0.0.1:8082** in a browser on the server. The Traccar web account and PostgreSQL database account are different credentials; neither is a Windows login. The scripts generate them rather than installing a shared default password.

The private bundle contains `TraccarAdminEmail`, `TraccarAdminPassword`, `TraccarServiceEmail`, `TraccarServicePassword`, `PgAdminUser`, `PgAdminPassword`, `PgServiceUser` and `PgServicePassword`. Retrieve only the field you need, from the same Windows bootstrap account. This single-line command copies the **database service password** to the clipboard without printing it:

```powershell
Add-Type -AssemblyName System.Security; Set-Clipboard -Value (([Text.Encoding]::UTF8.GetString([Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes('C:\ProgramData\VALRYDE\secrets\development.dpapi'), $null, [Security.Cryptography.DataProtectionScope]::CurrentUser)) | ConvertFrom-Json).PgServicePassword)
```

For browser login, use the same command with the final field changed to `TraccarAdminEmail` and then `TraccarAdminPassword`, copying/pasting each separately into its field. Do not print the whole decrypted object, include it in screenshots, or send it through chat. Clear the clipboard after use with `Set-Clipboard -Value ''`; remove the copied secret from Windows clipboard history if enabled. Keep clipboard sync/history out of secret-handling workflows.

In pgAdmin, **Register > Server**:

| Field | Value |
|---|---|
| General: Name | VALRYDE - Traccar PostgreSQL 18 (Development) |
| Host | 127.0.0.1 |
| Port | 5434 |
| Maintenance database | traccar_db |
| Username | traccar_svc |
| Password | Paste the locally retrieved PgServicePassword |
| Role / SSH tunnel | Leave unset for this local connection |

Save the registration. Password saving is optional under your local pgAdmin security settings. Read-only browsing is sufficient for normal inspection; do not edit Traccar tables manually. ERWIN had 51 public tables on this version; verify the new host instead of treating that historical count as automatic proof. A `no password supplied` error means the password field was empty, not that the database needs reconfiguration.

DPAPI protects the bootstrap bundle using this Windows user context. It is not a portable backup or a Linux secret format. The Traccar runtime necessarily also has the DB password in its protected XML. Do not give the future Bridge the entire bundle: it also contains administrator passwords. Provision only the read-only Traccar service credentials into the Bridge's separately approved runtime storage.

## 12. Daily operation: no reinstall or reconfiguration

After normal Windows startup both services should start automatically. Open the browser address. There are usually no setup steps to repeat.

If stopped, use Services to start PostgreSQL first and Traccar second. Equivalent commands in an administrator window:

```powershell
Start-Service -Name valryde-traccar-postgresql
```

```powershell
Start-Service -Name traccar
```

Read-only quick check:

```powershell
Get-Service -Name valryde-traccar-postgresql,traccar
```

```powershell
Invoke-RestMethod 'http://127.0.0.1:8082/api/server' | Select-Object version,registration
```

```powershell
Get-NetTCPConnection -State Listen | Where-Object LocalPort -in 5434,8082,5055 | Select-Object LocalAddress,LocalPort,OwningProcess
```

Require both services Running and these listeners only on 127.0.0.1. The public server-info response is a basic health check, not authenticated REST/socket proof. For development integration checks, the Python validation sends more synthetic fixes; it is not a read-only health probe.

To shut the stack down deliberately, stop Traccar before its dedicated PostgreSQL. Never stop unrelated PostgreSQL services. A sleeping or powered-off laptop cannot serve tracking; review plugged-in power/sleep/lid behavior before an unattended test. Do not silently change the owner's power settings or reboot while work is open.

## 13. Backups, migration and rollback

The recovery test proves one protected local dump/restore exercise. It does not configure daily backups or protect against disk/laptop loss. Before collecting important data, establish an encrypted off-host destination, backup schedule, retention, monitoring and repeatable restore procedure. Store dumps and private configuration outside Git. Use authenticated `pg_dump -Fc` and `pg_restore`, as described in [PostgreSQL's SQL dump documentation](https://www.postgresql.org/docs/18/backup-dump.html); a dump does not include cluster-wide roles. Preserve/re-create the required roles and securely back up configuration/credential recovery material separately.

For a fresh machine, generate new secrets. For migration, first preserve the old installation and a consistent backup of only the dedicated Traccar DB; restore into an isolated validation target and verify before cutover. Registered devices, unique IDs, users, permissions and history reside in that database. Device-side APN/server-address settings and Bridge runtime configuration need separate handling. Never migrate by copying a running PostgreSQL data directory or treating the DPAPI file as portable credentials.

On installation failure, stop progressing and inspect the stage report plus protected local logs. Do not automatically uninstall PostgreSQL, drop a database, remove the data folder, or rerun initialization. Preserve partial state and backups. If the newly installed Traccar is repeatedly failing, stop only that new service during investigation. Correct the specific new-install error, restore protected configuration only after reviewing changes, and retry the relevant stage under a reviewed recovery plan. See [recovery runbook](RECOVERY_RUNBOOK.md).

Future production on Vultr/Linux uses the same separation of responsibilities but a different installation/service/security adapter. See [Linux/Vultr migration handoff](LINUX_VULTR_MIGRATION_HANDOFF.md). Select the supported distribution, capacity, TLS/VPN, device protocol exposure, monitoring, retention and off-host backups before provisioning. Do not copy laptop memory caps or Windows service commands as production defaults.

## 14. Troubleshooting and completion checklist

| Symptom | Next action |
|---|---|
| Preflight BLOCKED | Read its exact blockers; free resources manually, verify admin token or investigate existing paths/ports. Do not lower the safety budget. |
| PostgreSQL binaries missing/wrong version | Correct prerequisite distribution/path; do not change an existing cluster or bypass version checks. |
| DPAPI cannot decrypt | Confirm original bootstrap Windows account/profile. Do not extract another user's secrets or reset database passwords casually. |
| Installer/API fails | Inspect the current stage JSON and protected logs; check dedicated DB service and JDBC target. Never publish full XML/logs containing secrets. |
| Access denied for override directory | Confirm this new installation's writable directory ACLs; the updated installer prepares override. Avoid granting broad write access to Program Files. |
| Service-account API write returns HTTP400 | On tested 6.16.0, permission denial can return 400 with an explicit SecurityException. Validation checks the permission error, not every generic 400. |
| Restore-check DB already exists | Preserve it. Use a separately reviewed fresh restore target for another exercise. |
| Browser fails on another computer | Loopback is intentionally local. Establish an approved private/TLS access design; do not expose the DB or all Traccar ports. |

Record each item on the new host:

- [ ] Host, versions, RAM/disk, existing services and bootstrap identity inventoried.
- [ ] Official package integrity verified; fresh-install preflight passed.
- [ ] Dedicated PostgreSQL role/database authenticated after new-service restart.
- [ ] Traccar uses PostgreSQL; schema initialized; both services have Automatic startup and descriptions.
- [ ] All three project listeners are loopback-only; no unexpected exposure.
- [ ] Private admin/service authentication, write denial and authenticated socket verified.
- [ ] Two labeled synthetic fixtures produce fresh stationary/moving REST/history/socket evidence.
- [ ] Protected local backup restored separately and restart persistence verified.
- [ ] Actual browser login checked; planned Windows reboot tested separately if unattended use is needed.
- [ ] Backup schedule/off-host recovery decision and remaining hardware/Bridge gates recorded honestly.
- [ ] Persistent infrastructure status and sanitized Agent B handoff updated for this host.

Only mark local development SERVER_READY after its actual checks pass. Keep physical GPS pending until the two real devices are tested. This guide changes no Agent A/B contracts and does not deploy the Bridge, open network ports, install on ERWIN again or provision Vultr.
