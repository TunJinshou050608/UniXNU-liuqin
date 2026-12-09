# `xnu-12377`（macOS 27.3）净改动缺行清单（Phase 2A 前置审计）

本清单按 `android-mainline-port` 的**内核换代缺行审计法**编写：在动笔写任何 `UniXNU-sm8475-common` 或 `UniXNU-liuqin` 的 `xnu-12377` 补丁前，先将三个真实参照源逐项对齐，标明每类改动属于“上游 OS Profile 已内置 / 需迁入 `UniXNU-sm8475-common` / 需参考 `UniXNU-xiaomipad8pro` / 主动淘汰”，避免搬运垃圾或遗漏关键修复。

## 参照基线（均已在 Linux VM 本地源码核实）

1. **上游 OS Profile**：`UniXNU/profiles/os/macos-27.3-26C5035r/patches/xnu-12377/`（60+ 补丁）
2. **同族 Format 2 SoC 样板**：`UniXNU/UniXNU-sm8550-common/patches/xnu-12377/`（仅 2 个补丁）
3. **同厂原生 macOS 27.3 成熟实现**：`lenzhang/UniXNU-xiaomipad8pro`（`piano` / SM8750，含 `patches/k27/`、`patches/k273/` 及 `NT36532` / `KTZ8866` / `WN8030` 驱动包）
4. **同机旧代基线**：`QPRS-6/iPadOS18-liuqin/UniXNU-liuqin/patches/xnu-ipados18/`（30 个补丁，基于 `xnu-11417` / iPadOS 18.7.10）

---

## 一、上游 `macos-27.3-26C5035r` 已内置（无需重复造轮子）

`UniXNU` 官方 `macos-27.3-26C5035r` Profile 已覆盖以下全部系统级能力，**严禁从 `QPRS-6/iPadOS18-liuqin` 重复搬运**：

- **4K 原生页代码签名与缓存**：`cshash-native4k-lazy.patch`、`cshash-native4k-parallel.patch`、`cshash-native4k-stats.patch`、`macos-disable-ios-cs-enforcement.patch`（直接淘汰 `QPRS-6` 中 7 个 `pong-cs-*` 与 `miniamfi-trustcache` 补丁）。
- **macOS 卷组、APFS 与只读系统卷**：`macos-apfs-boot-shim.patch`、`macos-owner-data-firmlinks.patch`、`macos-read-only-system-volume.patch`、`macos-union-one-volume.patch`、`macos-union-shutdown.patch`（淘汰 `QPRS-6` 中 `pong-apfs-init-state`、`pong-source-storage`）。
- **4K 内存管理与用户态地址空间**：`macos-4k-zone-va-budget.patch`、`macos-user-address-space.patch`、`macos-shared-region-size.patch`、`window-memory-excluded-ranges.patch`、`window-outside-memory-adoption.patch`。
- **Darwin 26 KPI 与系统调用**：`macos-darwin26-kpi.patch`、`macos-droidvm-k27-parity.patch`、`macos-target-kernel.patch`、`macos-machine-config.patch`。
- **显示/背光/GPU 系统视图**：`macos-corebrightness-physical-blcontrol.patch`、`macos-gpu-bundles.patch`、`gpubundle-system-extensions-view.patch`、`gpucache-system-shader-cache-view.patch`。
- **早期文本控制台**：`macos-verbose-text-console.patch`（部分覆盖 `QPRS-6` 的 `pong-fbcon-*` 需求，但需实机核对 framebuffer 线性扫描与 panic 文本输出）。

## 二、需迁入 `UniXNU-sm8475-common`（Phase 2A 核心最小补丁集）

对照 `UniXNU-sm8550-common/patches/xnu-12377/series`（仅 2 个补丁、共 31 行）与 `UniXNU-xiaomipad8pro/patches/k27/`，SM8475 Slice 1 首启只需极小内核补丁集：

| 目标补丁 | 来源参照 | 作用 | 归属层级 | 当前状态 |
|---|---|---|---|---|
| `sm8475-native-smp-secondary.patch` | `UniXNU-sm8550-common/patches/xnu-12377/native-smp-secondary.patch`（15 行，`osfmk/arm64/start.s`）+ `piano` `0054` MPIDR 校验 | 处理高通原生 EL1 从核复位向量与 MPIDR Affinity 映射（需核对 SM8475 1+3+4 核 MPIDR） | `UniXNU-sm8475-common` | 待编写 |
| `sm8475-platform-power.patch` | `UniXNU-sm8550-common/patches/xnu-12377/sheng-platform-power.patch`（16 行，`bsd/kern/bsd_init.c`）+ `piano` `0053`/`0069` | 注册原生 PSCI `SYSTEM_RESET` / `SYSTEM_OFF` 关机重启与平台电源钩子，避免关机 30 秒超时 panic | `UniXNU-sm8475-common` | 待编写 |
| `sm8475-early-debug-pstore.patch`（可选/调试） | `piano` `0055`+`0058`（RAM mailbox 11 副本抗衰减日志）或 `1696108518` USB CDC-ACM 调试口 | 无串口实机首启的生命线：确保崩溃/早期启动日志可回读 | `UniXNU-sm8475-common` | 待评估（Phase 2A 优先确认通道方案） |
| `sm8475-boot-guard.patch`（后续/持久阶段） | `piano` `0056`/`0057`/`0063`（Gunyah 32s 看门狗 + SDAM 重启进 Fastboot） | 无人值守与防变砖回程机制 | `UniXNU-sm8475-common` | 延后至 Phase 2B/3 |

## 三、`QPRS-6/iPadOS18-liuqin` 补丁逐类处置结论

| `QPRS-6` 补丁类别 | 代表文件 | 处置结论 | 理由 |
|---|---|---|---|
| Clang 15 编译修复 | `pong-clang15-*`（4 个）、`pong-mig-reply-size`、`pong-iig-kernel-content` | **主动淘汰** | 仅用于旧 `xnu-11417` + Clang 15；`macos-27.3` 使用现代 Xcode/Clang 与 `xnu-12377` |
| iPadOS 18 代码签名与 AMFI 补丁 | `pong-cs-*`（6 个）、`pong-miniamfi-trustcache`、`zz-pong-main-native4k-cache-io` | **上游已替代** | `macos-27.3-26C5035r` Profile 已内置完整 `cshash-native4k-*` |
| iPadOS 18/Pong 专属运行时与 SpringBoard | `0001-pong-darwin24`、`zzzzzz-pong-runtime-rule-capacity`、`zzzzzzzz-pong-native-pac-keys` | **不直接搬运** | 属于 iPadOS 18 路径；若 SM8475 后续遇到 FPAC / NOJOP 解栈问题，参考 `piano` `0078`/`0093`/`0095` 的 `xnu-12377` 干净实现 |
| 设备级弱符号钩子与调试诊断 | `zzzzzzzzz-liuqin-weak-optional-hooks`、`pong-ufs-diag`、`pong-console-loghook` | **按需拆解** | 不整包搬运；仅在 Phase 2B 实机首启遇到具体卡点时按最小化原则单点引入 |
| 外设驱动（非内核补丁，位于 `drivers/`） | `NativeUfs`、`PongInputNative`（NT36532）、`PongBacklightKtz`（KTZ8866）、`PongAdreno`（Adreno 730）、`PongPower`、`PongWifi`/`PongBluetooth` | **分阶段复用（内核外 kext）** | 属于 Phase 3+ 驱动层；同时高度参考 `UniXNU-xiaomipad8pro/package/` 中已适配 macOS 27.3 的 `NativeUfs`、`NativeGopDisplay`、`PianoTouch (Nt36532)`、`PianoBacklight (Ktz8866)`、`PianoKeyboard (Wn8030)` |

## 四、高价值复用发现（`lenzhang/UniXNU-xiaomipad8pro`）

源码扫描确认小米平板 8 Pro（`piano`）在**原生 macOS 27.3（`26C5035r`）**上已完整跑通且与 Pad 6 Pro（`liuqin`）共享多款核心外设芯片与工程脚本：

- **同家族外设驱动**：`PianoTouch/Nt36532.h`、`PianoBacklight/Ktz8866.h`、`PianoKeyboard/Wn8030Piano.h`、`NativeUfs`、`NativeGopDisplay`、`PianoDwc3`。
- **UEFI 补丁模板**：`firmware/patches/`（`pianoPkg` + `DarwinBoot` + `UniXNULib`），可直接作为 Phase 2A 起草 `Mu-Silicium` `liuqinPkg` 的结构样板（板级内存表与寄存器严格取自 `liuqin` 原厂 `uefiplat.cfg`）。
- **隐私扫描门禁**：`scripts/ci/privacy-scan.py`，后续可引入本仓库 CI/VM 校验，从工具层防止本机序列号/MAC/校准数据误入库。
