# Windows-to-Ubuntu migration and rollback

Source-code instructions only. Do not migrate ERWIN or provision Vultr under the
restructuring authorization. Existing [Linux/Vultr handoff](../deployment/LINUX_VULTR_MIGRATION_HANDOFF.md)
remains the production-planning reference; this procedure adds executable helper paths.

1. Record source PostgreSQL/Traccar/schema/JDBC versions, device unique IDs, user/
   permission counts, history range, config and Bridge contract. Prefer matching
   versions for first restore. Check destination support, disk/WAL/restore headroom,
   clock, package provenance, ingress/TLS and recovery objectives. Get the actual
   destination/cutover/network approval.
2. Prepare and accept a fresh isolated Ubuntu target using its guide. Do not run
   source fresh-install scripts on an existing DB. Keep one intended production
   ingestion/Bridge writer; agree on an outage/freeze window and reconciliation.
3. Create a consistent custom-format backup of only traccar_db, separately protect
   role definitions/ownership mapping and private XML inventory. Devices/uniqueIds,
   users/permissions/history and Traccar schema metadata travel in this DB; VALRYDE
   application/PostGIS data does not belong in the export. Generate/verify hashes.
4. Encrypt and transfer through approved private storage/accounts. Do not put dump,
   XML or passwords in Git/chat. Do not copy a running PG data directory to Linux.
5. Generate destination DB credentials; render destination JDBC with the correct
   role/path/port and restricted owner/mode. Windows DPAPI cannot be used as Linux
   secret storage. Transfer only explicitly needed Traccar web/service credentials
   through the approved secure mechanism or perform an approved rotation. Restored
   Traccar users retain their DB-stored password hashes, so new bootstrap passwords
   will not automatically authenticate those users. Do not run fresh account
   bootstrap to reset them. Provision the correct service-only secret to Agent B.
6. Restore first to a fresh isolated valryde_restore_NAME database. Re-create target
   roles and remap ownership through no-owner/role options; verify changelog/schema,
   identifiers, users/permissions, latest/history timestamps and snapshot counts.
   The standard helpers only accept fresh validation targets and never perform live
   replacement. Actual destination traccar_db cutover needs a separately reviewed
   restore-to-empty-target procedure; do not rename/drop live databases casually.
7. Validate destination API/session, read-only fleet scoping, authenticated socket,
   synthetic telemetry in an isolated test environment, controlled restart, host
   reboot and backup/restore. Restored real-fleet data must not be used by the
   development simulator; the common validator refuses non-synthetic fleet entries
   in its synthetic mode. Use connectivity-only plus reviewed read-only verification.
8. Agent B validates its accepted Bridge on the destination with private portable
   environment values and service-only credentials. No concurrent conflicting
   writers. Agent F separately configures actual tracker APN/server/protocol/port;
   DB device registration does not change hardware-side server addresses.
9. At approved cutover: freeze source ingestion/writer, take final backup, restore
   to the reviewed target, verify, then switch authorized device/DNS/Bridge routing.
   Record times/gaps and rollback criteria. Do not remove the source yet.
10. Rollback: stop only destination ingress/Bridge, restore approved source routing
    and credentials/config, restart the original accepted stack in dependency order
    and reconcile the cutover interval. Keep both backups/evidence; do not overwrite
    new history with an older snapshot without a reviewed recovery plan. Delete no
    original workspace/database merely because a smoke test passed.
