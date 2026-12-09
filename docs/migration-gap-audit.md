# Xiaomi Pad 6 Pro (`liuqin` / SM8475) — UniXNU Format 2 + macOS 迁移差距审计与分阶段实施方案

> 审计基准日期：2026-12-09
> 目标平台：Xiaomi Pad 6 Pro（`liuqin`，Qualcomm SM8475 / Snapdragon 8+ Gen 1，Adreno 730）
> 目标框架与系统：UniXNU Format 2 + 上游 `macos-27.3-26C5035r` OS profile

---

## 1. 背景与基线定位

小米平板 6 Pro（`liuqin`）在进入 macOS 移植前已具备三块高度互补的现成资产：

1. **真机已跑通的 UniXNU / Darwin 24 基线（[QPRS-6/iPadOS18-liuqin](https://github.com/QPRS-6/iPadOS18-liuqin)，2026-11-17 同步）**
   - 已在 `liuqin` 真机启动 **iPadOS 18.7.10（22H374，Darwin 24.6.0 / XNU 11417.140.69）** 至 SpringBoard 桌面。
   - 已验证：APFS 启动（GPT `hfs` 分区）、NT36532 触控（`pong_touch=3` + `liuqintouchpace=8`）、Adreno 730 Metal/Turnip 渲染（`metal2vulkan` + Mesa 26.2.6 补丁）、PSCI `SYSTEM_OFF` 正常关机，以及 KTZ8866 i2c1 通信、蓝牙/电量/ADSP-GLINK 初步实现。
2. **Stock 固件硬数据与早期调试资产（[1696108518/UniXNU-liuqin](https://github.com/1696108518/UniXNU-liuqin)）**
   - 已从原厂固件抽取 154 个厂商输入与 `uefiplat.cfg` 硬数据（`docs/vendor-inputs.md`）、板级硬件底账（`docs/liuqin-hardware.md`）、GPT LBA 实测布局，以及内核侧 USB CDC-ACM 调试口补丁（`zzz-liuqin-usb-debug.patch`）与主机抓取脚本。
3. **近乎全外设打通的 Mainline Linux 硬件真值（[yzddmr6/linux-sm8450-liuqin](https://github.com/yzddmr6/linux-sm8450-liuqin) & [yzddmr6/xiaomipad-6pro-mainline](https://github.com/yzddmr6/xiaomipad-6pro-mainline)）**
   - `liuqin-6.17` 分支的 `arch/arm64/boot/dts/qcom/sm8475-xiaomi-liuqin.dts` 与 `sm8475.dtsi` 提供了经过真机验证的完整外设拓扑：Novatek NT36532 2880×1800@120Hz 双 DSI + DSC、KTZ8866 背光、NT36532 SPI 触控（CSOT/TM 面板）、Nanosic WN8030 磁吸键盘与触摸板、UFS、QCA6490 Wi-Fi/BT、四扬声器 + 单麦、USB OTG/DP、电量与充电。

因此，本项目的核心工作不是从零解决 SM8475 基础启动，而是**将 `QPRS-6/iPadOS18-liuqin` 的 Darwin 24 / Pong 派生架构规整为标准 UniXNU Format 2，升级接入 `macos-27.3-26C5035r`（`xnu-12377`），并借助 Mainline Linux 真值补齐 macOS 平板形态所需外设**。

---

## 2. 架构差距审计：现有基线 vs. 标准 Format 2 + macOS 27.3

| 维度 | `QPRS-6/iPadOS18-liuqin` 现状 | 标准 Format 2 + `macos-27.3-26C5035r` 目标（参考 `UniXNU` / `UniXNU-sheng` / `UniXNU-xiaomipad8pro`） | 差距与迁移工作量 |
|---|---|---|---|
| **Schema 与目录布局** | `schema_version = 2`，但仓库外层嵌套了 `UniXNU-liuqin/`、`UniXNU-sheng/`、`metal/` 三个目录，组件内联重 | 根目录即标准设备仓（`board.toml`、`feeds.toml`、`porting.toml`、`dts/liuqin.dts`、`configs/`、`package/`、`patches/`、`proprietary-files.txt`、`unixnu.lock`） | **中**：拆平目录结构，去掉内联的 `UniXNU-sheng/` 与重复 `metal/`，通过 `feeds.toml` / 上游组件引用 |
| **OS Profile** | 本地自定义 `os-profiles/ipados-18.7.10-22H374`（`iPad7,11` / `j171ap`） | 上游官方 `profiles/os/macos-27.3-26C5035r`（`Mac17,11` / `k114cap`，`arch = "arm64e"`，`target = "macosx"`，`XNU_TARGET_OS_OSX`） | **高**：切换至官方 macOS profile，补齐 `liuqin_macos_defconfig` 与 macOS 侧内核参数/用户态策略 |
| **XNU / Darwin 版本与构建路径** | `xnu-11417.140.69`（Darwin 24.6.0），自定义 `MACHINE_CONFIGS=PONG`、`archives = []`、自研 `kits/NativePrelink/emit_prelink.py` | `xnu-12377.121.6`（`ac9718fb1af618d5ce8678d0dc6e8a58f252216f`，Darwin 25.5.0 + Darwin 26 syscall/KPI 补丁），标准 `DEVELOPMENT_ARM64_BCM2837` + `kits/XnuPrelink/emit_prelink.py` + 标准 `archives` 列表 | **高（核心难点）**：将 Pong 专用 XNU 补丁拆分并前移到 `xnu-12377` 系列，回归标准 `ArmDTPlatform` / `ArmCpu` / `XnuPrelink` 构建流水线 |
| **共享 SoC 层（SM8475）** | `feeds.toml` 指向 `Chengdong-Yu/UniXNU-pong.git` 的 `migration/format2/soc-seed`（Darwin 24）+ 仓内 `kits/PongPlatform24` | 独立、版本固定的 `sm8475` SoC 源（参考 `UniXNU-sm8550-common` / `UniXNU-sm8750-common`），提供 `soc:dts`、`soc:configs/sm8475.config`、`soc:patches/xnu-12377/series` 与公共控制器支持 | **高**：上游尚无官方 `UniXNU-sm8475-common`，需先在仓内（或独立 SoC 仓）维护适配 `xnu-12377` 的 `sm8475` SoC 层 |
| **UEFI 固件集成** | `board.toml` 未按 `UniXNU-sheng` / `UniXNU-xiaomipad8pro` 声明标准 `[firmware]`（`Mu-Silicium`）与 `[payload]` 构建块 | `[firmware]` 接入 `Mu-Silicium` + `Platforms/Xiaomi/liuqinPkg/liuqin.dsc`（`UNIXNU=1`，含 `UniXNU.efi`、`UniXNUDxe`、`UniXNURamDiskDxe`、`DarwinBoot`）及 `[payload]` ESP 打包 | **中-高**：结合 `Mu-Silicium`、`1696108518/UniXNU-liuqin` 的 `uefiplat.cfg` 与 `UniXNU-xiaomipad8pro` 的 `pianoPkg` 模式补齐 `liuqinPkg` |
| **GPU / Metal 栈** | 仓内 `drivers/PongAdreno`（含 Turnip Darwin 后端）+ `drivers/PongMetal` + `metal/mesa-delta`（Mesa 26.2.6） | 对齐上游 [UniXNU/AdrenoMetal](https://github.com/UniXNU/AdrenoMetal)（`metal2vulkan` + Turnip）与 macOS Metal/WindowServer 合成契约 | **高**：需核对 Adreno 730 用户态/内核态驱动在 `xnu-12377` + `XNU_TARGET_OS_OSX` 下的 ABI 与 `AdrenoMetal` 桥接兼容性 |
| **内存映射（8 GB 机型限制）** | `dts/liuqin.dts` 仅向 XNU ADT 暴露 Bank 4 单段 5 GiB 连续内存（`memory@840000000`，`0x140000000`），其余 bank 标记 `reserved-memory` | macOS 27.3 + WindowServer + Metal/Turnip 对可用内存更敏感，需确认 5 GiB 窗口是否足够启动与运行桌面，并核实 12 GB 机型内存布局差异 | **中**：前期沿用已验证的 5 GiB 安全窗口先跑通首启，后续评估是否需要扩展/支持多内存规格 |
| **Porting Record & CI** | 已有 343 KB 规模的 `porting.toml`（含大量 Pong/iPadOS 18 历史记录） | 按 [unixnu.com/porting/records](https://unixnu.com/porting/records) 规范维护精简、结构化、每个组件有对应 `area` 且通过 `Porting record` CI 校验的 `porting.toml` | **低-中**：按 `liuqin` + macOS 27.3 现状重建/清洗 `porting.toml`，避免像部分社区仓出现组件未归类报错 |

---

## 3. 子系统硬件与驱动就绪矩阵

> 图例：`✅ 已验证` · `🟡 部分/待适配` · `❌ 未打通`

| 子系统 | `liuqin` 硬件器件（Mainline 真值） | Mainline Linux (`yzddmr6`) | `QPRS-6/iPadOS18-liuqin` | macOS 27.3 目标与主要差距 |
|---|---|---|---|---|
| **CPU / 中断 / 时钟 / 关机** | SM8475（1×X2 + 3×A710 + 4×A510），GICv3，19.2 MHz timer，PSCI | ✅ | ✅（含 PSCI `SYSTEM_OFF` 关机） | 迁移至 `xnu-12377` + 标准 `ArmCpu` / `ArmDTPlatform`；首启阶段按 `piano` 经验可先 `cpus=1` 验证再开多核 |
| **串口 / 早期调试** | GOP 帧缓冲控制台 + USB CDC-ACM 调试口 | ✅ | ✅（GOP + `PongBootCapture`） | 保留 GOP verbose 控制台（`-v serial=0 debug=0x14e`），评估是否将 `1696108518` 的 USB CDC-ACM 调试补丁移植到 `xnu-12377` |
| **内置存储（UFS / APFS）** | SM8475 UFS + GPT 分区 | ✅ | ✅（`NativeUfs` + APFS） | 对齐 Format 2 存储组件与 `macos-27.3-26C5035r` 启动卷/Data 卷挂载（确认双系统分区方案与 GPT 保护） |
| **显示（GOP → 原生）** | Novatek NT36532，2880×1800@120Hz，双 DSI + DSC | ✅ | ✅（GOP 帧缓冲 + 双缓冲扫描输出） | 先以 GOP 帧缓冲跑通 macOS 27.3 控制台与桌面，再对接高刷/原生显示时序（参考 `sheng` / `piano`） |
| **背光控制** | Kinetic KTZ8866（i2c1） | ✅ | 🟡（i2c1 通信正常、音量键可调，系统亮度条未打通） | 将 KTZ8866 驱动接入 macOS 背光/Display 服务接口（参考 `BACKLIGHT-AUDIT.zh.md` 与 `sheng` 的 `AppleARMBacklight` 参考实现） |
| **GPU / Metal 加速** | Adreno 730 | ✅（Freedreno / Turnip） | 🟡（Metal 渲染可用，稳定性打磨中） | 将 `PongAdreno` 内核侧与 Turnip 后端迁移到 `xnu-12377` 并对接上游 `UniXNU/AdrenoMetal` |
| **触控** | Novatek NT36532 SPI（CSOT / TM 面板） | ✅ | ✅（`pong_touch=3`，SPI 轮询/节奏控制） | 适配 macOS 指针/HID 输入事件（参考 `UniXNU-sheng` 的 `ShengNovatekTouch` 与 `UniXNU-xiaomipad8pro`） |
| **磁吸键盘与触摸板** | Nanosic WN8030 | ✅ | ❌（仅有一加手写笔逆向笔记，缺 WN8030 驱动） | **macOS 体验关键项**：参照 `linux-sm8450-liuqin` 的 WN8030 I2C/HID 协议与 `UniXNU-xiaomipad8pro` 键盘保护套方案实现 HID 驱动 |
| **Wi-Fi** | QCA6490（PCIe0，gpio80/204，perst/clkreq/wake 94/95/96，ath11k） | ✅ | 🟡（`PongWifi` + SMMU 顺序修补，联网未确认） | 基于 `dts/liuqin.dts` 已对齐的 PCIe0/GPIO 节点与 `UniXNU-pong` SMMU 补丁，推进 `ath11k` 在 macOS 网络栈可用 |
| **蓝牙** | QCA Bluetooth | ✅ | 🟡（`PongBluetooth` + `qbt_transport` 初版） | 在核心桌面与网络稳定后，将蓝牙传输层与 macOS 蓝牙/HID 栈对齐 |
| **音频** | ADSP / AudioReach + 四扬声器 + 单麦 | ✅ | 🟡（代码框架 WIP，发声未确认） | 参照 `UniXNU-pong` AudioReach/ADSP 经验与 Mainline 拓扑/功放配置补齐音频输出 |
| **电池 / 充电 / 按键** | PMIC + ADSP-GLINK 电池 + 电源/音量键 | ✅ | 🟡（按键事件送达，电池/GLINK 初版，`PONG_POWER` 关闭） | 跑通 macOS 电量显示、USB-PD 充电状态与电源键/音量键映射 |
| **USB（OTG / DP）** | SM8475 USB3 + DP Alt Mode | ✅ | 🟡（`PongUsb`） | 优先保证 USB Host（外接键鼠/网卡，便于无触控/无 Wi-Fi 阶段调试），后续再看 DP 外屏 |

---

## 4. 关键技术风险与决策点

1. **`xnu-11417`（Darwin 24）→ `xnu-12377`（macOS 27.3）的补丁跨代成本**
   - `QPRS-6/iPadOS18-liuqin` 的驱动和补丁强绑定于 `MACHINE_CONFIGS=PONG` 和 Darwin 24 KPI。直接整体移植容易陷入多处编译/ABI 冲突。
   - **策略**：严格按“先最小可启动集（Minimal Bootable Slice），再逐子系统叠加”的顺序迁移（完全遵循 `UniXNU-xiaomipad8pro` 的 Slice 1 思路与 `android-mainline-port` 方法论）：先只开 `ArmDTPlatform` + `ArmCpu` + `RamBlock` + GOP 控制台，把 `xnu-12377` / `macos-27.3-26C5035r` 在 `liuqin` 上跑进内核日志，再依次接 UFS/APFS → 输入（USB/触控/磁吸键盘）→ GPU/AdrenoMetal → Wi-Fi/背光/音频/电源。
2. **SM8475 缺少官方独立 `UniXNU-sm8475-common` 仓库**
   - 目前 SM8475 公共定义只存在于 `UniXNU-pong` 的 `migration/format2/soc-seed`。
   - **策略**：初期在本仓库内维护干净的 `soc/sm8475/`（或在确认稳定后拆分为独立 `UniXNU-sm8475-common` 仓库），通过 `feeds.toml` 显式固定来源，不把 SM8475 SoC 逻辑与 `liuqin` 板级逻辑混写在一起。
3. **UEFI 固件（`Mu-Silicium`）是否先复用现成构建还是同步补齐 `liuqinPkg`**
   - 若用户本机已有能引导 `QPRS-6/iPadOS18-liuqin` 的 UEFI 镜像，Phase 1/2 可先复用验证 `xnu-12377` 内核交接；同时并行整理基于 `Mu-Silicium` 的 `liuqinPkg` 配置，最终纳入 `board.toml` 的 `[firmware]` 实现一键复现。
4. **单机内存规格差异（8 GB vs. 12 GB）与 5 GiB 连续 Bank 限制**
   - `QPRS-6/iPadOS18-liuqin` 当前 `dts/liuqin.dts` 针对 8 GB 机型只暴露了 5 GiB 连续 DRAM 窗口。需确认目标真机的内存容量（8 GB / 12 GB）与存储容量（128 / 256 / 512 GB），再固化 `dts/liuqin.dts` 的内存映射与 `board.toml` 的 `dram_size`。

---

## 5. 分阶段实施方案（Phased Roadmap）

> 纪律：远程环境仅负责代码/DTS/配置/补丁编写与静态校验，每阶段结束立即提交推送至 GitHub；每阶段末尾给出明确的**本机 macOS 构建命令与真机验收标准**。

### Phase 0 — 仓库建立与差距审计（当前已完成）
- **产出**：本仓库初始化、`README.md`、`docs/migration-gap-audit.md`。
- **退出条件**：确认目标真机规格（RAM/存储/当前引导方式）及是否先聚焦 `macos-27.3-26C5035r`。

### Phase 1 — Format 2 标准骨架与 `sm8475` SoC 层搭建
- **目标**：搭出符合 UniXNU Format 2 规范的目录结构，让 `unixnu` 构建驱动能够正确解析 `liuqin` + `sm8475` + `macos-27.3-26C5035r` 四层配置。
- **关键文件**：
  - `feeds.toml`、`board.toml`、`porting.toml`、`proprietary-files.txt`、`local.toml.example`
  - `configs/liuqin_macos_defconfig`、`dts/liuqin.dts`（先承接已验证的内存/保留区/UFS/PCIe0 定义）
  - `soc/sm8475/`（从 `UniXNU-pong` `soc-seed` 提炼并适配 `xnu-12377`）
- **本机验证门禁**：在 macOS 主机上运行 `unixnu` 配置解析与 DTS 编译无报错，生成合法 ADT。

### Phase 2 — `xnu-12377` 最小启动闭环（Slice 1：GOP 控制台 + 内存/CPU）
- **目标**：使用上游 `macos-27.3-26C5035r` profile 与标准组件（`ArmDTPlatform`、`ArmCpu`、`RamBlock`、`AppleKeyStoreState`、`SoftwareAES`），不带复杂外设，在真机上用 `fastboot boot` 跑出 macOS 27.3 内核 verbose 日志（`cpus=1` → 8 核）。
- **关键任务**：
  - 将 `QPRS-6/iPadOS18-liuqin` 中与 SM8475 启动直接相关的最小补丁集前移到 `patches/xnu-12377/series`。
  - 整理 `Mu-Silicium` `liuqinPkg` 固件配置（或先对接现成 DarwinBoot UEFI）。
- **本机验证门禁**：本机编出内核与 RAM 启动镜像，真机 GOP 屏幕输出 XNU 启动日志直至尝试挂载根文件系统。

### Phase 3 — 存储（UFS / APFS）与 macOS 27.3 首次进桌面（软件/基础渲染）
- **目标**：移植/接入 SM8475 UFS 驱动与 macOS 27.3 启动卷布局，从平板 UFS 启动进入 macOS 桌面（允许初期走 GOP / 软件合成）并支持正常关机（PSCI `SYSTEM_OFF`）。
- **关键任务**：
  - 对齐 `NativeUfs` / `ShengUfs` 存储路径与 `macos-27.3-26C5035r` 启动闭环。
  - 优先接通 USB Host（外接键鼠调试）与 NT36532 基础触控。
- **本机验证门禁**：真机从 UFS 引导进入 macOS 27.3 登录/桌面界面，外接 USB 键鼠或触控可交互，关机正常掉电。

### Phase 4 — Adreno 730 + `AdrenoMetal` GPU 硬件加速与高刷显示
- **目标**：打通 Adreno 730 在 macOS 27.3 下的 Metal 硬件加速，解决软件渲染卡顿问题。
- **关键任务**：
  - 将 `QPRS-6/iPadOS18-liuqin` 的 Adreno 730 内核驱动与 Turnip Darwin 后端（`tu_darwin_*.cc` + Mesa 26.2.6 delta）适配到 `xnu-12377` 和上游 `UniXNU/AdrenoMetal`。
  - 核对 macOS WindowServer / CoreAnimation 的 Metal 提交与扫描输出路径（参考 `UniXNU-xiaomipad8pro`）。
- **本机验证门禁**：macOS 桌面启用 Metal 硬件加速，Safari / 终端 / WebGL 可流畅渲染。

### Phase 5 — 平板外设全量补齐（借助 Mainline Linux 真值）
按对 macOS 日用体验的优先级依次推进，每项独立分支/PR 提交并更新 `porting.toml`：
1. **Nanosic WN8030 磁吸键盘与触摸板**（对照 `linux-sm8450-liuqin` 驱动与 `UniXNU-xiaomipad8pro` 方案）
2. **KTZ8866 背光条完整接入**（修通系统亮度滑块）
3. **QCA6490 Wi-Fi（ath11k）与蓝牙**
4. **电池电量 / USB-PD 充电状态 / 物理按键完善**
5. **四扬声器音频（ADSP / AudioReach）与外接 DP**

---

## 6. 待确认项与技术债登记（Open Questions）

| 编号 | 待确认项 | 影响阶段 |
|---|---|---|
| OQ-01 | 你的小米平板 6 Pro 真机规格：RAM（8 GB 还是 12 GB）、存储容量（128 / 256 / 512 GB）、屏幕面板厂商（CSOT 还是 TM） | Phase 1 / 2 |
| OQ-02 | 本机编译环境状态：macOS 版本、Xcode 版本、是否已拉取 `UniXNU/UniXNU` 及 `UniversalMac_27.3_26C5035r_Restore.ipsw` | Phase 1 / 2 |
| OQ-03 | 是否已经在真机上跑过 `QPRS-6/iPadOS18-liuqin`（手头是否有现成可用的 `liuqin` UEFI 镜像与分区布局） | Phase 2 / 3 |
| OQ-04 | SM8475 公共 SoC 层先放在本仓库 `soc/sm8475/` 内，还是同步为你另建独立 `UniXNU-sm8475-common` 仓库 | Phase 1 |
