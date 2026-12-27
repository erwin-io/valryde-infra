# VALRYDE 01K five-device GPS simulator

Headless, Node.js 24 LTS, plain JavaScript modules, JSON and Windows
PowerShell/Task Scheduler; **no npm dependencies, no database access or
credentials in this project**. It is a synthetic demonstration only, not
measured vehicle location or a production rider service.

## Safe offline test (no network or services)

From this directory:

```powershell
node simulator.mjs --dry-run --ticks=6
npm test
.\Manage-01KSimulator.ps1 -Action Validate
```

Default invocation is dry run. The CLI prints five independent simulated
positions per virtual tick, does not contact Traccar, start a task, write
logs, or send telemetry. A deterministic seed can be supplied as
`--seed=some-demo-seed`; it is never a credential.

## Exact scope and motion

The only allowed device identifiers are:

| Device | Synthetic plate | Initial direction | Approximate starting distance |
|---|---|---|---:|
| VALRYDE-SIM-01K-001 | SIM01K001 | To Urgello | 912 m |
| VALRYDE-SIM-01K-002 | SIM01K002 | To Urgello | 3,420 m |
| VALRYDE-SIM-01K-003 | SIM01K003 | To Urgello | 6,081 m |
| VALRYDE-SIM-01K-004 | SIM01K004 | To Parkmall | 1,898 m |
| VALRYDE-SIM-01K-005 | SIM01K005 | To Parkmall | 4,935 m |

Both directions use their own active Admin-managed canonical line, not
an assumed reversal: To Urgello 7.601 km, To Parkmall 7.592 km. The public
route snapshot is retained for offline tests; the 850.7 m longest
canonical segment is followed by interpolating along the provided line,
not jumping its endpoints. The live runner verifies the same route and
exact active direction IDs before sending. If route geometry changes
or the active direction metadata/status changes, it stops immediately
rather than teleports or invents a path. Restart only after reviewing the
live route plan. Transient network failures, timeouts, HTTP 429 and 5xx
retry serially after 10, 20, then at most 30 seconds. The last successfully
validated route is usable for at most 180 seconds, keeping GPS running
during a short interruption. When that lease expires, all fixes and movement
pause; the task periodically retries and resumes on the regular independent
phases, with no jump or replay, only after the same route has been verified.
A fatal HTTP status, invalid payload or changed route never gets grace.

Each simulated driver has its own seeded random stream, moving pace,
stop density, passenger dwell and variable traffic delays. The model
uses conservative 30 km/h maximum (not a surveyed speed-limit database),
bounded acceleration and braking, and slow terminal seam crossing. Each
arrival at either terminal pauses for an independently randomized 2–5
minutes (120–300 seconds) before the next direction begins. The GPS
cadence stays at ten seconds while stationary, with unchanged coordinates
and zero speed. Passenger stops (8–28 seconds) and traffic stops (10–40
seconds) are separate from terminal pauses. Adjust `terminalDwellSeconds`
in `config.json` only if needed: ascending integer `min`/`max` within
60–900 seconds. If omitted, the same 120–300 second default applies. In a three-hour virtual test, all five completed
multiple legs, passenger and traffic stops, and actual relative progress
changes including overtaking. Fix cadence is ten seconds per vehicle,
staggered by 0, 2, 4, 6 and 8 seconds. Missed ticks are skipped rather
than caught up in a burst. OsmAnd speed is encoded in **knots**.

## Before any live start

- Register the five IDs in the authorized Traccar administrator UI:
  device names `SIM TEST 01K 001` through `SIM TEST 01K 005`, with the
  exact IDs above. Share these with the existing least-privilege Bridge
  account; do not elevate the Bridge role or alter physical tracker IDs.
- Verify that the five matching synthetic vehicle/device mappings and route
  assignments exist. Never attach a synthetic ID to any real jeepney.
- Verify local Traccar HTTP 8082, OsmAnd port 5055, and Bridge health
  port 8091 with its ready tracking lease and Redis connection.
- Only start against an isolated test environment or during an explicitly
  authorized, clearly disclosed demo. If commuter-facing maps could present
  these synthetic vehicles as real transit to unsuspecting commuters, **do
  not start**. Synthetic plates are conspicuous, but a synthetic label alone
  does not guarantee public isolation. The simulator cannot enforce
  downstream audience policy, so the system administrator must do so.

The actual CLI destination is deliberately hardcoded to loopback
`http://127.0.0.1:5055/`, and only these five IDs may be sent. It needs
no Traccar password or Neon/Redis credentials.

## Windows installation and lifecycle

Use the same checked-out infrastructure directory. The task is installed
for the current interactive Windows user (limited privilege), manual on
demand, with no automatic startup/login trigger and no telemetry at install.

```powershell
.\Manage-01KSimulator.ps1 -Action Validate
.\Manage-01KSimulator.ps1 -Action Install
.\Manage-01KSimulator.ps1 -Action Start -ConfirmFiveDevicesReady -AcknowledgeSyntheticDemo
.\Manage-01KSimulator.ps1 -Action Status
.\Manage-01KSimulator.ps1 -Action Stop
.\Manage-01KSimulator.ps1 -Action Uninstall
```

The task runs autonomously once explicitly started, until stopped, the
interactive account ends, or the route monitor detects a fatal failure or changed plan. It does not require
a visible terminal. Installation does not restart Traccar, Redis, or
Bridge. Stop ends only this task; existing live positions naturally
expire on the existing server TTL. Uninstall removes only the verified task
and leaves source, logs, device records and history untouched. Moving the
checkout requires stopping/uninstalling the old task and reinstalling from
the correct checkout. Logs are bounded to two ~5 MiB JSONL files in
`%LOCALAPPDATA%\VALRYDE\GPS-Simulator\logs`. Logs contain synthetic IDs,
synthetic positions and sanitized send errors only, not credentials.

For manual foreground diagnostics after the same approved readiness checks:

```powershell
node simulator.mjs --run --acknowledge-synthetic-demo
```

Ctrl+C to stop.

## Verification limits

Offline virtual-time movement, actual CLI dry-run, local HTTP mock OsmAnd
format/allowlist and Windows PowerShell syntax/CI checks are covered.
Actual server/device registration, live integration with Traccar and the
Bridge, and authorized Commuter visual checks are separate acceptance gates:
do not assume this project alone proves them.


## Separate 04L controlled demonstration (two vehicles)

The original 01K profile and its five fixed device IDs remain unchanged. Use
`node simulator.mjs --profile=04L --dry-run --ticks=6` to validate the approved
04L two-direction path and two independent simulated jeepneys offline.

For a closed, explicitly approved demo, copy `config-04l.example.json` to
`config-04l.local.json` (ignored by Git). Set the two vehicle IDs and plates to
the operator-authorized temporary test registrations only. Do not copy any
physical tracker identifier unless the operator confirms the corresponding
vehicle is solely a test record and the real hardware is not installed or
reporting. Never run against live rider traffic or undisclosed public service.
Before starting, verify both vehicles are Active and assigned 04L, both exact
Traccar registrations are shared with Bridge, no physical transmitter is
using either ID, and Traccar/Bridge/Redis are ready. The `04L` profile requires
exactly two distinct local identities and an explicit `testOnly: true` flag;
there is no remote endpoint override. The existing authorization scope remains
mandatory; the simulator itself cannot enforce downstream public isolation.

Run only after these checks:

```powershell
node simulator.mjs --profile=04L --run --acknowledge-synthetic-demo
```

The local profile file is required for network mode. Offline example identities
never become live automatically. 04L logs have a separate default directory and
01K is unaffected. A canonical geometry change still stops the active profile.

For Windows task management with the separate 04L task:

```powershell
.\Manage-01KSimulator.ps1 -Profile 04L -Action Install
.\Manage-01KSimulator.ps1 -Profile 04L -Action Start -ConfirmDevicesReady -AcknowledgeSyntheticDemo
.\Manage-01KSimulator.ps1 -Profile 04L -Action Status
.\Manage-01KSimulator.ps1 -Profile 04L -Action Stop
```
The original 01K task name and arguments remain compatible.
