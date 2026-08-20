#!/bin/sh
set -eu

SELF_PATH=$0
if command -v readlink >/dev/null 2>&1; then
  RESOLVED_PATH=$(readlink -f -- "$SELF_PATH" 2>/dev/null || true)
  if [ -n "$RESOLVED_PATH" ]; then
    SELF_PATH=$RESOLVED_PATH
  fi
fi
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$SELF_PATH")" && pwd)

# This launcher is installed only in the Debian 10 offline package. Do not
# allow an inherited environment variable to turn the package back online:
# updates must be delivered as a reviewed .deb/media bundle instead.
export COLAMD_OFFLINE=1

exec "$SCRIPT_DIR/colamd-bin" "$@"
