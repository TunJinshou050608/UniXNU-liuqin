# 当前状态（单屏页）

- **目标设备**：Xiaomi Pad 6 Pro（`liuqin` / SM8475 / Adreno 730 / 8 GB + 256 GB）
- **目标系统**：原生 macOS 27.3（UniXNU Format 2，`macos-27.3-26C5035r`，`xnu-12377.121.6`）
- **当前阶段**：Phase 2A-4a 已完成（`docs/hardware-preflight-runbook.md` 实机只读采集与全量备份手册 + `AGENTS.md` 代码质量/零补丁替代硬件/禁尸山代码红线固化）；准备进入 **Phase 2A-4b**
- **最新已验证基线**：
  - `UniXNU-sm8475-common`: `5d6717ea38e002a78bc972f66a41fafd6dc20afa`（含 `patches/xnu-12377/native-smp-secondary.patch`，`dtc` + `unixnu status` 143 patches **离线通过**）
  - `UniXNU-liuqin`: `62e5ae7a79f2af1dcec646e549109038c46ce92c` + Phase 2A-4a（`offline-check.py` 全套 7 项离线门禁：**离线通过**）
- **详细子系统矩阵**：见根目录 `porting.toml`（单一事实出处，此处不重复）。

## 唯一当前下一步

**Phase 2A-4b（逐子系统扣细节离线对齐，每次聚焦一个子系统）**：先做 **第 1 个子系统审计——`dts/liuqin.dts` 与 `MemoryMapLib.c` 内存保留区 + UFS 存储驱动（`qcom,ufs-phy-qmp-v4-cape` / `0x1d80000`）**，逐行交叉核对 `UniXNU-sheng`、`UniXNU-xiaomipad8pro`、`QPRS-6/iPadOS18-liuqin` 与 `OS3.0.7.0.VMYCNXM` 原厂参数，清除一切来源不明的残留项与非硬件原生回退。

## 待实机在手时确认项（不阻塞当前离线工作）

1. **屏幕面板型号（CSOT vs TM）**：按 `docs/hardware-preflight-runbook.md` 第 2 节在实机 HyperOS 下读取 `/proc/cmdline` 确认（`persist.img` 仅含校色 ID `89907d`，无法判定厂商）。
2. **原厂分区与主备 GPT 备份**：按 `docs/hardware-preflight-runbook.md` 第 5 节在任何持久写入前完成双端 SHA-256 校验备份。
3. **HyperOS 3.0.7 原厂运行时设备树与 `fastboot getvar all`**：用于校验 `qcom,msm-id`/`board-id`、ABL `boot.img` header v0/v4 兼容性、8 GB DRAM Bank 边界与 SPI/I2C 外设绑定。
