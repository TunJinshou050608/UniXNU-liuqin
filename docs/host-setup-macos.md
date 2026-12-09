# 本机 macOS 构建准备与 50 GB 磁盘空间控制指南

本指南针对 **MacBook Air M2（16 GB RAM，macOS 27，约 50 GB 可用空间）** 制定，确保在不撑爆本地磁盘的前提下完成 Phase 1–2 的验证与编译。

## 1. 先从本地 `persist.img` 确认屏幕面板厂商（CSOT 还是 TM）

`persist.img` 含本机唯一校准数据与地址，**切勿上传至公开仓库**。在你的 MacBook 终端里只读扫描面板关键词即可（不会修改镜像）：

```sh
strings /path/to/persist.img | grep -iE 'csot|tianma|nt36532|dsi_panel|m81' | head -n 40
```

如果输出里出现 `csot` 或 `tm` / `tianma`，告诉我结果即可更新 `dts/liuqin.dts` 里的 `firmware-name`（不影响 Phase 1–2 启动验证）。

## 2. 50 GB 磁盘预算控制原则

完整拉取 XNU、Apple 开源依赖、Mu-Silicium、Mesa 和整包 IPSW 很容易超过 50 GB。建议严格采用以下策略：

- **浅克隆（Shallow Clone）**：拉取 `UniXNU/UniXNU` 和本仓库时全部使用 `--depth 1`。
- **IPSW 按需远程 Range 读取**：不要盲目把十几 GB 的完整 `.ipsw` 解压落盘；优先使用 `unixnu` 的远程 range fetch 只拉 `KernelCache`、`DeviceTree`、`TrustCache` 等小组件（Phase 3 需要系统卷时再按需挂载或使用外接盘）。
- **固件包提取完立即删除原包**：后续从 HyperOS 3.0.7 fastboot 线刷包抽取 `uefi.elf` / 固件后，立即删除 `.tgz` 压缩包。
- **Phase 1 仅做轻量验证（< 1 GB 磁盘占用）**：先验证 `UniXNU` 构建驱动能否正确解析本仓库的 `feeds.toml` + `board.toml` + `UniXNU-sm8475-common` 并编译 `dts/liuqin.dts`。

## 3. Phase 1 本机最小验证步骤

```sh
mkdir -p ~/unixnu-work && cd ~/unixnu-work
git clone --depth 1 https://github.com/UniXNU/UniXNU.git
git clone --depth 1 https://github.com/TunJinshou050608/UniXNU-liuqin.git

# 检查本机基础工具（dtc / python3 / xcodebuild）
which python3 dtc xcodebuild
```

完成上面两步克隆后，在 `~/unixnu-work/UniXNU` 目录下运行一次 `UniXNU` 对 `../UniXNU-liuqin` 的配置检查或 DTS 编译测试，把终端输出贴回来，我们就能立刻进入 Phase 2（补齐 `Mu-Silicium` `liuqinPkg` 与 `xnu-12377` Slice 1 最小补丁集）。
