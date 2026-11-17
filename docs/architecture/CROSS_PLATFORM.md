# Cross-platform architecture

Traccar owns raw GPS history in its dedicated PostgreSQL database. Agent B's
persistent Bridge owns the private REST/session/socket consumer and application
integration. The separate VALRYDE PostgreSQL/PostGIS database owns business data,
latest vehicle state and route geometry. No client receives Traccar secrets.

Both OS adapters keep PostgreSQL, Traccar and the future Bridge on one host.
Default private endpoints are DB127.0.0.1:5434, HTTP127.0.0.1:8082,
authenticated /api/socket and OsmAnd HTTP127.0.0.1:5055. Test GPS ingress is local
only. Remote physical GPS ingress needs an approved device-specific network design.
Windows uses SCM/ACL/DPAPI; Ubuntu uses native cluster tooling, systemd, a separate
Traccar identity and root-managed files. Docker is not required.

Shared version/configuration/schema validation lives in config/shared and
scripts/validate. One Python E2E implementation handles both secret adapters and
the same synthetic REST/socket checks. Privileged DB/service/recovery operations
remain OS-native. No Agent A/B application contract or Bridge code is changed.

The Windows sibling-dependent source group remains under scripts to preserve
imports, path guards, output contracts and old entry points. platforms/windows
provides the organized command surface. This avoids rewriting a verified installer
solely for cosmetic relocation. The former Python entry point is a wrapper over
the single shared core. Originals are recoverable from the restructuring snapshot;
all historical deployment JSON remains at its original path.

Ubuntu24.04 x86_64 is implemented, not yet live-tested. Linux installation extracts
the verified official Makeself payload with --noexec and configures a project
non-root systemd unit before first start. The
[release build workflow](https://github.com/traccar/traccar/blob/v6.16.0/.github/workflows/release.yml)
defines the payload layout. Actual extraction/JVM/JDBC/systemd hardening/startup
still require the Ubuntu trial. Other distributions and ARM are unverified.
