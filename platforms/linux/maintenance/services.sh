#!/usr/bin/env bash
set -Eeuo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/../common.sh"
load_config "${1:?Supply deployment profile}"
action=${2:?start|stop|restart|status|health|logs|connectivity|simulate|verify-restart}
owned_installation
# Timestamped like runtime.py evidence so a rerun never replaces an earlier report.
stamp=$(date -u +%Y%m%dT%H%M%SZ)
case "$action" in
    start) memory_gate; systemctl start "$PGUNIT"; engine health-database; systemctl start "$TCUNIT"; engine wait-api ;;
    stop) systemctl stop "$TCUNIT"; systemctl stop "$PGUNIT" ;;
    restart|verify-restart)
        memory_gate; systemctl stop "$TCUNIT"; systemctl restart "$PGUNIT"; engine health-database
        memory_gate; systemctl start "$TCUNIT"; engine wait-api
        if [[ $action == verify-restart ]]; then
            python3 "$ROOT/scripts/validate/traccar_e2e.py" --config "$CONFIG" --phase after-restart --allow-synthetic-writes --report /var/lib/valryde/evidence/after-restart-$stamp.json
        fi ;;
    status) systemctl status "$PGUNIT" "$TCUNIT" --no-pager ;;
    health) engine health ;;
    logs) journalctl -u "$PGUNIT" -u "$TCUNIT" --since '-30 minutes' --no-pager ;;
    connectivity) python3 "$ROOT/scripts/validate/traccar_e2e.py" --config "$CONFIG" --connectivity-only --report /var/lib/valryde/evidence/connectivity-$stamp.json ;;
    simulate) python3 "$ROOT/scripts/validate/traccar_e2e.py" --config "$CONFIG" --allow-synthetic-writes --report /var/lib/valryde/evidence/simulator-$stamp.json ;;
    *) die 'Unknown action; no operation performed' ;;
esac
