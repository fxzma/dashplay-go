# DashPlay Go（中兴 F50 / OpenWrt ARM64 纯 Go 重构发行版）

本仓库为 **中兴 F50（OpenWrt ARM64）** 专用的 **DashPlay 纯 Go 原生重构版** 二进制发行仓库。  
下载 Releases 中的安装包即可直接安装运行，**无需编译、无需 Java（JRE）、无需 Python 运行时**，并完整内置精简版 OpenWrt LuCI 中文管理界面、私有 BlueZ 5.83 蓝牙运行时与 `acme.sh`。

> **致谢与原项目说明**  
> 本项目基于 **一只小黑狗（yizhixiaoheigou）** 开发的优秀开源项目 **[DashPlay](https://github.com/yizhixiaoheigou/DashPlay)**（原版仓库：`https://github.com/yizhixiaoheigou/DashPlay`）的无线 CarPlay 网页方案与车机适配思路，面向 **中兴 F50（OpenWrt ARM64）** 进行了全栈纯 Go 原生重构、性能与稳定性深度调优以及三端界面重设计。  
> 衷心感谢原作者的开创性工作！原版多设备支持（N1 / 玩客云 / Debian 等）与原版教程请访问原项目仓库：[https://github.com/yizhixiaoheigou/DashPlay](https://github.com/yizhixiaoheigou/DashPlay)。

> 本仓库仅发布预编译安装包、使用文档与更新日志，不含 Go 源代码，也不包含任何个人配置、域名 Token 或第三方私有认证密钥。

---

## Go 原生重构版亮点与 F50 真机实测数据

基于中兴 F50（OpenWrt 25.12 ARM64 + 特斯拉实车无线 CarPlay 60 fps H.265）真机实测对比：

| 对比维度 | 原 Java + Python 架构 | DashPlay Go（`v0.2.0` F50 实测） | 提升幅度 |
|---|---|---|---|
| **运行时依赖** | OpenJDK 21 (JRE) + Python 3 | **零 Java、零 Python**，单静态原生二进制 | 无外部运行时 |
| **常驻进程数** | JVM + 多个 Python 守护/轮询进程 | **1 个 Go 进程**（+ 原生 BlueZ） | 极致精简 |
| **整套常驻内存** | ~151 MB（Java ~107 MB + Python ~44 MB） | 待机 **~7–12 MB** / 60 fps 播放 **~19.4 MB** | **降低 ~87%** |
| **冷启动监听就绪** | 数秒（含 JVM 预热） | **~50 ms**（服务重启仅 **10–20 ms**） | 毫秒级就绪 |
| **60 fps H.265 播放 CPU** | 较高且偶发 JVM GC 抖动 | **八核占比 ~0.33%**（待机 ~0.08%），**0 GC 卡顿** | 丝滑低发热 |
| **盒端视频转发峰值延迟** | 24.8 ms | **0.86 – 2.4 ms**（0 丢帧、0 乱序） | **降低 ~90%** |
| **车机触控与首屏加载** | 首包 44.5 KB、拖动触发页面重排 | 首包 Gzip **~3.4 KB**、**0 次重排**、独立 Worker 硬解 | 首包 **缩减 92%** |
| **TLS 加密吞吐** | 默认软件 ChaCha20（287 MB/s） | 开启 ARMv8 AES-GCM 硬件加速（**1,395 MB/s**） | **4.86× 加速** |
| **F50 闪存静置写入** | 70 秒 >150 次刷盘 | 状态/日志迁入内存盘，70 秒仅 1 次批量落盘 | **写入降 99%+** |
| **完整安装包体积** | ~60–100 MB（含 JRE） | **~8.61 MB**（含 Go 主程序 + 前端 + BlueZ + LuCI） | **缩减 ~90%** |
| **F50 蓝牙重启稳定性** | 偶发 Marlin3 `CP2 assert` 芯片复位 | 优雅 D-Bus 关断 + 孤儿自愈，连续重启 **0 次异常** | 彻底根治 |

### 核心体验升级

- **全新三端统一界面（`v0.2.0` 重磅升级）**：
  - **`:18080` 统一现代控制台**：零外部 CDN 离线运行，深色座舱默认 + 跟随系统浅色 + 手动切换；整合「**概览与设备 / 车机与省电 / 网络与域名 / 系统与更新**」4 个标签页，免跳转 OpenWrt 后台即可一站式完成配对、省电定时、特斯拉模式、声音路由、DDNS 与端口配置，全程无刷新异步提示，内置实时硬件监控（内存 / 芯片温度 / 蓝牙状态）与 4 通道在线运行日志查看。
  - **`:18443` 车机侧边抽屉精简**：移除底部推广二维码、将低频「简易设置」下沉至底部辅助区，与统一控制台保持一致的深色座舱质感。
  - **OpenWrt LuCI 精简**：由原先 8 个零散标签页合并为 3 个清晰分组（`概览与车机 / 网络与域名 / 系统与更新`），全中文标注并直连控制台。
- **纯 Go 一键在线升级与国内镜像并行测速**：
  - 对接本仓库 `fxzma/dashplay-go` 发行源，内置 GitHub 直连 + 8 个国内加速镜像并行测速、可视化速度条排名与点选选源；在线升级自动通过官方 `SHA256SUMS.txt` 严格校验安装包完整性。
- **车机后台定时省电 & 极速重连**：
  - 关闭车机浏览器或切到后台/休眠超过设定时间（默认 **5 分钟 / 300 秒**，可在控制台分段胶囊按钮秒改并热生效）自动断开无线 CarPlay 以降低手机发热与耗电；切回网页即零延迟唤醒蓝牙邀请（iAP2 全链路实测 **672 ms**，且修复了 H.265 异步初始化首帧丢弃导致的 9 秒黑屏与误降级软解）。
- **多网段安全管理**：
  - 自动同步 OpenWrt 防火墙 `input=ACCEPT` 信任区域（支持热点 `100.96.0.0/24` 以及 WireGuard 等已加入 `lan` 区域的内网直连控制台，同时严格隔离 WAN 外网）；所有域名 Token 脱敏不回显。

---

## Releases 附件说明（该下哪一个？）

本版本在 **[Releases](https://github.com/fxzma/dashplay-go/releases/tag/v0.2.0)** 中同时提供 **OpenWrt（中兴 F50）** 与 **Debian / Armbian ARM64** 安装包（**按你的设备系统选其中 1 个主包下载即可，无需全下**）：

> **⚠️ 特别说明**：**本版本的 Debian / Armbian ARM64 版本（`.deb` / `-debian-arm64.run`）尚未经过真机测试**（目前仅完成单元测试、包结构/安全审计与 ARM64 二进制自检），中兴 F50 OpenWrt 版本已完整真机验收通过；欢迎在斐讯 N1 / 香橙派 / 树莓派等 Armbian/Debian ARM64 设备上尝鲜并反馈实测结果！

| 附件文件名 | 大小 | 适用系统与用途 | 验证状态 / 推荐度 |
|---|---:|---|---|
| **`dashplay-go-0.2.0-f50-arm64.run`** | ~8.61 MB | **OpenWrt / F50 全版本通用一键自解压包**（TTYD / SSH 执行 `sh` 即可，自带校验与升级/回退） | **F50 已实测 · 首选** |
| **`dashplay-go-0.2.0-f50-arm64.apk`** | ~8.62 MB | **OpenWrt 25.12+（`apk`）标准软件包**（安装后纳入系统「系统 → 软件包」管理） | **F50 已实测** |
| **`dashplay-go_0.2.0-1_aarch64_generic.ipk`** | ~8.59 MB | **OpenWrt 24.10 及更早版本（`opkg`）软件包**（支持旧版 LuCI 网页直接上传安装） | 结构审计通过 |
| **`dashplay-go-0.2.0-f50-arm64.tar.gz`** | ~8.61 MB | OpenWrt / F50 标准离线压缩包（适合手动解压审查或集成固件） | 结构审计通过 |
| **`dashplay-go_0.2.0-1_arm64.deb`** | ~4.40 MB | **Debian / Armbian / Ubuntu ARM64 标准 `.deb` 包**（内置 `systemd` 服务，支持自建热点与复用现有 Wi-Fi 双模式，`sudo apt install` 自动补齐依赖） | **⚠️ 未经真机测试（实验性）** |
| **`dashplay-go-0.2.0-debian-arm64.run`** | ~4.40 MB | **Debian / Armbian / Ubuntu ARM64 通用自解压包**（同时供 Debian 端在线更新使用） | **⚠️ 未经真机测试（实验性）** |
| `*.sha256`（共 6 个） | ~100 B | 分别对应上面 6 个安装包的单文件 SHA-256 校验值 | 可选校验 |
| `SHA256SUMS.txt` | ~600 B | 本版本全部安装包的汇总 SHA-256 校验清单（同时供控制台在线更新器按平台验签） | 校验 / 在线更新清单 |

> **关于 OpenWrt 网页「系统 → 软件包 → 上传软件包」的重要说明**：
> - **OpenWrt 24.10 及更早版本（`opkg`）**：直接下载 `dashplay-go_0.2.0-1_aarch64_generic.ipk`，在 LuCI 网页「系统 → 软件包 → 上传软件包」选中上传即可一键安装。
> - **OpenWrt 25.12+（`apk`，含当前 F50 MU300 固件）**：OpenWrt 25.12 网页上传按钮底层固定执行 `apk add /tmp/upload.apk`（不带 `--allow-untrusted`），会拦截**所有**非 OpenWrt 官方私钥签名的第三方 `.apk`（报错 `UNTRUSTED signature`）。请在网页内置的「**系统 → TTYD 终端**」或 SSH 中执行下方 1 行命令安装 `.apk` 或 `.run`（装完 `.apk` 后就能在 LuCI「系统 → 软件包」页面直接查看与卸载）。

---

## 快速安装 / 无损升级（ZTE F50 OpenWrt ARM64）

> **老用户升级提示**：已安装 `v0.2.0` 及以后版本后，后续版本可直接在控制台（`http://<F50地址>:18080/#system`）点击「检查更新 → 立即升级」一键完成（支持国内镜像加速）。从原版或 `v0.1.0` 升级请使用下方任一方式，**原有配置、配对手机、证书与认证文件均无损保留**。

### 方式一：一键自解压包 `.run`（推荐，全 OpenWrt 版本通用）

在 F50 网页「系统 → TTYD 终端」或 SSH（`root`）中执行：

```sh
cd /tmp && \
wget -O dashplay-go-0.2.0-f50-arm64.run https://github.com/fxzma/dashplay-go/releases/download/v0.2.0/dashplay-go-0.2.0-f50-arm64.run && \
wget -O dashplay-go-0.2.0-f50-arm64.run.sha256 https://github.com/fxzma/dashplay-go/releases/download/v0.2.0/dashplay-go-0.2.0-f50-arm64.run.sha256 && \
sha256sum -c dashplay-go-0.2.0-f50-arm64.run.sha256 && \
sh dashplay-go-0.2.0-f50-arm64.run && \
rm -f /tmp/dashplay-go-0.2.0-f50-arm64.run*
```

### 方式二：OpenWrt 25.12+ 安装 `.apk`（纳入系统软件包管理）

在 F50 网页「系统 → TTYD 终端」或 SSH（`root`）中执行：

```sh
cd /tmp && \
wget -O dashplay-go-0.2.0-f50-arm64.apk https://github.com/fxzma/dashplay-go/releases/download/v0.2.0/dashplay-go-0.2.0-f50-arm64.apk && \
apk add --allow-untrusted --no-network /tmp/dashplay-go-0.2.0-f50-arm64.apk && \
rm -f /tmp/dashplay-go-0.2.0-f50-arm64.apk
```

安装后即可在 OpenWrt 网页「**系统 → 软件包**」看到 `dashplay-go (0.2.0-r1)`，并在「**服务 → DashPlay**」直接管理（无需重启盒子）。

### 方式三：OpenWrt 24.10 及更早版本网页上传 `.ipk`

1. 下载 `dashplay-go_0.2.0-1_aarch64_generic.ipk`；
2. 打开 OpenWrt 网页后台 → **系统 → 软件包 → 上传软件包**；
3. 选择该 `.ipk` 文件点击安装即可。

### 方式四：Debian / Armbian / Ubuntu ARM64 安装 `.deb`（⚠️ 本版本未经真机测试）

适用于斐讯 N1、香橙派、树莓派 3/4/5、RK35xx 等 ARM64 Debian/Armbian 设备（零 Java、零 Python，`systemd` 托管，支持自建 `hostapd+dnsmasq` 热点与复用现有 Wi-Fi 双模式）：

```sh
cd /tmp && \
wget -O dashplay-go_0.2.0-1_arm64.deb https://github.com/fxzma/dashplay-go/releases/download/v0.2.0/dashplay-go_0.2.0-1_arm64.deb && \
sudo apt update && \
sudo apt install -y ./dashplay-go_0.2.0-1_arm64.deb && \
rm -f /tmp/dashplay-go_0.2.0-1_arm64.deb
```

安装完成后访问 `http://<设备IP>:18080/` 即可在统一控制台切换无线模式、配置热点名称/密码/信道并配对 iPhone；查看日志执行 `sudo journalctl -u dashplay -f`。

---

## 升级与全新安装说明

- **已安装过原版 DashPlay 或 `v0.1.0` 的 F50**：以上任一方式均可**无损升级**，原有 `/etc/config/dashplay`、配对手机记录、证书与 `/opt/dashplay/identity/offline-mfi/` 会完整保留，并自动备份原版启动脚本至 `/opt/dashplay/state/init.d.dashplay.python.bak`。
- **全新未安装过 DashPlay 的 F50**：安装包已自带纯 Go 主程序、车机前端、私有 BlueZ 5.83 运行时（`/opt/dashplay-bluez`）、`acme.sh` 与 OpenWrt LuCI 中文管理界面；出于安全与合规原因，公开安装包**不包含** CarPlay 离线认证密钥，全新设备安装完毕后请将自备的 `certificate.p7b` 与 `identity.pk8` 放入 `/opt/dashplay/identity/offline-mfi/`（权限 `600`），再执行 `/etc/init.d/dashplay start`。

---

## 访问入口与常用维护命令

- **DashPlay 统一控制台**：`http://<F50地址>:18080/`（配对/切换手机、定时省电、特斯拉模式、声音路由、域名与端口、镜像测速升级、实时硬件监控与运行日志）
- **OpenWrt 管理后台**：`http://<F50地址>/cgi-bin/luci/admin/services/dashplay`（`服务 → DashPlay`）
- **车机 CarPlay 画面**：`https://<你的域名或dashplay.lan>:18443/`

```sh
# 启动 / 停止 / 重启服务
/etc/init.d/dashplay start
/etc/init.d/dashplay stop
/etc/init.d/dashplay restart

# 查看运行日志
tail -f /var/run/dashplay/supervisor.log
tail -f /var/run/dashplay/receiver.log
tail -f /var/run/dashplay/bluetooth.log

# 卸载（如通过 .apk 安装，可在 LuCI 软件包页卸载，或执行）
apk del dashplay-go

# 卸载（如通过 .run 安装，保留配置、配对与证书；如有原版备份会自动恢复原启动脚本）
sh dashplay-go-0.2.0-f50-arm64.run --uninstall

# 彻底清理全部文件与配置
sh dashplay-go-0.2.0-f50-arm64.run --uninstall --purge
```

---

## 致谢与原项目

- **原项目仓库**：[yizhixiaoheigou/DashPlay](https://github.com/yizhixiaoheigou/DashPlay)（作者：**一只小黑狗 / yizhixiaoheigou**）
- **详细更新日志**：请参阅 [CHANGELOG.md](CHANGELOG.md)
