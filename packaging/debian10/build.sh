#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
OUTPUT_DIR="${1:-$ROOT_DIR/release}"
VERSION="$(node -p "require('$ROOT_DIR/package.json').version")"

mkdir -p "$OUTPUT_DIR"
rm -f "$OUTPUT_DIR"/*.deb "$OUTPUT_DIR"/*.tar.gz "$OUTPUT_DIR"/*.sha256 "$OUTPUT_DIR"/SHA256SUMS

cd "$ROOT_DIR"
npm ci
npm run build
npx electron-builder --linux deb --publish never

BUILT_DEB="$(find "$ROOT_DIR/release" -maxdepth 1 -type f -name '*.deb' -print -quit)"
[ -n "$BUILT_DEB" ] || { echo "electron-builder did not create a .deb" >&2; exit 1; }

FINAL_DEB="$OUTPUT_DIR/colamd_${VERSION}_amd64.deb"
bash "$ROOT_DIR/packaging/debian10/repack-offline-deb.sh" "$BUILT_DEB" "$FINAL_DEB"

MEDIA_NAME="colamd-debian10-amd64-${VERSION}-offline"
MEDIA_PARENT="$OUTPUT_DIR/.colamd-media"
MEDIA_ROOT="$MEDIA_PARENT/$MEDIA_NAME"
rm -rf "$MEDIA_PARENT"
trap 'rm -rf "$MEDIA_PARENT"' EXIT
mkdir -p "$MEDIA_ROOT/debs"
cp "$FINAL_DEB" "$MEDIA_ROOT/"
cp "$ROOT_DIR/packaging/debian10/install-offline.sh" "$MEDIA_ROOT/"
cp "$ROOT_DIR/packaging/debian10/README.zh-CN.md" "$MEDIA_ROOT/"
chmod 0755 "$MEDIA_ROOT/install-offline.sh"

# Keep the dependency set derived from package metadata, including the
# complete transitive closure, so a clean Debian 10 host can install from the
# media without apt reaching a mirror. libasound2/libgbm1 are optional
# Chromium runtime libraries and are included for a more complete GUI bundle.
DIRECT_DEPS="$(dpkg-deb -f "$FINAL_DEB" Depends | tr ',' '\n' | sed -E 's/^[[:space:]]*//; s/[[:space:]]*\|.*//; s/[[:space:]]*\([^)]*\)//; s/:any$//' | grep -E '^[a-z0-9][a-z0-9+.-]*$' | sort -u)"
printf '%s\n' "$DIRECT_DEPS" libasound2 libgbm1 | sort -u > "$MEDIA_ROOT/direct-dependencies.txt"

apt-get update -qq
mapfile -t MEDIA_SEEDS < "$MEDIA_ROOT/direct-dependencies.txt"
apt-cache depends --recurse \
    --no-recommends --no-suggests --no-conflicts --no-breaks --no-replaces --no-enhances \
    "${MEDIA_SEEDS[@]}" |
    sed -E 's/^[[:space:]]+//' |
    grep -E '^[a-z0-9][a-z0-9+.-]*$' |
    sort -u > "$MEDIA_ROOT/dependency-packages.txt"
mapfile -t MEDIA_PACKAGES < "$MEDIA_ROOT/dependency-packages.txt"
apt-get --download-only --reinstall --no-install-recommends -y \
    -o Dir::Cache::archives="$MEDIA_ROOT/debs/" install "${MEDIA_PACKAGES[@]}"

find "$MEDIA_ROOT/debs" -maxdepth 1 -type f -name '*.deb' -print | sort > "$MEDIA_ROOT/debs/MANIFEST.txt"
SOURCE_COMMIT="${COLAMD_SOURCE_COMMIT:-}"
if [ -z "$SOURCE_COMMIT" ]; then
    SOURCE_COMMIT="$(git -C "$ROOT_DIR" rev-parse HEAD 2>/dev/null || printf 'unknown')"
fi
cat > "$MEDIA_ROOT/BUILD_INFO.txt" <<EOF
product=ColaMD
version=$VERSION
target=Debian 10 x86_64
glibc_baseline=2.28
source_commit=$SOURCE_COMMIT
package=$(basename "$FINAL_DEB")
offline_updates=true
networked_build=true
runtime_smoke=Debian 10 container with --network none
EOF

(
    cd "$MEDIA_ROOT"
    find . -type f ! -name SHA256SUMS -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS
)

ARCHIVE="$OUTPUT_DIR/colamd-debian10-amd64-${VERSION}-offline.tar.gz"
tar -C "$MEDIA_PARENT" -czf "$ARCHIVE" "$MEDIA_NAME"

(
    cd "$OUTPUT_DIR"
    sha256sum "$(basename "$FINAL_DEB")" > "$(basename "$FINAL_DEB").sha256"
    sha256sum "$(basename "$ARCHIVE")" > "$(basename "$ARCHIVE").sha256"
)

echo "Debian 10 .deb: $FINAL_DEB"
echo "Offline media: $ARCHIVE"
