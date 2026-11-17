# Backup, isolated restore and off-host recovery

Never store database dumps, private XML, password files or DPAPI in source/Git.
Both adapters use protected external directories, custom-format pg_dump, SHA256
sidecars and pg_restore archive listing. A readable archive/hash alone is not proof
of recoverability: restore and verify application data/schema on an isolated target.

## Windows

Run as the same DPAPI bootstrap Windows user with legitimate administrator token:

```powershell
.\platforms\windows\backup\Backup-Database.ps1 -Action Backup
.\platforms\windows\backup\Backup-Database.ps1 -Action RestoreCheck -Archive 'C:\ProgramData\VALRYDE\backups\ACTUAL.dump' -RestoreDatabase valryde_restore_first
```

The standard protected output path is explicit/defaulted. The script refuses
different output paths in v1, existing restore targets, live DB names, reparse-point
archives, bad digests and insufficient reserve. It reports restored schema and
device/position counts and retains the validation DB. No service restart/cleanup.

The original Test-DevelopmentRecovery.ps1 combines backup, fixed-name restore and
service restart; it retains traccar_restore_check and refuses to overwrite it. Use
the standalone helper for a new named restore exercise instead of deleting evidence.

## Ubuntu

```bash
sudo bash platforms/linux/backup/backup.sh /etc/valryde/deployment.json
sudo bash platforms/linux/backup/restore-check.sh /etc/valryde/deployment.json /var/backups/valryde/ACTUAL.dump valryde_restore_first
```

The profile explicitly sets /var/backups/valryde; v1 permits only that reviewed
root-owned/private path. A fresh validation database name must match
valryde_restore_NAME. Restore uses the new-cluster administrator, remaps ownership
to the dedicated service role and does not widen that role's HBA access. It never
drops a database or restores over traccar_db. Source/target version compatibility
and trusted archive provenance must be reviewed; restoring arbitrary dumps can
execute SQL. A digest protects integrity, not authenticity of an unknown archive.

Both platforms allow for twice the current DB size plus20GiB reserve before backup.
Restore additionally needs capacity for an entire additional database and WAL.
The helpers reject a restore when free space is below20GiB plus the larger of
three times the current source DB size or twenty times the archive size. This is
a conservative estimate, not a compression-ratio guarantee or a substitute for
measured restore capacity.
Review growth estimates and check free capacity before every restore; never assume
compressed archive size equals restore size. Compare device/position/user/history
counts against the snapshot window and validate schema/changelog and application
access. Source rows added after backup do not imply restore inconsistency.

## Policy and off-host interface

Profile retentionDays is an explicit policy reference, null until decided;
automaticDeletion must remain false. Neither adapter deletes old dumps, archives
or validation databases. Review scheduling, retention, off-host destination,
encryption, RPO/RTO and monitoring before automation. No schedule is enabled here.

Ubuntu optional encryption interface (requires an already verified recipient key):

```bash
sudo bash platforms/linux/backup/encrypt-backup.sh /etc/valryde/deployment.json /var/backups/valryde/ACTUAL.dump FULL_GPG_FINGERPRINT
```

It creates a protected .gpg file locally without upload/deletion. Transport that
encrypted file plus integrity metadata through a separately approved tool/account
to protected off-host storage. On Windows use an approved encrypted backup/storage
tool under its private identity. Remote transfer and retention cleanup are manual
policy interfaces, not implemented cloud integrations. Test off-host recovery.

pg_dump covers a single DB, not global roles or external configuration. Preserve
role definitions/ownership mapping and private configuration through separate secure
backup. DPAPI is user/host-bound, not a portable secret backup; see migration guide.
During failure, retain the original DB/config/archive. Restore elsewhere first;
review any actual cutover or rollback that would replace an active database.
