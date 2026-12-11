# ⚠️ 推送 GitHub 前必须脱敏 — LIFEBOOK U9311/F（FMVU3403）

> English version: [SECURITY_EN.md](SECURITY_EN.md)
>
> 目标机器：富士通 LIFEBOOK U9311/F（机型代码 FMVU3403）。本仓库包含个人设备真实信息，
> 公开推送前必须处理以下字段：

## 必脱敏项（config.plist 内）

| 字段 | 位置（PlatformInfo → Generic） | 风险 |
|---|---|---|
| SystemSerialNumber | （本机真实值已替换为 `CHANGEME-SERIAL` 占位） | 泄露后可被用于 Apple 风控比对 |
| MLB | （本机真实值已替换为 `CHANGEME-MLB-17CHAR` 占位） | 同上 |
| SystemUUID | （本机真实值已替换为全零 UUID 占位） | 设备指纹 |
| ROM | （本机真实值已替换为 001122334455 占位） | MAC 地址（建议换本机真实网卡 MAC 或清空重生成） |

处理方式二选一：
1. **占位替换（推荐）**：把四个字段改成 `CHANGEME` / `XXXXXXXXXXXXXXXX`，README 加
   「用 GenSMBIOS 自行生成三码」说明
2. **保留但私有仓库**：不开源（与本次目标冲突）

## 已核对无风险项

- SMBIOS 机型名 MacBookPro15,4 — 通用值，无风险
- 硬件规格表 — 无风险
- boot-args / ACPI / kexts / quirks — 无风险（这就是开源的意义）
- `docs/checksums-manifest.txt` — config.plist 的 sha 会随脱敏变化，推送前重新生成

## 自编译二进制来源说明（`EFI/OC/Kexts/WhateverXe.kext`）

⚠️ 本仓库内的 `WhateverXe.kext` **不是上游官方发布版**，而是在上游
[b00t0x/WhateverXe](https://github.com/b00t0x/WhateverXe) `main` 分支源码基础上，
应用 [patches/wex-0.8.7-hdmi-rgb8-edid.patch](../patches/wex-0.8.7-hdmi-rgb8-edid.patch)
（HDMI TMDS EDID 净化，源自上游 `fix/hdmi-8bit-rgb-edid` 分支）后用
`tools/build.py --release` 自编译的产物，版本号仍为 0.8.7。

- **可完全复现**：补丁、构建步骤、依赖获取方式均记录在 README「外接显示器 HDMI」一节；
  构建后 `tools/test.py` 回归 228 passed / 0 failed。
- **二进制指纹**：`Contents/MacOS/WhateverXe` sha256
  `4ab011423664aab514d1c605cd44664d80a77099e75aa2bc22a367db999e98b6`（已登记于
  `docs/checksums-manifest.txt`）。使用者可据此核对自己下载到的文件是否与此处一致。
- **行为可控**：补丁逻辑由 boot-arg `-wex-hdmi-rgb8` 显式开启，不加参数时与原版行为一致。
- 其余 kext 均为上游官方发布版，未做修改。

> 若你不想使用非官方二进制：可删除该 kext 与 `-wex-hdmi-rgb8` 参数换回上游官方 0.8.7，
> 代价是机身 HDMI 外接显示器会出现满屏花色（详见 [TROUBLESHOOTING.md §⑯](TROUBLESHOOTING.md)）。

## 推送前检查单

```
[ ] config.plist 四字段已替换占位（CHANGEME-SERIAL / CHANGEME-MLB-17CHAR / 全零 UUID / 001122334455）
[ ] docs/checksums-manifest.txt 重新生成
[ ] grep -r "<你的真实序列号/MLB/UUID>" . 无命中（拿本机真实值全仓扫描）
[ ] git 历史干净（旧 commit 若含真实三码，必须 orphan 重建，不能只删工作区文件）
[ ] git status 干净，无 .DS_Store / ._* 垃圾文件入库
```

> 本仓库已在发布前完成上述全部处理：真实三码仅存于本机 ESP 与本地备份，
> 仓库内 config.plist 与全部历史均为占位符。
