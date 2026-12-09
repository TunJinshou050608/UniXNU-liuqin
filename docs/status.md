# 当前状态（单屏页）

- **目标设备**：Xiaomi Pad 6 Pro（`liuqin` / SM8475 / Adreno 730 / 8 GB + 256 GB）
- **目标系统**：原生 macOS 27.3（UniXNU Format 2，`macos-27.3-26C5035r`，`xnu-12377.121.6`）
- **当前阶段**：Phase 2A-4b 已**离线通过**（清理 `dts/liuqin.dts` 53 条 Format 1 冗余重叠保留区、`sm8475.dtsi` 补齐 `ufsphy@1d80000`、`SoftwareAES` 架构核查与 SM8475 UFS 寄存器级跨仓库对齐落盘 `docs/subsystems/memory-and-ufs-audit.md`）；准备进入 **Phase 2A-4c**
- **最新已验证基线**：
  - `UniXNU-sm8475-common`: `8777c7fdb141bd66b671434f17f2f35ae591e636`（含 `native-smp-secondary.patch` + `ufsphy@1d80000`，`dtc` + `unixnu status` 143 patches **离线通过**）
  - `UniXNU-liuqin`: Phase 2A-4b（`offline-check.py` 全套 7 项离线门禁：**离线通过**）
- **详细子系统矩阵**：见根目录 `porting.toml`（单一事实出处，此处不重复）。

## 唯一当前下一步

**Phase 2A-4c（显示/背光 `KTZ8866` + 触控 `NT36532` SPI 寄存器级跨仓库离线对齐）**：对照 `UniXNU-sheng`、`UniXNU-xiaomipad8pro`、`QPRS-6/iPadOS18-liuqin`、`1696108518/UniXNU-liuqin`（`OS3.0.7.0` 面板 XML）与 `android-mainline-port` TDDI 坑单，逐项扣清 `NT36532` SPI (`0x990000`, pins 16–19/21, `swrst-n8-addr`) 与 `KTZ8866` I2C 背光寄存器、面板 CSOT/TM 分支策略及无状态/有状态上下电边界，落盘 `docs/subsystems/display-touch-audit.md`。

## 待实机在手时确认项（不阻塞当前离线工作）

1. **屏幕面板型号（CSOT vs TM）**：按 `docs/hardware-preflight-runbook.md` 第 2 节在实机 HyperOS 下读取 `/proc/cmdline` 确认（`persist.img` 仅含校色 ID `89907d`，无法判定厂商）。
2. **原厂分区与主备 GPT 备份**：按 `docs/hardware-preflight-runbook.md` 第 5 节在任何持久写入前完成双端 SHA-256 校验备份。
3. **HyperOS 3.0.7 原厂运行时设备树与 `fastboot getvar all`**：用于校验 `qcom,msm-id`/`board-id`、ABL `boot.img` header v0/v4 兼容性、8 GB DRAM Bank 边界与 SPI/I2C 外设绑定。
