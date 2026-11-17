-- PREPARED ONLY / NOT EXECUTED. Run separately on 127.0.0.1:5432 and :5433.
-- Approved temporary infra_audit_ro or owner/DBA executing a sanitized report.
-- No secrets, query text, client IPs or application table contents selected.
BEGIN READ ONLY;
SET LOCAL statement_timeout = '8s';
SELECT version(), current_database(), inet_server_port(),
       current_setting('transaction_read_only') AS transaction_read_only;
SELECT d.datname, pg_get_userbyid(d.datdba) AS database_owner,
       d.datallowconn, pg_database_size(d.oid) AS database_bytes
FROM pg_database d ORDER BY d.datname;
SELECT name, setting, unit, source, pending_restart
FROM pg_settings
WHERE name IN ('port','listen_addresses','shared_buffers','max_connections',
 'work_mem','maintenance_work_mem','effective_cache_size','archive_mode',
 'wal_level','max_wal_size') ORDER BY name;
SELECT datname, usename, application_name, backend_type, state,
 CASE WHEN client_addr IS NULL THEN 'internal'
      WHEN client_addr IN ('127.0.0.1'::inet,'::1'::inet) THEN 'loopback'
      ELSE 'non-loopback' END AS client_scope,
 count(*) AS connections,
 max(EXTRACT(EPOCH FROM (clock_timestamp()-xact_start))) AS oldest_transaction_seconds
FROM pg_stat_activity WHERE pid <> pg_backend_pid()
GROUP BY 1,2,3,4,5,6 ORDER BY 1,2,3;
-- Repeat in a later independent transaction for deltas, not an extended transaction.
SELECT datname,numbackends,xact_commit,xact_rollback,blks_read,blks_hit,
       tup_inserted,tup_updated,tup_deleted,temp_bytes,deadlocks,stats_reset
FROM pg_stat_database WHERE datname IS NOT NULL ORDER BY datname;
SELECT rolname,rolsuper,rolcreatedb,rolcreaterole,rolreplication,rolcanlogin,rolconnlimit
FROM pg_roles WHERE rolcanlogin ORDER BY rolname;
SELECT current_user AS audit_identity,
       pg_has_role(current_user,'pg_read_all_stats','USAGE') AS can_read_all_stats;
COMMIT;
