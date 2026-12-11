# ⚠️ Sanitize Before Pushing to GitHub — LIFEBOOK U9311/F (FMVU3403)

> 中文版本：[SECURITY.md](SECURITY.md)
>
> Target machine: Fujitsu LIFEBOOK U9311/F (machine code FMVU3403). This repository contains
> personal device information; the following fields must be handled before pushing publicly.

## Fields That Must Be Sanitized (inside config.plist)

| Field | Location (PlatformInfo → Generic) | Risk |
|---|---|---|
| SystemSerialNumber | (real local value replaced with `CHANGEME-SERIAL` placeholder) | Can be used for Apple risk-control comparison if leaked |
| MLB | (real local value replaced with `CHANGEME-MLB-17CHAR` placeholder) | Same as above |
| SystemUUID | (real local value replaced with an all-zero UUID placeholder) | Device fingerprint |
| ROM | (real local value replaced with `001122334455` placeholder) | MAC address (recommend replacing with your own NIC MAC or clearing to regenerate) |

Choose one of two approaches:
1. **Placeholder replacement (recommended)**: change all four fields to `CHANGEME` /
   `XXXXXXXXXXXXXXXX`, and add a note in README to "generate your own identifiers with GenSMBIOS"
2. **Keep but stay private**: do not open-source (conflicts with this project's goal)

## Verified Low-Risk Items

- SMBIOS model name MacBookPro15,4 — generic value, no risk
- Hardware specification table — no risk
- boot-args / ACPI / kexts / quirks — no risk (this is the point of open-sourcing)
- `docs/checksums-manifest.txt` — config.plist's sha changes with sanitization, regenerate before pushing

## Pre-Push Checklist

```
[ ] Four config.plist fields replaced with placeholders (CHANGEME-SERIAL / CHANGEME-MLB-17CHAR / all-zero UUID / 001122334455)
[ ] docs/checksums-manifest.txt regenerated
[ ] grep -r "<your real serial/MLB/UUID>" . has no hits (scan whole repo with your real local values)
[ ] git history is clean (if old commits contained real identifiers, rebuild as an orphan — deleting working-tree files is not enough)
[ ] git status clean, no .DS_Store / ._* junk committed
```

> This repository completed all of the above before publication: the real identifiers exist only
> on the local ESP and in local backups; config.plist and the full history in the repository
> contain placeholders only.
