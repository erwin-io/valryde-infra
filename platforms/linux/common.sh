#!/usr/bin/env bash
# shellcheck shell=bash
set -Eeuo pipefail
umask 077
ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
die() { printf '%s\n' "$*" >&2; exit 1; }
cfg() { python3 "$ROOT/scripts/validate/configuration.py" "$CONFIG" --get "$1"; }
load_config() {
    CONFIG=$(realpath -- "${1:?Supply deployment JSON path}")
    python3 "$ROOT/scripts/validate/configuration.py" "$CONFIG" --provisioning >/dev/null
    [[ $(cfg platform) == linux ]] || die 'Linux profile required'
    [[ $EUID == 0 ]] || die 'Run through legitimate sudo/root authorization'
    [[ $(uname -m) == x86_64 ]] || die 'Only x86_64 implemented'
    # Ubuntu /etc/os-release is an OS-owned configuration file.
    # shellcheck disable=SC1091
    source /etc/os-release
    [[ $ID == ubuntu && $VERSION_ID == 24.04 ]] || die 'Ubuntu 24.04 required'
    [[ -d /run/systemd/system ]] || die 'A running systemd host is required'
    PGPORT=$(cfg postgresql.port)
    PGUNIT=$(cfg linux.postgresqlUnit)
    TCUNIT=$(cfg linux.traccarUnit)
    PGDATA=$(cfg linux.dataDirectory)
    PGCONF=$(cfg linux.configurationDirectory)
    TCROOT=$(cfg linux.traccarRoot)
}
memory_gate() {
    local available required
    available=$(awk '/^MemAvailable:/ {print int($2/1024)}' /proc/meminfo)
    required=$(cfg resources.minimumAvailableMiB)
    (( available >= required )) || die "Available memory ${available}MiB below configured ${required}MiB; close optional applications manually"
}
fresh_ports() {
    local port
    for port in "$PGPORT" "$(cfg traccar.webPort)" "$(cfg simulator.port)"; do
        [[ -z $(ss -H -ltn "sport = :$port") ]] || die "Port $port already has a TCP listener"
        [[ -z $(ss -H -lun "sport = :$port") ]] || die "Port $port already has a UDP listener"
    done
}
engine() { python3 "$ROOT/platforms/linux/maintenance/runtime.py" "$CONFIG" "$@"; }
owned_installation() {
    [[ -f /var/lib/valryde/installation.json ]] || die 'Dedicated installation marker missing; refusing service/database operations'
    engine identity
}
