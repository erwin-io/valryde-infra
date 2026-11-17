# Security defaults and production review

All adapters default to localhost-only DB/API/simulator. No broad firewall rules,
router forwarding, public protocol ingress, public PostgreSQL or default/shared
passwords. TLS/VPN/private administration and real-device ingress require a separate
review. HTTP and disabled JDBC TLS are only for same-host loopback in these profiles.

Windows runtime uses NetworkService and restricted native ACLs. DPAPI is CurrentUser
under the bootstrap identity; Traccar reads only protected JDBC XML. The built-in
NetworkService identity can be shared by unrelated services, so it is not strong
per-application OS isolation. A more isolated Windows production identity requires
reviewed migration, not a silent account replacement.

Ubuntu Traccar has a nologin identity, root-owned software, group-readable XML,
restricted writable directories and a hardened systemd unit. PostgreSQL has its
native postgres identity and separate cluster. Only postgres OS bootstrap uses
local peer; allowed TCP accounts require SCRAM. No trust rules are installed.
The root-owned0600 bootstrap JSON is protected local storage, not encrypted-at-rest
vault storage. Protect disks, access and backups accordingly. Systemd hardening
requires actual runtime compatibility testing before acceptance.

Source profiles contain references only. Keep production passwords, session cookies,
DPAPI, .pgpass, dumps, private XML and logs outside source. .gitignore protects common
patterns but is not a secret scanner or authorization to place private files here.
Historical sanitized evidence remains intentionally visible; generated runtime
evidence goes outside source. Review sanitized exports before copying to another host.

Do not grant the Bridge access to the complete bootstrap bundle, which contains
administrator credentials. Give only its approved read-only Traccar service account
credentials under its actual runtime identity. Agent B owns session refresh,
reconnect/backoff, mapping enforcement and app integration. No credentials in clients.

Before production: patch/support policy, measured sizing, least-privilege identities,
TLS/VPN, SSH/access controls, protocol allowlists, retention/privacy, encrypted
off-host restore tests, backup alerts, resource monitoring, log rotation and
service/Bridge outage/reboot tests. Production is unprovisioned and the Vultr profile
cannot execute. Other distributions/architectures are not implied by Bash syntax.
