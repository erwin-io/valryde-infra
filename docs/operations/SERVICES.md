# Service operations and troubleshooting

Run from the trusted source root. No commands below were executed against ERWIN
during restructuring. Changes/start/restart need administrator/root authorization;
read-only health is distinct from synthetic tests and privileged recovery exercises.

## Windows

```powershell
.\platforms\windows\maintenance\Manage-Services.ps1 -Action Status
.\platforms\windows\maintenance\Manage-Services.ps1 -Action Health
.\platforms\windows\maintenance\Manage-Services.ps1 -Action Start
.\platforms\windows\maintenance\Manage-Services.ps1 -Action Stop
.\platforms\windows\maintenance\Manage-Services.ps1 -Action Restart
.\platforms\windows\maintenance\Manage-Services.ps1 -Action Logs
```

Only the dedicated valryde-traccar-postgresql and traccar services are allowed,
with expected path guards. Start PostgreSQL before Traccar; stop in reverse order.
4096MiB available is required for deliberate startup. Basic Health checks service
states, private listeners and API version without reading secrets. It can be
invoked by a separately approved scheduled task; no task is created automatically.
Task installation identity/path/exit-code alert handling needs review. Authenticated
checks need the bootstrap DPAPI identity; SYSTEM is not that user's DPAPI context.

Use the shared traccar_e2e.py --connectivity-only mode for authenticated REST/device
and socket handshake. Use explicit --allow-synthetic-writes only in the isolated
development environment. The legacy Start-DevelopmentTraccar.ps1 is an initial ACL
repair/recovery helper, not the everyday start command.

## Ubuntu

```bash
sudo bash platforms/linux/maintenance/services.sh /etc/valryde/deployment.json status
sudo bash platforms/linux/maintenance/services.sh /etc/valryde/deployment.json health
sudo bash platforms/linux/maintenance/services.sh /etc/valryde/deployment.json start
sudo bash platforms/linux/maintenance/services.sh /etc/valryde/deployment.json stop
sudo bash platforms/linux/maintenance/services.sh /etc/valryde/deployment.json restart
sudo bash platforms/linux/maintenance/services.sh /etc/valryde/deployment.json logs
```

The installation marker/profile and unit paths are checked before acting. health
uses SQL authentication/schema, systemd, loopback listener and version checks;
connectivity checks the read-only Traccar service session/socket. simulate writes
development fixtures and fixes. verify-restart deliberately restarts then invokes
fresh shared synthetic tests. PostgreSQL is the native cluster18/valryde, not an
unqualified restart of every PostgreSQL instance.

Optional systemd health service/timer templates are under platforms/linux/systemd.
They are not installed/enabled automatically. Review trusted source/profile paths,
render placeholders, configure failure alerts and validate units before enabling.
No notification delivery is implemented by a timer alone. It must not imply GPS
freshness/Bridge health or automatically reboot/repair a failing server.

## Diagnose without changing data

Check available memory, swap/commit, disk and port ownership first. Do not kill
applications or lower resource guards automatically. Then check service identity,
JDBC target, protected config permissions, clock and logs. Windows application
logs are C:\Program Files\Traccar\logs; Ubuntu logs are /opt/traccar/logs plus
journalctl for traccar and postgresql@18-valryde. Logs/config can contain sensitive
content; review locally and redact before sharing.

For port/path/service conflicts, preserve existing state rather than replacing it.
For DPAPI errors use the original Windows identity. For repeated crashes stop only
the failing new service during an approved investigation. Ubuntu's systemd restart
policy is bounded by StartLimitBurst; Windows repeats its last recovery action
after the configured5s/15s/60s sequence. Windows host reboot, laptop sleep/lid/power,
DB outages, session expiry and sustained load need separate acceptance exercises.
