# Windows 11 installation

Follow the detailed [standard setup guide](../../deployment/WINDOWS_STANDARD_SETUP_GUIDE.md)
for prerequisites, resource gates, bootstrap identity, passwords and pgAdmin.
This is a fresh-host procedure; the current ERWIN runtime is preserved.

Current [Windows MVP audit](../../deployment/WINDOWS_MVP_VALIDATION_REPORT.md) and
[isolated clean-install test plan](FRESH_HOST_VALIDATION_PLAN.md) distinguish live
read-only verification from unexecuted fresh-host installation. Both installer
cores now refuse existing/partial installs before writing reports or reading
credentials. Only the reviewed standard C: layout is supported. Read-only
connectivity requires a fresh --report path and also checks existing history/events;
it sends no telemetry. Do not run the legacy recovery exercise as a health check.

Organized commands from the workspace root, one at a time in an administrator
Windows PowerShell window under the same bootstrap Windows identity:

```powershell
python scripts/validate/configuration.py config/windows/development.example.json --provisioning
.\platforms\windows\install\Test-Prerequisites.ps1
.\platforms\windows\install\Test-DeploymentPreflight.ps1
.\platforms\windows\install\Get-TraccarPackage.ps1
.\platforms\windows\install\Install-DevelopmentPostgreSQL.ps1
.\platforms\windows\install\Install-DevelopmentTraccar.ps1
```

Require PREFLIGHT_PASSED_ONLY in the JSON; a normal preflight exit alone is not
success. Inspect each stage's report before continuing. Archive copied ERWIN
generated reports and SERVICE_METADATA_BEFORE.json as historical evidence before
installing on a new computer. Never delete runtime data to clear safety guards.

Categorized entry points preserve original named parameters/exits. The shared
scripts/install/install.py selector validates --config/--action and is plan-only
unless --execute is supplied. PostgreSQL18.6 binaries are prerequisites; no extra
default cluster is required. Traccar uses its bundled Java. Unsupported Windows
configuration changes fail rather than being silently ignored by the old core.

Shared validation:

```powershell
python scripts/validate/traccar_e2e.py --config config/windows/development.example.json --allow-synthetic-writes --report C:\ProgramData\VALRYDE\evidence\simulator.json
```

This writes two labeled synthetic fixtures/positions. For session/device/socket
handshake only, replace --allow-synthetic-writes with --connectivity-only. Reports
for configured runs must be outside source. Use the original DPAPI bootstrap user.
The legacy scripts/Test-TraccarDevelopment.py preserves its historical write behavior
and must not be mistaken for a read-only probe.

Original controlled recovery exercise:

```powershell
.\platforms\windows\backup\Test-DevelopmentRecovery.ps1 -PythonExecutable 'FULL_PATH_TO_PYTHON_EXE'
```

It refuses an existing traccar_restore_check. New standalone backup/restore helpers
accept fresh target names; see [backup/restore](../../operations/BACKUP_RESTORE.md).
Service descriptions, Automatic startup and dedicated PG dependency are configured
during installation. No reinstall is needed for daily startup. Windows10 has no
approved execution profile; ongoing support/ESU and compatibility need review first.
