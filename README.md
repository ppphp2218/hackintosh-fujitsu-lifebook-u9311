# Fujitsu LIFEBOOK U9311/F（机型代码 FMVU3403）— OpenCore 黑苹果配置

> English version: [README_EN.md](README_EN.md)
>
> 富士通 LIFEBOOK U9311/F（机型代码 **FMVU3403**，Tiger Lake i5-1145G7 + Iris Xe）跑 macOS
> Sequoia 的完整 OpenCore 引导配置与踩坑档案。历经 30+ 个调试阶段、200+ 次开机试验整理而成。

## 文档

| 文档 | 内容 |
|---|---|
| [docs/HISTORY.md](docs/HISTORY.md) | **全过程时间线（11-08 → 12-11）**：每个卡点的现象、取证手段、结论、走过的弯路；区分 ✅ 已验证 / ⚠️ 未验证 / ❌ 已证伪 |
| [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) | 症状 → 定位 → 修复速查（8 大固件坑 + 14 类症状） |
| [docs/SECURITY.md](docs/SECURITY.md) | 安全说明 |
| **English** | [README_EN](README_EN.md) · [HISTORY_EN](docs/HISTORY_EN.md) · [TROUBLESHOOTING_EN](docs/TROUBLESHOOTING_EN.md) · [SECURITY_EN](docs/SECURITY_EN.md) |
| [docs/checksums-manifest.txt](docs/checksums-manifest.txt) | EFI 全量文件 sha256 清单 |
| [scripts/glan-monitor.sh](scripts/glan-monitor.sh) | 有线网卡 / AMT / 关机状态监测脚本 |
| [EM7430 蜂窝驱动（独立项目）](https://github.com/ppphp2218/em7430-macos-cellular) | WWAN 上网 + 短信的用户态驱动栈（✅ 已实装可用，不涉及 EFI/kext） |

> 建议先读 HISTORY 定位自己卡在哪个阶段，再按本 README 的最终配置落地。

## 状态总览

| 项目 | 状态 |
|---|---|
| 系统 | macOS Sequoia 15.8.2 (Build 24H232) ✅ 实机运行中 |
| 引导 | OpenCore **1.0.5 RELEASE**（含 OpenRuntime/OpenHfsPlus/ResetNvramEntry；12-09 从 DEBUG 整套切换） |
| SMBIOS | MacBookPro15,4 |
| 显卡加速 | Iris Xe QE/CI 正常，Metal 2 ✅ |
| 系统盘 | WDC PC SN530 256G NVMe（原 USB 硬盘盒测试盘已迁移完成）✅ TRIM 正常 |

## 硬件规格

| 部件 | 型号/规格 |
|---|---|
| 机型 | Fujitsu LIFEBOOK U9311/F（FMVU3403，13.3" FHD 1920×1080） |
| CPU | Intel Core i5-1145G7 (Tiger Lake, 4C8T) |
| GPU | Intel Iris Xe (TGL Gen12, DeviceID 0x9a49) |
| 内存 | 8GB LPDDR4X-4267 板载（Micron 颗粒） |
| 存储 | WDC PC SN530 SDBQNPZ-256G-1016（M.2 2280, PCIe 3.0 x4, DRAM-less+HMB） |
| WiFi/BT | Intel AX201（WiFi 走 ForbiddenItlwm 0.5.1，蓝牙 IntelBluetoothFirmware 栈） |
| 触摸板 | Synaptics SYNP1F1 精准触摸板 @ I2C3 0x2C + 指点杆（同设备 Report ID 2） |
| 音频 | Realtek codec（alcid=3）+ Intel SST DMIC 麦克风 |
| 摄像头 | Chicony FJ Camera（SunplusIT） |
| WWAN | Sierra Wireless EM7430（✅ 用户态蜂窝驱动已实装：上网 + 短信，见 [em7430-macos-cellular](https://github.com/ppphp2218/em7430-macos-cellular)） |
| 指纹 | NEXT Biometrics NB-2033-U（macOS 下无驱动，不工作） |
| BIOS | InsydeH2O 2.47 |

## 功能验证状态（实机逐项验证）

✅ 显卡加速（QE/CI）・✅ 亮度滑条・✅ Fn 亮度键・✅ 触摸板（GPIO 中断模式，顺滑）
✅ 指点杆・✅ 键盘・✅ WiFi・✅ 蓝牙・✅ 麦克风・✅ 扬声器/耳机
❌ 睡眠（S3）—— **固件级不可用（12-09 定论）**：InsydeH2O 2.47 按 Modern Standby (S0ix)
设计，S3 唤醒路径无实现——睡眠后按电源键 = 整机复位重启（`0x0000001F EFI/Bootrom
Failure after last point of entry to sleep`，12 次开机 `Sleep/Wakes since boot` 全 0）。
同平台 Acer Swift 3 / Dell Latitude 5320（TGL）报同样症状，平台通病。**勿再当配置问题
排查**；替代方案：pmset 永不自动睡眠（`sleep 0`、关屏独立可用），合盖请直接关机。详见
[docs/HISTORY.md §10](docs/HISTORY.md)。
✅ 电池电量・✅ 关机（前提：网卡双层屏蔽在位，见 ⛔ 节）・✅ NVMe TRIM
✅ WWAN EM7430 蜂窝上网 + 短信（用户态方案，详见下方专节）

❌ 有线网卡 I219-V —— **必须屏蔽（固件层铁律，2026-12-11 实验证实）**：这台机器的
AMT/ME 有问题且 BIOS 无法关闭，永久占用 PHY 侧带权限 → IntelMausi 只能半死态加载
（!registered）→ en1 不出现 + **关机不下电**。已用双层屏蔽（SSDT-GLANOFF + ffffffff
毒药）落地，关机恢复干脆下电。完整因果链与触发条件见
[⛔ 有线网卡 + AMT + 关机不下电](#-有线网卡不可用--amt-固件缺陷--关机不下电u9311f--fmvu3403-固件层铁律)
一节。有线网需求用 USB 转接，日常走 WiFi。

未通过/未验证：➖ 深度睡眠唤醒后的 WWAN/指纹（S3 固件级不可用，见上）；
➖ AirDrop（ForbiddenItlwm 不支持）；➖ 接力/Handoff（需真实 SMBIOS 三码）；
➖ 指纹 NB-2033-U（macOS 下无驱动）。WWAN EM7430 蜂窝已可用，见下方专节。

✅ Apple ID / iCloud 登录 —— **配置无问题，2026-12-09 已解决**：先在大陆出口 IP（7890
代理关闭）下登录/注册失败（App Store `-7048`、注册卡在"发邮件验证码 try again later"），
启用干净的非大陆代理后恢复正常。排查中已排除设备认证（SignAndAttestation/FetchAttestation
成功、adi.pb 有效）、GPU/WebView（Metal 可用、`setGPURole` 失败 0 次）、三码自洽、
MITM/第三方根证书等所有 EFI 侧因素。**结论：这是 Apple 对大陆 IP 的风控，不是黑苹果配置问题——
遇到登录失败先查出口 IP，别改 config/kext/GPU。** 详见 [docs/TROUBLESHOOTING.md §⑭](docs/TROUBLESHOOTING.md)。

## WWAN EM7430 蜂窝网络（✅ 用户态方案已可用）

EM7430 已通过独立项目 **[em7430-macos-cellular](https://github.com/ppphp2218/em7430-macos-cellular)**
实现 macOS 下可用：USB 枚举后经 libusb 走 MBIM/NCM 建链，创建 utun 接口并下发路由/DNS；
菜单栏 App 一键连接/断开，显示运营商、信号、APN、IP；并支持 SIM 短信读取、发送、通知
与导出。实测 SIM 为中国联通（APN `3gnet`），模组 USB ID `1199:9077`（DOCOMO PRI 固件）。

- **前提**：BIOS 中 WWAN 必须启用、SIM 卡已激活；**不需要改 EFI / kext / boot-args**。
- **安装**：见项目 README（`./build.sh` → `sudo -E ./install-gui.sh`）；卸载用
  `sudo -E ./install-gui.sh --uninstall`，不触碰 ESP。
- **路由模式**：`keep`（默认，不影响 Wi-Fi）/ `override`（接管默认路由）/ `standby`
  （Wi-Fi 断开自动接管）/ `net:CIDR`（指定网段走蜂窝）。
- **边界**：这是**用户态驱动栈**，不会出现在「系统设置 → 网络」服务列表（非 Apple 原生
  WWAN 驱动，不做 CoreTelephony 集成），创建 utun 需 root。本机 S3 固件级不可用，
  睡眠/重启后需重新连接蜂窝链路。

## 当前 boot-args（每个都有存在意义，别乱删）

```
-allow3d -disablegfxfirmware -wex-tgl-edp-keep alcid=3 alcverbs=1
-sstdmiclayout=1 -btleadv debug=0x100 keepsyms=1 -wex-blfix
```

| 参数 | 作用 | 删了会怎样 |
|---|---|---|
| `-allow3d` | 允许 3D 加速（TGL 必需） | 花屏/无加速 |
| `-disablegfxfirmware` | 禁 GuC/HuC 固件加载 | TGL 上加载即挂 |
| `-wex-tgl-edp-keep` | 保持 TGL eDP 连接状态 | 背光初始化时内屏被断开 |
| `alcid=3` | AppleALC layout | 音频无声 |
| `alcverbs=1` | verb 注入 | 引脚配置错 |
| `-sstdmiclayout=1` | SST DMIC 布局 | **麦克风无声（易漏）** |
| `-btleadv` | BLE 广播修正 | Sequoia 蓝牙配对异常 |
| `debug=0x100` | 内核 panic 时 halt（保留，供事后抓崩溃） | **别删**——删了 panic 时不 halt，难定位；OC 层日志已由 config `Target=0` 关闭，两者不是一回事 |
| `keepsyms=1` | panic 保留符号 | **别删**——读不了崩溃日志的符号化 |
| `-wex-blfix` | WhateverXe 背光修复 | **亮度滑条立刻变灰，无替代** |

⚠️ **已移除且不要加回**：`-vi2c-force-polling` —— I2C0/TPD0 时代拐杖，会让触摸板钉死 8ms 轮询卡顿。移除后 VoodooI2C 走 GPIO 中断，若注册失败有自动轮询回退。

## EFI 目录结构

```
EFI/
├── BOOT/BOOTx64.efi          # Bootstrap（49KB，指向 OC）
├── FUJITSU/EVTE/UISMIDC-DATA.BIN   # 富士通固件自带文件（不动）
└── OC/
    ├── OpenCore.efi
    ├── config.plist            # ★ 唯一生效配置
    ├── ACPI/                    # 11 张启用表（见下）
    ├── Kexts/                   # 26 个启用 kext 条目（含子插件，见下）
    ├── Drivers/                 # OpenRuntime / OpenHfsPlus / ResetNvramEntry
    ├── Tools/                   # OpenShell（唯一一个）
    └── Resources/Font/          # OC 主题字体
```

## ACPI 表（11 张启用）

| 表 | 作用 |
|---|---|
| DSDT.aml（修改版） | 原厂 DSDT + 最小化二进制补丁（I2C0.TPD0._INI 恒真分支、19 处 SRXO→Noop、_STA 恒 0x0F） |
| SSDT-PLUG.aml | CPU 电源管理（XCPM） |
| SSDT-EC-USBX-PC00.aml | 假 EC + USB 电源属性（PC00 版） |
| SSDT-AWAC.aml | 禁 AWAC 时钟（TGL 必需） |
| SSDT-XOSI.aml | _OSI 伪装 Windows 2015 → OSYS=0x7DF → 触摸板走 GpioInt 分支 |
| SSDT-S5USB2.aml | S5 关机 PME off + _PTS 代理（关机正常关键） |
| SSDT-GPRW.aml | 限制最低睡眠状态，防瞬间唤醒 |
| SSDT-PNLF-TGL.aml | 亮度设备，**_UID=0x13**（WhateverXe 注入亮度曲线的必要条件） |
| SSDT-TPDIAG.aml | 诊断表（已使命完成，可禁用） |
| SSDT-TPAD3.aml | ★ 触摸板修复核心：在 I2C3 新建 TPDX（静态 _HID=PNP0C50 + GpioInt pin 330） |
| SSDT-GLANOFF.aml | ★ 屏蔽有线网卡 I219-LM：macOS 下 `_SB.PC00.GLAN._STA=0`。**双重职责**：既防 AMT/ME 占用 PHY 权限导致的初始化卡死，更是**关机下电修复的一部分**（12-11 实验：解除后 IntelMausi 半死态拖住关机流程 → 关机不下电）。与 DeviceProperties ffffffff 毒药配对使用，缺一不可 |

## Kexts（25 个启用）

Lilu 1.7.2 → CpuTscSync 1.1.2 → VirtualSMC 1.3.8 → SMCProcessor → ECEnabler →
SMCBatteryManager → WhateverXe 0.8.7（改版，含 blfix）→ BrightnessKeys 1.0.3 →
AMFIAnchor 0.1.2 + Injector → AppleALC 1.9.8 → IntelSSTDMIC 1.0.4 → IntelMausi 1.0.8 →
IntelBluetoothFirmware 2.5.4 → BlueToolFixup 2.7.3 → BTLEAdvFixup-Sequoia 0.9.11 →
ForbiddenItlwm 0.5.1（**不是** itlwm/AirportItlwm，三者互斥）→ VoodooPS2Controller 2.3.7 →
VoodooI2C 2.9.1（GPIO/Services/Input 插件先于本体）+ VoodooI2CHID 1.0 → XHCI-unsupported 0.9.2 →
NVMeFix 1.1.3（换 SN530 后已启用）

详细加载顺序要求与禁用清单见 [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md)。

## ⛔ 有线网卡不可用 + AMT 固件缺陷 + 关机不下电（U9311/F · FMVU3403 固件层铁律）

**这三件事是一根因果链，本节是全仓库最重要的一节，动网卡配置前必读。**

### 1. 这台机器的 AMT 有问题，且无法关闭

U9311/F（FMVU3403）的 InsydeH2O 2.47 固件里，Intel AMT/ME 是**残缺且关不掉**的：

- BIOS 设置里**没有**任何 AMT/ME 开关项（无 MEBx 入口，BIOS 菜单遍历确认）
- ioreg 里 AMT 侧信道设备在位且 active：IMEI@16（8086:**a0e0**，HECI1）+ 8086:**a0e3**（AMT 侧信道）
- 正常机器可以「BIOS 关 AMT / MEBx 关 ME」或设备直接隐藏；这台机器两条路都没有
- 结论：**AMT/ME 永久占用 I219-V PHY 的 sideband 权限，这在 macOS 侧无法绕过**

### 2. 为什么有线网卡 I219-V 不可用（不是驱动问题）

I219-V 是集成 PHY（PHY 寄存器不在网卡 BAR 里，走 sideband 通道）。AMT/ME 占着 PHY
sideband 权限时，macOS 侧驱动初始化 PHY 必然拿不到权限：

```
IntelMausi 加载 → IOConfigThread 自旋等待 PHY 权限 70 次后放弃
→ 驱动停在 !registered 半死态（kextstat 在位，但没注册成网络服务）
→ en1 永远不出现，插网线无反应
```

实测证据（2026-12-11）：解除全部屏蔽后，IntelMausi 1.0.8 挂载成功、GLAN 恢复真实身份
（8086:15fb），但 `!registered` 半死态坐到底，en1 始终不出现。**这不是 IntelMausi 的锅，
是 PHY 权限在固件层就被 AMT 锁死了。**

### 3. 什么情况会造成关机不下电（风扇长转）

**触发条件：只要 IntelMausi 以半死态（`!registered`）留在内存里，关机就会卡住。**

| 系统状态 | 关机结果 | 原因 |
|---|---|---|
| GLAN 双层屏蔽（本项目默认态） | ✅ 干脆下电 | IntelMausi 压根不加载，无牵绊 |
| 屏蔽解除，插不插网线都一样 | ❌ 关机不下电、风扇长转 | 半死驱动完不成关机清理流程，拖住整个下电过程，最后 SMC 强断电（cause=5） |

半死驱动卡关机的机制：macOS 关机流程要求所有已加载 kext 完成 terminate 清理；半死驱动
的清理流程走不完，watchdog 等待超时后由 SMC 强行断电（表现为黑屏后风扇再转 ~1-2 分钟）。
诊断报告特征：`/Library/Logs/DiagnosticReports/shutdown_stall_*`（stall 报告里 IntelMausi
线程 101 采样全卡内核等待）。

### 4. 屏蔽方案（本项目已落地，缺一不可）

1. **SSDT-GLANOFF.aml**：macOS 下 `_SB.PC00.GLAN._STA=0`（ACPI 层隐藏设备）
2. **DeviceProperties 毒药**：给 `Pci(0x1f,0x6)` 注入 class/device/vendor-id=`ffffffff`
   （伪造设备身份，双保险）

两层缺一不可（实验顺序证据：仅解除 ACPI 层时，毒药仍然挡住驱动匹配）。有线网需求用
**USB 千兆转接**解决；日常联网走 WiFi（AX201 + ForbiddenItlwm 工作正常）。

> ⚠️ 历史注记：最初屏蔽网卡的起因是「插网线卡死」，2026-12-11 排查证实那是
> WhateverXe 版本错配的锅（见下节），**网卡本身是清白的**——但解除屏蔽后暴露了
> 上面这套 AMT/PHY/关机的真实缺陷，所以屏蔽必须保留，只是理由换了。

## WhateverXe 内核/载荷版本配对（★ 最新踩坑，2026-12-10 排查）


**这是本项目最近、也是最阴险的一个坑。** 症状：系统进得去、能用，但界面偶发卡死、
GPU hang → gpuRestart 风暴 → 全屏 freeze。内核 panic 报的是 AppleIntelTGLGraphics 系，
极易被误判为「显卡驱动本身的问题」。

根因：**内核侧 WhateverXe.kext 0.8.7 与用户态驱动载荷（`org.b00t0x.WhateverXe` pkg 安装的
AppleIntelTGLGraphicsFramebuffer 16.0.32 等 GPUBundles）版本错配**——12-07 装的是 0.4.4
载荷，与 0.8.7 内核不匹配，GPU 提交路径上内核结构与用户态结构不一致，触发 Intel GPU Hang
与界面卡死 panic。

修复（2026-12-10 20:41）：pkgutil 显示当前载荷已升级 **0.4.6**，与 0.8.7 内核配对，
`/Library/Extensions/wex-rollback-20261210_204133/` 留有 0.4.4 旧载荷完整回滚备份。
升级后 gpuRestart 风暴消失。

> 教训：改版 WhateverXe 的内核 kext 与用户态 Graphics pkg **必须配套升级**。
> 排查此类“界面卡死/花屏 panic”时，先 `kextstat | grep -i whatever` 看内核版本，再
> `pkgutil --pkg-info org.b00t0x.WhateverXe.Common` 看载荷版本，两者对不上就是它。

## Booter/Kernel/UEFI Quirks（二分法调试出来的，勿改）

**Booter（ExitBootServices 挂起解法）**：AvoidRuntimeDefrag + DevirtualiseMmio +
EnableSafeModeSlide + ProtectUefiServices + ProvideCustomSlide + RebuildAppleMemoryMap +
SyncRuntimePermissions 全 true

**Kernel**：AppleXcpmCfgLock、AppleXcpmExtraMsrs、DisableIoMapper、DisableLinkeditJettison、
PanicNoKextDump、PowerTimeoutKernelPanic = true；SetApfsTrimTimeout=-1

**UEFI**：IgnoreInvalidFlexRatio、ReleaseUsbOwnership、RequestBootVarRouting、UnblockFsConnect = true

**Misc/Security**：SecureBootModel=Disabled、ScanPolicy=0、AllowSetDefault=true

## SMBIOS

MacBookPro15,4（Coffee Lake，CPU 拓扑与 i5-1145G7 匹配度好——别换 16,2 Ice Lake，
实测引入额外显卡/电源问题）。**仓库里的三码是占位符（`CHANGEME-SERIAL` 等）**，使用本
配置前请用 [GenSMBIOS](https://github.com/corpnewt/GenSMBIOS) 为自己的机器生成三码填入
config.plist 的 `PlatformInfo → Generic`，否则 iMessage/Handoff 等服务不工作，且可能与其他
使用本仓库的人撞码。

## 致谢

- [Acidanthera](https://github.com/acidanthera) — OpenCore / Lilu / VirtualSMC / AppleALC / WhateverGreen*
- [b00t0x](https://github.com/b00t0x/WhateverXe) — TGL Iris Xe 显卡支持核心
- [1Revenger](https://github.com/1Revenger) — IntelSSTDMIC
- [zxystd](https://github.com/zxystd) — IntelBluetoothFirmware / itlwm 系
- [VoodooI2C](https://github.com/VoodooI2C/VoodooI2C) — 触摸板基础
- ArchWiki — 富士通 U9311/F（FMVU3403）VDDE 已知问题记录

## 许可证

本项目文档以 [CC BY-NC-SA 4.0](LICENSE) 发布（知识共享 署名-非商业性-相同方式共享）；
EFI 内第三方 kext/efi 二进制版权归各上游项目所有，此处仅作个人设备配置存档。
