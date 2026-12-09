# 技术债、已放弃路线与硬件坑单

本文件为 `UniXNU-liuqin` 唯一的技术债与避坑总账。所有临时过渡方案必须在此登记退出条件；被否定的路线必须记录失败前提，防止跨会话重复踩坑。

## 一、统一技术债表

| ID | 模块 | 现状与临时方案 | 风险/代价 | 退出条件 | 状态 |
|---|---|---|---|---|---|
| TD-01 | `dts/liuqin.dts` | 继承自 `QPRS-6/iPadOS18-liuqin` 的 `reserved-memory` 存在 8 处 `unique_unit_address` `dtc` 编译告警 | 叠加/转换 ADT 时可能产生歧义或静默覆盖 | 核对并去重地址冲突，实现 `dtc` 0 warning | 已关闭（Phase 2A-1，8 处严格子集重叠已去重，`dtc` 0 warning） |
| TD-02 | 面板识别 | 设备不在手，CSOT vs TM 面板供应商未知 | 影响原生显示初始化命令与触控方向默认值 | 实机读取 `/proc/cmdline` 确认并按原厂标识分支 | 待实机 |
| TD-03 | 显示路线 | Slice 1 计划先借用 `Mu-Silicium` UEFI GOP 线性帧缓冲点亮 | 无真熄屏、无亮度联动、无休眠前提，且不能在 GOP 上堆产品修补 | 仅用于首启与系统跑通；原生显示/背光路线独立并行推进 | 计划中 |
| TD-04 | CI 自动化 | `.github/workflows/ci.yml` 因 MCP Token 缺 `workflow` 权限暂存于 `docs/ci-workflow-template.yml` | 推送后不会自动触发 GitHub Actions | 每次 push 前在 Linux VM 手动跑全套离线校验，或后续通过 Web UI 启用 workflow | 挂起（低优） |
| TD-05 | 内存窗口 | 当前 `board.toml` 暂按 `QPRS-6` 配置 5 GiB 连续 Bank 4（`0x140000000`） | 未利用 8 GB 全部物理内存 | 首启稳定后参考 `UniXNU-xiaomipad8pro` 的 Extra RAM 方案评估扩展 | 计划中 |

## 二、已放弃路线记录

| 日期 | 路线 | 放弃原因与失败前提 | 重新考虑所需证据 |
|---|---|---|---|
| 2026-12-08 | 从 `persist.img` 提取面板供应商（CSOT/TM） | 本地 `debugfs` 检查确认 `screenColorCal_panelInfo.txt` 仅含 `89907d`，无供应商字符串 | 除非找到 `89907d` 与面板厂商的官方映射表，否则直接等实机 `/proc/cmdline` |
| 2026-12-08 | 基于 `QPRS-6/iPadOS18-liuqin`（`xnu-11417` / iPadOS 18）直接魔改 | 旧 Format 1 形态且为 iPadOS 18 用户态，偏离原生 macOS 27.3（Format 2 / `xnu-12377`）目标；仅抽离 SM8475/`liuqin` 硬件事实与驱动参考 | 不重新考虑 |
| 2026-12-08 | 在 2 核 8G Linux VM 直接编译 XNU/Xcode 产物 | 架构与磁盘（20 GB）均不满足 macOS/Xcode 编译要求；VM 仅做 OS 无关验证与源码工程 | 除非更换具备 macOS 工具链的持久化构建机 |

## 三、Pad 6 Pro (`liuqin` / SM8475) 高危硬件避坑清单

摘录并转化自 `yzddmr6/android-mainline-port` 经验库，进入对应子系统前必须复核：

1. **NT36532 TDDI（显示触控一体）**：
   - 面板复位会清空 RAM 中的触控固件，熄屏再亮屏必须重新下载固件。
   - 禁止在面板 enable 回调中同步等待触控首帧（会阻塞显示提交并引发刷新率切换后触控死亡）。
   - “收到第一帧”不等于“固件可接收模式命令”，必须按固件复位状态机判断就绪。
   - 同供应商不同批次模组的触控方向都可能相反，禁止按厂商名猜方向，必须实测原始对角滑动坐标。
2. **UEFI (`Mu-Silicium`) 交接边界**：
   - UEFI 退出时的显示、SMMU、时钟状态与原厂 ABL 不同，ABL 下成立的假设切到 UEFI 后必须重验。
   - UEFI 不会交出 EL2，高通 Gunyah hypervisor 仍常驻。
   - `/chosen/bootargs` 受 ABL/DarwinBoot 长度上限约束（如 1023 字节），超长会被静默截断，打包期必须校验长度。
3. **PMIC / SPMI / 供电**：
   - 严禁修改 PMIC RTC 原始计数（会破坏 HyperOS 时间偏移）。
   - SPMI 写寄存器必须带外设基址（`base + offset`），否则写入他核 EE 会被仲裁拒绝甚至触发充电块看门狗断电。
   - 电压 `min = max` 不在 PMIC 步进上会导致整颗 PMIC 注册失败。
4. **Adreno 730 / GPU**：
   - Adreno 7xx GMEM 基址与 GMU 资源投票问题极易引发花屏或超时；先确认显示总线与电源域投票正常，再查 GPU 本体。
   - 避免使用非标准编译优化参数（如偏离上游的 `-O3`）以防着色器编译器误编译。
