#!/usr/bin/env bash
# Only prepares PGDG/native packages on a clean host. Never upgrades an existing PG installation.
set -Eeuo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/../common.sh"
load_config "${1:?Supply deployment profile}"
memory_gate
[[ ! -d /etc/postgresql && ! -d /usr/lib/postgresql ]] || die 'Existing PostgreSQL installation: package stage forbidden; review reuse separately'
[[ ! -e /etc/apt/sources.list.d/valryde-pgdg.sources ]] || die 'PGDG source already exists; review partial stage instead of overwriting'
[[ -z $(grep -rl 'apt.postgresql.org' /etc/apt/sources.list /etc/apt/sources.list.d 2>/dev/null || true) ]] || die 'Existing PGDG source needs review'
version=$(cfg postgresql.packageVersion)
[[ $version =~ ^18\.[0-9]+-[A-Za-z0-9.+~]+$ ]] || die 'Set an explicitly reviewed PGDG PostgreSQL 18 packageVersion in the private profile first'
command -v curl >/dev/null && command -v gpg >/dev/null || die 'Install curl/ca-certificates/gnupg prerequisites per guide'
stage=$(mktemp -d /var/tmp/valryde-pgdg.XXXXXX)
trap 'rm -f -- "$stage/ACCC4CF8.asc"; rmdir -- "$stage"' EXIT
curl --proto '=https' --tlsv1.2 --fail --silent --show-error 'https://www.postgresql.org/media/keys/ACCC4CF8.asc' -o "$stage/ACCC4CF8.asc"
fingerprint=$(gpg --show-keys --with-colons "$stage/ACCC4CF8.asc" 2>/dev/null | awk -F: '$1=="fpr" {print $10;exit}')
[[ $fingerprint == B97B0AFCAA1A47F044F244A07FCC7D46ACCC4CF8 ]] || die 'Unexpected PGDG signing key fingerprint'
[[ ! -e /usr/share/keyrings/valryde-pgdg.asc ]] || die 'Existing signing-key path needs review'
install -m 0644 "$stage/ACCC4CF8.asc" /usr/share/keyrings/valryde-pgdg.asc
cat > /etc/apt/sources.list.d/valryde-pgdg.sources <<'SOURCE'
Types: deb
URIs: https://apt.postgresql.org/pub/repos/apt
Suites: noble-pgdg
Architectures: amd64
Components: main
Signed-By: /usr/share/keyrings/valryde-pgdg.asc
SOURCE
apt-get update
# An exact package version must be visible from the signed PGDG origin.
apt-cache madison postgresql-18 | grep -F " $version " | grep -F 'apt.postgresql.org' >/dev/null || die 'Reviewed package version unavailable from PGDG; source retained for diagnosis'
apt-get install --no-install-recommends -y postgresql-common
[[ -f /etc/postgresql-common/createcluster.conf && ! -L /etc/postgresql-common/createcluster.conf ]] || die 'Unexpected cluster-creation policy file'
# Use the documented actual policy file; do not assume a drop-in directory is included.
# This is the freshly installed common package on a host with no clusters.
cp --preserve=mode,ownership,timestamps /etc/postgresql-common/createcluster.conf "$stage/createcluster.conf"
trap 'cp --preserve=mode,ownership,timestamps "$stage/createcluster.conf" /etc/postgresql-common/createcluster.conf; rm -f -- "$stage/createcluster.conf" "$stage/ACCC4CF8.asc"; rmdir -- "$stage"' EXIT
printf '\ncreate_main_cluster = false\n' >> /etc/postgresql-common/createcluster.conf
apt-get install --no-install-recommends -y "postgresql-18=$version" "postgresql-client-18=$version"
[[ $(dpkg-query -W -f='${Version}' postgresql-18) == "$version" ]] || die 'Installed package version mismatch'
[[ -z $(pg_lsclusters --no-header) ]] || die 'Unexpected cluster created: preserve it and investigate, do not proceed'
printf 'POSTGRESQL_PACKAGES_READY (no cluster provisioned)\n'
