# Vultr Shared CPU preparation — not provisioned

Ubuntu24.04 LTS x86_64 uses the native adapter. No VM, DNS, network exposure or
production credential operations occur in this task. config/linux/vultr.example.json
is a disabled production template that provisioning rejects.

Before production approval, choose CPU/RAM/disk/IOPS from measured device reporting,
history retention and OS/PostgreSQL/JVM/Bridge/backup/restore overhead. Development
budgets are not production sizing; a Shared CPU plan has no automatic capacity
certification. Exactly two expected initial devices still require validation.

Decide SSH/key/access policy, private TLS/VPN administration, tracker-specific
ingress ports/source constraints, OS updates, monitoring, encrypted off-host backups,
retention and recovery objectives. Keep PostgreSQL loopback-only and the Bridge on
the host. Do not expose all protocol ports or public administrative API by default.

First complete the disposable Ubuntu trial and [acceptance](../../operations/ACCEPTANCE.md),
then review a production adapter/profile and network/storage differences. Use
[Windows-to-Linux migration](../../migration/WINDOWS_TO_LINUX.md) for the later
cutover. This guide authorizes no Vultr provisioning.
