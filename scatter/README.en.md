# SP Flash Tool — JCAC10003 (AC8227L, 2 GB / 64 GB)

*Français : [README.md](README.md)*

| File | Purpose |
|---|---|
| `AC8227L_JCAC10003_64GB_Android_scatter.txt` | stock V1.1.80R6 scatter where only the `userdata` size changes: that of a 64 GB eMMC (0xE90000000 bytes), from the GPT read on a 2 GB / 64 GB unit (2026-12-08). `sgpt` keeps the stock `0xffff0000` address (SP Flash Tool puts it at the end of the eMMC itself). |
| `readback_ui_bak.xml` | SP Flash Tool v5 **Readback** tab list: the 28 eMMC areas (preloader, primary GPT, 25 partitions, secondary GPT), one file each. `userdata` (55.4 GiB, personal data) is unticked. |

## Backup (Readback)

1. Load the `AC8227L_JCAC10003_64GB_Android_scatter.txt` scatter in SP Flash Tool (Download tab). The `preloader.bin`
   of **your** unit (or of your model's stock firmware) must sit in the same folder: SP Flash Tool reads the RAM
   settings from it. It is not provided here. Never write it (`preloader` unticked in Download).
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
