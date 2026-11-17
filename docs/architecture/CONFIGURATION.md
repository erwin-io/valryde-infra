# Environment configuration contract v1

config/shared/deployment.schema.json is a closed, versioned JSON Schema. Examples
are nonsecret. scripts/validate/configuration.py implements every keyword used by
this schema and fails on unsupported keywords; it is not a general JSON Schema
engine. Semantic checks reject secret/unknown fields, public hosts, duplicate ports,
unsafe SQL identifiers/paths and conflicting connection/heap budgets.

Select config/windows/development.example.json or config/linux/development.example.json.
The shared deployment example has a Linux development shape, not a fourth profile.
Copy the chosen profile outside the source tree and protect it from untrusted edits.
The old docs/deployment/environments/development.json is historical ERWIN inventory,
not the new contract; do not feed it to the installer.

```text
python scripts/validate/configuration.py PATH_TO_PROFILE
python scripts/validate/configuration.py PATH_TO_PROFILE --provisioning
```

Fields cover purpose/profile, PostgreSQL version/endpoint/names/budgets, Traccar
version/endpoints/JVM/protocols, simulator, resource gates, backup-policy references,
health timeouts, OS paths and identities. Ubuntu packageVersion must be a full
explicitly reviewed PGDG revision before package installation. Run
`python3 scripts/validate/pgdg_versions.py` for HTTPS version discovery. Discovery
is not package signature verification; apt verifies signed metadata during install.

Windows compatibility provisioning requires the verified baseline except the
environment label. Unsupported customized fields fail instead of being ignored.
Direct legacy parameters retain their original coordinated-layout limitations.
Ubuntu consumes port/name/resource values but v1 fixes reviewed paths, cluster
identity and systemd units. Adding a layout/distribution requires adapter changes
and tests. Development budgets are not production sizing.

The Vultr profile is production-template with deploymentEnabled=false. Provisioning
rejects it even if only the enabled flag is changed. Production requires a reviewed
adapter/profile change, not a flag flip. Capacity/TLS/ingress/retention/backups remain
undecided; values shown are non-executable development placeholders.

Secret references contain paths only. Never add passwords to JSON, CLI arguments
or reports. The Linux installation marker hashes the full effective profile;
operations reject a changed profile. Review/reconcile intended changes instead
of altering the marker to force execution. No automatic retention deletion occurs.
