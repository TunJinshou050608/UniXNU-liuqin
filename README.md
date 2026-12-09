# UniXNU-liuqin

Xiaomi Pad 6 Pro（代号 `liuqin`，高通 SM8475 / 骁龙 8+ Gen 1）的 **UniXNU Format 2** 设备移植仓库，目标在真机 EL1 原生运行 **macOS**（对齐上游 `macos-27.3-26C5035r` profile）。

> **当前阶段**：Phase 0 — 仓库初始化与 Format 2 / macOS 迁移差距审计（尚未进入可构建状态）。

## 核心文档

- [Format 2 + macOS 迁移差距审计与分阶段实施方案](docs/migration-gap-audit.md)

## 参考基线与上游资料

| 角色 | 仓库 / 文档 | 用途 |
|---|---|---|
| 上游核心与规范 | [UniXNU/UniXNU](https://github.com/UniXNU/UniXNU)、[迁移指南](https://unixnu.com/porting/migration) | Format 2 规范、构建驱动、组件目录、`macos-27.3-26C5035r` OS profile |
| `liuqin` 真机运行基线 | [QPRS-6/iPadOS18-liuqin](https://github.com/QPRS-6/iPadOS18-liuqin) | 已在 `liuqin` 真机跑通 iPadOS 18.7.10（APFS、NT36532 触控、Adreno 730 Metal/Turnip、PSCI 关机、KTZ8866 i2c1） |
| `liuqin` 固件取证与调试基线 | [1696108518/UniXNU-liuqin](https://github.com/1696108518/UniXNU-liuqin) | Stock UEFI 154 项厂商输入、`uefiplat.cfg` 硬数据、GPT 布局、USB CDC-ACM 调试口补丁 |
| 同 SoC（SM8475）Format 2 参考 | [AGXMX666/UniXNU-pong](https://github.com/AGXMX666/UniXNU-pong) | Nothing Phone (2)（SM8475 + Adreno 730）的 Format 2 配置、`sm8475` SoC seed、QCA6490/AudioReach 参考 |
| 官方 Format 2 模板 | [UniXNU/UniXNU-sheng](https://github.com/UniXNU/UniXNU-sheng) | 小米平板 6S Pro（SM8550）官方 Format 2 结构、`porting.toml` 与多 OS profile 组织方式 |
| 小米平板 macOS 27.3 标杆 | [lenzhang/UniXNU-xiaomipad8pro](https://github.com/lenzhang/UniXNU-xiaomipad8pro) | 小米平板 8 Pro（SM8750）原生 macOS 27.3 配置、Mu-Silicium UEFI 与平板外设集成参考 |
| GPU Metal 前端 | [UniXNU/AdrenoMetal](https://github.com/UniXNU/AdrenoMetal) | 基于 `metal2vulkan` + Turnip 的 Adreno Metal 前端 |
| UEFI 固件框架 | [Project-Silicium/Mu-Silicium](https://github.com/Project-Silicium/Mu-Silicium) | ARM64 自定义 UEFI 固件（`liuqinPkg` 承接 DarwinBoot） |
| `liuqin` 主线 Linux 硬件真值 | [yzddmr6/linux-sm8450-liuqin](https://github.com/yzddmr6/linux-sm8450-liuqin)、[yzddmr6/xiaomipad-6pro-mainline](https://github.com/yzddmr6/xiaomipad-6pro-mainline) | `arch/arm64/boot/dts/qcom/sm8475-xiaomi-liuqin.dts` 与近乎全外设打通的硬件拓扑与驱动真值 |
| 移植工程方法论 | [yzddmr6/android-mainline-port](https://github.com/yzddmr6/android-mainline-port) | 阶段推进、硬件取证、技术债登记、有状态子系统建模与排错规范 |

## 协作与构建边界

- **远程静态编辑与落盘**：代码/DTS/配置改写、跨仓对齐、文档维护与静态语法校验在远程完成，每完成一个小阶段立即提交推送至本仓库。
- **本机构建与真机验证**：XNU 内核、Metal/Turnip 与 UEFI 固件编译依赖 macOS + Xcode / iOS & macOS SDK 及本地私有固件，不放在远程 Linux 沙盒执行；本机编译与刷机日志回传后进入下一轮迭代。
