# DashPlay Go（中兴 F50 / OpenWrt ARM64 纯 Go 发行版）

本仓库为 **ZTE F50（OpenWrt ARM64）** 专用的 **DashPlay 纯 Go 原生重构版**二进制发行仓库。  
下载 Releases 中的安装包即可直接安装运行，**无需编译、无需 Java（JRE）、无需 Python 运行时**。

> 本仓库仅发布预编译安装包、使用文档与更新日志，不含 Go 源代码，也不包含任何个人配置、域名 Token 或第三方私有认证密钥。

---

## 核心特性（相对原 Java + Python 架构）

| 指标 | 原 Java + Python 版 | DashPlay Go (`v0.1.0`) |
|---|---|---|
| 运行进程数 | Java + 多个 Python 脚本 | **1 个静态原生进程**（+ BlueZ） |
| 整套常驻内存（PSS） | ~151 MB | **~19.4 MB（降幅约 87%）** |
| 冷启动监听就绪 | 数秒（含 JVM 预热） | **~50 ms** |
| 60 fps H.265 播放 CPU | 较高且偶发 GC 抖动 | **~0.3%（八核占比），无 GC 卡顿** |
| 闪存静置写入 | 高频刷盘 | 迁入内存盘，写入次数 **降低 99%+** |
| 完整安装包体积 | ~60–100 MB（含 JRE） | **8.57 MB**（含 Go 主程序 + 前端 + BlueZ + LuCI） |

- **后台自动断开省电**：关闭车机浏览器或将网页切到后台/休眠超过设定时间（默认 **5 分钟 / 300 秒**）后自动断开无线 CarPlay 以降低手机功耗，切回网页即自动重连（约 3 秒出图）。
- **双设置界面实时同步**：可在车机/手机打开盒子设置页（`:18080` →「省电与自动断开」）实时修改并立即生效（不中断当前投屏），与 OpenWrt LuCI（`服务 → DashPlay`）双向同步。
- **车机网页深度优化**：支持 Worker 离屏硬件解码、H.265 异步初始化首帧关键帧缓冲（避免切回黑屏与误降级软解）、零重排触控、Gzip 与哈希资源永久缓存。
- **F50 硬件专项加固**：修复 Marlin3 蓝牙重启偶发 `CP2 assert`、孤儿 BlueZ 残留自愈、全蓝牙 `rfkill` 解锁与 ARMv8 AES-GCM 硬件加密加速。

---

## 快速安装 / 无损升级（ZTE F50 OpenWrt ARM64）

### 方式一：F50 联网在线一键安装（推荐）

通过 SSH 登录 F50（`root`）直接执行：

```sh
cd /tmp && \
wget -O dashplay-go-0.1.0-f50-arm64.run https://github.com/fxzma/dashplay-go/releases/download/v0.1.0/dashplay-go-0.1.0-f50-arm64.run && \
wget -O dashplay-go-0.1.0-f50-arm64.run.sha256 https://github.com/fxzma/dashplay-go/releases/download/v0.1.0/dashplay-go-0.1.0-f50-arm64.run.sha256 && \
sha256sum -c dashplay-go-0.1.0-f50-arm64.run.sha256 && \
sh dashplay-go-0.1.0-f50-arm64.run && \
rm -f /tmp/dashplay-go-0.1.0-f50-arm64.run*
```

### 方式二：离线下载上传安装

从本仓库 **[Releases](https://github.com/fxzma/dashplay-go/releases)** 下载最新版 **`dashplay-go-0.1.0-f50-arm64.run`** 和对应的 `.sha256` 文件，上传至 F50 的 `/tmp/` 目录后，通过 SSH 以 `root` 执行：

```sh
# 1. 可选：核对 SHA-256 校验值
sha256sum -c /tmp/dashplay-go-0.1.0-f50-arm64.run.sha256

# 2. 可选：仅检查架构与完整性（不修改系统）
sh /tmp/dashplay-go-0.1.0-f50-arm64.run --check

# 3. 执行安装 / 无损升级（自动校验内置 SHA-256、安装并启动）
sh /tmp/dashplay-go-0.1.0-f50-arm64.run
```

> 也可以下载 `dashplay-go-0.1.0-f50-arm64.tar.gz`，解压后执行 `sh install.sh`。

### 升级与全新安装说明

- **已安装过原版 DashPlay 的 F50（推荐）**：直接运行 `.run` 即可**无损升级**，原有 `/etc/config/dashplay`、配对手机记录、证书与 `/opt/dashplay/identity/offline-mfi/` 会完整保留，且自动备份原 `/etc/init.d/dashplay` 至 `/opt/dashplay/state/init.d.dashplay.python.bak`。
- **全新未安装过 DashPlay 的 F50**：安装包已自带纯 Go 主程序、车机前端、私有 BlueZ 5.83 运行时（`/opt/dashplay-bluez`）、`acme.sh` 与 OpenWrt LuCI 管理界面；出于安全与合规原因，公开安装包**不包含** CarPlay 离线认证密钥，全新设备安装完毕后请将自备的 `certificate.p7b` 与 `identity.pk8` 放入 `/opt/dashplay/identity/offline-mfi/`（权限 `600`），再执行 `/etc/init.d/dashplay start`。

---

## 常用维护命令

```sh
# 启动 / 停止 / 重启服务
/etc/init.d/dashplay start
/etc/init.d/dashplay stop
/etc/init.d/dashplay restart

# 查看运行日志
tail -f /var/run/dashplay/supervisor.log
tail -f /var/run/dashplay/receiver.log
tail -f /var/run/dashplay/bluetooth.log

# 卸载纯 Go 版（保留配置、配对与证书；如有原版备份会自动恢复原启动脚本）
sh dashplay-go-0.1.0-f50-arm64.run --uninstall

# 彻底清理全部文件与配置
sh dashplay-go-0.1.0-f50-arm64.run --uninstall --purge
```

---

## 设置入口

- **盒子设置页**：`http://<F50地址>:18080/`（配对/切换手机、音频路由、**省电与自动断开时间**、诊断导出）
- **OpenWrt 管理后台**：`服务 → DashPlay`
- **车机 CarPlay 画面**：`https://<你的域名或dashplay.lan>:18443/`

详细更新记录请参阅 [CHANGELOG.md](CHANGELOG.md)。
