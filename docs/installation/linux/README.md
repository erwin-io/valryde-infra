# Ubuntu24.04 LTS x86_64 installation

2026-10-21 owner directive: **LINUX_RUNTIME_DEFERRED_FOR_MVP**. Preserve this source
and plan; no Linux VM, installation or Vultr provisioning is authorized by the
current Windows validation assignment. The procedure below is a future plan.

State: SOURCE IMPLEMENTED / FRESH INSTALL UNTESTED. First use an owner-approved
disposable Ubuntu24.04 Server/Desktop x86_64 VM or computer. Other distributions
and ARM are not implemented. No Docker is required. Vultr production is disabled.

## 1. Prepare the approved test host

Check CPU/RAM/swap/disk, existing services, package policy, backups and systemd/NTP.
Development defaults require 4096MiB available RAM and 37GiB free disk; do not
silently lower them. They are local safety budgets, not production certification.
Close optional applications manually. Review laptop sleep/power separately.

On that approved host only, install these package prerequisites through normal sudo:

```bash
sudo apt-get update
sudo apt-get install --no-install-recommends python3 curl ca-certificates gnupg unzip iproute2
```

Put a trusted source copy at /srv/valryde-infra, protected against untrusted edits
because root will execute its scripts. Keep runtime/secrets outside source. Invoke
scripts via bash; no executable-bit preservation from Windows is required. Use LF.

```bash
cd /srv/valryde-infra
sudo install -d -m 0700 /etc/valryde
sudo install -m 0600 config/linux/development.example.json /etc/valryde/deployment.json
python3 scripts/validate/pgdg_versions.py
```

Choose a supported, reviewed full PostgreSQL18 PGDG noble package revision. Set
postgresql.packageVersion using `sudoedit /etc/valryde/deployment.json`. Null is a
deliberate guard against silently installing an unreviewed candidate. For migration,
prefer the same versions initially; do not couple unreviewed upgrades with cutover.

```bash
CFG=/etc/valryde/deployment.json
sudo python3 scripts/validate/configuration.py "$CFG" --provisioning
sudo bash platforms/linux/install/preflight.sh "$CFG"
```

Preflight checks distro/architecture/root/systemd/clock, CPU/RAM/swap/disk, tools,
existing clusters/paths/units and TCP/UDP port conflicts without changing them.

## 2. Install native PostgreSQL packages on a clean host

```bash
sudo bash platforms/linux/install/packages.sh "$CFG"
```

The script verifies the PGDG key fingerprint, configures a scoped signed-by noble
repository and installs the exact configured server/client revision. A temporary
fresh-host policy prevents automatic default main-cluster creation and is removed
afterward. It refuses an existing PostgreSQL installation to avoid upgrading shared
binaries or disturbing clusters. Explicit reuse needs separate inspection/review.

Source/key files remain after a partial failure for diagnosis: do not rerun blindly.
Review apt transactions on the approved host. The
[official Ubuntu package instructions](https://www.postgresql.org/download/linux/ubuntu/)
document the signed source; HTTPS version discovery alone is not signature proof.

## 3. Provision the dedicated database

```bash
sudo bash platforms/linux/install/postgresql.sh "$CFG"
```

Require POSTGRESQL_READY. Native cluster18/valryde uses
/var/lib/postgresql/18/valryde, configuration /etc/postgresql/18/valryde and unit
postgresql@18-valryde.service. Configuration is rendered before first start, with
loopback/SCRAM and conservative budgets. Only this new instance starts. Local
peer access is limited to postgres OS bootstrap; TCP always requires SCRAM.
traccar_svc owns traccar_db without superuser/create-role/create-database rights;
a separate new-cluster administrator is created. Generated credentials stay in
root-owned0600 /etc/valryde/secrets/development.json and are never printed or passed
as command-line arguments. Existing target paths are a stop condition.

## 4. Install/configure Traccar before starting

```bash
sudo bash platforms/linux/install/traccar.sh "$CFG"
```

Require TRACCAR_STARTED. The official6.16.0 x64 package digest is checked against
the reviewed manifest and release API. Makeself extraction uses --noexec, skipping
the vendor root service installer. Payload expectations come from the
[release build source](https://github.com/traccar/traccar/blob/v6.16.0/.github/workflows/release.yml).
Actual extraction/JVM/JDBC behavior must still pass a real Ubuntu test.

The script creates nologin identity valryde_traccar, root-owned software, protected
group-readable JDBC XML, and writable logs/data/override only. The systemd unit has
the PG dependency, automatic startup, restart limits and development JVM caps.
systemd-analyze verify runs before startup. Web/OsmAnd stay loopback-only; firewall
rules are untouched. Preserve staged/partial files for investigation after failure.

## 5. Prove authentication, simulation, backup and restart

```bash
sudo bash platforms/linux/maintenance/services.sh "$CFG" simulate
sudo bash platforms/linux/maintenance/services.sh "$CFG" connectivity
sudo bash platforms/linux/maintenance/services.sh "$CFG" health
sudo bash platforms/linux/backup/backup.sh "$CFG"
sudo bash platforms/linux/backup/restore-check.sh "$CFG" /var/backups/valryde/ACTUAL.dump valryde_restore_first
sudo bash platforms/linux/maintenance/services.sh "$CFG" verify-restart
```

Run each separately and inspect results. simulate intentionally bootstraps private
accounts, two labeled fixtures and stationary/moving positions, then checks REST
and fresh authenticated socket pushes. connectivity-only authenticates without
fixture/position writes. Health separately verifies SQL/schema/services/API/listeners.
Evidence goes to protected /var/lib/valryde/evidence, never ERWIN's reports.

Restore verifies the dump digest and restores only into the unused named validation
database. Compare restored device/position counts with the backup window; the live
source can grow later. No automatic drop/cleanup. verify-restart restarts only the
new services before fresh E2E checks. The Python phase name by itself does not prove
an actual restart. Planned host reboot remains a separate saved-work exercise.

## 6. Use and accept the host

Open http://127.0.0.1:8082 on the host. On a headless test server an approved SSH
local tunnel can provide browser access without a public API listener:
`ssh -L 8082:127.0.0.1:8082 USER@HOST`. Resolve an occupied local port first.
Retrieve individual private account fields only through a secure local root
operator workflow; never print the full bundle to logs/chat. Web and DB passwords
are separate. Provision only service-account credentials to the Bridge.

Follow the [runtime validation plan](RUNTIME_VALIDATION_PLAN.md) for host sizing,
per-stage snapshots and rollback. Complete the [acceptance matrix](../../operations/ACCEPTANCE.md), actual browser
login, reboot, isolated restore comparison and security/log review. Configure
encrypted off-host backups/monitoring before relying on important data. No Linux
VERIFIED claim until real tests pass. Hardware and Agent B Bridge remain separate.
