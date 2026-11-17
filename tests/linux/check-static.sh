#!/usr/bin/env bash
set -Eeuo pipefail
ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
while IFS= read -r -d '' path; do bash -n "$path"; done < <(find "$ROOT/platforms/linux" -name '*.sh' -print0)
if command -v shellcheck >/dev/null; then
    while IFS= read -r -d '' path; do shellcheck -x "$path"; done < <(find "$ROOT/platforms/linux" -name '*.sh' -print0)
else
    printf 'SHELLCHECK_NOT_AVAILABLE; Bash syntax only\n'
fi
printf 'BASH_SYNTAX_PASSED; no privileged/runtime actions executed\n'
