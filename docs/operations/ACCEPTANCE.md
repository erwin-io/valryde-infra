# Cross-platform verification and acceptance contract

Offline common checks are unit/configuration tests, not server/hardware proof.
Actual ERWIN runtime evidence remains historical in docs/deployment. Linux evidence
must be collected from an approved Ubuntu24.04 x86_64 host separately, outside source.

| Capability | Windows evidence | Ubuntu evidence required |
|---|---|---|
| OS/arch/privilege/resource/conflict preflight | Existing ERWIN pass before installation; reorganized fresh host untested | Execute native preflight on approved host |
| Dedicated SQL authentication/role limits/loopback | Historical real pass | Native install + health + role/HBA inspection |
| Traccar schema/JDBC/private API | Historical real pass | Correct version/driver/schema + native health |
| REST login/cookie/device/history | Historical real pass | Shared E2E on actual Ubuntu |
| Authenticated socket + fresh fixes | Historical real pass; shared refactor offline tested only | Shared E2E actual fresh IDs, not cached messages |
| Read-only write rejection | Historical HTTP400 explicit permission error | Repeat real denial; generic400 is insufficient |
| Restricted fleet negative case | Not tested with unlinked fixture | Create reviewed isolated unlinked sentinel and prove invisibility; not covered automatically |
| Basic socket reconnect | New two-handshake check source only | Execute shared E2E; network fault/backoff/expiry tests separate |
| Stationary/moving simulation | Two labeled fixtures historically passed | Actual two synthetic fixtures and persisted fixes |
| Event endpoint / event generation | Endpoint passed, zero events; generation untested | Record separately; empty array is not generation proof |
| Controlled restart persistence | Historical dedicated-service pass | services.sh verify-restart plus SQL and new socket/REST proof |
| Backup/archive/isolated restore | Historical dump/restore pass; new helper unexecuted | Digest/restore/schema + snapshot-window counts + API validation |
| Host reboot/power/sleep | Not tested | Planned reboot after saving work; verify automatic recovery |
| Memory/disk/load/retention | Laptop snapshot only | Measure actual host; no production sizing from defaults |
| Physical GPS/IMEI/SIM/APN | Pending; no hardware installed | Exactly two real devices later, Agent F/operator |
| Agent B Bridge runtime | Not deployed by infrastructure work | Agent B-owned review/integration; no app contract changes |
| Off-host encryption/schedule/alerts | Not configured | Approved storage/RPO/RTO, encrypted transfer and restore/alert exercise |

Common validator behavior: configured runs require a development profile and an
external report path. Synthetic writes require explicit opt-in; connectivity-only
performs login/device lookup/socket handshake without telemetry writes. It uses the
private OS credential adapter, never credentials on CLI. Authenticated DB/schema and
privileged restart/restore are platform-native checks; Python phase names do not
attest OS actions. The legacy wrapper retains old fixture-writing behavior.

Offline commands:

```text
python -B -m unittest discover -s tests/common -p 'test_*.py' -v
powershell -NoProfile -File tests/windows/Check-Syntax.ps1
bash tests/linux/check-static.sh
```

No installer/recovery/simulator runtime commands should run merely to test file
organization. ShellCheck and systemd-analyze results must be recorded separately
from Bash syntax. Linux implementation/static success never equals a fresh install
pass, Vultr production approval or physical GPS readiness.
