#!/usr/bin/env bash
set -euo pipefail

INPUT_DEB="${1:-}"
OUTPUT_DEB="${2:-}"

if [ -z "$INPUT_DEB" ] || [ -z "$OUTPUT_DEB" ]; then
    echo "Usage: $0 INPUT.deb OUTPUT.deb" >&2
    exit 2
fi

[ -f "$INPUT_DEB" ] || { echo "Input package not found: $INPUT_DEB" >&2; exit 1; }

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
WORK_DIR="$(mktemp -d -t colamd-deb-repack.XXXXXX)"
trap 'rm -rf "$WORK_DIR"' EXIT

dpkg-deb -R "$INPUT_DEB" "$WORK_DIR/root"

APP_DIR="$WORK_DIR/root/opt/ColaMD"
[ -x "$APP_DIR/colamd" ] || { echo "Electron executable not found under $APP_DIR" >&2; exit 1; }

mv "$APP_DIR/colamd" "$APP_DIR/colamd-bin"
install -m 0755 "$SCRIPT_DIR/colamd-offline-launcher.sh" "$APP_DIR/colamd"

mkdir -p "$(dirname -- "$OUTPUT_DEB")"
rm -f "$OUTPUT_DEB"
if command -v fakeroot >/dev/null 2>&1; then
    fakeroot dpkg-deb -b "$WORK_DIR/root" "$OUTPUT_DEB" >/dev/null
else
    dpkg-deb -b "$WORK_DIR/root" "$OUTPUT_DEB" >/dev/null
fi

dpkg-deb -f "$OUTPUT_DEB" Package Version Architecture >/dev/null
echo "Offline Debian package ready: $OUTPUT_DEB"
