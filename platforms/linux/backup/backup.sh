#!/usr/bin/env bash
set -Eeuo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/../common.sh"
load_config "${1:?Supply deployment profile}"
owned_installation
engine backup
