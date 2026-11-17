#!/usr/bin/env bash
set -Eeuo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/../common.sh"
load_config "${1:?Supply deployment profile}"
memory_gate
owned_installation
engine health-database
[[ ! -e $TCROOT && ! -L $TCROOT ]] || die 'Existing Traccar path: refusing reinstall'
[[ $(systemctl show "$TCUNIT" -p LoadState --value) == not-found ]] || die 'Existing Traccar unit: refusing replacement'
for port in "$(cfg traccar.webPort)" "$(cfg simulator.port)"; do
    [[ -z $(ss -H -ltn "sport = :$port") ]] || die "Traccar port $port is in use"
done
! getent passwd valryde_traccar >/dev/null || die 'Existing runtime identity needs review'
! getent group valryde_traccar >/dev/null || die 'Existing runtime group needs review'
stage=$(mktemp -d /var/tmp/valryde-traccar.XXXXXX)
# Preserve staged package/payload on failure; never remove a computed recursive path.
engine download-traccar "$stage"
# Extract verified official Makeself payload without executing vendor setup/root unit.
bash "$stage/traccar.run" --noexec --target "$stage/payload"
[[ -f $stage/payload/tracker-server.jar && -x $stage/payload/jre/bin/java ]] || die 'Official extracted payload layout differs; stop for review'
useradd --system --user-group --home-dir /opt/traccar --shell /usr/sbin/nologin valryde_traccar
install -d -m 0755 /opt/traccar
cp -a "$stage/payload/." /opt/traccar/
chown -R root:root /opt/traccar
chmod -R go-w /opt/traccar
engine configure-traccar
systemd-analyze verify /etc/systemd/system/traccar.service
systemctl daemon-reload
systemctl enable "$TCUNIT"
memory_gate
systemctl start "$TCUNIT"
engine wait-api
engine health
printf 'TRACCAR_STARTED; bootstrap/test users with shared validator next. Stage retained: %s\n' "$stage"
