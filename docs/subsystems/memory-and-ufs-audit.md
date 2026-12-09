# Phase 2A-4b 深度审计：内存保留区、`SoftwareAES` 与 SM8475 UFS 存储子系统

- **审计日期**：2026-12-09
- **状态等级**：**离线通过**（源码与寄存器表核对完毕，尚未实机运行）
- **核对依据**：
  - `UniXNU` 上游 Format 2：`scripts/unixnu/devicetree.py`、`docs/zh/porting/ufs.md`、`docs/zh/drivers/sheng-ufs.md`、`docs/zh/drivers/software-aes.md`、`patches/xnu-12377/native-aes-personality.patch`
  - `UniXNU-sheng`（SM8550 官方 macOS 27.3）：`dts/sheng.dts`
  - `UniXNU-xiaomipad8pro`（SM8750 原生 macOS 27.3）：`docs/drivers/ufs.md`、`package/NativeUfs/GccUfs.h`
  - `QPRS-6/iPadOS18-liuqin` & `UniXNU-pong` Format 2（SM8475）：`drivers/NativeUfs/PongUfsTransport.cpp`、`SmmuTakeover.h`、`PongUfsHs.h`、`dts/pong.dts`
  - `1696108518/UniXNU-liuqin`（`OS3.0.7.0.VMYCNXM` 原厂解包）：`docs/liuqin-hardware.md`、`docs/vendor-inputs.md`

---

## 一、`dts/liuqin.dts` 保留内存清理（去尸山代码）

### 审计发现
1. 旧 `dts/liuqin.dts` 继承自 Format 1 `QPRS-6/iPadOS18-liuqin`，在 `reserved-memory` 中塞入了 **54 条节点、74 对互相重叠的物理区间**（含 4 整块 DRAM Bank 节点覆盖了 48 个子区间，且混有 `pong:xbl_ramdump_region`、`pong:adsp_region` 等异机型注释）。
2. 逐行核对上游 `UniXNU/scripts/unixnu/devicetree.py`（L302–L355）：
   - `devicetree.py` **完全不读取** DTS 中的 `/reserved-memory` 节点来构造 XNU 内存排除表。
   - `darwinboot-memory-excluded`（64 槽位）由 **DarwinBoot 在启动期直接从 UEFI `EFI_MEMORY_MAP` 填充**，即权威来源是 `firmware/liuqinPkg/Library/MemoryMapLib/MemoryMapLib.c`（28 个零重叠区间，已由 `scripts/offline-check.py` 强制校验）。
3. 核对官方 Format 2 `UniXNU-sheng/dts/sheng.dts`（L31–L40）：DTS `/reserved-memory` 仅保留唯一规范节点 `splash_region: framebuffer@b8000000`（`label = "cont_splash_region"`, `no-map`）。

### 落地动作
- 清理 `dts/liuqin.dts` 中全部 53 条冗余/重叠的 Format 1 节点，仅保留 `splash_region: framebuffer@b8000000`（`0xb8000000 +0x2b00000`），与 `board.toml` `[bootimg].dtb_node` 和 `UniXNU-sheng` 保持单一事实出处。

---

## 二、`board.toml` 中 `SoftwareAES` 的架构核查

### 审计结论：**保留（非软件降级妥协）**
- 核对 `UniXNU/docs/zh/drivers/software-aes.md` 与 `patches/xnu-12377/native-aes-personality.patch`：
  - macOS 的 `IOCryptoAcceleratorFamily` / APFS / KeyStore 要求存在 `IOAESAccelerator` IOKit 服务（`NativeAES`）。
  - 真 Mac 上该服务由 Apple 私有硬件模块（Apple SEP / AppleS5L89xxAES MMIO 引擎）提供；高通 SM8475 物理上不存在 Apple SEP/AES MMIO，且高通 ICE 引擎与 Apple ABI 无关。
  - `SoftwareAES` 是 UniXNU 上游标准组件，通过 XNU 内核 AES 辅助函数（在 ARMv8 上调用内核 `corecrypto` 实现）向 macOS 暴露合规 `IOAESAccelerator` ABI，**不是**替代高通硬件能力的临时补丁。

---

## 三、SM8475 (`liuqin`) UFS 存储子系统寄存器级跨仓库对齐

### 3.1 硬件参数对照表（严禁跨代混用常量）

| 参数 | `liuqin` / SM8475 (`cape`) | `sheng` / SM8550 | `piano` / SM8750 | `liuqin` 证据来源 |
|---|---|---|---|---|
| Host Controller MMIO | `0x01d84000`, len `0x3000` | `0x01d84000`, len `0x3000` | `0x01d84000`, len `0x3000` (+MCQ `0x1da0000`) | `sm8475.dtsi`、`PongUfsTransport.cpp:137` |
| **UFS PHY MMIO** | **`0x01d80000`, len `0x2000`** (`qcom,ufs-phy-qmp-v4-cape`；注意 SM8450 为 `0x1d87000`) | `0x01d80000`, len `0x2000` | `0x01d80000` (`qcom,sm8750-qmp-ufs-phy`) | `OS3.0.7.0` bootloader DTB、`PongUfsHs.h:394` |
| PHY 子块偏移 (QMP v6) | SERDES `0x000` / PCS `0x400` / TX0 `0x1000` / RX0 `0x1200` / TX1 `0x1800` / RX1 `0x1a00` | QMP v6 | QMP v6 | `liuqin-hardware.md:23`、`PongUfsHs.h:100` |
| GIC 中断 | **SPI 265** (level-high) | SPI 265 | SPI 265 | `dts/liuqin.dts`、`dts/pong.dts` |
| Apps SMMU 基址 | `0x15000000`, len `0x100000` | `0x15000000`, len `0x100000` | `0x15000000`, len `0x100000` | `PongUfsTransport.cpp:159` |
| **SMMU Stream ID** | **`0xe0`** | **`0x60`** | **`0x60`** | `dts/liuqin.dts:118`、`dts/pong.dts:67` |
| **GCC UFS 寄存器页** | **基址 `0x100000` + 偏移 `0x87000` (`0x187000`)** | SM8550 GCC 偏移 | 基址 `0x100000` + 偏移 `0x77000` (`GDSCR 0x77004`) | `PongUfsHs.h:39-56`、`gcc-sm8450.c` |
| 关键 GCC 偏移 | `BCR 0x87000`, `GDSCR 0x87004`, `AXI_CBCR 0x87018`, `AHB_CBCR 0x87020`, `UNIPRO_CBCR 0x87064`, `ICE_CBCR 0x8706c`, `AUX_CBCR 0x870a4`, `AGGRE_AXI 0x870d4`, `CLKREF_EN 0x9c000` | 不同 | 不同（严禁照搬 `0x77000`） | `PongUfsHs.h:39-56` |
| UEFI 原厂 UFS 配置 | `EnableUfsIOC = 1`, `UfsSmmuConfigForOtherBootDev = 1` | 同族 | 同族 | `OS3.0.7.0` `uefiplat.cfg` |

### 3.2 关键硬件陷阱与 Phase 3 驱动设计红线

1. **SMMU VA64 强制开启（ARM IHI 0062D.c §1.6 & §3.7）**：
   - `liuqin` 的 XNU 主内存窗口在 4 GiB 以上（Bank 4 `0x840000000..0x980000000`）。即使 SMMU Context Bank 处于 bypass 模式（`SCTLR.M=0`），若 `CBA2R.VA64=0`，硬件仍会拒绝所有 >32 bit DMA 地址。
   - `SmmuTakeover.h` 必须在暴露 stream `0xe0` 前写入 `CBA2R (0x1800 + 4*bank) = 1` 与 `CBAR (0x1000 + 4*bank) = 0x10000`，并对 `IDR1.NUMCB` 与 DT 所有权边界取交集（SM8475 实测固件可能暴露比 DT 更少的 context bank，如 `NUMCB=75 < 78`）。
2. **拒绝 0.5 MB/s PWM-G1 妥协，要求原生 HS-G4 + 32 槽零拷贝**：
   - SM8475 上原厂 ABL/UEFI 交接时链路可能停留在 PWM-G1（仅 ~0.5 MB/s）；Phase 3 接入 UFS 时，启动先用 `DME_GET` 读取 `PA_TxGear` / `PA_RxGear` / `PA_PWRMODE` 实测链路档位，若未在 HS-G4 x2，必须走 `PongUfsHs.h` 的真实 QMP v6 PHY + GCC 300 MHz + UniPro DME HS-G4 初始化路径，**禁止**凑合跑在 PWM-G1。
   - 传输队列架构采用 Format 2 `ShengUfs` 路线（32 槽并发、写合并独立请求列表页防 64B cacheline 串写、200 µs WFE 混合轮询 + SPI 265 中断、页对齐零拷贝 PRDT 最高 1 MiB/cmd），**禁止**硬编码任何 `kPongUserdataFirst4k` / `kPongUserdataLast4k` 常量——LBA 边界一律从实机 GPT 按 `PARTLABEL` 与 `board.toml` `[userdata]` 解析。
3. **跨仓库补齐动作**：
   - 已在 `UniXNU-sm8475-common/dts/sm8475.dtsi`（提交 `8777c7fd`）补齐 `ufsphy: phy@1d80000`（`qcom,ufs-phy-qmp-v4-cape`），并在 `UniXNU-liuqin/dts/liuqin.dts` 启用 `&ufsphy`。
