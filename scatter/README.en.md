# SP Flash Tool — JCAC10003 (AC8227L, 2 GB / 64 GB)

*Français : [README.md](README.md)*

| File | Purpose |
|---|---|
| `AC8227L_JCAC10003_64GB_Android_scatter.txt` | stock V1.1.80R6 scatter where only the `userdata` size changes: that of a 64 GB eMMC (0xE90000000 bytes), from the GPT read on a 2 GB / 64 GB unit (2026-12-08). Since 2026-12-16: `preloader` and `pgpt` can no longer be written (`is_download: false`), `pgpt` and `sgpt` stay in the scatter but cannot be ticked and the `skip_pmt_operate` line is removed: the structure of the JCAC10S08 stock scatter (made with WwR MTK, like those of 4PDA). Tests with SP Flash Tool v5.2404: `skip_pmt_operate: true` requires `pgpt` ticked ("Please pgpt partition MUST be selected..."); without `pgpt` / `sgpt` entries it answers "PMT changed for the ROM" (nothing written). Never follow its "Format All + Download" advice. If that message comes back: Write Memory, `EMMC_USER`, start address of the partition (LK: `0x1CA0000`). |
| `readback_ui_bak.xml` | SP Flash Tool v5 **Readback** tab list: the 28 eMMC areas (preloader, primary GPT, 25 partitions, secondary GPT), one file each. `userdata` (55.4 GiB, personal data) is unticked. |

> **Tested units**: this scatter, the LibreHU 8227L kernel, its boot menu and TWRP 8227L are tried on the
> **JCAC10003 with board JAC_829C1** (firmware V1.1.21R7, 1024 × 600 screen). On the **JAC_8229C2** board (MIPI
> 720 × 1280 screen, firmware V1.1.80R6) only the LibreHU kernel r78 or later is tried, with the boot menu, in a boot
> image made with **the unit's own** V1.1.80R6 boot files: it boots, screen OK (2026-12-16). Since r80 (2026-12-17), the
> boot image of the kernel releases picks the V1.1.21R7 or V1.1.80R6 files by itself: not tried on a board yet. TWRP 8227L is not tried there yet.
> A JAC_8229C2 boot-looped on 2026-12-16 after older images (kernel with boot menu and TWRP) were flashed, and only
> came back with its full backup. Other boards: nothing tried. **Always make the backup below before writing
> anything.**

## Backup (Readback)

1. Load the `AC8227L_JCAC10003_64GB_Android_scatter.txt` scatter in SP Flash Tool (Download tab). The `preloader.bin`
   of **your** unit (or of your model's stock firmware) must sit in the same folder: SP Flash Tool reads the RAM
   settings from it. It is not provided here. This scatter cannot write it (`is_download: false`). If SP Flash Tool
   then refuses to work (error `S_DL_GET_DRAM_SETTINGS_FAIL`, 5054), set `is_download: true` back on the `preloader`
   line only and **untick** `preloader` in Download.
2. **Readback** tab: **Add** three lines, then double-click each one to set its file, region, start and length.
   This is the whole eMMC except `userdata` (your personal data, 55 GiB), 2.9 GiB in all:

   | File | Region | Start | Length | Content |
   |---|---|---|---|---|
   | `preloader_backup.bin` | `EMMC_BOOT_1` | `0x0` | `0x40000` | preloader |
   | `emmc_user_no_userdata.bin` | `EMMC_USER` | `0x0` | `0xB6300000` | primary GPT up to `cache` (every partition except `userdata`) |
   | `sgpt.bin` | `EMMC_USER` | `0xE8FF80000` | `0x80000` | secondary GPT (end of the disk) |

3. Click **Read Back**, then plug in the head unit while it is off (USB).

SP Flash Tool V5.2404 ignores the `readback_ui_bak.xml` list for MT8127 (empty Readback tab, seen on 08/12/2026):
the three lines above, added by hand, are what worked. The XML stays here for other versions: copy it next to
`flash_tool.exe` while SP Flash Tool is closed; its 28 lines (one file per partition) then need a folder each.

Other eMMC size (16 or 32 GB): only the `sgpt` line changes: start = number of sectors × 512 − `0x80000`
(`cat /sys/block/mmcblk0/size`, or the unit's GPT).

The 28 areas of the XML follow the unit's GPT with no gap or overlap; the table with every offset is in
[README.md](README.md).

**Keep the backup to yourself**: the `PRO_INFO`, `NVRAM`, `PROTECT_F`, `PROTECT_S` areas (inside
`emmc_user_no_userdata.bin`, or their files of the XML) hold the serial number, MAC addresses and calibration of
**your** unit. Do not publish them or write them to another unit.

## Writing (Download)

Tick a single partition (e.g. `RECOVERY` for TWRP). **Never Format All or Firmware Upgrade**: they erase `NVRAM`,
`PRO_INFO`, the calibration and the GPT.

## Restore the backup (Write Memory)

Puts the eMMC back in the state of the backup (every partition except `userdata`, which is not touched). This is
how the boot-looping unit of 2026-12-16 came back.

1. Cut all power to the head unit (permanent +12 V included) for a few minutes: this clears the "recovery" flag that
   `reboot recovery` leaves in the clock (RTC) and that the stock LK never resets.
2. SP Flash Tool, scatter loaded, **Ctrl+Alt+V** (title "Advanced Mode"), menu **Window › Write Memory**.
3. File Path = `emmc_user_no_userdata.bin` of **this** unit; Region = `EMMC_USER`; **Begin Address = `0x0`** (the
   field may be prefilled with another value, for example `0x1F600000`: the backup would then be written shifted, over
   the partitions); `by DRAM`.
4. **Write Memory**, then plug in the head unit, powered off. Wait for "OK" (3 GB, a few minutes).
5. The preloader only if it was written by mistake: same with `preloader_backup.bin`, Region = `EMMC_BOOT_1`, Begin
   Address = `0x0`. If the tool connects through "MediaTek PreLoader USB VCOM", the preloader runs: do not write it.

The **Firmware Upgrade** tab of SP Flash Tool v5 ("FW file", UFS options) does not restore a backup: never give it
this file.
