#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PACKAGE="${COLAMD_DEB_PACKAGE:-}"

if [ "$(id -u)" -ne 0 ]; then
    echo "请使用 root 执行：sudo bash $0" >&2
    exit 2
fi

if [ -z "$PACKAGE" ]; then
    PACKAGE="$(find "$SCRIPT_DIR" -maxdepth 1 -type f -name 'colamd_*_amd64.deb' -print -quit)"
fi
[ -n "$PACKAGE" ] && [ -f "$PACKAGE" ] || {
    echo "未找到 colamd_*_amd64.deb。请在离线介质根目录执行此脚本。" >&2
    exit 1
}

DEPS_DIR="$SCRIPT_DIR/debs"
if [ -d "$DEPS_DIR" ] && find "$DEPS_DIR" -maxdepth 1 -type f -name '*.deb' -print -quit | grep -q .; then
    echo "正在从介质补齐 Debian 10 运行依赖（不访问网络）..."
    # Only unpack packages that are not already fully installed. The media is
    # intentionally complete for a clean Debian 10 host, but avoiding needless
    # reinstallation of shared system packages is safer on an existing UOS or
    # Debian host.
    collect_missing_packages() {
        MISSING_PACKAGES=()
        while IFS= read -r -d '' package_file; do
            package_name="$(dpkg-deb -f "$package_file" Package)"
            if ! dpkg-query -W -f='${Status}\n' "$package_name" 2>/dev/null | grep -q '^install ok installed$'; then
                MISSING_PACKAGES+=("$package_file")
            fi
        done < <(find "$DEPS_DIR" -maxdepth 1 -type f -name '*.deb' -print0 | sort -z)
    }

    for attempt in 1 2 3; do
        collect_missing_packages
        if [ "${#MISSING_PACKAGES[@]}" -eq 0 ]; then
            break
        fi
        echo "本轮需要补装 ${#MISSING_PACKAGES[@]} 个本地依赖包..."
        if dpkg --unpack "${MISSING_PACKAGES[@]}"; then
            break
        fi
        # Some Debian packages have strict Pre-Depends (systemd-sysv needs a
        # configured systemd). Configure every package that can be configured
        # between local unpack passes; the expected failures for packages
        # still waiting on that pre-dependency are ignored until the next
        # pass. No package manager or network is invoked here.
        dpkg --configure -a || true
        if [ "$attempt" -eq 3 ]; then
            echo "离线依赖解包失败：已重试 ${attempt} 次。" >&2
            exit 1
        fi
        echo "本地依赖存在前置依赖，进行第 $((attempt + 1)) 轮解包..."
    done
fi

echo "正在安装 ColaMD：$(dpkg-deb -f "$PACKAGE" Version)"
dpkg --unpack "$PACKAGE" || true
dpkg --configure -a

dpkg-query -W -f='${Status}\n' colamd 2>/dev/null | grep -q '^install ok installed$' || {
    echo "ColaMD 安装未完成；请检查上面的 dpkg 错误。" >&2
    exit 1
}

echo "ColaMD 已安装：$(command -v colamd)"
echo "离线包默认关闭自动更新；升级请使用新的 Debian 10 介质重复执行本脚本。"
