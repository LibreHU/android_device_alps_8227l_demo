# Recovery, TWRP and pitfalls — JCAC10003 (AC8227L)

*Français : [RECOVERY.md](RECOVERY.md)*

What to know before flashing a recovery or a ROM on the unit. Drawn from the stock images (V1.1.80R6 and
V1.1.21R7), the stock LK read by static analysis ([`docs/LK.md`](https://github.com/LibreHU/android_kernel_autochips_AC8227L/blob/main/docs/LK.md)
of the kernel repository) and a running unit. **Nothing has been flashed on a unit yet.**

## Summary

| Topic | AC8257 (UJC201, for comparison) | AC8227L (JCAC10003) |
|---|---|---|
| Image verification | AVB 2.0: `vbmeta` chains `recovery` (Jancar key); TWRP must keep the **stock recovery AVB footer** | **no AVB**, no `vbmeta`: MediaTek verified boot v1, 256-byte signature after the image (not needed by us) |
| Footer to copy | yes (bootloop otherwise) | **no** |
| Kernel `KERNEL` (mkimg) header | — | optional: the LK takes both |
| Ramdisk | — | **gzip only** (stock kernel: `CONFIG_RD_GZIP` alone); image ≤ **16 MiB** |
| system-as-root | yes | **no**: boot header v0, separate ramdisk, `system` and `vendor` mounted early from the DT fstab (ODMDTBO) |
| Binder | 64-bit | **32-bit** (`CONFIG_ANDROID_BINDER_IPC_32BIT=y`) |

## Pitfalls

1. **"Green" verified boot**: the unit reports `androidboot.verifiedbootstate=green`. If the LK is locked and its
   policy checks `recovery`, an image not signed by Jancar stops on the red screen. Normal boot (`BOOTIMG`) is not
   affected: try **the recovery alone first**. Red screen = put the stock `recovery.img` back (SP Flash Tool,
   Download, `RECOVERY` only). TWRP builds run on other AC8227L head units (XDA threads below), which suggests the
   check is not enforced there.
2. **LK boot counter** (MetaZone `0x101A2`): +1 on every boot, and above 4 the LK starts the recovery. Stock resets
   it once Android has started. A ROM that does not ends in the recovery on the 6th boot: the LibreHU ROM resets it
   (`mtz_bootok`, `lineage-*` branches). **Except the builds up to 17/12/2026 included**: their tool called the driver
   with its arguments in the wrong order and reset nothing (found in the code on 22/12/2026, fixed for the next build).
3. **TEE / keymaster**: the LK hands the header's `os_version` and patch level to the TEE. TWRP and the ROM use the
   stock ones (`12.0.0`, `2021-10`, value `0x1800015a`), checked by the CI, so the TEE rollback protection does not
   move.
4. **Size**: `RECOVERY` and `BOOTIMG` are 16 MiB and the stock kernel only unpacks gzip. TWRP drops the CJK fonts,
   python3, nano, bash and tzdata (French stays).
5. **Reserved memory**: the preloader looks for the `reserved-memory` nodes of the `boot.img` DT to load the ARM2,
   and halts ("bad dts info") if one is missing. The stock kernel has them; a custom kernel must keep them.
6. **ODMDTBO**: the LK applies the `ODMDTBO` overlay to the kernel DT; a missing label freezes the screen before the
   kernel. The stock kernel is fine; our kernel has the 25 labels.
7. **Command line**: the LK always adds `androidboot.selinux=permissive` and `androidboot.veritymode=disabled`
   (effective only on a `userdebug` / `eng` ROM).
8. **`/data`**: `encryptable=footer` (not encrypted by default). TWRP keeps the last 16 KiB free
   (`length=-16384`) so encryption stays possible after a format.
9. **Stock `init.rc` changed by Jancar**: zygote started early (`class core`), import of
   `/vendor/etc/init/init.jancar.rc` (loaded anyway: `/vendor/etc/init` folder), `flash_recovery` service off (so
   stock does not rewrite the recovery), generic `android_usb` adb block commented out (the vendor's
   `init.ac8227l.usb.rc` handles USB).
10. **Stock kernel**: no `CONFIG_CPUSETS` (Android copes, with errors in the log), no F2FS, no ext4 per-file
    encryption.
11. **SP Flash Tool**: V5.2404 ignores a hand-made `readback_ui_bak.xml` list for MT8127; lines added in the
    Readback tab work (see [`scatter/`](../scatter/README.en.md)). The scatter must keep the `0xffff0000` `sgpt`
    address, and `preloader.bin` must sit next to it. **Never Format All or Firmware Upgrade.**
12. **LK USB update**: the LK can flash the `is_upgradable` partitions from a USB stick (`jac.upd` + scatter),
    without any signature check. A rescue path, but also a risk: it can rewrite the preloader and the GPT.
13. **Kernel and vendor from the same firmware**: the Wi-Fi, BT, GPS and FM modules sit in `/vendor/lib/modules`,
    and the kernel has `CONFIG_MODVERSIONS=y`: a module only loads with the kernel of the firmware it was built for.
    The V1.1.21R7 (May 2024) and V1.1.80R6 (November 2025) kernels differ. The ROM therefore takes the kernel of the
    firmware of the unit's vendor (V1.1.21R7 in the `lineage-*` branches). TWRP loads no module: its V1.1.80R6
    kernel is fine, and the final DT is the same (the unit's ODMDTBO applied to both DTBs: no difference).
14. **Stock firmware and security**: the stock ramdisk's `/init.jancar.rc` opens adb on the network (port 5555),
    turns SELinux permissive once Android has booted (`setenforce 0`) and sets several devices to 0777. The LibreHU
    ROM only keeps the useful permissions (MCU UART, `gpios_ioctl`, Jancar anti-copy check `mfi_encrypt`, backlight), as 0660.

## Flashing TWRP

- SP Flash Tool, Download tab, tick **only** `RECOVERY`;
- or, from stock with adb root, write the `RECOVERY` partition with `dd` (full backup first).

Entering the recovery: LK menu ("Select Boot Mode"), or `adb reboot recovery`.

## Fastboot

`adb reboot bootloader` does not reach fastboot: the Jancar LK removed the MediaTek RTC check ("close Check RTC to
know if system want to reboot to Fastboot"). The stock preloader still accepts, for a short time at each boot, the
MediaTek tool keywords on its USB serial port ("MediaTek PreLoader USB VCOM", 0e8d:2000): it answers `FASTBOOT` with
`TOOBTSAF` and hands boot mode 99 to the LK, which starts fastboot (USB 0bb4:0c01). Nothing is written.

```bash
python3 tools/mtk_fastboot.py
```
Start the script, then reboot the unit (`adb reboot`, or ignition off / on) with the USB cable on the port SP Flash
Tool uses. Then `fastboot devices` (the screen may stay black: the Jancar LK leaves the backlight to the ARM2).
**No `fastboot boot`** (checked on 08/12/2026 in the LK 21R7 command table, `fastboot_init` at `0x81e25500`): the
command is not registered, so `fastboot boot <image>` does nothing and the unit boots normally. Commands actually
recognized: `getvar:`, `signature`, `flash:`, `erase:`, `continue`, `reboot`, `reboot-bootloader`, `download:`,
`oem p2u`, `oem reboot-recovery`, `oem unlock`, `oem lock`, `oem key`, `oem lks`, `flashing unlock`, `flashing lock`,
`flashing get_unlock_ability`.

`fastboot flash` goes through a per-partition permission gate (`download for partition '%s' is not allowed`,
`failed to get download permission for partition '%s'`); on an `unlocked: no` unit expect a refusal. Do not run
`fastboot flashing unlock` or `oem unlock`: the confirmation is a **Volume +** press on the SoC keypad matrix
(`keypad@10011000`, Vol+ = `0x73`, Vol- = `0x72`), which the JCAC10003 front panel does not have, and unlocking wipes
the data. To write `RECOVERY`, use `dd` from rooted Android or SP Flash Tool.

## Existing trees and repositories

- [twrpdtgen/android_device_alps_8227L_demo](https://github.com/twrpdtgen/android_device_alps_8227L_demo) (branch
  `JCAC10003-OC2-V1.0.33B7-210831_1636`): tree generated automatically from a 2021 JCAC10003 recovery. Same
  addresses as ours; portrait theme, `PLATFORM_SECURITY_PATCH` 2099 trick, never built or tested as far as we know.
  Copy: [EZ-302/TWRP_DevTreeGen_android_device_alps_8227L_demo](https://github.com/EZ-302/TWRP_DevTreeGen_android_device_alps_8227L_demo).
- XDA, other AC8227L head units: [TWRP Josmile / Xonrich 8227L (Android 10)](https://xdaforums.com/t/root-flash-twrp-josmile-xonrich-mtk-8227l-vw-head-unit-android-10.4132083/),
  [YT9217 / YT9218 (8227L, 1/16 GB)](https://xdaforums.com/t/rom-firmware-brick-recovery-for-7-android-head-unit-ac8227l-yt9217-yt9218-1-16gb.3931863/),
  [8227L firmware collection](https://xdaforums.com/t/collection-of-8227l-firmware-android-vers-6-9.4003935/).
  Other boards: do not flash their images on a JCAC10003.
- No public LineageOS tree for the 8227L found.
