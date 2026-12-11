# 全过程时间线（2026-11-08 → 2026-12-11）

> 本文补 README 缺的「过程」：每个卡点的**现象 → 取证手段 → 结论 → 配置变更**，
> 以及走过的弯路。README 记录最终状态，本文记录它怎么来的。
> 事实分级：**✅ 实机验证** ｜ **⚠️ 推断/未复验** ｜ **❌ 已证伪，勿再试**

---

## 0. 一页总览

| 阶段 | 时间 | 目标 | 卡点 | 结论 | 状态 |
|---|---|---|---|---|---|
| 1 | 11-08 ~ 11-09 | 越过引导层 | `EXITBS:START` 挂起 | Booter Quirks 7 项 + Cpuid1Data 纠正 | ✅ |
| 2 | 11-09 ~ 11-13 | 进安装器 | Apple 禁止符号 | SMBIOS 换到目标系统白名单机型 | ✅ |
| 3 | 11-15 ~ 12-05 | 内屏点亮 | 进度条卡一半（CoreAnalyticsHub → cpus → IOResources 死循环） | WEX 版本与载荷配对 + eDP 参数 | ✅ |
| 4 | 12-05 ~ 12-06 | 系统落地 | 启动后 67 秒有序关机 | 配置型假设全部排除 → 转取证 | ✅ 已越过 |
| 5 | 12-06 | 修触摸板/关机/声卡/电池 | VoodooI2C 不认 TGL-LP、`_PTS` 补丁打错对象 | 换 master 构建 + opcode 精确补丁 + 动态 PMCSR | ✅ |
| 6 | 12-06 晚 | 一并修 FACP S0ix | 苹果标 → 黑屏 → 重启 | **ACPI Add 加载 FACP = 双表崩溃** | ❌ 方案作废 |
| 7 | 12-07 00~03 | 保住修复进展 | 进度条卡一半（重做 SSDT 后） | DSDT 逐字节复原 + ESP 写入受 Windows 保护 | ✅ |
| 8 | 12-08 ~ 12-11 | 稳定运行 | GPU hang 风暴、有线网卡、关机不下电 | 载荷配对、GLAN 双层屏蔽、AMT 缺陷定论 | ✅ |

---

## 1. 越过引导层（11-08 ~ 11-09）

### 现象
卡在 `AAPL: #[EB|LOG:EXITBS:START]` 之后，无任何后续输出。同一套 EFI 换机型/换 quirks 表现不同，说明是固件交接阶段问题，不是驱动问题。

### 取证与结论
- **Booter Quirks 二分法**（一次只动一项，记录是否越过）得出 7 项必须全开：
  `AvoidRuntimeDefrag` + `DevirtualiseMmio` + `EnableSafeModeSlide` + `ProtectUefiServices` +
  `ProvideCustomSlide` + `RebuildAppleMemoryMap` + `SyncRuntimePermissions`。
  ✅ 实机验证；后续所有版本沿用，未再改动。
- **`Cpuid1Data` 写错**：早期填的是非标准 `A0 6E 07 00`，导致内核早期初始化异常。
  改为 Ice Lake 标准 **`E5 06 07 00`** 后越过。
  ✅ 当时验证通过（最终配置以 `EFI/OC/config.plist` 为准）。
- `PCI (build...)` 卡死：满屏 OEM `AE_NOT_FOUND` 属噪音，真因是 2021 年前后的旧 kext/quirk 组合。
  **精简到 4 个 kext + 6 个 quirk** 后跨过。✅

> 教训：`EXITBS` 之后无输出 ≠ 内核崩了。先确认「控制权是否已交给内核」，
> 再判断是引导层还是内核层，能省掉大量盲改。

---

## 2. 进安装器：Apple 禁止符号（11-09 ~ 11-13）

- 现象：OC 正常、kext 正常，但内核拒绝启动，显示禁止符号。
- 根因：SMBIOS 机型不在目标系统的 `PlatformSupport.plist` 白名单内（当时试 Tahoe 26，
  `MacBookPro16,3` 不在名单）。
- 处置：换成白名单内机型；后续 Sequoia 路线定版 **MacBookPro15,4**
  （Coffee Lake，CPU 拓扑与 i5-1145G7 匹配度好）。
- ⚠️ README 明确「别换 16,2 Ice Lake，实测引入额外显卡/电源问题」——这是后期回归实验的结论。

---

## 3. 内屏点亮：进度条卡一半（11-15 ~ 12-05）

这是本项目耗时最长的一段，**30+ 变体、200+ 次开机**主要消耗在这里。

### 现象演进（同一台机器，仅改日志参数就会改变卡点位置）

```
CoreAnalyticsHub start completed ──io=0xff──▶ cpus ──▶ PCI (build...)
        ──io=0xff + WEX/AMFIPass──▶ IOResources: family specific matching fails（刷屏）
        ──▶ config: terminating
```

| 参数组合 | 最后一行 | 判读 |
|---|---|---|
| 无 `-v` | 进度条约一半停住 | 用户日常现象 |
| `-v debug=0x100 msgbuf=1048576` | `CoreAnalyticsHub start completed` 后静默 | IOKit 服务注册早期 |
| `debug=0x12a io=0x40` | 退回 `cpus` / `pci (build...)` | 日志量不足 |
| `debug=0x12a io=0xff` + WEX + AMFIPass | 过 CoreAnalyticsHub、过 cpus，`IOAccelerator`/`IOFB` 全部 start 成功 | **推进最远** |

**关键认知**：`io=0xff` 的 IOKit 全量输出本身是时序变量，不只是「看更多信息」。
所以「加了某参数就好了」不能直接归因到那个参数。

### 走过的弯路（❌ 勿再试）
- **以为 Recovery/安装器必须有显卡加速**：OC 无法向 System KC 注入显卡栈，
  但**安装器无加速也能显示界面**（上游 README 与官方 issue 均证实）。
  这条错误推论曾导致「必须外部铺盘」的错误结论，浪费了大量时间。
- **直接 `dd` 提取 `SharedSupport.dmg`**：内部 70 个 RAW chunk 无一满足 `out_off == comp_off`，
  ZERO chunk 会被跳过，必须按 blkx 逐段重建。❌
- **ESXi 跳板路线**（R720 / Monterey 12.7.6 / VMDK 写回）：介质、unlocker、写回脚本都做完了，
  但直装路线先跑通，**该路线整体未采用**，仅作历史备查。❌

### 最终解法
内屏点亮依赖三件事同时成立（缺一即卡半或黑屏）：
1. **WhateverXe 内核 kext 与用户态 Graphics 载荷版本配对**（详见 §8 与 README 对应章节）；
2. `-wex-tgl-edp-keep` 保持 TGL eDP 连接，避免背光初始化时内屏被断开；
3. `-allow3d -disablegfxfirmware`（TGL 必需）。✅

---

## 4. 系统落地：启动后 67 秒有序关机（12-06）

### 现象定性（已实锤）
清晰照片读出的日志：

```
locationd[601] ... exited due to exit(0)
(pid/601 locationd) <Notice>: shuting down
RootDomainUserClient::terminatePhase1(00000004)
systemkeychain[901] exited due to exit(0), ran for 70693ms
```

`systemkeychain` 运行时长 67422 / 67009 / 67250 / 70693 ms —— **高度一致的定时器**。
`exit(0)` = 正常退出，`terminatePhase1` = 系统主动有序关机。
⇒ **不是 panic，是「有东西在启动后约 60–70 秒主动发起 shutdown」**。

### 已实测排除（❌ 勿再重试）
外设触发、NVRAM 污染、安装器卷写坏、config/kext 注入差异、热区跳闸、EC 残电……
**配置层可查的 14 项假设全部排除**。此时的正确动作是**停止盲改配置**，转取证。
✅ 这条「假设穷尽就停手」的判断，避免了后续更大规模的时间浪费。

---

## 5. 触摸板 / 关机 / SMBIOS 三连修（12-06）

### ① 触摸板：真凶是 kext 不认 TGL-LP 的 PCI ID
- 盘上 **VoodooI2C 2.9.1 正式版** 的 PCI 匹配只有 `0x06e8` / `0x02e8` / `0x34e8`（CML/ICL），
  本机 I2C 控制器实测 **`8086:A0E8`（TGL-LP）**——**根本没这个 ID，启用也白搭**。
- 解法：换 **master CI 构建**（commit `1b660b65`），新增
  `VoodooI2CPCITigerLakeLPController=0xa0e8` + `VoodooGPIOTigerLakeLP=INT34C5/INTC1055`。
- ✅ 实机验证：触摸板走 GPIO 中断、顺滑；`-vi2c-force-polling` 必须移除（否则钉死 8ms 轮询）。
- ❌ 更大的弯路在后面才被发现：**早期所有触摸板补丁都打在 I2C0/TPD0（空总线，物理无设备）**，
  nub 能建但 `VoodooI2CHIDDevice` 恒为 0。真设备是 **I2C3 的 EPTP**，
  其 `_HID` 是运行时写入的 72 位固件字段 → 必须自建 **SSDT-TPAD3**（静态 `_HID="PNP0C50"` + GpioInt）。
  **教训：先取证固件到底启用了哪个设备，再写补丁。**

### ② 关机不断电：`_PTS` 补丁打错对象（经典陷阱）
- 原厂 `_PTS`（`Scope \`）**无 `Arg0==5` 分支**，从不关 xHCI PME。
- Dortania 默认的裸 `_PTS` 补丁（`Find` 裸名字 + `Count=1`）会命中 **偏移 2507**，
  而那是 `_SB_.TPM_.PTS_` 的**路径引用**（NameSeg `PTS_` 恰含 `_PTS` 子串）。
  真方法定义在偏移 **105059**（opcode `14 40 06`）。
- 后果：真 `_PTS` 没改名 → SSDT 再定义 `_PTS` → **方法冲突，修复失效**。
- ✅ 解法：带 opcode 的精确 Find ——
  `_PTS`: `14 40 06 5F505453 01`（唯一命中 105059）；
  `GPRW`: `14 40 06 47505257 02`（裸 `GPRW` 出现 61 次，精确版唯一命中 110969）。
- **ASL 硬规则**：`CreateByteField` 只能作用于 Buffer，不能作用于 OperationRegion；
  PMCSR 在 **PCI 配置空间**不在 MMIO，偏移因设备而异 → **动态遍历能力链表**（Cap ID=0x01），
  `_PTS` 里**绝不能提前写 SLP_EN**（会在 macOS 完成关机前触发 S5，有损坏文件系统风险）。

### ③ SMBIOS 被「标准 OC」配置带偏
- 系统是在 `MacBookPro15,4` / Serial `FVFYR8YBL40Y` 下安装激活的，
  但套用一份「标准 OC-v1」后变成 `MacBookAir9,1` / 另一个序列号 → 会破坏 iMessage/激活绑定。
- ✅ 从 `.preStdOC` 备份恢复 MBP15,4 全套身份（机型/序列号/MLB/UUID）。

---

## 6. FACP 双表崩溃（12-06 晚）★ 最严重的一次自我失误

### 想做的事
关机不断电的另一条线索：FACP `Flags` 的 **bit21 `LOW_POWER_S0_IDLE_CAPABLE` = 1**（Modern Standby/S0ix）。
思路是「把 FACP 换成清掉 bit21 的副本」。

### 实际发生了什么
用 **ACPI → Add** 加载自制 `FACP-nos0ix.aml`，结果：**苹果标 → 黑屏 → 自动重启**。

OC 日志实锤：

```
OCA: Detected table FACP ... at 43FD7000 of 268 bytes at index 0
OCA: Allocated new table FACP at 3C89A000
OCA: Inserted table FACP ... into ACPI at index 29
OCA: Exposing XSDT table FACP at 43FD7000 ... index 0
OCA: Exposing XSDT table FACP at 3C89A000 ... index 29
```

**XSDT/RSDT 里同时存在两张 FACP** → 内核解析到矛盾平台表 → 早期崩溃。
所有 kext 注入均 `Success`，日志止于内核接管之后，是典型「内核接管后崩」。

### 结论（永久铁律）
**OC 的 ACPI `Add` 对 FACP 是「追加」不是「覆盖」。禁止用 ACPI Add 加载 FACP。**
✅ 正确的做法是 **ACPI `Patch`**（对现有表做二进制补丁），见 §8 的关机四件套。

> ⚠️ 配套教训：FACP `Flags` 的位序必须按 ACPI 规范逐位算。
> `iasl` 反编译输出的字段列表顺序有偏移，直接照抄会把 bit20 当成 S0ix。

---

## 7. 保住修复进展：01:34 版 / 02:30 回归 / DSDT 逐字节复原（12-07 00~03）

### 时间线
| 时间 | 事件 |
|---|---|
| 00:37 | `DSDT.aml.preTPDMFix`（364851 B，checksum `0xB6`）= 01:34 版的前身 |
| **01:34** | config `884fa24c`（38053 B）+ baked DSDT（checksum `0x02`）：**能进系统**，含电池/触摸板/关机修复 |
| **02:32** | macOS 侧重做 SSDT，系统盘 ESP 变成 config `c9423910` + DSDT `ca4f9759`（363757 B）+ 4 个蓝牙 kext 改动 → **进度条卡一半** |

### 发现的两个新事实
1. **电池不是固件问题，是我们自己改坏的**：原始固件 `CMB1._STA` 是
   `If(VBTT)/If(B1P)/Return 0x0F`（兜底恒启用，不依赖 BIOS 变量）；
   某次改动把它写成 `If(Zero)/Return 0` → `_STA=0` → 设备不进 IORegistry。
   ✅ 全表 diff（78,491 行）确认设备数 201→201 无增减，语义改动仅 4 处。
2. **触摸板才是真依赖 BIOS NVS**：四组 `TPD0._STA` 均为 `If((TPDT!=0)&&(I2CN&1))`，
   `I2CN` 取自 GNVS。算出精确地址：`SDS0-3 = 0x406B8413~16`、`TPDT = 0x406B8424`、
   `TPDM = 0x406B8425`。⚠️ 该地址为独立推算，未在实机 OpenShell 逐字节复核。

### DSDT 逐字节复原（可复用方法）
原始 01:34 的 AML 被 02:32 覆盖，但完整 ASL 源码还在（`dsl` 表头写明
`Disassembly of .../DSDT.aml`、表长 `0x00059133`、**Checksum `0x02`**）。
两份 dsl 逐行 diff，**语义差异只有一处**：

```
-  If ((TPDM == Zero))
+  If ((Zero == Zero))
+      Noop / Noop / Noop          # TPDM bypass
```

AML 层把 `a0 1e 93 54 50 44 4d 00` 改为 `a0 1e 93 00 00 a3 a3 a3`
（长度与 PkgLength 都不变），重算校验和 = **`0x02`**，与 dsl 表头吻合
⇒ 复原产物 `cb9220bedcd8789e` 即 01:34 版等价物。✅

### 同步卡点：Windows 主力机写不了 ESP
三条路全部证伪：
1. 卷路径写 → `err 13`
2. 裸盘同数据回写：LBA34（分区外）成功、**LBA40/100（ESP 内）`err 5`**、LBA409640（APFS）成功
3. 临时改 GPT 分区类型 GUID + 重算分区数组/头 CRC + 强制重枚举 → 仍 `err 5`（已逐字节还原）

⇒ 改用 **U 盘 + UEFI Shell（OpenShell）** 同步，绕过 Windows 的 ESP 写保护。
✅ 方案可行；⚠️ `startup.nsh` 在该机 UEFI Shell 上首跑暴露出语法差异（见下），
最终以手动逐条 `cp` 完成同步。

### UEFI Shell 语法坑（该机实机验证）
| 写法 | 结果 |
|---|---|
| `echo -off` | ❌ `Unknown flag - '-'` |
| `set SRC=fs0:` | ❌ `set` 用**空格**分隔，不支持 `=`（整串被当变量名） |
| `echo.`（DOS 空行） | ❌ 被当命令名 |
| `cls` / `echo 文字` / `if exist … then` / `for %i in … endfor` / `goto :DONE` | ✅ |

⇒ 想写自动脚本，**硬编码盘符、零变量、零控制流**最稳。

### 配置版本谱系（关键 sha256 前 16 位）
| 版本 | config | DSDT | 说明 |
|---|---|---|---|
| 安全基线 | `292beade498d18e2`（37808 B） | `9cc2479b86b37687`（364851 B） | 12-06 20:28，能进桌面 |
| 进展版 | `884fa24c58420fc8`（38053 B） | `cb9220bedcd8789e`（复原） | 12-07 01:34，电池+触摸板+关机 |
| 卡死版 | `c9423910…`（38328 B） | `ca4f97593282f062`（363757 B） | 12-07 02:32，**勿用** |
| 现行 | `4a7b2990bab741ae…` | 见 `docs/checksums-manifest.txt` | 12-11 稳定版 |

---

## 8. 收尾到稳定（12-08 ~ 12-11）

| 日期 | 事项 | 结论 | 状态 |
|---|---|---|---|
| 12-08 | 有线网卡 ACPI 层屏蔽 `SSDT-GLANOFF` | `_SB.PC00.GLAN._STA=0` | ✅ |
| 12-09 19:44 | DeviceProperties 毒药 `Pci(0x1f,0x6)` → `ffffffff` | 与 GLANOFF **双层缺一不可** | ✅ |
| 12-09~10 | 界面卡死 / GPU hang / gpuRestart 风暴 | **WEX 内核 0.8.7 + 载荷 0.4.4 错配** → 升载荷 **0.4.6** | ✅ |
| 12-11 | 有线网卡「插网线卡死」平反 + AMT 缺陷定论 | 卡死真凶是 WEX 错配；但 AMT/ME 占 PHY 权限 → IntelMausi `!registered` 半死态 → **拖住关机** | ✅ |
| 12-11 | 换内置 NVMe（WDC SN530）+ NVMeFix | 深度睡眠唤醒问题随 USB→NVMe 迁移自动消失 | ✅ |

### 关机「四件套」（缺一不可）
`FACP GAS 清零 + bit21 清除`（ACPI Patch）+ `SSDT-S5USB2` + `SSDT-GPRW`
**外加** `GLANOFF + 毒药`（避免半死 IntelMausi 拖住关机流程）✅

### 方法论沉淀（可复用）
1. 屏蔽某硬件后症状照发 ⇒ 该硬件至少不是唯一凶手。
2. 「驱动不加载」先查 DeviceProperties 伪造注入（`ioreg class-code=ffffffff` 是指纹）。
3. **屏蔽有时不是冤案而是共存条件**：半死驱动（`kextstat` 在位但 `!registered`）对关机流程的
   破坏，远大于硬件缺席本身。
4. 改版 WhateverXe 的**内核 kext 与用户态 pkg 必须配套升级**；同版本号可能有两个不同二进制，用 sha 区分。

---

## 9. 仍属不确定 / 未验证

| 项 | 说明 |
|---|---|
| AirDrop | ⚠️ **调研结论与本机实测不一致**。上游资料称 ForbiddenItlwm + BTLEAdvFixup 在 AX201 上双向 AirDrop 成功，但本机实测不可用（README 记为 ❌）。以实机为准。 |
| 蓝牙 NVRAM 变量 | ⚠️ `bluetoothExternalDongleFailed` / `bluetoothInternalControllerInfo` 方案来自上游 8265 实测，本机**未作为最终方案采用**（最终走 ForbiddenItlwm + BTLEAdvFixup）。 |
| 触摸板 NVS 地址 | ⚠️ `SDS0-3/TPDT/TPDM` 地址由 GNVS Field 布局独立推算，未做 OpenShell 逐字节复核。最终方案（SSDT-TPAD3）绕开了该依赖。 |
| `startup.nsh` 自动同步 | ⚠️ 未在该机 UEFI Shell 上完整跑通（语法差异见 §7），最终以手动 `cp` 落地。 |
| WWAN EM7430 / 指纹 NB-2033-U | 有硬件、有存档资料（EM7430 含 Cellular pkg 与源码），**未实装**。 |
| 接力 / Handoff | 需真实 SMBIOS 三码（仓库三码为占位符），未验证。 |

---

## 10. 复用建议

1. **先看本文 §0 总览定位阶段**，再看 README 对应章节取最终配置。
2. 遇到「卡一半 / 界面 freeze」先查 WEX 内核与载荷版本配对（§8）。
3. 遇到「关机不下电」先确认 GLAN 是否在屏蔽态、IntelMausi 是否半死（§8）。
4. 改 ACPI 前必读 §6（FACP 禁 Add）与 §5②（名字补丁必须带 opcode）。
5. 任何「固件缺陷」结论，**先 diff 原始表与在用表**——电池那次差点被误判成固件问题。
