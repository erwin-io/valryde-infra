# VALRYDE infrastructure — Windows and Ubuntu

One workspace for private Traccar + dedicated PostgreSQL installation, service operations, validation, backups and migration. Agent B owns the future persistent Tracking Bridge. VALRYDE application PostgreSQL/PostGIS remains separate.

Current milestone: **Windows MVP validation first; Linux runtime DEFERRED_FOR_MVP**.
See the [Windows validation release](docs/deployment/WINDOWS_MVP_VALIDATION_REPORT.md),
[isolated fresh-host plan](docs/installation/windows/FRESH_HOST_VALIDATION_PLAN.md) and
[Bridge integration plan](docs/integration/AGENT_B_WINDOWS_BRIDGE_VALIDATION_PLAN.md).

Canonical Windows source: `C:\Development\valryde\valryde-infra`. On Ubuntu, use a trusted source copy such as `/srv/valryde-infra`. Runtime data/secrets stay outside source.

| Profile | Target | Evidence |
|---|---|---|
| windows-development | Windows11 x64 PC/laptop | Historical ERWIN runtime verified; source reorganization checked offline; fresh reorganized install untested |
| linux-development | Ubuntu24.04 LTS x86_64 server/desktop/laptop | Native implementation; offline checks only; Ubuntu installation untested |
| linux-vultr | Ubuntu24.04 x86_64 Vultr Shared CPU VM | Disabled production template; no VPS provisioned/capacity certified |

Windows10 requires separately confirmed ongoing support/ESU and compatibility; no approved execution profile yet. Other Linux distributions and ARM are not implemented/verified. Docker is not required.

## Choose your setup

- [Windows installation](docs/installation/windows/README.md) and [detailed standard guide](docs/deployment/WINDOWS_STANDARD_SETUP_GUIDE.md).
- [Ubuntu installation](docs/installation/linux/README.md).
- [Vultr preparation](docs/installation/linux/VULTR_PREPARATION.md), planning only.
- [Configuration](docs/architecture/CONFIGURATION.md) and [architecture](docs/architecture/CROSS_PLATFORM.md).
- [Daily services](docs/operations/SERVICES.md), [backup/restore](docs/operations/BACKUP_RESTORE.md), [security](docs/security/HARDENING.md), [migration](docs/migration/WINDOWS_TO_LINUX.md).
- [Acceptance matrix](docs/operations/ACCEPTANCE.md) and [cross-platform implementation report](docs/deployment/CROSS_PLATFORM_IMPLEMENTATION_REPORT.md).

```text
config/                     Shared schema/version manifest and OS examples
platforms/windows/          Categorized install/service/security/backup/maintenance entry points
platforms/linux/            Ubuntu native adapter, systemd units and recovery tools
scripts/install/            Profile-aware stage selector (plan-only by default)
scripts/validate/           Shared config, REST/socket and synthetic GPS checks
scripts/backup/             Profile-aware backup selector (plan-only by default)
scripts/migration/          Preservation verifier
scripts/*.ps1               Existing Windows sibling-dependent implementation retained
scripts/Test-TraccarDevelopment.py  Compatibility wrapper over shared validation
 tests/                     Offline common, Windows and Bash checks
 docs/installation/         Windows, Ubuntu and Vultr guides
 docs/deployment/           Historical ERWIN evidence and implementation reports
 docs/operations/           Daily use, backup/restore and acceptance
 docs/migration/            Windows-to-Linux cutover/rollback
 handoffs/                  Existing ownership/authorization records
 backups/workspace-migration/ Recoverable sanitized source snapshots, not DB backups
```

Example offline commands (use python3 on Ubuntu):

```powershell
python scripts/validate/configuration.py config/windows/development.example.json
python scripts/install/install.py --config config/windows/development.example.json --action preflight
python -B -m unittest discover -s tests/common -p 'test_*.py' -v
```

The selector only executes a stage with `--execute`. Fresh installation must not run against the existing ERWIN deployment. The original PowerShell commands remain compatible; their sibling imports/report paths stay in place behind categorized entry points. See [relocation map](docs/deployment/evidence/RELOCATION_MAP.json).

Credentials, dumps, logs, downloaded packages and private profiles do not belong in Git. `.gitignore` is a safeguard, not a substitute for protected external storage. No Git repository was initialized or pushed. Preserve existing evidence and the old rollback workspace.

Use the single [infrastructure status](docs/agent-status/TRACCAR_INFRASTRUCTURE_STATUS.md). The existing [Agent B handoff](docs/integration/AGENT_B_TRACCAR_CONNECTIVITY_HANDOFF.md) remains the observed Windows provider contract; Linux runtime evidence is pending and must be recorded separately.
