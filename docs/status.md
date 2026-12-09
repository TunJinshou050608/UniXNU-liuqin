# 当前状态（单屏页）

- **目标设备**：Xiaomi Pad 6 Pro（`liuqin` / SM8475 / Adreno 730 / 8 GB + 256 GB）
- **目标系统**：原生 macOS 27.3（UniXNU Format 2，`macos-27.3-26C5035r`，`xnu-12377.121.6`）
- **当前阶段**：Phase 2A-2（`Mu-Silicium` `liuqinPkg` UEFI 骨架 + `board.toml` 对齐 `UniXNU-sheng` macOS 27.3）与 Phase 2A-3（`privacy-scan.py` + `offline-check.py` 7 项离线门禁）均已**离线通过**；准备进入 **Phase 2A-4**
- **最新已验证基线**：
  - `UniXNU-sm8475-common`: `5d6717ea38e002a78bc972f66a41fafd6dc20afa`（含 `patches/xnu-12377/native-smp-secondary.patch`，`dtc` + `unixnu status` 143 patches **离线通过**）
  - `UniXNU-liuqin`: Phase 2A-2 + 2A-3（`offline-check.py` 全套 7 项离线门禁：**离线通过**）
- **详细子系统矩阵**：见根目录 `porting.toml`（单一事实出处，此处不重复）。

## 唯一当前下一步

**Phase 2A-4**：编写 Day-4 实机到手预检与备份操作手册（`docs/hardware-preflight-runbook.md`），覆盖只读硬件采集（`/proc/cmdline` 判 CSOT/TM 面板、`fastboot getvar all`、原厂运行时 DT、ABL `boot.img` header v0/v4 验证）与刷机前主备 GPT / 关键分区备份与 ≥40% 电量安全门禁。

## 待实机在手时确认项（不阻塞当前离线工作）

1. **屏幕面板型号（CSOT vs TM）**：在实机 HyperOS 下读取 `/proc/cmdline` 确认（`persist.img` 仅含校色 ID `89907d`，无法判定厂商）。
2. **原厂分区与 GPT 备份**：首次任何持久写入前完成关键分区与主备 GPT 备份。
3. **HyperOS 3.0.7 原厂运行时设备树与 `fastboot getvar all`**：用于校验 `qcom,msm-id`/`board-id`、ABL `boot.img` header v0/v4 兼容性与保留内存边界。
