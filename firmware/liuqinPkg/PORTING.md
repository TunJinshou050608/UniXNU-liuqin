# `liuqinPkg` UEFI Platform Overlay (`Mu-Silicium` + UniXNU Format 2)

Target: **Xiaomi Pad 6 Pro** (`liuqin`, Qualcomm **SM8475** / Snapdragon 8+ Gen 1, 8 GB RAM / 256 GB UFS, stock baseline HyperOS `OS3.0.7.0.VMYCNXM`).

## Architecture & Reference Alignment

This platform package is designed to drop/symlink into a clean `Project-Silicium/Mu-Silicium` checkout at `Platforms/Xiaomi/liuqinPkg` and build via UniXNU Format 2 (`./unixnu build firmware --uefi <mu-silicium-dir>`).

It aligns three verified reference baselines:

1. **SoC Base (`PalimaPkg`, SM8475)**: Uses `!include PalimaPkg/PalimaPkg.dsc.inc` (`SOC_TYPE = 0`) matching `Chengdong-Yu/uefi-pong` (SM8475).
2. **UniXNU Format 2 Integration (`uefi-sheng`)**:
   - Defaults to `LIUQIN_VENDOR_HW = 0` (Mu drivers only, no closed-source vendor UEFI blobs).
   - Sets `gQcomPkgTokenSpaceGuid.PcdBuildXblHobs|FALSE` when `LIUQIN_VENDOR_HW = 0` to prevent post-MMU stalls from scanning leftover stock FD windows.
   - Uses `UniXNURamDiskDxe`, `DiskIoDxe`, `PartitionDxe`, `Fat`, `DarwinBoot`, and `LiuqinBootMemoryDxe` (adapted from `ShengBootMemoryDxe`) to expose the boot-image payload and expand GCD system memory safely below 4 GiB.
   - Applies `Resources/MuPatches/Gic-Spurious.patch` (declared in `board.toml [firmware].patches`) to mask unregistered interrupts.
3. **Stock `liuqin` HyperOS 3.0.7 Inputs (`1696108518/UniXNU-liuqin` + `QPRS-6/iPadOS18-liuqin`)**:
   - `MemoryMapLib.c`: Reconciles stock `OS3.0.7.0.VMYCNXM` `uefiplat.cfg` with `dts/liuqin.dts` (`UEFI FD 0xA7000000..0xA7400000`, `Display Reserved 0xB8000000 +0x2B00000`, `DXE Heap 0xF8000000 +0x7C00000`, `HYP Reserved 0x830000000 +0x10000000`), keeping `PIL Reserved` (`0x85200000 +0x1C200000`) non-overlapping with `Display Demura` (`0xA1400000 +0x02B00000`) so EDK2 GCD accepts every descriptor.
   - `ConfigurationMapLib.c`: Matches stock `uefiplat.cfg` (`SecPagePoolCount = 0x800`, `SharedIMEMBaseAddr = 0x146AA000`, `NumCpus = 8`, `UefiMemUseThreshold = 0x1900`, `EnableUfsIOC = 1`, `UfsSmmuConfigForOtherBootDev = 1`).
   - **Linear GOP Handoff (`SimpleFbDxe`)**: Publishes a linear 32-bit BGRA GOP (`1800x2880`) over ABL's continuous splash (`0xB8000000`). Do **not** swap in Blt-only `ScaledFbDxe` (DarwinBoot rejects Blt-only GOP with `EFI_UNSUPPORTED`, verified on `UniXNU-xiaomipad8pro` patch `0002`).

## Status & Pending Real-Hardware Checks

- **Current verification status**: **静态骨架完成（离线）** — not yet compiled with EDK2/CLANGPDB or booted on real hardware.
- **Pending when tablet is in hand**:
  1. Confirm ABL continuous splash stride (`1800 * 4`) and whether `boot.img` header v0 vs v4 is required on HyperOS 3.0.7 ABL.
  2. Verify `UniXNU` boot menu visibility on `SimpleFbDxe` and confirm `LiuqinBootMemoryDxe` added memory range in UEFI log.
  3. Capture stock runtime DT and `/proc/cmdline` (panel vendor CSOT vs TM).
