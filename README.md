# DashPlay Go（中兴 F50 / OpenWrt & Debian ARM64 纯 Go 重构发行版）

本仓库为面向 **中兴 F50（OpenWrt ARM64）** 及 **Debian / Armbian ARM64** 盒子的 **DashPlay 纯 Go 原生重构版** 二进制发行仓库。  
下载 Releases 中的安装包即可直接安装运行，**无需编译、无需 Java（JRE）、无需 Python 运行时**，OpenWrt 版完整内置精简中文 LuCI 管理界面、私有 BlueZ 5.83 蓝牙运行时与 `acme.sh`。

> **致谢与原项目说明**  
> 本项目基于 **一只小黑狗（yizhixiaoheigou）** 开发的优秀开源项目 **[DashPlay](https://github.com/yizhixiaoheigou/DashPlay)**（原版仓库：`https://github.com/yizhixiaoheigou/DashPlay`）的无线 CarPlay 网页方案与车机适配思路，面向 **中兴 F50（OpenWrt ARM64）** 进行了全栈纯 Go 原生重构、性能与稳定性深度调优以及三端界面重设计。  
> 衷心感谢原作者的开创性工作！原版多设备支持与原版教程请访问原项目仓库：[https://github.com/yizhixiaoheigou/DashPlay](https://github.com/yizhixiaoheigou/DashPlay)。

> **仓库性质声明**：本仓库仅发布预编译安装包、使用文档、校验清单与更新日志，不含 Go 源代码，也不包含任何个人配置、域名 Token 或第三方私有认证密钥。

---

## 目录

1. [Go 原生重构版亮点与 F50 真机实测数据](#go-原生重构版亮点与-f50-真机实测数据)
2. [Releases 附件速查（该下哪一个？）](#releases-附件速查该下哪一个)
3. [详细安装与上手指南（给人类看）](#详细安装与上手指南给人类看)
4. [自动化安装与验收手册（给 AI Agent 看）](#自动化安装与验收手册给-ai-agent-看)
5. [详细日志录制与诊断包导出说明（遇到问题怎么反馈）](#详细日志录制与诊断包导出说明遇到问题怎么反馈)
6. [常用维护、升级与卸载命令](#常用维护升级与卸载命令)

---

## Go 原生重构版亮点与 F50 真机实测数据

基于中兴 F50（OpenWrt 25.12 ARM64 + 特斯拉实车无线 CarPlay 60 fps H.265）真机实测对比：

| 对比维度 | 原 Java + Python 架构 | DashPlay Go（F50 实测） | 提升幅度 |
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
| **完整安装包体积** | ~60–100 MB（含 JRE） | **~8.6 MB**（含 Go 主程序 + 前端 + BlueZ + LuCI） | **缩减 ~90%** |
| **F50 蓝牙重启稳定性** | 偶发 Marlin3 `CP2 assert` 芯片复位 | 优雅 D-Bus 关断 + 孤儿自愈，连续重启 **0 次异常** | 彻底根治 |

### 核心特性一览

- **全新统一控制台（`:18080`）**：零外部 CDN 离线运行，深色座舱默认 + 自动跟随浅色 + 手动切换；整合「**概览与设备 / 车机与省电 / 网络与域名 / 系统与更新**」4 个标签页，无需反复跳转 OpenWrt 后台即可完成配对、定时省电、特斯拉模式、声音路由、域名端口、镜像测速升级、实时硬件状态监控与在线日志查看。
- **一键在线升级与国内镜像测速**：内置 GitHub 直连 + 多个国内加速镜像并行测速，升级前强制通过官方 `SHA256SUMS.txt` 校验完整性，按平台自动匹配正确安装包。
- **车机后台定时省电 & 极速重连**：关闭车机浏览器或切后台超过设定时间（默认 5 分钟，控制台随时热修改）自动断开无线 CarPlay 降低手机发热，切回即零延迟重连。
- **多网段安全访问**：自动同步 OpenWrt 防火墙 `input=ACCEPT` 信任区域（兼容热点 `100.96.0.0/24` 及 WireGuard 等信任内网管理），同时严格拒绝外网访问。

---

## Releases 附件速查（该下哪一个？）

请前往 **[Releases 最新版本页面](https://github.com/fxzma/dashplay-go/releases/latest)**，**按你的设备系统选择其中 1 个主包即可（无需全下）**（当前最新版本为 **`v0.3.3`**）：

> **⚠️ 关于 Debian / Armbian 版本的说明**：Debian / Armbian ARM64 安装包（`.deb` / `-debian-arm64.run`）已完成单元测试、包结构审计与 ARM64 交叉编译校验，但**尚未在真实 Debian / Armbian 硬件上完整实机测试**；中兴 F50 OpenWrt 版本已经过完整真机与实车验收。欢迎 N1 / 香橙派 / 树莓派用户尝鲜并附诊断包反馈！

| 附件文件名 | 适用系统与用途 | 验证状态 / 推荐度 |
|---|---|---|
| **`dashplay-go-0.3.3-f50-arm64.run`** | **中兴 F50 / OpenWrt 全版本通用一键包**（TTYD / SSH 直接 `sh` 安装，支持升级与回退） | **F50 已实测 · 首选** |
| **`dashplay-go-0.3.3-f50-arm64.apk`** | **OpenWrt 25.12+（`apk`）标准软件包**（安装后纳入 LuCI「系统 → 软件包」管理） | **F50 已实测** |
| **`dashplay-go_0.3.3-1_aarch64_generic.ipk`** | **OpenWrt 24.10 及更早版本（`opkg`）软件包**（支持旧版 LuCI 网页直接上传） | 结构审计通过 |
| **`dashplay-go-0.3.3-f50-arm64.tar.gz`** | OpenWrt / F50 离线归档包（适合手动审查或固件集成） | 结构审计通过 |
| **`dashplay-go_0.3.3-1_arm64.deb`** | **Debian / Armbian / Ubuntu ARM64 标准 `.deb` 包**（`systemd` 托管，支持自建热点与复用 Wi-Fi） | **⚠️ 未经真机测试（实验性）** |
| **`dashplay-go-0.3.3-debian-arm64.run`** | **Debian / Armbian / Ubuntu ARM64 通用自解压包**（亦供在线更新器调用） | **⚠️ 未经真机测试（实验性）** |
| `*.sha256` / `SHA256SUMS.txt` | SHA-256 校验文件与汇总校验清单 | 完整性核验 |

---

## 详细安装与上手指南（给人类看）

### 安装前准备（先确认 3 件事）

1. **确认设备与系统**：
   - **中兴 F50**：已刷 OpenWrt（ARM64 / `aarch64`，5.4 / 6.x 内核均支持），可通过网页打开 OpenWrt 后台（如 `http://192.168.1.1/`、`http://192.168.77.1/` 或 `http://100.96.0.1/`），且知道 `root` 密码。
   - **不会动你现有的网络与哨兵系统**：全新安装默认关闭特斯拉模式（`tesla_mode=0`、`shared_lan=0`），`wifi=auto` 仅**只读**获取现有 Wi-Fi 信息，**绝不修改**你的 Wi-Fi 热点配置、原 LAN 网段与防火墙；且安装前在 F50 上看不到 `/sys/class/bluetooth/hci0` 或 `hciconfig` 是**正常现象**（装完启动后由程序自带的私有 BlueZ 自动初始化拉起，切勿手动装系统 `bluez-daemon`）。
   - **Debian / Armbian 盒子（实验性）**：ARM64 架构，带支持 AP 或正常联网的无线网卡与可用蓝牙适配器，具备 `sudo` / `root` 权限。
2. **确认网络（国内下载加速）**：
   - 如果盒子直连 GitHub 较慢，可以把下面命令中的 `https://github.com/...` 前面加上任意可用镜像前缀（例如 `https://gh-proxy.com/https://github.com/...`），或者先用电脑/手机从 Releases 页面下载安装包，再上传到盒子 `/tmp/` 目录安装。
3. **关于 CarPlay 认证文件（重要）**：
   - **已经装过原版 DashPlay 或旧版 DashPlay Go 的老用户**：**不需要重新准备任何文件！** 本安装包会自动保留你原有的配置、已配对手机、证书和 `/opt/dashplay/identity/offline-mfi/` 认证文件，直接无损升级。
   - **全新未装过 DashPlay 的新盒子**：出于安全与合规原因，公开安装包不含 CarPlay 离线认证密钥（`certificate.p7b` 和 `identity.pk8`）。但**缺少它们不影响安装和启动**：装完即可直接打开 `:18080` 控制台并配对 iPhone；随后按下面「第二步」放入认证文件，CarPlay 会在几秒内自动拉起（无需重启）。

---

### 第一步：选择适合你的安装方式

#### 场景 A：已安装过 DashPlay Go `v0.2.0` 及以上版本（最简单，点两下升级）

1. 浏览器打开 DashPlay 控制台：`http://<你的盒子IP>:18080/`；
2. 切换到顶部 **「系统与更新」** 标签页；
3. 如果直连 GitHub 慢，先点击「下载加速镜像与测速」里的 **「开始测速」**，选最快的镜像（或保持「自动选择最快源」）；
4. 点击 **「检查更新」** → 发现新版本后点击 **「立即升级」**，等待约 10 秒自动校验并平滑重启即完成。

#### 场景 B：中兴 F50 / OpenWrt 首次安装或从原版升级（推荐 `.run` 或 `.apk`）

无需电脑装额外工具！用手机或电脑打开 OpenWrt 网页后台 → 左侧菜单 **「系统 → TTYD 终端」**（或用电脑 SSH 登录 `ssh root@<你的F50地址>`），登录后**完整复制粘贴**下面任意一种方式（以下以当前最新版 **`v0.3.3`** 为例）：

- **方式 1：一键自解压包 `.run`（推荐，OpenWrt 全版本通用）**

  ```sh
  VER="0.3.3"
  cd /tmp && \
  wget -O "dashplay-go-${VER}-f50-arm64.run" "https://github.com/fxzma/dashplay-go/releases/download/v${VER}/dashplay-go-${VER}-f50-arm64.run" && \
  wget -O "dashplay-go-${VER}-f50-arm64.run.sha256" "https://github.com/fxzma/dashplay-go/releases/download/v${VER}/dashplay-go-${VER}-f50-arm64.run.sha256" && \
  sha256sum -c "dashplay-go-${VER}-f50-arm64.run.sha256" && \
  sh "dashplay-go-${VER}-f50-arm64.run" && \
  rm -f /tmp/dashplay-go-${VER}-f50-arm64.run*
  ```

- **方式 2：OpenWrt 25.12+ 安装 `.apk`（可在 LuCI「系统 → 软件包」管理与卸载）**

  > 💡 **为什么不能直接在 OpenWrt 25.12 网页点击「上传软件包」？**  
  > OpenWrt 25.12 网页上传按钮固定执行 `apk add /tmp/upload.apk`（不带 `--allow-untrusted`），会拦截所有非官方私钥签名的第三方 `.apk` 并报 `UNTRUSTED signature`。请在「系统 → TTYD 终端」或 SSH 中执行下方命令：

  ```sh
  VER="0.3.3"
  cd /tmp && \
  wget -O "dashplay-go-${VER}-f50-arm64.apk" "https://github.com/fxzma/dashplay-go/releases/download/v${VER}/dashplay-go-${VER}-f50-arm64.apk" && \
  apk add --allow-untrusted --no-network "/tmp/dashplay-go-${VER}-f50-arm64.apk" && \
  rm -f "/tmp/dashplay-go-${VER}-f50-arm64.apk"
  ```

- **方式 3：OpenWrt 24.10 及更早版本（`opkg`）网页上传 `.ipk`**

  1. 在电脑或手机上下载 `dashplay-go_0.3.3-1_aarch64_generic.ipk`；
  2. 打开 OpenWrt 网页后台 → **系统 → 软件包 → 上传软件包**；
  3. 选中刚下载的 `.ipk` 文件点击安装即可。

> **国内直连下载失败怎么办？**  
> 在上面命令里的 `https://github.com/...` 前面加上镜像前缀，例如把下载地址改为：  
> `https://gh-proxy.com/https://github.com/fxzma/dashplay-go/releases/download/v0.3.3/...`

#### 场景 C：Debian / Armbian / Ubuntu ARM64 盒子安装（⚠️ 实验性，未经真机测试）

在 SSH 终端中执行（以下以当前最新版 **`v0.3.3`** 为例）：

```sh
VER="0.3.3"
cd /tmp && \
wget -O "dashplay-go_${VER}-1_arm64.deb" "https://github.com/fxzma/dashplay-go/releases/download/v${VER}/dashplay-go_${VER}-1_arm64.deb" && \
sudo apt update && \
sudo apt install -y "./dashplay-go_${VER}-1_arm64.deb" && \
rm -f "/tmp/dashplay-go_${VER}-1_arm64.deb"
```

---

### 第二步：放入 CarPlay 认证文件（仅全新设备需要；老用户跳过）

> 即使尚未放入这两个文件，DashPlay Go 也**已经正常启动**，`:18080` 控制台与 F50 蓝牙均已就绪（控制台顶部会显示黄色提示「还缺 CarPlay 认证文件」）。放好以下两个文件后，程序会在 **2–5 秒内自动检测到并拉起 CarPlay**，无需重启服务。

目标路径：
- `/opt/dashplay/identity/offline-mfi/certificate.p7b`
- `/opt/dashplay/identity/offline-mfi/identity.pk8`

**方式 A：直接在网页控制台上传（最简单，免 SSH 敲命令）**

打开控制台 `http://<盒子IP>:18080/` → 切换到 **「系统与更新 → CarPlay 认证文件（MFi）」**（若顶部显示黄色提示条，也可直接点 **「立即网页上传认证文件 →」** 一键跳转），同时选中你的 `certificate.p7b` 和 `identity.pk8` 点击 **「上传并校验认证文件」** 即可。系统会在设备本地先完成 ECDSA 签名匹配校验，验证通过后自动以 `600` 权限保存并平滑拉起 CarPlay。

（也可以通过 SSH 手动上传到 `/opt/dashplay/identity/offline-mfi/` 并设 `chmod 600`。）

**方式 B：全新用户按上游做法从公开 DiPlay 发布包自助提取**

> **提示**：该身份为社区共用的实验性 MFi 身份，并非 Apple 官方认证产品，苹果可能随时在系统更新中令其失效；仅限个人实验自用，请勿公开分发、出售或上传至任何公共仓库。

在你的**电脑**上（Windows / macOS / Linux，需有 Python 3）从 [DiPlay 官方 Releases](https://github.com/shihabal3amri/DiPlay/releases) 下载最新 `DiPlay-*.apk`（国内慢可加镜像前缀）并校验 SHA-256 后，解压出 `assets/offline-mfi/certificate.p7b` 与 `assets/offline-mfi/identity.pk8`，再传到盒子 `/opt/dashplay/identity/offline-mfi/`（也可直接让 AI 助手按下方 AI 手册 Step 2.5 自动校验并完成提取与部署）。

放好后可在盒子上校验私钥与证书是否匹配（输出 `IDENTITY_MATCH` 即有效）：

```sh
cd /opt/dashplay/identity/offline-mfi && chmod 600 identity.pk8 certificate.p7b && \
openssl pkey -inform DER -in identity.pk8 -pubout -outform DER -out /tmp/k.pub && \
openssl pkcs7 -inform DER -in certificate.p7b -print_certs | openssl x509 -pubkey -noout | openssl pkey -pubin -outform DER -out /tmp/c.pub && \
cmp -s /tmp/k.pub /tmp/c.pub && echo "IDENTITY_MATCH" ; rm -f /tmp/k.pub /tmp/c.pub
```

---

### 第三步：首次配对 iPhone 并连上车机（5 分钟完成）

1. **打开统一控制台**：
   - 手机或电脑连接盒子的 Wi-Fi（或同局域网），浏览器访问：`http://<盒子IP>:18080/`（中兴 F50 热点默认通常是 `http://100.96.0.1:18080/` 或你的局域网 IP）。
2. **添加你的 iPhone**：
   - 在 **「概览与设备」** 页面点击 **「+ 添加 iPhone」**；
   - 打开 iPhone **「设置 → 蓝牙」** 并**停留在该页面**；
   - 控制台列表出现你的 iPhone 名称后点击 **「发起配对」**；
   - 核对手机弹窗和网页显示的 **6 位配对码一致**后，两边依次确认即可完成配对（首次建立 CarPlay 会话约需 10–30 秒，以后上车自动回连）。
3. **（按需）调整车机与省电策略**：
   - 切换到 **「车机与省电」**：
     - **定时省电**：建议保持默认 **5 分钟**（下车或关闭车机网页 5 分钟后自动断开无线 CarPlay，防止手机在包里发烫掉电）；
     - **特斯拉模式**：默认关闭（不改动原局域网 IP）；**特斯拉车主**可按需开启（注意：开启特斯拉模式后，OpenWrt 路由器的 LAN 地址会切换至 `100.96.0.1/24` 以绕过特斯拉浏览器对普通私网段的限制，切换后设备需重连 Wi-Fi 并改用 `http://100.96.0.1:18080/` 访问）；
     - **导航播报出口**：可选择走 CarPlay 网页声音或走手机原车蓝牙。
4. **（推荐）配置域名与 HTTPS 证书**：
   - 切换到 **「网络与域名」**：
     - 推荐配置 **DuckDNS / DNSPod / dynv6** 免费域名，盒子会自动申请受信任的公网 HTTPS 证书，车机浏览器直接访问零安全警告；
     - 若不配公网域名，也可在页面直接下载本地根证书 `dashplay-ca.crt` 安装到设备。
5. **在车机打开 CarPlay**：
   - 车机连接盒子的 Wi-Fi，在车机浏览器打开控制台「概览与设备」显示的 **HTTPS 地址**（如 `https://你的域名:18443/` 或 `https://100.96.0.1:18443/`）即可开始使用无线 CarPlay！

---

## 自动化安装与验收手册（给 AI Agent 看）

> 本节面向 Claude Code、Cursor、Codex、Antigravity、OpenClaw 等自动化编程/运维 Agent。当用户请你「帮忙安装 / 升级 / 排查 DashPlay Go」时，请严格遵循以下确定性流程与安全红线。

### Hard Constraints（AI 必须严格遵守的红线）

1. **绝不覆盖或删除用户持久化资产**：严禁删除或清空 `/etc/config/dashplay`、`/opt/dashplay/identity/`、`/opt/dashplay/state/`（除非用户明确要求 `--purge` 彻底抹除）。
2. **绝不泄露任何敏感凭据**：严禁在对话输出、日志或工单中打印 Wi-Fi 密码、DDNS Token、WireGuard 私钥、`browser-token` 或 MFi 私钥内容。
3. **MFi 认证文件合规规则**：严禁编造占位文件，严禁上传或公开分发认证文件；全新机缺少认证文件**绝不阻断安装与控制台验收**。若用户没有自己的文件，先向用户一句话说明「这是社区共用的实验性身份，苹果可能随时令其失效，仅供个人自用」，获得用户明确同意后再按 Step 2.5 从 DiPlay 官方 Releases 校验 SHA-256 提取。
4. **绝不擅自改用户的网络配置与系统蓝牙栈**：全新安装默认 `tesla_mode=0`、`shared_lan=0`、`wifi=auto`（仅只读现有 Wi-Fi），**绝不修改 `/etc/config/wireless`、原 LAN IP 或防火墙**，可与哨兵系统等已有服务和平共存。仅在用户确认需要特斯拉模式并已知晓 LAN 地址会变更为 `100.96.0.1/24` 后才可开启 `tesla_mode=1`。**严禁在 F50 上执行 `apk add bluez-daemon`**（与 F50 5.4 内核冲突，DashPlay Go 已内置私有 BlueZ 5.83）。
5. **OpenWrt Dropbear 无 SFTP**：向 OpenWrt 设备传文件时不要依赖 `sftp`，请通过 SSH 标准输入管道传输（例如 `ssh root@<IP> "cat > /tmp/pkg.run" < local.run`）或直接在设备端 `wget`。
6. **安装前必做 SHA-256 校验**：所有从 GitHub 或镜像下载的安装包必须核对官方 `SHA256SUMS.txt` 或对应 `.sha256` 文件后才允许执行安装。

### Step 0：只读环境探测（1 条命令收集全部决策依据）

在目标设备上执行（纯只读，无副作用）：

```sh
echo "ARCH=$(uname -m) KERNEL=$(uname -r)"
[ -f /etc/openwrt_release ] && echo "OS=openwrt" || echo "OS=$(. /etc/os-release 2>/dev/null && echo "${ID:-linux}")"
command -v apk >/dev/null 2>&1 && echo "PKG=apk" || (command -v opkg >/dev/null 2>&1 && echo "PKG=opkg" || (command -v apt-get >/dev/null 2>&1 && echo "PKG=apt" || echo "PKG=unknown"))
[ -d /opt/dashplay ] && echo "EXISTING=1" || echo "EXISTING=0"
[ -s /opt/dashplay/identity/offline-mfi/certificate.p7b ] && [ -s /opt/dashplay/identity/offline-mfi/identity.pk8 ] && echo "MFI=ok" || echo "MFI=missing"
if [ -x /opt/mu300/bin/mu300-bt-init ]; then
  MOD=$(find /lib/modules -name 'sprdbt_tty.ko*' 2>/dev/null | head -n 1)
  [ -n "$MOD" ] && echo "BT=f50_ready_after_install" || echo "BT=f50_missing_sprdbt_tty"
elif [ -d /sys/class/bluetooth/hci0 ]; then
  echo "BT=ready"
else
  echo "BT=missing"
fi
df -m /opt /tmp 2>/dev/null || df -m / /tmp
```

**前置门禁与 AI 常见误判防坑说明（必读）**：
- `ARCH` 必须为 `aarch64`；`/tmp` 与 `/opt`（或根分区）可用空间建议 ≥ `25 MB`；F50 的 `5.4.254` 内核完全受支持。
- **⚠️ 不要把 F50 装前的空蓝牙误判为无硬件**：全新 ZTE F50 在安装并启动 DashPlay Go 之前，`/sys/class/bluetooth/` **本来就是空的**，且系统无 `hciconfig`！只要上面返回 `BT=f50_ready_after_install`（即存在 `mu300-bt-init` 与 `sprdbt_tty.ko`），就代表 F50 蓝牙硬件完好，装完启动后由内置 `board-f50` + `/opt/dashplay-bluez` 自动拉起 `hci0`。
- **⚠️ 不要把全新机 `MFI=missing` 误判为“装了起不来”**：`v0.3.2+` 即使缺 MFi 文件也会照常启动服务、拉起 F50 蓝牙并开放 `:18080` 控制台；随后按 Step 2.5 放好文件，CarPlay 会在 2–5 秒内自动拉起。
- **⚠️ 不要把 `wifi=auto` 误判为“会覆盖现有热点”**：在 OpenWrt 上 `wifi=auto` 是**只读**读取现有 Wi-Fi 参数；全新安装默认 `tesla_mode=0`、`shared_lan=0`，**不会修改用户现有 Wi-Fi、LAN IP 或防火墙**。

### Step 1：按系统自动选包并获取最新 Release

仓库地址：`https://github.com/fxzma/dashplay-go`  
Release API：`https://api.github.com/repos/fxzma/dashplay-go/releases/latest`（提取 `tag_name` 去掉前导 `v` 得到 `VER`）。  
若直连 GitHub 超时，可为下载链接添加镜像前缀（如 `https://gh-proxy.com/`），并始终以 `SHA256SUMS.txt` 验签。

| 探测结果 (`OS` + `PKG`) | 推荐下载资产文件名 | 说明 |
|---|---|---|
| `OS=openwrt` + `PKG=apk` | `dashplay-go-${VER}-f50-arm64.apk` 或 `dashplay-go-${VER}-f50-arm64.run` | F50 已实测；安装 `.apk` 必须加 `--allow-untrusted --no-network` |
| `OS=openwrt` + `PKG=opkg` | `dashplay-go-${VER}-f50-arm64.run` 或 `dashplay-go_${VER}-1_aarch64_generic.ipk` | 旧版 OpenWrt 通用 |
| `OS=debian/ubuntu/armbian` + `PKG=apt` | `dashplay-go_${VER}-1_arm64.deb` | 实验性（未真机测试），须在结果中提醒用户 |

### Step 2：校验并执行非交互安装

```sh
# 1. 下载包与校验文件后先验签
sha256sum -c "<pkg>.sha256"   # 必须返回 OK，否则中止

# 2. 按包类型执行其一：
# [OpenWrt .run]
sh "/tmp/dashplay-go-${VER}-f50-arm64.run"

# [OpenWrt 25.12+ .apk]
apk add --allow-untrusted --no-network "/tmp/dashplay-go-${VER}-f50-arm64.apk"

# [OpenWrt 24.10- .ipk]
opkg install "/tmp/dashplay-go_${VER}-1_aarch64_generic.ipk"

# [Debian / Armbian .deb]
sudo apt-get update && sudo apt-get install -y "/tmp/dashplay-go_${VER}-1_arm64.deb"
```

### Step 2.5：部署 CarPlay 认证文件（仅全新设备 `MFI=missing` 时执行）

- 若用户已有自己的 `identity.pk8` 与 `certificate.p7b`：直接传输至设备 `/opt/dashplay/identity/offline-mfi/`（权限 `600`，严禁覆盖已有有效文件）。
- 若用户没有：先向用户说明*“这是社区共用的实验性 MFi 身份，苹果可能随时令其失效，仅供个人自用”*，征得用户同意后，在**运行 AI 的本机**（Python 3，无需目标设备装 `unzip`）执行下方经 SHA-256 校验的提取脚本：

```python
import hashlib, io, json, os, pathlib, sys, urllib.request, zipfile

os.umask(0o077)
out = pathlib.Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)
def get(url):
    req = urllib.request.Request(url, headers={"User-Agent": "DashPlay-install"})
    with urllib.request.urlopen(req, timeout=120) as r:
        return r.read()

releases = json.loads(get("https://api.github.com/repos/shihabal3amri/DiPlay/releases"))
for rel in sorted(releases, key=lambda x: x.get("published_at") or "", reverse=True):
    if rel.get("draft"):
        continue
    for asset in rel.get("assets", []):
        if not (asset["name"].startswith("DiPlay-") and asset["name"].endswith(".apk")):
            continue
        digest = asset.get("digest") or ""
        if not digest.startswith("sha256:"):
            continue
        data = get(asset["browser_download_url"])
        if "sha256:" + hashlib.sha256(data).hexdigest() != digest:
            raise SystemExit("STOP: APK SHA-256 mismatch")
        with zipfile.ZipFile(io.BytesIO(data)) as z:
            names = ("identity.pk8", "certificate.p7b")
            if not all("assets/offline-mfi/" + n in z.namelist() for n in names):
                continue
            for n in names:
                (out / n).write_bytes(z.read("assets/offline-mfi/" + n))
        print("IDENTITY_READY:", rel["tag_name"])
        raise SystemExit(0)
raise SystemExit("STOP: no matching identity found")
```

再通过 SSH 标准输入管道上传至设备并校验私钥与证书匹配（兼容 Dropbear 无 SFTP）：

```sh
ssh root@<盒子IP> 'umask 077; mkdir -p /opt/dashplay/identity/offline-mfi; chmod 700 /opt/dashplay/identity /opt/dashplay/identity/offline-mfi'
ssh root@<盒子IP> 'umask 077; cat > /opt/dashplay/identity/offline-mfi/identity.pk8' < "$ID_DIR/identity.pk8"
ssh root@<盒子IP> 'umask 077; cat > /opt/dashplay/identity/offline-mfi/certificate.p7b' < "$ID_DIR/certificate.p7b"
ssh root@<盒子IP> 'cd /opt/dashplay/identity/offline-mfi && chmod 600 identity.pk8 certificate.p7b && openssl pkey -inform DER -in identity.pk8 -pubout -outform DER -out /tmp/k.pub && openssl pkcs7 -inform DER -in certificate.p7b -print_certs | openssl x509 -pubkey -noout | openssl pkey -pubin -outform DER -out /tmp/c.pub && cmp -s /tmp/k.pub /tmp/c.pub && echo IDENTITY_MATCH; rm -f /tmp/k.pub /tmp/c.pub'
```

看到 `IDENTITY_MATCH` 后等待约 3–5 秒，DashPlay 会自动检测到认证文件并拉起 `:18443` CarPlay 服务（无需重启）。

### Step 3：安装后自动化验收断言（Pass Criteria）

等待 5 秒后执行以下只读断言，并把摘要结果反馈给用户：

```sh
# 1. 进程校验：应仅见 1 个 Go dashplay 进程，不应残留 java/python supervisor
ps w | grep -E '[d]ashplay|[j]ava'

# 2. 蓝牙拉起校验（安装并启动后 hci0 才应就绪）
[ -d /sys/class/bluetooth/hci0 ] && echo "BT_LIVE=hci0_ready" || echo "BT_LIVE=not_ready"
grep -E 'bluetooth powered|DashPlay services started' /var/run/dashplay/supervisor.log 2>/dev/null | tail -n 4

# 3. 接口探活：控制台必须返回 200 及合法 JSON
curl -sf http://127.0.0.1:18080/api/state | head -c 400; echo ""

# 4. 端口校验：18080 必须监听；当 identityOK=true 时 18443 也应监听
ss -tlunp 2>/dev/null | grep -E '18080|18443' || netstat -tlunp | grep -E '18080|18443'

# 5. 蓝牙稳定性校验（OpenWrt F50）：CP2 assert 必须为 0
grep -c 'CP2 assert' /var/run/dashplay/receiver.log 2>/dev/null || echo "0"
```

**判定标准**：
- `GET http://127.0.0.1:18080/api/state` 返回 HTTP `200` 且 JSON 中 `version` 与 `VER` 一致；
- 进程数为单个 `/opt/dashplay/bin/dashplay` Go 进程，内存 RSS 正常在 6–25 MB 区间；
- `BT_LIVE=hci0_ready` 且 `CP2 assert` 计数为 `0`；
- 若用户暂未放置 MFi 认证文件（`identityOK == false`）：明确告知用户安装已成功、`:18080` 控制台与蓝牙配对均已可用，待放好认证文件后 CarPlay 会自动拉起。

### Step 4：AI 远程排障标准流程（拿到诊断包怎么快速定位）

当用户报告故障时，请按以下顺序定位，避免盲目猜测：
1. 若控制台可访问：引导用户在控制台开启「详细日志录制」复现后关闭，把下载到的 `dashplay-diag-*.tar.gz` 发给你；若控制台不可访问，通过 SSH 执行：
   ```sh
   /opt/dashplay/bin/dashplay diag export /tmp/dashplay-diag.tar.gz
   ```
2. 解压后**先读 `00-summary.txt`**（10 秒确认版本、平台、用户备注、MFi 认证文件、CA/leaf 证书有效期与 SAN、`hci0` 状态及最近 40 条 WARN/ERROR/assert 摘要）；
3. 再根据方向查阅：
   - 配对 / 断连 / 黑屏 / 声音异常 → 查 `03-logs-current/receiver.log`（重点搜 `DEBUG CAPTURE STARTED` 到 `STOPPED` 区间）、`bluetooth.log` 与 `05-telemetry-and-viewer/viewer-snapshot.json`；
   - 热点未起 / 端口冲突 / 403 拒绝访问 / 系统资源 → 查 `01-system-snapshot.txt`（`ss` / `ip` / `iw` / `uci` / `dmesg`）与 `02-config-redacted.json`；
   - 盒子突然重启 / 崩溃 → 查 `04-logs-previous/`（上次开机自动镜像留存日志）。

---

## 详细日志录制与诊断包导出说明（遇到问题怎么反馈）

为了在**平时零性能损耗、零额外闪存写入**的前提下，一旦出现黑屏、断连、配对失败、声音异常或升级故障能迅速定位原因，DashPlay Go 内置了**按需开关式详细日志录制与一键脱敏打包**功能。

### 方式一：在控制台录制并自动下载（推荐，4 步搞定）

1. **找到录制开关**：打开控制台 `http://<盒子IP>:18080/` → 点击顶部 **「系统与更新」** → 下滑至 **「运行日志与问题诊断」** 卡片。
2. **开启「详细日志录制（问题排查）」**：
   - 打开开关后，系统会**无重启热切换**为详细调试级别（`DEBUG`），**不会中断当前正在使用的 CarPlay**；
   - 界面会实时显示 `已录 MM:SS / 剩余 MM:SS`（**最长 30 分钟自动恢复正常模式**，即使忘记关也不会拖慢设备或占满空间）；
   - 如果你切换到「概览与设备」等其他标签页去操作复现，页面顶部栏会一直显示红色 **「● 录制中 MM:SS」** 胶囊，随时点击就能一键跳回录制卡片。
3. **操作复现问题（可选填备注）**：
   - 按平时的方式去复现你遇到的问题（例如配对、上车打开 CarPlay 等）；
   - 可在开关下方的输入框写一句简短说明（例如「连接 2 分钟后黑屏断连」），这段备注会自动写进诊断报告首页。
4. **关闭开关，自动下载完整诊断包**：
   - 问题一复现，立刻把 **「详细日志录制」开关关掉**（无需苦等 30 分钟）；
   - 系统瞬间切回普通日志模式，浏览器会**自动弹出下载** `dashplay-diag-YYYYMMDD-HHMMSS.tar.gz`；
   - **手动兜底保障**：如果手机 Safari 或车机浏览器拦截了自动下载弹窗（或者已到 30 分钟自动停止），页面下方会常驻一个绿色的 **「手动下载完整诊断包 (.tar.gz)」** 按钮，点一下即可直接下载。

### 方式二：无需录制，随时抓当前状态

如果问题刚刚已经发生，不想重新录制，直接点击「运行日志与问题诊断」卡片右上角的 **「下载完整诊断包 (.tar.gz)」** 按钮，同样会立刻打包当前日志、上次开机日志和系统运行快照。

### 方式三：连控制台都打不开时的命令行兜底

通过 SSH 或 OpenWrt「系统 → TTYD 终端」登录后执行：

```sh
/opt/dashplay/bin/dashplay diag export /tmp/dashplay-diag.tar.gz
```

导出完成后把 `/tmp/dashplay-diag.tar.gz` 取回并发送给开发者或附在 GitHub Issue 中即可。

### 诊断包里有什么？安全吗？

诊断包在下载时**实时在内存中流式压缩生成**（不在闪存留临时文件，通常仅 50–150 KB），结构清晰分为 6 个部分：

| 包内文件 / 目录 | 包含内容 | 用于排查的问题 |
|---|---|---|
| `00-summary.txt` | **10 秒体检摘要**：版本、机型、录制时长与用户备注、MFi 文件是否齐全、TLS 证书到期日与域名、蓝牙 `hci0` 状态、最近 40 条告警/错误高亮 | 快速定界 80% 常见问题 |
| `01-system-snapshot.txt` | 系统内核、内存、磁盘、进程、监听端口、路由、Wi-Fi 能力、`rfkill`、OpenWrt 防火墙/无线或 Debian 服务状态、`dmesg` 尾 250 行 | 端口冲突、Wi-Fi/蓝牙驱动、防火墙 403、内存/重启问题 |
| `02-config-redacted.json` | 脱敏后的 DashPlay 配置与运行态状态 JSON | 配置错误、DDNS 状态、配对状态、升级源配置 |
| `03-logs-current/` | 当次运行的主控、CarPlay 服务端、蓝牙、热点、升级日志（含刚才录制的详细 `DEBUG` 区间） | 黑屏、断流、iAP2/蓝牙配对、音画同步问题 |
| `04-logs-previous/` | 上一次开机自动保留的历史日志 | 设备异常重启或崩溃前的现场 |
| `05-telemetry-and-viewer/` | 历史遥测 `diag.jsonl` 与车机浏览器 `User-Agent`/帧率/丢帧快照 | 特定车机浏览器解码兼容性与卡顿分析 |

**严格隐私保护与自动脱敏**：
- **绝不打包** `/opt/dashplay/identity/` 目录下的任何私钥或 MFi 认证文件（仅在摘要里记录「存在/缺失及字节数」）；
- **自动抹除**全部 Wi-Fi 密码、DDNS Token（DuckDNS / DNSPod / dynv6）、WireGuard 私钥、浏览器访问 Token；
- **自动掩码**日志和配置中的完整设备 MAC 地址（仅保留后两段如 `xx:xx:xx:xx:EE:FF` 用于区分设备）。

---

## 常用维护、升级与卸载命令

### 访问入口

- **DashPlay 统一控制台**：`http://<盒子IP>:18080/`
- **OpenWrt 管理后台（F50）**：`http://<盒子IP>/cgi-bin/luci/admin/services/dashplay`（`服务 → DashPlay`）
- **车机 CarPlay 画面**：`https://<你的域名或盒子IP>:18443/`

### OpenWrt（中兴 F50）

```sh
# 启动 / 停止 / 重启服务
/etc/init.d/dashplay start
/etc/init.d/dashplay stop
/etc/init.d/dashplay restart

# 实时查看日志
tail -f /var/run/dashplay/supervisor.log
tail -f /var/run/dashplay/receiver.log
tail -f /var/run/dashplay/bluetooth.log

# 命令行导出脱敏完整诊断包
/opt/dashplay/bin/dashplay diag export /tmp/dashplay-diag.tar.gz

# 卸载（.apk 安装方式，亦可在 LuCI「系统 → 软件包」直接卸载）
apk del dashplay-go

# 卸载（.run 安装方式；保留配置、配对与证书，有原版备份时自动恢复原启动脚本）
sh dashplay-go-0.3.3-f50-arm64.run --uninstall

# 彻底清理全部文件与配置
sh dashplay-go-0.3.3-f50-arm64.run --uninstall --purge
```

### Debian / Armbian（实验性）

```sh
# 查看服务状态与日志
sudo systemctl status dashplay
sudo journalctl -u dashplay -f

# 启动 / 停止 / 重启
sudo systemctl restart dashplay

# 命令行导出脱敏完整诊断包
sudo /opt/dashplay/bin/dashplay diag export /tmp/dashplay-diag.tar.gz

# 卸载（保留配置与认证文件） / 彻底清理
sudo apt remove dashplay-go
sudo apt purge dashplay-go
```

---

## 致谢与更新日志

- **原项目仓库**：[yizhixiaoheigou/DashPlay](https://github.com/yizhixiaoheigou/DashPlay)（作者：**一只小黑狗 / yizhixiaoheigou**）
- **详细更新日志**：请参阅 [CHANGELOG.md](CHANGELOG.md)
