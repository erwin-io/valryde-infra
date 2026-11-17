#!/usr/bin/env bash
# Optional local encryption interface. No upload, deletion or retention action.
set -Eeuo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/../common.sh"
load_config "${1:?Supply deployment profile}"
owned_installation
archive=$(realpath -- "${2:?Supply protected dump}")
recipient=${3:?Supply pre-verified GPG recipient fingerprint}
[[ $(dirname -- "$archive") == /var/backups/valryde && $archive == *.dump ]] || die 'Unexpected backup path'
[[ $recipient =~ ^[A-Fa-f0-9]{40}$ ]] || die 'Full verified GPG fingerprint required'
[[ ! -e $archive.gpg ]] || die 'Encrypted output exists'
command -v gpg >/dev/null || die 'GPG required'
gpg --batch --encrypt --recipient "$recipient" --output "$archive.gpg" "$archive"
chmod 0600 "$archive.gpg"
printf 'Encrypted backup ready for separately approved off-host transport: %s.gpg\n' "$archive"
