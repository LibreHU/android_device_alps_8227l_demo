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
   check is not enforced there; an unsigned TWRP (without the stock 256-byte signature) booted from `RECOVERY` on
   another AC8227L unit (not a Jancar, other LK). "green" proves nothing: the stock images are signed, so green
   either way.
2. **LK boot counter** (MetaZone `0x101A2`): +1 on every boot, and above 4 the LK starts the recovery. Stock resets
   it once Android has started. A ROM that does not ends in the recovery on the 6th boot: the LibreHU ROM resets it
   (`mtz_bootok`, `lineage-*` branches). **Except** the images up to 17/12/2026 included (the tool reset nothing) and,
   on 15.1, those older than `87e54e3` of 23/12/2026 (the tool is not in them).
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
9. **Stock `init.rc` changed by Jancar**: zygote started early (`class core`), import of `/init.jancar.rc`
   (V1.1.21R7: ramdisk file, not in the vendor) or `/vendor/etc/init/init.jancar.rc` (V1.1.80R6: loaded anyway,
   `/vendor/etc/init` folder), `flash_recovery` service off (so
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
    firmware of the unit's vendor (V1.1.21R7 in the `lineage-*` branches). Measured on 2026-12-08: the V1.1.80R6
    kernel refuses 3 symbols of the V1.1.21R7 modules (`wake_up_process`, `set_user_nice`, `sched_setscheduler`:
    different `struct task_struct`). TWRP loads no module; it still takes the V1.1.21R7 kernel since 2026-12-08, the
    one the unit runs (same final DT: the unit's ODMDTBO applied to both DTBs).
14. **Stock firmware and security**: the stock ramdisk's `/init.jancar.rc` opens adb on the network (port 5555),
    turns SELinux permissive once Android has booted (`setenforce 0`) and sets several devices to 0777. The LibreHU
    ROM keeps the useful permissions and properties (MCU UART, `gpios_ioctl`, anti-copy chip, backlight, `i2c-1` /
    `i2c-2`, Jancar sysfs knobs, `/jancar/config` files, logo, Bluetooth CarPlay, SpeedPlay) with group `system`
    instead of 0666 / 0777, and the `/dev/backcardrv` and `/dev/video10` nodes of the stock `/ueventd.rc`
    (`ueventd.ac8227l.rc`, 0660 `system`): without them the stock vendor reverse camera cannot open them.
15. **Empty partitions of the V1.1.21R7 unit**: `PROTECT_F`, `PROTECT_S`, `EXPDB`, `KB`, `DKB` are all zeros (never
    formatted; the stock fstab does not mount `PROTECT_F` / `PROTECT_S`), and so is `seccfg`. TWRP backs them up as
    raw images (`PROTECT_F`, `PROTECT_S`, and `FRP` = `/persistent`), not as ext4.
16. **TWRP init coldboot** (test on another AC8227L unit, not a Jancar, November 2026, TWRP 3.7.0 9.0 with that
    unit's stock kernel): the `/init` built with TWRP starts the kernel and init, then ueventd stops while
    regenerating uevents, right after `/sys/devices/odm`; init gives up after ~60 s (`/dev/.coldboot_done`). A
    non-blocking `recv` does not help. With the `/init`, `init.rc` and `ueventd.rc` of the stock recovery instead (the
    rest of TWRP kept), coldboot passes in ~3 s, ADB and touch work. The exact kernel-side cause is not found. This
    tree does the same since 2026-12-08: `tools/twrp/stock_init.py` (CI step) puts the `/init` and `ueventd.rc` of the
    stock V1.1.21R7 recovery (`prebuilt/`) and `recovery/stock-init/init.rc` (stock `init.rc`: `PATH` /
    `LD_LIBRARY_PATH` to `/sbin`, no `/etc` → `/system/etc` link so the TWRP fstab stays, no "critical" `charger`
    service). Same version 30 `sepolicy` as stock.
17. **eMMC software write protection** (`msdc` driver of the stock kernel, read in the stock kernel on
    2026-12-08): when `/sys/kernel/debug/mmc0/sw_wp_en` is 1, the kernel refuses (`write protect violation`) writes
    and erases in the partitions flagged `RO` in its built-in table: `pgpt`, `PRO_INFO`, `LK`, `TEE1`, `TEE2`, `ARM2`,
    `BOOTIMG`, `RECOVERY`, `ODMDTBO`, `VENDOR`, `ANDROID` (system). Nothing is written to the eMMC (not the chip's
    write-protect groups): the value is back to 0 at every boot, and the stock vendor `init.ac8227l.rc` sets it to 1
    (`on fs`, after `mount_all`). So:
    - **SP Flash Tool**: not affected (the kernel is not running);
    - **TWRP**: nothing to do (the vendor rc does not run, value 0; debugfs is not mounted, hence the missing file
      seen on the other unit);
    - **from stock Android** (adb root, `dd` to `RECOVERY` or `BOOTIMG`): `echo 0 > /sys/kernel/debug/mmc0/sw_wp_en`,
      `dd`, `sync`, check the hash of the whole partition, then `echo 1` (or reboot). The stock recovery `adbd` can
      also turn it off (`set_sw_wp_state`).
18. **SELinux file names for the stock 8.1 init** (test on the JCAC10003 on 2026-12-12, builds 1 to 7: black screen
    then reboot, with the stock kernel as with the LibreHU kernel): the `/init` of the stock recovery (Android 8.1)
    looks for `/plat_file_contexts` + **`/nonplat_file_contexts`** and `/plat_property_contexts` +
    **`/nonplat_property_contexts`**; TWRP 9.0 names the second ones `vendor_*`. `/proc/last_kmsg`: `selinux:
    selinux_android_file_context: Error getting file context handle (No such file or directory)` then `init: panic:
    rebooting to bootloader` at 4.8 s. `tools/twrp/stock_init.py` copies each `vendor_*contexts` to
    `nonplat_*contexts` and refuses an image without them. **Checked on the unit on 2026-12-12**: the fixed build 7
    (`twrp_8227l_b7fix.img`, stock kernel) boots; first working TWRP on the JCAC10003.
19. **Front panel keys did nothing** (b7fix, 2026-12-12): on the JCAC10003 the front keys and the knob are not wired
    to the SoC (`mtk-kpd` gets nothing) but to the MCU, which sends the raw ADC value of each press as a `20` frame
    (channel 3 = front panel, channel 2 = knob). Android (`ivi-services`) translates these values with the table
    learnt at the factory, `/jancar/config/ivi-studykey.ini`. The `jacfix` table was empty, so no press became a key.
    Fix: default table taken from the unit's `ivi-studykey.ini` (`/etc/jac8227l_keys.conf`, details in the
    [README](../README.en.md)), one click per knob detent. Jancar key = `(repeat << 24) | (channel << 16) |
    (max << 8) | min`; front panel: press when `min <= byte 1 <= max`, 255 = released; knob: byte 1 = max and
    byte 2 = min.
20. **Reading files in TWRP 9.0** (build 9, 2026-12-12: "no CPU temperature"): `TWFunc::read_file(file, string&)`
    of TWRP 9.0 does `file >> results` and reads the **first word** only; TWRP 12.1 (UJC201) reads all the lines. The
    patches taken from the UJC201 thus read `CPU:` instead of `CPU: 40 °C` (status bar), `K` instead of the
    `/tmp/twpopup` line (empty popups) and `2024-05-07` instead of the date and time of `/tmp/mcu_time` (clock never
    set from the MCU). Fix (`apply_twrp_patches_8227l.py`): the whole file is read (`istreambuf_iterator`). Checked
    with a `g++` test on the real contents (old read: `CPU:`, `K`, `sscanf` = 3; new: whole lines, `sscanf` = 7).
21. **Inverted brightness** (build 10, 2026-12-13, owner's report): the Jancar LED driver of the kernel (stock and
    LibreHU, `drivers/leds/led-core.c` rebuilt from the stock) maps each value to `bottom + value × (top − bottom) / 255`
    with `top = 255 − min_brightness × 2.55` and `bottom = 255 − max_brightness × 2.55`: **0 = brightest, 255 =
    dimmest**. TWRP wrote straight to `lcd-backlight`, so its slider worked backwards (and the screen went to full
    brightness when TWRP "blanks" it by writing 0). Fix, as the UJC201 `touchfix`: `TW_BRIGHTNESS_PATH :=
    "/tmp/twbl"` (created by init before TWRP, else TWRP falls back to `lcd-backlight`), `jacfix` writes `255 − value`
    to `lcd-backlight` (150 ms); Brightness +/- keys act on `/tmp/twbl`; default 180. `qemu-arm` test: 180 → 75,
    255 → 0, 0 → 255.

## Taken from the UJC201 / AC8257 TWRP (2026-12-08)

- **Touch calibration** at TWRP start (`/sbin/librehu_touchcal.sh`, service `librehu_touchcal`): like
  `librehu_touchcal` of the AC8257 ROM and the stock `ivi-services`, the `A B C D E F Div` matrix of the panel's node
  (first 19 characters of `/proc/gt9xx_config`) is written to `gt9xx_props` (the `jancar` partition is mounted
  read-only in `/tmp` to read it). Files in the `ivi-services` order (same code on AC8227L):
  `pointercal-<long>x<short>.xml` unless 1024x600, then `pointercal.xml`; size from `fb0/modes`, else 1024x600.
  Without it the touch can be mirrored or off the screen.
- **Image version**: `adb shell getprop ro.librehu.twrp` = `8227L-b<run>-<commit>` (also shown by TWRP).
- **Boot menu**: `/sbin/bootmenu --test` shows it inside TWRP ([`tools/bootmenu`](../tools/bootmenu/README.md)).
- **Portrait MIPI panel mounted in landscape** (720 × 1280 or 800 × 1280, JAC_8229C2 board, as the UJC201), added
  on 2026-12-16, **not tried yet**: `librehu_rotation` ([`tools/rotation`](../tools/rotation), same source as the ROM
  branches, built for ARM32) sets `persist.twrp.rotation` at boot (MetaZone dword `0x10033` of the unit, as the stock
  `rotationd`, else the framebuffer shape: portrait = 90, else 0); TWRP 9.0 turns the picture and scales the theme.
  TWRP 9.0 does not turn the touch: `/sbin/touchrot` ([`tools/touchrot`](../tools/touchrot/touchrot.c)) grabs
  `mtk-tpd` and sends the turned points on a uinput device `jac-touch-rot` (factory calibration
  `pointercal-<long>x<short>.xml` when `librehu_touchcal` wrote it, else raw 1024 × 600 coordinates with X inverted,
  as on the UJC201); it exits at once on a 1024 × 600 panel. Log: `/tmp/touchrot.log`. The LibreHU kernel needs the
  `nt35532_fhd_dsi_vdo_truly` MIPI driver (kernel `3da995cfb` and later).
- **Not taken**, UJC201-specific: touch key zone on the panel, inverted backlight, ADC
  voltages ("Power info"), hdpi theme, BCB on `para`, raw images of another size (boot 10 / 32 MiB), LibreHU
  zips inside the image (RECOVERY is 16 MiB).

## Added on 2026-12-12 (taken from the UJC201 TWRP, adapted to the JCAC10003)

| Addition | Details |
|---|---|
| Two images | `twrp_8227l.img` (stock V1.1.21R7 kernel) and `twrp_8227l_librehu_kernel.img` (same TWRP, LibreHU AC8227L kernel of `latest-main`, `clk_ignore_unused`). |
| Jancar MCU (`/sbin/jacfix`, [`tools/jacfix`](../tools/jacfix/jacfix.c)) | ARM32 port of the UJC201 `touchfix` without the touch part: JAC_V1 MCU on `/dev/ttyMT1` at 115200 baud; sends only PC_READY (`1F 01`) until the first frame; reads ACC (`00`), version (`0A`), date and time (`09`), keys (`20`); handbrake, lights and CAN box (`04`, `0B`, `10`) only if the MCU sends them. Never `80` (loader) nor `0E` (reset). Logs: `/tmp/jacfix.log`, `/tmp/mcu.log`. |
| Status bar | `CPU: 45 °C` on the left (`/tmp/twcpu`), `ACC ON   HB --   LIGHTS --` on the right (`jac.car` property, theme). |
| Clock | set from the MCU time (frame `09`, local time). |
| Front panel keys, knob, steering wheel | MCU frame `20` -> `jac8227l-keys` device -> TWRP keys. Front panel and knob: factory table of the unit in `/etc/jac8227l_keys.conf` (pitfall 19). Steering wheel: `wheelkeys learn` (Advanced > Keys: learn, terminal or adb) writes `/data/media/0/TWRP/jac8227l_keys.conf`. Advanced > Keys: steering wheel on / off (`wheelkeys toggle`) turns channels 5, 6 and 7 off (file `/data/media/0/TWRP/jac8227l_keys.off`, or `/tmp` without `/data`); front panel, knob and IR remote keep working. Advanced > Keys: reset to the default table (`wheelkeys reset`) deletes the learned table. |
| Key navigation | frame on the active element, arrows / VOL+ VOL- / OK: UJC201 `keynav` code. |
| Popups | key received, `wheelkeys learn` prompt. |
| Theme (`tools/twrp/jac8227l_theme.py`) | like `ujc201_theme.py`, laid out for `landscape_mdpi` (800 × 480): Advanced > vehicle / MCU dashboard (page `jac_vehicle`), MCU info, keys (learn, show), USB host / PC. Values = `jac.*` properties of `jacfix`, read with `%property.jac.<name>%`. |
| Languages | the added texts (`jac_*`) are translated in the 19 languages of TWRP 9.0. |
| "System Image" | raw backup / restore of `ANDROID` (system), like the UJC201. |
| `mcuinfo`, `usbmode host|device` | MCU version and state; role of USB port 0. |

TWRP 9.0 patches: `tools/twrp/apply_twrp_patches_8227l.py` (run by the CI after `repo sync`). Checked off the unit:
the script runs on the TWRP `android-9.0` sources (twice, idempotent); `jacfix` tested under `qemu-arm` with
simulated MCU frames. TWRP start checked on the unit (b7fix); keys and theme: build 9.

## Flashing TWRP

- SP Flash Tool, Download tab, tick **only** `RECOVERY`;
- or, from stock with adb root, write the `RECOVERY` partition with `dd` (full backup first; `sw_wp_en` write
  protection off then back on, pitfall 17). This is the path that worked on the other AC8227L (fastboot was not
  available there).

Entering the recovery: LK menu ("Select Boot Mode"), or `adb reboot recovery`.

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
