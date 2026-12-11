# Troubleshooting Handbook (Symptom → Diagnosis → Fix) — LIFEBOOK U9311/F (FMVU3403)

> 中文版本：[TROUBLESHOOTING.md](TROUBLESHOOTING.md)
>
> Compiled from 30+ debugging stages and 200+ boot trials between 2026-11-14 and 2026-12-11.
> Companion USB-stick material: `_归档_U9311黑苹果完整配置说明-20261207.txt` (13 chapters +
> 2 appendices, full version).

## The 8 Firmware-Level Traps (why generic configs won't boot)

| # | Trap | Solution |
|---|---|---|
| 1 | InsydeH2O 2.47 hangs at ExitBootServices | Booter Quirks combination (all 7 true, derived by bisection — do not add or remove individual items) |
| 2 | Touchpad firmware variables not populated → TPD0 never enumerates | ★ The real device is EPTP/TPDX on I2C3, not TPD0 on I2C0; custom SSDT-TPDIAG read the firmware variables to crack it |
| 3 | EPTP._HID is a 72-bit firmware field written at runtime | SSDT-TPAD3 creates a static `_HID="PNP0C50"` device to bypass it |
| 4 | WhateverXe brightness-curve injection has 4 gate conditions | PNLF._UID must be 0x13; bklt max 0xFFFF / min 0 |
| 5 | Fn brightness key path hides in firmware SSDT-11 (not DSDT) | `Notify(DD1F,0x86/0x87)` are standard codes, handled natively by BrightnessKeys |
| 6 | FACP SLEEP_CONTROL/STATUS GAS declared as 8-bit → S5 shutdown fails | ACPI Patch zeroes GAS, fall back to legacy PM1a_CNT |
| 7 | In SSDT-UsbCTabl firmware wrote PCI0 instead of PC00 | ACPI Patch `50434930→50433030` |
| 8 | IgfxSsdt VDDE branch bug (known on ArchWiki) | ACPI Patch `935644444501 → …02` |

## 16 Symptom Quick Reference

**⓪ Cable plug-in freeze + no power-off on shutdown (I219-V final conclusion: must be shielded,
fully closed 2026-12-11)**: the wired NIC I219-V was shielded by **two** means: ① SSDT-GLANOFF.aml
(12-08, ACPI-level `_STA=0`) ② **DeviceProperties poison injection** (12-09 19:44:
`Pci(0x1f,0x6)` injected class/device/vendor-id=ffffffff). The 12-11 double-exoneration experiment
confirmed: **the original "cable plug-in freeze" really was a false accusation** (true culprit
WhateverXe mismatch — gpuRestart storms continued for 30 minutes even with the shield in place
is proof), but lifting the shield exposed the real defect — **AMT/ME cannot be disabled in BIOS**
(IMEI@16 8086:a0e0 + a0e3 present and active), persistently holding PHY sideband authority →
IntelMausi mounts in `!registered` half-dead state (IOConfigThread spins 70 times then gives up)
→ **half-dead driver stalls shutdown → no power-off / fan spins on** (four consecutive stall
reports, SMC cause=5 force-cut). **Final fix**: roll back to the two-layer shield (GLANOFF Enabled
+ `ffffffff` poison); use a USB adapter or pure WiFi for wired networking. **Distilled
methodology**: ① symptoms persist after shielding a device = that device is at least not the sole
culprit; ② "driver won't load" → check DeviceProperties spoof injection first
(`ioreg class-code=ffffffff` is the fingerprint); ③ **shielding is sometimes not a false
accusation but a co-condition** — a half-dead driver (present in `kextstat` but `!registered`) harms
shutdown far more than the hardware's absence; ④ AMT holding PHY authority is unavoidable at the
firmware level on the LIFEBOOK U9311 / FMVU3403 (no BIOS switch).

**① Brightness slider greyed out**: PNLF _UID≠0x13 / missing `-wex-blfix` / WhateverXe is an old
binary (distinguish by sha! two different binaries share the 0.8.7 version number) /
Enabled=false. Diagnose: `ioreg -l -w0 | grep -i WhateverXeBacklight`

**② Fn keys dead but slider works**: BrightnessKeys not loaded. `kextstat | grep -i brightness`

**③ Touchpad completely dead**: SSDT-TPAD3 not enabled / **SSDT-XOSI not enabled (most often
missed)** → OSYS<0x7DC takes the APIC branch / incomplete VoodooI2C chain. Diagnose:
`ioreg -r -n TPDX`

**④ Touchpad works but stutters with 8 ms polling**: `-vi2c-force-polling` mistakenly added.
Normal should be Interrupt Mode=GPIO, gpioPin=330

**⑤ Pressing the touchpad surface does nothing**: ★ not a bug! Split touchpad, no microswitch
under the surface, official datasheet says "separate click buttons". Enable "Tap to click".

**⑥ No microphone**: missing `-sstdmiclayout=1` (easiest to miss); historic trap: AppleALC layout
bound Mic.MuteGPIO to a disabled AUX pin → switch to alcid=3

**⑦ WiFi disappears**: the three WiFi kexts (itlwm/AirportItlwm/ForbiddenItlwm) — only one may
be enabled

**⑧ Shutdown reboots / hangs**: the four-piece set FACP GAS cleared + bit21 cleared +
SSDT-S5USB2 + SSDT-GPRW, all required; **plus the stacked NIC trap (concluded 12-11)**: lifting
the I219-V shield leaves IntelMausi half-dead (`!registered`), stalling shutdown → no power-off /
fan spins — GLANOFF shielding is **part of the shutdown power-off fix**, think carefully before
touching it

**⑨ Long sleep, won't wake**: inherent defect from the USB-root-volume era; after moving to
internal NVMe requires NVMeFix=true + FACP bit21 cleared. **Resolved after the disk swap**

**⑩ Won't boot**: F12 → USB rescue → mount internal disk ESP and compare config. Stuck at EXITBS
→ Booter Quirks; stuck at Waiting for root device → ScanPolicy/USB

**⑪ config changes have no effect**: if NVRAM WriteFlash=true they take effect on reboot; ⚠️
only `\EFI\OC\config.plist` is active, the one under `\EFI\BOOT\` is a stale dead file

**⑫ UI freeze / GPU hang / gpuRestart storm (new trap, 2026-12-09~10)**:
```
kextstat | grep -i whatever        # kernel WhateverXe version (0.8.7)
pkgutil --pkg-info org.b00t0x.WhateverXe.Common   # user-space payload version
```
A mismatch (0.8.7 kernel + 0.4.4 payload) → AppleIntelTGLGraphics GPU hang → UI freeze/panic.
**Kernel kext and Graphics pkg must be upgraded together** (currently 0.8.7 + 0.4.6 paired and
verified).

**⑬ Sleep becomes reboot (S3 unavailable at firmware level, concluded 2026-12-09)**: after manual
sleep or lid-close the power LED breathes (genuinely entered S3), but pressing power = full reset
and cold boot into OC. Log proof: `Failure during sleep: 0x0000001F : EFI/Bootrom Failure after
last point of entry to sleep`; `Sleep/Wakes since boot` = 0 on all 12 boots. Root cause:
InsydeH2O 2.47 designed for S0ix Modern Standby, firmware declares S3 (`_S3_` exists) but has no
working resume implementation; macOS does not support S0ix, so both paths fail. Same symptoms on
Acer Swift 3 / Dell Latitude 5320 (TGL). **Do not keep treating as a config problem, do not keep
swapping drivers** (GPU is innocent, failure happens at the EFI stage). Workaround: `pmset`
`sleep 0` disables auto-sleep + screen-off works independently; shut down when closing the lid.
Distinguish from ⑨ "long sleep won't wake": ⑨ was a pre-swap observation; its relationship to the
S3 conclusion is in HISTORY.md §10.

**⑭ Apple ID / iCloud sign-in fails, App Store `-7048`, registration stuck at email code
(concluded 2026-12-09)**: **check egress IP first, do not touch EFI.** On a mainland IP with the
proxy off, Apple's server-side risk control blocks sign-in/registration — the flow reaches
`ServerDrivenSecondaryAction` (server-driven webpage UI) and times out after 30~60 s →
`ViewBridge NSViewBridgeErrorCanceled` → finally `-7048`; registration loops on "try again later"
without sending a code. Every device-side factor is healthy (`SignAndAttestation`/
`FetchAttestation` succeeded, `adi.pb` valid, identifiers self-consistent, time accurate, no
MITM/third-party root certs, Metal working, zero `setGPURole` failures) — **not a config / GPU /
graphics-driver problem**. Fix: use a clean, stable non-mainland egress (system-level / TUN global
proxy — proxying only the browser leaves `akd` on direct connection and still triggers risk
control), confirm `curl ifconfig.me` no longer shows a mainland IP, then retry.

**⑮ WWAN EM7430 cellular: invisible in macOS Network settings, previously treated as undriven
(resolved 2026-12-11)**: not an EFI/kext issue — use the user-space stack from the separate project
**[em7430-macos-cellular](https://github.com/ppphp2218/em7430-macos-cellular)**: confirm WWAN is
enabled in BIOS and the SIM is active → build/install per the project README
(`./build.sh` → `sudo -E ./install-gui.sh`) → connect from the menu-bar app; the MBIM/NCM engine
creates a utun interface plus routes/DNS, and SMS send/receive with notifications is supported.
Default `keep` mode leaves Wi-Fi untouched; use `override` or `standby` to take over the default
route. Note: a user-space stack **will not appear in System Settings › Network**; S3 is unavailable
at firmware level, so reconnect the cellular link after sleep/reboot. Uninstall with
`sudo -E ./install-gui.sh --uninstall` (does not touch the ESP).

**⑯ External HDMI display full of wrong colors (colors scrambled but UI/cursor fine,
resolved 2026-12-11)**: **characterize before acting** — "geometry correct, only colors wrong"
= color-encoding negotiation failure, not a cable-order / resolution / bandwidth /
driver-load problem (those give black screen, no signal, snow, tearing). Root cause: the
monitor EDID advertises YCbCr 4:4:4 + 10bpc + HDMI2.0 (this Redmi Mi Monitor: CTA misc `0xF1`,
VSDB cap `0xB8`, HF-VSDB 600MHz + SCDC), while the WEX TGL TMDS path ① `SetupParams` skips
color-encoding setup ② `getPlatformSupportedPixelEncoding()` still reports `0xf` → AGDP picks
YCbCr, framebuffer is written as RGB → screen-wide color scramble; additionally the TMDS clock
hardcodes `pixel_clock×5` (valid only for 8bpc) and SCDC is never written.

```bash
# Forensics: the hardware EDID the kernel actually read (WEX 0.8.7 diagnostic stream)
ioreg -l -w 0 | grep -E 'TGLWEGPort1DDC|TGLHDMIEDID|TGLHDMIBPortConfig'
# Check the video-input byte (20) and CTA misc: 80/f1 = unsanitized, a2/c1 = sanitized
```

**Fix**: build WhateverXe yourself with
[patches/wex-0.8.7-hdmi-rgb8-edid.patch](../patches/wex-0.8.7-hdmi-rgb8-edid.patch)
(sanitizes the EDID at the `getDDCBlock` layer to 8-bit RGB / ≤340MHz), add
**`-wex-hdmi-rgb8`** to boot-args, and make sure `tgl-hdmi-wiring` is in place
(`TGLHDMIBPortConfig[2]=2` = TMDS, the precondition that fires the sanitize branch —
**both are required**). Acceptance: `TGLHDMIEDIDBase/Extension` modified=1 + DDCBase byte 20
becomes `a2` + CTA misc becomes `c1`.

> ⛔ **Do not waste time on `/Library/Displays/.../Overrides/` system EDID overrides** — tested,
> ineffective. The kernel reads the hardware EDID over GMBus and hands it to AGDP, bypassing
> the user-space layer; the forensic signature is that after installing the override and
> rebooting, `TGLWEGPort1DDCBase` still holds the raw EDID (not one byte changed). Upstream
> issue #284 reached the same conclusion. ⚠️ Trade-off: after the fix, max ~1080p120Hz and no
> HDR (modes above 340MHz are halved and kept); `system_profiler` showing 30-Bit is the
> framebuffer compositing precision, not the 8bpc TMDS on the wire — no contradiction. Also
> distinguish from ⑫ "UI freeze / GPU hang": that one is a version mismatch and the system
> panics; this one only affects external-display colors and the system runs normally.

## Version-Mismatch Deep Dive (ADR-level conclusion)

WhateverXe uses a two-component architecture: "Lilu kernel patch + user-space GPU bundle payload":

```
Kernel layer: WhateverXe.kext (Lilu plugin, 0.8.7) — patches AppleIntelTGLGraphicsFramebuffer behavior
Payload layer: org.b00t0x.WhateverXe.{Sequoia,Common}.pkg → /Library/Extensions/
        AppleIntelTGLCompat.kext 0.8.1
        AppleIntelTGLGraphics/Framebuffer 16.0.32
        GPUBundles/{GL,MTL,VA}Driver.bundle + XeCompilerAdapter + XeOpenCL
```

With the 0.8.7 kernel + 0.4.4 payload combination, kernel/user-space structs disagree on the GPU
submit path → Intel GPU Hang Summary → gpuRestart chain → WindowServer freeze. On 12-10 20:41 the
payload was upgraded to 0.4.6 for pairing and the storm disappeared; the old payload is backed up
at `/Library/Extensions/wex-rollback-20261210_204133/` (receipt records 0.4.4).

## Historical Dead Ends (avoid repeating)

- **Biggest detour**: early touchpad patches were all applied to I2C0/TPD0 (empty bus, no physical
  device) — the nub could be created but `VoodooI2CHIDDevice` instances were always 0. Lesson:
  **forensically establish which device the firmware actually enabled before writing patches**
- AML binary patches cannot overwrite in place (_UID 0x00→0x13 needs 2 bytes), must insert/splice
  and update the header Length + checksum
- The I2PA 72-bit field exceeds ASL's 64-bit limit → custom OperationRegion reading only the
  first 8 bytes
- The Windows main machine could not write the system-disk ESP (kernel write protection); used a
  temporary USB-stick startup.nsh + OpenShell auto-sync scheme as a bridge
- The ESP partition gets auto-unmounted by macOS — mount it before every write
- zsh failing to load watch.so interfered with output → forensic scripts uniformly use
  `bash --noprofile --norc`
- `find -perm +111` is a GNU extension, unsupported by BSD find
- USB-stick space misjudgment: make a full sha manifest first, copy only differing files
- Identify EFI file provenance with `strings` log text, don't guess from file size

## Common Command Quick Reference

```bash
# Mount ESP
osascript -e 'do shell script "diskutil mount disk0s1" with administrator privileges'

# Verify touchpad interrupt mode
ioreg -l -w0 -r -n TPDX | grep -E "Interrupt Mode|gpioPin|i2cAddress|_STA"

# Backlight state
ioreg -l -w0 | grep -iE "WhateverXeBacklight|ApplePanel"

# Kext loading
kextstat | grep -iE "voodoo|whatever|lilu|brightness|intelsst|nvme"

# Half-dead NIC check (is GLANOFF shielding active?)
ioreg -r -n GLAN 2>/dev/null | grep -E "class-code|built-in" ; kextstat | grep -i mausi
# mausi in kextstat but no GLAN in ioreg = shield working; GLAN present + mausi !registered = half-dead (will stall shutdown)

# WhateverXe pairing version check (★ newly required check)
kextstat | grep -i whatever
pkgutil --pkg-info org.b00t0x.WhateverXe.Common

# plist validation
plutil -lint /Volumes/EFI/EFI/OC/config.plist
```

## Disk Swap Migration (SN530, completed)

- Of 24 items only one had to change: NVMeFix.kext Enabled → true (done ✅)
- boot-args / ACPI / quirks / SMBIOS are all storage-independent, zero changes
- The deep-sleep wake problem disappeared automatically with the USB→NVMe migration
- SN530 compatibility: full PCIe 3.0 x4 speed, TRIM Verified, natively recognized by macOS
  without a device-id injection
