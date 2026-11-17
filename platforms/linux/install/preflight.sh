#!/usr/bin/env bash
set -Eeuo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/../common.sh"
load_config "${1:?Supply deployment profile}"
for command in apt-get apt-cache dpkg systemctl timedatectl ss python3 curl gpg unzip runuser; do
    command -v "$command" >/dev/null || die "Missing prerequisite: $command; see Ubuntu guide"
done
memory_gate
fresh_ports
for path in "$PGDATA" "$PGCONF" "$TCROOT" /etc/valryde/secrets/development.json /var/lib/valryde/installation.json; do
    [[ ! -e $path && ! -L $path ]] || die "Existing target path $path; refusing overwrite"
done
for unit in "$PGUNIT" "$TCUNIT"; do
    [[ $(systemctl show "$unit" -p LoadState --value) == not-found ]] || die "Existing service $unit; review required"
done
[[ ! -e /etc/systemd/system/traccar.service.d ]] || die 'Existing Traccar drop-ins require review'
[[ $(timedatectl show -p NTPSynchronized --value) == yes ]] || die 'Clock is not synchronized'
free_gib=$(df -BG --output=avail /var/lib | tail -1 | tr -dc '0-9')
(( free_gib >= $(cfg resources.minimumFreeDiskGiB) )) || die 'Insufficient disk reserve'
printf 'CPU cores: %s\n' "$(getconf _NPROCESSORS_ONLN)"
awk '/^(MemTotal|MemAvailable|SwapTotal|SwapFree):/ {print}' /proc/meminfo
df -h / /var/lib /var/backups /opt
if command -v pg_lsclusters >/dev/null; then pg_lsclusters; fi
systemctl list-unit-files 'postgresql*' 'traccar*' --no-pager
printf 'PREFLIGHT_PASSED_ONLY (package source/version still checked during package stage)\n'
