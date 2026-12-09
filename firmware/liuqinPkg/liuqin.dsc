##
#  Copyright (c) 2011 - 2022, ARM Limited. All rights reserved.
#  Copyright (c) 2014, Linaro Limited. All rights reserved.
#  Copyright (c) 2015 - 2020, Intel Corporation. All rights reserved.
#  Copyright (c) 2018, Bingxing Wang. All rights reserved.
#  Copyright (c) Microsoft Corporation.
#
#  SPDX-License-Identifier: BSD-2-Clause-Patent
##

################################################################################
#
# Defines Section - statements that will be processed to create a Makefile.
#
################################################################################
[Defines]
  PLATFORM_NAME                  = liuqin
  PLATFORM_GUID                  = 4E7C1A92-6B83-4D5F-9E21-7A3C8B5D1046
  PLATFORM_VERSION               = 0.1
  DSC_SPECIFICATION              = 0x00010005
  OUTPUT_DIRECTORY               = Build/liuqinPkg
  SUPPORTED_ARCHITECTURES        = AARCH64
  BUILD_TARGETS                  = RELEASE|DEBUG
  SKUID_IDENTIFIER               = DEFAULT
  FLASH_DEFINITION               = liuqinPkg/liuqin.fdf
  USE_CUSTOM_DISPLAY_DRIVER      = 0

  #
  # 0 = Mu drivers only (Slice 1 bring-up, aligned with uefi-sheng SHENG_VENDOR_HW = 0).
  #     ABL's continuous splash at 0xB8000000 keeps scanning out and SimpleFbDxe
  #     publishes a linear 32-bit BGRA GOP for UniXNU and DarwinBoot without
  #     closed-source vendor UEFI blobs.
  # 1 = Reserved for optional stock vendor DXE chain (requires local extracted
  #     Binaries/liuqin inputs; not used in Slice 1).
  #
!ifndef LIUQIN_VENDOR_HW
  DEFINE LIUQIN_VENDOR_HW        = 0
!endif

  #
  # 0 = SM8475 (Snapdragon 8+ Gen 1, Xiaomi Pad 6 Pro)
  # 1 = SM8475 (Overclocked)
  # 2 = SM7475-AB
  #
  SOC_TYPE                       = 0

!include PalimaPkg/PalimaPkg.dsc.inc

!if ($(USE_CUSTOM_DISPLAY_DRIVER) == 1) && ($(LIUQIN_VENDOR_HW) == 0)
  !error The stock DisplayDxe chain needs LIUQIN_VENDOR_HW = 1
!endif

[PcdsFixedAtBuild]
  #
  # DDR Memory
  #
  gArmTokenSpaceGuid.PcdSystemMemoryBase|0x80000000

  #
  # UEFI Stack (matches stock HyperOS OS3.0.7.0.VMYCNXM uefiplat.cfg / SM8475 layout)
  #
  gArmPlatformTokenSpaceGuid.PcdCPUCoresStackBase|0xA760D000
  gArmPlatformTokenSpaceGuid.PcdCPUCorePrimaryStackSize|0x40000

  #
  # SMBIOS
  #
  gSiliciumPkgTokenSpaceGuid.PcdSmbiosSystemManufacturer|"Xiaomi"
  gSiliciumPkgTokenSpaceGuid.PcdSmbiosSystemModel|"Pad 6 Pro"
  gSiliciumPkgTokenSpaceGuid.PcdSmbiosSystemRetailModel|"liuqin"
  gSiliciumPkgTokenSpaceGuid.PcdSmbiosSystemRetailSku|"Pad_6_Pro_liuqin"
  gSiliciumPkgTokenSpaceGuid.PcdSmbiosSystemBoardModel|"liuqin"

  #
  # Simple Frame Buffer (Linear BGRA GOP over ABL splash at 0xB8000000, 0x2B00000 bytes)
  # Active geometry verified from stock OS3.0.7.0.VMYCNXM panel XML
  # (Panel_M81_42_02_0b_dualdsi_dsc_lcd_video.xml) and mainline sm8450-xiaomi-liuqin.dts:
  # HorizontalActive = 1800, VerticalActive = 2880, 32 bpp (a8r8g8b8), stride = 1800 * 4.
  #
  gSiliciumPkgTokenSpaceGuid.PcdFrameBufferWidth|1800
  gSiliciumPkgTokenSpaceGuid.PcdFrameBufferHeight|2880
  gSiliciumPkgTokenSpaceGuid.PcdFrameBufferColorDepth|32
  gSiliciumPkgTokenSpaceGuid.PcdFrameBufferFontScale|2
  gSiliciumPkgTokenSpaceGuid.PcdFrameBufferDelay|0

  #
  # Platform PEI
  #
  gQcomPkgTokenSpaceGuid.PcdPlatformType|"LA"
!if $(LIUQIN_VENDOR_HW) == 0
  # Avoid scanning leftover stock UEFI FD windows when vendor DXE drivers are disabled
  # (same fix proven on uefi-sheng to prevent intermittent post-MMU stalls).
  gQcomPkgTokenSpaceGuid.PcdBuildXblHobs|FALSE
!endif

[LibraryClasses]
  #
  # UniXNU & FDT Libraries
  #
  UniXNULib|UniXNUPkg/Library/UniXNULib/UniXNULib.inf
  FdtLib|MdePkg/Library/BaseFdtLib/BaseFdtLib.inf

  #
  # Memory Libraries
  #
  MemoryMapLib|liuqinPkg/Library/MemoryMapLib/MemoryMapLib.inf

  #
  # QCOM Libraries
  #
  ConfigurationMapLib|liuqinPkg/Library/ConfigurationMapLib/ConfigurationMapLib.inf

[Components]
  UniXNUPkg/Application/UniXNU/UniXNU.inf
  UniXNUPkg/Driver/UniXNUDxe/UniXNUDxe.inf
  UniXNUPkg/Driver/UniXNURamDiskDxe/UniXNURamDiskDxe.inf
  liuqinPkg/Drivers/LiuqinBootMemoryDxe/LiuqinBootMemoryDxe.inf
  DarwinBootPkg/Driver/DarwinBoot.inf
