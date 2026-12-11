# 全过程时间线（2026-10-19 → 2026-12-11）— LIFEBOOK U9311/F（FMVU3403）

> English version: [HISTORY_EN.md](HISTORY_EN.md)
>
> 本文补 README 缺的「过程」：每个卡点的**现象 → 取证手段 → 结论 → 配置变更**，
> 以及走过的弯路。README 记录最终状态，本文记录它怎么来的。
> 事实分级：**✅ 实机验证** ｜ **⚠️ 推断/未复验** ｜ **❌ 已证伪，勿再试**

---

## 0. 一页总览

| 阶段 | 时间 | 目标 | 卡点 | 结论 | 状态 |
|---|---|---|---|---|---|
| 0 | 10-19 ~ 11-08 | 项目存续判断 | `EXITBS:START` 死局、无同机型成功案例 | 项目归档；11-08 因 WhateverXe 开源而重启 | ⚠️ 曾归档 |
| 1 | 11-08 ~ 11-09 | 重启项目、越过引导层 | `EXITBS:START` 挂起 | Booter Quirks 7 项 + `Cpuid1Data` 纠正 | ✅ |
| 2 | 11-09 ~ 11-13 | 进安装器 | Apple 禁止符号 | SMBIOS 进白名单，最终定 15,4 | ✅ |
| 3 | 11-15 ~ 11-17 | 内屏点亮 | 进度条卡一半 / `CoreAnalyticsHub` 静默 | ❌ 当时判定为「天花板」，**实为 DSDT 加载中止** | 误判 |
| 4 | **12-05** | 找到真正的卡点 | `cpus` / `pci` / `CoreAnalyticsHub` | ★ **DSDT 里 `PCHS` 条件块 + 无条件 `Scope(HS09)` → 整表中止 → 7 表级联失败** | ✅ 定案 |
| 5 | 12-06 | 系统落地 | 启动后 67 秒有序关机 | 配置型假设全部排除 → 停止盲改、转取证 | ✅ 已越过 |
| 6 | 12-06 | 触摸板 / 关机 / SMBIOS | VoodooI2C 不认 TGL-LP；`_PTS` 补丁打错对象 | 换 master 构建 + opcode 精确补丁 | ✅ |
| 7 | 12-06 晚 | 一并修 FACP S0ix | 苹果标 → 黑屏 → 重启 | **ACPI Add 加载 FACP = 双表崩溃** | ❌ 方案作废 |
| 8 | 12-07 00~03 | 保住修复进展 | 重做 SSDT 后卡死 | DSDT 逐字节复原 + ESP 写保护 | ✅ |
| 9 | 12-08 ~ 12-11 | 稳定运行 | GPU hang、有线网卡、关机不下电、S3 睡眠 | 载荷配对、GLAN 双层屏蔽、AMT 定论、S3 = 固件级不可用 | ✅ |
| 10 | 12-11 | WWAN EM7430 蜂窝可用 | 用户态驱动栈（不动 EFI/kext） | [em7430-macos-cellular](https://github.com/ppphp2218/em7430-macos-cellular)：MBIM/NCM 上网 + 短信 | ✅ |
| 11 | 12-11 | **HDMI 外接显示器满屏花色** | 显示器声明 YCbCr/10bpc，WEX TGL TMDS 路径不配色彩编码；系统 override 被内核绕过 | 自编译补丁在 `getDDCBlock` 层净化 EDID（8-bit RGB ≤340MHz）+ `-wex-hdmi-rgb8`，镜像/扩展/分辨率正常 | ✅ |

> **一句话因果**：11 月一直「卡一半」，不是显卡、不是 kext 数量，而是**原厂 DSDT 自身加载中止**；
> 12-05 修好 DSDT 后系统才能起来，后面所有硬件修复才有意义。

---

## 1. 阶段 0：项目归档与重启（10-19 ~ 11-08）

- **10-19**：受 `EXITBS.START` 死局影响（当年**零 kext 裸启动也挂死**）、且全网查不到同机型
  成功案例，判定「在本机条件下不可行」，**项目归档**。
- **10-19 ~ 11-07**：无推进记录。
- **11-08**：`WhateverXe` 开源（支持 `9A49`，正是本机 Iris Xe）→ 重新做可行性评估 →
  **有条件重启**，第一步是 Level 0 = Linux Live USB 对照（零风险，先证明硬件能跑起来）。
- 重启依据：`EXITBS` 在内核之前、显卡驱动在内核之后，**显卡驱动修不了 EBS 死局**；
  真正没试过的新变量是 **macOS 大版本**（不同版本 boot.efi 的内存映射处理不同）。
- ⚠️ 10-19 的归档决策与 11-08 的评估细节见当日工作记录；11-17 ~ 12-04 另有一段空档（见 §11）。

---

## 2. 重启与越过引导层（11-08 ~ 11-09）

### 重启后的执行顺序
- 沿用 §1 的结论：EBS 修不了靠显卡，只能「换 macOS 版本 + Booter Quirks」两条一起试。
- 顺序：先 **Level 0 = Linux Live USB 对照**（零风险，Linux 能过才说明硬件本身没问题），
  再上 OC 1.0.9 + Sequoia/Tahoe 重测。

### 越过引导层
- **Booter Quirks 二分法**（一次只动一项）得出 7 项必须全开：
  `AvoidRuntimeDefrag` + `DevirtualiseMmio` + `EnableSafeModeSlide` + `ProtectUefiServices` +
  `ProvideCustomSlide` + `RebuildAppleMemoryMap` + `SyncRuntimePermissions`。
  ✅ 实机验证；后续所有版本沿用。
- **`Cpuid1Data` 写错**：早期填非标准 `A0 6E 07 00`，改为 Ice Lake 标准 **`E5 06 07 00`** 后越过。
  ✅ 当时验证通过（最终配置以 `EFI/OC/config.plist` 为准）。
- `PCI (build...)` 卡死：满屏 OEM `AE_NOT_FOUND` 是噪音，真因是旧 kext/quirk 组合；
  精简到 **4 个 kext + 6 个 quirk** 后跨过。✅

> 教训：`EXITBS` 之后无输出 ≠ 内核崩了。先确认「控制权是否已交给内核」再选方向。

---

## 3. 进安装器：Apple 禁止符号（11-09 ~ 11-13）

- 根因：SMBIOS 机型不在目标系统 `PlatformSupport.plist` 白名单内（当时试 Tahoe 26，
  `MacBookPro16,3` 不在名单）。
- 处置：换白名单内机型；Sequoia 路线最终定版 **MacBookPro15,4**。
- ⚠️ README 明确「别换 16,2 Ice Lake」——后期回归实验结论。

---

## 4. 天花板误判：CoreAnalyticsHub（11-15 ~ 11-17）

> 这一段是**反面教材**：现象被当成结论，真正的根因一个月后才找到。

### 现象（同一台机器，改日志参数就换卡点）
```
CoreAnalyticsHub start completed ──io=0xff──▶ cpus ──▶ PCI (build...)
        ──io=0xff + WEX/AMFIPass──▶ IOResources: family specific matching fails（刷屏）
        ──▶ config: terminating
```

| 参数组合 | 最后一行 | 当时判读 |
|---|---|---|
| 无 `-v` | 进度条约一半（极缓慢移动后停住） | 用户日常现象 |
| `-v debug=0x100 msgbuf=1048576` | `CoreAnalyticsHub start completed` 后静默 90 分钟 | IOKit 服务注册早期 |
| `debug=0x12a io=0x40` | 退回 `cpus` / `pci (build...)` | 日志量不足 |
| `debug=0x12a io=0xff` + WEX + AMFIPass | 过 CoreAnalyticsHub、过 cpus，`IOAccelerator`/`IOFB` 全部 start 成功 | 「推进最远」 |

**关键认知**：`io=0xff` 的 IOKit 全量输出本身是时序变量，不只是「看更多信息」，
所以「加了某参数就好」不能直接归因到该参数。

### 11-16 的错误结论（19 号文档）
「无串口 / 无第二台 Mac 做 kdp / 无 NMI ⇒ 定位手段到顶 ⇒ **CoreAnalyticsHub 天花板**，
不再改 config、不再出配置让用户重启测试。」

**唯一做对的地方**：当时就排除了「WEX 造成卡点」——Recovery 和完整安装器都没有 WEX，
却卡同一点，证明卡点在驱动层之下。✅ 这个判断后来被证实正确。

### 11-17 的次优结论（27 号文档）
把 `cpus` 卡死归因于「DSDT 用旧式 `Processor(PR00)`、SSDT 用 `DeviceObj` 声明 External，
类型不匹配」。方向对了一半（确实指向 DSDT），但**不是中止点**——
12-05 的证据显示 DSDT 在 PR00（line 27591）**之前**就已中止，PR00 根本没被创建。
⚠️ 该结论已降级为「曾经的误判」。

### 内屏点亮：真正相关的三个条件（与 DSDT 无关）
1. WhateverXe 内核 kext 与用户态 Graphics 载荷**配套**（详见 §10）；
2. `-wex-tgl-edp-keep` 保持 TGL eDP 连接，避免背光初始化时内屏被断开；
3. `-allow3d -disablegfxfirmware`（TGL 必需）。✅

### 同期排除的外部因素（11-15 ~ 11-16）

| 手段 | 结果 | 作用 |
|---|---|---|
| **Ubuntu Live USB 取证** | PCI 设备树、CPU 拓扑、MMIO 全部正常 | ✅ 排除硬件故障，锁定「问题在 ACPI 表/固件交互」 |
| GFX0 隔离测试（禁用显卡相关注入） | 卡点不变 | ✅ 证明卡点在显卡驱动之前（与 19 号文档结论一致） |
| **VDDE 显示电压 Bug**（`IgfxSsdt` 分支） | 用 ACPI Patch `935644444501 → …02` 关掉 VDDE 处理（ArchWiki 富士通 U9311/F · FMVU3403 已知问题） | ✅ 保留进最终配置 |
| 串口内核调试（24 号方案） | 本机无可用串口输出 | ❌ 取证手段不可用，只能靠逐帧 OCR |

> 「Ubuntu 能跑」这一条很关键：它把「硬件坏」彻底排除，也解释了为什么后来
> 所有线索都指向 DSDT/ACPI 内容——与 §5 的结论闭环。

### 走过的弯路（❌ 勿再试）
- **以为安装器必须有显卡加速**：OC 无法向 System KC 注入显卡栈，但**安装器无加速也能显示界面**。
  这条错误推论曾推出「必须外部铺盘」的错误结论，浪费大量时间。
- **直接 `dd` 提取 `SharedSupport.dmg`**：70 个 RAW chunk 无一满足 `out_off == comp_off`，
  ZERO chunk 会被跳过，必须按 blkx 逐段重建。❌
- **ESXi 跳板路线**（R720 / Monterey 12.7.6 / VMDK 写回）：介质与写回脚本都做完了，
  直装先跑通，**整体未采用**。❌

---

## 5. ★ 初期 DSDT 加载中止：`cpus`/`pci`/`CoreAnalyticsHub` 的真正根因（12-05）

> 本节是整条时间线的**枢纽**。前面一个月的「卡一半」全部由此解释。

### 5.1 背景

- 11-16 已判定「天花板」，11-17 之后项目停滞（⚠️ 11-17~12-04 无记录，推断为暂停）。
- 12-05 重启排查，目标从「点亮内屏」退回到更基础的层次：**先让 ACPI 命名空间完整**。
- 当时的困惑点：OC 层全绿（DEBUG 无实质错误、ocvalidate PASS），kext 注入全部 `Success`，
  但内核在 `cpus` / `pci` 阶段停住——说明**问题在 ACPI 表内容本身，不在引导器**。

### 5.2 表现（可复现的判读信号）

逐帧 OCR 抓到的关键行（视频 37263 / 37268 等）：

```
ACPI: DSDT 0x000000003C841000 059133 (v02 FUJ FJNB2E2 ...)   ← 表确实被 OC 加载
[\_SB_.PC00.XHCI.RHUB.HS09] Namespace lookup failure, AE_NOT_FOUND (20160930/dswload-292)
7 table load failures, 18 successful                          ← 7 张表失败
... Registering: .../cpus                                     ← 卡在这
```

三条可判读信号：
1. **`HS09 ... AE_NOT_FOUND (dswload-292)`** —— `dswload` = **第一遍加载**，不是运行期；
2. **`table load failures = 7`** —— 不是单表问题，是级联；
3. **卡 `cpus` / `pci`** —— CPU/PCI 命名空间不完整的必然结果。

### 5.3 排查过程（四轮递进，每轮都被实机结果修正）

**第 1 轮（29 号）：先排除「前向引用」假设**
- 实锤 PCI 根是 `Device(PC00)`（DSDT line 6334，`_HID=PNP0A08` @6336）；
  原厂 DSDT 里 **`PCI0` 出现 0 次**、`PC00` 出现 1260 次。
- 343 个 External 中 66 个前向引用**全部在 Method 内部**（执行期才解析，不会加载时失败）；
  顶层是 4 空格缩进的语句，Scope 全是**后向引用**，无 Alias、无顶层读值。
  ⇒ **DSDT 不是死于前向引用**。
- 但 DSDT 确实**没建成关键对象**：撤 PR patch 后 CpuSsdt 仍报 `\_SB.PR00 找不到`，
  而 PR00 在 line 27591 —— 只能说明 **DSDT 在 PR00 之前就中止了**。
- 级联链闭环：
  `DSDT 部分失败 → PR00/GFX0 未建 → CpuSsdt/IgfxSsdt 失败 → DD1F 未建 → Win8Ssdt 失败
   → 共 7 表失败 → PCI 枚举失败 → 卡 cpus`
- ⚠️ 当时仍不知道「DSDT 到底在哪一行中止」。

**第 2 轮（30 号）：定位到 `PCHS` 条件定义块**
- DSDT 里存在**模块级 `If`**（表加载时立即执行）：

```asl
Name (PNVB, 0x43EC3298)                    // 物理内存处的 16 位字段
OperationRegion (PNVA, SystemMemory, PNVB, PNVL)
Field (PNVA, ...) { PCHS, 16, ... }

If (((PCHS == PCHL) || (PCHS == PCHH)))    // line 10665，PCHL=2, PCHH=1
{
    Scope (_SB.PC00.XHCI.RHUB)
    {
        Device (HS09) {...}  Device (HS10) {...}  Device (HS11) {...}
        Device (HS12) {...}  Device (USR1) {...}  Device (USR2) {...}
    }
}

Scope (_SB.PC00.XHCI.RHUB.HS09) {...}      // line 23892，无条件引用
```

- macOS 下 `PCHS` 从物理内存 `0x43EC3298` 读到 **0**（NVS 页未保留）→ 条件为假 →
  HS09/10/11/12/USR1/USR2 **全部跳过定义** → 走到 23892 行无条件 `Scope(HS09)` →
  `AE_NOT_FOUND` → **整张 DSDT 加载中止**。
- 全量扫描确认：**「条件定义 + 无条件顶层 Scope 引用」只有这一处**。
  HS01-08、SS01-06、THC0/1、I2C5、PEG0.PEGP 等全无条件定义，安全；
  HS13/14、SS07-10 虽在另一个条件块，但无任何无条件引用，本机 PCH-LP 本就不该有。
- 首版修法：iasl 改 `If (One)` 重编译 → 363749 B，但**实测仍卡**（18:55/18:56 两次启动）。

**第 3 轮（31 号）：一字节等长 patch，让条件恒真**
- 放弃重编译（会改变 External/布局，老 ACPICA 曾拒绝加载 INTL 表头），改**原厂 AML 等长 patch**：
  - offset 46594（0xB602）`A0 4E 08` + 19B 谓词；
  - 只把 `PCHL`（`50 43 48 **4C**`）改成 `PCHS`（`50 43 48 **53**`）→ `PCHS == PCHS` **恒真**；
  - 重算 checksum `0xBB → 0xB4`；**全表仅 2 字节差异**，长度 364851 不变。
- **实机结果：仍然卡**。视频 37263 逐帧证据：`ACPI: DSDT ... 059133 (v02 FUJ FJNB2E2)`
  证明 bytefix 确实被加载，但 `HS09 ... AE_NOT_FOUND (dswload-292)` 与 `7 table load failures`
  一字未变。

**第 4 轮（32 号）：定论 —— ACPICA 两遍加载，`If` 里的对象永远赶不上第一遍**

macOS 内核 ACPICA 20160930 是**两遍加载**：
- **第一遍 `dswload`**：只创建模块级 / `Scope` 内的命名对象；
  **`If` 块内的对象推迟到第二遍**（`dswload2` / 执行期）才创建。
- line 23892 的无条件 `Scope(HS09)` 在**第一遍**就要解析目标。
- ⇒ **无论 `If` 真假**（`If (One)`、`PCHS == PCHS` 都一样），HS09 都赶不上第一遍。
- ⇒ 唯一修法：**把 HS09 的定义移出 `If`，放进第一遍就会加载的 `Scope`**。

### 5.4 结论与修复（v4 noopfix）

| 版本 | 手法 | HS09 第一遍可见？ | 实机 |
|---|---|---|---|
| 外援版（`If (One)`，重编译） | 条件恒真 | ❌ If 块推迟 | 卡 |
| v2 bytefix（`PCHS == PCHS`） | 条件恒真 | ❌ 同上 | 卡（视频实锤） |
| v3 scopefix（双层 Scope） | If→Scope | 理论 ✅ | ❌ iasl 回测 7×Error 6148，废弃 |
| **v4 noopfix（单层 Scope + Noop）** | **If→Scope** | ✅ | ✅ 采用 |

v4 的字节改动（基于原厂表，**长度守恒 364851 B**）：

| 偏移 | 原厂 | 新版 |
|---|---|---|
| 46591~46612（22B） | `A0 4E 08` + 19B 谓词（`If`） | `10 4E 08` + `5C 2F 04` + `\_SB.PC00.XHCI.RHUB`（**ScopeOp**，同 PkgLength 142） |
| 46613~46633（21B） | 内层 Scope 头 `10 48 07 2F 04 ...` | **21 × `A3`（Noop）** |
| 9 | checksum | 重算 = `0x4C` |

- 长度守恒校验：外层 Scope PkgLen 142 = 2(len) + 19(name) + 21(Noop) + 100(六个 Device)。
- HS09/10/11/12/USR1/USR2 六个 Device **字节原样未动**，直接挂在
  `Scope(\_SB.PC00.XHCI.RHUB)` 下 → **第一遍即定义**。
- 差异范围：仅 offset 9 + 46591~46633，**其余 364809 字节与原厂逐字节一致**；
  `sha256 = 77faf900495c397a…`，OEM/Compiler 仍为 `FUJ`（保留原厂身份）。
- iasl 回编译 **0 Errors**，5644 named objects，与原厂对照组同级。✅

### 5.5 与后续工作的关系（为什么这一节是枢纽）

1. **12-05 之后系统才能起来**：DSDT 完整 → PR00/GFX0/DD1F 建立 → 7 张原厂表加载成功
   → CPU/PCI 命名空间完整 → 越过 `cpus` / `pci` / `CoreAnalyticsHub`。
2. **后续所有 DSDT 修改都基于 v4**：thermalfix → powerfix（`9cc2479b`）
   → 12-07 的 01:34 baked 版（`cb9220be`，含 `CMB1._STA=0x1F` + TPD0 `TPDM bypass`）
   → 最终稳定版（见 README 的 DSDT 条目）。
3. **方法论被反复复用**：
   - 「条件定义 + 无条件引用」是 ACPI 通用陷阱 → 后来查电池 `CMB1._STA`、
     触摸板 `TPD0._STA` 都是同一类扫描思路；
   - 「重编译 vs 字节 patch」的取舍 → 后来 FACP 只用 `Patch`、`_PTS` 用 opcode 精确 Find；
   - 「先 diff 原始表与在用表」→ 电池差点被误判成固件问题，正是靠这条纠正。
4. **误判的代价被记录**：11-16 的「天花板」结论让项目停了一个月；
   真正的信号（`HS09 AE_NOT_FOUND (dswload-292)` + `7 table load failures`）
   其实在 11 月就已出现在日志里，只是被当成「SSDT 噪音」跳过了。

> **可复用判读法**：以后看到 `dswload-*` 报 `AE_NOT_FOUND` + 多表失败，先查
> 「被引用的对象是否被包在模块级 `If` 里」，再查引用是否无条件。两条一起成立就是本坑。

---

## 6. 系统落地：启动后 67 秒有序关机（12-06）

### 现象定性（已实锤）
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

## 7. 触摸板 / 关机 / SMBIOS 三连修（12-06）

### ① 触摸板：真凶是 kext 不认 TGL-LP 的 PCI ID
- 盘上 **VoodooI2C 2.9.1 正式版** PCI 匹配只有 `0x06e8` / `0x02e8` / `0x34e8`（CML/ICL），
  本机 I2C 控制器实测 **`8086:A0E8`（TGL-LP）**——**根本没这个 ID，启用也白搭**。
- 解法：换 **master CI 构建**（commit `1b660b65`），新增
  `VoodooI2CPCITigerLakeLPController=0xa0e8` + `VoodooGPIOTigerLakeLP=INT34C5/INTC1055`。
- ✅ 实机验证：GPIO 中断、顺滑；`-vi2c-force-polling` 必须移除（否则钉死 8ms 轮询）。
- ❌ 更大的弯路：**早期触摸板补丁全打在 I2C0/TPD0（空总线，物理无设备）**，
  nub 能建但 `VoodooI2CHIDDevice` 恒为 0。真设备是 **I2C3 的 EPTP**，
  其 `_HID` 是运行时写入的 72 位固件字段 → 必须自建 **SSDT-TPAD3**（静态 `_HID="PNP0C50"` + GpioInt）。
  **教训：先取证固件到底启用了哪个设备，再写补丁。**

### ② 关机不断电：`_PTS` 补丁打错对象（经典陷阱）
- 原厂 `_PTS`（`Scope \`）**无 `Arg0==5` 分支**，从不关 xHCI PME。
- Dortania 默认裸 `_PTS` 补丁（裸名字 + `Count=1`）会命中 **偏移 2507**，
  而那是 `_SB_.TPM_.PTS_` 的**路径引用**（NameSeg `PTS_` 恰含 `_PTS` 子串）；
  真方法定义在偏移 **105059**（opcode `14 40 06`）。
- 后果：真 `_PTS` 没改名 → SSDT 再定义 `_PTS` → **方法冲突，修复失效**。
- ✅ 解法：带 opcode 的精确 Find ——
  `_PTS`: `14 40 06 5F505453 01`（唯一命中 105059）；
  `GPRW`: `14 40 06 47505257 02`（裸 `GPRW` 出现 61 次，精确版唯一命中 110969）。
- **ASL 硬规则**：`CreateByteField` 只能作用于 Buffer，不能作用于 OperationRegion；
  PMCSR 在 **PCI 配置空间**不在 MMIO，偏移因设备而异 → **动态遍历能力链表**（Cap ID=0x01）；
  `_PTS` 里**绝不能提前写 SLP_EN**（会在 macOS 完成关机前触发 S5，有损坏文件系统风险）。

### ③ SMBIOS 被「标准 OC」配置带偏
- 系统在 `MacBookPro15,4` / Serial `FVFYR8YBL40Y` 下安装激活，
  套用「标准 OC-v1」后变成 `MacBookAir9,1` + 另一个序列号 → 破坏 iMessage/激活绑定。
- ✅ 从 `.preStdOC` 备份恢复 MBP15,4 全套身份（机型/序列号/MLB/UUID）。

---

## 8. FACP 双表崩溃（12-06 晚）★ 最严重的一次自我失误

### 想做的事
关机不断电的另一条线索：FACP `Flags` 的 **bit21 `LOW_POWER_S0_IDLE_CAPABLE` = 1**（Modern Standby/S0ix）。
思路是「把 FACP 换成清掉 bit21 的副本」。

### 实际发生了什么
用 **ACPI → Add** 加载自制 `FACP-nos0ix.aml`：**苹果标 → 黑屏 → 自动重启**。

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
✅ 正确做法是 **ACPI `Patch`**（对现有表做二进制补丁），见 §10 的关机四件套。

> ⚠️ 配套教训：FACP `Flags` 位序必须按 ACPI 规范逐位算。
> `iasl` 反编译输出的字段列表顺序有偏移，直接照抄会把 bit20 当成 S0ix。
> 这一节的教训与 §5.3 第 3 轮同源：**ACPI 表结构改动，优先用等长字节 patch，别重编译整表。**

---

## 9. 保住修复进展：01:34 版 / 02:30 回归 / DSDT 逐字节复原（12-07 00~03）

### 时间线
| 时间 | 事件 |
|---|---|
| 00:37 | `DSDT.aml.preTPDMFix`（364851 B，checksum `0xB6`）= 01:34 版的前身 |
| **01:34** | config `884fa24c`（38053 B）+ baked DSDT（checksum `0x02`）：**能进系统**，含电池/触摸板/关机修复 |
| **02:32** | macOS 侧重做 SSDT，系统盘 ESP 变成 config `c9423910` + DSDT `ca4f9759`（363757 B）+ 4 个蓝牙 kext 改动 → **进度条卡一半** |

### 发现的两个新事实
1. **电池不是固件问题，是我们自己改坏的**：原始固件 `CMB1._STA` 是
   `If(VBTT)/If(B1P)/Return 0x0F`（兜底恒启用，不依赖 BIOS 变量）；
   某次改动写成 `If(Zero)/Return 0` → `_STA=0` → 设备不进 IORegistry。
   ✅ 全表 diff（78,491 行）确认设备数 201→201 无增减，语义改动仅 4 处。
2. **触摸板才是真依赖 BIOS NVS**：四组 `TPD0._STA` 均为 `If((TPDT!=0)&&(I2CN&1))`，
   `I2CN` 取自 GNVS。算出精确地址：`SDS0-3 = 0x406B8413~16`、`TPDT = 0x406B8424`、
   `TPDM = 0x406B8425`。⚠️ 独立推算，未在实机 OpenShell 逐字节复核。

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
（同一个「等长替换保持 PkgLength」手法，与 §5.4 的 Noop 配平完全一致。）

### 同步卡点：Windows 主力机写不了 ESP
三条路全部证伪：
1. 卷路径写 → `err 13`
2. 裸盘同数据回写：LBA34（分区外）成功、**LBA40/100（ESP 内）`err 5`**、LBA409640（APFS）成功
3. 临时改 GPT 分区类型 GUID + 重算分区数组/头 CRC + 强制重枚举 → 仍 `err 5`（已逐字节还原）

⇒ 改用 **U 盘 + UEFI Shell（OpenShell）** 同步，绕过 Windows 的 ESP 写保护。
✅ 方案可行；⚠️ `startup.nsh` 在该机 UEFI Shell 首跑暴露语法差异（见下），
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
| v4 noopfix | — | `77faf900495c397a`（364851 B） | 12-05，HS09 移出 If，**转折点** |
| 安全基线 | `292beade498d18e2`（37808 B） | `9cc2479b86b37687`（364851 B） | 12-06 20:28，能进桌面 |
| 进展版 | `884fa24c58420fc8`（38053 B） | `cb9220bedcd8789e`（复原） | 12-07 01:34，电池+触摸板+关机 |
| 卡死版 | `c9423910…`（38328 B） | `ca4f97593282f062`（363757 B） | 12-07 02:32，**勿用** |
| 现行 | `4a7b2990bab741ae…` | 见 `docs/checksums-manifest.txt` | 12-11 稳定版 |

---

## 10. 收尾到稳定（12-08 ~ 12-11）

| 日期 | 事项 | 结论 | 状态 |
|---|---|---|---|
| 12-08 | 有线网卡 ACPI 层屏蔽 `SSDT-GLANOFF` | `_SB.PC00.GLAN._STA=0` | ✅ |
| 12-09 02:43~03:23 | **S3 睡眠排查定论**（详见下文专节） | 固件为 Modern Standby 机型，**S3 唤醒 = 整机复位重启**，固件级不可修 | ✅ 定论 |
| 12-09 白天 | **Apple ID 登录失败定位**（详见下文专节） | 真因 = 大陆出口 IP + 7890 代理关闭触发 Apple 风控；开干净代理后解决，**EFI/三码/GPU 全部健康无需改** | ✅ |
| 12-09 19:44 | DeviceProperties 毒药 `Pci(0x1f,0x6)` → `ffffffff` | 与 GLANOFF **双层缺一不可** | ✅ |
| 12-09 19:44 | **OC 整套切 RELEASE 1.0.5 + 日志精简 + Timeout=3** | DEBUG→RELEASE（OpenCore.efi + 3 驱动 + OpenShell + BOOTx64）；`Target` 67→0、`AppleDebug`/`SysReport`→false（保留 `ApplePanic`/`DisableWatchDog`）；boot-args 去 `-liludbgall`/`-btleadvdbg`；Timeout 30→3；ocvalidate 1.0.5 修 5 处 `Base`/`BaseSkip` schema 后零错误。备份 `scratch/esp_backup_pre_release_20261209_194452` | ✅ |
| 12-09~10 | 界面卡死 / GPU hang / gpuRestart 风暴 | **WEX 内核 0.8.7 + 载荷 0.4.4 错配** → 升载荷 **0.4.6** | ✅ |
| 12-11 | 有线网卡「插网线卡死」平反 + AMT 缺陷定论 | 卡死真凶是 WEX 错配；但 AMT/ME 占 PHY 权限 → IntelMausi `!registered` 半死态 → **拖住关机** | ✅ |
| 12-11 | 换内置 NVMe（WDC SN530）+ NVMeFix | 深度睡眠唤醒问题随 USB→NVMe 迁移自动消失 | ✅ |
| 12-11 | **HDMI 外接显示器满屏花色**（详见下文专节） | 根因 = 显示器 EDID 声明 YCbCr/10bpc/HDMI2.0，而 WEX TGL TMDS 路径不设色彩编码 + TMDS 时钟硬编码 ×5；系统 EDID override **实测无效**（内核绕过）→ 自编译补丁在 `getDDCBlock` 层净化 EDID + `-wex-hdmi-rgb8` | ✅ |

### S3 睡眠排查定论（12-09 02:43~03:23）

**现象**：手动点击睡眠后机器「彻底睡死」（电源灯呼吸闪烁 = 确实进入 S3），屏幕点不亮；
再按电源键，机器「卡一下」后直接进 OC 引导界面——不是唤醒，是**复位重启**。

**取证链**（pmset + 睡眠日志 + FADT/DSDT 解析）：

| 证据 | 内容 |
|---|---|
| 睡眠日志（02:37:47） | `Entering Sleep state due to 'Software Sleep pid=162'` → 28s 后 `PM Client Acks [com.apple.apsd timed out(28006 ms)]` → **`Failure during sleep: 0x0000001F : EFI/Bootrom Failure after last point of entry to sleep`** |
| 复位实锤 | `kern.boottime` 与失败时间戳**同一秒**（02:39:11）；`last` 显示 02:39 是 reboot 且**前面没有 shutdown 记录** |
| 从未唤醒过 | 12 次开机的 `Sleep/Wakes since boot` 全部为 **0** |
| sleepimage | `/var/vm/sleepimage` 时间戳正是 02:39，说明内存镜像已写盘（当时 `hibernatemode=3`），随后固件层复位 |
| FADT（OEMID=FUJ, Rev 6.1） | **Flags bit21 `LOW_POWER_S0_IDLE_CAPABLE=True`**（固件按 S0ix 设计）；`Preferred_PM_Profile=2`；传统 `PM1a_CNT=0`，只有 64 位 `X_PM1a_CNT`=SystemIO 0x1804 |
| DSDT | `_S3_` 对象存在（`SS3_`=1，SLP_TYPa=5）——固件**声明**支持 S3 |

**结论（固件级）**：固件**声明**支持 S3，但没有可用的 S3 resume 实现——macOS 写
SLP_TYP=5 进 PM1a_CNT 后，固件不跳回 FACS 的 `FirmwareWakingVector`，而是整机复位。
macOS 不支持 S0ix，两头落空。**本机无法实现传统睡眠，是固件级硬限制。**

**同平台交叉验证**（证明是 TGL 平台通病）：
- Reddit：Acer Swift 3 SF314-511（TGL i7-1165G7 + Iris Xe + WhateverXe 0.8.2 + Sequoia 15.8.1）
  报**一字不差**的 `0x0000001F : EFI/Bootrom Failure`；楼主结论「OEM Insyde/Phoenix BIOS
  on this Intel Evo model appears to lack working S3 resume support entirely」。
- 远景论坛：Dell Latitude 5320（TGL）——「睡眠全部关闭，但唤醒变成重启」。

**修正一个旧结论**：「WEX 显卡休眠没法驱动」**不准确**——实测 Metal 设备功能正常、
`setGPURole` 失败 0 次，且失败发生在 `after last point of entry to sleep`（EFI 阶段，
此时显卡驱动早已卸载），GPU 与复位**无因果**。config 里两条 FACP 补丁（清 bit21、
清 SLEEP_CONTROL GAS）方向正确，正是在硬碰这个问题。

**受影响范围**：手动睡眠 / 合盖睡眠均不可用；屏幕关闭正常（`displaysleep`，关屏 ≠ 睡眠）；
S4 休眠脚本曾备好（`sleep_s4_hibernate_apply.sh`）但用户明确**不再折腾**；
替代方案为 `pmset` 禁自动睡眠 + 需要时手动关机。

**遗留风险（已确认未处理）**：`pmset -a disablesleep 1` **未设置**（用户 12-09 明确
「算了就这样吧」，只设了 `sleep 0 displaysleep 10`）。因此**合盖仍会触发睡眠 → 变重启**，
存在「合盖入包 → 复位重启 → OC 菜单（现 Timeout=3）→ 自动进系统 → 包内全速运行发热」的风险。
如要彻底避免，自行执行 `sudo pmset -a disablesleep 1`（零风险、可逆）；否则出门请直接关机。
屏幕关闭（`displaysleep=10`）与系统睡眠是两套独立计时器，关屏 ≠ 睡眠，电池模式下关屏不会睡。

### Apple ID 登录失败定位（12-09，✅ 非配置问题）

**现象**：App Store 报 `-7048`；注册账户卡在「发邮件验证码」一直 "try again later"，收不到邮件。

**取证链（逐项排除 EFI 侧因素）**：
- 设备认证健康：`SignAndAttestation` / `FetchAttestation` **成功**（无 Error），`/var/db/fpsd/adi/adi.pb` 有效（1242B）。
- 三码自洽、SMBIOS Type1 UUID 注入正确、系统时间准（sntp 偏移 +0.04s）。
- GPU/WebView 健康：Metal 实测 `Intel(R) TGL Unknown` 设备可用、WebKit.GPU 进程存活、近 2h `setGPURole` 失败 **0 次**。（此前 `ioreg -c IOGPUDevice`=0 是我方沙盒视野限制的假象，已撤销该怀疑。）
- 无系统代理、无第三方根证书、无 MITM；gsa/idmsa/setup.icloud.com TCP443 全可达。
- **关键反转**：curl 曾报 `gsa.apple.com` 解析到 127.0.0.1，实为取证 shell 自身的 `HTTP_PROXY`，非系统 DNS 劫持（`--noproxy '*'` 直连后正常解析到 17.x）。

**真因**：出口 IPv4 `120.225.135.222`（中国移动·山东），7890 代理实际已关闭（/Applications 无代理客户端、端口全未监听）。
`bag.itunes.apple.com` 被大陆 CDN 接管。登录流程走到 `ServerDrivenSecondaryAction`（服务器驱动的风控/2FA/条款网页）超时 30~60s → `ViewBridge NSViewBridgeErrorCanceled` → `-7048`；注册验证码 "try again later" 同属大陆 IP 风控特征。

**结论 / 修复**：设备侧（SMBIOS/三码/ADI/GPU/网络栈）全部健康，**无需改 config/kext/GPU**。
启用干净稳定的非大陆出口后 Apple ID 恢复正常（用户 12-09 确认）。代理必须**系统级/TUN 全局**生效，
只代理浏览器则 akd 仍走直连，照样被风控。详见 [TROUBLESHOOTING §⑭](TROUBLESHOOTING.md)。

### 声卡 / 无线栈的最终落点（12-06 ~ 12-08）

| 部件 | 早期状态 | 最终方案 | 依据 |
|---|---|---|---|
| 扬声器 / 耳机 | 无输出设备，`Audio: Devices` 为空 | **alcid=3** + `alcverbs=1`；历史坑：某 layout 把 Mic.MuteGPIO 绑到 disabled AUX 引脚 | 12-06 二轮体检 + 39 号结论 |
| 麦克风（SST DMIC） | 无输入 | **IntelSSTDMIC 1.0.4** + `-sstdmiclayout=1` | 漏了这个参数就「麦克风无声」，最易漏 |
| WiFi | itlwm + HeliPort（无 AWDL） | **ForbiddenItlwm 0.5.1**（三选一，与 itlwm/AirportItlwm 互斥） | 12-08 部署 |
| 蓝牙 | `Address: NULL / State: Off / Chipset: BCM_4350C2`（原生 BlueTool 误接管） | IntelBluetoothFirmware 2.5.4 + BlueToolFixup 2.7.3 + **BTLEAdvFixup** + `-btleadv` | 12-08 部署 |

> 蓝牙那条 `BCM_4350C2` 是最容易被误判的：它不是「装了苹果芯片」，而是
> `bluetoothd` 拿不到控制器信息时的兜底显示。换 ForbiddenItlwm 栈后自愈。

### 关机「四件套」（缺一不可）
`FACP GAS 清零 + bit21 清除`（ACPI Patch）+ `SSDT-S5USB2` + `SSDT-GPRW`
**外加** `GLANOFF + 毒药`（避免半死 IntelMausi 拖住关机流程）✅

### ★ HDMI 外接显示器满屏花色（12-11，✅ 已解决）

#### 现象（定性是第一步，也是最重要的一步）

机身 HDMI 口红米显示器（Mi Monitor XMI3002，`0x61A9:0x3002`）**满屏颜色是花的**，但：

- 界面 UI、文字、图标**全部正常显示**，几何位置正确
- **鼠标光标可见且跟手**
- 显示器能识别、能握手、`system_profiler` 里在线

> 用户原话：「能出图，只是色彩是花的，界面 UI 都能显示，鼠标光标也能看见，
> 就是所有颜色全是花的。」

**这句话把故障从「链路失败」改写为「链路正常、色彩编码错」。** 如果是线序、
分辨率、带宽、驱动加载问题，症状会是黑屏 / 无信号 / 雪花 / 撕裂 / 闪断，
而不是「几何完全正确、只有颜色错乱」。颜色错乱 = 帧缓冲写入的像素编码与
显示器解码用的色彩空间**不一致**（典型为 RGB 写入被按 YCbCr 解码）。

#### 取证一：从驱动的 DDC 诊断流里把显示器真实 EDID 挖出来

`ioreg` 中 `TGLWEGPort1DDCBase` / `TGLWEGPort1DDCExtension` 记录了内核
`AppleIntelPort::getDDCBlock` 实际读到的 128 字节硬件 EDID（WhateverXe 0.8.7
自带诊断属性）。解析结果——**显示器把所有「危险能力」全声明了**：

| EDID 字段 | 值 | 含义 |
|---|---|---|
| 基础块 video input（第 20 字节） | `0x80` | EDID 1.3、数字输入、**未声明位深** |
| CTA 扩展 misc（第 3 字节） | **`0xF1`** | bit5 YCbCr 4:4:4 + bit4 YCbCr 4:2:2 **全开** |
| HDMI VSDB（IEEE `00:0C:03`）cap | **`0xB8`** | DC_30bit + DC_36bit + DC_Y444 |
| HDMI Forum VSDB（`C4:5D:D8`） | 600MHz + **SCDC present** | HDMI 2.0 高带宽 + 需加扰 |
| Monitor Range Limits | maxV 240Hz、maxClk **600MHz** | 声明支持远超 340MHz |
| CTA DTD | **495MHz**(1080p200) / **581MHz**(1080p240) | 两个 >340MHz 的详细时序 |

#### 取证二：命中上游 issue #268 反汇编确认的驱动缺陷

上游 [WhateverXe issue #268](https://github.com/b00t0x/WhateverXe/issues/268)
对 `AppleIntelTGLGraphicsFramebuffer` 做了反汇编，结论与本机现象**逐条吻合**：

| # | 缺陷 | 后果 |
|---|---|---|
| 1 | `SetupParams` 在 `config[2]==2`（TMDS）分支**跳过**色彩深度 / 编码 / colorimetry 设置 | 帧缓冲按 RGB 写，sink 按 YCbCr 解 → 全屏色相错乱、几何正常 |
| 2 | `getPlatformSupportedPixelEncoding()` 仍返回 `0xf`（宣称全支持） | AGDP 放心选 YCbCr 4:4:4 / 10bpc，与 #1 叠加 |
| 3 | HDMI TMDS 时钟计算器**硬编码 `pixel_clock × 5`**（只对 8bpc 成立） | 10bpc 时 PLL 失配；本机日志实测 `fActiveNumberOfLanes=0, linkSymbolClock=0, PixelClock=148500000` |
| 4 | 驱动**不写 SCDC**（`0x54` / `0xA8` 寄存器） | >340MHz 模式无法加扰，HDMI 2.0 高刷必然失败 |

上游同症 issue 交叉验证：**#284**（Dynabook G83，同为 `8086:9A49`、同 WEX 0.8.7、
同为小米显示器，HDMI 色彩错乱且 override 无效）、#155（同代机型，
标记 `locally-reproducible`）。

#### 弯路：`/Library/Displays` 系统 EDID override ❌ 已证伪

第一直觉是写系统级 EDID override（`/Library/Displays/Contents/Resources/Overrides/
DisplayVendorID-61a9/DisplayProductID-3002`，256B 手工净化版）。已 `sudo` 安装、
权限 `root:wheel`、重启后复测——**色彩依旧全花**。

**为什么无效（机理 + 取证）**：

```
WindowServer 路径:  /Library/Displays/.../Overrides  → 只影响用户态显示子系统
内核决策路径:       AppleIntelPort::getDDCBlock → GMBus 直读显示器硬件 EDID → AGDP
```

AGDP 选 YCbCr/10bpc 发生在**内核路径**，而 override 只作用于用户态那一层，
两者根本不交汇。铁证：装了 override 并重启后，`TGLWEGPort1DDCBase` 里记录的
**仍是原始硬件 EDID**（video input `0x80`、CTA misc `0xF1`），一个字节都没变。
上游 #284 报告者也独立实测确认了同一结论。

> ⚠️ 教训（可迁移）：**判断 EDID 修改是否真的生效，不能看系统设置里显示器的
> 名字/分辨率，要看内核侧的取证属性。** 本机因为有 `TGLWEGPort1DDC*` 才没在这条
> 弯路上多耗时间——没有这个诊断流时，很容易反复重做 override 文件而不知它被绕过。

#### 修复：在内核读 EDID 的那一层动手（✅ 已实机验证）

移植上游 `fix/hdmi-8bit-rgb-edid` 分支（作者 xtadg，commit `aa9ddc271972`）的
`HDMIEDID::sanitizeBlock`，hook `AppleIntelPort::getDDCBlock`——即 #268/#284
指出的**唯一有效拦截层**：

| 改动 | 内容 |
|---|---|
| `WhateverXe/kern_hdmi_edid.hpp` | 新增 230 行：基础块归一化为 EDID 1.4 / 8-bit（video input → `0xA2`）、清 YCbCr 位、>340MHz 的 DTD **折半保留**、Range 上限压到 340MHz；CTA 扩展清 misc 的 `0x30`、清 deep-color / HF-VSDB / HDR 块并紧凑化 |
| `kern_xe.cpp` ×4 处 | `#include` + 开关变量 + `checkKernelArgument("-wex-hdmi-rgb8")` + `wrapTGLPortDDC` 内净化分支 |
| `tests/fixtures/boot_argument_names.json` | 注册新 boot-arg（否则 `tests/boot_arguments.py` 的 `set(names) == used - external` 校验会失败） |

关键设计：**opt-in 开关 + TMDS 条件双闸门**

```cpp
if (!r && data && tglHDMIRGB8EDID && cfg && cfg[2] == 2) {
    const bool modified = HDMIEDID::sanitizeBlock(block, data, 128);
    ...  // TGLHDMIEDIDBase / TGLHDMIEDIDExtension = {1, block, id, modified}
}
```

- 不加 `-wex-hdmi-rgb8` 时行为与原版**完全一致**（零风险，可随时回退）
- 只在 `cfg[2]==2`（TMDS）时净化，不碰 eDP 内屏、不碰 DP
- 新增 `TGLHDMIEDID*` 诊断属性，`modified` 字段让「补丁到底有没有触发」可被直接观测

**⚠️ 前置依赖（最易漏的一环）**：净化分支要求 `cfg[2]==2`，而这个 TMDS 配置来自
DeviceProperties 里的 `tgl-hdmi-wiring` 注入——取证为
`TGLHDMIWiringApplied=2`、`TGLHDMIBPortConfig = <01000000 02000000 [02000000] ...>`。

> 📌 因果反转：`tgl-hdmi-wiring` 在上一轮排查中曾被判定「看似无效」（因为接显示器
> 仍然花屏），差点被回滚。实际上它是本轮补丁能触发的**必要前置**——
> 布线层面早就对了（TMDS 已配好），缺的只是色彩编码。**先动过的变量别急着回退，
> 它可能是后续修复的地基。**

#### 构建与验证

```
codeload.github.com 取源码 tarball（objects.githubusercontent.com 在大陆网络超时）
  → patch -p1 < wex-0.8.7-hdmi-rgb8-edid.patch
  → MacKernelSDK（内核头文件）
  → Lilu 1.7.2 源码树组装成 release-zip 布局，必须 cp -RL 解引用符号链接
      （否则 Headers/hde64.h → ../../hde/hde64.h 断链，报 file not found）
  → python3 tools/build.py --release
  → python3 tools/test.py     # 228 passed / 0 failed
产物 WhateverXe.kext sha256 = 4ab011423664aab514d1c605cd44664d80a77099e75aa2bc22a367db999e98b6
```

#### 验收数据（12-11 实机，全部 ✅）

| 判据 | 期望 | 实测 |
|---|---|---|
| boot-args | 含 `-wex-hdmi-rgb8` | `... -wex-blfix -wex-hdmi-rgb8` ✅ |
| `TGLHDMIEDIDBase` | modified=1 | `<01,00.. 01,00.. 01,00.. [01],00..>` = `{1,block=1,id=1,modified=1}` ✅ |
| `TGLHDMIEDIDExtension` | modified=1 | `{1,block=2,id=1,modified=1}` ✅ |
| `TGLWEGPort1DDCBase` 第 20 字节 | `80` → `a2` | `0e240104`**`a2`**`361f78` ✅ |
| `TGLWEGPort1DDCExtension` CTA misc | `f1` → `c1` | `0203 2e`**`c1`**`48` ✅ |
| Range Limits maxClk | 压到 340MHz | `fd 0030 f00f ff`**`22`**`000a`（`0x22`×10=340）✅ |
| `TGLHDMIBPortConfig[2]` | =2（TMDS 前置） | `02000000` ✅ |
| `system_profiler` | 外接屏在线 | `Mi Monitor: 1920×1080@60Hz, Online: Yes` ✅ |
| **肉眼** | 色彩正常 | **色彩正常，镜像 / 扩展 / 分辨率切换均可用** ✅ |

#### 已知取舍

净化后显示器以 **RGB 8-bit** 工作，>340MHz 的原生模式（495MHz/200Hz、581MHz/240Hz）
被折半为 100Hz / 120Hz，故**最高可用刷新率约 120Hz，HDR 不可用**。这是 TGL TMDS
路径缺 SCDC / 10bpc 支持下的正确折中：要么色彩正常，要么高刷，当前二者不可兼得。
（注意 `system_profiler` 显示 `Framebuffer Depth: 30-Bit Color (ARGB2101010)`
是**帧缓冲内部合成精度**，不等于 HDMI 线路上的 TMDS 位深，不矛盾。）

#### 方法论沉淀

1. **「能出图但颜色错」≠「不能出图」**——前者是编码协商问题，后者才是链路问题；
   定性错方向会白干几轮。
2. **EDID 相关修复必须确认拦截层**：系统 override 只管用户态，内核经 GMBus 直读
   硬件 EDID，两者不交汇。判断是否生效要看内核侧取证属性，不能看系统设置界面。
3. **上游 issue 的反汇编结论价值极高**：#268 直接指出 4 个缺陷点，比自己在二进制里
   逆向省掉数十小时；同型号 + 同驱动版本 + 同品牌显示器的 issue（#284）几乎等于答案。
4. **改动做成 opt-in 开关 + 条件闸门**，失败可零成本回退，且能用新增的诊断属性
   直接观测「补丁有没有被触发」，把猜变成看。
5. **先动过的变量别急着回退**——`tgl-hdmi-wiring` 曾被判「无效」，实为后续补丁的地基。

### 方法论沉淀（可复用）
1. 屏蔽某硬件后症状照发 ⇒ 该硬件至少不是唯一凶手。
2. 「驱动不加载」先查 DeviceProperties 伪造注入（`ioreg class-code=ffffffff` 是指纹）。
3. **屏蔽有时不是冤案而是共存条件**：半死驱动（`kextstat` 在位但 `!registered`）对关机流程的
   破坏，远大于硬件缺席本身。
4. 改版 WhateverXe 的**内核 kext 与用户态 pkg 必须配套升级**；同版本号可能有两个不同二进制，用 sha 区分。

---

## 11. 仍属不确定 / 未验证

> **2026-12-11 更新**：EM7430 蜂窝已从本节移除——现由独立项目
> [em7430-macos-cellular](https://github.com/ppphp2218/em7430-macos-cellular) 实装并验证可用
> （用户态 MBIM/NCM 数据链路 + 短信，无需改 EFI/kext；BIOS 需启用 WWAN）。

| 项 | 说明 |
|---|---|
| AirDrop | ⚠️ **调研结论与本机实测不一致**。上游资料称 ForbiddenItlwm + BTLEAdvFixup 在 AX201 上双向 AirDrop 成功，本机实测不可用（README 记为 ❌）。以实机为准。 |
| 蓝牙 NVRAM 变量 | ⚠️ `bluetoothExternalDongleFailed` / `bluetoothInternalControllerInfo` 方案来自上游 8265 实测，本机**未作为最终方案采用**（最终走 ForbiddenItlwm + BTLEAdvFixup）。 |
| 触摸板 NVS 地址 | ⚠️ `SDS0-3/TPDT/TPDM` 地址由 GNVS Field 布局独立推算，未做 OpenShell 逐字节复核。最终方案（SSDT-TPAD3）绕开了该依赖。 |
| `startup.nsh` 自动同步 | ⚠️ 未在该机 UEFI Shell 完整跑通（语法差异见 §9），最终以手动 `cp` 落地。 |
| 指纹 NB-2033-U | macOS 下无驱动，仍不可用（仅硬件在；原先与 EM7430 合并记录，后者已单独实装可用，见本节开头）。 |
| 接力 / Handoff | 需真实 SMBIOS 三码（仓库三码为占位符），未验证。 |
| 11-17 ~ 12-04 空档 | ⚠️ 无工作记录。推断为「判定天花板后暂停」，未证实。 |
| S3 睡眠（固件级） | 固件按 S0ix 设计，S3 唤醒 = 整机复位（`0x0000001F`）。**勿再当作配置问题排查**。`pmset disablesleep 1` **未设**（用户选择保留现状），故合盖仍会睡眠→重启。 |
| S4 休眠方案 | 12-09 备好脚本但用户明确放弃；**未实装验证**。 |

---

## 12. 复用建议

1. **先看 §0 总览定位阶段**，再看 README 取最终配置。
2. **卡在 `cpus` / `pci` / `CoreAnalyticsHub` 且日志有 `dswload-*` + `AE_NOT_FOUND` + 多表失败**
   → 直接读 §5，先查「模块级 `If` 内的设备 + 无条件 `Scope` 引用」，别再换 kext。
3. 遇到「卡一半 / 界面 freeze」且 ACPI 已干净 → 查 WEX 内核与载荷配对（§10）。
4. 遇到「关机不下电」→ 先确认 GLAN 是否屏蔽、IntelMausi 是否半死（§10）。
5. 改 ACPI 前必读 §8（FACP 禁 Add）与 §7②（名字补丁必须带 opcode）；
   能用等长字节 patch 就不要重编译整表（§5.3 第 3 轮、§9 复原法同源）。
6. 任何「固件缺陷」结论，**先 diff 原始表与在用表**——电池那次差点被误判成固件问题。
7. **工具版本要对齐**：`ocvalidate` 必须用 **1.0.5** 版（`oc_pkg_main` 下的 1.0.8 会对
   1.0.5 的 config 误报 3 个 `Missing key HideVerbose`）；`iasl` 新版反编译出的 ASL+ 语法
   老版编不回去（会报大量 6126 syntax error），所以「用字节 patch 代替重编译」既是规避
   ACPICA 兼容风险，也是绕开工具版本限制。
8. 遇到「外接屏能出图但满屏花色」→ 读 §10 的 HDMI 专节：**别做系统 EDID override**
   （内核绕过），直接上 `-wex-hdmi-rgb8` + 补丁版 kext，并确认 `tgl-hdmi-wiring` 在位。
