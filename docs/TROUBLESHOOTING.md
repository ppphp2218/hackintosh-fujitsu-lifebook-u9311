# 踩坑排错手册（症状 → 定位 → 修复）— LIFEBOOK U9311/F（FMVU3403）

> English version: [TROUBLESHOOTING_EN.md](TROUBLESHOOTING_EN.md)
>
> 本文档整理自 2026-11-14 至 2026-12-11 共 30+ 阶段、200+ 次开机试验的完整踩坑档案。
> 配套 U 盘资料：`_归档_U9311黑苹果完整配置说明-20261207.txt`（13 章+2 附录完整版）。

## 固件层 8 大坑（为什么通用配置跑不起来）

| # | 坑 | 解法 |
|---|---|---|
| 1 | InsydeH2O 2.47 ExitBootServices 挂起 | Booter Quirks 组合（7 项全 true，二分法得出，勿增减单项） |
| 2 | 触摸板固件变量不填充 → TPD0 永不枚举 | ★ 真设备是 I2C3 的 EPTP/TPDX，不是 I2C0 的 TPD0；自制 SSDT-TPDIAG 读固件变量破案 |
| 3 | EPTP._HID 是运行时写入的 72 位固件字段 | SSDT-TPAD3 新建静态 _HID="PNP0C50" 设备绕开 |
| 4 | WhateverXe 亮度曲线注入有 4 个门槛条件 | PNLF._UID 必须 0x13；bklt max 0xFFFF/min 0 |
| 5 | Fn 亮度键通路藏在固件 SSDT-11（不在 DSDT） | Notify(DD1F,0x86/0x87) 是标准码，BrightnessKeys 原生接管 |
| 6 | FACP SLEEP_CONTROL/STATUS GAS 是 8 位声明 → S5 关机失败 | ACPI Patch 清零 GAS，走 legacy PM1a_CNT |
| 7 | SSDT-UsbCTabl 里固件把 PCI0 写错成 PC00 | ACPI Patch 50434930→50433030 |
| 8 | IgfxSsdt VDDE 分支 bug（ArchWiki 已知） | ACPI Patch 935644444501→…02 |

## 16 类症状速查

**⓪ 插网线卡死 + 关机不下电（I219-V 终局结论：必须屏蔽，2026-12-11 全闭环）**：
有线网卡 I219-V 曾被**两层**手段屏蔽：① SSDT-GLANOFF.aml（12-08，ACPI 层 `_STA=0`）
② **DeviceProperties 毒药注入**（12-09 19:44：`Pci(0x1f,0x6)` 注入
class/device/vendor-id=ffffffff）。12-11 双重平反实验证实：**当初的"插网线卡死"确系冤案**
（真凶 WhateverXe 错配，屏蔽后 gpuRestart 照发 30 分钟即为铁证），但解除屏蔽后暴露真缺陷——
**AMT/ME 无法在 BIOS 关闭**（IMEI@16 8086:a0e0 + a0e3 在位且 active），持续占用 PHY 侧带
权限 → IntelMausi 挂载后 `!registered` 半死态（IOConfigThread 自旋 70 次放弃）→ **半死驱动
拖住关机流程 → 关机不下电/风扇长转**（stall 报告四连、SMC cause=5 强断电）。
**最终修复**：回滚至双层屏蔽（GLANOFF Enabled + ffffffff 毒药），有线网改用 USB
转接或纯 WiFi。**方法论沉淀**：① 屏蔽某硬件后症状照发 = 该硬件至少不是唯一凶手；②
"驱动不加载"先查 DeviceProperties 伪造注入（ioreg class-code=ffffffff 是指纹）；③ **屏蔽
有时不是冤案而是共存条件**——半死驱动（kextstat 在位但 !registered）对关机流程的破坏，
远大于硬件缺席本身；④ AMT 占用 PHY 权限是 U9311/F（FMVU3403）固件层不可绕过项（BIOS 无开关）。

**① 亮度滑条灰**：PNLF _UID≠0x13 / 缺 -wex-blfix / WhateverXe 是旧二进制（sha 区分！0.8.7 版本号有两个不同二进制）/ Enabled=false。定位：`ioreg -l -w0 | grep -i WhateverXeBacklight`

**② Fn 键无效但滑条可用**：BrightnessKeys 未加载。`kextstat | grep -i brightness`

**③ 触摸板全不工作**：SSDT-TPAD3 未启用 / **SSDT-XOSI 未启用（最易漏）** → OSYS<0x7DC 走 APIC 分支 / VoodooI2C 链不完整。定位：`ioreg -r -n TPDX`

**④ 触摸板能用但 8ms 轮询卡顿**：误加 `-vi2c-force-polling`。正常应 Interrupt Mode=GPIO、gpioPin=330

**⑤ 按触摸板表面无反应**：★ 不是 bug！分体式触摸板，表面无微动开关，官方 datasheet 明示 "separate click buttons"。开「轻点来点按」即可

**⑥ 麦克风无声**：缺 `-sstdmiclayout=1`（最容易漏）；历史坑：AppleALC layout Mic.MuteGPIO 绑到 disabled AUX 引脚 → 换 alcid=3

**⑦ WiFi 消失**：三个 WiFi kext（itlwm/AirportItlwm/ForbiddenItlwm）只能启用一个

**⑧ 关机重启/卡死**：FACP GAS 清零 + bit21 清除 + SSDT-S5USB2 + SSDT-GPRW 四件套缺一不可；**另有网卡叠加坑（12-11 定论）**：解除 I219-V 屏蔽后，IntelMausi 半死态（!registered）会拖住关机流程 → 关机不下电/风扇长转——GLANOFF 屏蔽同时是**关机下电修复方案的一部分**，动它之前先想清楚

**⑨ 长睡不醒**：USB 根卷时代固有缺陷；内置 NVMe 后需 NVMeFix=true + FACP bit21 已清。**换盘后已解决**

**⑩ 开不了机**：F12 → U 盘救援 → 挂内盘 ESP 对比 config。卡 EXITBS → Booter Quirks；卡 Waiting for root device → ScanPolicy/USB

**⑪ 改 config 不生效**：NVRAM WriteFlash=true 则重启即生效；⚠️ 只有 \EFI\OC\config.plist 生效，\EFI\BOOT\ 下的是残留废文件

**⑫ 界面卡死 / GPU hang / gpuRestart 风暴（2026-12-09~10 新坑）**：
```
kextstat | grep -i whatever        # 内核 WhateverXe 版本（0.8.7）
pkgutil --pkg-info org.b00t0x.WhateverXe.Common   # 用户态载荷版本
```
两者版本错配（0.8.7 内核 + 0.4.4 载荷）→ AppleIntelTGLGraphics GPU hang → 界面 freeze/panic。
**内核 kext 与 Graphics pkg 必须配套升级**（当前 0.8.7 + 0.4.6 已配对验证）。

**⑬ 睡眠后变重启（S3 固件级不可用，2026-12-09 定论）**：手动睡眠/合盖后电源灯呼吸闪
（确进 S3），但按电源键 = 整机复位冷启动进 OC。日志铁证：`Failure during sleep:
0x0000001F : EFI/Bootrom Failure after last point of entry to sleep`；12 次开机
`Sleep/Wakes since boot` 全 0。根因：InsydeH2O 2.47 按 S0ix Modern Standby 设计，固件
声明 S3（`_S3_` 存在）但无可用 resume 实现；macOS 不支持 S0ix，两头落空。同平台 Acer
Swift 3 / Dell Latitude 5320（TGL）同样症状。**勿再当配置问题排查、勿再换驱动试**
（GPU 无辜，失败发生在 EFI 阶段）。替代方案：pmset `sleep 0` 永不自动睡眠 + 关屏独立
可用；合盖场景直接关机。注意与 ⑨「长睡不醒」区分：⑨ 是换盘前特定观察，与 S3 定论
的关系见 HISTORY.md §10。

**⑭ Apple ID / iCloud 登不上、App Store `-7048`、注册卡在邮件验证码（2026-12-09 定论）**：
**先看出口 IP，别动 EFI。** 在大陆 IP 且代理关闭时，Apple 服务端风控拦截登录/注册——
现象为 `ServerDrivenSecondaryAction`（服务器驱动网页 UI）超时 30~60s →
`ViewBridge NSViewBridgeErrorCanceled` → 最终 `-7048`；注册则一直 "try again later"
不发验证码。设备侧全部健康（SignAndAttestation/FetchAttestation 成功、adi.pb 有效、
三码自洽、时间准、无 MITM/第三方根证书、Metal 正常、`setGPURole` 失败 0 次），
**不是配置/GPU/显卡驱动问题**。修复：启用干净稳定的非大陆出口（系统级/TUN 全局代理，
不能只代理浏览器，否则 akd 仍走直连），确认 `curl ifconfig.me` 不再是大陆 IP 后重试即可。

**⑮ WWAN EM7430 蜂窝：macOS「网络」里看不到、以前只能当没驱动（2026-12-11 已解决）**：
不是 EFI/kext 问题——用独立项目 **[em7430-macos-cellular](https://github.com/ppphp2218/em7430-macos-cellular)**
的用户态驱动栈：确认 BIOS 已启用 WWAN、SIM 已激活 → 按项目 README 构建/安装
（`./build.sh` → `sudo -E ./install-gui.sh`）→ 菜单栏 App 连接蜂窝，走 MBIM/NCM 建 utun +
路由/DNS；支持短信收发与通知。默认 `keep` 模式不影响 Wi-Fi，需要接管默认路由用
`override` 或 `standby`。注意：这是用户态方案，**不会出现在系统设置的网络服务列表**；
S3 固件级不可用，睡眠/重启后需重连。卸载：`sudo -E ./install-gui.sh --uninstall`（不动 ESP）。

**⑯ HDMI 外接显示器满屏花色（颜色错乱但 UI/光标正常，2026-12-11 已解决）**：
**先定性再动手**——「几何正确、只有颜色错」= 色彩编码协商失败，不是线序/分辨率/带宽/
驱动加载问题（那些会是黑屏、无信号、雪花、撕裂）。根因是显示器 EDID 声明了
YCbCr 4:4:4 + 10bpc + HDMI2.0（本机红米 Mi Monitor：CTA misc `0xF1`、VSDB cap `0xB8`、
HF-VSDB 600MHz + SCDC），而 WEX 的 TGL TMDS 路径 ① `SetupParams` 跳过色彩编码设置
② `getPlatformSupportedPixelEncoding()` 却仍报 `0xf` → AGDP 选了 YCbCr，帧缓冲按 RGB 写
→ 满屏花色；另 TMDS 时钟硬编码 `pixel_clock×5`（仅 8bpc 成立）、且不写 SCDC。

```bash
# 取证：内核实际读到的硬件 EDID（WEX 0.8.7 自带诊断流）
ioreg -l -w 0 | grep -E 'TGLWEGPort1DDC|TGLHDMIEDID|TGLHDMIBPortConfig'
# 看 video input 字节(第20)与 CTA misc：80/f1 = 未净化，a2/c1 = 已净化
```

**修复**：用 [patches/wex-0.8.7-hdmi-rgb8-edid.patch](../patches/wex-0.8.7-hdmi-rgb8-edid.patch)
自编译 WhateverXe（在 `getDDCBlock` 层把 EDID 净化成 8-bit RGB / ≤340MHz），
boot-args 加 **`-wex-hdmi-rgb8`**，并确保 `tgl-hdmi-wiring` 在位
（`TGLHDMIBPortConfig[2]=2` 即 TMDS，是净化分支的触发前置，**缺一不可**）。
验收：`TGLHDMIEDIDBase/Extension` 的 modified=1 + DDCBase 第 20 字节变 `a2` + CTA misc 变 `c1`。

> ⛔ **别浪费时间做 `/Library/Displays/.../Overrides/` 系统 EDID override**——实测无效。
> 内核经 GMBus 直读硬件 EDID 交 AGDP，绕过用户态那一层；取证特征是装完 override
> 重启后 `TGLWEGPort1DDCBase` 仍是原始 EDID（一个字节没变）。上游 issue #284 同样结论。
> ⚠️ 取舍：修复后最高约 1080p120Hz、HDR 不可用（>340MHz 模式被折半保留）；
> `system_profiler` 显示 30-Bit 是帧缓冲合成精度，与线路上的 8bpc TMDS 不矛盾。
> 另注意与 ⑫「界面卡死 / GPU hang」区分：那是版本错配、系统会 panic；
> 本条只影响外接屏色彩，系统照常运行。

## 版本错配深挖（ADR 级结论）

WhateverXe 采用「Lilu 内核补丁 + 用户态 GPU bundle 载荷」双组件架构：

```
内核层: WhateverXe.kext (Lilu plugin, 0.8.7) — 补 AppleIntelTGLGraphicsFramebuffer 行为
载荷层: org.b00t0x.WhateverXe.{Sequoia,Common}.pkg → /Library/Extensions/
        AppleIntelTGLCompat.kext 0.8.1
        AppleIntelTGLGraphics/Framebuffer 16.0.32
        GPUBundles/{GL,MTL,VA}Driver.bundle + XeCompilerAdapter + XeOpenCL
```

0.8.7 内核与 0.4.4 载荷组合时 GPU 提交路径内核/用户态结构体不一致 → Intel GPU Hang
Summary → gpuRestart 连锁 → WindowServer 卡死。12-10 20:41 载荷升 0.4.6 配对后风暴消失，
旧载荷备份在 `/Library/Extensions/wex-rollback-20261210_204133/`（receipts 记录 0.4.4）。

## 历史弯路备忘（避免重复踩）

- **最大弯路**：触摸板早期全部补丁打在 I2C0/TPD0（空总线，物理无设备）——nub 能建但
  VoodooI2CHIDDevice 实例恒为 0。教训：**先取证固件到底启用了哪个设备**，再写补丁
- AML 二进制补丁不能原地覆盖（_UID 0x00→0x13 需 2 字节），必须插入式拼接并同步修
  header Length + checksum
- I2PA 72 位字段超 ASL 64 位上限 → 自建 OperationRegion 只读前 8 字节
- Windows 主力机写不了系统盘 ESP（内核写保护），曾用 U 盘 startup.nsh + OpenShell 自动同步方案过渡
- ESP 分区会被 macOS 自动卸载，每次写入前先挂载
- zsh 加载 watch.so 失败干扰输出 → 取证脚本统一 `bash --noprofile --norc`
- `find -perm +111` 是 GNU 扩展，BSD find 不支持
- U 盘空间误判：先做全量 sha 清单，只拷差异文件
- 鉴定 EFI 文件身份用 `strings` 提日志文本，不靠文件大小猜

## 常用命令速查

```bash
# 挂载 ESP
osascript -e 'do shell script "diskutil mount disk0s1" with administrator privileges'

# 触摸板中断模式验证
ioreg -l -w0 -r -n TPDX | grep -E "Interrupt Mode|gpioPin|i2cAddress|_STA"

# 背光状态
ioreg -l -w0 | grep -iE "WhateverXeBacklight|ApplePanel"

# kext 加载
kextstat | grep -iE "voodoo|whatever|lilu|brightness|intelsst|nvme"

# 网卡半死态验证（GLANOFF 是否在屏蔽中）
ioreg -r -n GLAN 2>/dev/null | grep -E "class-code|built-in" ; kextstat | grep -i mausi
# kextstat 有 mausi 但 ioreg 无 GLAN = 屏蔽生效；GLAN 在位且 mausi !registered = 半死态（会拖关机）

# WhateverXe 配对版本检查（★ 新增必查项）
kextstat | grep -i whatever
pkgutil --pkg-info org.b00t0x.WhateverXe.Common

# plist 校验
plutil -lint /Volumes/EFI/EFI/OC/config.plist
```

## 换盘迁移（SN530，已完成）

- 24 项里只有 1 项必改：NVMeFix.kext Enabled → true（已完成 ✅）
- boot-args/ACPI/quirks/SMBIOS 全部与存储无关，零改动
- 深度睡眠唤醒问题随 USB→NVMe 迁移自动消失
- SN530 兼容性：PCIe 3.0 x4 满速、TRIM Verified、macOS 原生识别无需 device-id
