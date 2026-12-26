# VALRYDE Infra

This repo documents and checks the Windows Traccar setup. Traccar is installed from the upstream release; it is not a VALRYDE source fork. Traccar owns raw tracker telemetry. The VALRYDE application database and the standalone worker in [valryde-tracking-bridge](https://github.com/erwin-io/valryde-tracking-bridge) are separate from Traccar's dedicated PostgreSQL database.

## Check the existing Windows host

From the repository root in Windows PowerShell:

```powershell
powershell.exe -NoProfile -File .\platforms\windows\maintenance\Test-DevelopmentServices.ps1
py -3 -B scripts/validate/configuration.py config/windows/development.example.json
```

The first command reads the Windows service states and makes a read-only GET to the loopback Traccar endpoint. It does not start or restart services and does not verify SQL authentication. The second checks the non-secret example against the archived shared schema without provisioning. If the Python launcher is unavailable, use `python -B` in place of `py -3 -B`.

See the [Windows operating runbook](docs/operations/WINDOWS_TRACCAR.md). Original setup materials are preserved in the [Infra archive](https://github.com/erwin-io/valryde-infra/tree/c4f64abc15fc24cca164cbe4a111eb7e837b2cfe). Do not execute archived installers or recovery scripts against a working host without a fresh review.

## Synthetic 01K GPS simulator

See [the Windows simulator runbook](platforms/windows/gps-simulator/README.md). Default offline dry-run; explicit demo consent and verified readiness are required before any network telemetry.
