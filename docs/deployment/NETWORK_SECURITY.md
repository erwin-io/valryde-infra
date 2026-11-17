# Network security

## 2026-10-21 restricted DPAPI provisioning and bounded Bridge validation

Approved service-only CurrentUser DPAPI artifact provisioned outside repos; both file/directory explicit Erwin/SYSTEM ACLs, no inherited grants, ancestor reparse checks and same-user decrypt pass. B bounded loopback8091 test ended; port released. No public/firewall change. Actual different-user decryption NOT_RUN; no same-user/admin-takeover isolation claim.

See [Bridge evidence and lifecycle](../integration/AGENT_B_WINDOWS_BRIDGE_VALIDATION_PLAN.md). Earlier records below are historical.


## 2026-10-21 Windows MVP read-only checkpoint

Dedicated listeners remain loopback-only5434/8082/5055. Existing unrelated PG5432/5433 wildcard exposure unchanged. Firewall enumeration returned AccessDenied under current nonadmin token: effective firewall rules NOT_VERIFIED, no elevation/rule changes. Private secret-store ACL identities are bootstrap Erwin,Administrators,SYSTEM; no credential delivery to B.

See [current Windows audit](WINDOWS_MVP_VALIDATION_REPORT.md) and [new evidence](evidence/windows-mvp-20261021/). Prior entries below retain their historical scope. No running infrastructure was changed.

Follow-up 2026-10-20 01:49 +08:00: Windows-only inspection continues; no deployment or firewall change authorized. Proposed 5434 design remains on hold.
Current state: NEW DEVELOPMENT SERVICES VERIFIED LOOPBACK-ONLY. Dedicated PostgreSQL 127.0.0.1:5434, Traccar API 127.0.0.1:8082, OsmAnd 127.0.0.1:5055; no firewall edits or public/LAN exposure. Earlier proposed/unapplied wording is historical.

Existing PostgreSQL TCP 5432/5433 listen on all IPv4/IPv6 interfaces. This proves interface binding, not internet reachability.
Existing enabled inbound rule "PostgreSQL from AI laptop": Allow, Private profile, TCP 5432, restricted remote scope. Current Wi-Fi profile is Public; effective reachability depends on all applicable rules/routing and has not been tested from another machine.
All firewall profiles enabled. Default action values reported NotConfigured; effective policy must not be inferred from that alone.
Existing PostgreSQL HBA/ACL evidence is in SERVER_INVENTORY and POSTGRESQL_CONFIGURATION. No changes authorized to those unrelated clusters.

Proposed Traccar controls:
- Dedicated PostgreSQL binds only 127.0.0.1:5434; HBA only required loopback roles.
- Private Traccar HTTP/API on 127.0.0.1:8082; future same-host Bridge uses this origin after verification.
- Only version-confirmed local simulator listener; no LAN/public ingestion, router forwarding, DNS, tunnel or web admin exposure in initial stage.
- No new inbound allow rule needed for loopback tests. Inspect installer firewall side effects before executing.
- Explicit approval is required for any later firewall rule change or external exposure.
- Do not use Traccar credentials in client apps or store them in documentation/Git.
- Secret/config ACLs restrict access to administrators and necessary runtime identities; backups encrypted and separately protected.

Public IP, CGNAT, NAT/forwarding, VPN, DNS/TLS and remote admin design: NOT_TESTED / intentionally deferred from local simulator scope.
Production-impacting changes, existing listener remediation and credential rotations require separate owner approval.

## Follow-up: effective policy and inspection limits
- ActiveStore firewall profile query succeeded: Domain/Private/Public enabled, default inbound Block and outbound Allow. This supersedes the initial NotConfigured observation from the non-effective policy view.
- Current Wi-Fi network category is Public. Existing named PostgreSQL rule is enabled Allow/Inbound, Private only, TCP 5432 with restricted remote scope; rule-specific filters were readable during initial inspection.
- Full Get-NetFirewallPortFilter enumeration, both ActiveStore and default store, returned Access denied with current non-elevated token. No elevation/bypass attempted. Application-filter search produced no PostgreSQL/Traccar entries; this is not a complete effective-rule audit.
- Actual listeners remain 0.0.0.0 and :: on 5432 (postgres PID 7232) and 5433 (postgres PID 1328), confirmed using postmaster.pid. Broad binding is exposure potential; firewall/HBA may restrict it. No remote reachability or internet-exposure claim.
- Existing PG16 readable HBA includes loopback SCRAM plus scoped non-loopback application entries; PG18 observed HBA is loopback SCRAM. A broad listener plus scoped authentication is not the same as a loopback-only listener. Complete policy, runtime HBA includes/ordering and remote test coverage remain incomplete.
- Reusing either cluster unchanged cannot meet a strict instance-level loopback-binding requirement. Tightening a shared instance could break unknown clients and requires dependency evidence, owner approval and a restart window. A new local cluster can establish its own loopback binding without changing existing services, but remains unapproved.
- No ports opened, rules modified, network addresses disclosed, authentication settings changed or admin actions attempted.


Workspace migration check 2026-10-20: new working directory verified; listener addresses/PIDs remain as recorded. No firewall/service/network changes. Firewall enumeration limitations remain unchanged.

Owner-authorized preflight 02:03–02:07 +08:00: existing listeners unchanged; 5434/8082/5055 free at checks. Three Established pgAdmin connections to PG16 use IPv6 loopback. New isolated 5434 listener is authorized only on 127.0.0.1; no listener was created. Official installer script contains no explicit firewall command, but actual installer/service side effects still require validation. No UAC prompt bypass/elevation attempted. One sandbox-service process detail is unreadable; old-workspace cleanup no-reference gate remains unproven and that directory is retained. Complete firewall port-filter enumeration remains permission-limited; no rule modified.

## Verified final DEVELOPMENT state — 2026-10-20 02:38 +08:00

New services verified loopback-only on5434/8082/5055; no firewall operation or public/LAN exposure. No named Traccar/5434 firewall rule found; full parent-context port-filter enumeration remains restricted. Existing broad5432/5433 untouched. REST without auth denied401; readonly POST device denied400 with explicit permission SecurityException, forbidden fixture count0. Config ACL restricts JDBC XML to administrators/SYSTEM/bootstrap owner plus NetworkService read/execute. Secrets are restricted user-bound DPAPI outside workspace; backup outside workspace. NetworkService is shared with existing PG Windows services, so dedicated cluster/service is not OS-account/VM isolation. Future Linux uses separate runtime identities. Do not give Bridge entire bootstrap secret bundle; provision service-only secrets for its chosen identity. See FINAL_SERVER_VERIFICATION.json and sanitized integration handoff.
