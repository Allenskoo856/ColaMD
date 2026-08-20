#!/usr/bin/env bash
set -euo pipefail

PACKAGE="${1:-}"
[ -n "$PACKAGE" ] || { echo "Usage: $0 /media/colamd_<version>_amd64.deb" >&2; exit 2; }
[ -f "$PACKAGE" ] || { echo "Package not found: $PACKAGE" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || { echo "This verifier must run as root." >&2; exit 2; }

dpkg -i "$PACKAGE"
dpkg-query -W -f='${Status}\n' colamd | grep -q '^install ok installed$'
test -x /opt/ColaMD/colamd
test -x /opt/ColaMD/colamd-bin
grep -q 'COLAMD_OFFLINE=1' /opt/ColaMD/colamd

SMOKE_HOME="/tmp/colamd-smoke-home"
SMOKE_USER="colamd-smoke"
SMOKE_FILE="/tmp/colamd-smoke.md"
rm -rf "$SMOKE_HOME"
userdel "$SMOKE_USER" 2>/dev/null || true
useradd --create-home --home-dir "$SMOKE_HOME" --shell /bin/bash "$SMOKE_USER"
cat > "$SMOKE_FILE" <<'EOF'
# Debian 10 offline smoke

ColaMD was installed from a local `.deb` and started without network access.
EOF
chown "$SMOKE_USER:$SMOKE_USER" "$SMOKE_FILE"

set +e
# The Docker runtime used by this CI smoke test does not grant Chromium's
# user-namespace sandbox capability. The installed package is still exercised
# as a non-root user; production launches must not inherit this test flag.
runuser -u "$SMOKE_USER" -- env \
    HOME="$SMOKE_HOME" \
    XDG_CONFIG_HOME="$SMOKE_HOME/.config" \
    COLAMD_STARTUP_TRACE=1 \
    timeout 20s xvfb-run -a -s '-screen 0 1280x900x24' \
    /usr/bin/colamd --disable-gpu --no-sandbox "$SMOKE_FILE" > /tmp/colamd-smoke.log 2>&1
APP_EXIT=$?
set -e

# A GUI editor is expected to remain open until the verifier stops it. 0 is
# also accepted for a CI image whose window manager closes the last window.
case "$APP_EXIT" in
    0|124|137|143) ;;
    *)
        cat /tmp/colamd-smoke.log >&2
        echo "ColaMD exited during startup with code $APP_EXIT" >&2
        exit 1
        ;;
esac

TRACE_FILE="$(find "$SMOKE_HOME" -type f -name startup-trace.jsonl -print -quit)"
[ -n "$TRACE_FILE" ] || { cat /tmp/colamd-smoke.log >&2; echo "startup trace missing" >&2; exit 1; }
grep -q '"renderer-ready"' "$TRACE_FILE"
grep -q '"offline":true' "$TRACE_FILE"

echo "Debian 10 offline .deb smoke passed"
echo "trace=$TRACE_FILE"
cat "$TRACE_FILE"
