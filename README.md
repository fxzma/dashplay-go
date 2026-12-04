# DashPlay Go（中兴 F50 / OpenWrt ARM64 纯 Go 发行版）

本仓库为 **ZTE F50（OpenWrt ARM64）** 专用的 **DashPlay 纯 Go 原生重构版**二进制发行仓库。  
下载 Releases 中的安装包即可直接安装运行，**无需编译、无需 Java（JRE）、无需 Python 运行时**，且已完整封装 OpenWrt LuCI 中文管理界面、私有 BlueZ 5.83 蓝牙栈与 `acme.sh`。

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
| 完整安装包体积 | ~60–100 MB（含 JRE） | **~8.57 MB**（含 Go 主程序 + 前端 + BlueZ + LuCI） |

- **后台自动断开省电**：关闭车机浏览器或将网页切到后台/休眠超过设定时间（默认 **5 分钟 / 300 秒**）后自动断开无线 CarPlay 以降低手机功耗，切回网页即自动重连（约 3 秒出图）。
- **双设置界面实时同步**：可在车机/手机打开盒子设置页（`:18080` →「省电与自动断开」）实时修改并立即生效（不中断当前投屏），与 OpenWrt LuCI（`服务 → DashPlay`）双向同步。
- **车机网页深度优化**：支持 Worker 离屏硬件解码、H.265 异步初始化首帧关键帧缓冲（避免切回黑屏与误降级软解）、零重排触控、Gzip 与哈希资源永久缓存。
- **F50 硬件专项加固**：修复 Marlin3 蓝牙重启偶发 `CP2 assert`、孤儿 BlueZ 残留自愈、全蓝牙 `rfkill` 解锁与 ARMv8 AES-GCM 硬件加密加速。

---

## Releases 附件说明（该下哪一个？）

本版本在 **[Releases](https://github.com/fxzma/dashplay-go/releases/tag/v0.1.0)** 中提供了 4 种打包格式及对应校验文件（**只需要按你的安装习惯选其中 1 个主包即可，无需全下**）：

| 附件文件名 | 大小 | 用途与适用场景 | 推荐度 |
|---|---:|---|---|
| **`dashplay-go-0.1.0-f50-arm64.run`** | ~8.57 MB | **全版本通用一键自解压安装包**（SSH / 网页终端执行 `sh` 即可，自带 SHA-256 校验、自动识别升级与回退，兼容所有 F50 OpenWrt 版本） | **首选推荐** |
| **`dashplay-go-0.1.0-f50-arm64.apk`** | ~8.58 MB | **OpenWrt 25.12+（`apk`）标准软件包**（中兴 F50 新版 OpenWrt 25.12 固件专用；安装后纳入系统「系统 → 软件包」列表，支持网页查看版本与一键卸载） | 25.12 软件包管理推荐 |
| **`dashplay-go_0.1.0-1_aarch64_generic.ipk`** | ~8.55 MB | **OpenWrt 24.10 及更早版本（`opkg`）软件包**（支持在旧版 OpenWrt 网页「**系统 → 软件包 → 上传软件包**」直接上传一键安装） | 24.10 及更早网页上传推荐 |
| **`dashplay-go-0.1.0-f50-arm64.tar.gz`** | ~8.57 MB | **标准离线压缩包**（与 `.run` 内容完全相同，适合想先手动解压审查文件或自行集成到固件的用户） | 高级/自定义 |
| `*.sha256`（共 4 个） | ~100 B | 分别对应上面 4 个安装包的单文件 SHA-256 校验值，供 `sha256sum -c` 校验下载文件是否完整未被篡改 | 可选校验 |
| `SHA256SUMS.txt` | ~400 B | 本版本全部 4 个安装包的汇总 SHA-256 校验清单 | 可选校验 |

> **关于 OpenWrt 网页「系统 → 软件包 → 上传软件包」的重要说明**：
> - **OpenWrt 24.10 及更早版本（`opkg`）**：直接下载 `dashplay-go_0.1.0-1_aarch64_generic.ipk`，在 LuCI 网页「系统 → 软件包 → 上传软件包」选中上传即可一键安装。
> - **OpenWrt 25.12+（`apk`，含当前 F50 MU300 固件）**：OpenWrt 25.12 网页上传按钮底层固定执行 `apk add /tmp/upload.apk`（**不带 `--allow-untrusted`**），会拦截**所有**非 OpenWrt 官方私钥签名的第三方 `.apk`（报错 `UNTRUSTED signature`，连原版 DashPlay 的 `.apk` 也是如此）。因此 OpenWrt 25.12 用户请直接打开网页内置的「**系统 → TTYD 终端**」或 SSH，用下面的 1 行命令安装 `.apk` 或 `.run`（装完 `.apk` 后就能在 LuCI「系统 → 软件包」页面直接管理和卸载）。

---

## 快速安装 / 无损升级（ZTE F50 OpenWrt ARM64）

### 方式一：一键自解压包 `.run`（推荐，全 OpenWrt 版本通用）

在 F50 网页「系统 → TTYD 终端」或 SSH（`root`）中执行：

```sh
cd /tmp && \
wget -O dashplay-go-0.1.0-f50-arm64.run https://github.com/fxzma/dashplay-go/releases/download/v0.1.0/dashplay-go-0.1.0-f50-arm64.run && \
wget -O dashplay-go-0.1.0-f50-arm64.run.sha256 https://github.com/fxzma/dashplay-go/releases/download/v0.1.0/dashplay-go-0.1.0-f50-arm64.run.sha256 && \
sha256sum -c dashplay-go-0.1.0-f50-arm64.run.sha256 && \
sh dashplay-go-0.1.0-f50-arm64.run && \
rm -f /tmp/dashplay-go-0.1.0-f50-arm64.run*
```

### 方式二：OpenWrt 25.12+ 安装 `.apk`（纳入系统软件包管理）

在 F50 网页「系统 → TTYD 终端」或 SSH（`root`）中执行：

```sh
cd /tmp && \
wget -O dashplay-go-0.1.0-f50-arm64.apk https://github.com/fxzma/dashplay-go/releases/download/v0.1.0/dashplay-go-0.1.0-f50-arm64.apk && \
apk add --allow-untrusted --no-network /tmp/dashplay-go-0.1.0-f50-arm64.apk && \
rm -f /tmp/dashplay-go-0.1.0-f50-arm64.apk
```

安装后即可在 OpenWrt 网页「**系统 → 软件包**」中看到 `dashplay-go`，并在「**服务 → DashPlay**」直接配置（无需重启盒子）。

### 方式三：OpenWrt 24.10 及更早版本网页上传 `.ipk`

1. 下载 `dashplay-go_0.1.0-1_aarch64_generic.ipk`；
2. 打开 OpenWrt 网页后台 → **系统 → 软件包 → 上传软件包**；
3. 选择该 `.ipk` 文件点击安装即可。

---

## 升级与全新安装说明

- **已安装过原版 DashPlay 的 F50（推荐）**：以上任一方式均可**无损升级**，原有 `/etc/config/dashplay`、配对手机记录、证书与 `/opt/dashplay/identity/offline-mfi/` 会完整保留，且自动备份原 `/etc/init.d/dashplay` 至 `/opt/dashplay/state/init.d.dashplay.python.bak`。
- **全新未安装过 DashPlay 的 F50**：安装包已自带纯 Go 主程序、车机前端、私有 BlueZ 5.83 运行时（`/opt/dashplay-bluez`）、`acme.sh` 与 OpenWrt LuCI 中文管理界面；出于安全与合规原因，公开安装包**不包含** CarPlay 离线认证密钥，全新设备安装完毕后请将自备的 `certificate.p7b` 与 `identity.pk8` 放入 `/opt/dashplay/identity/offline-mfi/`（权限 `600`），再执行 `/etc/init.d/dashplay start`。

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

# 卸载（如通过 .apk 安装，直接在 LuCI 软件包页点移除，或执行）
apk del dashplay-go

# 卸载（如通过 .run 安装，保留配置、配对与证书；如有原版备份会自动恢复原启动脚本）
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
