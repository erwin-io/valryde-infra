# Ubuntu runtime validation plan

2026-10-21 Codex takeover update: **DEFERRED_FOR_MVP**. This preserved Claude plan
is not the next active milestone. Windows validation takes priority; no Linux
runtime/provisioning has been executed or newly authorized.

State: PLAN ONLY / NOT EXECUTED. Prepared 2026-10-21 by the Infrastructure Agent
(Claude executor). Running it needs a separately owner-approved disposable host.
Never run any step on ERWIN or a host carrying data/services you need to keep.

## 1. Test environment

| Item | Requirement | Why |
|---|---|---|
| OS | Ubuntu 24.04 LTS Server, x86_64, real systemd as PID 1 | `common.sh` refuses anything else |
| Host type | Disposable VM with snapshot/revert (local hypervisor or a separately approved cloud dev VM) | Snapshot revert is the primary rollback |
| vCPU | 2 | Matches `traccar.processors` cap |
| RAM | 8 GiB recommended, 6 GiB minimum | `memory_gate` needs 4096 MiB *available* before each stage; do not lower it silently |
| Disk | 60 GiB recommended, 50 GiB minimum | Preflight needs 37 GiB free on /var/lib; backup/restore need a 20 GiB reserve plus growth |
| Clock | NTP synchronized (`timedatectl`) | Preflight stop condition |
| Network out | HTTPS to Ubuntu mirrors, apt.postgresql.org, www.postgresql.org, api.github.com, github.com | PGDG key/packages, Traccar release digest/download |
| Network in | SSH only; no other inbound rule | All service listeners stay on 127.0.0.1 |

Not recommended:
- WSL on ERWIN: systemd isn't guaranteed, it shares ERWIN's constrained memory,
  and localhost forwarding can collide with ERWIN's live 5434/8082/5055 listeners.
- A VM hosted on ERWIN: it doesn't have the RAM headroom recorded in the status.
- Any Vultr VM before a separate provisioning, cost and network decision.

## 2. Approvals required before starting

1. Owner names the host and confirms it is disposable.
2. Sudo access granted to the operator.
3. Reviewed PGDG `postgresql-18` revision chosen (`scripts/validate/pgdg_versions.py`).
4. Agreement that the synthetic fixtures `VALRYDE-SIM-0001/0002` may be written there.

## 3. Execution steps

Follow [README.md](README.md) exactly. Take a VM snapshot before each install stage.
After each step, record the exit code, final marker line and any evidence filename.

| # | Command (from /srv/valryde-infra, `CFG=/etc/valryde/deployment.json`) | Pass condition |
|---|---|---|
| 0 | `sudo apt-get install shellcheck` then `bash tests/linux/check-static.sh` | ShellCheck runs; record findings separately from Bash syntax |
| 1 | `python3 -B -m unittest discover -s tests/common -p 'test_*.py' -v` | 12 tests OK on Linux Python |
| 2 | `sudo bash platforms/linux/install/preflight.sh "$CFG"` | `PREFLIGHT_PASSED_ONLY` |
| 3 | snapshot; `sudo bash platforms/linux/install/packages.sh "$CFG"` | `POSTGRESQL_PACKAGES_READY`; `pg_lsclusters` empty; createcluster.conf restored |
| 4 | snapshot; `sudo bash platforms/linux/install/postgresql.sh "$CFG"` | `POSTGRESQL_READY` |
| 5 | Inspect: `sudo cat /etc/postgresql/18/valryde/pg_hba.conf`; `ss -ltnup` | HBA as rendered; 5434 on 127.0.0.1 only |
| 6 | snapshot; `sudo bash platforms/linux/install/traccar.sh "$CFG"` | `TRACCAR_STARTED`; `systemd-analyze verify` passed inside the script |
| 7 | `systemd-analyze security traccar.service` | Record exposure score; no change required for dev |
| 8 | `services.sh "$CFG" simulate` | Report outcome `SIMULATOR_VERIFIED` |
| 9 | `services.sh "$CFG" connectivity` then `health` | `CONNECTIVITY_VERIFIED`; health JSON loopback-only |
| 10 | `backup.sh "$CFG"`; record device/position counts | Dump + .sha256; TOC PASS |
| 11 | `restore-check.sh "$CFG" <dump> valryde_restore_first` | Counts equal the step-10 counts |
| 12 | `services.sh "$CFG" verify-restart` | `RESTART_SIMULATOR_VERIFIED` |
| 13 | Planned `sudo reboot`, then `health` and `connectivity` | Both units auto-start; checks pass |
| 14 | Browser login via `ssh -L 8082:127.0.0.1:8082` | Admin UI login works; no public listener |
| 15 | `journalctl -u traccar -u postgresql@18-valryde` review | No password/JDBC secret in logs; no permission-denied writes |

Specific items to watch (raised in source review, unverified until run):
- Traccar writes outside logs/data/override (e.g. a media directory) fail under
  `ProtectSystem=strict`; add the path to `ReadWritePaths` only if logs show it.
- The Makeself payload must contain `tracker-server.jar` and `jre/bin/java`.
- `server.statistics` empty value and loopback `osmand.address` behave as on Windows.
- `wait_api` treats a response without `version` as a crash rather than a retry.

Stop on the first failure. Don't rerun a stage: every stage refuses existing paths
by design. Copy the failure output, then roll back (section 4) and retry from the snapshot.

## 4. Rollback

Primary: revert the VM to the snapshot taken before the failed stage. Before
reverting, copy `/var/lib/valryde/evidence/` and the failure output off the VM.

Manual rollback only for a disposable host without snapshots. These commands delete
data and are approved only for that host, never ERWIN:

| Stage | Undo (reverse order) |
|---|---|
| traccar | `systemctl disable --now traccar`; remove `/etc/systemd/system/traccar.service`; `systemctl daemon-reload`; remove `/opt/traccar` and `/etc/valryde/secrets/traccar-original.xml`; `userdel valryde_traccar`; review then remove `/var/tmp/valryde-traccar.*` |
| postgresql | `pg_dropcluster --stop 18 valryde`; remove `/etc/valryde/secrets/development.json`, `/etc/valryde/secrets/initial-postgresql-config/`, `/var/lib/valryde/installation.json` (keep evidence) |
| packages | `apt-get purge postgresql-18 postgresql-client-18 postgresql-common postgresql-client-common`; remove `/etc/apt/sources.list.d/valryde-pgdg.sources` and `/usr/share/keyrings/valryde-pgdg.asc`; `apt-get update`; confirm `/etc/postgresql-common/createcluster.conf` is gone or original |

After rollback, rerun preflight; it must pass before any stage is retried.

## 5. Reporting

Record results in the infrastructure status and the Ubuntu column of the
[acceptance matrix](../../operations/ACCEPTANCE.md). Keep evidence files outside the
repository; record only sanitized summaries. Linux becomes VERIFIED for development
only after steps 0–15 pass. This plan does not cover Vultr production, physical GPS
or the Agent B Bridge.
