# Agent B Bridge 13a â€” Windows integration plan

## Final bounded integration result — 2026-10-21 17:21+ +08

Final PR evidence publication:9d009d5a9467c498125d54c8f844dabacd3cc6c3, documentation-only; independently refreshed API CI/GitGuardianSUCCESS, PR remainsOPEN. Tested runtimef8722b1 unchanged; merge remains Agent G/owner decision.

Separate milestones **PROVISIONED**, **CREDENTIAL_CONSUMPTION_VERIFIED**, and
**LIVE_BRIDGE_TEST_PASSED** have passed. The latter two are Agent B's actual runtime
evidence at f8722b12e3509b83359388370b99ceed52bd1f47, not Infrastructure mock tests.
See [sanitized B summary](../deployment/evidence/dpapi-provisioning-20261021/agent-b-live-summary.json)
and [independent postflight](../deployment/evidence/dpapi-provisioning-20261021/privacy-and-postflight-audit.json).

B's native live test passed1test/61.30s with real provider keepalive. Separate bounded
harness verified2devices/latest2/history6each/events0each, native socket messages,
1real keepalive,1client-only close/reconnect,2device+2position REST reconciliation,
loopback8091 health503->200->503->200->503, controlled1000ms CLIENT silence timeout
and graceful stop<10s. That timeout does not prove default120s/provider outage behavior.
Twenty captured Bridge log lines passed B's privacy checks;4tracked sessions logged
out/alreadyinvalid. No new GPS/native events/hardware or Stage13b persistence claimed.
Invalid/duplicate/future/order handling remains prior deterministic software evidence.

B reports both childrenHasExited/exit0 and cleared child/parent secret overrides.
Historical child PIDs were not recorded; final process/listener scans verify no
matching BridgeNode or8091listener. Independent Infrastructure postflight confirms
all4services/PIDs and2device/12position/0event counts unchanged, backupdigestmatching,
private artifact retained, protected Erwin/SYSTEM ACLs and authorized DPAPI decode
still pass, all artifact ancestors nonreparse. Infrastructure scanned only B-specified
evidence log for service credential values/cookieheaders/syntheticuniqueIDs: none.
No account/service/config/DB/firewall changes, plaintext secret files, telemetry or
permanent service. Wrong-user actual execution NOT_RUN; documented identity limits
remain. Agent G review/merge decision and permanent service gates remain separate.
Earlier pending-milestone statements below preserve intermediate chronology.


## Restricted provisioning executed — 2026-10-21 17:15 +08

**TRACCAR_INFRA_DPAPI_PROVISIONED.** Owner approval verified from the actual human
release in B's chat (attachment7c6c38ae-8a1e-4090-ae56-0ac8d8cb0148); the earlier
method-first gate is resolved. [Provisioning evidence](../deployment/evidence/dpapi-provisioning-20261021/).

- PROVISIONED: passed. Exact approved external file `C:\Users\Erwin\AppData\Local\VALRYDE\Bridge\.env.bridge.dpapi`, Windows DPAPI CurrentUser binary encrypted UTF8 JSON, exactly TRACCAR_EMAIL/TRACCAR_PASSWORD. Source config confirms EMAIL, not illustrative USER.
- Authorized identity ERWIN\Erwin/S-1-5-21-584510113-994235267-2367114475-1001 independently confirmed by B. Both file/directory ownerErwin, DACL inheritance disabled, exactly that SID and SYSTEM S-1-5-18 explicit FullControl. No other DACL grants; file/directory/all ancestors reparse-checked.
- Provisioner read only existing integration-account fields from secure input; no admin credential property use/authentication and no unrelated fields copied. Private ACL established before secret input/write, ciphertext CreateNew/no overwrite, explicit file ACL and roundtrip verified. No plaintext credential file, account/config/server change or scope change.
- Authorized DPAPI decryption/2key validation passed independently via `platforms/windows/security/Test-BridgeServiceCredential.ps1 -ReportPath NEW_EVIDENCE_PATH`. CREDENTIAL_CONSUMPTION_VERIFIED by B and LIVE_BRIDGE_TEST_PASSED remain pending separate B runtime evidence; provider REST/socket proof is not Bridge proof.
- Actual wrong-identity execution NOT_RUN: no other approved user/session and no impersonation/new-account permission. Restricted DACL and reviewed CurrentUser scope provide ordinary identity protection; they do not sandbox same-user processes or prevent privileged takeover. No machine-wide scope/key export/identity workaround.
- Provisioned metadata was sent to B; only B's temporary launcher may read this SERVICE-ONLY file and inject exactly2credential fields plus nonsecret flags into its bounded child. No bootstrap/JDBC file access or dotenv parsing of ciphertext. Clear environment/dispose decrypted buffers and stop temporary child after test; retain encrypted artifact/private ACL.

### Manual lifecycle and post-test audit

After B stops its bounded child, confirm parent/descendant PIDs are gone, port8091
is released, no new permanent service/task exists, and logs/files contain no
plaintext password/session token. B owns its child/log audit; Infrastructure verifies
service states/PIDs, provider counts, and service-file ACL/reparse invariants. Preserve
sanitized evidence. Retain ciphertext; do not delete automatically.

For owner-authorized revocation, stop the specific temporary consumer first, verify
the exact regular-file target/owner/ACL and absence of consumers, then remove only
that approved `.env.bridge.dpapi` file with a literal-path operation. No recursive
folder deletion and no bootstrap bundle/account changes. This session does not
execute removal. Rotation of existing Traccar credentials requires separate account
change approval. Artifact replacement also requires a reviewed replacement workflow:
current provisioner is fresh-only and refuses existing Bridge directory; do not delete
its directory merely to bypass that guard. DPAPI blob is host/user-bound, not a
portable backup. Future dedicated runtime identity/private secret requires its own
approved provisioning; current scope remains Erwin temporary development testing.

Earlier support/proposal sections below are historical and superseded where they
say credentials unprovisioned or method approval pending.


## Current integration-support release â€” 2026-10-21

**TRACCAR_INFRA_AGENT_B_INTEGRATION_READY â€” provider verified; credential delivery OWNER_APPROVAL_PENDING.**
Tech Lead accepted the previous Windows source-audit/non-destructive validation checkpoint.
This support release prioritizes B; do not provision the proposed fresh Windows test host yet.
Linux runtime remains deferred. The dated earlier planning text below is retained.

### Actual provider revalidation

16:40 +08 refresh under the byte-identical reissued support directive: [new evidence](../deployment/evidence/agent-b-support-20261021-1640/) confirms the same restricted device/history/events/socket access, unchanged service states/PIDs and matching backup digest. Port8091 unoccupied, firewallAccessDenied, available RAM1790MiB/89%commit. No credential directory/file or new account/ACL created; the prepared delivery-method approval remains pending. No source changes or repeated offline tests in this refresh. Earlier evidence below is retained with its original time.


Evidence: [agent-b-support-20261021-104331](../deployment/evidence/agent-b-support-20261021-104331/).
Services remain Running/Automatic with unchanged PIDs and dedicated loopback bindings
5434/8082/5055. Traccar reports6.16.0, PG18.6; read-only SQL still shows51tables,
2devices/12positions/0events. Existing account is non-admin, readonly/deviceReadonly/
limitCommands; exactly fixtures VALRYDE-SIM-0001/0002 visible. Latest2positions,
6history rows/device, empty event arrays, two authenticated socket handshakes pass.
No write-denial probe, new device/negative fixture, telemetry or account changes.
An empty event array proves authorized endpoint access, not event generation.
No cached socket data is reported as a fresh GPS push. Firewall inspection remains
AccessDenied/operator-gated. Port8091 was free at inspection; B must recheck immediately
before binding. Available RAM2018MiB/87%commit: avoid parallel heavy tests or a local VM;
this does not change the4096MiB installation/start safety target or authorize restarts.

### Concrete service-only credential proposal

| Item | Prepared method; no credentials provisioned yet |
|---|---|
| Temporary test identity | ERWIN\\Erwin, same authorized bootstrap user; no new Windows account |
| Proposed external file | `C:\Users\Erwin\AppData\Local\VALRYDE\Bridge\.env.bridge.dpapi` |
| Contents | CurrentUser DPAPI-encrypted UTF8 JSON with exactly TRACCAR_EMAIL and TRACCAR_PASSWORD for the existing restricted integration account |
| Filesystem access | New private Bridge directory, inheritance disabled; only ERWIN\\Erwin and SYSTEM; private file inherits those entries |
| Repository exclusion | File is outside both repos. Infrastructure ignores `*.dpapi` and `.env.*`; B worktree `git check-ignore --no-index -v .env.bridge.dpapi` confirms `.gitignore:70:.env.*`. No API ignore file edited |
| Provisioner | `platforms/windows/security/Prepare-BridgeServiceCredential.ps1`; default PLAN_ONLY reads no secret and creates no private path. Explicit -Apply is reserved for owner approval |
| Bootstrap access | Approved provisioner decrypts bootstrap bundle in memory only to select the two integration fields; never accesses administrative properties, logs values, passes the bundle or uses administrator authentication |
| Handoff | Give B only this nonsecret path/format/identity. A B-owned bounded launcher decrypts this SERVICE-ONLY file into the child environment, selects exactly two keys, adds private base URL/test flags, starts its approved test, and clears/disposes environment afterward |
| Plaintext handling | No plaintext file, clipboard, command arguments or screenshots. DPAPI JSON is not dotenv syntax: never pass this binary file to dotenv/config |
| Existing state | Directory absent at inspection; no file created; no password/user/link/ACL/service/database changed. Default plan tested; real -Apply unexecuted |
| Failure/rollback | Provisioner refuses existing private directory/reparse ancestors/overwrite; retains partial state with sanitized error. On rejection/cancel do not provision. Future revocation removes only approved service-only artifact after explicit review; account rotation/deletion is separate approval |

Approval requested is narrowly scoped to creating that new private directory/file and
exporting only the existing integration-account pair into its protected DPAPI record.
No credential is copied into B's checkout. No account or running service change is needed.
The source provisioner is reviewable and the default plan has been executed, but it
must not be invoked with -Apply until that exact local delivery is approved.

**Identity limitation:** same-user development testing is not an OS sandbox. Other
processes running as Erwin retain Erwin's ambient permissions; giving a service-only
path does not revoke those permissions or cryptographically isolate them from the
bootstrap bundle. B is explicitly instructed not to open that bundle. Enforced
separation requires the separately approved dedicated service identity described below.
DPAPI ciphertext is host/user bound and is not a portable credential backup.

### Agent B coordination and current head

B confirmed no bootstrap/JDBC/admin access and no live execution before delivery.
It reports a Node24 TCP-close test assertion correction and validated unit/build results;
these are B's software evidence, not Infrastructure's live Bridge proof. Follow-up PR10
head was `53eff6562c45a2eda54078e510453762d241bcec`; a subsequent documentation-only
update moved remote head to `f8722b12e3509b83359388370b99ceed52bd1f47` (OPEN,
initial CI in progress; final CI/GitGuardian success). These supersede dee206d
recorded below; compared follow-ups change tests/documentation, not runtime source.
Recheck remote head/checks before test.
Infrastructure did not modify the API checkout or PR. B owns source/test execution;
the bounded native-socket/keepalive test remains NOT_RUN while delivery is pending.

The current owner release authorizes preparation/support for B's bounded live test;
PR merge/implementation acceptance is not an additional prerequisite to that
already-authorized test. Earlier 'after acceptance' wording below is historical.
Implementation plus live-evidence acceptance remain mandatory before a persistent
Windows service. Actual local credential provisioning still needs the explicit
method-first owner decision requested above.

### Future Windows service deployment â€” plan only

1. After implementation and authenticated live evidence acceptance, obtain separate
   approval for a local non-admin runtime identity such as `.\valryde_bridge`, service
   logon right, private runtime/log folders, service-only secret provisioning and a
   reviewed/pinned Windows service wrapper. Do not reuse the bootstrap user or
   NetworkService by assumption. No user/service is created now.
2. Deploy the exact accepted built Bridge release separately from Fastify. Bootstrap
   dependency is dedicated PG -> Traccar -> provider readiness -> Bridge; propose SCM
   dependency on `traccar` plus bounded application readiness/retry, not forced PG restart.
3. Provision a new service-only secret under the actual runtime identity using an
   identity-appropriate DPAPI/private store, ACL restricted to that identity/SYSTEM.
   Do not copy Erwin's blob or grant access to infrastructure admin/JDBC secrets.
4. Forward service stop to graceful Bridge drain (10s default); allow a larger wrapper
   stop deadline, then bounded force termination only after diagnosis. Test on a
   disposable/approved target: ordinary Windows force-stop may skip Node shutdown.
5. Proposed crash recovery delays10/30/120s,24h reset; investigate loops. Windows repeats
   the last action, so this is not a three-attempt cap. Provider503 triggers Bridge's
   own reconnect/backoff rather than a restart storm. Settings remain uninstalled.
6. Enable only an explicitly reserved loopback health port, e.g.8091;200RUNNING/503otherwise.
   Do not expose firewall ports or leak credentials/device coordinates in health/logs.
7. Require one Windows service registration plus private runtime lock/health-port
   enforcement before service acceptance. Current13a only detects duplicate bound
   health port when enabled; health default0 offers no singleton guard and no durable
   watermark/advisory lock. Stronger enforcement is a B-owned approved enhancement.
8. Propose private daily logs,10MiB rotation and7-day local retention subject to measured
   volume/capacity and owner approval; no automatic deletion configured. Diagnose by
   sanitized state/reconnect counters, version/ports/ACL/clock, then narrow logs. Never
   print environment or packet bodies. Alert on recurring failure and disk pressure.
9. Roll back only the new Bridge service/release after approval; keep PG/Traccar and
   histories intact. Gracefully stop Bridge, disable only its new service if authorized,
   restore its prior accepted executable/config, retain evidence. Unregister/delete,
   identity removal or credential rotation require specifically approved steps.

Existing protected backup digest/list were rechecked and match historical evidence;
no new restore/restart. Scheduling/off-host retention/RPO/RTO remain owner decisions.
The isolated Windows installation/recovery plan is preserved for later approval,
not an active provisioning request in this integration-support release.

Updated 2026-10-21. PREPARED; real Bridge authenticated execution NOT_RUN by Infrastructure.

Reviewed [PR #10](https://github.com/erwin-io/valryde-api/pull/10), head `dee206ddb4f7eb341c59b8f669c20cdc0e9dfa1f`: OPEN, API CI and GitGuardian successful, no approving review observed. Source reviewed through the remote repository; Infrastructure did not edit the API checkout. Agent B confirmed procedure and runtime requirements in the authorized coordination chat. Recheck exact head/review/checks before execution.

## Provider and account

ERWIN provider is private `http://127.0.0.1:8082`, cookie-authenticated `ws://127.0.0.1:8082/api/socket`, Traccar 6.16.0. Existing integration account is non-admin, readonly, deviceReadonly, limitCommands; today's independent provider check saw exactly two synthetic devices, latest positions, six historical rows per device and empty JSON events. Two socket handshakes passed. No new user/permission/password/device changes are needed for that existing scope. Empty events prove read access, not event generation. A negative unlinked-fleet fixture and long-running keepalive remain untested.

Never give B the full DPAPI bootstrap bundle: it contains infrastructure administrator credentials. An approved local bootstrap launcher may select ONLY TraccarServiceEmail/TraccarServicePassword, supply TRACCAR_EMAIL/TRACCAR_PASSWORD to the child process environment, and clear them afterward. No passwords in shell arguments, chat, tracked .env, screenshots or logs. The current-user DPAPI blob is host/user bound; do not grant the Bridge access to it or the JDBC/PG secrets. New runtime identity requires its own private service-only configuration and ACL review. Any new account, link, privilege or rotation requires operator approval before mutation.

## Bounded read-only test after acceptance and secure delivery

Agent B owns checkout/build/test of the approved head with Node >=22.12.0, its locked dependencies and build. Inject service credentials locally and set TRACCAR_BASE_URL, then:

```powershell
$env:TRACCAR_BASE_URL='http://127.0.0.1:8082'
$env:TRACCAR_LIVE_TEST='1'
$env:TRACCAR_LIVE_KEEPALIVE='1'
node --import dotenv/config node_modules/vitest/vitest.mjs run test/traccar-live.integration.test.ts
```

This test has a 15-second RUNNING deadline, optional 60-second provider keepalive observation, total 90-second test deadline, and bridge.stop() in finally. It authenticates/reconciles, never sends telemetry, and creates no health HTTP listener. Keep secrets absent from any dotenv file in source; dotenv import is part of the existing B command, not permission to write credentials there. Record sanitized states/counts/exit only. Run asynchronously so progress can be reported while it waits. History/events are independent infrastructure GET checks, not assertions in this Bridge test. No live-test command was executed for this release.

## Process and future service lifecycle

| Concern | Plan / limitation |
|---|---|
| Separation | Dedicated Node Bridge process, separate from Fastify API; no HTTP API boot hook |
| Startup | Dedicated PostgreSQL -> Traccar health/version -> authenticated Bridge. Future Windows wrapper must verify readiness, not rely on SCM ordering alone |
| Health | BRIDGE_HEALTH_PORT defaults to 0 (disabled). For an explicitly authorized process exercise, verify a free loopback port such as 8091; GET http://127.0.0.1:8091/health returns 200 only RUNNING, otherwise 503. No firewall opening |
| Recovery | Bridge jittered reconnect backoff 1â€“30 seconds, 120-second silence watchdog and 60-second stable reset. Future SCM recovery should avoid rapid restart loops; not installed here |
| Shutdown | Manual approved foreground process: Ctrl+C triggers SIGINT and bounded 10-second drain. Forced Windows termination can skip drain; a future service wrapper must support graceful forwarding and be tested |
| Duplicates | One private health port detects EADDRINUSE when enabled; health disabled has no such guard. This is not a durable singleton lock. PR13a has no persisted watermark/advisory lock; do not claim exactly-once processing |
| Logs | Redact credentials/cookies/identifiers/coordinates. Future private external log directory, daily rotation and retention policy need approval/implementation; no unbounded file logging or auto-delete scheduled here |
| Permissions | Only approved linked fixtures; no Traccar admin or PG credentials, no account/device writes; app DB persistence is outside 13a |
| Rollback | Stop only the authorized temporary Bridge gracefully, remove child-process environment, retain sanitized evidence. No Traccar/PG restart, account deletion or data cleanup |

Do not install or run a persistent Windows service until PR #10 and authenticated integration evidence are accepted. No production deployment, physical GPS proof, public user traffic or Linux/Vultr provision is implied.

## Next approvals

Tech Lead reviews exact PR head and accepts the integration approach. Owner confirms service-only local credential delivery and bounded Bridge test scope; any real account change must be proposed separately first. Existing account already meets today's observed read scope, so no redundant account-creation request is made. Agent B executes its test and submits sanitized evidence; Infrastructure reconfirms unchanged service state/private listeners. Only after acceptance prepare a separately approved Windows service wrapper trial.
