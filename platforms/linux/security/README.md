# Ubuntu secret and service identity boundary

The PostgreSQL cluster uses the standard postgres OS identity and a dedicated
18/valryde cluster. Traccar uses valryde_traccar with a nologin shell, root-owned
software/configuration, group-readable JDBC XML and only logs/data/override writable.

The root-owned 0600 /etc/valryde/secrets/development.json contains bootstrap admin
and service credentials; parent directories are private. This is restricted local
storage, not encryption at rest or a production vault. Protect the host disk and
backups appropriately. Do not grant Agent B's Bridge this complete bundle.

The new cluster uses peer authentication only for the postgres OS account over a
local Unix socket, rejects other local socket users, and requires SCRAM for every
allowed TCP connection. No trust rule or public listener is installed. No firewall
or router changes are performed. Production hardening remains a separate review.
