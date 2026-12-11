# Full Timeline (2026-10-19 → 2026-12-11) — LIFEBOOK U9311/F (FMVU3403)

> 中文版本：[HISTORY.md](HISTORY.md)
>
> This document supplies the "process" missing from the README: **symptom → forensic method →
> conclusion → config change** for every blocker, plus the dead ends. The README records the
> final state; this document records how it got there.
> Evidence grading: **✅ verified on real hardware** ｜ **⚠️ inferred / not re-verified** ｜
> **❌ disproved, do not retry**

---

## 0. One-Page Overview

| Stage | Time | Goal | Blocker | Conclusion | Status |
|---|---|---|---|---|---|
| 0 | 10-19 ~ 11-08 | Decide whether the project was viable | `EXITBS:START` dead end, no successful case on this model | Project archived; restarted 11-08 because WhateverXe went open source | ⚠️ once archived |
| 1 | 11-08 ~ 11-09 | Restart, get past the bootloader | `EXITBS:START` hang | 7 Booter Quirks + `Cpuid1Data` correction | ✅ |
| 2 | 11-09 ~ 11-13 | Get into the installer | Apple forbidden symbols | SMBIOS into whitelist, finally settled on 15,4 | ✅ |
| 3 | 11-15 ~ 11-17 | Light up the internal display | Progress bar stuck halfway / silent `CoreAnalyticsHub` | ❌ judged a "hard ceiling" at the time, **actually DSDT load aborted** | misjudgment |
| 4 | **12-05** | Find the real blocker | `cpus` / `pci` / `CoreAnalyticsHub` | ★ **conditional `PCHS` block + unconditional `Scope(HS09)` in DSDT → whole-table abort → 7-table cascade failure** | ✅ settled |
| 5 | 12-06 | Get macOS running | Ordered shutdown 67 s after boot | All config hypotheses eliminated → stop blind editing, switch to forensics | ✅ passed |
| 6 | 12-06 | Trackpad / shutdown / SMBIOS | VoodooI2C does not recognize TGL-LP PCI ID; `_PTS` patch hit the wrong object | Switch to master build + opcode-precise patch | ✅ |
| 7 | 12-06 evening | Fix FACP S0ix alongside | Apple logo → black screen → reboot | **Loading FACP via ACPI Add = dual-table crash** | ❌ approach voided |
| 8 | 12-07 00~03 | Preserve the fixes | Froze after redoing SSDTs | Byte-for-byte DSDT restoration + ESP write protection | ✅ |
| 9 | 12-08 ~ 12-11 | Stable operation | GPU hang, wired NIC, no power-off on shutdown, S3 sleep | Payload pairing, GLAN two-layer shield, AMT conclusion, S3 = firmware-level unavailable | ✅ |
| 10 | 12-11 | WWAN EM7430 cellular working | User-space stack (no EFI/kext changes) | [em7430-macos-cellular](https://github.com/ppphp2218/em7430-macos-cellular): MBIM/NCM data + SMS | ✅ |
| 11 | 12-11 | **External HDMI display full of wrong colors** | Monitor advertises YCbCr/10bpc, WEX TGL TMDS path sets no color encoding; system override bypassed by the kernel | Self-built patch sanitizes the EDID at the `getDDCBlock` layer (8-bit RGB ≤340MHz) + `-wex-hdmi-rgb8`; mirroring/extended/resolution all fine | ✅ |

> **Causality in one line**: the "stuck halfway" throughout November was neither graphics nor
> kext count — it was **the stock DSDT aborting its own load**; only after the 12-05 DSDT fix
> could macOS boot, giving meaning to every hardware fix afterward.

---

## 1. Stage 0: Archiving and Restarting the Project (10-19 ~ 11-08)

- **10-19**: Defeated by the `EXITBS.START` dead end (**even a bare boot with zero kexts hung**)
  and finding no success case for this model anywhere online, judged "infeasible under local
  conditions" and **archived the project**.
- **10-19 ~ 11-07**: No progress records.
- **11-08**: `WhateverXe` went open source (supports `9A49`, exactly this machine's Iris Xe) →
  re-ran feasibility → **conditional restart**, first step Level 0 = Linux Live USB control
  (zero risk, prove the hardware can run at all).
- Restart rationale: `EXITBS` happens before the kernel and graphics drivers load afterward,
  so **a graphics driver cannot fix an EBS dead end**; the genuinely untried new variable was the
  **macOS major version** (different versions handle boot.efi memory maps differently).
- ⚠️ Details of the 10-19 archive decision and 11-08 assessment are in the work logs of those
  days; there is another gap 11-17 ~ 12-04 (see §11).

---

## 2. Restart and Getting Past the Bootloader (11-08 ~ 11-09)

### Execution order after restart
- Follow §1's conclusion: EBS cannot be fixed by graphics, so try "different macOS version +
  Booter Quirks" together.
- Order: first **Level 0 = Linux Live USB control** (zero risk; only if Linux passes does the
  hardware prove sound), then OC 1.0.9 + Sequoia/Tahoe retest.

### Getting past the bootloader
- **Booter Quirks bisection** (change one item at a time) showed all 7 must be on:
  `AvoidRuntimeDefrag` + `DevirtualiseMmio` + `EnableSafeModeSlide` + `ProtectUefiServices` +
  `ProvideCustomSlide` + `RebuildAppleMemoryMap` + `SyncRuntimePermissions`.
  ✅ verified on hardware; carried forward in all later versions.
- **`Cpuid1Data` was wrong**: early value was the nonstandard `A0 6E 07 00`; changing to the
  Ice Lake standard **`E5 06 07 00`** got past it. ✅ verified at the time (final config is
  authoritative: `EFI/OC/config.plist`).
- `PCI (build...)` hang: wall-to-wall OEM `AE_NOT_FOUND` is noise; the real cause was an old
  kext/quirk combination; reducing to **4 kexts + 6 quirks** got past. ✅

> Lesson: no output after `EXITBS` ≠ kernel crash. First confirm whether control was actually
> handed to the kernel before choosing a direction.

---

## 3. Getting into the Installer: Apple Forbidden Symbols (11-09 ~ 11-13)

- Root cause: the SMBIOS model was not in the target OS's `PlatformSupport.plist` whitelist
  (Tahoe 26 was being tried at the time; `MacBookPro16,3` was not listed).
- Fix: switch to a whitelisted model; the Sequoia route finally settled on **MacBookPro15,4**.
- ⚠️ README explicitly says "do not switch to 16,2 Ice Lake" — conclusion from a later
  regression experiment.

---

## 4. The "Ceiling" Misjudgment: CoreAnalyticsHub (11-15 ~ 11-17)

> This section is a **cautionary tale**: a symptom was mistaken for a conclusion, and the real
> root cause was found a month later.

### Symptoms (same machine, changing log parameters changed the stopping point)
```
CoreAnalyticsHub start completed ──io=0xff──▶ cpus ──▶ PCI (build...)
        ──io=0xff + WEX/AMFIPass──▶ IOResources: family specific matching fails (scrolls)
        ──▶ config: terminating
```

| Parameter combo | Last line | Interpretation at the time |
|---|---|---|
| no `-v` | ~halfway on progress bar (moved very slowly then stopped) | User's everyday symptom |
| `-v debug=0x100 msgbuf=1048576` | silence 90 min after `CoreAnalyticsHub start completed` | early IOKit service registration |
| `debug=0x12a io=0x40` | back to `cpus` / `pci (build...)` | insufficient log volume |
| `debug=0x12a io=0xff` + WEX + AMFIPass | past CoreAnalyticsHub, past cpus, all `IOAccelerator`/`IOFB` started | "furthest progress" |

**Key insight**: the full IOKit output from `io=0xff` is itself a timing variable, not just
"seeing more information", so "it got better after adding flag X" cannot be attributed to
that flag.

### The wrong conclusion on 11-16 (document 19)
"No serial port / no second Mac for kdp / no NMI ⇒ diagnostic means exhausted ⇒ **CoreAnalyticsHub
is the ceiling**; stop changing config, stop producing configs for the user to reboot-test."

**The one thing done right**: it had already ruled out "WEX causes the stop" — neither Recovery
nor the full installer contains WEX yet both hung at the same point, proving the blocker sat
below the driver layer. ✅ This judgment was later confirmed correct.

### The suboptimal conclusion on 11-17 (document 27)
Attributed the `cpus` hang to "DSDT uses legacy `Processor(PR00)`, SSDT declares External with
`DeviceObj`, type mismatch". Half-right (it did point at DSDT) but **not the abort point** —
12-05 evidence shows DSDT had already aborted *before* PR00 (line 27591), so PR00 was never
created. ⚠️ Downgraded to "a past misjudgment".

### Three conditions actually relevant to lighting the internal display (unrelated to DSDT)
1. WhateverXe kernel kext and user-space Graphics payload **paired** (see §10);
2. `-wex-tgl-edp-keep` keeps the TGL eDP link up so the panel is not disconnected during
   backlight init;
3. `-allow3d -disablegfxfirmware` (required on TGL). ✅

### External factors ruled out in the same period (11-15 ~ 11-16)

| Method | Result | Value |
|---|---|---|
| **Ubuntu Live USB forensics** | PCI device tree, CPU topology, MMIO all normal | ✅ ruled out hardware fault, locked "problem is in ACPI table / firmware interaction" |
| GFX0 isolation test (disable graphics injections) | Stopping point unchanged | ✅ proved blocker precedes graphics driver (consistent with document 19) |
| **VDDE display-voltage bug** (`IgfxSsdt` branch) | ACPI Patch `935644444501 → …02` disables VDDE handling (known Fujitsu LIFEBOOK U9311 / FMVU3403 issue on ArchWiki) | ✅ retained in final config |
| Serial kernel debugging (scheme 24) | No usable serial output on this machine | ❌ method unavailable, had to rely on frame-by-frame OCR |

> The "Ubuntu runs" item is crucial: it thoroughly rules out "broken hardware" and explains why every
> later lead pointed at DSDT/ACPI content — closing the loop with §5.

### Dead ends (❌ do not retry)
- **Assuming the installer must have graphics acceleration**: OC cannot inject the graphics stack
  into System KC, but **the installer shows a UI without acceleration**. This wrong inference
  produced the false conclusion "must pre-install to an external disk", wasting a lot of time.
- **Direct `dd` extraction of `SharedSupport.dmg`**: none of 70 RAW chunks satisfied
  `out_off == comp_off`, ZERO chunks are skipped, must rebuild segment by segment from blkx. ❌
- **ESXi stepping-stone route** (R720 / Monterey 12.7.6 / VMDK write-back): media and write-back
  script both completed, but direct install worked first — **not adopted overall**. ❌

---

## 5. ★ Early DSDT Load Abort: The Real Root Cause of `cpus`/`pci`/`CoreAnalyticsHub` (12-05)

> This section is the **hub** of the whole timeline. The "stuck halfway" of the previous month
> is fully explained by it.

### 5.1 Background

- On 11-16 it was judged a "ceiling"; project stalled after 11-17 (⚠️ no records 11-17~12-04,
  inferred as paused).
- 12-05 restarted the investigation, target rolled back from "light up the internal display" to
  something more basic: **first make the ACPI namespace complete**.
- The puzzle at the time: OC layer all green (DEBUG no substantive errors, ocvalidate PASS),
  kext injection all `Success`, but the kernel halted at `cpus` / `pci` — meaning **the problem
  is in the ACPI table contents themselves, not the bootloader**.

### 5.2 Symptoms (reproducible diagnostic signals)

Key lines captured by frame-by-frame OCR (videos 37263 / 37268 etc.):

```
ACPI: DSDT 0x000000003C841000 059133 (v02 FUJ FJNB2E2 ...)   ← table was indeed loaded by OC
[\_SB_.PC00.XHCI.RHUB.HS09] Namespace lookup failure, AE_NOT_FOUND (20160930/dswload-292)
7 table load failures, 18 successful                          ← 7 tables failed
... Registering: .../cpus                                     ← stuck here
```

Three readable signals:
1. **`HS09 ... AE_NOT_FOUND (dswload-292)`** — `dswload` = **first pass load**, not runtime;
2. **`table load failures = 7`** — not a single-table problem, a cascade;
3. **Stuck at `cpus` / `pci`** — inevitable result of an incomplete CPU/PCI namespace.

### 5.3 Investigation (four progressive rounds, each corrected by hardware results)

**Round 1 (doc 29): rule out the "forward reference" hypothesis**
- Confirmed the PCI root is `Device(PC00)` (DSDT line 6334, `_HID=PNP0A08` @6336);
  stock DSDT has **`PCI0` zero times**, `PC00` 1260 times.
- Of 343 Externals, 66 forward references are **all inside Methods** (resolved at execution,
  not load time); top level consists of 4-space-indented statements, Scopes are all
  **backward references**, no Alias, no top-level value reads.
  ⇒ **DSDT did not die of forward references**.
- But DSDT genuinely **failed to create key objects**: after removing the PR patch, CpuSsdt still
  reported `\_SB.PR00 not found`, and PR00 is at line 27591 — only possible if **DSDT aborted
  before PR00**.
- Cascade chain closed:
  `DSDT partial failure → PR00/GFX0 not created → CpuSsdt/IgfxSsdt fail → DD1F not created →
  Win8Ssdt fails → 7 tables fail → PCI enumeration fails → stuck at cpus`
- ⚠️ The exact abort line was still unknown.

**Round 2 (doc 30): locate the `PCHS` conditional definition block**
- DSDT contains a **module-level `If`** (executed immediately at table load):

```asl
Name (PNVB, 0x43EC3298)                    // 16-bit field at physical memory
OperationRegion (PNVA, SystemMemory, PNVB, PNVL)
Field (PNVA, ...) { PCHS, 16, ... }

If (((PCHS == PCHL) || (PCHS == PCHH)))    // line 10665, PCHL=2, PCHH=1
{
    Scope (_SB.PC00.XHCI.RHUB)
    {
        Device (HS09) {...}  Device (HS10) {...}  Device (HS11) {...}
        Device (HS12) {...}  Device (USR1) {...}  Device (USR2) {...}
    }
}

Scope (_SB.PC00.XHCI.RHUB.HS09) {...}      // line 23892, unconditional reference
```

- Under macOS `PCHS` reads **0** from physical memory `0x43EC3298` (NVS page not reserved)
  → condition false → HS09/10/11/12/USR1/USR2 **all skipped** → execution reaches the
  unconditional `Scope(HS09)` at line 23892 → `AE_NOT_FOUND` → **whole DSDT load aborts**.
- Full scan confirms: **this is the only "conditional definition + unconditional top-level Scope
  reference" pair**. HS01-08, SS01-06, THC0/1, I2C5, PEG0.PEGP are all unconditionally defined
  and safe; HS13/14, SS07-10 are in another conditional block but have no unconditional
  references, and this PCH-LP machine should not have them anyway.
- First fix attempt: iasl changed to `If (One)` and recompiled → 363749 B, but **still hung
  in testing** (two boots at 18:55/18:56).

**Round 3 (doc 31): one-byte equal-length patch to make the condition always true**
- Abandoned recompilation (changes Externals/layout; old ACPICA refused INTL table headers),
  use **equal-length patch on stock AML** instead:
  - offset 46594 (0xB602) `A0 4E 08` + 19-byte predicate;
  - change only `PCHL` (`50 43 48 **4C**`) to `PCHS` (`50 43 48 **53**`) → `PCHS == PCHS`
    **always true**;
  - recompute checksum `0xBB → 0xB4`; **only 2 bytes differ in the whole table**, length
    unchanged at 364851.
- **Hardware result: still hung.** Frame-by-frame evidence from video 37263: `ACPI: DSDT ...
  059133 (v02 FUJ FJNB2E2)` proves the bytefix was loaded, yet `HS09 ... AE_NOT_FOUND
  (dswload-292)` and `7 table load failures` were byte-for-byte unchanged.

**Round 4 (doc 32): conclusion — ACPICA is two-pass; objects inside `If` never make pass one**

macOS kernel ACPICA 20160930 loads in **two passes**:
- **Pass one `dswload`**: creates only named objects at module level / inside `Scope`;
  **objects inside `If` are deferred to pass two** (`dswload2` / execution time).
- The unconditional `Scope(HS09)` at line 23892 must resolve its target in **pass one**.
- ⇒ **regardless of the `If`'s truth value** (`If (One)` or `PCHS == PCHS` alike), HS09 cannot
  make pass one.
- ⇒ Only fix: **move HS09's definition out of `If`, into a `Scope` that loads in pass one**.

### 5.4 Conclusion and Fix (v4 noopfix)

| Version | Method | HS09 visible in pass one? | Hardware |
|---|---|---|---|
| Outside help (`If (One)`, recompiled) | condition always true | ❌ If block deferred | hung |
| v2 bytefix (`PCHS == PCHS`) | condition always true | ❌ same | hung (proven on video) |
| v3 scopefix (nested Scope) | If→Scope | theoretically ✅ | ❌ iasl replay 7× Error 6148, discarded |
| **v4 noopfix (single Scope + Noop)** | **If→Scope** | ✅ | ✅ adopted |

v4 byte changes (based on the stock table, **length preserved at 364851 B**):

| Offset | Stock | New |
|---|---|---|
| 46591~46612 (22 B) | `A0 4E 08` + 19 B predicate (`If`) | `10 4E 08` + `5C 2F 04` + `\_SB.PC00.XHCI.RHUB` (**ScopeOp**, same PkgLength 142) |
| 46613~46633 (21 B) | inner Scope header `10 48 07 2F 04 ...` | **21 × `A3` (Noop)** |
| 9 | checksum | recomputed = `0x4C` |

- Length conservation check: outer Scope PkgLen 142 = 2(len) + 19(name) + 21(Noop) + 100(six Devices).
- All six Devices HS09/10/11/12/USR1/USR2 **byte-for-byte untouched**, hung directly under
  `Scope(\_SB.PC00.XHCI.RHUB)` → **defined in pass one**.
- Diff scope: only offset 9 + 46591~46633; **the remaining 364809 bytes are byte-identical to
  stock**; `sha256 = 77faf900495c397a…`, OEM/Compiler still `FUJ` (stock identity preserved).
- iasl recompile **0 Errors**, 5644 named objects, on par with the stock control. ✅

### 5.5 Relationship to Later Work (why this section is the hub)

1. **Only after 12-05 could macOS boot**: complete DSDT → PR00/GFX0/DD1F created → 7 stock
   tables load successfully → complete CPU/PCI namespace → past `cpus` / `pci` /
   `CoreAnalyticsHub`.
2. **All later DSDT changes are based on v4**: thermalfix → powerfix (`9cc2479b`) → the 01:34
   baked build on 12-07 (`cb9220be`, includes `CMB1._STA=0x1F` + TPD0 `TPDM bypass`) → final
   stable build (see README's DSDT entry).
3. **Methodology reused repeatedly**:
   - "conditional definition + unconditional reference" is a general ACPI trap → later used to
     check battery `CMB1._STA` and touchpad `TPD0._STA` the same way;
   - "recompile vs byte patch" tradeoff → later FACP used Patch only, `_PTS` used opcode-precise
     Find;
   - "diff original table against the in-use table first" → the battery nearly got misjudged as
     a firmware problem, corrected precisely by this rule.
4. **Cost of the misjudgment recorded**: the 11-16 "ceiling" conclusion stalled the project for
   a month; the real signals (`HS09 AE_NOT_FOUND (dswload-292)` + `7 table load failures`) had
   already appeared in November logs but were skipped as "SSDT noise".

> **Reusable diagnostic rule**: when you see `dswload-*` reporting `AE_NOT_FOUND` plus multiple
> table failures, first check whether the referenced object is wrapped in a module-level `If`,
> then whether the reference is unconditional. Both true = this exact trap.

---

## 6. Getting macOS Running: Ordered Shutdown 67 Seconds After Boot (12-06)

### Symptom characterization (confirmed)
```
locationd[601] ... exited due to exit(0)
(pid/601 locationd) <Notice>: shuting down
RootDomainUserClient::terminatePhase1(00000004)
systemkeychain[901] exited due to exit(0), ran for 70693ms
```
`systemkeychain` runtime 67422 / 67009 / 67250 / 70693 ms — **a highly consistent timer**.
`exit(0)` = normal exit, `terminatePhase1` = OS-initiated orderly shutdown.
⇒ **not a panic; something actively initiates shutdown ~60–70 s after boot**.

### Ruled out by testing (❌ do not retry)
Peripheral triggers, NVRAM corruption, damaged installer volume, config/kext injection
differences, thermal trip, EC residual power… **all 14 config-layer hypotheses eliminated**. The
correct move at this point was **stop blind config editing** and switch to forensics.
✅ This "stop when hypotheses are exhausted" judgment prevented much larger time waste later.

---

## 7. Trackpad / Shutdown / SMBIOS Triple Fix (12-06)

### ① Trackpad: culprit was the kext not recognizing TGL-LP's PCI ID
- The **release VoodooI2C 2.9.1** on disk only matched PCI IDs `0x06e8` / `0x02e8` / `0x34e8`
  (CML/ICL); this machine's I2C controller is **`8086:A0E8` (TGL-LP)** — **no such ID at all,
  enabling it was useless**.
- Fix: switch to **master CI build** (commit `1b660b65`), adding
  `VoodooI2CPCITigerLakeLPController=0xa0e8` + `VoodooGPIOTigerLakeLP=INT34C5/INTC1055`.
- ✅ verified on hardware: GPIO interrupt, smooth; `-vi2c-force-polling` must be removed (or it
  pins to an 8 ms polling loop).
- ❌ Bigger detour: **early touchpad patches were all applied to I2C0/TPD0 (an empty bus with no
  physical device)**, the nub could be created but `VoodooI2CHIDDevice` was always 0. The real
  device is **EPTP on I2C3**, whose `_HID` is a runtime-written 72-bit firmware field → must
  create a custom **SSDT-TPAD3** (static `_HID="PNP0C50"` + GpioInt).
  **Lesson: establish which device the firmware actually enabled before writing patches.**

### ② Shutdown without power-off: `_PTS` patch hit the wrong object (classic trap)
- The stock `_PTS` (in `Scope \`) **has no `Arg0==5` branch** and never turns off xHCI PME.
- Dortania's default bare `_PTS` patch (bare name + `Count=1`) hits **offset 2507**, which is a
  **path reference** to `_SB_.TPM_.PTS_` (NameSeg `PTS_` happens to contain `_PTS`); the real
  method definition is at offset **105059** (opcode `14 40 06`).
- Consequence: the real `_PTS` was never renamed → SSDT defined another `_PTS` → **method
  conflict, fix ineffective**.
- ✅ Fix: opcode-precise Find —
  `_PTS`: `14 40 06 5F505453 01` (unique hit at 105059);
  `GPRW`: `14 40 06 47505257 02` (bare `GPRW` appears 61 times; precise version hits only 110969).
- **Hard ASL rules**: `CreateByteField` only works on Buffers, not OperationRegions;
  PMCSR is in **PCI config space**, not MMIO, and the offset varies by device → **walk the
  capability list dynamically** (Cap ID=0x01); **never write SLP_EN early in `_PTS`** (triggers
  S5 before macOS finishes shutdown, risking filesystem corruption).

### ③ SMBIOS led astray by a "standard OC" config
- The system installed and activated under `MacBookPro15,4` / Serial `FVFYR8YBL40Y`; applying
  "standard OC-v1" changed it to `MacBookAir9,1` + a different serial → broke iMessage/activation
  binding.
- ✅ Restored the full MBP15,4 identity (model/serial/MLB/UUID) from the `.preStdOC` backup.

---

## 8. FACP Dual-Table Crash (12-06 evening) ★ Worst Self-Inflicted Error

### What was intended
Another lead on shutdown-without-power-off: FACP `Flags` **bit21 `LOW_POWER_S0_IDLE_CAPABLE` = 1**
(Modern Standby / S0ix). Idea: "replace FACP with a copy that has bit21 cleared".

### What actually happened
Loading a custom `FACP-nos0ix.aml` via **ACPI → Add**: **Apple logo → black screen →
automatic reboot**.

OC log proof:
```
OCA: Detected table FACP ... at 43FD7000 of 268 bytes at index 0
OCA: Allocated new table FACP at 3C89A000
OCA: Inserted table FACP ... into ACPI at index 29
OCA: Exposing XSDT table FACP at 43FD7000 ... index 0
OCA: Exposing XSDT table FACP at 3C89A000 ... index 29
```
**Two FACP tables coexist in XSDT/RSDT** → kernel resolves contradictory platform tables →
early crash. All kext injections were `Success`, log stopped just after kernel handoff — a
textbook "crash after kernel takes over".

### Conclusion (permanent iron rule)
**OC's ACPI `Add` appends FACP rather than replacing it. Never load FACP via ACPI Add.**
✅ Correct approach is **ACPI `Patch`** (binary patch the existing table); see the shutdown
four-piece set in §10.

> ⚠️ Associated lesson: FACP `Flags` bit order must be computed bit by bit per the ACPI spec.
> `iasl` decompilation output has an offset in its field listing; copying it directly mistakes
> bit20 for S0ix. Same root as §5.3 Round 3: **prefer equal-length byte patches over
> recompiling whole tables for ACPI structure changes.**

---

## 9. Preserving the Fixes: 01:34 Build / 02:30 Regression / Byte-for-Byte DSDT Restoration (12-07 00~03)

### Timeline
| Time | Event |
|---|---|
| 00:37 | `DSDT.aml.preTPDMFix` (364851 B, checksum `0xB6`) = predecessor of the 01:34 build |
| **01:34** | config `884fa24c` (38053 B) + baked DSDT (checksum `0x02`): **boots into macOS**, includes battery/touchpad/shutdown fixes |
| **02:32** | SSDTs redone on macOS side; internal-disk ESP became config `c9423910` + DSDT `ca4f9759` (363757 B) + 4 Bluetooth kext changes → **progress bar stuck halfway** |

### Two new facts discovered
1. **The battery was not a firmware problem — we broke it ourselves**: stock firmware
   `CMB1._STA` is `If(VBTT)/If(B1P)/Return 0x0F` (fallback always enabled, independent of BIOS
   variables); one edit wrote `If(Zero)/Return 0` → `_STA=0` → device absent from IORegistry.
   ✅ Full-table diff (78,491 lines) confirmed device count 201→201 unchanged, only 4 semantic
   edits.
2. **The touchpad genuinely depends on BIOS NVS**: all four `TPD0._STA` groups are
   `If((TPDT!=0)&&(I2CN&1))`, with `I2CN` from GNVS. Precise addresses computed:
   `SDS0-3 = 0x406B8413~16`, `TPDT = 0x406B8424`, `TPDM = 0x406B8425`.
   ⚠️ Independently derived, not byte-verified in OpenShell on hardware.

### Byte-for-byte DSDT restoration (reusable method)
The original 01:34 AML was overwritten at 02:32, but the full ASL source survived (`dsl` header
states `Disassembly of .../DSDT.aml`, table length `0x00059133`, **Checksum `0x02`**).
Line-by-line diff of the two dsl files showed **only one semantic difference**:

```
-  If ((TPDM == Zero))
+  If ((Zero == Zero))
+      Noop / Noop / Noop          # TPDM bypass
```

At the AML level, `a0 1e 93 54 50 44 4d 00` was changed to `a0 1e 93 00 00 a3 a3 a3`
(length and PkgLength both unchanged), checksum recomputed = **`0x02`**, matching the dsl header
⇒ restored artifact `cb9220bedcd8789e` is the equivalent of the 01:34 build. ✅
(The same "equal-length substitution preserving PkgLength" technique as the Noop balancing in
§5.4.)

### Sync blocker: the Windows main machine could not write the ESP
All three paths disproved:
1. Volume-path write → `err 13`
2. Raw-disk write-back of the same data: LBA34 (outside partition) succeeded, **LBA40/100
   (inside ESP) `err 5`**, LBA409640 (APFS) succeeded
3. Temporarily changed GPT partition type GUID + recomputed partition array/header CRC + forced
   re-enumeration → still `err 5` (byte-for-byte restored afterward)

⇒ Switched to **USB stick + UEFI Shell (OpenShell)** sync, bypassing Windows' ESP write
protection. ✅ Viable; ⚠️ `startup.nsh` exposed syntax differences on this machine's UEFI Shell
first run (below), so the final sync was done manually with individual `cp` commands.

### UEFI Shell syntax traps (verified on this machine)
| Syntax | Result |
|---|---|
| `echo -off` | ❌ `Unknown flag - '-'` |
| `set SRC=fs0:` | ❌ `set` separates with **spaces**, no `=` support (whole string treated as a variable name) |
| `echo.` (DOS blank line) | ❌ treated as a command name |
| `cls` / `echo text` / `if exist … then` / `for %i in … endfor` / `goto :DONE` | ✅ |

⇒ For auto-scripts, **hardcode drive letters, zero variables, zero control flow** is safest.

### Config version lineage (key SHA-256 first 16 chars)
| Version | config | DSDT | Notes |
|---|---|---|---|
| v4 noopfix | — | `77faf900495c397a` (364851 B) | 12-05, HS09 moved out of If, **turning point** |
| Safe baseline | `292beade498d18e2` (37808 B) | `9cc2479b86b37687` (364851 B) | 12-06 20:28, reaches desktop |
| Progress build | `884fa24c58420fc8` (38053 B) | `cb9220bedcd8789e` (restored) | 12-07 01:34, battery + touchpad + shutdown |
| Hung build | `c9423910…` (38328 B) | `ca4f97593282f062` (363757 B) | 12-07 02:32, **do not use** |
| Current | `4a7b2990bab741ae…` | see `docs/checksums-manifest.txt` | 12-11 stable build |

---

## 10. Finishing Up to Stability (12-08 ~ 12-11)

| Date | Item | Conclusion | Status |
|---|---|---|---|
| 12-08 | Wired NIC ACPI-layer shield `SSDT-GLANOFF` | `_SB.PC00.GLAN._STA=0` | ✅ |
| 12-09 02:43~03:23 | **S3 sleep investigation conclusion** (dedicated subsection below) | Firmware is a Modern Standby design, **S3 wake = full reset/reboot**, unfixable at firmware level | ✅ settled |
| 12-09 daytime | **Apple ID sign-in failure localized** (dedicated subsection below) | Real cause = mainland egress IP + 7890 proxy off triggering Apple risk control; resolved with a clean proxy, **EFI/identity/GPU all healthy, no changes needed** | ✅ |
| 12-09 19:44 | DeviceProperties poison `Pci(0x1f,0x6)` → `ffffffff` | With GLANOFF, **both layers required** | ✅ |
| 12-09 19:44 | **OC switched wholesale to RELEASE 1.0.5 + log slimming + Timeout=3** | DEBUG→RELEASE (OpenCore.efi + 3 drivers + OpenShell + BOOTx64); `Target` 67→0, `AppleDebug`/`SysReport`→false (kept `ApplePanic`/`DisableWatchDog`); boot-args dropped `-liludbgall`/`-btleadvdbg`; Timeout 30→3; ocvalidate 1.0.5 fixed 5 `Base`/`BaseSkip` schema issues then reported zero errors. Backup `scratch/esp_backup_pre_release_20261209_194452` | ✅ |
| 12-09~10 | UI freeze / GPU hang / gpuRestart storm | **WEX kernel 0.8.7 + payload 0.4.4 mismatch** → payload upgraded to **0.4.6** | ✅ |
| 12-11 | Wired NIC "cable freezes machine" exonerated + AMT defect conclusion | Freeze was actually WEX mismatch; but AMT/ME holds PHY authority → IntelMausi `!registered` half-dead → **stalls shutdown** | ✅ |
| 12-11 | Swapped to internal NVMe (WDC SN530) + NVMeFix | Deep-sleep wake problem disappeared with USB→NVMe migration | ✅ |
| 12-11 | **External HDMI display full of wrong colors** (dedicated subsection below) | Cause = monitor EDID advertises YCbCr/10bpc/HDMI2.0 while the WEX TGL TMDS path sets no color encoding and hardcodes the TMDS clock ×5; system EDID override **proved ineffective** (kernel bypasses it) → self-built patch sanitizes the EDID at the `getDDCBlock` layer + `-wex-hdmi-rgb8` | ✅ |

### S3 Sleep Investigation Conclusion (12-09 02:43~03:23)

**Symptom**: after clicking Sleep the machine "sleeps dead" (power LED breathing = genuinely in
S3), screen will not wake; pressing power makes it "hitch" and go straight to the OC picker —
not a wake, but a **reset/reboot**.

**Forensic chain** (pmset + sleep log + FADT/DSDT parsing):

| Evidence | Content |
|---|---|
| Sleep log (02:37:47) | `Entering Sleep state due to 'Software Sleep pid=162'` → 28 s later `PM Client Acks [com.apple.apsd timed out(28006 ms)]` → **`Failure during sleep: 0x0000001F : EFI/Bootrom Failure after last point of entry to sleep`** |
| Reset proof | `kern.boottime` is the **same second** as the failure timestamp (02:39:11); `last` shows 02:39 was a reboot with **no preceding shutdown record** |
| Never woken once | `Sleep/Wakes since boot` = **0** on all 12 boots |
| sleepimage | `/var/vm/sleepimage` timestamp is exactly 02:39, showing the memory image was written to disk (`hibernatemode=3` at the time), followed by a firmware-level reset |
| FADT (OEMID=FUJ, Rev 6.1) | **Flags bit21 `LOW_POWER_S0_IDLE_CAPABLE=True`** (firmware designed for S0ix); `Preferred_PM_Profile=2`; legacy `PM1a_CNT=0`, only 64-bit `X_PM1a_CNT`=SystemIO 0x1804 |
| DSDT | `_S3_` object present (`SS3_`=1, SLP_TYPa=5) — firmware **declares** S3 support |

**Conclusion (firmware level)**: the firmware **declares** S3 support but has no working S3
resume implementation — after macOS writes SLP_TYP=5 into PM1a_CNT, the firmware does not jump
to FACS's `FirmwareWakingVector` but resets the whole machine. macOS does not support S0ix, so
both paths fail. **Traditional sleep is impossible on this machine — a firmware-level hard
limit.**

**Cross-validation on the same platform** (proves a TGL-wide issue):
- Reddit: Acer Swift 3 SF314-511 (TGL i7-1165G7 + Iris Xe + WhateverXe 0.8.2 + Sequoia 15.8.1)
  reported the **verbatim** `0x0000001F : EFI/Bootrom Failure`; OP concluded "OEM Insyde/Phoenix
  BIOS on this Intel Evo model appears to lack working S3 resume support entirely".
- Yuanjing Forum (远景论坛): Dell Latitude 5320 (TGL) — "sleep shuts everything down, but wake
  becomes a reboot".

**Correcting an old conclusion**: "WXE graphics cannot drive sleep" is **inaccurate** — measured
Metal device works, zero `setGPURole` failures, and the failure happens `after last point of
entry to sleep` (EFI stage, long after the graphics driver has unloaded), so GPU has **no
causality** with the reset. The two FACP patches in config (clear bit21, clear SLEEP_CONTROL GAS)
are correctly aimed at exactly this problem.

**Scope**: both manual sleep and lid-close sleep are unusable; screen-off works normally
(`displaysleep`; screen-off ≠ sleep); an S4 hibernate script was prepared
(`sleep_s4_hibernate_apply.sh`) but the user explicitly chose **not to pursue it**; workaround:
`pmset` disables auto-sleep + manual shutdown when needed.

**Residual risk (confirmed unaddressed)**: `pmset -a disablesleep 1` is **NOT set** (user said
"leave it at that" on 12-09; only `sleep 0 displaysleep 10` was set). Therefore **closing the lid
still triggers sleep → reboot**, with the risk of "lid closed into bag → reset/reboot → OC picker
(now Timeout=3) → auto-boot into macOS → runs at full speed in the bag generating heat". To avoid
entirely, run `sudo pmset -a disablesleep 1` yourself (zero risk, reversible); otherwise shut down
before going out. Screen-off (`displaysleep=10`) and system sleep are two independent timers —
screen-off ≠ sleep, and screen-off on battery does not sleep.

### Apple ID Sign-In Failure Localized (12-09, ✅ not a config problem)

**Symptom**: App Store reports `-7048`; account registration stuck at "send verification email"
with perpetual "try again later" and no email arriving.

**Forensic chain (eliminating every EFI-side factor one by one)**:
- Device attestation healthy: `SignAndAttestation` / `FetchAttestation` **succeeded** (no Error),
  `/var/db/fpsd/adi/adi.pb` valid (1242 B).
- SMBIOS identifiers self-consistent, Type1 UUID injected correctly, system time accurate (sntp
  offset +0.04 s).
- GPU/WebView healthy: Metal measured `Intel(R) TGL Unknown` device working, WebKit.GPU process
  alive, **zero** `setGPURole` failures in the last 2 h. (The earlier `ioreg -c IOGPUDevice`=0
  was an artifact of our sandbox's restricted view; that suspicion is withdrawn.)
- No system proxy, no third-party root certificates, no MITM; gsa/idmsa/setup.icloud.com all
  reachable on TCP443.
- **Key reversal**: curl once reported `gsa.apple.com` resolving to 127.0.0.1 — that was the
  forensic shell's own `HTTP_PROXY`, not system DNS hijacking (direct connection with
  `--noproxy '*'` resolved normally to 17.x).

**Real cause**: egress IPv4 `120.225.135.222` (China Mobile, Shandong), and the 7890 proxy was in
fact closed (no proxy client in /Applications, no ports listening). `bag.itunes.apple.com` was
taken over by a mainland CDN. The sign-in flow reached `ServerDrivenSecondaryAction`
(server-driven risk-control / 2FA / terms webpage) and timed out after 30~60 s →
`ViewBridge NSViewBridgeErrorCanceled` → `-7048`; the registration verification email's "try
again later" is the same mainland-IP risk-control signature.

**Conclusion / fix**: every device-side component (SMBIOS/identifiers/ADI/GPU/network stack) was
healthy, **no config/kext/GPU changes needed**. Apple ID returned to normal after enabling a
clean, stable non-mainland egress (user confirmed 12-09). The proxy must be **system-level /
TUN global** — proxying only the browser leaves `akd` on direct connection and still triggers
risk control. See [TROUBLESHOOTING §14](TROUBLESHOOTING_EN.md).

### Final State of Audio / Wireless Stack (12-06 ~ 12-08)

| Component | Early state | Final solution | Basis |
|---|---|---|---|
| Speakers / headphones | No output device, `Audio: Devices` empty | **alcid=3** + `alcverbs=1`; historic trap: one layout bound Mic.MuteGPIO to a disabled AUX pin | 12-06 second health pass + doc 39 conclusion |
| Microphone (SST DMIC) | No input | **IntelSSTDMIC 1.0.4** + `-sstdmiclayout=1` | Omitting this flag means "no microphone", easiest to miss |
| WiFi | itlwm + HeliPort (no AWDL) | **ForbiddenItlwm 0.5.1** (choose one of three, mutually exclusive with itlwm/AirportItlwm) | deployed 12-08 |
| Bluetooth | `Address: NULL / State: Off / Chipset: BCM_4350C2` (native BlueTool wrongly took over) | IntelBluetoothFirmware 2.5.4 + BlueToolFixup 2.7.3 + **BTLEAdvFixup** + `-btleadv` | deployed 12-08 |

> The Bluetooth `BCM_4350C2` line is the most easily misread: it does not mean "an Apple chip was
> installed", it is `bluetoothd`'s fallback display when it cannot get controller info. It
> self-healed after switching to the ForbiddenItlwm stack.

### Shutdown "Four-Piece Set" (all required)
`FACP GAS cleared + bit21 cleared` (ACPI Patch) + `SSDT-S5USB2` + `SSDT-GPRW`
**plus** `GLANOFF + poison` (to avoid half-dead IntelMausi stalling shutdown) ✅

### ★ External HDMI Display Full of Wrong Colors (12-11, ✅ resolved)

#### Symptom (characterization is step one, and the most important step)

A Redmi monitor (Mi Monitor XMI3002, `0x61A9:0x3002`) on the built-in HDMI port showed
**every color scrambled**, yet:

- UI layout, text and icons rendered **perfectly**, geometry correct
- **Mouse cursor visible and tracking**
- Monitor detected, handshake fine, shown as online in `system_profiler`

> User's words: "It does output an image, only the colors are scrambled. The UI shows,
> the mouse cursor is visible — it's just that all colors are wrong."

**That one sentence rewrites the failure from "link broken" to "link fine, color encoding
wrong."** A cable-order / resolution / bandwidth / driver-load problem shows up as black
screen, no signal, snow, tearing or dropout — not "geometry perfect, colors scrambled".
Scrambled colors = the pixel encoding written to the framebuffer does not match the color
space the sink decodes with (typically RGB written, decoded as YCbCr).

#### Forensics 1: dig the monitor's real EDID out of the driver's DDC diagnostic stream

`ioreg`'s `TGLWEGPort1DDCBase` / `TGLWEGPort1DDCExtension` record the 128-byte hardware
EDID the kernel's `AppleIntelPort::getDDCBlock` actually read (a diagnostic property built
into WhateverXe 0.8.7). Parsed result — **the monitor advertises every "dangerous" capability**:

| EDID field | Value | Meaning |
|---|---|---|
| Base block video input (byte 20) | `0x80` | EDID 1.3, digital input, **no bit depth declared** |
| CTA extension misc (byte 3) | **`0xF1`** | bit5 YCbCr 4:4:4 + bit4 YCbCr 4:2:2 **both on** |
| HDMI VSDB (`00:0C:03`) cap | **`0xB8`** | DC_30bit + DC_36bit + DC_Y444 |
| HDMI Forum VSDB (`C4:5D:D8`) | 600MHz + **SCDC present** | HDMI 2.0 high bandwidth + scrambling required |
| Monitor Range Limits | maxV 240Hz, maxClk **600MHz** | Claims support far beyond 340MHz |
| CTA DTDs | **495MHz**(1080p200) / **581MHz**(1080p240) | Two detailed timings above 340MHz |

#### Forensics 2: matches the driver defects confirmed by upstream issue #268 disassembly

Upstream [WhateverXe issue #268](https://github.com/b00t0x/WhateverXe/issues/268) disassembled
`AppleIntelTGLGraphicsFramebuffer`; its findings match this machine **item by item**:

| # | Defect | Consequence |
|---|---|---|
| 1 | `SetupParams` **skips** color depth / encoding / colorimetry in the `config[2]==2` (TMDS) branch | Framebuffer written RGB, sink decodes YCbCr → screen-wide hue scrambling with correct geometry |
| 2 | `getPlatformSupportedPixelEncoding()` still returns `0xf` (claims full support) | AGDP confidently selects YCbCr 4:4:4 / 10bpc, compounding with #1 |
| 3 | HDMI TMDS clock calculator **hardcodes `pixel_clock × 5`** (valid only for 8bpc) | PLL mismatch at 10bpc; measured here: `fActiveNumberOfLanes=0, linkSymbolClock=0, PixelClock=148500000` |
| 4 | Driver **never writes SCDC** (registers `0x54` / `0xA8`) | Modes above 340MHz cannot be scrambled; HDMI 2.0 high refresh always fails |

Cross-validated against upstream issues: **#284** (Dynabook G83, same `8086:9A49`, same WEX
0.8.7, same Xiaomi-brand monitor, HDMI color corruption with override ineffective) and
#155 (same generation, tagged `locally-reproducible`).

#### Dead end: `/Library/Displays` system EDID override ❌ disproved

The first instinct was a system-level EDID override (`/Library/Displays/Contents/Resources/
Overrides/DisplayVendorID-61a9/DisplayProductID-3002`, 256B hand-sanitized). Installed with
`sudo`, permissions `root:wheel`, rebooted and retested — **colors still fully scrambled**.

**Why it cannot work (mechanism + evidence)**:

```
WindowServer path: /Library/Displays/.../Overrides  → affects the user-space display stack only
Kernel path:       AppleIntelPort::getDDCBlock → GMBus → raw hardware EDID → AGDP
```

AGDP picks YCbCr/10bpc on the **kernel path**, while the override only lives at the
user-space layer; the two never meet. Hard evidence: after installing the override and
rebooting, `TGLWEGPort1DDCBase` still held the **raw hardware EDID** (video input `0x80`,
CTA misc `0xF1`) — not one byte changed. The upstream #284 reporter independently reached
the same conclusion.

> ⚠️ Lesson (transferable): **to know whether an EDID change really took effect, do not look
> at the display's name/resolution in System Settings — look at kernel-side forensic
> properties.** This machine was lucky to have `TGLWEGPort1DDC*`; without that diagnostic
> stream it is easy to keep redoing the override file forever, never knowing it is bypassed.

#### Fix: act at the kernel layer where the EDID is read (✅ verified on real hardware)

Ported `HDMIEDID::sanitizeBlock` from upstream branch `fix/hdmi-8bit-rgb-edid` (author xtadg,
commit `aa9ddc271972`) and hooked `AppleIntelPort::getDDCBlock` — the **only effective
interception layer** per #268/#284:

| Change | Content |
|---|---|
| `WhateverXe/kern_hdmi_edid.hpp` | New, 230 lines: normalizes the base block to EDID 1.4 / 8-bit (video input → `0xA2`), clears YCbCr bits, **halves and keeps** DTDs above 340MHz, clamps Range Limits to 340MHz; in the CTA extension clears misc `0x30`, strips deep-color / HF-VSDB / HDR blocks and re-compacts |
| `kern_xe.cpp` ×4 | `#include` + flag variable + `checkKernelArgument("-wex-hdmi-rgb8")` + sanitize branch inside `wrapTGLPortDDC` |
| `tests/fixtures/boot_argument_names.json` | Registers the new boot-arg (otherwise the `set(names) == used - external` assertion in `tests/boot_arguments.py` fails) |

Key design: **opt-in flag + TMDS condition as two gates**

```cpp
if (!r && data && tglHDMIRGB8EDID && cfg && cfg[2] == 2) {
    const bool modified = HDMIEDID::sanitizeBlock(block, data, 128);
    ...  // TGLHDMIEDIDBase / TGLHDMIEDIDExtension = {1, block, id, modified}
}
```

- Without `-wex-hdmi-rgb8` behavior is **identical to stock** (zero risk, instant rollback)
- Sanitizes only when `cfg[2]==2` (TMDS) — does not touch the internal eDP panel or DP
- New `TGLHDMIEDID*` diagnostic properties: the `modified` field makes "did the patch
  actually fire" directly observable

**⚠️ Prerequisite dependency (the easiest thing to miss)**: the sanitize branch requires
`cfg[2]==2`, and that TMDS configuration comes from the `tgl-hdmi-wiring` DeviceProperties
injection — verified as `TGLHDMIWiringApplied=2` and
`TGLHDMIBPortConfig = <01000000 02000000 [02000000] ...>`.

> 📌 Causality reversal: in the previous debugging round `tgl-hdmi-wiring` was judged
> "apparently ineffective" (attaching a monitor still produced scrambled colors) and was
> nearly rolled back. In fact it is the **required precondition** for this patch to fire —
> the wiring was already right (TMDS configured), only the color encoding was missing.
> **Do not rush to revert a variable you changed earlier; it may be the foundation of the
> fix that comes next.**

#### Build and validation

```
Fetch source tarball from codeload.github.com (objects.githubusercontent.com times out
  from mainland China)
  → patch -p1 < wex-0.8.7-hdmi-rgb8-edid.patch
  → MacKernelSDK (kernel headers)
  → Assemble the Lilu 1.7.2 source tree into release-zip layout, MUST use cp -RL to
      dereference symlinks (otherwise Headers/hde64.h → ../../hde/hde64.h breaks)
  → python3 tools/build.py --release
  → python3 tools/test.py     # 228 passed / 0 failed
Resulting WhateverXe.kext sha256 = 4ab011423664aab514d1c605cd44664d80a77099e75aa2bc22a367db999e98b6
```

#### Acceptance data (12-11 real hardware, all ✅)

| Check | Expected | Measured |
|---|---|---|
| boot-args | contains `-wex-hdmi-rgb8` | `... -wex-blfix -wex-hdmi-rgb8` ✅ |
| `TGLHDMIEDIDBase` | modified=1 | `<01,00.. 01,00.. 01,00.. [01],00..>` = `{1,block=1,id=1,modified=1}` ✅ |
| `TGLHDMIEDIDExtension` | modified=1 | `{1,block=2,id=1,modified=1}` ✅ |
| `TGLWEGPort1DDCBase` byte 20 | `80` → `a2` | `0e240104`**`a2`**`361f78` ✅ |
| `TGLWEGPort1DDCExtension` CTA misc | `f1` → `c1` | `0203 2e`**`c1`**`48` ✅ |
| Range Limits maxClk | clamped to 340MHz | `fd 0030 f00f ff`**`22`**`000a` (`0x22`×10=340) ✅ |
| `TGLHDMIBPortConfig[2]` | =2 (TMDS precondition) | `02000000` ✅ |
| `system_profiler` | external display online | `Mi Monitor: 1920×1080@60Hz, Online: Yes` ✅ |
| **Eyeball** | colors normal | **colors normal; mirroring / extended / resolution switching all usable** ✅ |

#### Known trade-offs

After sanitization the monitor runs at **RGB 8-bit**; native modes above 340MHz
(495MHz/200Hz, 581MHz/240Hz) are halved to 100Hz / 120Hz, so **max usable refresh is ~120Hz
and HDR is unavailable**. This is the correct compromise given the TGL TMDS path's missing
SCDC / 10bpc support: correct colors or high refresh — not both, for now. (Note that
`system_profiler` reporting `Framebuffer Depth: 30-Bit Color (ARGB2101010)` is the
**internal compositing precision**, not the TMDS bit depth on the wire — no contradiction.)

#### Methodology distilled

1. **"Outputs an image but colors are wrong" ≠ "outputs no image"** — the former is an
   encoding-negotiation problem, the latter a link problem; mischaracterizing wastes rounds.
2. **Any EDID fix must confirm its interception layer**: the system override only affects
   user space; the kernel reads the hardware EDID over GMBus, and the two do not meet.
   Judge effectiveness from kernel-side forensic properties, not from System Settings.
3. **Disassembly conclusions in upstream issues are extremely valuable**: #268 named all four
   defects directly, saving dozens of hours of reverse engineering; an issue with the same
   model + same driver version + same monitor brand (#284) is practically the answer.
4. **Make changes opt-in with a condition gate** so failure costs nothing to roll back, and add
   a diagnostic property so "did the patch fire" becomes something you read, not guess.
5. **Do not rush to revert a variable you changed earlier** — `tgl-hdmi-wiring` was once
   judged "ineffective" and turned out to be the foundation of the later fix.

### Distilled Methodology (reusable)
1. If symptoms persist after shielding a piece of hardware ⇒ that hardware is at least not the
   sole culprit.
2. "Driver won't load" → first check DeviceProperties spoof injection
   (`ioreg class-code=ffffffff` is the fingerprint).
3. **Shielding is sometimes not a false accusation but a co-condition**: a half-dead driver
   (present in `kextstat` but `!registered`) does far more damage to shutdown than the hardware's
   absence would.
4. Modified WhateverXe **kernel kext and user-space pkg must be upgraded together**; the same
   version number can map to two different binaries, distinguish by sha.

---

## 11. Still Uncertain / Unverified

> **Update 2026-12-11**: the EM7430 WWAN entry has been removed from this section — it is now
> implemented and verified through the separate project
> [em7430-macos-cellular](https://github.com/ppphp2218/em7430-macos-cellular) (user-space
> MBIM/NCM data link + SMS, no EFI/kext changes; WWAN must be enabled in BIOS).

| Item | Notes |
|---|---|
| AirDrop | ⚠️ **Research findings disagree with local testing**. Upstream reports say ForbiddenItlwm + BTLEAdvFixup achieved two-way AirDrop on AX201; local testing says unavailable (README marks ❌). Trust real hardware. |
| Bluetooth NVRAM variables | ⚠️ The `bluetoothExternalDongleFailed` / `bluetoothInternalControllerInfo` scheme comes from upstream 8265 testing; **not adopted as the final solution on this machine** (final route: ForbiddenItlwm + BTLEAdvFixup). |
| Touchpad NVS addresses | ⚠️ `SDS0-3/TPDT/TPDM` addresses independently derived from GNVS Field layout, no byte-by-byte OpenShell verification. Final solution (SSDT-TPAD3) bypasses the dependency. |
| `startup.nsh` auto-sync | ⚠️ Never fully ran on this machine's UEFI Shell (syntax differences in §9); final implementation used manual `cp`. |
| Fingerprint NB-2033-U | No macOS driver, still non-functional (hardware present only; it was previously logged together with EM7430, which now has its own working user-space stack — see the note at the top of this section). |
| Handoff | Requires genuine SMBIOS identifiers (repo's are placeholders), unverified. |
| 11-17 ~ 12-04 gap | ⚠️ No work records. Inferred "paused after judging it a ceiling", unconfirmed. |
| S3 sleep (firmware level) | Firmware designed for S0ix, S3 wake = full reset (`0x0000001F`). **Do not keep treating as a config problem.** `pmset disablesleep 1` is **not set** (user chose to keep status quo), so lid-close still sleeps→reboots. |
| S4 hibernate scheme | Script prepared 12-09 but explicitly abandoned by user; **not implemented or verified**. |

---

## 12. Reuse Recommendations

1. **Check §0 overview first to locate your stage**, then take the final config from README.
2. **Stuck at `cpus` / `pci` / `CoreAnalyticsHub` with `dswload-*` + `AE_NOT_FOUND` + multiple
   table failures** → go straight to §5; check "device inside a module-level `If` + unconditional
   `Scope` reference" first, stop swapping kexts.
3. "Stuck halfway / UI freeze" with clean ACPI → check WEX kernel/payload pairing (§10).
4. "No power-off on shutdown" → first confirm whether GLAN is shielded and whether IntelMausi is
   half-dead (§10).
5. Before changing ACPI, read §8 (never Add FACP) and §7② (name patches must include opcode);
   prefer equal-length byte patches over recompiling whole tables (same root as §5.3 Round 3 and
   the §9 restoration method).
6. For any "firmware defect" conclusion, **diff the original table against the in-use table
   first** — the battery case nearly got misjudged as a firmware problem.
7. **Align tool versions**: `ocvalidate` must be **1.0.5** (the 1.0.8 under `oc_pkg_main`
   falsely reports 3 `Missing key HideVerbose` on a 1.0.5 config); newer `iasl` produces ASL+
   syntax that older versions cannot compile back (many 6126 syntax errors), so "byte patch
   instead of recompiling" both avoids ACPICA compatibility risk and sidesteps tool-version limits.
8. For "external display outputs an image but every color is scrambled" → read the HDMI
   subsection in §10: **do not attempt a system EDID override** (the kernel bypasses it);
   go straight to `-wex-hdmi-rgb8` + the patched kext, and confirm `tgl-hdmi-wiring` is in place.
