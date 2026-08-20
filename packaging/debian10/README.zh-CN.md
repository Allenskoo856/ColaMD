# ColaMD Debian 10 离线安装介质

本介质面向 `Linux x86_64`、Debian 10（glibc 2.28 基线）以及兼容的 UOS
x86_64 用户态。它不是 AppImage，也不是源码包；核心安装文件是
`colamd_<版本>_amd64.deb`。

## 介质内容

```text
colamd-debian10-amd64-<版本>-offline/
├── colamd_<版本>_amd64.deb       # ColaMD 离线 .deb
├── debs/                          # Debian 10 运行依赖及其传递依赖
├── direct-dependencies.txt       # .deb 声明的直接依赖
├── dependency-packages.txt       # 依赖包名清单
├── install-offline.sh             # 只使用本目录，不访问网络
├── SHA256SUMS                     # 介质内文件校验
└── BUILD_INFO.txt                 # 构建与运行边界
```

Action 同时发布以下 Release 资产：

```text
colamd_<版本>_amd64.deb
colamd_<版本>_amd64.deb.sha256
colamd-debian10-amd64-<版本>-offline.tar.gz
colamd-debian10-amd64-<版本>-offline.tar.gz.sha256
SHA256SUMS
```

`.deb` 内置 Electron、ColaMD 前端资源和 Chromium 运行文件；离线 tar
额外携带 Debian 10 的 GTK/NSS/通知/辅助功能等系统包，适合目标机不能访问
外网的场景。系统包仍由目标发行版的 `dpkg` 安装，不把 GTK/glibc 私自复制
到 `/usr/lib`，以免污染系统共享库。

## 安装前检查

目标机必须满足：

- x86_64/amd64 CPU；
- Debian 10 或兼容的 UOS x86_64 用户态，glibc 至少为 2.28 基线；
- 有 root 权限安装 `.deb`；
- 图形会话可用（X11；Wayland 环境应确保 XWayland 可用）；
- 有约 400 MB 可用磁盘空间，完整离线依赖介质会更大。

本包是桌面程序，不适用于没有图形会话的纯服务器。PDF/图片导出使用
Electron 自带 Chromium；中文字体、打印机、桌面主题和企业代理由目标系统
提供，介质不替换这些系统能力。

## 完整离线安装（推荐）

先在传输介质上校验外层压缩包：

```bash
sha256sum -c colamd-debian10-amd64-<版本>-offline.tar.gz.sha256
tar -xzf colamd-debian10-amd64-<版本>-offline.tar.gz
cd colamd-debian10-amd64-<版本>-offline
sha256sum -c SHA256SUMS
```

确认校验通过后，在介质根目录执行：

```bash
sudo bash install-offline.sh
colamd
```

安装脚本只调用本地 `dpkg`，不会执行 `apt-get update`、`apt-get -f install`、
`curl`、GitHub 或其他下载命令。安装后可以检查：

脚本会先查询目标机的 `dpkg` 状态，已经处于 `install ok installed` 的共享系统
包不会从介质重复解包；干净 Debian 10 主机则会从 `debs/` 补齐完整依赖。

```bash
dpkg-query -W colamd
command -v colamd
readlink -f "$(command -v colamd)"
```

`colamd` 最终由 `/opt/ColaMD/colamd` 启动。离线启动器会固定设置
`COLAMD_OFFLINE=1`，因此不会在后台检查 GitHub 更新；升级应重新取得经过
校验的新 `.deb`/离线介质，而不是让应用自行下载。该开关针对 ColaMD 的
更新通道；用户主动点击 Markdown 中的 `http(s)` 链接时，程序仍可能交给系统
浏览器打开。若安全策略要求进程完全禁止外联，还需要在主机防火墙、网闸或
网络命名空间层阻断，不能只依赖应用配置。

## 只有 `.deb` 时安装

如果目标机已经预装了包元数据中列出的依赖，可以直接安装：

```bash
sha256sum -c colamd_<版本>_amd64.deb.sha256
sudo dpkg -i colamd_<版本>_amd64.deb
```

如果 `dpkg` 报告缺少 `libgtk-3-0`、`libnss3`、`libsecret-1-0` 等依赖，目标机
当前不具备完整离线运行条件。不要在隔离环境中执行联网修复；改用完整的
`*-offline.tar.gz`，或由管理员从已审核的 Debian 10 安装源补齐同架构依赖。

## 升级、卸载和回滚

升级直接使用新介质重复安装：

```bash
sudo bash install-offline.sh
dpkg-query -W colamd
```

卸载只移除 ColaMD，不自动删除可能被其他程序共享的 GTK 等依赖：

```bash
sudo dpkg -r colamd
```

用户文档和主题位于当前用户的 home 目录，不由 `.deb` 删除。如需清理个人
配置，请先备份后再执行：

```bash
mv ~/.config/ColaMD ~/.config/ColaMD.backup-$(date +%Y%m%d-%H%M%S)
mv ~/.colamd ~/.colamd.backup-$(date +%Y%m%d-%H%M%S) 2>/dev/null || true
```

回滚时安装旧版本介质即可；不要使用 `apt autoremove` 作为 ColaMD 卸载的
固定步骤，因为它可能影响其他桌面程序。

## GitHub Actions 与验收

`.github/workflows/release.yml` 的 Linux 构建使用 Debian 10 builder 镜像，
并执行：

1. `npm ci`、Vite 构建和 `electron-builder --linux deb`；
2. 将 `.deb` 重打包为离线启动版本；
3. 下载 Debian 10 运行依赖，组装完整离线 tar；
4. 用 `SHA256SUMS` 校验介质；
5. 在 Debian 10 测试镜像中安装 `.deb`，再以 `--network none`、Xvfb、普通用户
   启动并检查 `renderer-ready`。由于普通 Docker runner 通常不授予 Chromium
   user namespace，测试命令额外使用 `--no-sandbox`；这只用于 CI 容器验收，
   生产桌面启动不应添加该参数。

构建区需要联网下载 npm、Electron 和 Debian archive；这不等于目标机需要
联网。Action 的 Debian 10 smoke 只证明安装、Electron 启动、渲染进程加载和
离线更新策略；真实 UOS 内核、企业桌面环境、中文字体、显卡驱动和生产策略
仍需在目标机器上单独验收。
