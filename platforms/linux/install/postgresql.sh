#!/usr/bin/env bash
set -Eeuo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/../common.sh"
load_config "${1:?Supply deployment profile}"
memory_gate
[[ -x /usr/lib/postgresql/18/bin/postgres ]] || die 'Install reviewed PostgreSQL 18 packages first'
version=$(cfg postgresql.packageVersion)
[[ $version != null && $(dpkg-query -W -f='${Version}' postgresql-18) == "$version" ]] || die 'Exact reviewed package version required'
[[ -n $(apt-cache madison postgresql-18 | grep -F " $version " | grep -F 'apt.postgresql.org') ]] || die 'Package source cannot be verified as PGDG'
fresh_ports
# The marker is checked too: configure-postgresql writes secrets first, so a late marker clash would strand them.
for path in "$PGDATA" "$PGCONF" /etc/valryde/secrets/development.json /var/lib/valryde/installation.json; do
    [[ ! -e $path && ! -L $path ]] || die "Existing $path: refusing reset"
done
! systemctl is-active --quiet "$PGUNIT" || die 'Dedicated unit already active'
pg_createcluster --port "$PGPORT" --start-conf=auto --datadir "$PGDATA" 18 valryde -- --auth-local=peer --auth-host=scram-sha-256
# pg_createcluster has not started the instance. Configure before first start.
engine configure-postgresql
systemctl daemon-reload
systemctl start "$PGUNIT"
engine bootstrap-database
engine health-database
printf 'POSTGRESQL_READY\n'
