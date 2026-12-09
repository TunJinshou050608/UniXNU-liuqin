# 当前状态（单屏页）

- **目标设备**：Xiaomi Pad 6 Pro（`liuqin` / SM8475 / Adreno 730 / 8 GB + 256 GB）
- **目标系统**：原生 macOS 27.3（UniXNU Format 2，`macos-27.3-26C5035r`，`xnu-12377.121.6`）
- **当前阶段**：Phase 2A-1（`dts/liuqin.dts` 0-warning 清理 + SM8475 最小 `xnu-12377` 补丁）已**离线通过**；处于无实机离线工程窗口，准备进入 **Phase 2A-2**
- **最新已验证基线**：
  - `UniXNU-sm8475-common`: `5d6717ea38e002a78bc972f66a41fafd6dc20afa`（含 `patches/xnu-12377/native-smp-secondary.patch`，`dtc` + `unixnu status --json` 143 patches **离线通过**）
  - `UniXNU-liuqin`: Phase 2A-1（`dts/liuqin.dts` `dtc` 0 warning + `unixnu status --json` + `porting-record.py check` 13 areas **离线通过**）
- **详细子系统矩阵**：见根目录 `porting.toml`（单一事实出处，此处不重复）。

## 唯一当前下一步

**Phase 2A-2**：基于 `1696108518/UniXNU-liuqin` 的 `uefiplat.cfg` 与 `UniXNU-xiaomipad8pro` 的 `pianoPkg` 固件补丁结构，起草 `Mu-Silicium` `liuqinPkg` UEFI 骨架与配置，随后落地 `scripts/privacy-scan.py` 及实机到手前的刷机预检清单。

## 待实机在手时确认项（不阻塞当前离线工作）

1. **屏幕面板型号（CSOT vs TM）**：在实机 HyperOS 下读取 `/proc/cmdline` 确认（`persist.img` 仅含校色 ID `89907d`，无法判定厂商）。
2. **原厂分区与 GPT 备份**：首次任何持久写入前完成关键分区与主备 GPT 备份。
3. **HyperOS 3.0.7 原厂运行时设备树与 `fastboot getvar all`**：用于校验 `qcom,msm-id`/`board-id` 与保留内存边界。
