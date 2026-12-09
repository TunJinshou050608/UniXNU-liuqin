# 小米平板 6 Pro（`liuqin`）实机到手预检、只读采集与全量备份手册

- **适用设备**：Xiaomi Pad 6 Pro（`liuqin` / SM8475 / 8 GB + 256 GB / 原厂 HyperOS `OS3.0.7.0.VMYCNXM`）
- **适用时机**：拿到实机后的**第 0 步**——在执行任何 `fastboot boot`、`fastboot flash` 或分区改动之前完成。
- **网络开销**：**零流量**（全部通过本机 USB 线 + `adb` / `fastboot` 本地执行，不下载任何外部大文件）。
- **核心目标**：
  1. 完成所有安全门禁检查（电量、当前活动槽、解锁状态）。
  2. 只读采齐当前所有“离线无法判定”的本机硬件真值（CSOT vs TM 面板、原厂运行时 FDT、`boot.img` 头版本、I2C/SPI 外设实测绑定、内存分段）。
  3. 在任何写入操作前，完成各 UFS LUN 主备 GPT 与原厂关键分区的双端 SHA-256 校验备份。

---

## 0. 操作前硬性红线（缺一不可）

1. **电量与供电门禁**：实机电量必须 **≥ 40%**；后续做任何写入或显示/背光测试前接**墙充**（不要仅靠笔记本 USB 口供电）。
2. **只读优先，严禁盲读 `/dev/mem`**：本手册阶段 1–3 全部为只读操作；高通平台盲读未上电或已移除的 DPU/MMIO 地址会直接触发 TZ 致命复位，绝不使用 `devmem` / `/dev/mem`。
3. **盘符禁硬编码**：UFS 的 `sda`/`sdb` 盘符跨启动会漂移，所有分区读取一律走 `/dev/block/by-name/<PARTLABEL>` 或 `/sys/class/block/*/uevent` 的 `PARTNAME=`。
4. **严禁手改 A/B 槽位 GPT 属性位**：高通 ABL 同步维护各 LUN 上每对 `_a/_b` 分区的类型 GUID 与启动 LUN；手改属性位会让双槽均无法启动。需要切槽时只能用 `fastboot --set-active=`。
5. **Fastboot 空闲与零填充禁令**：进入 Fastboot 后立即执行命令，不在 Fastboot 界面长时间静置；严禁刷写全零填充的 sparse 镜像。
6. **隐私隔离**：本手册采集的原始备份（`persist.img`、`modemst*`、`fsg`、GPT、未脱敏的 `getvar all` / `cmdline`）**仅存本机离线目录**，严禁提交到公开仓库或直接粘贴含序列号/MAC/IMEI 的原文。

---

## 1. 在 Mac 上创建本次采集工作目录

先在本地非仓库目录建一个隔离目录（例如 `~/liuqin-preflight`），避免误入 git 跟踪：

```bash
export PREFLIGHT_DIR="$HOME/liuqin-preflight/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$PREFLIGHT_DIR/readonly" "$PREFLIGHT_DIR/backup/gpt" "$PREFLIGHT_DIR/backup/partitions"
echo "Working dir: $PREFLIGHT_DIR"
```

---

## 2. 阶段一：HyperOS 在线只读采集（无需 Root 的部分）

平板开机进入 HyperOS，打开 USB 调试并用数据线连 Mac：

```bash
set -o pipefail
adb devices -l | tee "$PREFLIGHT_DIR/readonly/adb-devices.txt"

# 1. 电量门禁确认（必须 >= 40）
adb shell dumpsys battery | grep -E 'level|status|powered|voltage|temperature' | tee "$PREFLIGHT_DIR/readonly/battery.txt"

# 2. 系统指纹、当前槽位与基础属性（仅摘公开无隐私字段）
adb shell 'getprop | grep -E "^\[(ro\.build\.fingerprint|ro\.product\.device|ro\.boot\.slot_suffix|ro\.boot\.hardware|ro\.boot\.flash\.locked|ro\.boot\.verifiedbootstate|ro\.boot\.vbmeta\.|ro\.boot\.dynamic_partitions|ro\.vendor\.build\.fingerprint)\]"' \
  | tee "$PREFLIGHT_DIR/readonly/props-safe.txt"

# 3. 核对面板供应商（CSOT vs TM）——解除 TD-02 的核心证据
adb shell 'cat /proc/cmdline' > "$PREFLIGHT_DIR/readonly/proc-cmdline.raw.txt"
adb shell 'cat /proc/bootconfig 2>/dev/null || true' > "$PREFLIGHT_DIR/readonly/proc-bootconfig.raw.txt"

# 仅筛选显示面板相关字段查看（避免直接打印 serialno）
grep -oE 'msm_drm\.dsi_display[0-9]=[^ ]+|mdss_mdp\.panel=[^ ]+|panel[^ ]*' \
  "$PREFLIGHT_DIR/readonly/proc-cmdline.raw.txt" "$PREFLIGHT_DIR/readonly/proc-bootconfig.raw.txt" \
  | tee "$PREFLIGHT_DIR/readonly/panel-cmdline-extract.txt"
```

**面板判定对照（依据 `OS3.0.7.0.VMYCNXM` 原厂 `uefi.elf`）：**
- 含 `m81_42_02_0b` → **CSOT** 模组（`Panel_M81_42_02_0b_dualdsi_dsc_lcd_video.xml`，1800×2880 双 DSI DSC video mode）
- 含 `m81_36_02_0a` → **另一供应商模组**（`Panel_M81_36_02_0a_dualdsi_dsc_lcd_video.xml`，需按实测结果在 `dts/liuqin.dts` 与 `firmware/liuqinPkg` 中对应分支，禁止盲猜）

---

## 3. 阶段二：Root 环境只读硬件取证（在 HyperOS Root Shell 或临时 Root Recovery 下）

> 如果设备尚未 Root，本阶段与阶段四需在具备 root 权限的环境（如临时 root recovery 或已授权 `adb shell su`）下完成；不要尝试在原厂内核上硬拼最小 RAM 探针取证。

```bash
# 确认 root 可用
adb shell 'su -c id'

# 1. 导出原厂运行时设备树（含 ABL 叠加 dtbo + Gunyah hypervisor 后的最终真值）
adb shell 'su -c "cat /sys/firmware/fdt"' > "$PREFLIGHT_DIR/readonly/stock-runtime.dtb"
ls -lh "$PREFLIGHT_DIR/readonly/stock-runtime.dtb"
shasum -a 256 "$PREFLIGHT_DIR/readonly/stock-runtime.dtb" | tee "$PREFLIGHT_DIR/readonly/stock-runtime.dtb.sha256"

# 2. 导出原厂物理内存分布（用于核对 8 GB 机型 DRAM Bank 与 reserved-memory 边界）
adb shell 'su -c "cat /proc/iomem"' > "$PREFLIGHT_DIR/readonly/proc-iomem.txt"
adb shell 'su -c "cat /proc/meminfo | head -n 10"' > "$PREFLIGHT_DIR/readonly/proc-meminfo.txt"

# 3. 导出原厂设备树根身份（核对 qcom,msm-id / qcom,board-id / xiaomi,miboard-id）
adb shell 'su -c "
for p in compatible model; do
  echo === \$p ===
  tr \"\\0\" \"\\n\" < /sys/firmware/devicetree/base/\$p 2>/dev/null
done
for p in qcom,msm-id qcom,board-id xiaomi,miboard-id; do
  echo === \$p ===
  od -An -tx4 /sys/firmware/devicetree/base/\$p 2>/dev/null
done
"' | tee "$PREFLIGHT_DIR/readonly/dt-root-identity.txt"

# 4. 导出外设总线实测绑定（核对 NT36532 SPI、KTZ8866 I2C、CS35L41、WCD9385、Wn8030）
adb shell 'su -c "
echo === SPI ===
for d in /sys/bus/spi/devices/*; do
  [ -e \"\$d\" ] && echo \"\$d -> modalias=\$(cat \$d/modalias 2>/dev/null) of_node=\$(readlink -f \$d/of_node 2>/dev/null)\"
done
echo === I2C ===
for d in /sys/bus/i2c/devices/*; do
  [ -e \"\$d/name\" ] && echo \"\$d -> name=\$(cat \$d/name 2>/dev/null) modalias=\$(cat \$d/modalias 2>/dev/null)\"
done
echo === BACKLIGHT ===
ls -la /sys/class/backlight/ 2>/dev/null
echo === INPUT ===
cat /proc/bus/input/devices | grep -E \"^(I:|N:|P:|S:)\"
"' > "$PREFLIGHT_DIR/readonly/bus-and-input.txt"

# 5. 记录全部 UFS LUN 几何与 PARTLABEL 映射（禁止仅记 sdX）
adb shell 'su -c "
for blk in /sys/class/block/sd[a-z]; do
  dev=\$(basename \$blk)
  echo \"=== \$dev size_sectors=\$(cat \$blk/size) logical_bs=\$(cat \$blk/queue/logical_block_size) ===\"
  ls -la /dev/block/by-name/ | grep \"/\$dev\" || true
done
"' > "$PREFLIGHT_DIR/readonly/ufs-lun-map.txt"
```

---

## 4. 阶段三：Fastboot 只读取证（核对解锁状态、槽位与 `max-download-size`）

```bash
adb reboot bootloader
# 等待设备进入 Fastboot 后立即执行（避免长时间静置）
fastboot getvar all 2>&1 | tee "$PREFLIGHT_DIR/readonly/fastboot-getvar-all.raw.txt"
```

**重点核对项（记入本地清单，勿把 `serialno` 传到公开仓库）：**
- `unlocked: yes`
- `current-slot: a` 或 `b`（记住当前活动槽，后续只针对明确确认的槽位操作）
- `max-download-size`（用于确认 `fastboot boot` 内存启动上限）
- `partition-size:boot_a` / `boot_b` / `vendor_boot_a` / `vendor_boot_b` / `dtbo_a` / `dtbo_b`
- `slot-retry-count:a` / `slot-successful:a`（记录双槽初始属性）

采集完成后立即重启回 HyperOS（`fastboot reboot`），不要让平板停在 Fastboot。

---

## 5. 阶段四：刷机前全量关键分区与主备 GPT 备份（强制双端校验）

> 任何首次 `fastboot flash` 或分区调整前**必须**先完成本节备份，并在主机与设备两侧分别计算 SHA-256；如果读回字节数为 0 或主机侧 SHA-256 等于空文件哈希 `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855`，一律视为**失败**并重做。

### 5.1 备份全部 UFS LUN 的主备 GPT（从 GPT 头部动态读取备份表位置，不写死偏移）

```bash
# 在设备上动态读取每个 UFS LUN 的逻辑扇区大小与总扇区数，导出前 34 扇区（主 GPT）和末尾 33 扇区（备 GPT）
adb shell 'su -c "
mkdir -p /data/local/tmp/gpt_bak
for blk in /sys/class/block/sd[a-z]; do
  dev=\$(basename \$blk)
  bs=\$(cat \$blk/queue/logical_block_size)
  sectors=\$(cat \$blk/size)
  # 注意：/sys/class/block/*/size 永远以 512B 为单位，需换算为逻辑扇区数
  lba_count=\$(( sectors * 512 / bs ))
  if [ \$lba_count -lt 68 ]; then continue; fi
  tail_skip=\$(( lba_count - 33 ))
  dd if=/dev/block/\$dev of=/data/local/tmp/gpt_bak/\${dev}_primary_gpt.bin bs=\$bs count=34 2>/dev/null
  dd if=/dev/block/\$dev of=/data/local/tmp/gpt_bak/\${dev}_backup_gpt.bin bs=\$bs skip=\$tail_skip count=33 2>/dev/null
  echo \"\$dev bs=\$bs lba_count=\$lba_count\" >> /data/local/tmp/gpt_bak/lun_geometry.txt
done
sha256sum /data/local/tmp/gpt_bak/*.bin > /data/local/tmp/gpt_bak/device_sha256.txt
cat /data/local/tmp/gpt_bak/lun_geometry.txt
"'
adb pull /data/local/tmp/gpt_bak/. "$PREFLIGHT_DIR/backup/gpt/"
(cd "$PREFLIGHT_DIR/backup/gpt" && shasum -a 256 *.bin > host_sha256.txt && diff -u <(awk '{print $1, $2}' device_sha256.txt | sed 's|.*/||' | sort) <(awk '{print $1, $2}' host_sha256.txt | sort))
adb shell 'su -c "rm -rf /data/local/tmp/gpt_bak"'
```

### 5.2 按 `PARTLABEL` 备份原厂关键启动、固件与本机标定分区

以下分区按 `/dev/block/by-name/<name>` 逐个导出并做**设备端 vs 主机端 SHA-256 交叉核验**（注：在线备份属于逐分区状态，不是整盘原子快照）：

- **启动链（A/B 双槽）**：`boot_a`, `boot_b`, `vendor_boot_a`, `vendor_boot_b`, `init_boot_a`, `init_boot_b`（若存在）, `dtbo_a`, `dtbo_b`, `vbmeta_a`, `vbmeta_b`, `vbmeta_system_a`, `vbmeta_system_b`
- **高通引导链（A/B 双槽）**：`abl_a`, `abl_b`, `uefi_a`, `uefi_b`, `xbl_a`, `xbl_b`, `xbl_config_a`, `xbl_config_b`
- **本机唯一标定与基带数据（最高保密级，仅本地加密留存）**：`persist`, `fsg`, `modemst1`, `modemst2`

```bash
PARTITIONS="boot_a boot_b vendor_boot_a vendor_boot_b init_boot_a init_boot_b dtbo_a dtbo_b vbmeta_a vbmeta_b vbmeta_system_a vbmeta_system_b abl_a abl_b uefi_a uefi_b xbl_a xbl_b xbl_config_a xbl_config_b persist fsg modemst1 modemst2"

for p in $PARTITIONS; do
  if ! adb shell "su -c '[ -e /dev/block/by-name/$p ]'" >/dev/null 2>&1; then
    echo "[SKIP] $p not present on this unit"
    continue
  fi
  echo "[BACKUP] $p ..."
  dev_hash=$(adb shell "su -c 'sha256sum /dev/block/by-name/$p'" | awk '{print $1}' | tr -d '\r')
  adb exec-out "su -c 'dd if=/dev/block/by-name/$p bs=1048576 2>/dev/null'" > "$PREFLIGHT_DIR/backup/partitions/${p}.img"
  host_hash=$(shasum -a 256 "$PREFLIGHT_DIR/backup/partitions/${p}.img" | awk '{print $1}')
  if [ -z "$dev_hash" ] || [ "$host_hash" = "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855" ] || [ "$dev_hash" != "$host_hash" ]; then
    echo "[FAIL] $p hash mismatch! dev=$dev_hash host=$host_hash"
    exit 1
  fi
  echo "$host_hash  ${p}.img" >> "$PREFLIGHT_DIR/backup/partitions/SHA256SUMS.txt"
  echo "[OK] $p ($host_hash)"
done
```

---

## 6. 阶段五：单变量验证 HyperOS 3.0.7 ABL `boot.img` 头版本（仅内存启动）

在完成以上全部备份并校验通过后，针对本机唯一无法离线确认的引导格式问题——**`OS3.0.7.0.VMYCNXM` 原厂 ABL 对 `boot.img` header v0 vs v4 的接受度**——按以下顺序做单变量验证：

1. **先读原厂 `boot_a.img` 头部**（只读，不上机）：核对 `header_version`（预期为 `4`）、`header_size`、`page_size`、`os_version`、`cmdline` 与 AVB 尾部属性。
2. **仅用 `fastboot boot` 内存启动**：测试候选 UEFI 包装镜像时**绝不先 `fastboot flash`**；任何内存启动失败长按电源键即可回到原厂 HyperOS。
3. **不把 `fastboot boot` 返回 `OKAY` 当成功**：必须看到屏幕输出（UEFI GOP 控制台）或主机 USB 重新枚举事件才算进入交接。

---

## 7. 脱敏与回传清单（在把任何结果带回开发会话前执行）

回传给开发流程用于更新 `dts/liuqin.dts`、`board.toml` 和 `firmware/liuqinPkg/` 时，**仅提取以下无隐私信息**：

1. `panel-cmdline-extract.txt`（仅面板型号字符串，如 `m81_42_02_0b` 或 `m81_36_02_0a`）
2. `dt-root-identity.txt`（`compatible`、`model`、`qcom,msm-id`、`qcom,board-id`、`xiaomi,miboard-id`）
3. `proc-iomem.txt` 中的 RAM Bank 范围与保留区摘要
4. `bus-and-input.txt` 中的 SPI/I2C 设备地址与节点名
5. `fastboot getvar all` 中剔除 `serialno`、`token`、MAC/IMEI 后的 `current-slot`、`max-download-size`、`partition-size` 字段

若需将脱敏后的文本纳入本仓库，提交前必须先在沙箱/CI 运行：

```bash
python3 scripts/offline-check.py --unixnu-dir ../UniXNU
```

确保 `privacy-scan.py` 输出 `0 hits, 0 refused files`。
