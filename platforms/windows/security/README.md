# Windows secret and permission boundary

Keep DPAPI under ProgramData outside this workspace. Use the same bootstrap Windows
user for initialization, recovery and secret retrieval; administrator elevation
does not substitute for that user's DPAPI context. Traccar reads only its protected
JDBC XML, not the administrator bundle. NetworkService is shared with other services
using it; separate database clusters do not create OS-account isolation.

The installer prepares directory ACLs and service identity. Do not grant broad
write access to Program Files. Do not decrypt secrets during offline tests. See
../../../docs/security/HARDENING.md for the shared policy and migration rules.

## Agent B temporary service-only delivery proposal

`Prepare-BridgeServiceCredential.ps1` defaults to PLAN_ONLY: it does not open a
secret store or create private files. After explicit owner approval, -Apply would
create only `%LOCALAPPDATA%\VALRYDE\Bridge\.env.bridge.dpapi`, CurrentUser-encrypted
JSON containing exactly TRACCAR_EMAIL/TRACCAR_PASSWORD, with private user/SYSTEM
ACLs. This is a binary DPAPI record, not a dotenv file. No administrator fields
are copied and no account/service is changed. Actual provisioning is pending.

See the [reviewable integration proposal](../../../docs/integration/AGENT_B_WINDOWS_BRIDGE_VALIDATION_PLAN.md).
An Agent B launcher may unwrap ONLY this separate service file into a bounded
child environment after approval. Same-user development execution is not a security
sandbox; a separately approved dedicated identity is required for enforced isolation.

2026-10-21 restricted owner approval executed: service-only artifact provisioned
outside source under the approved Erwin identity. Both directory AND file now have
explicit protected Erwin/SYSTEM ACLs; roundtrip verified. Use
`Test-BridgeServiceCredential.ps1 -ReportPath NEW_EVIDENCE_PATH` for read-only
ACL/reparse/authorized-decryption verification. No wrong-user logon was performed;
no machine-wide scope or new account. Prior proposal text above records history.
