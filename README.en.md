# android_device_alps_8227l_demo

*Français : [README.md](README.md)*

Trees for the Jancar **JCAC10003** head unit (Autochips **AC8227L**, MT8127 family: 4 × Cortex-A7, Mali-450,
1024×600 LVDS panel, stock Android 8.1, kernel 3.18). Part of [LibreHU](https://github.com/LibreHU).

| Branch | Content |
|---|---|
| `main` | this file and the SP Flash Tool files ([`scatter/`](scatter/README.en.md)) |
| `TWRP` | TWRP recovery tree (stock kernel) + CI |
| `lineage-15.1`, `lineage-16.0` | LineageOS trees (stock kernel, stock vendor) + CI |

Proprietary files: [android_vendor_jancar_8227l_demo](https://github.com/LibreHU/android_vendor_jancar_8227l_demo).
Kernel being rebuilt: [android_kernel_autochips_AC8227L](https://github.com/LibreHU/android_kernel_autochips_AC8227L).

## Recovery and pitfalls

[`docs/RECOVERY.en.md`](docs/RECOVERY.en.md): verified boot, LK boot counter, TEE, size, differences from the AC8257
(no AVB footer), existing repositories.

## SP Flash Tool

[`scatter/`](scatter/README.en.md): scatter for a 2 GB / 64 GB unit and a ready-to-load Readback list to back up the
whole eMMC before trying anything. **Never Format All or Firmware Upgrade.**

## Patched LK (experimental)

[`tools/lkpatch/`](tools/lkpatch/README.en.md): makes, from your backup, an LK without recovery loop, with fastboot
through `adb reboot bootloader` and unlock without key or erase. Also in the browser:
[librehu.github.io/lk-patch.html](https://librehu.github.io/lk-patch.html).
