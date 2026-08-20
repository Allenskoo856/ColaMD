#!/usr/bin/env bash
set -euo pipefail

MEDIA_ARCHIVE="${1:-}"
[ -n "$MEDIA_ARCHIVE" ] || { echo "Usage: $0 media.tar.gz" >&2; exit 2; }
[ -f "$MEDIA_ARCHIVE" ] || { echo "Media archive not found: $MEDIA_ARCHIVE" >&2; exit 1; }
[ "$(id -u)" -eq 0 ] || { echo "This verifier must run as root." >&2; exit 2; }

WORK_DIR="$(mktemp -d -t colamd-media-verify.XXXXXX)"
trap 'rm -rf "$WORK_DIR"' EXIT

tar -xzf "$MEDIA_ARCHIVE" -C "$WORK_DIR"
MEDIA_ROOT="$(find "$WORK_DIR" -mindepth 1 -maxdepth 1 -type d -print -quit)"
[ -n "$MEDIA_ROOT" ] || { echo "Media archive has no root directory" >&2; exit 1; }

(
    cd "$MEDIA_ROOT"
    sha256sum -c SHA256SUMS
)

bash "$MEDIA_ROOT/install-offline.sh"
dpkg-query -W -f='${Status}\n' colamd | grep -q '^install ok installed$'
test -x /opt/ColaMD/colamd
test -x /opt/ColaMD/colamd-bin

echo "Offline media install passed with no network access"
