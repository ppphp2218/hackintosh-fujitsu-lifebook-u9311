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
