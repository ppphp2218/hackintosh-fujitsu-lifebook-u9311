# Fujitsu LIFEBOOK U9311/F (FMVU3403) — OpenCore Hackintosh Configuration

> 中文版本：[README.md](README.md)
>
> Complete OpenCore boot configuration and troubleshooting archive for the Fujitsu LIFEBOOK
> U9311/F (machine code **FMVU3403**, Tiger Lake i5-1145G7 + Iris Xe) running macOS Sequoia.
> Compiled from 30+ debugging stages and 200+ boot trials.

## Documentation

| Document | Contents |
|---|---|
| [docs/HISTORY_EN.md](docs/HISTORY_EN.md) | **Full timeline (11-08 → 12-11)**: symptoms, forensic methods, conclusions and dead ends for every blocker; marks ✅ verified / ⚠️ unverified / ❌ disproved |
| [docs/TROUBLESHOOTING_EN.md](docs/TROUBLESHOOTING_EN.md) | Symptom → diagnosis → fix quick reference (8 firmware traps + 16 symptom entries) |
| [docs/SECURITY_EN.md](docs/SECURITY_EN.md) | Security notes |
| [docs/checksums-manifest.txt](docs/checksums-manifest.txt) | Full SHA-256 manifest of all EFI files |
| [scripts/glan-monitor.sh](scripts/glan-monitor.sh) | Wired LAN / AMT / shutdown-state monitor script |
| [patches/wex-0.8.7-hdmi-rgb8-edid.patch](patches/wex-0.8.7-hdmi-rgb8-edid.patch) | **HDMI color-corruption fix** (WhateverXe 0.8.7 source-level patch; reproduces the self-built kext) |
| [EM7430 cellular driver (separate project)](https://github.com/ppphp2218/em7430-macos-cellular) | User-space WWAN data + SMS stack (✅ working, no EFI/kext changes) |

> Read HISTORY first to locate which stage you are stuck at, then apply the final
> configuration in this README.

## Status Overview

| Item | Status |
|---|---|
| OS | macOS Sequoia 15.8.2 (Build 24H232) ✅ running on real hardware |
| Bootloader | OpenCore **1.0.5 RELEASE** (with OpenRuntime/OpenHfsPlus/ResetNvramEntry; switched from DEBUG as a full set on 12-09) |
| SMBIOS | MacBookPro15,4 |
| Graphics acceleration | Iris Xe QE/CI working, Metal 2 ✅ |
| External display (built-in HDMI) | ✅ working (1920×1080@60Hz, mirroring/extended both fine) — requires the self-built patched WhateverXe, see dedicated section |
| System disk | WDC PC SN530 256G NVMe (migrated from the original USB enclosure test disk) ✅ TRIM working |

## Hardware Specifications

| Component | Model / Spec |
|---|---|
| Machine | Fujitsu LIFEBOOK U9311/F (FMVU3403), 13.3" FHD 1920×1080 |
| CPU | Intel Core i5-1145G7 (Tiger Lake, 4C8T) |
| GPU | Intel Iris Xe (TGL Gen12, DeviceID 0x9a49) |
| Memory | 8 GB LPDDR4X-4267 soldered (Micron) |
| Storage | WDC PC SN530 SDBQNPZ-256G-1016 (M.2 2280, PCIe 3.0 x4, DRAM-less + HMB) |
| WiFi / BT | Intel AX201 (WiFi via ForbiddenItlwm 0.5.1, Bluetooth via IntelBluetoothFirmware stack) |
| Touchpad | Synaptics SYNP1F1 precision touchpad @ I2C3 0x2C + pointing stick (same device, Report ID 2) |
| Audio | Realtek codec (alcid=3) + Intel SST DMIC microphone |
| Camera | Chicony FJ Camera (SunplusIT) |
| WWAN | Sierra Wireless EM7430 (✅ user-space cellular driver installed: data + SMS, see [em7430-macos-cellular](https://github.com/ppphp2218/em7430-macos-cellular)) |
| Fingerprint | NEXT Biometrics NB-2033-U (no macOS driver, non-functional) |
| BIOS | InsydeH2O 2.47 |

## Verified Functionality (tested item by item on real hardware)

✅ Graphics acceleration (QE/CI) ・✅ Brightness slider ・✅ Fn brightness keys ・✅ Touchpad (GPIO interrupt mode, smooth)
✅ Pointing stick ・✅ Keyboard ・✅ WiFi ・✅ Bluetooth ・✅ Microphone ・✅ Speakers/headphones
❌ Sleep (S3) — **unavailable at firmware level (concluded 12-09)**: the InsydeH2O 2.47 is designed
for Modern Standby (S0ix) and has no working S3 resume path — pressing power after sleep = full
reset/reboot (`0x0000001F EFI/Bootrom Failure after last point of entry to sleep`; `Sleep/Wakes
since boot` = 0 on all 12 boots). Same-symptom reports on Acer Swift 3 / Dell Latitude 5320
(both TGL) confirm a platform-wide issue. **Do not keep treating this as a config problem**;
workaround: `pmset` never auto-sleeps (`sleep 0`, screen-off works independently), shut down
when closing the lid. See [docs/HISTORY_EN.md §10](docs/HISTORY_EN.md).
✅ Battery level ・✅ Shutdown (only with the two-layer LAN shielding in place, see ⛔ section) ・✅ NVMe TRIM
✅ WWAN EM7430 cellular data + SMS (user-space solution, see dedicated section below)
✅ External display over built-in HDMI — mirroring / extended desktop / resolution switching all working (see dedicated section below)

❌ Wired Ethernet I219-V — **must be shielded (firmware-level hard rule, confirmed 2026-12-11)**:
this machine's AMT/ME is broken and cannot be disabled in BIOS, permanently holding PHY sideband
authority → IntelMausi can only load in a half-dead state (`!registered`) → no `en1` + **no
power-off on shutdown**. A two-layer shield (SSDT-GLANOFF + `ffffffff` poison) is in place and
shutdown now powers off cleanly. Full causal chain and trigger conditions are in the
[⛔ Wired Ethernet + AMT + shutdown power-off](#-wired-ethernet-unavailable--amt-firmware-defect--shutdown-power-off-failure-u9311f--fmvu3403-firmware-level-hard-limit)
section. Use a USB adapter for wired networking; WiFi is the daily path.

Not passing / unverified: ➖ WWAN and fingerprint after deep-sleep wake (S3 is unavailable at
firmware level, see above); ➖ AirDrop (not supported by ForbiddenItlwm); ➖ Handoff (requires
genuine SMBIOS identity); ➖ Fingerprint NB-2033-U (no macOS driver). WWAN EM7430 cellular is
working — see the dedicated section below.

✅ Apple ID / iCloud sign-in — **configuration is fine, resolved 2026-12-09**: sign-in/registration
failed while on a mainland-China egress IP (7890 proxy off) — App Store `-7048`, registration stuck
at "try again later" with no verification email. Using a clean non-mainland proxy restored it.
The investigation ruled out device attestation (`SignAndAttestation`/`FetchAttestation` succeeded,
`adi.pb` valid), GPU/WebView (Metal working, zero `setGPURole` failures), SMBIOS identity
consistency, MITM/third-party root certificates — every EFI-side factor. **Conclusion: this is
Apple's risk control against mainland IPs, not a hackintosh config issue — check egress IP first,
do not touch config/kext/GPU.** See [docs/TROUBLESHOOTING_EN.md §14](docs/TROUBLESHOOTING_EN.md).

## WWAN EM7430 Cellular (✅ working via user-space stack)

The EM7430 works on macOS through the separate project
**[em7430-macos-cellular](https://github.com/ppphp2218/em7430-macos-cellular)**: after USB
enumeration, a libusb-based MBIM/NCM engine brings up a utun interface and installs routes/DNS.
A menu-bar app connects/disconnects with one click and shows operator, signal, APN and IP;
SIM SMS reading, sending, notifications and export are also supported. Tested SIM: China Unicom
(APN `3gnet`); modem USB ID `1199:9077` (DOCOMO PRI firmware).

- **Prerequisites**: WWAN enabled in BIOS and an active SIM; **no EFI / kext / boot-args changes**.
- **Install**: see the project README (`./build.sh` → `sudo -E ./install-gui.sh`); uninstall with
  `sudo -E ./install-gui.sh --uninstall`, which does not touch the ESP.
- **Routing modes**: `keep` (default, leaves Wi-Fi alone) / `override` (takes over the default
  route) / `standby` (takes over when Wi-Fi drops) / `net:CIDR` (selected networks only).
- **Limitations**: this is a **user-space stack** — it does not appear in System Settings › Network
  (not an Apple-native WWAN driver, no CoreTelephony integration) and needs root to create utun.
  On this machine S3 is unavailable at firmware level; reconnect the cellular link after
  sleep/reboot.

## External Display over HDMI (✅ fixed and working — requires self-built patched WhateverXe)

Connecting a monitor to the built-in HDMI port (tested with a Redmi **Mi Monitor XMI3002**,
VendorID `0x61A9` / ProductID `0x3002`) produced a **screen full of wrong colors**: the UI
layout, text and mouse cursor all rendered perfectly — only the colors were scrambled.
This is the classic signature of "link is up, color encoding is wrong" — **not** a
cable/resolution/driver-loading problem.

**Root cause (confirmed by disassembly of `AppleIntelTGLGraphicsFramebuffer` in upstream
WhateverXe issue #268)**:

| # | Defect | Consequence |
|---|---|---|
| 1 | `SetupParams` **skips** color depth / encoding / colorimetry setup when `config[2]==2` (TMDS) | Framebuffer written as RGB while the sink decodes as YCbCr → screen-wide hue scrambling |
| 2 | `getPlatformSupportedPixelEncoding()` still reports `0xf` (everything supported) | AGDP confidently picks YCbCr 4:4:4 / 10bpc, compounding with #1 |
| 3 | HDMI TMDS clock calculator hardcodes `pixel_clock × 5` (only valid for 8bpc) | PLL mismatch at 10bpc (observed: `linkSymbolClock=0`) |
| 4 | Driver never writes SCDC (`0x54`/`0xA8`) | Modes >340MHz cannot be scrambled; HDMI 2.0 high-refresh always fails |

And the monitor's EDID advertises **all** of those capabilities: CTA misc `0xF1`
(YCbCr 4:4:4 + 4:2:2), HDMI VSDB `0xB8` (30/36-bit + Y444), HF-VSDB (600MHz + SCDC present).

**Fix = "talk down" those capabilities at the kernel layer where the EDID is read**: port
`HDMIEDID::sanitizeBlock` from the upstream `fix/hdmi-8bit-rgb-edid` branch, hook
`AppleIntelPort::getDDCBlock`, and sanitize the TMDS port's EDID to **8-bit RGB, ≤340MHz**
(DTDs above 340MHz are halved and kept, so 1080p100/120Hz remain available). Gated behind
the new boot-arg **`-wex-hdmi-rgb8`**; without it behavior is identical to stock.

**Prerequisite (easy to miss)**: the sanitize branch only fires when `cfg[2]==2` (TMDS),
which comes from the `tgl-hdmi-wiring` DeviceProperties injection configuring the DDI as
TMDS — verified by `TGLHDMIBPortConfig` dword #3 = `2`. **These two go together;
neither works alone.**

> ⛔ **Do NOT bother with `/Library/Displays/Contents/Resources/Overrides/` system EDID
> overrides** — tested, does not work. The kernel reads the monitor's hardware EDID
> directly over GMBus via `getDDCBlock` and hands it to AGDP, completely bypassing the
> WindowServer-level override. Evidence: after installing the override and rebooting,
> `TGLWEGPort1DDCBase` still contained the raw EDID (video input `0x80`, CTA misc `0xF1`).
> Upstream issue #284 (same 8086:9A49 + WEX 0.8.7 + Xiaomi monitor) reached the same conclusion.

**How to build it yourself** (the `WhateverXe.kext` in this repo's EFI is exactly this
build, sha256 `4ab011423664aab514d1c605cd44664d80a77099e75aa2bc22a367db999e98b6`):

```bash
# Requires Xcode Command Line Tools (build uses xcrun clang++)
curl -L -o wx-main.tar.gz https://codeload.github.com/b00t0x/WhateverXe/tar.gz/refs/heads/main
tar xzf wx-main.tar.gz && cd WhateverXe-main
patch -p1 < /path/to/patches/wex-0.8.7-hdmi-rgb8-edid.patch     # patch from this repo
# MacKernelSDK — note: raw.githubusercontent.com / objects.githubusercontent.com often
# time out from mainland China; use codeload.github.com source tarballs instead of release zips
curl -L -o MacKernelSDK.tar.gz https://codeload.github.com/acidanthera/MacKernelSDK/tar.gz/refs/heads/master
tar xzf MacKernelSDK.tar.gz && mv MacKernelSDK-master MacKernelSDK
# Assemble Lilu 1.7.2 source tree into release-zip layout (MUST use cp -RL to
# dereference symlinks, otherwise Headers/hde64.h etc. break: file not found)
#   → Lilu.kext/Contents/Resources/{Headers,Library}
python3 tools/build.py --release     # output in build/
python3 tools/test.py                # regression: 228 passed / 0 failed
```

**Acceptance evidence** (after reboot with the monitor attached, no sudo needed):

```bash
ioreg -l -w 0 | grep -E 'TGLHDMIEDID|TGLWEGPort1DDC|TGLHDMIBPortConfig'
```

| Check | Meaning | Measured |
|---|---|---|
| `TGLHDMIEDIDBase` = `{1,1,1,1}` | Sanitize branch fired, modified=1 | ✅ |
| `TGLHDMIEDIDExtension` = `{1,2,1,1}` | Extension block sanitized too | ✅ |
| `TGLWEGPort1DDCBase` byte 20 | video input `80` → **`a2`** (EDID 1.4 / digital / 8bpc) | ✅ |
| `TGLWEGPort1DDCExtension` CTA misc | `f1` → **`c1`** (YCbCr bits cleared) | ✅ |
| Range Limits max pixel clock | Clamped to **340MHz** (`0x22`×10) | ✅ |
| `TGLHDMIBPortConfig[2]` | = `2` (TMDS — patch precondition) | ✅ |
| `system_profiler SPDisplaysDataType` | Mi Monitor `Online: Yes`, 1920×1080@60Hz | ✅ |

**Known trade-offs**: after sanitization the monitor runs at RGB 8-bit; native modes above
340MHz (this panel's 495MHz/1080p200Hz and 581MHz/1080p240Hz) are halved to 100/120Hz, so
**max usable refresh is ~120Hz and HDR is unavailable**. This is the correct compromise
given the TGL TMDS path's missing SCDC/10bpc support — correct colors or high refresh,
not both, for now.

Full investigation, forensic data and dead ends: [docs/HISTORY_EN.md §10](docs/HISTORY_EN.md);
quick reference: [docs/TROUBLESHOOTING_EN.md §⑯](docs/TROUBLESHOOTING_EN.md).

## Current boot-args (each has a purpose — do not delete)

```
-allow3d -disablegfxfirmware -wex-tgl-edp-keep alcid=3 alcverbs=1
-sstdmiclayout=1 -btleadv debug=0x100 keepsyms=1 -wex-blfix -wex-hdmi-rgb8
```

| Flag | Purpose | If removed |
|---|---|---|
| `-allow3d` | Enables 3D acceleration (required on TGL) | Garbled display / no acceleration |
| `-disablegfxfirmware` | Disables GuC/HuC firmware loading | Hangs on TGL if loaded |
| `-wex-tgl-edp-keep` | Keeps the TGL eDP link up | Internal panel gets disconnected during backlight init |
| `alcid=3` | AppleALC layout | No audio |
| `alcverbs=1` | Verb injection | Wrong pin configuration |
| `-sstdmiclayout=1` | SST DMIC layout | **No microphone (easy to miss)** |
| `-btleadv` | BLE advertising fix | Bluetooth pairing broken on Sequoia |
| `debug=0x100` | Halt on kernel panic (kept for post-mortem capture) | **Do not remove** — without it the panic does not halt and is hard to diagnose; OC-level logging is separately disabled via config `Target=0`, these are not the same thing |
| `keepsyms=1` | Keep symbols on panic | **Do not remove** — crash logs cannot be symbolicated |
| `-wex-blfix` | WhateverXe backlight fix | **Brightness slider greys out instantly, no substitute** |
| `-wex-hdmi-rgb8` | **Self-built patch only**: sanitizes the HDMI TMDS port's EDID at the `getDDCBlock` layer to 8-bit RGB / ≤340MHz | **Screen-wide color corruption on external HDMI display** (see dedicated section above); ⚠️ no effect on stock WhateverXe — requires the patched kext |

⚠️ **Removed — do not add back**: `-vi2c-force-polling` — a crutch from the I2C0/TPD0 era that
pins the touchpad to a 8 ms polling loop and stutters. With it removed, VoodooI2C uses GPIO
interrupts and falls back to polling automatically if registration fails.

## EFI Directory Structure

```
EFI/
├── BOOT/BOOTx64.efi          # Bootstrap (49KB, points to OC)
├── FUJITSU/EVTE/UISMIDC-DATA.BIN   # Fujitsu firmware-supplied file (do not touch)
└── OC/
    ├── OpenCore.efi
    ├── config.plist            # ★ the only active configuration
    ├── ACPI/                    # 11 enabled tables (see below)
    ├── Kexts/                   # 26 enabled kext entries incl. sub-plugins (see below)
    ├── Drivers/                 # OpenRuntime / OpenHfsPlus / ResetNvramEntry
    ├── Tools/                   # OpenShell (the only one)
    └── Resources/Font/          # OC theme font
```

## ACPI Tables (11 enabled)

| Table | Purpose |
|---|---|
| DSDT.aml (modified) | Stock DSDT + minimal binary patches (I2C0.TPD0._INI always-true branch, 19 × SRXO→Noop, _STA always 0x0F) |
| SSDT-PLUG.aml | CPU power management (XCPM) |
| SSDT-EC-USBX-PC00.aml | Fake EC + USB power properties (PC00 variant) |
| SSDT-AWAC.aml | Disable AWAC clock (required on TGL) |
| SSDT-XOSI.aml | `_OSI` spoof as Windows 2015 → OSYS=0x7DF → touchpad takes the GpioInt branch |
| SSDT-S5USB2.aml | S5 shutdown PME off + `_PTS` proxy (critical for clean shutdown) |
| SSDT-GPRW.aml | Restricts the minimum sleep state to prevent instant wake |
| SSDT-PNLF-TGL.aml | Brightness device, **_UID=0x13** (prerequisite for WhateverXe brightness-curve injection) |
| SSDT-TPDIAG.aml | Diagnostic table (mission accomplished, can be disabled) |
| SSDT-TPAD3.aml | ★ Core touchpad fix: creates a new TPDX on I2C3 (static `_HID=PNP0C50` + GpioInt pin 330) |
| SSDT-GLANOFF.aml | ★ Shields wired NIC I219-LM: `_SB.PC00.GLAN._STA=0` under macOS. **Dual role**: prevents AMT/ME PHY-authority initialization hangs AND is **part of the shutdown power-off fix** (12-11 experiment: lifting the shield leaves IntelMausi half-dead, which stalls shutdown → no power-off). Must be paired with the DeviceProperties `ffffffff` poison; neither alone is enough |

## Kexts (25 enabled)

Lilu 1.7.2 → CpuTscSync 1.1.2 → VirtualSMC 1.3.8 → SMCProcessor → ECEnabler →
SMCBatteryManager → WhateverXe 0.8.7 (**self-built modified: blfix + HDMI RGB8 EDID sanitizer**,
see [patches/](patches/wex-0.8.7-hdmi-rgb8-edid.patch)) → BrightnessKeys 1.0.3 →
AMFIAnchor 0.1.2 + Injector → AppleALC 1.9.8 → IntelSSTDMIC 1.0.4 → IntelMausi 1.0.8 →
IntelBluetoothFirmware 2.5.4 → BlueToolFixup 2.7.3 → BTLEAdvFixup-Sequoia 0.9.11 →
ForbiddenItlwm 0.5.1 (**not** itlwm/AirportItlwm — the three are mutually exclusive) →
VoodooPS2Controller 2.3.7 → VoodooI2C 2.9.1 (GPIO/Services/Input plug-ins load before the main
kext) + VoodooI2CHID 1.0 → XHCI-unsupported 0.9.2 → NVMeFix 1.1.3 (enabled after the SN530 swap)

See [docs/TROUBLESHOOTING_EN.md](docs/TROUBLESHOOTING_EN.md) for detailed load-order
requirements and the disable list.

## ⛔ Wired Ethernet Unavailable + AMT Firmware Defect + Shutdown Power-Off Failure (U9311/F · FMVU3403 firmware-level hard limit)

**These three are one causal chain. This is the most important section in the repository —
read it before touching any network configuration.**

### 1. This machine's AMT is broken and cannot be disabled

In the U9311/F (FMVU3403) InsydeH2O 2.47 firmware, Intel AMT/ME is **broken and impossible to
turn off**:

- There is **no** AMT/ME switch anywhere in BIOS setup (no MEBx entry; confirmed by traversing
  the BIOS menus)
- AMT side-channel devices are present and active in ioreg: IMEI@16 (8086:**a0e0**, HECI1) +
  8086:**a0e3** (AMT side channel)
- A normal machine could disable AMT in BIOS / ME via MEBx, or hide the device outright; this
  machine offers neither path
- Conclusion: **AMT/ME permanently holds I219-V PHY sideband authority, which cannot be
  worked around from macOS**

### 2. Why the wired NIC I219-V is unusable (not a driver problem)

The I219-V is an integrated PHY (PHY registers are not in the NIC BAR, they go over the
sideband channel). While AMT/ME holds PHY sideband authority, a macOS-side driver cannot
obtain permission to initialize the PHY:

```
IntelMausi loads → IOConfigThread spins waiting for PHY authority 70 times, then gives up
→ driver stuck half-dead at !registered (kext present, but not registered as a network service)
→ en1 never appears, no response to plugging in a cable
```

Measured evidence (2026-12-11): with all shielding lifted, IntelMausi 1.0.8 loaded successfully
and GLAN resumed its true identity (8086:15fb), but stayed `!registered` to the end and `en1`
never appeared. **This is not IntelMausi's fault — PHY authority is locked at firmware level
by AMT.**

### 3. What causes no power-off on shutdown (fan keeps spinning)

**Trigger: as long as IntelMausi remains in memory half-dead (`!registered`), shutdown stalls.**

| System state | Shutdown result | Reason |
|---|---|---|
| GLAN two-layer shield (this project's default) | ✅ clean power-off | IntelMausi never loads, nothing hanging |
| Shield lifted, cable plugged in or not | ❌ no power-off, fan spins on | The half-dead driver cannot complete its shutdown cleanup, stalls the whole power-down, SMC finally force-cuts power (cause=5) |

Mechanism: macOS shutdown requires all loaded kexts to finish `terminate` cleanup; the
half-dead driver's cleanup never completes, so after the watchdog times out SMC force-cuts
power (black screen followed by ~1–2 minutes of fan spin). Diagnostic signature:
`/Library/Logs/DiagnosticReports/shutdown_stall_*` (thread 101 of IntelMausi sampled stuck in
a kernel wait).

### 4. Shielding (implemented in this project — both layers required)

1. **SSDT-GLANOFF.aml**: `_SB.PC00.GLAN._STA=0` under macOS (hides the device at ACPI level)
2. **DeviceProperties poison**: inject class/device/vendor-id = `ffffffff` on `Pci(0x1f,0x6)`
   (spoofed identity, belt-and-braces)

Neither layer is sufficient alone (sequential experiment: with only the ACPI layer lifted, the
poison still blocks driver matching). Use a **USB gigabit adapter** for wired networking; daily
connectivity is WiFi (AX201 + ForbiddenItlwm working).

> ⚠️ Historical note: the original reason for shielding was "plugging in a cable freezes the
> machine", which the 2026-12-11 investigation proved was caused by a WhateverXe version
> mismatch (see next section) — **the NIC itself is innocent** — but lifting the shield exposed
> the real AMT/PHY/shutdown defect described above, so the shield must stay; only the reason
> changed.

## WhateverXe Kernel/Payload Version Pairing (★ newest trap, investigated 2026-12-10)

**This is the most recent and most insidious trap in this project.** Symptom: the system boots
and works, but the UI intermittently freezes, GPU hang → gpuRestart storm → full-screen freeze.
Kernel panics report the AppleIntelTGLGraphics family and are easily misread as "the graphics
driver itself is broken".

Root cause: **version mismatch between the kernel-side WhateverXe.kext 0.8.7 and the user-space
driver payload** (`org.b00t0x.WhateverXe` pkg installing AppleIntelTGLGraphicsFramebuffer 16.0.32
and other GPUBundles) — 12-07 installed a 0.4.4 payload that did not match the 0.8.7 kernel; the
kernel and user-space structures disagreed on the GPU submit path, triggering Intel GPU hangs and
freeze panics.

Fix (2026-12-10 20:41): pkgutil showed the payload upgraded to **0.4.6**, paired with kernel
0.8.7; a complete rollback copy of the old 0.4.4 payload is at
`/Library/Extensions/wex-rollback-20261210_204133/`. The gpuRestart storm disappeared after
the upgrade.

> Lesson: the modified WhateverXe kernel kext and user-space Graphics pkg **must be upgraded
> together**. When chasing "UI freeze / garbled-screen panic", check the kernel version with
> `kextstat | grep -i whatever` first, then the payload with
> `pkgutil --pkg-info org.b00t0x.WhateverXe.Common` — a mismatch is the culprit.

> 📌 Added 2026-12-11: the current kernel kext is a **self-built patched build** (HDMI RGB8
> EDID sanitizer, see the external-display section above). Its version number is still
> **0.8.7** and it is compatible with the already-paired user-space payload **0.4.6** — no
> need to reinstall the Graphics pkg. `AppleIntelTGLCompat.kext` was not modified (still 0.8.1).
> Tell the two "garbled screen" cases apart: a **version mismatch** means UI freeze plus GPU
> hang panics; **HDMI color-encoding failure** means scrambled colors only on the external
> display while the system runs normally — do not go re-flashing the payload for the latter.

## Booter/Kernel/UEFI Quirks (derived by bisection — do not change)

**Booter (ExitBootServices hang fix)**: AvoidRuntimeDefrag + DevirtualiseMmio +
EnableSafeModeSlide + ProtectUefiServices + ProvideCustomSlide + RebuildAppleMemoryMap +
SyncRuntimePermissions — all true

**Kernel**: AppleXcpmCfgLock, AppleXcpmExtraMsrs, DisableIoMapper, DisableLinkeditJettison,
PanicNoKextDump, PowerTimeoutKernelPanic = true; SetApfsTrimTimeout=-1

**UEFI**: IgnoreInvalidFlexRatio, ReleaseUsbOwnership, RequestBootVarRouting, UnblockFsConnect = true

**Misc/Security**: SecureBootModel=Disabled, ScanPolicy=0, AllowSetDefault=true

## SMBIOS

MacBookPro15,4 (Coffee Lake — CPU topology matches i5-1145G7 well; do not switch to 16,2 Ice
Lake, which introduced extra graphics/power problems in testing). **The three identifiers in
this repository are placeholders (`CHANGEME-SERIAL`, etc.)**. Before using this config, generate
your own identifiers with [GenSMBIOS](https://github.com/corpnewt/GenSMBIOS) and fill in
`PlatformInfo → Generic` in config.plist; otherwise iMessage/Handoff will not work and you may
collide with others using this repository.

## Credits

- [Acidanthera](https://github.com/acidanthera) — OpenCore / Lilu / VirtualSMC / AppleALC / WhateverGreen*
- [b00t0x](https://github.com/b00t0x/WhateverXe) — TGL Iris Xe graphics support core
- [xtadg](https://github.com/xtadg) — `HDMIEDID::sanitizeBlock` from the WhateverXe `fix/hdmi-8bit-rgb-edid` branch, the source of this machine's HDMI color-corruption fix (see [patches/](patches/) and upstream issue #268)
- [1Revenger](https://github.com/1Revenger) — IntelSSTDMIC
- [zxystd](https://github.com/zxystd) — IntelBluetoothFirmware / itlwm family
- [VoodooI2C](https://github.com/VoodooI2C/VoodooI2C) — touchpad foundation
- ArchWiki — Fujitsu LIFEBOOK U9311 (FMVU3403) VDDE known-issue notes

## License

Documentation in this project is released under [CC BY-NC-SA 4.0](LICENSE) (Creative Commons
Attribution-NonCommercial-ShareAlike); third-party kext/EFI binary copyrights in the EFI folder
remain with their respective upstream projects; they are archived here solely as configuration
records for a personal device.
